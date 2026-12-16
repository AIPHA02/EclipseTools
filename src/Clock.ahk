; ============================================================================
;  Atomic clock for the timers
;  Never trusts the PC clock: asks NTP servers (UDP, the socket never waits) for the
;  real time, falls back to an HTTPS time check, and uses PC clock + measured offset.
;  Re-syncs every 10 minutes. The one thing that can block is a DNS lookup, so addresses
;  are cached, and after a failed lookup no other one is tried until the next 10-minute sync
;  (or a working HTTPS check): quick retries offline use cached addresses and HTTPS only.
;
;  This is the only network access the program has. It talks to exactly these hosts and sends
;  nothing but a standard 48-byte NTP request (UDP port 123); the HTTPS fallback is two GETs to
;  www.cloudflare.com. No other data is sent anywhere. Set  [Clock] Enabled=0  in Settings.ini
;  to switch all of it off (the timers then use the PC clock).
; ============================================================================
NTP_SERVERS := ["time.cloudflare.com", "time.google.com", "pool.ntp.org"]
CLOCK_RESYNC_MS := 600000
clockEnabled := true                  ; [Clock] Enabled in Settings.ini
clockOffsetMs := 0                    ; atomic time minus PC clock
clockState := "none"                  ; none | syncing | ok | fail | off
clockInfo := ""
clockLastOkTick := 0                  ; A_TickCount of the last good sync (0 = never synced)
clockSyncAtomicMs := 0                ; the atomic time at that moment, to carry the time over a PC clock change
syncJob := ""
httpJob := ""                         ; the HTTPS fallback while it is running (asynchronous)
ntpIpCache := Map()                   ; host -> {ip, misses}: the last address that answered, so DNS isn't asked every time
ntpDnsFailed := false                 ; a lookup failed (offline?): no other until the 10-minute sync or HTTPS has worked
clockTried := false                   ; the first sync attempt has finished (worked or failed)
CLOCK_RETRY_MS := 30000               ; after a failed sync, try again this soon (not 10 minutes later),
clockRetryMs := CLOCK_RETRY_MS        ; ...doubling after each further failure, up to the 10-minute resync

; call once at start-up: syncs now and then every 10 minutes
StartClockService() {
    global clockEnabled, clockState
    v := IniRead(CONFIG_FILE, "Clock", "Enabled", 1)
    clockEnabled := IsNumber(v) ? (Number(v) != 0) : true
    if !clockEnabled {
        clockState := "off"
        return
    }
    StartClockSync()
    SetTimer(ClockLongCycle, CLOCK_RESYNC_MS)
    OnMessage(0x1E, ClockOnTimeChange)        ; WM_TIMECHANGE: Windows set the PC clock
    OnMessage(0x218, ClockOnPower)            ; WM_POWERBROADCAST: back from sleep or hibernate
}

; One-shot syncs use their own function: SetTimer on StartClockSync itself would replace its
; 10-minute repeat with a single run, and the regular resync would stop.
ClockSyncSoon() => StartClockSync()

; The regular 10-minute sync is the only one that may try DNS again after a failed lookup: a lookup
; offline blocks the whole program for seconds, and the quick retries must never do that.
ClockLongCycle() {
    global ntpDnsFailed
    ntpDnsFailed := false
    StartClockSync()
}

; The offset is measured against the PC clock, so when Windows changes that clock the offset is stale.
; A_TickCount isn't touched by the change: atomic time = the last sync's + the ticks since then.
; A sync that is running measured against the old PC clock and would overwrite this with a stale
; offset when it ends, so it is stopped and started again.
ClockOnTimeChange(*) {
    global clockOffsetMs
    if clockLastOkTick
        clockOffsetMs := clockSyncAtomicMs + (A_TickCount - clockLastOkTick) - SysUtcMs()
    ClockStopJobs()
    SetTimer(ClockSyncSoon, -2000)
}

; Stops a running NTP or HTTPS sync without using its result. The job is marked dead, so a step of it
; that this message interrupted touches nothing when it carries on (it only frees its own socket).
ClockStopJobs() {
    global syncJob, httpJob
    if IsObject(syncJob) {
        j := syncJob
        j.dead := true
        syncJob := ""
        SetTimer(SyncStep, 0)
        SyncAbort(j)
    }
    if IsObject(httpJob) {
        j := httpJob
        j.dead := true
        httpJob := ""
        SetTimer(HttpTimeSyncPoll, 0)
        try j.whr.Abort()
    }
}

ClockOnPower(wParam, *) {
    if (wParam = 7 || wParam = 0x12)          ; PBT_APMRESUMESUSPEND / PBT_APMRESUMEAUTOMATIC
        SetTimer(ClockSyncSoon, -5000)       ; give the network a moment to come back
}

SysUtcMs() {
    ft := 0
    DllCall("GetSystemTimePreciseAsFileTime", "Int64*", &ft)
    return (ft - 116444736000000000) / 10000
}

AtomicNowMs() => SysUtcMs() + clockOffsetMs

; True until the first sync worked (false when sync is switched off: the PC clock is all there is).
ClockNeverSynced() => clockLastOkTick = 0 && clockState != "off"

; True once the first sync attempt has finished, whether it worked or not (and when sync is switched
; off: no attempt will come). Lets a caller wait for the first answer instead of guessing.
ClockAttempted() => clockTried || clockState = "off"

; A sync measured the offset: use it from now on.
ClockSetOffset(offset, info) {
    global clockOffsetMs, clockState, clockInfo, clockLastOkTick, clockSyncAtomicMs, clockRetryMs, clockTried
    clockTried := true
    clockOffsetMs := offset
    clockState := "ok"
    clockInfo := info
    clockLastOkTick := A_TickCount
    clockSyncAtomicMs := AtomicNowMs()
    clockRetryMs := CLOCK_RETRY_MS
}

StartClockSync(*) {
    global syncJob, clockState
    if !clockEnabled {
        ShowTip("Network time sync is off ([Clock] Enabled=0 in Settings.ini).", 4000)
        return
    }
    if (IsObject(syncJob) || IsObject(httpJob))
        return
    syncJob := {server: 0, phase: "next", sock: 0, ip: 0, host: "", sample: 0, wsa: false, dead: false
              , nextAt: 0, deadline: 0, t1: 0, nonceA: 0, nonceB: 0, bestDelay: 1e12, bestOffset: 0}
    clockState := "syncing"
    SetTimer(SyncStep, 30)
}

SyncStep() {
    global syncJob
    j := syncJob
    if !IsObject(j) {
        SetTimer(SyncStep, 0)
        return
    }
    try {
        SyncAdvance(j)
    } catch {
        try {
            SyncServerDone(j)
        } catch {
            SyncAbort(j)                      ; give up on the whole job, but never leak the socket
            if !j.dead {
                SetTimer(SyncStep, 0)
                syncJob := ""
                ClockSyncFailed()
            }
        }
    }
    if j.dead                                 ; stopped (PC clock changed) while this step ran:
        SyncAbort(j)                          ; free whatever the step opened after the stop
}

; Closes the job's socket and balances WSAStartup, whatever state the job is in. Never throws.
SyncAbort(j) {
    try NtpClose(j)
    NtpCleanup(j)
}

NtpClose(j) {
    if j.sock {
        DllCall("ws2_32\closesocket", "UPtr", j.sock)
        j.sock := 0
    }
}

SyncAdvance(j) {
    now := A_TickCount
    switch j.phase {
        case "next":
            j.server += 1
            if (j.server > NTP_SERVERS.Length || !NtpInitWinsock(j)) {
                SyncAllFailed(j)
                return
            }
            j.host := NTP_SERVERS[j.server]
            j.ip := NtpAddress(j.host)
            if !j.ip
                return                       ; no address: next tick tries the next server (or HTTPS)
            j.sock := NtpOpen()
            if !j.sock
                return
            j.sample := 0
            j.nextAt := 0
            j.phase := "send"
        case "send":
            if (now < j.nextAt)
                return
            j.t1 := SysUtcMs()
            if (NtpSend(j) < 0) {
                SyncServerDone(j)
                return
            }
            j.deadline := now + 600
            j.phase := "wait"
        case "wait":
            buf := Buffer(128, 0)                         ; room for extension fields; 48 bytes are used
            r := NtpRecv(j.sock, buf)
            if (r >= 48) {
                if SyncUseReply(j, buf, SysUtcMs()) {     ; a bad or stale reply is ignored: keep waiting
                    j.sample += 1
                    if (j.sample >= 4) {
                        SyncServerDone(j)
                    } else {
                        j.nextAt := now + 120
                        j.phase := "send"
                    }
                } else if (now > j.deadline) {
                    SyncServerDone(j)
                }
            } else if (r < 0 || now > j.deadline) {
                SyncServerDone(j)
            }
    }
}

; Closes the socket; finishes the whole job if this server gave a usable answer.
SyncServerDone(j) {
    global syncJob
    NtpClose(j)
    if j.dead                                 ; stopped: its result is measured against the old PC clock
        return
    if (j.sample > 0) {
        ntpIpCache[j.host] := {ip: j.ip, misses: 0}   ; this address works: no DNS next time
        ClockSetOffset(j.bestOffset, Format("±{} ms", Round(j.bestDelay / 2)))
        syncJob := ""
        SetTimer(SyncStep, 0)
        NtpCleanup(j)
    } else {
        if ntpIpCache.Has(j.host) {               ; one lost UDP reply is normal: drop the cached
            c := ntpIpCache[j.host]               ; address only when it failed twice in a row
            c.misses += 1
            if (c.misses >= 2)
                ntpIpCache.Delete(j.host)
        }
        j.phase := "next"
    }
}

; The server's address: cached, or from DNS. The lookup blocks the program while it waits, so after
; one failed lookup no further one is tried (0 is returned) until the next 10-minute sync
; (ClockLongCycle) or a working HTTPS check. Retries in between use cached addresses only.
NtpAddress(host) {
    global ntpDnsFailed
    if ntpIpCache.Has(host)
        return ntpIpCache[host].ip
    if ntpDnsFailed
        return 0
    ip := NtpResolve(host)
    ntpDnsFailed := !ip
    return ip
}

SyncAllFailed(j) {
    global syncJob
    if j.dead {
        SyncAbort(j)
        return
    }
    SetTimer(SyncStep, 0)
    syncJob := ""
    SyncAbort(j)                              ; closes the socket and cleans up Winsock
    StartHttpTimeSync()
}

; A sync that found no time at all: say so and try again soon.
ClockSyncFailed() {
    global clockState, clockRetryMs, clockTried
    clockTried := true
    clockState := "fail"
    SetTimer(ClockSyncSoon, -clockRetryMs)
    clockRetryMs := Min(clockRetryMs * 2, CLOCK_RESYNC_MS)
}

; Standard NTP maths: offset = ((T2-T1) + (T3-T4)) / 2, delay = (T4-T1) - (T3-T2)
; Returns true if the reply was a valid answer to our last request and was used.
SyncUseReply(j, buf, t4) {
    b0 := NumGet(buf, 0, "UChar")
    li := b0 >> 6
    srvMode := b0 & 7
    stratum := NumGet(buf, 1, "UChar")
    if (li = 3 || srvMode != 4 || stratum < 1 || stratum > 15)   ; unsynchronised, not a server reply, kiss-o'-death
        return false
    if (NumGet(buf, 24, "UInt") != j.nonceA || NumGet(buf, 28, "UInt") != j.nonceB)
        return false                         ; the originate timestamp must be exactly what we sent
    t2 := NtpTs(buf, 32)
    t3 := NtpTs(buf, 40)
    if (t3 <= 0)
        return false
    offset := ((t2 - j.t1) + (t3 - t4)) / 2
    delay := (t4 - j.t1) - (t3 - t2)
    if (delay < -50 || delay > 3000 || Abs(offset) > 86400000)
        return false
    delay := Max(delay, 0)                   ; a few ms below zero is just clock rounding
    if (delay < j.bestDelay) {
        j.bestDelay := delay
        j.bestOffset := offset
    }
    return true
}

; Winsock is started when a sync job needs it and shut down again when the job ends.
NtpInitWinsock(j) {
    if j.wsa
        return true
    wsa := Buffer(512, 0)
    if (DllCall("ws2_32\WSAStartup", "UShort", 0x0202, "Ptr", wsa, "Int") != 0)
        return false
    j.wsa := true
    return true
}

NtpCleanup(j) {
    if j.wsa {
        j.wsa := false
        DllCall("ws2_32\WSACleanup")
    }
}

NtpResolve(host) {
    he := DllCall("ws2_32\gethostbyname", "AStr", host, "Ptr")
    if !he
        return 0
    list := NumGet(he, A_PtrSize = 8 ? 24 : 12, "Ptr")
    if !list
        return 0
    addr := NumGet(list, 0, "Ptr")
    if !addr
        return 0
    return NumGet(addr, 0, "UInt")           ; raw network-order bytes, reused as-is
}

NtpOpen() {
    sock := DllCall("ws2_32\socket", "Int", 2, "Int", 2, "Int", 17, "UPtr")
    if (sock = -1 || sock = 0xFFFFFFFF || sock = 0)
        return 0
    nonBlocking := 1
    if (DllCall("ws2_32\ioctlsocket", "UPtr", sock, "UInt", 0x8004667E, "UInt*", &nonBlocking, "Int") != 0) {
        DllCall("ws2_32\closesocket", "UPtr", sock)      ; a blocking socket would freeze the program
        return 0
    }
    return sock
}

; The transmit timestamp is our nonce: the server copies it into the reply's originate field, and
; SyncUseReply only accepts a reply that carries it back unchanged.
NtpSend(j) {
    sa := Buffer(16, 0)
    NumPut("UShort", 2, sa, 0)               ; AF_INET
    NumPut("UChar", 0, "UChar", 123, sa, 2)  ; port 123, big-endian
    NumPut("UInt", j.ip, sa, 4)
    pkt := Buffer(48, 0)
    NumPut("UChar", 0x1B, pkt, 0)            ; LI 0, version 3, mode 3 (client)
    secs := Integer(SysUtcMs() / 1000) + 2208988800
    NumPut("UInt", DllCall("ws2_32\htonl", "UInt", secs, "UInt"), pkt, 40)
    NumPut("UInt", Random(0, 0xFFFFFFFF), pkt, 44)
    j.nonceA := NumGet(pkt, 40, "UInt")
    j.nonceB := NumGet(pkt, 44, "UInt")
    return DllCall("ws2_32\sendto", "UPtr", j.sock, "Ptr", pkt, "Int", 48, "Int", 0
                 , "Ptr", sa, "Int", 16, "Int")
}

; >= 48: got a packet, 0: nothing yet, -1: error
NtpRecv(sock, buf) {
    n := DllCall("ws2_32\recvfrom", "UPtr", sock, "Ptr", buf, "Int", buf.Size, "Int", 0
               , "Ptr", 0, "Ptr", 0, "Int")
    if (n >= 48)
        return n
    if (n = -1 && DllCall("ws2_32\WSAGetLastError", "Int") = 10035)
        return 0
    return -1
}

NtpTs(buf, off) {
    sec := DllCall("ws2_32\ntohl", "UInt", NumGet(buf, off, "UInt"), "UInt")
    frac := DllCall("ws2_32\ntohl", "UInt", NumGet(buf, off + 4, "UInt"), "UInt")
    if (sec = 0)
        return 0
    return (sec - 2208988800) * 1000 + frac * 1000 / 4294967296
}

; Fallback when UDP/123 is blocked: an HTTPS GET to Cloudflare's trace page, which returns
; "ts=<unix seconds with decimals>". Accuracy is about half the round-trip time. (The HTTP "Date"
; header would be simpler but only has whole seconds, which is too coarse for a tick timer.)
; It asks twice on the same connection and uses the second answer: the first round trip also holds
; the DNS lookup and the TLS handshake, which would make it look much longer than it is.
; Asynchronous: a 20 ms timer checks for the answer, so the timers never freeze while it waits.
StartHttpTimeSync() {
    global httpJob, clockState
    try {
        whr := ComObject("WinHttp.WinHttpRequest.5.1")
        whr.SetTimeouts(3000, 3000, 3000, 3000)
        httpJob := {whr: whr, round: 0, t1: 0, deadline: 0, offset: "", info: "", dead: false}
        HttpTimeSend(httpJob)
        clockState := "syncing"
        SetTimer(HttpTimeSyncPoll, 20)
    } catch {
        httpJob := ""
        ClockSyncFailed()
    }
}

HttpTimeSend(j) {
    j.whr.Open("GET", "https://www.cloudflare.com/cdn-cgi/trace", true)
    j.t1 := SysUtcMs()
    j.whr.Send()
    j.round += 1
    j.deadline := A_TickCount + 6000
}

HttpTimeSyncPoll() {
    global httpJob, ntpDnsFailed
    j := httpJob
    if !IsObject(j) {
        SetTimer(HttpTimeSyncPoll, 0)
        return
    }
    done := false
    try done := j.whr.WaitForResponse(0)
    if (!done && A_TickCount < j.deadline)
        return
    t4 := SysUtcMs()
    Critical                                  ; a PC clock change (WM_TIMECHANGE) must not land between the checks below
    if j.dead                                 ; stopped by a PC clock change: ClockStopJobs cleaned up
        return
    try {
        if (done && j.whr.Status = 200 && RegExMatch(j.whr.ResponseText, "m)^ts=(\d+)(?:\.(\d+))?", &m)) {
            frac := (m[2] != "") ? Number("0." m[2]) * 1000 : 0
            j.offset := Number(m[1]) * 1000 + frac + (t4 - j.t1) / 2 - t4
            j.info := "web ±" Round((t4 - j.t1) / 2) " ms"
            if (j.round = 1 && !j.dead) {
                HttpTimeSend(j)               ; the timed one; if it fails, the first answer is used
                return
            }
        }
    }
    if j.dead
        return
    SetTimer(HttpTimeSyncPoll, 0)
    httpJob := ""
    try j.whr.Abort()
    if (j.offset = "") {
        ClockSyncFailed()
        return
    }
    ntpDnsFailed := false                     ; the web check found the host, so DNS works again
    ClockSetOffset(j.offset, j.info)
}

ClockStatusText() {
    if (clockState = "off")
        return "sync off"
    if (clockState = "syncing")
        return "syncing…"
    if (clockState = "ok")
        return "synced " clockInfo
    return (clockState = "fail") ? "sync failed" : "not synced"
}

; green = fresh sync, orange = syncing or old, red = never synced
ClockDotColor() {
    if (clockState = "off")
        return COL_WARN                      ; running on the PC clock
    fresh := clockLastOkTick && (A_TickCount - clockLastOkTick) < 2 * CLOCK_RESYNC_MS
    if (clockState = "ok" && fresh)
        return COL_GOOD
    if (clockState = "syncing" || clockLastOkTick)
        return COL_WARN
    return COL_BAD
}

; Atomic time as a local time of day, "14:32:10".
LocalClockStr(atomicMs) {
    tzOff := Round(DateDiff(A_Now, A_NowUTC, "Seconds") / 60) * 60
    d := Mod(Mod(Floor(atomicMs / 1000) + tzOff, 86400) + 86400, 86400)
    return Format("{:02d}:{:02d}:{:02d}", d // 3600, Mod(d // 60, 60), Mod(d, 60))
}
