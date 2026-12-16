; ============================================================================
;  Grid Overlay
;  Draws a click-through 10x6 grid over the PokeMMO PC box so clicking Pokemon
;  is easier, plus a frame around the Breed box. It only draws on top of the
;  screen; it never touches the game.
;
;  Profiles: a profile is a name plus two rectangles (the grid and the Breed box,
;  each X Y W H and a color). Players keep one profile per monitor / UI scale and
;  can share them as a single line of text (a share code).
;
;  Settings.ini layout
;    [General]            ToggleKey=F9
;    [Grid]               ActiveProfile=<profile name>
;    [GridProfile <n>]    Name, GridX, GridY, GridW, GridH, GridColor,
;                         BreedX, BreedY, BreedW, BreedH, BreedColor,
;                         LineWidth (1..6, default 3), Opacity (20..100 %, default 100)
;  (the old sections [1440] and [1080] are read once, to create the first two profiles)
;
;  Share code format (one line, no spaces):
;    PMTGRID2:<name>|<gx>,<gy>,<gw>,<gh>,<gcolor>|<bx>,<by>,<bw>,<bh>,<bcolor>|<lw>,<op>|<check>
;    PMTGRID1:<name>|<gx>,<gy>,<gw>,<gh>,<gcolor>|<bx>,<by>,<bw>,<bh>,<bcolor>|<check>
;      name   the profile name with every space written as "_". Letters, digits,
;             space and  . @ ( ) × -  only, 1 to 32 characters (no "_" or "|").
;      x,y    whole numbers, -100000..100000 (screen pixels; negative = left/above the main screen)
;      w,h    whole numbers, 1..100000
;      color  6 hex digits RRGGBB, not 000000 (black is the see-through color)
;      lw,op  line width 1..6 and opacity 20..100 (version 2 only)
;      check  4 hex digits: start with 0, then for every character c of the text before
;             the last "|" (the whole line from "PMTGRID" on, colors in capitals,
;             numbers without leading zeros): sum = (sum * 31 + codepoint(c)) mod 65521
;  Version 1 codes (no lw,op) get line width 3 and opacity 100. A profile with exactly those
;  values is still copied as version 1, so older versions of the program can read it.
;  A pasted code is only ever parsed as text and checked; nothing in it is run.
; ============================================================================
GRID_TITLE       := "Grid Overlay"
GRID_W           := 560
GRID_GAME_WINDOW := "ahk_exe PokeMMO.exe"   ; the game's process; the toggle key works in it when "works everywhere" is off (Settings.ini [General] GameWindow overrides)
GRID_DEFAULT_KEY := "F9"              ; for new installs; a key you saved yourself stays
GRID_CODE_PREFIX := "PMTGRID"          ; then the version and ":"
GRID_NAME_MAX    := 32

GRID_FIELDS := ["GridX", "GridY", "GridW", "GridH"
              , "BreedX", "BreedY", "BreedW", "BreedH"
              , "GridColor", "BreedColor"
              , "LineWidth", "Opacity"]
GRID_STYLE := Map("LineWidth", [1, 6], "Opacity", [20, 100])      ; allowed range of each style field

GRID_COLS         := 10
GRID_ROWS         := 6
GRID_LINE_PX      := 3                ; default line width; the Breed frame is 1 px thicker

GRID_COLX := [104, 164, 224, 284, 344]     ; settings window columns: X, Y, W, H, Color (52 wide, 8 apart; Color 70)
GRID_MAX_PX := 100000                       ; sanity limit for any coordinate or size

; The two profiles every install starts with (also the template for "New").
GRID_DEFAULT_PROFILES := [
    Map("Name", "2560×1440 @ 1.75 UI Scaling"
      , "GridX", 907, "GridY", 542, "GridW", 1103, "GridH", 546
      , "BreedX", 1591, "BreedY", 888, "BreedW", 277, "BreedH", 99
      , "GridColor", "00FFFF", "BreedColor", "FF33CC", "LineWidth", GRID_LINE_PX, "Opacity", 100),
    Map("Name", "1920×1080 @ 1.5 UI Scaling"
      , "GridX", 646, "GridY", 382, "GridW", 936, "GridH", 472
      , "BreedX", 1230, "BreedY", 680, "BreedW", 236, "BreedH", 86
      , "GridColor", "00FFFF", "BreedColor", "FF33CC", "LineWidth", GRID_LINE_PX, "Opacity", 100)]

gridProfiles := []                    ; array of Maps: "Id", "Name" and every GRID_FIELDS entry
gridActive := 0                       ; index in gridProfiles of the profile that is in use
gridEdits := Map()                    ; settings window edit controls: "toggle" and the GRID_FIELDS
gridToggleKey := GRID_DEFAULT_KEY
gridToggleGlobal := true              ; false: the toggle key works only while the game is the active window
gridGameWindow := GRID_GAME_WINDOW    ; the WinActive match for the game (see GridHotkeyActive)
gridGui := ""                         ; settings window
gridProfileDdl := ""                  ; its profile dropdown
gridOverlay := ""                     ; the overlay window, while one exists
gridVisible := false
gridPicking := false                  ; an area is being picked right now
gridSetup := ""                       ; the running "Fit on screen" setup (see StartGridSetup), or ""

; ============================================================================
;  Settings
; ============================================================================
LoadGridSettings() {
    global gridToggleKey, gridToggleGlobal, gridGameWindow, gridProfiles, gridActive
    gridToggleKey := Trim(IniRead(CONFIG_FILE, "General", "ToggleKey", GRID_DEFAULT_KEY))
    gridToggleGlobal := IniRead(CONFIG_FILE, "General", "GlobalToggle", "1") != "0"
    gridGameWindow := Trim(IniRead(CONFIG_FILE, "General", "GameWindow", GRID_GAME_WINDOW))
    if (gridGameWindow = "")
        gridGameWindow := GRID_GAME_WINDOW
    if (gridToggleKey = "")
        gridToggleKey := GRID_DEFAULT_KEY

    gridProfiles := []
    for id in GridProfileIds() {
        p := LoadGridProfile(id)
        p["Name"] := UniqueGridName(p["Name"], gridProfiles)
        gridProfiles.Push(p)
    }
    if (gridProfiles.Length = 0)
        MigrateGridProfiles()

    gridActive := 1
    wanted := IniRead(CONFIG_FILE, "Grid", "ActiveProfile", "")
    for i, p in gridProfiles {
        if (p["Name"] = wanted) {
            gridActive := i
            break
        }
    }
}

; The numbers of every "[GridProfile <n>]" section, in order.
GridProfileIds() {
    ids := [], found := ""
    try sections := IniRead(CONFIG_FILE)
    catch
        return ids
    Loop Parse, sections, "`n", "`r" {
        if RegExMatch(A_LoopField, "^GridProfile (\d{1,6})$", &m)
            found .= (found = "" ? "" : "`n") Integer(m[1])
    }
    if (found != "")
        Loop Parse, Sort(found, "N U"), "`n"
            ids.Push(Integer(A_LoopField))
    return ids
}

LoadGridProfile(id) {
    section := "GridProfile " id
    def := GRID_DEFAULT_PROFILES[1]
    name := Trim(IniRead(CONFIG_FILE, section, "Name", ""))
    p := Map("Id", id, "Name", IsValidGridName(name) ? name : "Profile " id)
    for field in GRID_FIELDS
        p[field] := ReadGridValue(section, field, field, def[field])
    return p
}

SaveGridProfile(p) {
    section := "GridProfile " p["Id"]
    try {
        IniWrite(p["Name"], CONFIG_FILE, section, "Name")
        for field in GRID_FIELDS
            IniWrite(p[field], CONFIG_FILE, section, field)
    } catch {
        ShowTip("Couldn't write " CONFIG_FILE, 4000)
    }
}

; First start after the update: turn the old [1440] / [1080] sections into the first two profiles.
MigrateGridProfiles() {
    for i, def in GRID_DEFAULT_PROFILES {
        oldSection := (i = 1) ? "1440" : "1080"
        p := Map("Id", i, "Name", def["Name"])
        for field in GRID_FIELDS
            p[field] := ReadGridValue(oldSection, StrReplace(field, "Breed", "Highlight"), field, def[field])
        gridProfiles.Push(p)
        SaveGridProfile(p)
    }
}

; One value from the ini, checked; a bad or missing value gives `def`.
ReadGridValue(section, key, field, def) {
    val := Trim(IniRead(CONFIG_FILE, section, key, def))
    if GRID_STYLE.Has(field)                      ; out of range: the nearest allowed value
        return IsNumber(val) ? GridClamp(Round(val), GRID_STYLE[field][1], GRID_STYLE[field][2]) : def
    if IsColorField(field) {
        val := StrUpper(LTrim(val, "#"))
        return (IsHexColor(val) && val != "000000") ? val : def
    }
    ok := IsNumber(val) && Abs(val) <= GRID_MAX_PX
    if (ok && RegExMatch(field, "[WH]$") && Round(val) < 1)
        ok := false                               ; a grid or frame needs a size
    return ok ? Round(val) : def
}

IsColorField(field) => InStr(field, "Color") > 0
IsHexColor(s) => RegExMatch(s, "i)^[0-9A-F]{6}$")
IsValidGridName(name) => (name = Trim(name) && RegExMatch(name, "^[\p{L}\p{N} .@()×-]{1," GRID_NAME_MAX "}\z"))

; `name`, or "name (2)", "name (3)" ... if a profile (other than gridProfiles[skip]) already has it.
UniqueGridName(name, list, skip := 0) {
    base := SubStr(name, 1, GRID_NAME_MAX - 6)       ; room for " (999)"
    candidate := name
    n := 1
    Loop {
        taken := false
        for i, p in list {
            if (i != skip && p["Name"] = candidate) {
                taken := true
                break
            }
        }
        if !taken
            return candidate
        n += 1
        candidate := base " (" n ")"
    }
}

NextGridId() {
    top := 0
    for p in gridProfiles
        top := Max(top, p["Id"])
    return top + 1
}

; ============================================================================
;  Share codes
; ============================================================================
GridShareBody(p, version) {
    body := GRID_CODE_PREFIX version ":" StrReplace(p["Name"], " ", "_")
        . "|" p["GridX"] "," p["GridY"] "," p["GridW"] "," p["GridH"] "," p["GridColor"]
        . "|" p["BreedX"] "," p["BreedY"] "," p["BreedW"] "," p["BreedH"] "," p["BreedColor"]
    if (version >= 2)
        body .= "|" p["LineWidth"] "," p["Opacity"]
    return body
}

; Version 1 while the style is the default, so older versions of the program can still read it.
GridShareCode(p) {
    plain := (p["LineWidth"] = GRID_LINE_PX && p["Opacity"] = 100)
    body := GridShareBody(p, plain ? 1 : 2)
    return body "|" Format("{:04X}", GridCodeChecksum(body))
}

GridCodeChecksum(text) {
    sum := 0
    Loop Parse, text
        sum := Mod(sum * 31 + Ord(A_LoopField), 65521)
    return sum
}

; Reads a share code out of `text` (anything around it is ignored). Returns "" and sets
; `profile` when it is valid, otherwise a message that says what is wrong.
ParseGridShareCode(text, &profile) {
    profile := ""
    pattern := "i)PMTGRID([12]):([^\s|]{1,64})\|(-?\d+,-?\d+,\d+,\d+,[0-9A-F]{6})\|(-?\d+,-?\d+,\d+,\d+,[0-9A-F]{6})(?:\|(\d{1,3}),(\d{1,3}))?\|([0-9A-F]{4})"
    if !RegExMatch(text, pattern, &m)
        return "The clipboard doesn't hold a grid share code (PMTGRID1 or PMTGRID2)."
    version := Integer(m[1])
    if ((version = 2) != (m[5] != ""))            ; line width and opacity: in version 2 only
        return "The share code is damaged: copy it again."
    name := StrReplace(m[2], "_", " ")
    if !IsValidGridName(name)
        return "The profile name in the code isn't allowed (letters, digits, spaces and . @ ( ) × - only, up to " GRID_NAME_MAX " characters)."
    p := Map("Name", name, "LineWidth", GRID_LINE_PX, "Opacity", 100)
    for i, part in [m[3], m[4]] {
        prefix := (i = 1) ? "Grid" : "Breed"
        v := StrSplit(part, ",")
        for k, axis in ["X", "Y", "W", "H"] {
            if (StrLen(v[k]) > 7)
                return "A number in the code is too long."
            n := Integer(v[k])
            if (Abs(n) > GRID_MAX_PX)
                return "A number in the code is out of range."
            if (k > 2 && n < 1)
                return "A width or height in the code is zero."
            p[prefix axis] := n
        }
        col := StrUpper(v[5])
        if (col = "000000")
            return "A color in the code is pure black, which is see-through."
        p[prefix "Color"] := col
    }
    if (version = 2) {
        for i, field in ["LineWidth", "Opacity"] {
            n := Integer(m[4 + i])
            if (n < GRID_STYLE[field][1] || n > GRID_STYLE[field][2])
                return "The line width or opacity in the code is out of range."
            p[field] := n
        }
    }
    if (Integer("0x" m[7]) != GridCodeChecksum(GridShareBody(p, version)))
        return "The checksum doesn't match: the code was changed or damaged while copying. Copy it again."
    profile := p
    return ""
}

; ============================================================================
;  The overlay
; ============================================================================
; show = false builds the grid hidden (it was hidden with the toggle key).
StartGridOverlay(show := true, quiet := false) {   ; quiet: no tooltip (a refresh behind a dialog)
    global gridOverlay, gridVisible, gridToggleKey

    if (gridActive < 1 || gridActive > gridProfiles.Length || IsObject(gridSetup))
        return
    prev := gridOverlay                   ; replaced only once the new one is up: no flicker on re-launch
    cfg := gridProfiles[gridActive]
    t := cfg["LineWidth"]

    ; The window is just big enough for the grid and the frame (clipped to the screens),
    ; not the whole desktop: less for Windows to composite, and nothing invisible on top of the game.
    left   := Min(cfg["GridX"], cfg["BreedX"])
    top    := Min(cfg["GridY"], cfg["BreedY"])
    right  := Max(cfg["GridX"] + cfg["GridW"] + t, cfg["BreedX"] + cfg["BreedW"])
    bottom := Max(cfg["GridY"] + cfg["GridH"] + t, cfg["BreedY"] + cfg["BreedH"])
    vx := SysGet(SM_XVIRTUALSCREEN)
    vy := SysGet(SM_YVIRTUALSCREEN)
    left   := Max(left, vx)
    top    := Max(top, vy)
    right  := Min(right, vx + SysGet(SM_CXVIRTUALSCREEN))
    bottom := Min(bottom, vy + SysGet(SM_CYVIRTUALSCREEN))

    ; click-through, borderless window; black is the transparent color.
    ; -DPIScale: every number here is a real screen pixel, the same unit Pick area measures.
    ov := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x80020 -DPIScale")    ; click-through + layered
    ov.BackColor := "000000"
    alpha := Round(cfg["Opacity"] * 255 / 100)
    DllCall("SetLayeredWindowAttributes", "Ptr", ov.Hwnd, "UInt", 0, "UChar", alpha, "UInt", 3)   ; black = see-through, the rest at Opacity

    for r in GridLineRects(cfg["GridX"] - left, cfg["GridY"] - top, cfg["GridW"], cfg["GridH"], t)
        AddBar(ov, r[1], r[2], r[3], r[4], cfg["GridColor"])
    for r in FrameRects(cfg["BreedX"] - left, cfg["BreedY"] - top, cfg["BreedW"], cfg["BreedH"], t + 1)
        AddBar(ov, r[1], r[2], r[3], r[4], cfg["BreedColor"])

    ov.Show(Format("x{} y{} w{} h{} {}", left, top, Max(right - left, 1), Max(bottom - top, 1), show ? "NoActivate" : "Hide"))

    gridOverlay := ov
    gridVisible := show
    if IsObject(prev)
        prev.Destroy()

    ; the toggle key is only grabbed while an overlay exists
    bound := SetGridHotkey(gridToggleKey)
    if !bound {
        gridToggleKey := GRID_DEFAULT_KEY
        bound := SetGridHotkey(gridToggleKey)
    }
    note := cfg["Name"] "`n" (bound ? "[" gridToggleKey "] shows / hides the grid" : "No toggle key: set one in Grid Overlay")
    if (!MonitorOf(cfg["GridX"] + cfg["GridW"] // 2, cfg["GridY"] + cfg["GridH"] // 2, false)
     && !MonitorOf(cfg["BreedX"] + cfg["BreedW"] // 2, cfg["BreedY"] + cfg["BreedH"] // 2, false))
        note .= "`nIt is outside every screen: press Fit on screen to bring it back."
    if (show && !quiet)
        ShowTip(note, 4000)
}

AddBar(g, x, y, w, h, color) {
    g.Add("Text", Format("x{} y{} w{} h{} Background{}", Round(x), Round(y), Round(w), Round(h), color))
}

; [x, y, w, h] of every line of the 10x6 grid whose top-left corner is at x0, y0.
; The overlay and the setup mode both draw from this, so they always look the same.
GridLineRects(x0, y0, w, h, t) {
    rects := []
    Loop GRID_COLS + 1
        rects.Push([x0 + Round((A_Index - 1) * w / GRID_COLS), y0, t, h + t])
    Loop GRID_ROWS + 1
        rects.Push([x0, y0 + Round((A_Index - 1) * h / GRID_ROWS), w + t, t])
    return rects
}

; [x, y, w, h] of the four sides of a frame: top, bottom, left, right.
FrameRects(x, y, w, h, t) => [[x, y, w, t], [x, y + h - t, w, t], [x, y, t, h], [x + w - t, y, t, h]]

ToggleGridOverlay(*) {
    global gridVisible
    if IsObject(gridSetup)                    ; during "Fit on screen" the key does nothing (Esc or Cancel ends it)
        return
    if !IsObject(gridOverlay) {
        ShowTip("No grid yet: press Launch in the Grid Overlay window.")
        return
    }
    gridVisible := !gridVisible
    if gridVisible
        gridOverlay.Show("NoActivate")
    else
        gridOverlay.Hide()
}

; The toggle key is one hotkey, created with a condition that is checked on every press:
; "works everywhere" ticked = always; unticked = only while the game window is active.
; Outside the game the key is not grabbed at all, so it reaches whatever window has focus.
GridHotkeyActive(*) {
    global gridToggleGlobal, gridGameWindow
    return gridToggleGlobal || WinActive(gridGameWindow)
}

SetGridHotkey(key) {
    if (gridToggleGlobal && GridKeyTypes(key))   ; e.g. "a" from an edited Settings.ini: it would stop "a" typing everywhere
        return false
    HotIf(GridHotkeyActive)
    ok := BindHotkey("grid", key, ToggleGridOverlay)
    HotIf("")
    return ok
}

; Switches the saved toggle key on or off (press-to-set uses this).
GridHotkeyState(on) {
    if !(slotKeys.Has("grid") && slotKeys["grid"] != "")
        return
    HotIf(GridHotkeyActive)
    try Hotkey(slotKeys["grid"], on ? "On" : "Off")
    HotIf("")
}

; ----------------------------------------------------------------------------
;  Press the key to set it. Capturing starts only when the user clicks the toggle box (never from
;  Tab or the window opening with the focus there). Meanwhile the grid's own hotkey is off (so
;  pressing it does not toggle the grid), the box says "press a key…" in grey, and the next key
;  pressed becomes the new value; Save applies it.
;  Keys are swallowed while capturing, so they do not reach the game or the box, except what must
;  keep working: Tab (moves the focus; Alt+Tab switches windows) and the modifiers on their own.
;  It ends on Esc (the saved key comes back), when the box loses the focus, a click elsewhere in the
;  window, the window closing, hiding or minimizing, after 10 s, and after one key was set.
; ----------------------------------------------------------------------------
GRID_CAPTURE_TEXT := "press a key…"
GRID_CAPTURE_SECONDS := 10
gridKeyCapture := ""                  ; {ih, before} while capturing, or ""

; WM_LBUTTONDOWN anywhere in the script (registered while the Grid window is open, called before
; the other handlers): a click on the toggle box starts capturing; a click on anything else in the
; Grid window ends it (a Save or Launch click must not read "press a key…"). Returns nothing, so
; the click itself is handled as usual.
GridToggleBoxClick(wParam, lParam, msg, hwnd) {
    if (!IsObject(gridGui) || !gridEdits.Has("toggle"))
        return
    if (hwnd = gridEdits["toggle"].Hwnd)
        BeginToggleKeyCapture()
    else if (IsObject(gridKeyCapture) && DllCall("GetAncestor", "Ptr", hwnd, "UInt", 2, "Ptr") = gridGui.Hwnd)   ; GA_ROOT
        EndToggleKeyCapture()
}

BeginToggleKeyCapture(*) {
    global gridKeyCapture
    if (IsObject(gridKeyCapture) || !IsObject(gridGui) || IsObject(gridSetup) || gridPicking)
        return
    box := gridEdits["toggle"]
    GridHotkeyState(false)
    ih := InputHook("T" GRID_CAPTURE_SECONDS)     ; never listens for longer than this
    ih.KeyOpt("{All}", "NS")                  ; notify about every key and swallow it ...
    ih.KeyOpt("{Tab}", "-S")                  ; ... but Tab still moves the focus, and Alt+Tab / Win+Tab still work
    ih.KeyOpt("{LCtrl}{RCtrl}{LAlt}{RAlt}{LShift}{RShift}{LWin}{RWin}", "-S")   ; a modifier on its own is never kept from Windows
    ih.OnKeyDown := CaptureToggleKey
    ih.OnEnd := GridCaptureEnded
    gridKeyCapture := {ih: ih, before: box.Value}
    box.SetFont("c" UI_MUTED)
    box.Value := GRID_CAPTURE_TEXT
    ih.Start()
    SetTimer(GridCaptureWatch, 200)
}

CaptureToggleKey(ih, vk, sc) {
    global gridToggleKey
    if (!IsObject(gridKeyCapture) || gridKeyCapture.ih != ih)
        return
    if (vk = 9)                               ; Tab: not a key to record; it moves the focus as usual
        return
    if (vk = 27) {                            ; Esc: keep the saved key
        EndToggleKeyCapture(gridToggleKey)
        return
    }
    if (vk = 16 || vk = 17 || vk = 18 || vk = 91 || vk = 92 || (vk >= 160 && vk <= 165))
        return                                ; a modifier alone is not a key: wait for the next one
    name := GetKeyName(Format("vk{:x}sc{:x}", vk, sc))
    if (name = "")
        return
    mods := (GetKeyState("Ctrl") ? "^" : "") (GetKeyState("Alt") ? "!" : "")
        . (GetKeyState("Shift") ? "+" : "") (GetKeyState("LWin") || GetKeyState("RWin") ? "#" : "")
    key := mods name
    if (gridEdits["global"].Value = 1 && GridKeyTypes(key)) {
        EndToggleKeyCapture()                 ; the box shows what it showed before
        SetTimer(() => GridTypingKeyError(key), -1)   ; the message box after the key hook has finished
        return
    }
    EndToggleKeyCapture(key)
    ShowTip("Set to " key " · press Save", 2500)
}

; The time ran out. (A capture that was stopped is no longer gridKeyCapture: nothing to do.)
GridCaptureEnded(ih) {
    if (IsObject(gridKeyCapture) && gridKeyCapture.ih = ih)
        EndToggleKeyCapture()
}

; Stops capturing. `value`: what the box shows afterwards; "" = what it showed before capturing.
EndToggleKeyCapture(value := "", *) {
    global gridKeyCapture
    if !IsObject(gridKeyCapture)
        return
    c := gridKeyCapture
    gridKeyCapture := ""                      ; first: Stop() below calls OnEnd, which comes back here
    SetTimer(GridCaptureWatch, 0)
    try c.ih.Stop()
    if (IsObject(gridGui) && gridEdits.Has("toggle")) {
        try {
            box := gridEdits["toggle"]
            box.SetFont("c" UI_TEXT)
            box.Value := IsObject(value) || value = "" ? c.before : value   ; (an event may pass the control)
        }
    }
    GridHotkeyState(true)                     ; the grid keeps its saved key until Save
}

; A safety net next to LoseFocus: capturing stops as soon as the box no longer has the keyboard
; focus (another window was activated) or the Grid window is hidden, minimized or gone.
GridCaptureWatch() {
    if !IsObject(gridKeyCapture) {
        SetTimer(GridCaptureWatch, 0)
        return
    }
    ok := false
    try ok := IsObject(gridGui) && DllCall("IsWindowVisible", "Ptr", gridGui.Hwnd)
        && !DllCall("IsIconic", "Ptr", gridGui.Hwnd)
        && DllCall("GetFocus", "Ptr") = gridEdits["toggle"].Hwnd
    if !ok
        EndToggleKeyCapture()
}

; True for a key that types something: a letter, digit or other single character, Space, a numpad
; digit, with no modifier or only Shift. Grabbed everywhere, it would stop that key from typing.
GridKeyTypes(key) {
    if (StrLen(key) = 1)
        return true
    if (InStr(key, " & ") || !RegExMatch(key, "^([~*$<>^!+#]*?)([^~*$<>^!+#].*|.)$", &m))
        return false
    if RegExMatch(m[1], "[\^!#]")
        return false
    name := m[2]
    try {
        full := GetKeyName(name)
        if (full != "")
            name := full
    }
    return StrLen(name) = 1 || name = "Space" || RegExMatch(name, "i)^Numpad\d$")
}

GridTypingKeyError(key) {
    try gridGui.Opt("+OwnDialogs")
    MsgBox("'" key "' can't be used while 'Works everywhere' is ticked: it would fire every time you type it, in every program."
        . "`nUse a key like F9, add Ctrl or Alt (^t, !g), or untick 'Works everywhere'.", GRID_TITLE, "Icon!")
}

; ============================================================================
;  Fit on screen: drag the grid and the Breed frame into place
;  Three windows while it runs, all destroyed again when it ends:
;    catcher  covers every screen at 1/255 opacity: invisible, but it gets every click,
;             so nothing reaches the game meanwhile. WS_EX_NOACTIVATE: clicking it
;             neither takes the focus from the hint bar nor raises it above the bar.
;    lines    the grid and the frame with corner handles, drawn like the overlay; click-through.
;    bar      the hint with Done / Cancel. Its Default button and Escape event give
;             Enter = done and Esc = cancel while the bar has the focus: no global hotkeys.
;  A drag is followed by a 15 ms timer that stops when the button is released.
; ============================================================================
GRID_SETUP_MIN  := Map("Grid", [100, 60], "Breed", [24, 16])      ; smallest W, H a drag can make
GRID_SETUP_HINT := "Drag the grid onto the PC box"
GRID_SETUP_KEYS := "Enter = done · Esc = cancel"

StartGridSetup(*) {
    global gridSetup
    if (IsObject(gridSetup) || gridPicking)
        return
    if !ApplyGridEditor()                         ; start from what the fields show (checked and saved; ends a key capture)
        return
    p := gridProfiles[gridActive]
    ; grab: how near an edge (in screen pixels) counts as on it
    s := {idx: gridActive, drag: "", rects: Map(), catcher: "", lines: "", bar: "", info: ""
        , vx: SysGet(SM_XVIRTUALSCREEN), vy: SysGet(SM_YVIRTUALSCREEN), t: p["LineWidth"]
        , hadOverlay: IsObject(gridOverlay), wasVisible: gridVisible}
    s.dpi := GridMonitorDpi(p["GridX"] + p["GridW"] // 2, p["GridY"] + p["GridH"] // 2)   ; the monitor the grid is on
    s.grab := Max(6, GridDpi(8, s.dpi))
    s.vr := s.vx + SysGet(SM_CXVIRTUALSCREEN)
    s.vb := s.vy + SysGet(SM_CYVIRTUALSCREEN)
    for which in ["Grid", "Breed"]
        s.rects[which] := FitSetupRect(s, which, p)

    gridSetup := s
    if s.hadOverlay
        gridOverlay.Hide()                        ; the setup draws its own copy
    if IsObject(gridGui)
        gridGui.Opt("+Disabled")                  ; nothing in it may change the profile meanwhile
    try {
        BuildSetupWindows(s, p)
    } catch as err {
        EndGridSetup(false)
        MsgBox("Couldn't start the setup:`n" err.Message, GRID_TITLE, "Icon!")
        return
    }
    OnMessage(0x201, GridSetupMouseDown)          ; WM_LBUTTONDOWN
    OnMessage(0x203, GridSetupMouseDown)          ; WM_LBUTTONDBLCLK: a quick second grab arrives as this
    OnMessage(0x20, GridSetupCursor)              ; WM_SETCURSOR
    SetTimer(GridSetupWatch, 500)
    ShowSetupNumbers(s)
}

; Ends the setup. save: keep the new numbers in the profile and show the normal grid;
; otherwise everything is as it was before the setup.
EndGridSetup(save) {
    global gridSetup, gridVisible
    s := gridSetup
    if !IsObject(s)
        return
    gridSetup := ""                               ; first: nothing below can start it again
    SetTimer(GridSetupTick, 0)
    SetTimer(GridSetupWatch, 0)
    OnMessage(0x201, GridSetupMouseDown, 0)
    OnMessage(0x203, GridSetupMouseDown, 0)
    OnMessage(0x20, GridSetupCursor, 0)
    for w in [s.bar, s.lines, s.catcher]
        if IsObject(w) {
            ForgetWindow(w)
            try w.Destroy()
        }

    if (save && s.idx <= gridProfiles.Length) {
        p := gridProfiles[s.idx].Clone()
        for which, q in s.rects
            for axis, v in q
                p[which axis] := v
        gridProfiles[s.idx] := p
        SaveGridProfile(p)
    }
    if IsObject(gridGui) {
        gridGui.Opt("-Disabled")
        LoadGridEditor()                          ; the saved numbers, or the old ones after a cancel
        try {                                     ; the focus goes back where the setup started
            if (WinGetMinMax("ahk_id " gridGui.Hwnd) = 0)
                WinActivate("ahk_id " gridGui.Hwnd)
        }
    }
    if (save || s.hadOverlay)                     ; the normal, click-through grid (rebuilt: the numbers may be new);
        StartGridOverlay(save || s.wasVisible)    ; a grid hidden before a cancelled setup stays hidden
}

; A safety net: if the hint bar is gone (closed some other way), the invisible catcher must go too.
GridSetupWatch() {
    s := gridSetup
    if !IsObject(s) {
        SetTimer(GridSetupWatch, 0)
        return
    }
    alive := false
    try alive := IsObject(s.bar) && WinExist("ahk_id " s.bar.Hwnd)
    if !alive
        EndGridSetup(false)
}

; ----------------------------------------------------------------------------
;  Pixels and DPI. Everything in this file is in one unit: the screen coordinates of this process,
;  which the cursor position (GridCursorPos), the monitor rectangles and the -DPIScale windows all
;  share, whatever DPI awareness the process runs with (system aware now, per-monitor aware if the
;  program ever switches; then they are physical pixels). Sizes of the setup's handles and hint
;  bar follow the DPI of the monitor they are on, as Windows reports it in that same unit
;  (GetDpiForMonitor gives the system DPI to a process that isn't per-monitor aware).
; ----------------------------------------------------------------------------
; Logical pixels (at 100 % display scaling) to screen pixels at `dpi`, for the -DPIScale windows.
GridDpi(n, dpi := A_ScreenDPI) => Round(n * dpi / 96)

; A font size in points for a -DPIScale window on a monitor at `dpi` (fonts are always made for A_ScreenDPI).
GridFontPt(pt, dpi) => Max(1, Round(pt * dpi / A_ScreenDPI))

; The DPI of the monitor nearest to the point x, y; A_ScreenDPI where Windows can't tell (Windows 7).
GridMonitorDpi(x, y) {
    dx := 0, dy := 0
    try {
        hmon := DllCall("MonitorFromPoint", "Int64", (x & 0xFFFFFFFF) | (y << 32), "UInt", 2, "Ptr")   ; POINT by value; MONITOR_DEFAULTTONEAREST
        if (hmon && DllCall("shcore\GetDpiForMonitor", "Ptr", hmon, "Int", 0, "UInt*", &dx, "UInt*", &dy, "Int") = 0 && dx >= 48)   ; MDT_EFFECTIVE_DPI
            return dx
    }
    return A_ScreenDPI
}

; The cursor in screen coordinates, without depending on any thread's CoordMode (Pick area and the setup).
GridCursorPos(&x, &y) {
    pt := Buffer(8, 0)
    DllCall("GetCursorPos", "Ptr", pt)
    x := NumGet(pt, 0, "Int"), y := NumGet(pt, 4, "Int")
}

; WM_DPICHANGED: the overlay and the setup windows are laid out in screen pixels and must keep their
; exact size and place when a monitor's scaling changes or they span monitors (per-monitor aware only).
GridKeepPixels(wParam, lParam, msg, hwnd) {
    wins := [gridOverlay]
    if IsObject(gridSetup)
        wins.Push(gridSetup.catcher, gridSetup.lines, gridSetup.bar)
    for w in wins
        if (IsObject(w) && w.Hwnd = hwnd)
            return 0                              ; handled: nothing moves or resizes
}
OnMessage(0x2E0, GridKeepPixels)

GridClamp(v, lo, hi) => Max(lo, Min(v, hi))

; The profile's rectangle as a Map X Y W H, made to fit the screens so every part can be grabbed.
; One whose middle is on no monitor (a profile from another monitor layout) starts on the main monitor.
FitSetupRect(s, which, p) {
    w := GridClamp(p[which "W"], GRID_SETUP_MIN[which][1], s.vr - s.vx)
    h := GridClamp(p[which "H"], GRID_SETUP_MIN[which][2], s.vb - s.vy)
    x := p[which "X"]
    y := p[which "Y"]
    if !MonitorOf(x + w // 2, y + h // 2, false) {
        MonitorGet(MonitorGetPrimary(), &ml, &mt, &mr, &mb)
        w := Min(w, mr - ml)
        h := Min(h, mb - mt)
        x := ml + (mr - ml - w) // 2
        y := mt + (mb - mt - h) // 2
    }
    x := GridClamp(x, s.vx, s.vr - w)
    y := GridClamp(y, s.vy, s.vb - h)
    return Map("X", x, "Y", y, "W", w, "H", h)
}

BuildSetupWindows(s, p) {
    pos := Format("x{} y{} w{} h{} NoActivate", s.vx, s.vy, s.vr - s.vx, s.vb - s.vy)

    c := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +E0x08080000")     ; no-activate + layered
    c.BackColor := "000000"
    DllCall("SetLayeredWindowAttributes", "Ptr", c.Hwnd, "UInt", 0, "UChar", 1, "UInt", 2)   ; 1/255: invisible, still clickable
    s.catcher := c

    ln := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x80020 -DPIScale")      ; click-through + layered
    ln.BackColor := "000000"
    DllCall("SetLayeredWindowAttributes", "Ptr", ln.Hwnd, "UInt", 0, "UChar", 255, "UInt", 1)   ; black = see-through
    s.lines := ln
    s.ctrls := Map()
    for which in ["Grid", "Breed"] {
        count := ((which = "Grid") ? GRID_COLS + GRID_ROWS + 2 : 4) + 4      ; the lines, then 4 corner handles
        list := []
        Loop count
            list.Push(ln.Add("Text", "x0 y0 w1 h1 Background" p[which "Color"]))
        s.ctrls[which] := list
    }
    c.Show(pos)
    ln.Show(pos)                                  ; before the first layout: laying out a hidden window would show it early
    LayoutSetupLines(s)
    s.bar := BuildSetupBar(s)
}

; Puts every line and handle where the rectangles are now (window coordinates).
LayoutSetupLines(s) {
    t := s.t
    hs := Max(GridDpi(10, s.dpi), 3 * t)                 ; corner handle size
    DllCall("SendMessage", "Ptr", s.lines.Hwnd, "UInt", 0xB, "Ptr", 0, "Ptr", 0)   ; WM_SETREDRAW off: all lines move in one frame
    for which, q in s.rects {
        x := q["X"] - s.vx
        y := q["Y"] - s.vy
        if (which = "Grid")
            rects := GridLineRects(x, y, q["W"], q["H"], t)
        else
            rects := FrameRects(x, y, q["W"], q["H"], t + 1)
        for cx in [x, x + q["W"]]
            for cy in [y, y + q["H"]]
                rects.Push([cx - hs // 2, cy - hs // 2, hs, hs])
        ctrls := s.ctrls[which]
        for i, r in rects
            ctrls[i].Move(r[1], r[2], r[3], r[4])
    }
    DllCall("SendMessage", "Ptr", s.lines.Hwnd, "UInt", 0xB, "Ptr", 1, "Ptr", 0)
    DllCall("RedrawWindow", "Ptr", s.lines.Hwnd, "Ptr", 0, "Ptr", 0, "UInt", 0x185)   ; invalidate, erase, all children, now
}

; The hint bar, at the top of the monitor the grid is on (at the bottom if it would cover the grid),
; sized for that monitor's DPI.
BuildSetupBar(s) {
    g := s.rects["Grid"]
    mon := MonitorOf(g["X"] + g["W"] // 2, g["Y"] + g["H"] // 2, false)
    MonitorGetWorkArea(mon ? mon : MonitorGetPrimary(), &ml, &mt, &mr, &mb)
    d := GridMonitorDpi((ml + mr) // 2, (mt + mb) // 2)
    b := Gui("+AlwaysOnTop -Caption +ToolWindow +Border -DPIScale", GRID_TITLE)   ; -DPIScale: sizes via GridDpi
    b.BackColor := UI_BG
    b.OnEvent("Escape", (*) => EndGridSetup(false))
    b.OnEvent("Close", (*) => EndGridSetup(false))
    ; the settings windows' type: a white semibold title, grey s8 text, s10 semibold buttons
    b.SetFont("s" GridFontPt(10, d) " w600", UI_FONT)
    b.Add("Text", Format("x{} y{} w{} h{} +0x200 c{}", GridDpi(16, d), GridDpi(8, d), GridDpi(260, d), GridDpi(22, d), UI_TEXT), GRID_SETUP_HINT)
    b.SetFont("s" GridFontPt(8, d) " norm", UI_FONT)
    b.Add("Text", Format("x{} y{} w{} h{} +0x200 Right c{}", GridDpi(276, d), GridDpi(8, d), GridDpi(180, d), GridDpi(22, d), UI_MUTED), GRID_SETUP_KEYS)
    b.Add("Text", Format("x{} y{} w{} h{} +0x200 c{}", GridDpi(16, d), GridDpi(30, d), GridDpi(440, d), GridDpi(20, d), UI_MUTED)
        , "Drag a box to move it, or its edges and corners to resize it.")
    s.info := b.Add("Text", Format("x{} y{} w{} h{} +0x200 c{}", GridDpi(16, d), GridDpi(50, d), GridDpi(440, d), GridDpi(20, d), UI_TEXT), "")
    ; Done stays a real button: only a real button can be the Default one that Enter presses.
    ; Cancel is a real one too, so the pair looks alike; -Tabstop: Tab can't move the focus
    ; (and with it Enter) onto Cancel. Group on both: the arrow keys can't move it there either.
    ; Esc cancels through the Escape event.
    b.SetFont("s" GridFontPt(10, d) " w600", UI_FONT)
    done := b.Add("Button", Format("x{} y{} w{} h{} Default Group", GridDpi(468, d), GridDpi(24, d), GridDpi(76, d), GridDpi(30, d)), "Done")
    done.OnEvent("Click", (*) => EndGridSetup(true))
    DarkControl(done)
    cancel := b.Add("Button", Format("x{} y{} w{} h{} -Tabstop Group", GridDpi(552, d), GridDpi(24, d), GridDpi(76, d), GridDpi(30, d)), "Cancel")
    cancel.OnEvent("Click", (*) => EndGridSetup(false))
    DarkControl(cancel)

    bw := GridDpi(644, d), bh := GridDpi(78, d), gap := GridDpi(12, d)
    x := ml + (mr - ml - bw) // 2
    y := mt + gap
    if (y < g["Y"] + g["H"] && y + bh + gap > g["Y"])
        y := mb - bh - gap
    b.Show(Format("x{} y{} w{} h{}", x, y, bw, bh))
    done.Focus()
    return b
}

; Live numbers in the hint bar and in the Grid window's fields.
ShowSetupNumbers(s) {
    g := s.rects["Grid"], br := s.rects["Breed"]
    if IsObject(s.info)
        SetIfChanged(s.info, Format("Grid  X {}  Y {}  {} × {}      Breed box  X {}  Y {}  {} × {}"
            , g["X"], g["Y"], g["W"], g["H"], br["X"], br["Y"], br["W"], br["H"]))
    if !IsObject(gridGui)
        return
    for which, q in s.rects
        for axis, v in q
            SetIfChanged(gridEdits[which axis], String(v))
}

; What the mouse is on: {which, l, t, r, b} with the edges it grabs (none = move the box), or "".
GridSetupHit(s, mx, my) {
    m := s.grab
    for which in ["Breed", "Grid"] {              ; the small frame first: it may sit on the grid
        q := s.rects[which]
        right := q["X"] + q["W"], bottom := q["Y"] + q["H"]
        if (mx < q["X"] - m || mx > right + m || my < q["Y"] - m || my > bottom + m)
            continue
        dl := Abs(mx - q["X"]), dr := Abs(mx - right), dt := Abs(my - q["Y"]), db := Abs(my - bottom)
        mx2 := Min(m, q["W"] // 4), my2 := Min(m, q["H"] // 4)   ; a small box keeps a middle to move it by
        return {which: which
            , l: (dl <= mx2 && dl <= dr), r: (dr <= mx2 && dr < dl)
            , t: (dt <= my2 && dt <= db), b: (db <= my2 && db < dt)}
    }
    return ""
}

GridSetupMouseDown(wParam, lParam, msg, hwnd) {
    s := gridSetup
    if (!IsObject(s) || !IsObject(s.catcher) || hwnd != s.catcher.Hwnd || IsObject(s.drag))
        return
    GridCursorPos(&mx, &my)
    hit := GridSetupHit(s, mx, my)
    if !IsObject(hit)
        return
    hit.mx := mx, hit.my := my
    hit.start := s.rects[hit.which].Clone()
    s.drag := hit
    if IsObject(s.bar)                            ; keep the bar above the catcher
        DllCall("SetWindowPos", "Ptr", s.bar.Hwnd, "Ptr", -1, "Int", 0, "Int", 0, "Int", 0, "Int", 0, "UInt", 0x13)   ; HWND_TOPMOST; no move, size, activate
    SetTimer(GridSetupTick, 15)
}

; Follows the mouse while the button is held.
GridSetupTick() {
    Critical                                      ; Esc or Done must not end the setup halfway through a move
    s := gridSetup
    if (!IsObject(s) || !IsObject(s.drag)) {
        SetTimer(GridSetupTick, 0)
        return
    }
    d := s.drag
    GridCursorPos(&mx, &my)
    q := DraggedRect(s, d, mx - d.mx, my - d.my)
    old := s.rects[d.which]
    if (q["X"] != old["X"] || q["Y"] != old["Y"] || q["W"] != old["W"] || q["H"] != old["H"]) {
        s.rects[d.which] := q
        LayoutSetupLines(s)
        ShowSetupNumbers(s)
    }
    if !GetKeyState("LButton", "P") {             ; released: this drag is over
        s.drag := ""
        SetTimer(GridSetupTick, 0)
    }
}

; The dragged rectangle after the mouse moved dx, dy: moved, or resized on the grabbed edges.
; Never smaller than GRID_SETUP_MIN, never outside the screens.
DraggedRect(s, d, dx, dy) {
    a := d.start
    minW := GRID_SETUP_MIN[d.which][1], minH := GRID_SETUP_MIN[d.which][2]
    left := a["X"], top := a["Y"], right := a["X"] + a["W"], bottom := a["Y"] + a["H"]
    if !(d.l || d.r || d.t || d.b) {
        left := GridClamp(left + dx, s.vx, s.vr - a["W"])
        top  := GridClamp(top + dy, s.vy, s.vb - a["H"])
        return Map("X", left, "Y", top, "W", a["W"], "H", a["H"])
    }
    if d.l
        left := GridClamp(left + dx, s.vx, right - minW)
    if d.r
        right := GridClamp(right + dx, left + minW, s.vr)
    if d.t
        top := GridClamp(top + dy, s.vy, bottom - minH)
    if d.b
        bottom := GridClamp(bottom + dy, top + minH, s.vb)
    return Map("X", left, "Y", top, "W", right - left, "H", bottom - top)
}

; WM_SETCURSOR over the catcher: the cursor shows what a drag would do there.
GridSetupCursor(wParam, lParam, msg, hwnd) {
    s := gridSetup
    if (!IsObject(s) || !IsObject(s.catcher) || wParam != s.catcher.Hwnd)
        return
    if IsObject(s.drag) {
        hit := s.drag
    } else {
        GridCursorPos(&mx, &my)
        hit := GridSetupHit(s, mx, my)
    }
    id := 32512                                   ; IDC_ARROW: nothing to drag here
    if IsObject(hit) {
        if ((hit.l && hit.t) || (hit.r && hit.b))
            id := 32642                           ; IDC_SIZENWSE
        else if ((hit.r && hit.t) || (hit.l && hit.b))
            id := 32643                           ; IDC_SIZENESW
        else if (hit.l || hit.r)
            id := 32644                           ; IDC_SIZEWE
        else if (hit.t || hit.b)
            id := 32645                           ; IDC_SIZENS
        else
            id := 32646                           ; IDC_SIZEALL: move
    }
    DllCall("SetCursor", "Ptr", DllCall("LoadCursor", "Ptr", 0, "Ptr", id, "Ptr"))
    return true
}

; ============================================================================
;  Settings window
; ============================================================================
OpenGridGUI(*) {
    global gridGui, gridProfileDdl

    if IsObject(gridGui)
        return ShowWindow(gridGui)

    gridEdits.Clear()
    g := NewWindow(GRID_TITLE, CloseGridGUI)
    CanvasStart(g, GRID_W)                        ; first: the cards are drawn behind every control
    gridGui := g
    AddPiPToggle(g, "grid", GRID_W - 20, 10)

    ; --- profiles: the list, then a 4-column grid of buttons (x 20 / 152 / 284 / 416, 124 wide, 8 apart)
    AddSection(g, 12, "Profile")                  ; y 12: level with "Pin on top" (s9 at y 10)
    y := 36
    card := CanvasCard(g, y, , 8, GRID_W - 16)   ; cards: x 8, w 544; content x 20..540
    y += 10
    g.SetFont("s10 norm", UI_FONT)
    gridProfileDdl := g.Add("DropDownList", Format("x20 y{} w{} Choose{}", y, GRID_W - 40, Max(gridActive, 1)), ProfileNames())
    gridProfileDdl.OnEvent("Change", OnGridProfileChange)
    DarkControl(gridProfileDdl, "DarkMode_CFD")
    y := GridRowGap(g, y)
    AddButton(g, 20, y, 124, 24, "New", NewGridProfile)
    AddButton(g, 152, y, 124, 24, "Duplicate", DuplicateGridProfile)
    AddButton(g, 284, y, 124, 24, "Rename", RenameGridProfile)
    AddButton(g, 416, y, 124, 24, "Delete", DeleteGridProfile)
    y := GridRowGap(g, y)
    AddButton(g, 20, y, 256, 24, "Copy share code", CopyGridCode)
    AddButton(g, 284, y, 256, 24, "Paste share code", PasteGridCode)
    y += 24 + 10
    card.h := y - card.y

    ; --- where the grid and the Breed box are: column titles centred over their fields
    card := AddGridCard(g, &y, "Position")
    for i, head in ["X", "Y", "W", "H", "Color"]
        AddGridColumnHead(g, GRID_COLX[i], y, (i = 5) ? 70 : 52, head)
    y += 16 + 4
    AddGridFieldRow(g, "Grid", "Grid", y)
    y := GridRowGap(g, y)
    AddGridFieldRow(g, "Breed box", "Breed", y)
    y := GridRowGap(g, y)
    AddHint(g, 20, y, 404, "Or drag both boxes into place on the screen")
    AddButton(g, 432, y, 108, 24, "Fit on screen", StartGridSetup)   ; under the two Pick area buttons
    y += 24 + 10
    card.h := y - card.y

    ; --- line style: hints sit 8 px after their field, Reset lines up with Pick area
    card := AddGridCard(g, &y, "Style")
    AddLabel(g, 20, y, 80, "Line width")
    gridEdits["LineWidth"] := AddEdit(g, GRID_COLX[1], y, 52, "", "Center")
    AddHint(g, GRID_COLX[2], y, 52, "1–6 px")
    AddLabel(g, GRID_COLX[3], y, 56, "Opacity")
    gridEdits["Opacity"] := AddEdit(g, GRID_COLX[4], y, 52, "", "Center")
    AddHint(g, GRID_COLX[5], y, 80, "20–100 %")
    AddButton(g, 432, y, 108, 24, "Reset", ResetGridStyle)   ; back to 3 px and 100 %
    y += 24 + 10
    card.h := y - card.y

    ; --- toggle key
    card := AddGridCard(g, &y, "Hotkey")
    AddLabel(g, 20, y, 80, "Toggle key")
    gridEdits["toggle"] := AddEdit(g, GRID_COLX[1], y, 90, gridToggleKey, "Center")
    gridEdits["toggle"].OnEvent("LoseFocus", EndToggleKeyCapture)
    OnMessage(0x201, GridToggleBoxClick, -1)      ; a click on the box starts capturing (see GridToggleBoxClick)
    AddHint(g, 204, y, 336, "click the box, then press the key · Esc keeps the old one")
    y += 24 + 10
    g.SetFont(UI_BODY, UI_FONT)
    gridEdits["global"] := g.Add("Checkbox", Format("x20 y{} w{} h24 -Theme c{}", y, GRID_W - 40, UI_TEXT),
        "Works everywhere (off: only while PokeMMO is the active window)")
    y += 24 + 10
    card.h := y - card.y

    ; --- actions on the ground: Launch is the main one, so it is twice as wide
    y += 20
    AddButton(g, 20, y, 256, 36, "Launch", LaunchGrid, "s10 w600", "primary")
    AddButton(g, 284, y, 124, 36, "Save", (*) => ApplyGridEditor(true), "s10 w600")
    AddButton(g, 416, y, 124, 36, "Close", CloseGridGUI, "s10 w600")
    y += 36 + 8
    note := AddHint(g, 20, y, GRID_W - 40, "Needs windowed or borderless mode. Exclusive fullscreen hides the overlay.")
    note.Opt("Center Background" UI_GROUND)       ; a quiet footer
    y += 24 + 8

    LoadGridEditor()
    CanvasFinish(g, y)
    ShowRemembered(g, "grid", "w" GRID_W " h" y)
    CanvasPaint(g)
}

; A section title and the card under it, like the first card (x 8, w 544).
; `y` ends on the card's first row.
AddGridCard(g, &y, title) {
    y += 20
    AddSection(g, y, title)
    y += 20
    card := CanvasCard(g, y, , 8, GRID_W - 16)
    y += 10
    return card
}

; The space between two rows of a card (rows 40 apart):
; a hairline 8 px under the row. Takes the row's top, returns the next one.
GridRowGap(g, y) {
    AddSeparator(g, y + 32, 20, GRID_W - 40)
    return y + 40
}

; A small grey column title, centred over a field of the same x and width.
AddGridColumnHead(g, x, y, w, text) {
    g.SetFont("s8 norm", UI_FONT)
    return g.Add("Text", Format("x{} y{} w{} h16 Center c{}", x, y, w, UI_MUTED), text)
}

; Closing the window keeps a grid that is on screen (toggle key + tray icon)
; and cancels a running setup.
CloseGridGUI(*) {
    global gridGui, gridProfileDdl
    EndToggleKeyCapture()                         ; the window goes away: hand the key back to the grid
    OnMessage(0x201, GridToggleBoxClick, 0)
    EndGridSetup(false)                           ; closing the window cancels a running setup
    g := gridGui
    gridGui := ""
    gridProfileDdl := ""
    if IsObject(g) {
        UntrackWindow(g)
        ForgetWindow(g)
        g.Destroy()
    }
    if IsObject(gridOverlay)
        ShowTip(slotKeys.Has("grid") && slotKeys["grid"] != ""
            ? "The grid stays on. [" slotKeys["grid"] "] shows / hides it."
            : "The grid stays on. No toggle key: set one in Grid Overlay.", 3500)
}

ProfileNames() {
    names := []
    for p in gridProfiles
        names.Push(p["Name"])
    return names
}

; One row:  label  [X] [Y] [W] [H] [Color]  [Pick area]
AddGridFieldRow(g, label, prefix, y) {
    AddLabel(g, 20, y, 80, label)
    for i, axis in ["X", "Y", "W", "H"]
        gridEdits[prefix axis] := AddEdit(g, GRID_COLX[i], y, 52, "", "Center")
    gridEdits[prefix "Color"] := AddEdit(g, GRID_COLX[5], y, 70, "", "Center")
    AddButton(g, 432, y, 108, 24, "Pick area", CaptureGridArea.Bind(prefix))
}

; Shows the active profile in the X / Y / W / H / Color fields.
LoadGridEditor() {
    gridEdits["global"].Value := gridToggleGlobal ? 1 : 0
    if (gridActive < 1 || gridActive > gridProfiles.Length)
        return
    p := gridProfiles[gridActive]
    for field in GRID_FIELDS
        gridEdits[field].Value := p[field]
}

RefreshGridList() {
    if !IsObject(gridProfileDdl)
        return
    gridProfileDdl.Delete()                   ; no argument: remove every entry
    gridProfileDdl.Add(ProfileNames())
    gridProfileDdl.Choose(gridActive)
}

; Makes profile number `idx` the active one: editor, saved choice, and the overlay if it is up.
SelectGridProfile(idx) {
    global gridActive
    gridActive := idx
    try IniWrite(gridProfiles[idx]["Name"], CONFIG_FILE, "Grid", "ActiveProfile")
    RefreshGridList()
    LoadGridEditor()
    if IsObject(gridOverlay)
        StartGridOverlay(gridVisible)             ; a grid hidden with the toggle key stays hidden
}

OnGridProfileChange(ctrl, *) {
    idx := ctrl.Value
    if (idx < 1 || idx = gridActive)
        return
    SelectGridProfile(idx)                    ; typed but unsaved numbers of the old profile are dropped
}

; Adds `p` as a new profile called `name` ("name (2)" if that is taken), saves it and selects it.
AddGridProfile(p, name) {
    p["Id"] := NextGridId()
    p["Name"] := UniqueGridName(name, gridProfiles)
    gridProfiles.Push(p)
    SaveGridProfile(p)
    SelectGridProfile(gridProfiles.Length)
}

NewGridProfile(*) {
    if !ApplyGridEditor()                         ; keep what is typed before the editor reloads
        return
    p := Map()
    for field in GRID_FIELDS
        p[field] := GRID_DEFAULT_PROFILES[1][field]
    AddGridProfile(p, "New profile")
    ShowTip("New profile: set the numbers (Pick area) and press Save.", 3500)
}

DuplicateGridProfile(*) {
    if !ApplyGridEditor()                         ; keep what is typed before the editor reloads
        return
    p := gridProfiles[gridActive].Clone()
    AddGridProfile(p, p["Name"])                  ; the name is taken by the original: "name (2)"
}

; Rebuilds a grid that is on screen (hidden or not) after its numbers were saved.
RefreshGridOverlay() {
    if IsObject(gridOverlay)
        StartGridOverlay(gridVisible, true)       ; hidden stays hidden; no tooltip over the dialog that follows
}

RenameGridProfile(*) {
    if !ApplyGridEditor()                         ; keep what is typed before the editor reloads (it also sets +OwnDialogs)
        return
    RefreshGridOverlay()                          ; the typed numbers were saved: the grid on screen follows them
    p := gridProfiles[gridActive]
    ib := InputBox("New name for this profile:", GRID_TITLE, "w340 h130", p["Name"])
    if (ib.Result != "OK")
        return
    name := Trim(ib.Value)
    if !IsValidGridName(name) {
        MsgBox("The name can use letters, digits, spaces and . @ ( ) × - only, up to " GRID_NAME_MAX " characters.", GRID_TITLE, "Icon!")
        return
    }
    p["Name"] := UniqueGridName(name, gridProfiles, gridActive)
    SaveGridProfile(p)
    SelectGridProfile(gridActive)
}

DeleteGridProfile(*) {
    try gridGui.Opt("+OwnDialogs")                ; keep dialogs in front of a pinned window
    if (gridProfiles.Length < 2) {
        MsgBox("You need at least one profile, so this one can't be deleted.", GRID_TITLE, "Icon!")
        return
    }
    p := gridProfiles[gridActive]
    if (MsgBox("Delete the profile '" p["Name"] "'?", GRID_TITLE, "YesNo Icon?") != "Yes")
        return
    try IniDelete(CONFIG_FILE, "GridProfile " p["Id"])
    gridProfiles.RemoveAt(gridActive)
    SelectGridProfile(Min(gridActive, gridProfiles.Length))
}

CopyGridCode(*) {
    if !ApplyGridEditor()                         ; share what the fields show, not older saved numbers
        return
    RefreshGridOverlay()                          ; those numbers are saved now: the grid shows them too
    try {
        A_Clipboard := GridShareCode(gridProfiles[gridActive])
    } catch {
        ShowTip("Couldn't use the clipboard. Another program may be holding it: try again.", 3500)
        return
    }
    ShowTip("Share code copied. Paste it into a post or a message.", 3000)
}

PasteGridCode(*) {
    if !ApplyGridEditor()                         ; keep what is typed before the editor reloads (it also sets +OwnDialogs)
        return
    RefreshGridOverlay()
    try clip := A_Clipboard
    catch {
        ShowTip("Couldn't read the clipboard. Another program may be holding it: try again.", 3500)
        return
    }
    err := ParseGridShareCode(SubStr(clip, 1, 2000), &p)
    if (err != "") {
        MsgBox(err, GRID_TITLE, "Icon!")
        return
    }
    question := Format("Add this profile?`n`n{}`n`nGrid:  X {}  Y {}  {} × {}`nBreed box:  X {}  Y {}  {} × {}`nLines:  {} px, {} % opacity"
        , p["Name"], p["GridX"], p["GridY"], p["GridW"], p["GridH"]
        , p["BreedX"], p["BreedY"], p["BreedW"], p["BreedH"], p["LineWidth"], p["Opacity"])
    if (MsgBox(question, GRID_TITLE, "YesNo Icon?") != "Yes")
        return
    AddGridProfile(p, p["Name"])
    ShowTip("Profile added: " p["Name"], 3000)
}

; Two Space presses (top-left, bottom-right) fill in X/Y/W/H.
; Space is swallowed while picking, so it doesn't reach the game. Esc cancels.
CaptureGridArea(prefix, *) {
    global gridPicking
    if gridPicking
        return
    EndToggleKeyCapture()                         ; its key hook must not see the Space / Esc presses
    gridPicking := true
    state := {points: [], cancelled: false}
    onSpace  := LockPoint.Bind(state)
    onCancel := (*) => (state.cancelled := true)

    if IsObject(gridGui)
        gridGui.Minimize()

    try {
        Hotkey("*Space", onSpace, "On")           ; * = works even with a modifier held
        Hotkey("*Escape", onCancel, "On")
        while (state.points.Length < 2 && !state.cancelled && IsObject(gridGui)) {
            GridCursorPos(&mx, &my)
            if (state.points.Length = 0) {
                ToolTip("1/2  top-left corner`nX " mx "   Y " my "`nSpace = lock    Esc = cancel")
            } else {
                start := state.points[1]
                ToolTip("2/2  bottom-right corner`nW " Abs(mx - start[1]) "   H " Abs(my - start[2])
                      . "`nSpace = lock    Esc = cancel")
            }
            Sleep(30)
        }
    } finally {
        try Hotkey("*Space", "Off")
        try Hotkey("*Escape", "Off")
        ToolTip()
        gridPicking := false
    }

    if !IsObject(gridGui)                         ; the window was closed while picking
        return
    gridGui.Restore()
    if (state.cancelled || state.points.Length < 2)
        return

    a := state.points[1]
    b := state.points[2]
    aw := Abs(b[1] - a[1])
    ah := Abs(b[2] - a[2])
    if (aw < 1 || ah < 1) {                       ; both corners on one line: nothing sensible to save
        ShowTip("Both corners were on the same line. Try again.", 3000)
        return
    }
    gridEdits[prefix "X"].Value := Min(a[1], b[1])
    gridEdits[prefix "Y"].Value := Min(a[2], b[2])
    gridEdits[prefix "W"].Value := aw
    gridEdits[prefix "H"].Value := ah
    ShowTip("Area set: " aw " × " ah "   (press Save to apply)", 3000)
}

LockPoint(state, *) {
    GridCursorPos(&x, &y)
    state.points.Push([x, y])
    KeyWait("Space")                  ; holding the key must not lock the second corner too
}

; Reset: line width and opacity back to their defaults, then saved right away like Save
; (with whatever the other fields show).
ResetGridStyle(*) {
    gridEdits["LineWidth"].Value := GRID_LINE_PX
    gridEdits["Opacity"].Value := 100
    ApplyGridEditor(true)
}

; Launch = save what the fields show, then show the grid.
LaunchGrid(*) {
    if ApplyGridEditor()
        StartGridOverlay()
}

; Checks everything in the window first, so a typo can't leave half-saved settings, then
; saves the toggle key and the active profile. Returns true when it was saved.
; fromSave (Save, Reset): also rebuild a grid that exists and say "Saved".
ApplyGridEditor(fromSave := false) {
    global gridToggleKey, gridToggleGlobal
    EndToggleKeyCapture()                         ; never read "press a key…" as the key
    try gridGui.Opt("+OwnDialogs")                ; keep dialogs in front of a pinned window (for the caller's too)
    if (gridActive < 1 || gridActive > gridProfiles.Length)
        return false

    cfg := gridProfiles[gridActive].Clone()
    for field in GRID_FIELDS {
        raw := Trim(gridEdits[field].Value)
        if GRID_STYLE.Has(field) {
            lo := GRID_STYLE[field][1], hi := GRID_STYLE[field][2]
            if (StrLen(raw) > 7 || !IsInteger(raw) || Integer(raw) < lo || Integer(raw) > hi) {
                GridBadInput(cfg, field, "needs a whole number from " lo " to " hi)
                return false
            }
            cfg[field] := Integer(raw)
        } else if IsColorField(field) {
            raw := LTrim(raw, "#")
            if !IsHexColor(raw) {
                GridBadInput(cfg, field, "needs a 6-digit hex color, e.g. 00FFFF")
                return false
            }
            if (raw = "000000") {
                GridBadInput(cfg, field, "can't be pure black (000000): that color is see-through. Use 010101 for near-black.")
                return false
            }
            cfg[field] := StrUpper(raw)
        } else {
            if (StrLen(raw) > 7 || !IsInteger(raw)) {
                GridBadInput(cfg, field, "needs a whole number")
                return false
            }
            n := Integer(raw)
            if (Abs(n) > GRID_MAX_PX) {
                GridBadInput(cfg, field, "is too large (limit " GRID_MAX_PX ")")
                return false
            }
            if (RegExMatch(field, "[WH]$") && n < 1) {
                GridBadInput(cfg, field, "must be at least 1")
                return false
            }
            cfg[field] := n
        }
    }

    newKey := Trim(gridEdits["toggle"].Value)
    if (newKey = "")
        newKey := gridToggleKey
    if !IsHotkeyAvailable("grid", newKey, ToggleGridOverlay) {
        MsgBox("'" newKey "' can't be used: it's not a valid hotkey, or it is already taken.`nExamples: F9, ^t, #g", GRID_TITLE, "Icon!")
        gridEdits["toggle"].Value := gridToggleKey
        return false
    }
    if (gridEdits["global"].Value = 1 && GridKeyTypes(newKey)) {
        GridTypingKeyError(newKey)
        try gridEdits["toggle"].Focus()
        return false
    }

    gridToggleKey := newKey
    gridToggleGlobal := gridEdits["global"].Value = 1
    if IsObject(gridOverlay)                      ; a grid is on screen: the new key works at once
        SetGridHotkey(gridToggleKey)
    gridProfiles[gridActive] := cfg
    SaveGridProfile(cfg)
    try {
        IniWrite(gridToggleKey, CONFIG_FILE, "General", "ToggleKey")
        IniWrite(gridToggleGlobal ? "1" : "0", CONFIG_FILE, "General", "GlobalToggle")
        IniWrite(cfg["Name"], CONFIG_FILE, "Grid", "ActiveProfile")
    }

    if !fromSave
        return true
    if IsObject(gridOverlay)                      ; apply right away; a grid hidden with the toggle key stays hidden
        StartGridOverlay(gridVisible)
    ShowTip("Saved", 1500)
    return true
}

; "Name / Breed box X needs a whole number" - and the offending field gets the focus.
GridBadInput(cfg, field, msg) {
    label := RegExReplace(field, "^Breed", "Breed box ")
    label := RegExReplace(label, "^Grid", "Grid ")
    label := StrReplace(label, "LineWidth", "Line width")
    MsgBox(cfg["Name"] " / " label " " msg, GRID_TITLE, "Icon!")
    try gridEdits[field].Focus()
}
