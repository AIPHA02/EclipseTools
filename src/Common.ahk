; ============================================================================
;  Shared code: settings file, look & feel, window helpers, sound playback
; ============================================================================
CONFIG_FILE := PickConfigFile()                 ; one file; every tool only touches its own keys
TEMP_PREFIX := DataDir() "pokemmo_tools_"       ; files the program unpacks (sounds, picture, video)
MS_PER_MIN  := 60000

; ---- look (every window uses the same dark theme)
UI_BG     := "181818"
UI_TEXT   := "F2F2F2"
UI_LABEL  := "D8D8D8"
UI_MUTED  := "8A8A8A"
UI_FIELD  := "2A2A2A"
UI_LINE   := "333333"
ACCENT    := "E3B54A"
COL_GOOD  := "6FCF97"
COL_WARN  := "F2994A"
COL_BAD   := "EB5757"

; "always on top" (PiP) state per window
pip := Map("launcher", false, "grid", false, "egg", false, "honey", false, "media", false)

SM_XVIRTUALSCREEN := 76, SM_YVIRTUALSCREEN := 77
SM_CXVIRTUALSCREEN := 78, SM_CYVIRTUALSCREEN := 79


; ============================================================================
;  Small helpers
; ============================================================================
; Settings.ini lives next to the program. If that folder is read-only (Program Files, a
; protected Documents folder), use %AppData%\PokeMMO Tools instead so settings still save.
PickConfigFile() {
    path := A_ScriptDir "\Settings.ini"
    try {
        if FileExist(path)
            FileOpen(path, "a").Close()           ; only checks that we may write to it
        else
            CreateConfigFile(path)
        return path
    }
    dir := A_AppData "\PokeMMO Tools"
    try DirCreate(dir)
    path := dir "\Settings.ini"
    try CreateConfigFile(path)
    return path
}

; Creates an empty settings file as Unicode (so any file path survives). The file is written under
; another name and then moved into place, and an existing file is never replaced, so a second
; instance starting at the same moment can't leave a half-written or emptied Settings.ini.
; (Only one instance runs at a time anyway: PokemmoTools.ahk has #SingleInstance Force.)
CreateConfigFile(path) {
    if FileExist(path)
        return
    tmp := path ".new"
    FileAppend("", tmp, "UTF-16")
    try {
        FileMove(tmp, path)                       ; no overwrite: fails if the file appeared meanwhile
    } catch {
        try FileDelete(tmp)
        if !FileExist(path)
            throw Error("Couldn't create " path)
    }
}

; Folder for the files the program unpacks: %LocalAppData%\PokeMMO Tools\ (private to this Windows user,
; unlike the shared temp folder). Falls back to the temp folder if that can't be created.
DataDir() {
    base := EnvGet("LOCALAPPDATA")
    if (base != "") {
        dir := base "\PokeMMO Tools\"
        try {
            if !DirExist(dir)
                DirCreate(dir)
            if DirExist(dir)
                return dir
        }
    }
    return A_Temp "\"
}

ShowTip(text, ms := 2500) {
    ToolTip(text)
    SetTimer(HideTip, -ms)            ; same function every time = re-arms the timer
}
HideTip() => ToolTip()

SetIfChanged(ctrl, text) {            ; touching a control only when needed avoids flicker
    if (ctrl.Text !== text)
        ctrl.Text := text
}

MousePos() {
    MouseGetPos(&x, &y)
    return [x, y]
}

; Unpacks a built-in file. An identical file that is already there is left alone (it may be in use);
; one with a different size or content is replaced, so a changed or tampered copy never survives a start.
WriteBase64File(b64, path) {
    size := 0
    DllCall("Crypt32\CryptStringToBinaryW", "Str", b64, "UInt", 0, "UInt", 1
          , "Ptr", 0, "UInt*", &size, "Ptr", 0, "Ptr", 0)
    if (size < 1)
        throw Error("Couldn't decode the built-in file")
    buf := Buffer(size)
    DllCall("Crypt32\CryptStringToBinaryW", "Str", b64, "UInt", 0, "UInt", 1
          , "Ptr", buf, "UInt*", &size, "Ptr", 0, "Ptr", 0)
    if (FileExist(path) && FileGetSize(path) = size) {
        try {
            old := FileRead(path, "RAW")
            if (DllCall("ntdll\RtlCompareMemory", "Ptr", old, "Ptr", buf, "UPtr", size, "UPtr") = size)
                return
        }
    }
    tmp := path ".tmp"                            ; write beside it, then move into place,
    try {                                         ; so a half-written file is never left behind
        f := FileOpen(tmp, "w")
        f.RawWrite(buf, size)
        f.Close()
        FileMove(tmp, path, true)
    } catch as e {
        try FileDelete(tmp)
        throw e
    }
}


; ============================================================================
;  Hotkeys: each "slot" (one job, e.g. "grid" or "eggReset") owns one key
; ============================================================================
slotKeys := Map()                     ; slot -> key currently registered

; Registers `key` for the slot and frees the slot's old key. A blank key means "no hotkey".
; Returns false (and changes nothing) if the key is invalid or another slot holds it.
BindHotkey(slot, key, callback) {
    if (key != "") {
        if IsHotkeyTaken(slot, key)
            return false
        try {
            Hotkey(key, callback, "On")
        } catch {
            return false
        }
    }
    old := slotKeys.Has(slot) ? slotKeys[slot] : ""
    if (old != "" && HotkeyId(old) != HotkeyId(key))   ; F9 -> ~F9 is the same hotkey: don't switch it off
        try Hotkey(old, "Off")
    if (key != "")
        slotKeys[slot] := key
    else if slotKeys.Has(slot)
        slotKeys.Delete(slot)
    return true
}

UnbindHotkey(slot) => BindHotkey(slot, "", "")

IsHotkeyTaken(slot, key) {
    key := HotkeyId(key)
    for other, taken in slotKeys {
        if (other != slot && HotkeyId(taken) = key)
            return true
    }
    return false
}

; How AutoHotkey tells hotkeys apart: ^!Space and !^Space are one hotkey, and ~ and $ only change
; how an existing hotkey behaves (~F9 and F9 are one hotkey). * makes a different one.
HotkeyId(key) {
    if !RegExMatch(key, "^([#!^+<>*~$]*)(.*)$", &m)
        return StrLower(key)
    mods := ""
    for ch in StrSplit("#!^+<>*")
        if InStr(m[1], ch)
            mods .= ch
    return mods StrLower(m[2])
}

; Can this slot use `key`? It must be a valid hotkey that no other slot holds.
IsHotkeyAvailable(slot, key, callback) {
    if (key = "")
        return true
    if IsHotkeyTaken(slot, key)
        return false
    if (slotKeys.Has(slot) && HotkeyId(slotKeys[slot]) = HotkeyId(key))
        return true
    try {
        Hotkey(key, callback, "Off")
        return true
    }
    return false
}


; ============================================================================
;  Window helpers
; ============================================================================
DarkTitleBar(g) {
    ; attribute 20 on Windows 10 2004 and later and Windows 11; 19 on older Windows 10
    try {
        if DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "Int", 20, "Int*", 1, "Int", 4)
            DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "Int", 19, "Int*", 1, "Int", 4)
    }
}

DarkControl(ctrl, theme := "DarkMode_Explorer") {       ; dark buttons / dropdowns on Windows 10/11
    try DllCall("uxtheme\SetWindowTheme", "Ptr", ctrl.Hwnd, "Str", theme, "Ptr", 0)
}

; A new window: dark, with the dark title bar. Shown later by the caller.
NewWindow(title, onClose) {
    g := Gui("", title)
    g.BackColor := UI_BG
    g.OnEvent("Close", onClose)
    DarkTitleBar(g)
    return g
}

; Shows a window where it was last time (centered the first time) and keeps
; track of it, so OnExitSizeMove saves its position whenever it is moved.
ShowRemembered(g, key, opts) {
    pos := SavedWindowPos(key)
    if !IsObject(pos) {
        g.Show(opts " Center")
    } else {
        g.Show(opts " x" pos[1] " y" pos[2])
        WinGetPos(&x, &y, &wd, &ht, "ahk_id " g.Hwnd)
        if (x != pos[1] || y != pos[2])           ; display scaling can shift it: put it back exactly
            WinMove(pos[1], pos[2], , , "ahk_id " g.Hwnd)
        ; a window that grew since its position was saved must not hang off its monitor
        n := MonitorOf(pos[1] + 40, pos[2] + 10)
        if n {
            MonitorGetWorkArea(n, &wl, &wt, &wr, &wb)
            nx := Max(wl, Min(pos[1], wr - wd)), ny := Max(wt, Min(pos[2], wb - ht))
            if (nx != pos[1] || ny != pos[2])
                WinMove(nx, ny, , , "ahk_id " g.Hwnd)
        }
    }
    TrackWindow(g, key)
}

trackedWindows := Map()               ; window handle -> key in [Windows] of the settings file

TrackWindow(g, key) {
    trackedWindows[g.Hwnd] := key
}

UntrackWindow(g) {
    trackedWindows.Delete(g.Hwnd)
}

; Saved [x, y] of a window, or "" if there is none or the title bar would be on no monitor
; (a monitor was unplugged, or the spot is in a gap between monitors of different sizes).
SavedWindowPos(key) {
    if !RegExMatch(IniRead(CONFIG_FILE, "Windows", key, ""), "^(-?\d+),(-?\d+)$", &m)
        return ""
    x := Integer(m[1]), y := Integer(m[2])
    if !MonitorOf(x + 40, y + 10)                 ; a point on the title bar, a little in from the corner
        return ""
    return [x, y]
}

; The number of the monitor whose work area contains the point, or 0.
MonitorOf(x, y) {
    Loop MonitorGetCount() {
        MonitorGetWorkArea(A_Index, &l, &t, &r, &b)
        if (x >= l && x < r && y >= t && y < b)
            return A_Index
    }
    return 0
}

; WM_EXITSIZEMOVE: the user finished dragging a window.
OnExitSizeMove(wParam, lParam, msg, hwnd) {
    SaveWindowPos(hwnd)
}

SaveWindowPos(hwnd) {
    if !trackedWindows.Has(hwnd)
        return
    if (WinGetMinMax("ahk_id " hwnd) != 0)        ; not while minimized or maximized
        return
    WinGetPos(&x, &y, , , "ahk_id " hwnd)
    try IniWrite(x "," y, CONFIG_FILE, "Windows", trackedWindows[hwnd])
}

; Reopening a tool that is already open just brings its window back.
ShowWindow(g) {
    g.Show()
    g.Restore()
}

; Flashes the window's taskbar button (and caption) until the window is brought to the front, so an
; alert is noticed while a game covers the screen. Does nothing for a missing or closed window.
FlashTaskbar(g) {
    try {
        if !IsObject(g)
            return
        hwnd := g.Hwnd
        if (!hwnd || !DllCall("IsWindow", "Ptr", hwnd) || WinActive("ahk_id " hwnd))
            return
        size := (A_PtrSize = 8) ? 32 : 20                   ; FLASHWINFO, padded like the C struct
        fi := Buffer(size, 0)
        NumPut("UInt", size, fi, 0)                         ; cbSize
        NumPut("Ptr", hwnd, fi, A_PtrSize)                  ; hwnd
        NumPut("UInt", 0xF, "UInt", 0, "UInt", 0, fi, A_PtrSize * 2)   ; FLASHW_ALL | FLASHW_TIMERNOFG, count, timeout
        DllCall("FlashWindowEx", "Ptr", fi)
    }
}

AddLabel(g, x, y, w, text, opts := "") {                 ; bold row label
    g.SetFont("s9 bold", "Segoe UI")
    return g.Add("Text", Format("x{} y{} w{} h24 +0x200 c{} {}", x, y, w, UI_LABEL, opts), text)
}

AddHint(g, x, y, w, text) {                              ; small grey text
    g.SetFont("s8 norm", "Segoe UI")
    return g.Add("Text", Format("x{} y{} w{} h24 +0x200 c{}", x, y, w, UI_MUTED), text)
}

AddSeparator(g, y, x, w) {
    g.Add("Text", Format("x{} y{} w{} h1 Background{}", x, y, w, UI_LINE))
}

AddEdit(g, x, y, w, value, opts := "") {
    g.SetFont("s9 norm", "Segoe UI")
    return g.Add("Edit", Format("x{} y{} w{} h24 c{} Background{} -E0x200 {}", x, y, w, UI_TEXT, UI_FIELD, opts), value)
}

AddButton(g, x, y, w, h, text, onClick, font := "s9 bold") {
    g.SetFont(font, "Segoe UI")
    btn := g.Add("Button", Format("x{} y{} w{} h{}", x, y, w, h), text)
    btn.OnEvent("Click", onClick)
    DarkControl(btn)
    return btn
}

; The PiP (always on top) toggle: identical, top-right, in every window.
; `right` = x of the right edge, `y` = top. Pass transparent for a window with a background picture.
AddPiPToggle(g, key, right, y, transparent := false) {
    g.SetFont("s9 norm", "Segoe UI")
    ctl := g.Add("Text", Format("x{} y{} w84 h20 Right {} vTxtPiP", right - 84, y, transparent ? "BackgroundTrans" : ""))
    ctl.OnEvent("Click", TogglePiP.Bind(g, key))
    ApplyPiP(g, key)
}

TogglePiP(g, key, *) {
    pip[key] := !pip[key]
    ApplyPiP(g, key)
}

ApplyPiP(g, key) {
    on := pip[key]
    g.Opt(on ? "+AlwaysOnTop" : "-AlwaysOnTop")
    g["TxtPiP"].Text := on ? "Pinned" : "Pin on top"
    g["TxtPiP"].SetFont("s9 norm c" (on ? ACCENT : UI_MUTED), "Segoe UI")
    try WinRedraw(g.Hwnd)                 ; no leftover pixels from the previous text
}

; Footer shared by the timers: sync dot, atomic time of day, sync status, Sync button.
; Returns the controls for UpdateClockFooter().
AddClockFooter(g, y) {
    g.SetFont("s12", "Segoe UI")
    dot := g.Add("Text", "x20 y" y " w16 h24 +0x200 c" COL_BAD, Chr(0x25CF))
    g.SetFont("s12 bold", "Consolas")
    time := g.Add("Text", "x40 y" y " w84 h24 +0x200 c" UI_TEXT, "--:--:--")
    status := AddHint(g, 130, y, 140, "")
    AddButton(g, 274, y, 66, 24, "Sync", StartClockSync)
    return {dot: dot, time: time, status: status, dotColor: ""}
}

UpdateClockFooter(f, nowA) {
    SetIfChanged(f.time, LocalClockStr(nowA))
    SetIfChanged(f.status, ClockStatusText())
    col := ClockDotColor()
    if (col != f.dotColor) {
        f.dotColor := col
        f.dot.SetFont("c" col " s12 norm", "Segoe UI")
    }
}


; ============================================================================
;  Sound: settings, playback and the rows shown in the windows
;  The volume only scales our own sounds; the Windows volume is never touched.
; ============================================================================
SOUND_KINDS := Map("headsUp", "HeadsUpSound", "tick", "TickSound", "hatch", "HatchSound", "honey", "HoneySound")
QUIET_TICK_VOLUME := 0.25             ; the per-tick sound plays at this share of the volume

soundFiles := Map()                   ; kind -> file the user picked ("" = built-in sound)
builtinReady := Map()                 ; kind -> true once this run has unpacked its built-in sound
lastAlertLenMs := 0                   ; length of the sound PlayAlertSound started last (0 = unknown)
masterVolume := 100
soundRows := Map()                    ; kind -> {name, reset}, the rows currently on screen
volumeRows := []                      ; volume sliders currently on screen

LoadAudioSettings() {
    global masterVolume
    for kind, key in SOUND_KINDS
        soundFiles[kind] := IniRead(CONFIG_FILE, "Audio", key, "")
    v := IniRead(CONFIG_FILE, "Audio", "Volume", 100)
    masterVolume := IsNumber(v) ? Min(100, Max(0, Round(v))) : 100
}

SetSoundFile(kind, path) {
    soundFiles[kind] := path
    try IniWrite(path, CONFIG_FILE, "Audio", SOUND_KINDS[kind])
}

; kind: "headsUp" | "tick" | "hatch" | "honey". scale 0..1 makes it quieter.
PlayAlertSound(kind, scale := 1) {
    global lastAlertLenMs
    lastAlertLenMs := 0
    path := soundFiles[kind]
    if (path = "" || !FileExist(path))
        path := BuiltinSoundPath(kind)
    if (path = "") {
        SoundBeep(523, 150)
        return
    }
    vol := Min(100, Max(0, Round(masterVolume * scale)))
    if (vol = 0)                                  ; volume 0: stay silent (the fallback below has no volume)
        return
    if (!PlayFileAtVolume(path, vol, kind) && scale >= 1)    ; a quiet sound is skipped rather than played loud
        SoundPlay(path)
}

; Plays the sound now and once more right after it has finished (about 700 ms later for a short sound),
; without blocking. Every call schedules its own repeat, so overlapping calls can't disturb each other.
PlayAlertTwice(kind, scale := 1) {
    PlayAlertSound(kind, scale)
    if (lastAlertLenMs > 3750)                    ; a long custom sound plays once: a repeat would cut it off
        return
    gap := Max(700, lastAlertLenMs + 250)         ; a repeat must not cut the first play short
    SetTimer(() => PlayAlertSound(kind, scale), -gap)
}

; MCI lets us set the volume of just this sound. Some devices refuse, so try two.
PlayFileAtVolume(path, vol, alias) {
    global lastAlertLenMs
    alias := "pmt_" alias
    mci := "winmm\mciSendStringW"
    for deviceType in ["", "type mpegvideo "] {
        DllCall(mci, "Str", "close " alias, "Ptr", 0, "UInt", 0, "Ptr", 0)
        if DllCall(mci, "Str", 'open "' path '" ' deviceType 'alias ' alias, "Ptr", 0, "UInt", 0, "Ptr", 0)
            continue
        volumeFailed := DllCall(mci, "Str", "setaudio " alias " volume to " (vol * 10), "Ptr", 0, "UInt", 0, "Ptr", 0)
        if (volumeFailed && vol < 100)
            continue
        if !DllCall(mci, "Str", "play " alias, "Ptr", 0, "UInt", 0, "Ptr", 0) {
            reply := Buffer(64, 0)                    ; remember how long it runs (milliseconds), for PlayAlertTwice
            if !DllCall(mci, "Str", "status " alias " length", "Ptr", reply, "UInt", 32, "Ptr", 0) {
                len := StrGet(reply, "UTF-16")
                lastAlertLenMs := IsInteger(len) ? Integer(len) : 0
            }
            return true
        }
    }
    DllCall(mci, "Str", "close " alias, "Ptr", 0, "UInt", 0, "Ptr", 0)
    return false
}

; The built-in sounds are inside this script; unpack one to the program's data folder when first needed.
BuiltinSoundPath(kind) {
    path := TEMP_PREFIX kind "_v1.wav"
    try {
        if (!builtinReady.Has(kind) || !FileExist(path)) {    ; once per run (it also replaces a changed copy)
            b64 := (kind = "tick") ? TickWavB64() : (kind = "honey") ? HoneyWavB64()
                 : (kind = "hatch") ? HatchWavB64() : HeadsUpWavB64()
            WriteBase64File(b64, path)
            builtinReady[kind] := true
        }
    }
    return FileExist(path) ? path : ""
}

; One row:  label (or checkbox)  [file name]  Pick  Test  Reset
; `toggle` turns the label into a checkbox: {on: bool, handler: fn}.
AddSoundRow(g, kind, label, y, toggle := "") {
    scale := (kind = "tick") ? QUIET_TICK_VOLUME : 1
    if IsObject(toggle) {
        g.SetFont("s9 bold", "Segoe UI")
        chk := g.Add("Checkbox", Format("x20 y{} w70 h24 -Theme c{} {}", y, UI_LABEL, toggle.on ? "Checked" : ""), label)
        chk.OnEvent("Click", toggle.handler)
    } else {
        AddLabel(g, 20, y, 70, label)
    }
    name := AddHint(g, 94, y, 100, "")
    AddButton(g, 200, y, 44, 24, "Pick", PickSoundFile.Bind(kind))
    AddButton(g, 248, y, 44, 24, "Test", (*) => PlayAlertSound(kind, scale))
    reset := AddButton(g, 296, y, 44, 24, "Reset", (*) => SetSoundFile(kind, ""))
    soundRows[kind] := {name: name, reset: reset}
    RefreshSoundRows()
}

PickSoundFile(kind, ctrl := "", *) {
    if IsObject(ctrl)
        ctrl.Gui.Opt("+OwnDialogs")               ; the dialog stays above an always-on-top (PiP) window
    file := FileSelect(3, A_ScriptDir, "Select a sound", "Audio files (*.wav; *.mp3)")
    if (file = "")
        return
    SetSoundFile(kind, file)
    PlayAlertSound(kind, (kind = "tick") ? QUIET_TICK_VOLUME : 1)
}

; Shows the picked file's name (blank for the built-in sound); Reset only works for a picked file.
RefreshSoundRows() {
    for kind, row in soundRows {
        try {
            path := soundFiles[kind]
            SplitPath(path, &file)
            SetIfChanged(row.name, StrLen(file) > 15 ? SubStr(file, 1, 14) "…" : file)
            if (row.reset.Enabled != (path != ""))
                row.reset.Enabled := (path != "")
        }
    }
}

; Call from a window's close handler so closed windows are not refreshed.
DropSoundRows(kinds*) {
    for kind in kinds
        soundRows.Delete(kind)
}

; Volume row: label, slider, percentage.
AddVolumeRow(g, y) {
    AddLabel(g, 20, y, 70, "Volume")
    g.SetFont("s9 norm", "Segoe UI")
    sld := g.Add("Slider", Format("x94 y{} w190 h24 Range0-100 -Theme Background{}", y, UI_BG), masterVolume)
    pct := g.Add("Text", Format("x290 y{} w50 h24 +0x200 Right c{}", y, UI_TEXT), masterVolume "%")
    row := {slider: sld, pct: pct}
    sld.OnEvent("Change", OnVolumeChange)
    volumeRows.Push(row)
    return row
}

OnVolumeChange(ctrl, *) {
    global masterVolume
    masterVolume := ctrl.Value
    SetTimer(SaveVolume, -300)                    ; wait until the slider stops moving
    SyncVolumeRows()
}

SaveVolume() {
    try IniWrite(masterVolume, CONFIG_FILE, "Audio", "Volume")
}

SyncVolumeRows() {
    global volumeRows
    live := []
    for row in volumeRows {
        try {
            if (row.slider.Value != masterVolume)
                row.slider.Value := masterVolume
            SetIfChanged(row.pct, masterVolume "%")
            live.Push(row)
        }                                         ; a closed window's row is dropped here
    }
    volumeRows := live
}
