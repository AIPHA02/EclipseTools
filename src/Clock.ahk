; ============================================================================
;  Atomic clock for the timers
;  Never trusts the PC clock: asks NTP servers (UDP, non-blocking) for the real
;  time, falls back to an HTTPS time check, and uses PC clock + measured offset.
;  Re-syncs every 10 minutes.
; ============================================================================
NTP_SERVERS := ["time.cloudflare.com", "time.google.com", "pool.ntp.org"]
CLOCK_RESYNC_MS := 600000
wsaReady := false
clockOffsetMs := 0                    ; atomic time minus PC clock
clockState := "none"                  ; none | syncing | ok | fail
clockInfo := ""
clockLastOkTick := 0
syncJob := ""

; call once at start-up: syncs now and then every 10 minutes
StartClockService() {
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
    if IsObject(syncJob)
        return
    syncJob := {server: 0, phase: "next", sock: 0, ip: 0, host: "", sample: 0, got: 0
              , nextAt: 0, deadline: 0, t1: 0, bestDelay: 1e12, bestOffset: 0}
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
            SetTimer(SyncStep, 0)
            syncJob := ""
            clockState := "fail"
        }
    }
}

SyncAdvance(j) {
    now := A_TickCount
    switch j.phase {
        case "next":
            j.server += 1
            if (j.server > NTP_SERVERS.Length || !NtpInitWinsock()) {
                SyncAllFailed()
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
            if (NtpSend(j.sock, j.ip) < 0) {
                SyncServerDone(j)
                return
            }
            j.deadline := now + 600
            j.phase := "wait"
        case "wait":
            buf := Buffer(48, 0)
            r := NtpRecv(j.sock, buf)
            if (r >= 48) {
                SyncUseReply(j, buf, SysUtcMs())
                j.sample += 1
                if (j.sample >= 4) {
                    SyncServerDone(j)
                } else {
                    j.nextAt := now + 120
                    j.phase := "send"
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
    } else {
        j.phase := "next"
    }
}

SyncAllFailed() {
    global syncJob, clockState
    SetTimer(SyncStep, 0)
    syncJob := ""
    if !HttpTimeSync()
        clockState := "fail"
}

; Standard NTP maths: offset = ((T2-T1) + (T3-T4)) / 2, delay = (T4-T1) - (T3-T2)
SyncUseReply(j, buf, t4) {
    b0 := NumGet(buf, 0, "UChar")
    li := b0 >> 6
    srvMode := b0 & 7
    stratum := NumGet(buf, 1, "UChar")
    if (li = 3 || stratum = 0 || (srvMode != 4 && srvMode != 5))
        return
    t2 := NtpTs(buf, 32)
    t3 := NtpTs(buf, 40)
    if (t3 <= 0)
        return
    offset := ((t2 - j.t1) + (t3 - t4)) / 2
    delay := (t4 - j.t1) - (t3 - t2)
    if (delay < -50 || delay > 3000 || Abs(offset) > 86400000)
        return
    delay := Max(delay, 0)                   ; a few ms below zero is just clock rounding
    j.got += 1
    if (delay < j.bestDelay) {
        j.bestDelay := delay
        j.bestOffset := offset
    }
}

NtpInitWinsock() {
    global wsaReady
    if wsaReady
        return true
    wsa := Buffer(512, 0)
    if (DllCall("ws2_32\WSAStartup", "UShort", 0x0202, "Ptr", wsa, "Int") != 0)
        return false
    wsaReady := true
    return true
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

NtpSend(sock, ip) {
    sa := Buffer(16, 0)
    NumPut("UShort", 2, sa, 0)               ; AF_INET
    NumPut("UChar", 0, "UChar", 123, sa, 2)  ; port 123, big-endian
    NumPut("UInt", ip, sa, 4)
    pkt := Buffer(48, 0)
    NumPut("UChar", 0x1B, pkt, 0)            ; LI 0, version 3, mode 3 (client)
    return DllCall("ws2_32\sendto", "UPtr", sock, "Ptr", pkt, "Int", 48, "Int", 0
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

; Fallback when UDP/123 is blocked: Cloudflare's trace endpoint returns "ts=<unix seconds>".
; Accuracy is about half the round-trip time.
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
    if (clockState = "syncing")
        return "syncing…"
    if (clockState = "ok")
        return "synced " clockInfo
    return (clockState = "fail") ? "sync failed" : "not synced"
}

; green = fresh sync, orange = syncing or old, red = never synced
ClockDotColor() {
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
