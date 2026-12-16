; ============================================================================
;  Egg Timer
;  Plays a heads-up sound N seconds before your egg hatches. Eggs hatch on a
;  server tick: one fixed second of the minute (you set it). The timer counts
;  those ticks with the atomic clock (see Clock.ahk), never the PC clock.
;  Two global hotkeys (work while the game has focus, bound at program start)
;  restart the cycle and set "Missed tick". Closing the window only hides it: the
;  cycle and the hotkeys keep running until you press Stop or exit the program.
; ============================================================================
EGG_W             := 360
EGG_DEFAULT_ALERT := 10

; settings ([General] and [Audio] in Settings.ini)
eggTickSec   := 0                     ; second of the minute at which the server ticks (0-59)
eggTickSet   := false                 ; false until the user has entered it (or an old Settings.ini has it)
eggAlertSecs := EGG_DEFAULT_ALERT     ; heads-up this many seconds before the hatch
eggMethod    := 2                     ; 1 = Flame Body (5 ticks), 2 = Flame Body + donator (4 ticks)
eggCompact   := false                 ; compact view: only the countdown
eggTickOn    := true                  ; quiet sound on every tick before the hatch
eggResetKey  := "F2"                  ; global hotkeys ("" = none)
eggOneMinKey := "F3"

; cycle state (all times are atomic-clock UTC milliseconds)
eggRunning    := false
eggEndMs      := 0                    ; the hatch tick
eggCycleMs    := 1                    ; length of the current cycle (start, Missed tick or hatch to eggEndMs), for the bar
eggUnsynced   := false                ; started before the first clock sync: redo it once synced
eggStartTick  := 0                    ; when the cycle started, as A_TickCount: a PC clock change or a sync can't move it
eggAlerted    := false                ; heads-up already played this cycle
eggLastTick   := 0                    ; index of the last tick we already announced (set when a cycle starts)
eggFlashUntil := 0                    ; show "HATCH!" until then
eggHatched    := 0                    ; hatches counted (saved as eggs in [Egg] HatchedEggs)
EGGS_PER_HATCH := 8                   ; the incubator always hatches 8 eggs at once
eggGoal       := 600                  ; your goal in eggs (0 = off), set in the Cycle card
eggGoalWarnings := 2                  ; warnings before the goal: one per hatch, 1..N hatches before it (0 = none)
eggGoalWarned := 0                    ; how many of those warnings already played for this goal
eggGoalEdit   := ""
eggNoteUntil  := 0                    ; the "2 egg hatches left" note in the compact view shows until then (A_TickCount)
eggNoteText   := ""
eggHotkeysBound := false              ; the two hotkeys are bound once (at start or when the window opens)
eggResetArmed := false                ; Reset was clicked once at 16+ eggs: the next click resets
eggTickFromPc := false                ; the tick second was taken from the PC clock before the first sync (see EggTick)
eggResetFocused := false              ; the Reset button has the keyboard focus (drawn like hover)

; window
eggGui := ""
eggFullH := 0, eggCompactH := 0
eggState := ""
eggTime := "", eggStatus := "", eggBar := "", eggBtnStop := "", eggCompactTxt := ""
eggFooter := "", eggBtnReset := "", eggBtnOneMin := ""
eggTickEdit := "", eggHatchTxt := "", eggCountTop := "", eggResetBtn := ""

; ============================================================================
;  Settings
; ============================================================================
LoadEggSettings() {
    global eggTickSec, eggTickSet, eggAlertSecs, eggMethod, eggCompact, eggTickOn, eggResetKey, eggOneMinKey, eggGoal, eggGoalWarnings
    global eggHatched

    eggMethod := (IniRead(CONFIG_FILE, "General", "CycleMode", 2) = 1) ? 1 : 2
    sec := IniRead(CONFIG_FILE, "General", "HatchSecond", "")      ; missing = the user hasn't set it yet
    eggTickSet := IsInteger(sec)
    eggTickSec := eggTickSet ? Min(59, Max(0, Integer(sec))) : 0
    al := IniRead(CONFIG_FILE, "General", "AlertSeconds", EGG_DEFAULT_ALERT)
    eggAlertSecs := IsInteger(al) ? Min(120, Max(1, Integer(al))) : EGG_DEFAULT_ALERT
    eggCompact := (IniRead(CONFIG_FILE, "General", "Compact", 0) = 1)
    eggTickOn := (IniRead(CONFIG_FILE, "Audio", "TickSoundOn", 1) != 0)
    eggResetKey := Trim(IniRead(CONFIG_FILE, "General", "ResetHotkey", "F2"))
    eggOneMinKey := Trim(IniRead(CONFIG_FILE, "General", "OneMinuteHotkey", "F3"))
    goal := IniRead(CONFIG_FILE, "General", "GoalEggs", 600)
    eggGoal := IsInteger(goal) ? Min(9999, Max(0, Integer(goal))) : 600
    warnings := IniRead(CONFIG_FILE, "General", "GoalWarnings", 2)
    eggGoalWarnings := IsInteger(warnings) ? Min(5, Max(0, Integer(warnings))) : 2
    eggs := IniRead(CONFIG_FILE, "Egg", "HatchedEggs", 0)        ; stored in eggs, counted in hatches of 8
    eggHatched := IsInteger(eggs) ? Min(124999, Max(0, Integer(eggs) // EGGS_PER_HATCH)) : 0
    EggGoalRearm()                             ; warnings already passed at start don't play again
}

SaveEggSettings() {
    try {
        IniWrite(eggMethod, CONFIG_FILE, "General", "CycleMode")
        if eggTickSet                              ; an unset tick second must stay unset in the file
            IniWrite(eggTickSec, CONFIG_FILE, "General", "HatchSecond")
        IniWrite(eggAlertSecs, CONFIG_FILE, "General", "AlertSeconds")
        IniWrite(eggCompact ? 1 : 0, CONFIG_FILE, "General", "Compact")
        IniWrite(eggResetKey, CONFIG_FILE, "General", "ResetHotkey")
        IniWrite(eggOneMinKey, CONFIG_FILE, "General", "OneMinuteHotkey")
        IniWrite(eggGoal, CONFIG_FILE, "General", "GoalEggs")
        IniWrite(eggGoalWarnings, CONFIG_FILE, "General", "GoalWarnings")
        IniWrite(eggTickOn ? 1 : 0, CONFIG_FILE, "Audio", "TickSoundOn")
        IniWrite(EggCount(), CONFIG_FILE, "Egg", "HatchedEggs")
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
    global eggRunning, eggEndMs, eggCycleMs, eggAlerted, eggFlashUntil, eggUnsynced, eggLastTick, eggStartTick
    nowA := AtomicNowMs()
    eggStartTick := A_TickCount                ; a later sync re-aligns from this moment
    eggEndMs := Round(nowA + MsToNextTick(nowA)) + (EggTicksTotal() - 1) * MS_PER_MIN   ; exact ms: ticks sit on whole seconds
    eggCycleMs := eggEndMs - nowA
    eggRunning := true
    eggAlerted := false
    eggFlashUntil := 0
    eggLastTick := TickIndex(nowA)             ; the next tick after this one gets its sound
    eggUnsynced := ClockNeverSynced()
    SetTimer(EggTick, 100)                     ; a hotkey can start it before the window was ever opened
}

StopEggCycle(*) {
    global eggRunning
    eggRunning := false
}

; The egg missed its hatch: it hatches on the next server tick (at most 1 minute
; away), and the heads-up sound plays again before it.
EggOneMinuteLeft(*) {
    global eggEndMs, eggCycleMs, eggAlerted, eggFlashUntil, eggStartTick, eggHatched, eggNoteUntil, eggNoteText
    if !eggRunning
        return
    nowA := AtomicNowMs()
    if (nowA < eggFlashUntil) {                ; "HATCH!" was showing but the egg didn't hatch: don't count it
        eggHatched := Max(0, eggHatched - 1)
        SetTimer(PlayGoalWarning, 0)           ; a goal warning for that hatch must not play either
        eggNoteUntil := 0, eggNoteText := ""
        EggGoalRearm()
        SetTimer(SaveEggSettings, -400)
    }
    eggEndMs := Round(nowA + MsToNextTick(nowA))
    eggCycleMs := eggEndMs - nowA
    ; a cycle start that puts the hatch on this next tick, for any later re-alignment
    eggStartTick := A_TickCount - (EggTicksTotal() - 1) * MS_PER_MIN
    eggAlerted := false
    eggFlashUntil := 0
}

EggTick() {
    global eggEndMs, eggCycleMs, eggStartTick, eggAlerted, eggFlashUntil, eggLastTick, eggHatched, eggGoalWarned, eggGoalWarnings, eggGoal, eggNoteText, eggNoteUntil
    if (eggRunning && eggUnsynced && !ClockNeverSynced())
        RealignEggCycle()                         ; the first sync landed: re-align to the real clock
    if (eggTickFromPc && !ClockNeverSynced())  ; the first sync landed: the PC clock's error is known now
        EggFixTickFromPc()
    nowA := AtomicNowMs()
    if eggRunning {
        if (eggEndMs - nowA <= 0) {              ; the egg hatched: the next cycle starts at once
            if (nowA - eggEndMs <= 30000) {      ; recent hatch: sound; long past (sleep, freeze): move on silently
                eggFlashUntil := nowA + 4000
                eggHatched += 1
                SetTimer(SaveEggSettings, -400)
                PlayAlertSound("hatch")
                try FlashTaskbar(eggGui)
                passed := EggGoalPassed()
                if (passed > eggGoalWarned) {        ; a new warning point was reached (skipped ones count as passed)
                    eggGoalWarned := passed
                    eggNoteText := EggHatchesLeftText()
                    eggNoteUntil := A_TickCount + 8000
                    SetTimer(PlayGoalWarning, -2000)   ; after the hatch sound, so the two don't overlap
                }
            }
            while (eggEndMs - nowA <= 0)
                eggEndMs += EggTicksTotal() * MS_PER_MIN
            eggCycleMs := EggTicksTotal() * MS_PER_MIN
            ; the new cycle started on the last hatch tick: a later re-align counts from there (+500 ms:
            ; just after it, so it isn't counted again). Before the first sync that tick is only a guess
            ; on the PC clock: keep the real start, the re-align then counts whole cycles from it.
            if !eggUnsynced
                eggStartTick := A_TickCount - (nowA - (eggEndMs - eggCycleMs + 500))
            eggAlerted := false
            eggLastTick := TickIndex(nowA)             ; the hatch tick has its own sound
        }
        remain := eggEndMs - nowA
        tick := TickIndex(nowA)
        if (tick > eggLastTick) {                  ; ">" so a small clock correction can't replay a tick
            eggLastTick := tick
            ; only right after the tick (not one missed in sleep), and not on top of the heads-up
            if (eggTickOn && Mod(nowA - eggTickSec * 1000, MS_PER_MIN) < 2000
                && Abs(remain - eggAlertSecs * 1000) > 1500)
                PlayAlertSound("tick")
        }
        if (remain <= eggAlertSecs * 1000 && !eggAlerted) {   ; once per cycle (reset re-arms it)
            eggAlerted := true
            PlayAlertSound("headsUp")
            try FlashTaskbar(eggGui)
        }
    }
    if WindowDrawn(eggGui)                         ; a hidden or minimized window needs no redraw (next tick catches up)
        try UpdateEggUI(nowA)
}

; "Hatched now" pressed before the first sync took the tick second from the PC clock. The sync says how far
; the PC clock is off: move the second by that, so it is right without pressing the button again.
EggFixTickFromPc() {
    global eggTickSec, eggTickFromPc, eggLastTick
    eggTickFromPc := false
    shift := Round(clockOffsetMs / 1000)
    if (shift = 0)
        return
    eggTickSec := Mod(Mod(eggTickSec + shift, 60) + 60, 60)
    try eggTickEdit.Value := eggTickSec
    eggLastTick := TickIndex(AtomicNowMs())    ; the tick grid moved: no stray tick sound
    SaveEggSettings()
    SetTimer(RealignEggCycle, -800)
    ShowTip(Format("Clock synced: tick second corrected to :{:02d}", eggTickSec), 4000)
}

; ============================================================================
;  Setting handlers
; ============================================================================
OnEggTickSecond(ctrl, *) {
    global eggTickSec, eggTickSet, eggLastTick, eggTickFromPc
    v := Trim(ctrl.Value)
    if !IsInteger(v)
        return
    eggTickSec := Min(59, Max(0, Integer(v)))
    eggTickSet := true
    eggTickFromPc := false                     ; typed by hand: not to be corrected
    eggLastTick := TickIndex(AtomicNowMs())    ; the tick grid moved: no stray tick sound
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
    cur := (which = "tick") ? (eggTickSet ? eggTickSec : "") : eggAlertSecs
    if (ctrl.Value != cur)                         ; only when it differs: a rewrite would re-trigger Change
        ctrl.Value := cur
}

OnEggMethod(ctrl, *) {
    global eggMethod
    eggMethod := ctrl.Value
    SetTimer(SaveEggSettings, -400)
    RealignEggCycle()
}

OnEggTickToggle(ctrl, *) {
    global eggTickOn
    eggTickOn := (ctrl.Value = 1)
    SaveEggSettings()
}

; Re-computes the hatch from the moment the cycle was started (not from now), so a late first sync,
; a new tick second or a new method keeps the ticks that already passed. Plays no sound.
RealignEggCycle() {
    global eggEndMs, eggCycleMs, eggAlerted, eggLastTick, eggUnsynced
    eggUnsynced := eggUnsynced && ClockNeverSynced()   ; still waiting for the first sync: keep the re-align
    if !eggRunning
        return
    nowA := AtomicNowMs()
    startA := AtomicNowMs() - (A_TickCount - eggStartTick)   ; the start, on the atomic clock as it is known now
    endMs := Round(startA + MsToNextTick(startA)) + (EggTicksTotal() - 1) * MS_PER_MIN
    while (endMs <= nowA)                      ; whole cycles that already passed
        endMs += EggTicksTotal() * MS_PER_MIN
    ; the bar keeps its start: the cycle grows or shrinks by the moved end (at most one full cycle)
    eggCycleMs := Min(EggTicksTotal() * MS_PER_MIN, Max(endMs - nowA, eggCycleMs + endMs - eggEndMs))
    eggEndMs := endMs
    eggAlerted := (endMs - nowA <= eggAlertSecs * 1000)   ; already inside the heads-up: no late alert
    eggLastTick := TickIndex(nowA)
}

; The player presses this the moment an egg hatches: that second of the minute is the tick second.
OnEggHatchedNow(*) {
    global eggTickSec, eggTickSet, eggTickFromPc
    ; wait only for the first sync attempt; after a failed one (offline) every retry is "syncing" again,
    ; so waiting for that would refuse forever: the PC clock is used then
    attempted := ""
    try attempted := ClockAttempted()          ; in Clock.ahk; older builds: fall back to the state check
    if (attempted = "")
        attempted := !((clockState = "none" || clockState = "syncing") && clockLastOkTick = 0)
    if !attempted {
        ShowTip("Clock not synced yet. Try again in a moment.", 2500)
        return
    }
    eggTickSec := Mod(Floor((AtomicNowMs() - 500) / 1000), 60)   ; -500 ms: the reaction time
    eggTickSet := true
    try eggTickEdit.Value := eggTickSec
    SaveEggSettings()
    if eggRunning
        StartEggCycle()
    eggTickFromPc := ClockNeverSynced()        ; corrected when the first sync lands (EggTick)
    note := eggTickFromPc ? " (PC clock, offline)" : ""
    ShowTip(Format("Tick second set to :{:02d}", eggTickSec) note, note = "" ? 2000 : 3500)
}

; At 16 eggs or more the first click asks "Sure?" for 3 s and a second click resets (no dialog box).
OnEggHatchReset(*) {
    global eggHatched, eggResetArmed, eggNoteUntil, eggNoteText
    if (EggCount() >= 2 * EGGS_PER_HATCH && !eggResetArmed) {
        eggResetArmed := true
        try eggResetBtn.Text := "Sure?"
        SetTimer(EggResetDisarm, -3000)
        return
    }
    EggResetDisarm()
    eggHatched := 0
    eggNoteUntil := 0, eggNoteText := ""
    SetTimer(PlayGoalWarning, 0)
    EggGoalRearm()
    SetTimer(SaveEggSettings, -400)
    try SetIfChanged(eggHatchTxt, "Hatched: " EggCountText())
    try SetIfChanged(eggCountTop, EggTopText())
}

EggResetDisarm() {
    global eggResetArmed
    SetTimer(EggResetDisarm, 0)
    eggResetArmed := false
    try eggResetBtn.Text := "Reset"
}

; The Reset button is a flat (text) button: with the keyboard focus on it, Space or Enter clicks it.
EggResetKeyDown(wParam, lParam, msg, hwnd) {
    if (!IsObject(eggResetBtn) || hwnd != eggResetBtn.Hwnd || (wParam != 0x20 && wParam != 0x0D))
        return
    if (!(lParam & 0x40000000) && !eggCompact)   ; not the auto-repeat of a held key, and not in the compact view
        OnEggHatchReset()                       ;   (the button is cut off there: Tab can still reach it)
    return 0
}

EggCount() => eggHatched * EGGS_PER_HATCH
; The egg count at which warning n (1 = the first, furthest from the goal) plays.
; With 2 warnings: n=1 is 2 hatches (16 eggs) before the goal, n=2 is 1 hatch before it.
EggGoalWarnAt(n) => eggGoal - (eggGoalWarnings - n + 1) * EGGS_PER_HATCH

; How many warnings are behind us at the current count. A point at 0 eggs or less (a small goal with many
; warnings) or at the goal itself never plays: it counts as passed from the start. The points rise with n.
EggGoalPassed() {
    passed := 0
    if (eggGoal > 0)
        Loop eggGoalWarnings {
            at := EggGoalWarnAt(A_Index)
            if (at <= 0 || at >= eggGoal || EggCount() >= at)
                passed := A_Index
        }
    return passed
}

; Sets how many warnings have already played for the current count (after a reset, a changed goal or
; setting, an undone hatch, or at start), so each one is played once and only when its point is passed.
EggGoalRearm() {
    global eggGoalWarned
    eggGoalWarned := EggGoalPassed()
}

PlayGoalWarning() => PlayAlertSound("headsUp")
EggHatchesLeftText() {
    n := Max(1, Ceil((eggGoal - EggCount()) / EGGS_PER_HATCH))
    return n = 1 ? "1 egg hatch left" : n " egg hatches left"
}

; The warnings field was edited (applied when you leave the field). 0 = no warnings, 5 at most.
OnEggWarningsEdit(ctrl, *) {
    global eggGoalWarnings
    v := Trim(ctrl.Value)
    if (!IsInteger(v) || Integer(v) < 0 || Integer(v) > 5) {
        ctrl.Value := eggGoalWarnings          ; empty or out of range: keep the old number
        return
    }
    if (Integer(v) = eggGoalWarnings)
        return
    eggGoalWarnings := Integer(v)
    EggGoalRearm()
    SetTimer(SaveEggSettings, -400)
}

; The goal field was edited (applied when you leave the field). 0 = off.
OnEggGoalEdit(ctrl, *) {
    global eggGoal
    v := Trim(ctrl.Value)
    if (!IsInteger(v) || Integer(v) < 0 || Integer(v) > 9999) {
        ctrl.Value := eggGoal                  ; empty or out of range: keep the old goal
        ShowTip("0–9999, 0 = off", 2000)
        return
    }
    if (Integer(v) = eggGoal)
        return
    eggGoal := Integer(v)
    EggGoalRearm()
    SetIfChanged(eggHatchTxt, "Hatched: " EggCountText())
    SetIfChanged(eggCountTop, EggTopText())
    SetTimer(SaveEggSettings, -400)
}

; Start (or restart) the cycle, once the tick second is known.
RestartEggCycle(*) {
    if !eggTickSet {
        ShowTip("Set your tick second first", 2500)
        try {
            if IsObject(eggGui)
                ShowWindow(eggGui)
            else
                OpenEggGUI()                   ; a hotkey at start, before the window was ever opened
            eggTickEdit.Focus()
        }
        return false
    }
    StartEggCycle()
    return true
}

EggTimerRunning() => eggRunning

; ---- global hotkeys (bound at program start; they stay bound while the window is hidden)
EggHotkeyReset(*) {
    if RestartEggCycle()
        ShowTip("Hatching started", 1200)
}

EggHotkeyOneMin(*) {
    if !eggRunning {
        ShowTip("Egg timer isn't running", 1500)
        return
    }
    EggOneMinuteLeft()
    ShowTip("Hatches on the next tick", 1500)
}

; Called from Startup.ahk. Binds once; opening the window later doesn't bind again.
BindEggHotkeysAtStart() => BindEggHotkeys()

BindEggHotkeys() {
    global eggHotkeysBound
    if eggHotkeysBound
        return
    bad := ""
    for slot, key in Map("eggReset", eggResetKey, "eggOneMin", eggOneMinKey) {
        cb := (slot = "eggReset") ? EggHotkeyReset : EggHotkeyOneMin
        if !BindHotkey(slot, key, cb)
            bad .= (bad = "" ? "" : ", ") "'" key "'"
    }
    eggHotkeysBound := (bad = "")             ; a failed binding is tried again when the window opens
    if (bad != "")
        ShowTip("Hotkey " bad " can't be used (invalid or taken). Change it in the Egg Timer window.", 4500, true)
}

; The hotkey field was edited (applied when you leave the field).
OnEggHotkeyEdit(slot, ctrl, *) {
    global eggResetKey, eggOneMinKey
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
    ShowTip(((slot = "eggReset") ? "Start hatching: " : "Missed tick: ") (key = "" ? "none" : key), 1500)
}

; The buttons show their hotkey.
ShowEggHotkeyLabels() {
    ; long key names (XButton1) get the short label so the text still fits the button
    eggBtnReset.Text := (StrLen(eggResetKey) > 4 ? "Start" : "Start hatching") EggKeyHint(eggResetKey)
    eggBtnOneMin.Text := (StrLen(eggOneMinKey) > 4 ? "Missed" : "Missed tick") EggKeyHint(eggOneMinKey)
}

EggKeyHint(key) {
    if (key = "")
        return ""
    return " [" (StrLen(key) > 7 ? SubStr(key, 1, 6) "…" : key) "]"
}

; "580 eggs": hatches counted (kept across restarts until Reset), 8 eggs each.
EggCountText() => (eggGoal > 0 ? EggCount() " / " eggGoal : EggCount()) " eggs"
EggTopText() {
    if (A_TickCount < eggNoteUntil)               ; the short pop-up at the warning, then back to the count
        return eggNoteText
    return eggGoal > 0 ? EggCountText() : EggCountText() " hatched"
}

; The space between two rows of a card: a hairline in the middle. Takes the row's top, returns the next one.
EggRowGap(g, y) {
    AddSeparator(g, y + 28, 20, 320)
    return y + 36
}

; Collapse to just the countdown, so the window can stay on top while breeding.
ToggleEggCompact(*) {
    global eggCompact
    eggCompact := !eggCompact
    eggCompactTxt.Text := CompactLabel(eggCompact)
    eggCountTop.Visible := eggCompact          ; the full view has its own row for it
    eggGui.Show("NA h" (eggCompact ? eggCompactH : eggFullH))
    SetTimer(SaveEggSettings, -400)
}

; The X button hides the window: it leaves the taskbar, but the cycle, the sounds and the hotkeys keep
; running. The launcher button brings it back. (The minimize button is the one to keep it in the taskbar.)
CloseEggGUI(*) {
    try eggGui.Hide()
    return 1
}

; ============================================================================
;  Window
; ============================================================================
OpenEggGUI(*) {
    global eggGui, eggState, eggTime, eggStatus, eggBar, eggBtnStop, eggBtnReset, eggBtnOneMin, eggCompactTxt
    global eggFooter, eggFullH, eggCompactH, eggTickEdit, eggHatchTxt, eggCountTop, eggGoalEdit, eggResetBtn

    if IsObject(eggGui)
        return ShowWindow(eggGui)
    eggState := ""

    g := NewWindow("Egg Timer", CloseEggGUI)
    eggGui := g
    CanvasStart(g, EGG_W)                     ; first: the cards are drawn behind every control

    ; --- toolbar, on the ground above the cards
    eggCompactTxt := AddCompactToggle(g, eggCompact, ToggleEggCompact)
    AddPiPToggle(g, "egg", 340, 10)
    ; eggs hatched, between the two toggles (x 124..252); only in the compact view, so it shows while breeding
    g.SetFont("s9 w600", UI_FONT)
    eggCountTop := g.Add("Text", Format("x124 y10 w128 h20 Center c{} Background{}", UI_TEXT, UI_GROUND), EggTopText())
    eggCountTop.Visible := eggCompact

    ; --- the countdown card (the part that stays when compact). Every block starts on the 8 px grid
    ; from the card's top (36): time +8, status +72, bar +104, buttons +120, music +168, 8 px padding below.
    card := CanvasCard(g, 36)
    g.SetFont("s40 w300", UI_FONT)
    eggTime := g.Add("Text", "x20 y44 w320 h64 Center c" UI_MUTED, "-:--")
    g.SetFont("s10 norm", UI_FONT)
    eggStatus := g.Add("Text", "x20 y108 w320 h24 +0x200 Center c" UI_MUTED, "")
    eggBar := g.Add("Progress", "x20 y140 w320 h4 -Theme -Smooth Background" UI_LINE " c" ACCENT " Range0-1000", 0)
    ; one row from edge to edge (x 20..340), 8 px apart; s9 so "Start hatching [F2]" and "Missed tick [F3]" fit
    eggBtnReset := AddButton(g, 20, 156, 140, 36, "", RestartEggCycle, "s9 w600", "primary")
    eggBtnOneMin := AddButton(g, 168, 156, 120, 36, "", EggOneMinuteLeft, "s9 w600")
    eggBtnStop := AddButton(g, 296, 156, 44, 36, "Stop", StopEggCycle, "s9 w600")
    ShowEggHotkeyLabels()
    SetButtonTip(eggBtnOneMin, "Missed an egg tick? The egg hatches on the next tick.")   ; hover tooltip
    SetButtonTip(eggBtnReset, "Press once, after the first 8 eggs are in your incubator. After that, each cycle starts by itself.")
    SetButtonEnabled(eggBtnStop, false)
    y := 156 + 36
    AddMediaStrip(g, y + 12)                  ; music controls, also in the compact view
    y += 12 + 28
    card.h := y + 8 - card.y
    eggCompactH := y + 8 + 10                 ; the card and the ground below it, nothing of the next section

    ; --- the cycle and its hotkeys (one card, rows 36 apart, so the window fits a 1080p screen at 125 %)
    y += 8 + 10
    AddSection(g, y, "Cycle")
    y += 18
    card := CanvasCard(g, y)
    y += 8
    eggHatchTxt := AddLabel(g, 20, y, 240, "Hatched: " EggCountText())   ; a row like the others
    eggResetBtn := AddButton(g, 270, y, 70, 24, "Reset", OnEggHatchReset, "s9 w600")   ; the fields' column
    eggResetBtn.Opt("+Tabstop")                ; Tab reaches it; Space or Enter clicks it (EggResetKeyDown)
    OnMessage(0x100, EggResetKeyDown)          ; WM_KEYDOWN
    SetButtonTip(eggResetBtn, "Sets the count to 0. From 16 eggs on, click twice.")
    y := EggRowGap(g, y)
    ; goal and warnings share a row (the window must fit a 1080p screen at 125 %): the warnings field sits in the fields' column
    lbl := AddLabel(g, 20, y, 92, "Goal (eggs)")
    lbl.Opt("+0x100")                          ; SS_NOTIFY: the label gets the mouse, so its tip shows
    SetTextTip(lbl, "Your egg goal. 0 = no goal.")
    eggGoalEdit := AddEdit(g, 112, y, 58, eggGoal, "Center Number Limit4")
    eggGoalEdit.OnEvent("LoseFocus", OnEggGoalEdit)
    lbl := AddLabel(g, 182, y, 80, "Warnings")
    lbl.Opt("+0x100")
    SetTextTip(lbl, "How many warnings before the goal: one per hatch (8 eggs) apart. 0-5.")
    eggWarnEdit := AddEdit(g, 270, y, 70, eggGoalWarnings, "Center Number Limit1")
    eggWarnEdit.OnEvent("LoseFocus", OnEggWarningsEdit)
    y := EggRowGap(g, y)
    AddLabel(g, 20, y, 100, "Tick second")
    AddButton(g, 124, y, 138, 24, "Hatched now", OnEggHatchedNow, "s9 w600")   ; same column as Method, 8 px before the field
    eggTickEdit := AddEdit(g, 270, y, 70, eggTickSet ? eggTickSec : "", "Center Number Limit2")
    eggTickEdit.OnEvent("Change", OnEggTickSecond)
    eggTickEdit.OnEvent("LoseFocus", OnEggFieldLeave.Bind("tick"))
    y += 28
    g.SetFont("s9 norm", UI_FONT)              ; two lines of s9 are 32 px: h36 leaves room for rounding
    g.Add("Text", Format("x20 y{} w320 h36 c{}", y, UI_MUTED)
        , "Second of the minute when the server ticks. When an egg hatches, press Hatched now.")
    y := EggRowGap(g, y + 12)                  ; the hairline 4 px below the text, like after a row
    AddLabel(g, 20, y, 240, "Heads-up (seconds)")
    ed := AddEdit(g, 270, y, 70, eggAlertSecs, "Center Number Limit3")
    ed.OnEvent("Change", OnEggAlertSeconds)
    ed.OnEvent("LoseFocus", OnEggFieldLeave.Bind("alert"))
    y := EggRowGap(g, y)
    AddLabel(g, 20, y, 100, "Method")
    g.SetFont("s10 norm", UI_FONT)
    ddl := g.Add("DropDownList", Format("x124 y{} w216 Choose{}", y, eggMethod)
               , ["Flame Body (5 min)", "Flame Body + donator (4 min)"])
    ddl.OnEvent("Change", OnEggMethod)
    DarkControl(ddl, "DarkMode_CFD")
    y := EggRowGap(g, y)
    AddLabel(g, 20, y, 240, "Start hatching hotkey")
    AddEdit(g, 270, y, 70, eggResetKey, "Center").OnEvent("LoseFocus", OnEggHotkeyEdit.Bind("eggReset"))
    y := EggRowGap(g, y)
    AddLabel(g, 20, y, 240, "Missed tick hotkey")
    AddEdit(g, 270, y, 70, eggOneMinKey, "Center").OnEvent("LoseFocus", OnEggHotkeyEdit.Bind("eggOneMin"))
    y += 24 + 8
    card.h := y - card.y

    ; --- sounds and the atomic clock
    y += 10
    AddSection(g, y, "Sounds and clock")
    y += 18
    card := CanvasCard(g, y)
    y += 8
    AddVolumeRow(g, y)
    y := EggRowGap(g, y)
    AddSoundRow(g, "headsUp", "Heads-up", y)
    y := EggRowGap(g, y)
    AddSoundRow(g, "tick", "Tick", y, {on: eggTickOn, handler: OnEggTickToggle})
    y := EggRowGap(g, y)
    AddSoundRow(g, "hatch", "Hatch", y)
    y := EggRowGap(g, y)
    eggFooter := AddClockFooter(g, y)
    y += 24 + 8
    card.h := y - card.y
    eggFullH := y + 10

    CanvasFinish(g, eggFullH)
    ShowRemembered(g, "egg", "w" EGG_W " h" (eggCompact ? eggCompactH : eggFullH))
    CanvasPaint(g)
    BindEggHotkeys()
    SetTimer(EggTick, 100)
    EggTick()
}

; ============================================================================
;  Live display: a control is only touched when its value changed
; ============================================================================
UpdateEggUI(nowA) {
    global eggState
    total := EggTicksTotal()
    remain := eggRunning ? Max(0, eggEndMs - nowA) : 0
    secs := Ceil(remain / 1000)
    timeText := eggRunning ? Format("{}:{:02d}", secs // 60, Mod(secs, 60)) : "-:--"
    nextSecs := Ceil(MsToNextTick(nowA) / 1000)

    if !eggRunning {
        if eggTickSet
            state := "idle", col := UI_MUTED, text := "Not running"
        else
            state := "unset", col := COL_WARN, text := "Set your tick second first"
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
        eggTime.SetFont("c" (state = "run" ? UI_TEXT : col) " s40 w300", UI_FONT)
        eggStatus.SetFont("c" col " s10 norm", UI_FONT)
        SetButtonEnabled(eggBtnStop, eggRunning)
    }
    SetIfChanged(eggTime, timeText)
    SetIfChanged(eggStatus, text)
    SetIfChanged(eggHatchTxt, "Hatched: " EggCountText())
    SetIfChanged(eggCountTop, EggTopText())
    EggResetFocusLook()
    pos := eggRunning ? Max(0, Round(1000 * (1 - remain / eggCycleMs))) : 0
    if (eggBar.Value != pos)
        eggBar.Value := pos

    UpdateClockFooter(eggFooter, nowA)
    RefreshSoundRows()
    SyncVolumeRows()
}

; A focused Reset button looks like a hovered one, so Tab shows where it is.
EggResetFocusLook() {
    global eggResetFocused
    focused := IsObject(eggResetBtn) && DllCall("GetFocus", "Ptr") = eggResetBtn.Hwnd
    if (focused = eggResetFocused)
        return
    eggResetFocused := focused
    SetButtonLook(eggResetBtn.Hwnd, focused ? "hover" : "normal")
}
