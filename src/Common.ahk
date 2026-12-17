; ============================================================================
;  Shared code: settings file, look & feel, window helpers, sound playback
; ============================================================================
CONFIG_FILE := PickConfigFile()                 ; one file; every tool only touches its own keys
TEMP_PREFIX := DataDir() "pokemmo_tools_"       ; files the program unpacks (sounds, picture, video)
MS_PER_MIN  := 60000

; ---- look: iOS-style dark "inset grouped" design. Rounded cards (UI_BG) sit on a black ground
; (UI_GROUND); the window colour is the card colour, so every control blends into its card.
UI_GROUND := "000000"                 ; behind the cards, and the title bar
UI_BG     := "1C1C1E"                 ; cards (and the window colour)
UI_FILL   := "2C2C2E"                 ; buttons and input fields on a card
UI_TEXT   := "FFFFFF"
UI_MUTED  := "8E8E93"
UI_LINE   := "38383A"                 ; hairlines between rows
ACCENT    := "0A84FF"                 ; iOS system blue
COL_GOOD  := "30D158"
COL_WARN  := "FF9F0A"
COL_BAD   := "FF453A"
UI_FONT   := "Segoe UI"
UI_FILL_FOCUS := "3A3A3C"             ; an input field while it has the keyboard focus
; type scale used by the helpers: rows, small controls (buttons in a row, toggles), captions and hints
UI_BODY    := "s10 norm"
UI_SMALL   := "s9 norm"
UI_CAPTION := "s8 norm"
CARD_X := 8, CARD_W := 344            ; cards in a 360 px wide window; content stays at x 20..340
CARD_RADIUS := 12

; "always on top" (PiP) state per window
pip := Map("launcher", false, "grid", false, "egg", false, "honey", false)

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

tipText := "", tipUntil := 0
; stack: add the text below a tip that is still showing, so two messages at start don't overwrite each other.
ShowTip(text, ms := 2500, stack := false) {
    global tipText, tipUntil
    if (stack && tipText != "" && A_TickCount < tipUntil)
        text := tipText "`n" text
    tipText := text
    tipUntil := A_TickCount + ms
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
slotKeys := Map()                     ; slot -> key currently registered (as the user wrote it)
slotNames := Map()                    ; slot -> the name it was registered under (with the ~)

; Registers `key` for the slot and frees the slot's old key. A blank key means "no hotkey".
; Returns false (and changes nothing) if the key is invalid or another slot holds it.
; The key also reaches the program that has the focus (the game), as if "~" were typed in front,
; so nobody needs to write "~". The name it was registered under is remembered (slotNames): later
; On/Off calls must use that exact name, or AutoHotkey would change the pass-through again.
BindHotkey(slot, key, callback) {
    reg := ""
    if (key != "") {
        if IsHotkeyTaken(slot, key)
            return false
        reg := InStr(key, "~") ? key : "~" key
        try {
            Hotkey(reg, callback, "On")
        } catch {
            return false
        }
    }
    old := slotNames.Has(slot) ? slotNames[slot] : ""
    if (old != "" && HotkeyId(old) != HotkeyId(key))   ; F9 -> ~F9 is the same hotkey: don't switch it off
        try Hotkey(old, "Off")
    if (key != "") {
        slotKeys[slot] := key
        slotNames[slot] := reg
    } else {
        if slotKeys.Has(slot)
            slotKeys.Delete(slot)
        if slotNames.Has(slot)
            slotNames.Delete(slot)
    }
    return true
}

; Switches a slot's registered hotkey on or off without changing its key.
HotkeyState(slot, on) {
    if slotNames.Has(slot)
        try Hotkey(slotNames[slot], on ? "On" : "Off")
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
; < and > belong to the modifier after them: <^>!F9 (left Ctrl, right Alt) is not >^<!F9.
HotkeyId(key) {
    RegExMatch(key, "^([#!^+<>*~$]*)(.*)$", &m)   ; always matches: the modifiers, then the key
    mods := "", pos := 1
    while (pos := RegExMatch(m[1], "[<>]?[#!^+]|\*", &t, pos)) {
        if !InStr("," mods ",", "," t[0] ",")
            mods .= "," t[0]
        pos += t.Len
    }
    return Sort(LTrim(mods, ","), "D,") StrLower(m[2])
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
    ; Windows 11: the title bar takes the ground colour, a quiet border, round corners (ignored elsewhere)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "Int", 35, "UInt*", ColorRef(UI_GROUND), "Int", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "Int", 34, "UInt*", ColorRef(UI_LINE), "Int", 4)
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", g.Hwnd, "Int", 33, "Int*", 2, "Int", 4)   ; DWMWCP_ROUND
}

; "RRGGBB" as a Windows COLORREF (0x00BBGGRR).
ColorRef(hex) {
    v := Integer("0x" hex)
    return ((v & 0xFF) << 16) | (v & 0xFF00) | ((v >> 16) & 0xFF)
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
    NoSelectedField(g)
}

; Windows puts the focus on a window's first field and selects its text (a blue "0"
; in the Honey Tree Timer). Clear that selection; the caret stays, typing still works.
NoSelectedField(g) {
    try {
        hwnd := ControlGetFocus(g)
        if (hwnd && WinGetClass("ahk_id " hwnd) = "Edit")
            DllCall("PostMessage", "Ptr", hwnd, "UInt", 0xB1, "Ptr", -1, "Ptr", 0)   ; EM_SETSEL -1: deselect
    }
}

trackedWindows := Map()               ; window handle -> key in [Windows] of the settings file

TrackWindow(g, key) {
    trackedWindows[g.Hwnd] := key
}

UntrackWindow(g) {
    if trackedWindows.Has(g.Hwnd)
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

; The number of the monitor whose work area (workArea false: whole monitor) contains the point, or 0.
MonitorOf(x, y, workArea := true) {
    Loop MonitorGetCount() {
        if workArea
            MonitorGetWorkArea(A_Index, &l, &t, &r, &b)
        else
            MonitorGet(A_Index, &l, &t, &r, &b)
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

; True while the window can be seen (shown and not minimized). The timers skip redrawing a window
; nobody can see; they keep counting and alerting either way.
WindowDrawn(g) {
    try return DllCall("IsWindowVisible", "Ptr", g.Hwnd) && !DllCall("IsIconic", "Ptr", g.Hwnd)
    return false
}

; An alert flashes for FLASH_MS, so it is noticed while a game covers the screen: the taskbar button
; (and caption) unless the window has focus, and the window itself while it can be seen.
FlashAlert(g) {
    static FLASH_MS := 3000, running := Map()
    try {
        if !IsObject(g)
            return
        hwnd := g.Hwnd
        if (!hwnd || !DllCall("IsWindow", "Ptr", hwnd))
            return
        if running.Has(hwnd)                        ; a new alert starts the three seconds again
            StopFlash(running, hwnd)
        if !WinActive("ahk_id " hwnd)
            FlashTaskbarButton(hwnd, 7)             ; FLASHW_ALL | FLASHW_TIMER: until stopped
        ; a see-through sheet over the window; clicks go through it (E0x20), E0x80000 = layered
        sheet := Gui("-Caption +ToolWindow -DPIScale +E0x80020 +Owner" hwnd)
        sheet.BackColor := ACCENT
        DllCall("SetLayeredWindowAttributes", "Ptr", sheet.Hwnd, "UInt", 0, "UChar", 110, "UInt", 2)
        flash := {sheet: sheet, start: A_TickCount}
        flash.timer := () => BlinkFlash(running, hwnd, g, FLASH_MS)
        running[hwnd] := flash
        SetTimer(flash.timer, 100)
        BlinkFlash(running, hwnd, g, FLASH_MS)
    }
}

; Shows and hides the sheet every 400 ms, following the window if it moves.
BlinkFlash(running, hwnd, g, duration) {
    if !running.Has(hwnd)
        return
    flash := running[hwnd]
    elapsed := A_TickCount - flash.start
    if (elapsed >= duration) {
        StopFlash(running, hwnd)
        return
    }
    try {
        rect := Buffer(16, 0)                       ; the visible frame, without the shadow border
        if (Mod(elapsed // 400, 2) = 0 && WindowDrawn(g)
            && !DllCall("dwmapi\DwmGetWindowAttribute", "Ptr", hwnd, "UInt", 9, "Ptr", rect, "UInt", 16)) {
            x := NumGet(rect, 0, "Int"), y := NumGet(rect, 4, "Int")
            flash.sheet.Show(Format("NA x{} y{} w{} h{}", x, y, NumGet(rect, 8, "Int") - x, NumGet(rect, 12, "Int") - y))
        } else
            flash.sheet.Hide()
    }
}

StopFlash(running, hwnd) {
    flash := running.Delete(hwnd)
    SetTimer(flash.timer, 0)
    try flash.sheet.Destroy()
    try FlashTaskbarButton(hwnd, 0)                 ; FLASHW_STOP
}

FlashTaskbarButton(hwnd, flags) {
    size := (A_PtrSize = 8) ? 32 : 20               ; FLASHWINFO, padded like the C struct
    fi := Buffer(size, 0)
    NumPut("UInt", size, fi, 0)                     ; cbSize
    NumPut("Ptr", hwnd, fi, A_PtrSize)              ; hwnd
    NumPut("UInt", flags, "UInt", 0, "UInt", 0, fi, A_PtrSize * 2)   ; flags, count, timeout
    DllCall("FlashWindowEx", "Ptr", fi)
}

AddLabel(g, x, y, w, text) {                             ; row label, like an iOS list row
    g.SetFont(UI_BODY, UI_FONT)
    return g.Add("Text", Format("x{} y{} w{} h24 +0x200 c{}", x, y, w, UI_TEXT), text)
}

AddHint(g, x, y, w, text) {                              ; small grey text
    g.SetFont(UI_CAPTION, UI_FONT)
    return g.Add("Text", Format("x{} y{} w{} h24 +0x200 c{}", x, y, w, UI_MUTED), text)
}

; The "▲ Compact" / "▼ Expand" switch, top-left on the ground (Egg Timer, Honey Tree Timer).
AddCompactToggle(g, compact, onToggle) {
    g.SetFont(UI_SMALL, UI_FONT)
    t := g.Add("Text", Format("x20 y10 w100 h20 c{} Background{}", ACCENT, UI_GROUND), CompactLabel(compact))
    t.OnEvent("Click", onToggle)
    return t
}

CompactLabel(compact) => compact ? "▼ Expand" : "▲ Compact"

; A section title above a card, on the black ground ("SOUNDS"), like iOS grouped lists.
AddSection(g, y, text) {
    g.SetFont(UI_CAPTION, UI_FONT)
    return g.Add("Text", Format("x20 y{} w300 h16 c{} Background{}", y, UI_MUTED, UI_GROUND), StrUpper(text))
}

AddSeparator(g, y, x, w) {                               ; hairline between rows of a card
    g.Add("Text", Format("x{} y{} w{} h1 Background{}", x, y, w, UI_LINE))
}

; An input field. It turns a shade lighter while it has the keyboard focus, so it is clear where typing goes.
; (Callers add their own Focus / LoseFocus handlers; these run first and return nothing, so theirs still run.)
AddEdit(g, x, y, w, value, opts := "") {
    g.SetFont(UI_BODY, UI_FONT)
    ed := g.Add("Edit", Format("x{} y{} w{} h24 c{} Background{} -E0x200 {}", x, y, w, UI_TEXT, UI_FILL, opts), value)
    ed.OnEvent("Focus", EditFocusCue.Bind(true))
    ed.OnEvent("LoseFocus", EditFocusCue.Bind(false))
    return ed
}

EditFocusCue(focused, ctrl, *) {
    try {
        ctrl.Opt("Background" (focused ? UI_FILL_FOCUS : UI_FILL))
        ctrl.Redraw()                     ; Opt alone may not repaint the whole field at once
    }
}

; A flat button: a rounded pill drawn on the window's canvas with the text on top (see Canvas below).
; style: "" = grey pill with blue text, "primary" = blue pill with white text.
; In a window without a canvas it is a plain rectangle of exactly x, y, w, h. Returns the text control (click target).
; Hover and press feedback: a grey pill's blue text brightens under the mouse and dims while pressed;
; a primary (blue) pill turns a lighter blue under the mouse and a deeper blue while pressed.
AddButton(g, x, y, w, h, text, onClick, font := "s10 norm", style := "", face := UI_FONT) {
    primary := (style = "primary")
    fill := primary ? ACCENT : UI_FILL
    col  := primary ? "FFFFFF" : ACCENT
    r := CanvasOf(g) ? Min(8, h // 2) : 0
    pill := r ? CanvasPill(g, x, y, w, h, fill, r) : ""
    g.SetFont(font, face)
    ; on a pill the text sits inside its straight part, so its square corners never show
    inset := r ? 1 : 0
    btn := g.Add("Text", Format("x{} y{} w{} h{} +0x200 Center c{} Background{}", x + r // 2, y + inset, w - r, h - 2 * inset, col, fill), text)
    btn.OnEvent("Click", FlatButtonClick.Bind(onClick))
    downFill := primary ? BlendColor(ACCENT, UI_GROUND, 0.3) : fill
    flatButtons[btn.Hwnd] := {on: true, color: col, ctrl: btn, pill: pill, look: "normal"
        , fill: fill, hoverFill: primary ? BlendColor(ACCENT, "FFFFFF", 0.15) : fill, downFill: downFill
        , hoverText: primary ? col : BlendColor(ACCENT, "FFFFFF", 0.3)
        , downText: BlendColor(col, downFill, primary ? 0.15 : 0.45)
        , shownText: col, shownFill: fill}
    if !windowButtons.Has(g.Hwnd)
        windowButtons[g.Hwnd] := []
    windowButtons[g.Hwnd].Push(btn.Hwnd)
    return btn
}

; Mixes two "RRGGBB" colours: t = 0 gives a, t = 1 gives b.
BlendColor(a, b, t) {
    a := Integer("0x" a), b := Integer("0x" b), out := ""
    for shift in [16, 8, 0] {
        ca := (a >> shift) & 0xFF, cb := (b >> shift) & 0xFF
        out .= Format("{:02X}", Round(ca + (cb - ca) * t))
    }
    return out
}

flatButtons := Map()                  ; text control handle -> {on, color, ctrl, pill, look, colours...}
OnMessage(0x203, FlatButtonDoubleClick)   ; WM_LBUTTONDBLCLK
OnMessage(0x201, FlatButtonMouseDown)     ; WM_LBUTTONDOWN: pressed look
OnMessage(0x202, FlatButtonMouseUp)       ; WM_LBUTTONUP: back to the hover look

; A quick second click on a Text control arrives as a double-click: AutoHotkey would report it as
; DoubleClick (not Click) and Windows would copy the button's text to the clipboard. Turn it back
; into a normal click, so fast repeated clicks (Vol +, Restart) all count.
FlatButtonDoubleClick(wParam, lParam, msg, hwnd) {
    if !flatButtons.Has(hwnd)
        return
    DllCall("PostMessage", "Ptr", hwnd, "UInt", 0x201, "Ptr", wParam, "Ptr", lParam)   ; WM_LBUTTONDOWN
    return 0                                  ; handled: no DoubleClick event, no clipboard copy
}
windowButtons := Map()                ; window handle -> its flat buttons' handles

; Before a window is destroyed: drop what the shared lists keep about it, so a new window that
; Windows gives the same handle later never inherits it.
ForgetWindow(g) {
    global hoverHwnd
    try {
        h := g.Hwnd
        if canvases.Has(h) {                  ; free the canvas bitmap (the control doesn't on destroy)
            old := DllCall("SendMessage", "Ptr", canvases[h].pic.Hwnd, "UInt", 0x172, "Ptr", 0, "Ptr", 0, "Ptr")
            if old
                DllCall("DeleteObject", "Ptr", old)
            canvases.Delete(h)
        }
        if windowButtons.Has(h) {
            for b in windowButtons[h] {
                if (b = hoverHwnd) {          ; the mouse was on it: stop watching it
                    hoverHwnd := 0
                    SetTimer(ShowButtonTip, 0)
                    SetTimer(ButtonTipCheck, 0)
                    ToolTip(, , , 2)
                }
                if flatButtons.Has(b)
                    flatButtons.Delete(b)
                if buttonTips.Has(b)
                    buttonTips.Delete(b)
            }
            windowButtons.Delete(h)
        }
    }
}

FlatButtonClick(onClick, ctrl, info*) {
    if (flatButtons.Has(ctrl.Hwnd) && !flatButtons[ctrl.Hwnd].on)
        return                        ; switched off: looks grey and does nothing
    onClick.Call(ctrl, info*)
}

; Switches a flat button on or off (grey text). Use this instead of .Enabled, which would draw the
; text the old Windows way.
SetButtonEnabled(btn, on) {
    if !flatButtons.Has(btn.Hwnd) {
        btn.Enabled := on
        return
    }
    b := flatButtons[btn.Hwnd]
    if (b.on = (on ? true : false))
        return
    b.on := on ? true : false
    FlatButtonShow(btn.Hwnd)              ; a switched-off button shows no hover or press look
}

; Sets a flat button's look ("normal", "hover" or "down") and draws it if that changes its colours.
SetButtonLook(hwnd, look) {
    if !flatButtons.Has(hwnd)
        return
    flatButtons[hwnd].look := look
    FlatButtonShow(hwnd)
}

FlatButtonShow(hwnd) {
    b := flatButtons[hwnd]
    look := b.on ? b.look : "normal"
    text := !b.on ? UI_MUTED : (look = "hover") ? b.hoverText : (look = "down") ? b.downText : b.color
    fill := (look = "hover") ? b.hoverFill : (look = "down") ? b.downFill : b.fill
    try {                                 ; the window may be gone already
        if (fill != b.shownFill) {
            b.shownFill := fill
            b.ctrl.Opt("Background" fill)
            if IsObject(b.pill) {
                b.pill.color := fill
                CanvasRefresh(b.ctrl.Gui, b.pill)
            }
        }
        if (text != b.shownText) {
            b.shownText := text
            b.ctrl.SetFont("c" text)
        }
    }
}

FlatButtonMouseDown(wParam, lParam, msg, hwnd) {
    if !flatButtons.Has(hwnd)
        return                            ; (no return value: other handlers of this message still run)
    if (hwnd != hoverHwnd)
        HoverEnter(hwnd, "down")          ; clicked without moving the mouse first: draw the pill once
    else
        SetButtonLook(hwnd, "down")
}

FlatButtonMouseUp(wParam, lParam, msg, hwnd) {
    if (flatButtons.Has(hwnd) && flatButtons[hwnd].look = "down")
        SetButtonLook(hwnd, (hwnd = hoverHwnd) ? "hover" : "normal")
}

; ---- hover: flat buttons light up under the mouse, and buttons with a tip show what they do
; after the mouse rests on them for a moment. One button at a time; a 100 ms check runs only
; while the mouse is on one, and notices when it leaves the window.
buttonTips := Map()                   ; button handle -> text
hoverHwnd := 0
OnMessage(0x200, ButtonTipMouseMove)  ; WM_MOUSEMOVE

SetButtonTip(ctrl, text) {
    buttonTips[ctrl.Hwnd] := text
}

; The same hover tip on a plain text control (it needs SS_NOTIFY, +0x100, to get the mouse).
; "" removes it. The control is listed with its window's buttons, so ForgetWindow drops its tip too.
SetTextTip(ctrl, text) {
    h := ctrl.Hwnd
    if (text = "") {
        if buttonTips.Has(h)
            buttonTips.Delete(h)
        return
    }
    if !buttonTips.Has(h) {
        gh := ctrl.Gui.Hwnd
        if !windowButtons.Has(gh)
            windowButtons[gh] := []
        windowButtons[gh].Push(h)
    }
    buttonTips[h] := text
}

ButtonTipMouseMove(wParam, lParam, msg, hwnd) {
    if (hwnd = hoverHwnd)
        return
    known := buttonTips.Has(hwnd) || flatButtons.Has(hwnd)
    if (hoverHwnd)
        HoverLeave()                      ; moved from a button onto something else in our windows
    if known
        HoverEnter(hwnd)
}

HoverEnter(hwnd, look := "hover") {
    global hoverHwnd
    if hoverHwnd
        HoverLeave()
    hoverHwnd := hwnd
    SetButtonLook(hwnd, look)
    if buttonTips.Has(hwnd)
        SetTimer(ShowButtonTip, -450)
    SetTimer(ButtonTipCheck, 100)
}

HoverLeave() {
    global hoverHwnd
    old := hoverHwnd
    hoverHwnd := 0
    SetTimer(ShowButtonTip, 0)
    SetTimer(ButtonTipCheck, 0)
    ToolTip(, , , 2)
    SetButtonLook(old, (IsSet(eggResetFocused) && eggResetFocused && IsObject(eggResetBtn) && old = eggResetBtn.Hwnd) ? "hover" : "normal")
}

ShowButtonTip() {
    if (hoverHwnd && buttonTips.Has(hoverHwnd))
        ToolTip(buttonTips[hoverHwnd], , , 2)
}

; Ends the hover once the mouse has left the button (also out of the window, where we get no
; mouse messages), and ends a press whose button-up went elsewhere.
ButtonTipCheck() {
    ctl := 0
    try MouseGetPos(, , , &ctl, 2)
    if (ctl != hoverHwnd) {
        HoverLeave()
        return
    }
    if (flatButtons.Has(ctl) && flatButtons[ctl].look = "down") {
        vk := DllCall("GetSystemMetrics", "Int", 23) ? 2 : 1    ; SM_SWAPBUTTON: the primary button
        if (DllCall("GetAsyncKeyState", "Int", vk, "Short") >= 0)
            SetButtonLook(ctl, "hover")
    }
}

; ============================================================================
;  Canvas: the rounded cards and button pills of a window, drawn smoothly (anti-aliased) by GDI+
;  into one picture that sits behind all controls. Call CanvasStart right after creating the window
;  (before any control, so the picture is at the bottom), register shapes while building, and
;  CanvasPaint once the window is shown. Coordinates are the window's own (DPI-scaled) units.
; ============================================================================
canvases := Map()                     ; window handle -> {pic, w, h, shapes}
gdipReady := 0                        ; GDI+ session token (0 = not started or not available)

EnsureGdip() {
    global gdipReady
    if gdipReady
        return true
    si := Buffer(A_PtrSize = 8 ? 24 : 16, 0)  ; GdiplusStartupInput, version 1
    NumPut("UInt", 1, si)
    token := 0
    try {
        DllCall("LoadLibrary", "Str", "gdiplus", "Ptr")   ; keep it loaded: DllCall would unload it again
        if !DllCall("gdiplus\GdiplusStartup", "UPtr*", &token, "Ptr", si, "Ptr", 0)
            gdipReady := token
    }
    return gdipReady != 0
}

CanvasStart(g, w, h := 1) {
    pic := g.Add("Picture", Format("x0 y0 w{} h{} 0xE", w, h))   ; 0xE: a bitmap we set ourselves
    canvases[g.Hwnd] := {pic: pic, w: w, h: h, shapes: []}
}

; The window's final height, once every row is placed.
CanvasFinish(g, h) {
    if (c := CanvasOf(g)) {
        c.h := h
        c.pic.Move(0, 0, c.w, h)
    }
}

CanvasOf(g) => (IsObject(g) && canvases.Has(g.Hwnd)) ? canvases[g.Hwnd] : ""

; A card: returns the shape, so its height can be set once the rows are placed (shape.h := ...).
CanvasCard(g, y, h := 0, x := CARD_X, w := CARD_W) {
    c := CanvasOf(g)
    shape := {kind: "card", x: x, y: y, w: w, h: h, color: UI_BG, r: CARD_RADIUS}
    if c
        c.shapes.Push(shape)
    return shape
}

; A pill: returns the shape ("" without a canvas), so its colour can change later (see CanvasRefresh).
CanvasPill(g, x, y, w, h, color, r) {
    if !(c := CanvasOf(g))
        return ""
    shape := {kind: "pill", x: x, y: y, w: w, h: h, color: color, r: r}
    c.shapes.Push(shape)
    return shape
}

; Draws the ground and every shape at the picture's real pixel size.
CanvasPaint(g) {
    c := CanvasOf(g)
    if (c && CanvasRender(c))
        WinRedraw(g.Hwnd)                     ; the picture was drawn over the controls: draw them on top again
}

; After a shape's colour changed (a button under the mouse): draws the picture again, but shows only
; that shape's area anew, with the controls on it, so the rest of the window doesn't flicker.
CanvasRefresh(g, shape) {
    c := CanvasOf(g)
    if (!c || !gdipReady)
        return
    pic := c.pic.Hwnd
    DllCall("SendMessage", "Ptr", pic, "UInt", 0xB, "Ptr", 0, "Ptr", 0)       ; WM_SETREDRAW off: the new
    try {                                                                      ; picture must not paint over
        done := CanvasRender(c)                                                ; the controls right away
    } finally {
        DllCall("SendMessage", "Ptr", pic, "UInt", 0xB, "Ptr", 1, "Ptr", 0)
    }
    if !done
        return
    sc := c.scale, rc := Buffer(16)
    NumPut("Int", Floor(shape.x * sc) - 1, "Int", Floor(shape.y * sc) - 1
         , "Int", Ceil((shape.x + shape.w) * sc) + 1, "Int", Ceil((shape.y + shape.h) * sc) + 1, rc)
    ; RDW_INVALIDATE | RDW_ALLCHILDREN | RDW_UPDATENOW: the picture (first in z-order), then the controls on it
    DllCall("RedrawWindow", "Ptr", g.Hwnd, "Ptr", rc, "Ptr", 0, "UInt", 0x181)
}

; Draws every shape into a new bitmap and gives it to the picture. Returns true if it did.
CanvasRender(c) {
    try WinGetPos(, , &pw, &ph, c.pic.Hwnd)
    catch
        return false
    if (pw < 1 || ph < 1)
        return false
    if !EnsureGdip() {                        ; no GDI+: plain colours, still readable
        c.pic.Opt("Background" UI_GROUND)
        return false
    }
    sc := pw / c.w                            ; pixels per window unit (display scaling)
    c.scale := sc
    bmp := 0, gfx := 0, hbm := 0
    if DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", pw, "Int", ph, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", &bmp)
        return false
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", bmp, "Ptr*", &gfx)
    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", gfx, "Int", 4)          ; anti-aliased
    DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", gfx, "Int", 4)        ; half: crisp edges
    DllCall("gdiplus\GdipGraphicsClear", "Ptr", gfx, "UInt", 0xFF000000 | Integer("0x" UI_GROUND))
    for sh in c.shapes {
        if (sh.h <= 0 || sh.w <= 0)
            continue
        brush := 0, path := 0
        DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0xFF000000 | Integer("0x" sh.color), "Ptr*", &brush)
        DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &path)
        x := sh.x * sc, y := sh.y * sc, w := sh.w * sc, h := sh.h * sc, d := 2 * sh.r * sc
        d := Min(d, w, h)
        DllCall("gdiplus\GdipAddPathArc", "Ptr", path, "Float", x, "Float", y, "Float", d, "Float", d, "Float", 180, "Float", 90)
        DllCall("gdiplus\GdipAddPathArc", "Ptr", path, "Float", x + w - d, "Float", y, "Float", d, "Float", d, "Float", 270, "Float", 90)
        DllCall("gdiplus\GdipAddPathArc", "Ptr", path, "Float", x + w - d, "Float", y + h - d, "Float", d, "Float", d, "Float", 0, "Float", 90)
        DllCall("gdiplus\GdipAddPathArc", "Ptr", path, "Float", x, "Float", y + h - d, "Float", d, "Float", d, "Float", 90, "Float", 90)
        DllCall("gdiplus\GdipClosePathFigure", "Ptr", path)
        DllCall("gdiplus\GdipFillPath", "Ptr", gfx, "Ptr", brush, "Ptr", path)
        DllCall("gdiplus\GdipDeletePath", "Ptr", path)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", brush)
    }
    DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "Ptr", bmp, "Ptr*", &hbm, "UInt", 0xFF000000 | Integer("0x" UI_GROUND))
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", gfx)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", bmp)
    if !hbm
        return false
    old := DllCall("SendMessage", "Ptr", c.pic.Hwnd, "UInt", 0x172, "Ptr", 0, "Ptr", hbm, "Ptr")   ; STM_SETIMAGE
    if old
        DllCall("DeleteObject", "Ptr", old)
    if (DllCall("SendMessage", "Ptr", c.pic.Hwnd, "UInt", 0x173, "Ptr", 0, "Ptr", 0, "Ptr") != hbm)   ; the control kept a copy
        DllCall("DeleteObject", "Ptr", hbm)
    return true
}

; ============================================================================
; The PiP (always on top) toggle: identical, top-right, in every window.
; `right` = x of the right edge, `y` = top. Pass transparent for a window with a background picture.
AddPiPToggle(g, key, right, y, transparent := false) {
    g.SetFont(UI_SMALL, UI_FONT)
    bg := transparent ? "BackgroundTrans" : CanvasOf(g) ? "Background" UI_GROUND : ""   ; on the ground, above the cards
    ctl := g.Add("Text", Format("x{} y{} w84 h20 Right {} vTxtPiP", right - 84, y, bg))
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
    g["TxtPiP"].SetFont(UI_SMALL " c" (on ? ACCENT : UI_MUTED), UI_FONT)
    try WinRedraw(g.Hwnd)                 ; no leftover pixels from the previous text
}

; Footer shared by the timers: sync dot, atomic time of day, sync status, Sync button.
; Returns the controls for UpdateClockFooter().
AddClockFooter(g, y) {
    g.SetFont("s12 norm", UI_FONT)              ; norm: not bold from an earlier SetFont
    dot := g.Add("Text", "x20 y" y " w16 h24 +0x200 c" COL_BAD, Chr(0x25CF))
    g.SetFont("s12 bold", "Consolas")
    time := g.Add("Text", "x40 y" y " w84 h24 +0x200 c" UI_TEXT, "--:--:--")
    status := AddHint(g, 130, y, 140, "")
    AddButton(g, 274, y, 66, 24, "Sync", StartClockSync, UI_SMALL)
    return {dot: dot, time: time, status: status, dotColor: ""}
}

UpdateClockFooter(f, nowA) {
    SetIfChanged(f.time, LocalClockStr(nowA))
    SetIfChanged(f.status, ClockStatusText())
    col := ClockDotColor()
    if (col != f.dotColor) {
        f.dotColor := col
        f.dot.SetFont("c" col " s12 norm", UI_FONT)
    }
}


; ============================================================================
;  Sound: settings, playback and the rows shown in the windows
;  The volume only scales our own sounds; the Windows volume is never touched.
; ============================================================================
SOUND_KINDS := Map("headsUp", "HeadsUpSound", "tick", "TickSound", "hatch", "HatchSound", "honey", "HoneySound")
QUIET_TICK_VOLUME := 0.6              ; the per-tick sound plays a little quieter than the alerts

soundFiles := Map()                   ; kind -> file the user picked ("" = built-in sound)
builtinReady := Map()                 ; kind -> true once this run has unpacked its built-in sound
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

; kind: "headsUp" | "tick" | "hatch" | "honey". The tick plays at QUIET_TICK_VOLUME of the volume.
PlayAlertSound(kind) {
    path := soundFiles[kind]
    if (path = "" || !FileExist(path))
        path := BuiltinSoundPath(kind)
    if (path = "") {
        SoundBeep(523, 150)
        return
    }
    if (masterVolume = 0)                         ; volume 0: stay silent (the fallback below has no volume)
        return
    SetAppVolume(masterVolume)
    if !PlayFile(path, kind)
        try SoundPlay(path)                       ; the program's volume applies here too
}

; Plays the file with MCI. Some devices refuse a file, so try two. The tick tries first the device
; that can set a volume for one sound; where that fails, the tick plays at the slider volume.
PlayFile(path, kind) {
    alias := "pmt_" kind
    mci := "winmm\mciSendStringW"
    types := (kind = "tick") ? ["type mpegvideo ", ""] : ["", "type mpegvideo "]
    for deviceType in types {
        DllCall(mci, "Str", "close " alias, "Ptr", 0, "UInt", 0, "Ptr", 0)
        if DllCall(mci, "Str", 'open "' path '" ' deviceType 'alias ' alias, "Ptr", 0, "UInt", 0, "Ptr", 0)
            continue
        if (kind = "tick")                            ; 0..1000 of the program's volume
            DllCall(mci, "Str", "setaudio " alias " volume to " Round(QUIET_TICK_VOLUME * 1000), "Ptr", 0, "UInt", 0, "Ptr", 0)
        if !DllCall(mci, "Str", "play " alias, "Ptr", 0, "UInt", 0, "Ptr", 0)
            return true
    }
    DllCall(mci, "Str", "close " alias, "Ptr", 0, "UInt", 0, "Ptr", 0)
    return false
}

; The volume of this program's own sounds (0..100): the channel volume of its audio session, so it
; applies to every way a sound is played (MCI with any device type, SoundPlay). Set for the whole
; program, never per sound: changing it while a sound plays would change that sound too.
; Other programs and the Windows volume stay as they are.
SetAppVolume(vol) {
    v := Round(Min(100, Max(0, vol)) / 100 * 0xFFFF)
    try DllCall("winmm\waveOutSetVolume", "Ptr", 0, "UInt", v | (v << 16))   ; left and right channel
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
; The buttons are 52 wide (44 for the text inside the pill, about 1.5 times what "Reset" needs), so the
; labels don't clip at 125 % or 150 % scaling, where Windows draws text a little wider than the scaled box. The file name gets what is left; Windows cuts
; it with "…" where it really ends (SS_ENDELLIPSIS, right at any scaling), and hovering it shows it whole.
AddSoundRow(g, kind, label, y, toggle := "") {
    if IsObject(toggle) {
        g.SetFont(UI_BODY, UI_FONT)
        chk := g.Add("Checkbox", Format("x20 y{} w70 h24 -Theme c{} {}", y, UI_TEXT, toggle.on ? "Checked" : ""), label)
        chk.OnEvent("Click", toggle.handler)
    } else {
        AddLabel(g, 20, y, 70, label)
    }
    name := AddHint(g, 94, y, 76, "")
    name.Opt("+0x4100")                           ; SS_ENDELLIPSIS | SS_NOTIFY (mouse messages for the tip)
    AddButton(g, 176, y, 52, 24, "Pick", PickSoundFile.Bind(kind), UI_SMALL)
    AddButton(g, 232, y, 52, 24, "Test", (*) => PlayAlertSound(kind), UI_SMALL)
    reset := AddButton(g, 288, y, 52, 24, "Reset", (*) => SetSoundFile(kind, ""), UI_SMALL)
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
    PlayAlertSound(kind)
}

; Shows the picked file's name (blank for the built-in sound), whole in its hover tip;
; Reset only works for a picked file.
RefreshSoundRows() {
    for kind, row in soundRows {
        try {
            path := soundFiles[kind]
            SplitPath(path, &file)
            if (row.name.Text !== file) {
                row.name.Text := file
                SetTextTip(row.name, file)
            }
            SetButtonEnabled(row.reset, path != "")
        }
    }
}

; Volume row: label, slider, percentage.
AddVolumeRow(g, y) {
    AddLabel(g, 20, y, 70, "Volume")
    g.SetFont(UI_SMALL, UI_FONT)
    ; AltSubmit: the value (and the % next to it) follows the thumb while dragging, not only on release
    sld := g.Add("Slider", Format("x94 y{} w190 h24 Range0-100 AltSubmit NoTicks -Theme Background{}", y, UI_BG), masterVolume)
    pct := g.Add("Text", Format("x290 y{} w50 h24 +0x200 Right c{}", y, UI_TEXT), masterVolume "%")
    row := {slider: sld, pct: pct}
    sld.OnEvent("Change", OnVolumeChange)
    volumeRows.Push(row)
    return row
}

OnVolumeChange(ctrl, *) {
    global masterVolume
    masterVolume := ctrl.Value
    SetAppVolume(masterVolume)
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
