; ============================================================================
;  Honey Tree Timer
;  A honey tree respawns its Pokemon exactly 1 hour after you use honey. Press
;  Start when you put honey on the first tree of your route; a sound plays
;  when the hour is over. Uses the atomic clock. The end time is saved, so
;  closing the window (or the program) does not lose a running timer.
; ============================================================================
HONEY_MS := 3600000                   ; exactly one hour
HONEY_W  := 360

honeyEnd := 0                         ; atomic UTC ms when the tree is ready (0 = idle)
honeyAlerted := false                 ; sound already played for this timer?
honeyLoadPending := true              ; a saved timer is judged only after the clock has synced
honeyGui := ""
honeyTime := "", honeyStatus := "", honeyBtnStart := "", honeyBtnClear := ""
honeyFooter := ""
honeyShown := ""                      ; what the window currently shows (skips unchanged updates)

InitHoney() {
    global honeyEnd
    OnExit(SaveHoneyOnExit)
    e := IniRead(CONFIG_FILE, "Honey", "End", 0)
    honeyEnd := IsNumber(e) ? Number(e) : 0
    SetTimer(HoneyTick, 500)
}

SaveHoneyOnExit(*) {
    SaveHoney()
    return 0
}

; [Honey] End in Settings.ini
SaveHoney() {
    try {
        IniWrite(Round(honeyEnd), CONFIG_FILE, "Honey", "End")
    } catch {
        ShowTip("Couldn't write " CONFIG_FILE, 4000)
    }
}

; ============================================================================
;  Timer
; ============================================================================
HoneyStart(*) {
    global honeyEnd, honeyAlerted
    honeyEnd := Round(AtomicNowMs() + HONEY_MS)
    honeyAlerted := false
    SaveHoney()
    HoneyRefresh()
}

HoneyClear(*) {
    global honeyEnd, honeyAlerted
    honeyEnd := 0
    honeyAlerted := false
    SaveHoney()
    HoneyRefresh()
}

HoneyTick() {
    global honeyLoadPending, honeyAlerted
    nowA := AtomicNowMs()
    if honeyLoadPending {
        if (clockLastOkTick = 0 && (clockState = "none" || clockState = "syncing")) {
            HoneyRefresh(nowA)
            return                          ; wait for the first clock sync
        }
        honeyLoadPending := false
        honeyAlerted := (honeyEnd > 0 && honeyEnd <= nowA)   ; ended while the program was closed: no replay
    }
    if (honeyEnd > 0 && !honeyAlerted && honeyEnd <= nowA) {
        honeyAlerted := true
        PlayAlertSound("honey")
        ShowTip("Honey tree is ready!", 6000)
    }
    HoneyRefresh(nowA)
}

; ============================================================================
;  Window
; ============================================================================
OpenHoneyGUI(*) {
    global honeyGui, honeyShown, honeyTime, honeyStatus, honeyBtnStart, honeyBtnClear, honeyFooter

    if IsObject(honeyGui)
        return ShowWindow(honeyGui)
    honeyShown := ""

    g := NewWindow("Honey Tree Timer", CloseHoneyGUI)
    AddPiPToggle(g, "honey", 340, 12)

    g.SetFont("s40 bold", "Consolas")
    honeyTime := g.Add("Text", "x20 y40 w320 h62 Center c" UI_MUTED, "1:00:00")
    g.SetFont("s10 norm", "Segoe UI")
    honeyStatus := g.Add("Text", "x20 y104 w320 h20 Center c" UI_MUTED, "")
    honeyBtnStart := AddButton(g, 20, 140, 210, 32, "Start", HoneyStart, "s10 bold")
    honeyBtnClear := AddButton(g, 238, 140, 102, 32, "Clear", HoneyClear, "s10 bold")

    y := 188
    AddSeparator(g, y, 20, 320)
    y += 16
    AddVolumeRow(g, y)
    y += 32
    AddSoundRow(g, "honey", "Alert", y)
    y += 36

    AddSeparator(g, y, 20, 320)
    y += 16
    honeyFooter := AddClockFooter(g, y)

    honeyGui := g                         ; only now can the 500 ms tick touch the window
    ShowRemembered(g, "honey", "w" HONEY_W " h" (y + 24 + 16))
    HoneyRefresh()
}

; Closing the window keeps a running timer alive in the background.
CloseHoneyGUI(*) {
    global honeyGui
    g := honeyGui
    honeyGui := ""
    DropSoundRows("honey")
    UntrackWindow(g)
    g.Destroy()
    if (honeyEnd > 0 && !honeyAlerted)
        ShowTip("Honey timer keeps running in the background.", 3000)
}

HoneyRefresh(nowA := 0) {
    global honeyShown
    if !IsObject(honeyGui)
        return
    if !nowA
        nowA := AtomicNowMs()

    if (honeyEnd <= 0) {
        state := "idle", col := UI_MUTED, text := "1:00:00", status := "Not running"
    } else if (honeyEnd <= nowA) {
        state := "ready", col := COL_GOOD, text := "READY", status := "Respawned"
    } else {
        secs := Ceil((honeyEnd - nowA) / 1000)
        state := "run", col := ACCENT
        text := Format("{}:{:02d}:{:02d}", secs // 3600, Mod(secs // 60, 60), Mod(secs, 60))
        status := "Respawns at " LocalClockStr(honeyEnd)
    }

    if (state != honeyShown) {                   ; colours and buttons only change with the state
        honeyShown := state
        honeyTime.SetFont("c" col " s40 bold", "Consolas")
        honeyStatus.SetFont("c" col " s10 norm", "Segoe UI")
        honeyBtnStart.Text := (state = "run") ? "Restart" : "Start"
        honeyBtnClear.Enabled := (state != "idle")
    }
    SetIfChanged(honeyTime, text)
    SetIfChanged(honeyStatus, status)
    UpdateClockFooter(honeyFooter, nowA)
    RefreshSoundRows()
    SyncVolumeRows()
}
