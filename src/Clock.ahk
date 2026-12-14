; ============================================================================
;  Atomic clock for the timers
;  Never trusts the PC clock: asks NTP servers (UDP, non-blocking) for the real
;  time, falls back to an HTTPS time check, and uses PC clock + measured offset.
;  Re-syncs every 10 minutes.
;
;  This is the only network access the program has. It talks to exactly these hosts and sends
;  nothing but a standard 48-byte NTP request (UDP port 123); the HTTPS fallback is one GET to
;  www.cloudflare.com. No other data is sent anywhere. Set  [Clock] Enabled=0  in Settings.ini
;  to switch all of it off (the timers then use the PC clock).
; ============================================================================
NTP_SERVERS := ["time.cloudflare.com", "time.google.com", "pool.ntp.org"]
CLOCK_RESYNC_MS := 600000
clockEnabled := true                  ; [Clock] Enabled in Settings.ini
clockOffsetMs := 0                    ; atomic time minus PC clock
clockState := "none"                  ; none | syncing | ok | fail | off
clockInfo := ""
clockLastOkTick := 0
syncJob := ""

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
    SetTimer(StartClockSync, CLOCK_RESYNC_MS)
}

SysUtcMs() {
    ft := 0
    DllCall("GetSystemTimePreciseAsFileTime", "Int64*", &ft)
    return (ft - 116444736000000000) / 10000
}

AtomicNowMs() => SysUtcMs() + clockOffsetMs

StartClockSync(*) {
    global syncJob, clockState
    if !clockEnabled {
        ShowTip("Network time sync is off ([Clock] Enabled=0 in Settings.ini).", 4000)
        return
    }
    if IsObject(syncJob)
        return
    syncJob := {server: 0, phase: "next", sock: 0, ip: 0, host: "", sample: 0, got: 0, wsa: false
              , nextAt: 0, deadline: 0, t1: 0, nonceA: 0, nonceB: 0, bestDelay: 1e12, bestOffset: 0}
    clockState := "syncing"
    SetTimer(SyncStep, 30)
}

SyncStep() {
    global syncJob, clockState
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
            SetTimer(SyncStep, 0)
            syncJob := ""
            clockState := "fail"
        }
    }
}

; Closes the job's socket and balances WSAStartup, whatever state the job is in. Never throws.
SyncAbort(j) {
    try {
        if j.sock {
            DllCall("ws2_32\closesocket", "UPtr", j.sock)
            j.sock := 0
        }
    }
    NtpCleanup(j)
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
            j.ip := NtpResolve(j.host)
            if !j.ip
                return                       ; DNS failed: next tick tries the next server
            j.sock := NtpOpen()
            if !j.sock
                return
            j.sample := 0
            j.got := 0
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
            buf := Buffer(48, 0)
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
    global syncJob, clockOffsetMs, clockState, clockInfo, clockLastOkTick
    if j.sock {
        DllCall("ws2_32\closesocket", "UPtr", j.sock)
        j.sock := 0
    }
    if (j.got > 0) {
        clockOffsetMs := j.bestOffset
        clockState := "ok"
        clockInfo := Format("±{} ms", Round(j.bestDelay / 2))
        clockLastOkTick := A_TickCount
        syncJob := ""
        SetTimer(SyncStep, 0)
        NtpCleanup(j)
    } else {
        j.phase := "next"
    }
}

SyncAllFailed(j) {
    global syncJob, clockState
    SetTimer(SyncStep, 0)
    syncJob := ""
    SyncAbort(j)                              ; closes the socket and cleans up Winsock
    if !HttpTimeSync()
        clockState := "fail"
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
    j.got += 1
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
    DllCall("ws2_32\ioctlsocket", "UPtr", sock, "UInt", 0x8004667E, "UInt*", &nonBlocking)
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
    n := DllCall("ws2_32\recvfrom", "UPtr", sock, "Ptr", buf, "Int", 48, "Int", 0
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

; Fallback when UDP/123 is blocked: one HTTPS GET to Cloudflare's trace page, which returns
; "ts=<unix seconds with decimals>". Accuracy is about half the round-trip time. (The HTTP "Date"
; header would be simpler but only has whole seconds, which is too coarse for a tick timer.)
HttpTimeSync() {
    global clockOffsetMs, clockState, clockInfo, clockLastOkTick
    try {
        whr := ComObject("WinHttp.WinHttpRequest.5.1")
        whr.SetTimeouts(1500, 1500, 1500, 1500)
        t1 := SysUtcMs()
        whr.Open("GET", "https://www.cloudflare.com/cdn-cgi/trace", false)
        whr.Send()
        t4 := SysUtcMs()
        if (whr.Status = 200 && RegExMatch(whr.ResponseText, "m)^ts=(\d+)(?:\.(\d+))?", &m)) {
            frac := (m[2] != "") ? Number("0." m[2]) * 1000 : 0
            serverMs := Number(m[1]) * 1000 + frac
            clockOffsetMs := serverMs + (t4 - t1) / 2 - t4
            clockState := "ok"
            clockInfo := "web ±" Round((t4 - t1) / 2) " ms"
            clockLastOkTick := A_TickCount
            return true
        }
    }
    return false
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
