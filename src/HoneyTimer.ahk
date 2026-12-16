; ============================================================================
;  Honey Tree Timer
;  A honey tree respawns its Pokemon exactly 1 hour after you use honey. Press
;  Start when you put honey on the first tree of your route; a sound plays
;  when the hour is over (once, and the taskbar button flashes). Optionally it warns
;  a few minutes earlier. An optional global hotkey ([Honey] StartKey) does the same as
;  Start / Restart, also while the window is hidden. Uses the atomic clock. The end time is saved, so closing
;  the program does not lose a running timer; the window's X only minimizes it.
; ============================================================================
HONEY_MS := 3600000                   ; exactly one hour
HONEY_W  := 360
HONEY_WARN_MAX := 30                  ; the early warning can be set up to this many minutes ahead

honeyEnd := 0                         ; atomic UTC ms when the tree is ready (0 = idle)
honeyAlerted := false                 ; sound already played for this timer?
honeyWarnMin := 0                     ; [Honey] WarnMinutes: early warning this long before the respawn (0 = off)
honeyWarned := false                  ; early warning already given for this timer?
honeyStartKey := ""                   ; [Honey] StartKey: global hotkey for Start / Restart ("" = none)
honeyLoadPending := true              ; a saved timer is judged only after the clock has synced
honeyGui := ""
honeyCompact := false                 ; [Honey] Compact: only the countdown card
honeyCompactTxt := "", honeyFullH := 0, honeyCompactH := 0
honeyTime := "", honeyStatus := "", honeyBtnStart := "", honeyBtnClear := ""
honeyFooter := ""
honeyShown := ""                      ; what the window currently shows (skips unchanged updates)

InitHoney() {
    global honeyEnd, honeyWarnMin, honeyCompact
    e := IniRead(CONFIG_FILE, "Honey", "End", 0)
    honeyEnd := IsNumber(e) ? Number(e) : 0
    honeyCompact := (IniRead(CONFIG_FILE, "Honey", "Compact", 0) = 1)
    w := IniRead(CONFIG_FILE, "Honey", "WarnMinutes", 0)
    honeyWarnMin := IsInteger(w) ? Min(HONEY_WARN_MAX, Max(0, Integer(w))) : 0
    ApplyHoneyHotkey()
    SetTimer(HoneyTick, 500)
}

; Reads [Honey] StartKey and binds it (at start, or again after Settings.ini was edited by hand).
; A key that can't be used is left unbound and named in a tooltip; the file is not changed.
ApplyHoneyHotkey() {
    global honeyStartKey
    key := ""
    try key := Trim(IniRead(CONFIG_FILE, "Honey", "StartKey", ""))
    if !HoneyKeyUsable(key) || !BindHotkey("honeyStart", key, HoneyHotkeyStart) {
        UnbindHotkey("honeyStart")
        honeyStartKey := ""
        ShowTip("Honey hotkey '" key "' can't be used (invalid, taken, or without Ctrl/Alt/Shift/Win or an F-key). Change it in the Honey Tree Timer window.", 5000)
        return false
    }
    honeyStartKey := key
    try honeyGui["StartKey"].Value := key     ; the window may be open
    return true
}

; The key must be free, valid, and safe to grab everywhere: it needs a modifier (^ ! + #) or is F1..F24,
; so a plain letter never stops working in chat or in other programs. "" (no hotkey) is fine.
HoneyKeyUsable(key) {
    if (key = "")
        return true
    RegExMatch(key, "^([#!^+<>*~$]*)(.*)$", &m)
    if !(RegExMatch(m[1], "[#!^+]") || RegExMatch(m[2], "i)^F([1-9]|1\d|2[0-4])$"))
        return false
    return !MediaKeyClash(key) && IsHotkeyAvailable("honeyStart", key, HoneyHotkeyStart)
}

; The hotkey: same as the Start / Restart button, with a tip because the window may be hidden.
HoneyHotkeyStart(*) {
    restart := HoneyTimerRunning()
    HoneyStart()
    ShowTip(restart ? "Honey timer restarted (1:00:00)" : "Honey timer started (1:00:00)", 2000)
}

; The "Start key" field (applied when you leave the field, like the Egg Timer's hotkey fields).
OnHoneyKeyEdit(ctrl, *) {
    global honeyStartKey
    key := Trim(ctrl.Value)
    if (key = honeyStartKey)
        return
    if (!HoneyKeyUsable(key) || !BindHotkey("honeyStart", key, HoneyHotkeyStart)) {
        ShowTip("'" key "' can't be used: not a valid hotkey, already taken, or without Ctrl/Alt/Shift/Win or an F-key.", 4500)
        ctrl.Value := honeyStartKey
        return
    }
    honeyStartKey := key
    try {
        IniWrite(key, CONFIG_FILE, "Honey", "StartKey")
    } catch {
        ShowTip("Couldn't write " CONFIG_FILE, 4000)
    }
}

; True while a timer is counting down (the launcher asks before exiting).
HoneyTimerRunning() => (honeyEnd > 0 && AtomicNowMs() < honeyEnd)

; [Honey] End in Settings.ini. Every change of honeyEnd saves it at once.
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
; Both buttons settle the timer for good: the check of a saved timer at the first sync must not undo them.
HoneyStart(*) {
    global honeyEnd, honeyAlerted, honeyWarned, honeyLoadPending
    honeyLoadPending := false
    honeyEnd := Round(AtomicNowMs() + HONEY_MS)
    honeyAlerted := false
    honeyWarned := false
    SaveHoney()
    HoneyRefresh()
}

HoneyClear(*) {
    global honeyEnd, honeyAlerted, honeyWarned, honeyLoadPending
    honeyLoadPending := false
    honeyEnd := 0
    honeyAlerted := false
    honeyWarned := false
    SaveHoney()
    HoneyRefresh()
}

HoneyTick() {
    global honeyLoadPending, honeyAlerted, honeyWarned, honeyEnd
    nowA := AtomicNowMs()
    if honeyLoadPending {
        if (clockLastOkTick = 0 && (clockState = "none" || clockState = "syncing")) {
            HoneyRefresh(nowA)
            return                          ; wait for the first clock sync
        }
        honeyLoadPending := false
        if (honeyEnd > nowA + HONEY_MS + 60000) { ; more than an hour ahead: a hand-edited or broken value
            honeyEnd := 0
            SaveHoney()
        }
        honeyAlerted := (honeyEnd > 0 && honeyEnd <= nowA)   ; ended while the program was closed: no replay
        honeyWarned := (honeyEnd > 0 && honeyEnd - nowA <= honeyWarnMin * MS_PER_MIN)   ; ...nor a past warning
    }
    if (honeyEnd > 0 && !honeyAlerted && honeyEnd <= nowA) {
        honeyAlerted := true
        honeyWarned := true
        PlayAlertSound("honey")
        FlashTaskbar(honeyGui)
        ShowTip("Honey tree is ready!", 6000)
    } else if (honeyWarnMin > 0 && honeyEnd > nowA && !honeyWarned
               && honeyEnd - nowA <= honeyWarnMin * MS_PER_MIN) {
        honeyWarned := true                 ; once per run
        PlayAlertSound("honey")
        FlashTaskbar(honeyGui)
        ShowTip("Honey tree respawns in " Ceil((honeyEnd - nowA) / MS_PER_MIN) " min.", 5000)
    }
    HoneyRefresh(nowA)
}

; The "Warn" field: whole minutes, clamped to 0..HONEY_WARN_MAX. An empty field counts as 0 while typing.
OnHoneyWarnEdit(ctrl, *) {
    global honeyWarnMin, honeyWarned
    t := Trim(ctrl.Text)
    n := IsInteger(t) ? Integer(t) : 0
    honeyWarnMin := Min(HONEY_WARN_MAX, Max(0, n))
    if (t != "" && IsInteger(t) && n > HONEY_WARN_MAX)
        ctrl.Text := honeyWarnMin               ; show the clamped value right away
    ; a warning point that is already behind us must not fire the moment the number is typed
    honeyWarned := (honeyEnd > 0 && honeyEnd - AtomicNowMs() <= honeyWarnMin * MS_PER_MIN)
    SetTimer(SaveHoneyWarn, -300)               ; wait until typing stops
}

SaveHoneyWarn() {
    try IniWrite(honeyWarnMin, CONFIG_FILE, "Honey", "WarnMinutes")
}

OnHoneyWarnLeave(ctrl, *) {                     ; leaving the field: show the value that is really used
    if (ctrl.Text != honeyWarnMin)
        ctrl.Text := honeyWarnMin
}

; ============================================================================
;  Window
; ============================================================================
OpenHoneyGUI(*) {
    global honeyGui, honeyShown, honeyTime, honeyStatus, honeyBtnStart, honeyBtnClear, honeyFooter
    global honeyCompactTxt, honeyFullH, honeyCompactH

    if IsObject(honeyGui)
        return ShowWindow(honeyGui)
    honeyShown := ""

    g := NewWindow("Honey Tree Timer", CloseHoneyGUI)
    CanvasStart(g, HONEY_W)                ; first: the cards are drawn behind every control

    ; --- toolbar, on the ground above the cards (same places as in the Egg Timer)
    honeyCompactTxt := AddCompactToggle(g, honeyCompact, ToggleHoneyCompact)
    AddPiPToggle(g, "honey", 340, 10)

    ; --- the countdown card (the part that stays when compact)
    card := CanvasCard(g, 36)
    g.SetFont("s40 w300", UI_FONT)
    honeyTime := g.Add("Text", "x20 y44 w320 h64 Center c" UI_MUTED, "1:00:00")
    g.SetFont("s10 norm", UI_FONT)
    honeyStatus := g.Add("Text", "x20 y108 w320 h24 +0x200 Center c" UI_MUTED, "")
    ; Start fills the card from its left edge, Clear ends on its right edge
    honeyBtnStart := AddButton(g, 20, 144, 208, 36, "Start", HoneyStart, "s10 w600", "primary")
    honeyBtnClear := AddButton(g, 236, 144, 104, 36, "Clear", HoneyClear, "s10 w600")
    y := 144 + 36
    AddMediaStrip(g, y + 12)              ; music controls, also in the compact view (same gaps as the Egg Timer)
    y += 12 + 28
    card.h := y + 8 - card.y
    honeyCompactH := y + 8 + 10           ; compact: the countdown card and the ground below it

    ; --- alert settings (rows 36 apart with hairlines, like the Egg Timer)
    y += 8 + 10
    AddSection(g, y, "Hotkey and alert")
    y += 18
    card := CanvasCard(g, y)
    y += 8
    AddLabel(g, 20, y, 70, "Start key")
    AddHint(g, 98, y, 164, "F-key, or Ctrl/Alt + key").Opt("Right")
    key := AddEdit(g, 270, y, 70, honeyStartKey, "Center vStartKey")
    key.OnEvent("LoseFocus", OnHoneyKeyEdit)
    key.Visible := !honeyCompact           ; cut off in compact view: Tab must not reach it there
    y := HoneyRowGap(g, y)
    AddLabel(g, 20, y, 70, "Warn")
    hint := AddHint(g, 98, y, 164, "minutes before · 0 = off")
    hint.Opt("Right")                      ; sits right next to its field
    warn := AddEdit(g, 270, y, 70, honeyWarnMin, "Number Center Limit2 vWarn")
    warn.OnEvent("Change", OnHoneyWarnEdit)
    warn.OnEvent("LoseFocus", OnHoneyWarnLeave)
    warn.Visible := !honeyCompact          ; cut off in compact view: Tab must not reach it there
    y := HoneyRowGap(g, y)
    AddVolumeRow(g, y)
    y := HoneyRowGap(g, y)
    AddSoundRow(g, "honey", "Alert", y)
    y += 24 + 8
    card.h := y - card.y

    ; --- atomic clock
    y += 10
    AddSection(g, y, "Atomic clock")
    y += 18
    card := CanvasCard(g, y)
    y += 8
    honeyFooter := AddClockFooter(g, y)
    y += 24 + 8
    card.h := y - card.y
    y += 10

    honeyGui := g                         ; only now can the 500 ms tick touch the window
    CanvasFinish(g, y)
    honeyFullH := y
    ShowRemembered(g, "honey", "w" HONEY_W " h" (honeyCompact ? honeyCompactH : honeyFullH))
    CanvasPaint(g)
    HoneyRefresh()
}

; Next row of a card: a hairline 4 px below this 24 px row, the next row 36 px below this one.
HoneyRowGap(g, y) {
    AddSeparator(g, y + 28, 20, 320)
    return y + 36
}

; Compact: the window is cut off below the countdown card.
ToggleHoneyCompact(*) {
    global honeyCompact
    honeyCompact := !honeyCompact
    honeyCompactTxt.Text := CompactLabel(honeyCompact)
    honeyGui["Warn"].Visible := !honeyCompact
    honeyGui["StartKey"].Visible := !honeyCompact
    honeyGui.Show("NA h" (honeyCompact ? honeyCompactH : honeyFullH))
    try IniWrite(honeyCompact ? 1 : 0, CONFIG_FILE, "Honey", "Compact")
}

; The X hides the window: it leaves the taskbar, but the timer and its alert keep working; the launcher
; button brings it back. Returning 1 stops AutoHotkey from destroying the window.
CloseHoneyGUI(g, *) {
    try g.Hide()
    if (honeyEnd > 0 && !honeyAlerted)
        ShowTip("Honey timer keeps running.", 3000)
    return 1
}

HoneyRefresh(nowA := 0) {
    global honeyShown
    if !IsObject(honeyGui) || !WindowDrawn(honeyGui)
        return                                   ; nothing to redraw while hidden or minimized
    if !nowA
        nowA := AtomicNowMs()

    if (honeyEnd <= 0) {
        state := "idle", col := UI_MUTED, text := "1:00:00", status := "Not running"
    } else if (honeyEnd <= nowA) {
        state := "ready", col := COL_GOOD, text := "READY", status := "Respawned at " LocalClockStr(honeyEnd)
    } else {
        secs := Ceil((honeyEnd - nowA) / 1000)
        state := "run", col := ACCENT
        text := Format("{}:{:02d}:{:02d}", secs // 3600, Mod(secs // 60, 60), Mod(secs, 60))
        status := "Respawns at " LocalClockStr(honeyEnd)
    }

    if (state != honeyShown) {                   ; colours and buttons only change with the state
        honeyShown := state
        honeyTime.SetFont("c" (state = "run" ? UI_TEXT : col) " s40 w300", UI_FONT)
        honeyStatus.SetFont("c" col " s10 norm", UI_FONT)
        honeyBtnStart.Text := (state = "run") ? "Restart" : "Start"
        SetButtonEnabled(honeyBtnClear, state != "idle")
    }
    SetIfChanged(honeyTime, text)
    SetIfChanged(honeyStatus, status)
    UpdateClockFooter(honeyFooter, nowA)
    RefreshSoundRows()
    SyncVolumeRows()
}
