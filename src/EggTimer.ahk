; ============================================================================
;  Egg Timer
;  Plays a heads-up sound N seconds before your egg hatches. Eggs hatch on a
;  server tick: one fixed second of the minute (you set it). The timer counts
;  those ticks with the atomic clock (see Clock.ahk), never the PC clock.
;  Two global hotkeys (work while the game has focus) reset the cycle and set
;  "1 min left". Closing the window stops the cycle and frees the hotkeys;
;  minimize it instead.
; ============================================================================
EGG_W             := 360
EGG_DEFAULT_ALERT := 10

; settings ([General] and [Audio] in Settings.ini)
eggTickSec   := 0                     ; second of the minute at which the server ticks (0-59)
eggAlertSecs := EGG_DEFAULT_ALERT     ; heads-up this many seconds before the hatch
eggMethod    := 2                     ; 1 = Flame Body (5 ticks), 2 = Flame Body + donator (4 ticks)
eggCompact   := false                 ; compact view: only the countdown
eggTickOn    := true                  ; quiet sound on every tick before the hatch
eggResetKey  := "F2"                  ; global hotkeys ("" = none)
eggOneMinKey := "F3"

; cycle state (all times are atomic-clock UTC milliseconds)
eggRunning    := false
eggEndMs      := 0                    ; the hatch tick
eggUnsynced   := false                ; started before the first clock sync: redo it once synced
eggAlerted    := false                ; heads-up already played this cycle
eggLastTick   := -1                   ; index of the last tick we already announced
eggFlashUntil := 0                    ; show "HATCH!" until then

; window
eggGui := ""
eggFullH := 0, eggCompactH := 0
eggState := ""
eggTime := "", eggStatus := "", eggBar := "", eggBtnStop := "", eggCompactTxt := ""
eggFooter := "", eggBtnReset := "", eggBtnOneMin := ""

; ============================================================================
;  Settings
; ============================================================================
LoadEggSettings() {
    global eggTickSec, eggAlertSecs, eggMethod, eggCompact, eggTickOn, eggResetKey, eggOneMinKey

    eggMethod := (IniRead(CONFIG_FILE, "General", "CycleMode", 2) = 1) ? 1 : 2
    sec := IniRead(CONFIG_FILE, "General", "HatchSecond", 0)
    eggTickSec := IsInteger(sec) ? Min(59, Max(0, Integer(sec))) : 0
    al := IniRead(CONFIG_FILE, "General", "AlertSeconds", EGG_DEFAULT_ALERT)
    eggAlertSecs := IsInteger(al) ? Min(120, Max(1, Integer(al))) : EGG_DEFAULT_ALERT
    eggCompact := (IniRead(CONFIG_FILE, "General", "Compact", 0) = 1)
    eggTickOn := (IniRead(CONFIG_FILE, "Audio", "TickSoundOn", 1) != 0)
    eggResetKey := Trim(IniRead(CONFIG_FILE, "General", "ResetHotkey", "F2"))
    eggOneMinKey := Trim(IniRead(CONFIG_FILE, "General", "OneMinuteHotkey", "F3"))
}

SaveEggSettings() {
    try {
        IniWrite(eggMethod, CONFIG_FILE, "General", "CycleMode")
        IniWrite(eggTickSec, CONFIG_FILE, "General", "HatchSecond")
        IniWrite(eggAlertSecs, CONFIG_FILE, "General", "AlertSeconds")
        IniWrite(eggCompact ? 1 : 0, CONFIG_FILE, "General", "Compact")
        IniWrite(eggResetKey, CONFIG_FILE, "General", "ResetHotkey")
        IniWrite(eggOneMinKey, CONFIG_FILE, "General", "OneMinuteHotkey")
        IniWrite(eggTickOn ? 1 : 0, CONFIG_FILE, "Audio", "TickSoundOn")
    } catch {
        ShowTip("Couldn't write " CONFIG_FILE, 4000)
    }
}

; ============================================================================
;  Cycle logic
; ============================================================================
EggTicksTotal() => (eggMethod = 1) ? 5 : 4

; ms from `nowA` until the server clock next shows :eggTickSec
MsToNextTick(nowA) {
    into := Mod(nowA, MS_PER_MIN)
    target := eggTickSec * 1000
    return (into < target) ? target - into : MS_PER_MIN - into + target
}

; Index of the server tick we are in (one per minute, on the :eggTickSec mark).
TickIndex(nowA) => Floor((nowA - eggTickSec * 1000) / MS_PER_MIN)

; The egg hatches on the Nth upcoming server tick after you press reset.
StartEggCycle(*) {
    global eggRunning, eggEndMs, eggAlerted, eggFlashUntil, eggUnsynced, eggLastTick
    nowA := AtomicNowMs()
    eggEndMs := Round(nowA + MsToNextTick(nowA)) + (EggTicksTotal() - 1) * MS_PER_MIN   ; exact ms: ticks sit on whole seconds
    eggRunning := true
    eggAlerted := false
    eggFlashUntil := 0
    eggLastTick := TickIndex(nowA)             ; the next tick after this one gets its sound
    eggUnsynced := (clockLastOkTick = 0)
}

StopEggCycle(*) {
    global eggRunning
    eggRunning := false
}

; The egg missed its hatch: it hatches on the next server tick (at most 1 minute
; away), and the heads-up sound plays again before it.
EggOneMinuteLeft(*) {
    global eggEndMs, eggAlerted, eggFlashUntil
    if !eggRunning
        return
    nowA := AtomicNowMs()
    eggEndMs := Round(nowA + MsToNextTick(nowA))
    eggAlerted := false
    eggFlashUntil := 0
}

EggTick() {
    global eggEndMs, eggAlerted, eggFlashUntil, eggLastTick
    if !IsObject(eggGui) {
        SetTimer(EggTick, 0)
        return
    }
    if (eggRunning && eggUnsynced && clockLastOkTick != 0)
        StartEggCycle()                           ; first sync landed: re-align to the real clock
    nowA := AtomicNowMs()
    if eggRunning {
        if (eggEndMs - nowA <= 0) {              ; the egg hatched: the next cycle starts at once
            eggFlashUntil := nowA + 4000
            PlayAlertSound("hatch")
            while (eggEndMs - nowA <= 0)
                eggEndMs += EggTicksTotal() * MS_PER_MIN
            eggAlerted := false
            eggLastTick := TickIndex(nowA)             ; the hatch tick has its own sound
        }
        remain := eggEndMs - nowA
        tick := TickIndex(nowA)
        if (eggLastTick = -1) {
            eggLastTick := tick
        } else if (tick > eggLastTick) {           ; ">" so a small clock correction can't replay a tick
            eggLastTick := tick
            if (eggTickOn && remain > eggAlertSecs * 1000)       ; not on top of the heads-up
                PlayAlertSound("tick", QUIET_TICK_VOLUME)
        }
        if (remain <= eggAlertSecs * 1000 && !eggAlerted) {   ; once per cycle (reset re-arms it)
            eggAlerted := true
            PlayAlertSound("headsUp")
        }
    } else {
        eggLastTick := -1
    }
    try UpdateEggUI(nowA)
}

; ============================================================================
;  Setting handlers
; ============================================================================
OnEggTickSecond(ctrl, *) {
    global eggTickSec, eggLastTick
    v := Trim(ctrl.Value)
    if !IsInteger(v)
        return
    eggTickSec := Min(59, Max(0, Integer(v)))
    eggLastTick := -1                          ; the tick grid moved: no stray tick sound
    if (Integer(v) != eggTickSec)
        ctrl.Value := eggTickSec               ; show the clamped value
    SetTimer(SaveEggSettings, -400)
    SetTimer(RealignEggCycle, -800)            ; wait until typing stops
}

OnEggAlertSeconds(ctrl, *) {
    global eggAlertSecs
    v := Trim(ctrl.Value)
    if !IsInteger(v)
        return
    eggAlertSecs := Min(120, Max(1, Integer(v)))
    if (Integer(v) != eggAlertSecs)
        ctrl.Value := eggAlertSecs
    SetTimer(SaveEggSettings, -400)
}

OnEggFieldLeave(which, ctrl, *) {
    cur := (which = "tick") ? eggTickSec : eggAlertSecs
    if (ctrl.Value != cur)                         ; only when it differs: a rewrite would re-trigger Change
        ctrl.Value := cur
}

OnEggMethod(ctrl, *) {
    global eggMethod
    eggMethod := ctrl.Value
    SetTimer(SaveEggSettings, -400)
    if eggRunning
        StartEggCycle()
}

OnEggTickToggle(ctrl, *) {
    global eggTickOn
    eggTickOn := (ctrl.Value = 1)
    SaveEggSettings()
}

RealignEggCycle() {
    if eggRunning
        StartEggCycle()
}

; ---- global hotkeys (registered while the window is open)
EggHotkeyReset(*) {
    StartEggCycle()
    ShowTip("Egg cycle reset", 1200)
}

EggHotkeyOneMin(*) {
    if !eggRunning {
        ShowTip("Egg timer isn't running", 1500)
        return
    }
    EggOneMinuteLeft()
    ShowTip("Hatches on the next tick", 1500)
}

BindEggHotkeys() {
    bad := ""
    for slot, key in Map("eggReset", eggResetKey, "eggOneMin", eggOneMinKey) {
        cb := (slot = "eggReset") ? EggHotkeyReset : EggHotkeyOneMin
        if !BindHotkey(slot, key, cb)
            bad .= (bad = "" ? "" : ", ") "'" key "'"
    }
    if (bad != "")
        ShowTip("Hotkey " bad " can't be used (invalid or taken). Change it in the Egg Timer window.", 4500)
}

; The hotkey field was edited (applied when you leave the field).
OnEggHotkeyEdit(slot, ctrl, *) {
    global eggResetKey, eggOneMinKey
    if !IsObject(eggGui)                          ; the window is closing
        return
    key := Trim(ctrl.Value)
    old := (slot = "eggReset") ? eggResetKey : eggOneMinKey
    if (key = old)
        return
    cb := (slot = "eggReset") ? EggHotkeyReset : EggHotkeyOneMin
    if (!IsHotkeyAvailable(slot, key, cb) || !BindHotkey(slot, key, cb)) {
        ShowTip("'" key "' can't be used: not a valid hotkey, or already taken.", 3500)
        ctrl.Value := old
        return
    }
    if (slot = "eggReset")
        eggResetKey := key
    else
        eggOneMinKey := key
    SaveEggSettings()
    ShowEggHotkeyLabels()
}

; The buttons show their hotkey.
ShowEggHotkeyLabels() {
    eggBtnReset.Text := "Reset" EggKeyHint(eggResetKey)
    eggBtnOneMin.Text := "1 min left" EggKeyHint(eggOneMinKey)
}

EggKeyHint(key) {
    if (key = "")
        return ""
    return " [" (StrLen(key) > 8 ? SubStr(key, 1, 7) "…" : key) "]"
}

; Collapse to just the countdown, so the window can stay on top while breeding.
ToggleEggCompact(*) {
    global eggCompact
    eggCompact := !eggCompact
    eggCompactTxt.Text := eggCompact ? "▼ Expand" : "▲ Compact"
    eggGui.Show("NA h" (eggCompact ? eggCompactH : eggFullH))
    SetTimer(SaveEggSettings, -400)
}

CloseEggGUI(*) {
    global eggGui, eggRunning
    g := eggGui
    eggGui := ""
    eggRunning := false
    SetTimer(EggTick, 0)
    DropSoundRows("headsUp", "tick", "hatch")
    UnbindHotkey("eggReset")
    UnbindHotkey("eggOneMin")
    UntrackWindow(g)
    g.Destroy()
}

; ============================================================================
;  Window
; ============================================================================
OpenEggGUI(*) {
    global eggGui, eggState, eggTime, eggStatus, eggBar, eggBtnStop, eggBtnReset, eggBtnOneMin, eggCompactTxt
    global eggFooter, eggFullH, eggCompactH

    if IsObject(eggGui)
        return ShowWindow(eggGui)
    eggState := ""

    g := NewWindow("Egg Timer", CloseEggGUI)
    eggGui := g

    ; --- toolbar
    g.SetFont("s9 bold", "Segoe UI")
    eggCompactTxt := g.Add("Text", "x20 y12 w100 h20 c" UI_LABEL, eggCompact ? "▼ Expand" : "▲ Compact")
    eggCompactTxt.OnEvent("Click", ToggleEggCompact)
    AddPiPToggle(g, "egg", 340, 12)

    ; --- countdown (the part that stays when compact)
    g.SetFont("s40 bold", "Consolas")
    eggTime := g.Add("Text", "x20 y40 w320 h64 Center c" UI_MUTED, "-:--")
    g.SetFont("s10 norm", "Segoe UI")
    eggStatus := g.Add("Text", "x20 y104 w320 h24 +0x200 Center c" UI_MUTED, "")
    eggBar := g.Add("Progress", "x20 y136 w320 h8 -Theme -Smooth Background" UI_LINE " c" ACCENT " Range0-1000", 0)
    eggBtnReset := AddButton(g, 20, 160, 104, 32, "", StartEggCycle)
    eggBtnOneMin := AddButton(g, 132, 160, 152, 32, "", EggOneMinuteLeft)
    eggBtnStop := AddButton(g, 292, 160, 48, 32, "Stop", StopEggCycle)
    ShowEggHotkeyLabels()
    eggBtnStop.Enabled := false
    eggCompactH := 160 + 32 + 16

    ; --- settings
    y := eggCompactH
    AddSeparator(g, y, 20, 320)
    y += 16
    AddLabel(g, 20, y, 200, "Tick second")
    ed := AddEdit(g, 270, y, 70, eggTickSec, "Center Number Limit2")
    ed.OnEvent("Change", OnEggTickSecond)
    ed.OnEvent("LoseFocus", OnEggFieldLeave.Bind("tick"))
    y += 32
    AddLabel(g, 20, y, 200, "Heads-up (seconds)")
    ed := AddEdit(g, 270, y, 70, eggAlertSecs, "Center Number Limit3")
    ed.OnEvent("Change", OnEggAlertSeconds)
    ed.OnEvent("LoseFocus", OnEggFieldLeave.Bind("alert"))
    y += 32
    AddLabel(g, 20, y, 90, "Method")
    g.SetFont("s9 norm", "Segoe UI")
    ddl := g.Add("DropDownList", Format("x120 y{} w220 Choose{}", y, eggMethod)
               , ["Flame Body (5 min)", "Flame Body + donator (4 min)"])
    ddl.OnEvent("Change", OnEggMethod)
    DarkControl(ddl, "DarkMode_CFD")
    y += 32
    AddLabel(g, 20, y, 200, "Reset hotkey")
    AddEdit(g, 270, y, 70, eggResetKey, "Center").OnEvent("LoseFocus", OnEggHotkeyEdit.Bind("eggReset"))
    y += 32
    AddLabel(g, 20, y, 200, "1 min left hotkey")
    AddEdit(g, 270, y, 70, eggOneMinKey, "Center").OnEvent("LoseFocus", OnEggHotkeyEdit.Bind("eggOneMin"))
    y += 36

    ; --- sounds
    AddSeparator(g, y, 20, 320)
    y += 16
    AddVolumeRow(g, y)
    y += 32
    AddSoundRow(g, "headsUp", "Heads-up", y)
    y += 32
    AddSoundRow(g, "tick", "Tick", y, {on: eggTickOn, handler: OnEggTickToggle})
    y += 32
    AddSoundRow(g, "hatch", "Hatch", y)
    y += 36

    ; --- atomic clock
    AddSeparator(g, y, 20, 320)
    y += 16
    eggFooter := AddClockFooter(g, y)
    eggFullH := y + 24 + 16

    ShowRemembered(g, "egg", "w" EGG_W " h" (eggCompact ? eggCompactH : eggFullH))
    BindEggHotkeys()
    SetTimer(EggTick, 100)
    EggTick()
}

; ============================================================================
;  Live display: a control is only touched when its value changed
; ============================================================================
UpdateEggUI(nowA) {
    global eggState
    if !IsObject(eggGui)
        return

    total := EggTicksTotal()
    remain := eggRunning ? Max(0, eggEndMs - nowA) : 0
    secs := Ceil(remain / 1000)
    timeText := eggRunning ? Format("{}:{:02d}", secs // 60, Mod(secs, 60)) : "-:--"
    nextSecs := Ceil(MsToNextTick(nowA) / 1000)

    if !eggRunning {
        state := "idle", col := UI_MUTED, text := "Not running"
    } else if (nowA < eggFlashUntil) {
        state := "hatch", col := COL_GOOD, text := "HATCH!"
    } else if (remain <= eggAlertSecs * 1000) {
        state := "soon", col := COL_WARN, text := "Hatching soon"
    } else {
        ticksLeft := Min(total, Max(1, Ceil(remain / MS_PER_MIN)))
        state := "run", col := ACCENT
        text := Format("Tick {}/{}  ·  next {}:{:02d}", total - ticksLeft + 1, total, nextSecs // 60, Mod(nextSecs, 60))
    }

    if (state != eggState) {                       ; colours and Stop button only change with the state
        eggState := state
        eggTime.SetFont("c" col " s40 bold", "Consolas")
        eggStatus.SetFont("c" col " s10 norm", "Segoe UI")
        eggBtnStop.Enabled := eggRunning
    }
    SetIfChanged(eggTime, timeText)
    SetIfChanged(eggStatus, text)
    pos := eggRunning ? Round(1000 * (1 - remain / (total * MS_PER_MIN))) : 0
    if (eggBar.Value != pos)
        eggBar.Value := pos

    UpdateClockFooter(eggFooter, nowA)
    RefreshSoundRows()
    SyncVolumeRows()
}
