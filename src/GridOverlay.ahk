; ============================================================================
;  Grid Overlay
;  Draws a click-through 10x6 grid over the PokeMMO PC box so clicking Pokemon
;  is easier, plus a highlight frame (e.g. around the Breed button). It only
;  draws on top of the screen; it never touches the game.
; ============================================================================
GRID_TITLE := "Grid Overlay"
GRID_W     := 560

GRID_MODES  := ["1440", "1080"]       ; resolution profiles (one INI section each)
GRID_FIELDS := ["GridX", "GridY", "GridW", "GridH"
              , "HighlightX", "HighlightY", "HighlightW", "HighlightH"
              , "GridColor", "HighlightColor"]

GRID_COLS         := 10
GRID_ROWS         := 6
GRID_LINE_PX      := 3
HIGHLIGHT_LINE_PX := 4

GRID_COLX := [104, 164, 224, 284, 344]     ; settings window columns: X, Y, W, H, Color (52 wide, 8 apart; Color 72)
GRID_MAX_PX := 100000                       ; sanity limit for any coordinate or size

GRID_DEFAULTS := Map(
    "1440", Map(
        "Name", "2560×1440 @ 1.75 UI Scaling",
        "GridX", 907, "GridY", 542, "GridW", 1103, "GridH", 546,
        "HighlightX", 1591, "HighlightY", 888, "HighlightW", 277, "HighlightH", 99,
        "GridColor", "00FFFF", "HighlightColor", "FF33CC"),
    "1080", Map(
        "Name", "1920×1080 @ 1.5 UI Scaling",
        "GridX", 646, "GridY", 382, "GridW", 936, "GridH", 472,
        "HighlightX", 1230, "HighlightY", 680, "HighlightW", 236, "HighlightH", 86,
        "GridColor", "00FFFF", "HighlightColor", "FF33CC"))

gridConfigs := Map()                  ; mode -> Map of GRID_FIELDS (+ Name)
gridEdits := Map()                    ; settings window edit controls
gridToggleKey := "Up"
gridGui := ""                         ; settings window
gridOverlay := ""                     ; the overlay window, while one exists
gridVisible := false
gridMode := ""
gridPicking := false                  ; an area is being picked right now

; ============================================================================
;  Settings: [General] ToggleKey and one section per resolution
; ============================================================================
LoadGridSettings() {
    global gridToggleKey
    gridToggleKey := IniRead(CONFIG_FILE, "General", "ToggleKey", "Up")
    if (gridToggleKey = "")
        gridToggleKey := "Up"

    for mode in GRID_MODES {
        cfg := Map("Name", GRID_DEFAULTS[mode]["Name"])
        for field in GRID_FIELDS {
            def := GRID_DEFAULTS[mode][field]
            val := Trim(IniRead(CONFIG_FILE, mode, field, def))
            if IsColorField(field) {
                val := StrUpper(LTrim(val, "#"))
                cfg[field] := (IsHexColor(val) && val != "000000") ? val : def
            } else {
                ok := IsNumber(val) && Abs(val) <= GRID_MAX_PX
                if (ok && RegExMatch(field, "[WH]$") && Round(val) < 1)
                    ok := false                       ; a grid or frame needs a size
                cfg[field] := ok ? Round(val) : def
            }
        }
        gridConfigs[mode] := cfg
    }
}

SaveGridSettings() {
    try {
        IniWrite(gridToggleKey, CONFIG_FILE, "General", "ToggleKey")
        for mode in GRID_MODES
            for field in GRID_FIELDS
                IniWrite(gridConfigs[mode][field], CONFIG_FILE, mode, field)
    } catch {
        ShowTip("Couldn't write " CONFIG_FILE, 4000)
    }
}

IsColorField(field) => InStr(field, "Color") > 0
IsHexColor(s) => RegExMatch(s, "i)^[0-9A-F]{6}$")

; ============================================================================
;  The overlay
; ============================================================================
StartGridOverlay(mode, *) {
    global gridOverlay, gridVisible, gridMode, gridToggleKey

    prev := gridOverlay                   ; replaced only once the new one is up: no flicker on re-launch
    gridMode := mode
    cfg := gridConfigs[mode]
    t := GRID_LINE_PX

    ; The window is just big enough for the grid and the frame (clipped to the screens),
    ; not the whole desktop: less for Windows to composite, and nothing invisible on top of the game.
    left   := Min(cfg["GridX"], cfg["HighlightX"])
    top    := Min(cfg["GridY"], cfg["HighlightY"])
    right  := Max(cfg["GridX"] + cfg["GridW"] + t, cfg["HighlightX"] + cfg["HighlightW"])
    bottom := Max(cfg["GridY"] + cfg["GridH"] + t, cfg["HighlightY"] + cfg["HighlightH"])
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
    DllCall("SetLayeredWindowAttributes", "Ptr", ov.Hwnd, "UInt", 0, "UChar", 255, "UInt", 1)   ; black = see-through

    x0 := cfg["GridX"] - left
    y0 := cfg["GridY"] - top
    w := cfg["GridW"]
    h := cfg["GridH"]
    color := cfg["GridColor"]

    Loop GRID_COLS + 1
        AddBar(ov, x0 + Round((A_Index - 1) * w / GRID_COLS), y0, t, h + t, color)
    Loop GRID_ROWS + 1
        AddBar(ov, x0, y0 + Round((A_Index - 1) * h / GRID_ROWS), w + t, t, color)

    AddFrame(ov, cfg["HighlightX"] - left, cfg["HighlightY"] - top
               , cfg["HighlightW"], cfg["HighlightH"]
               , HIGHLIGHT_LINE_PX, cfg["HighlightColor"])

    ov.Show(Format("x{} y{} w{} h{} NoActivate", left, top, Max(right - left, 1), Max(bottom - top, 1)))

    gridOverlay := ov
    gridVisible := true
    if IsObject(prev)
        prev.Destroy()

    ; the toggle key is only grabbed while an overlay exists
    if !SetGridHotkey(gridToggleKey) {
        gridToggleKey := "Up"
        SetGridHotkey(gridToggleKey)
    }
    ShowTip(cfg["Name"] "`n[" gridToggleKey "] shows / hides the grid")
}

AddBar(g, x, y, w, h, color) {
    g.Add("Text", Format("x{} y{} w{} h{} Background{}", Round(x), Round(y), Round(w), Round(h), color))
}

AddFrame(g, x, y, w, h, t, color) {
    AddBar(g, x, y, w, t, color)              ; top
    AddBar(g, x, y + h - t, w, t, color)      ; bottom
    AddBar(g, x, y, t, h, color)              ; left
    AddBar(g, x + w - t, y, t, h, color)      ; right
}

ToggleGridOverlay(*) {
    global gridVisible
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

SetGridHotkey(key) => BindHotkey("grid", key, ToggleGridOverlay)

; ============================================================================
;  Settings window
; ============================================================================
OpenGridGUI(*) {
    global gridGui

    if IsObject(gridGui)
        return ShowWindow(gridGui)

    gridEdits.Clear()
    g := NewWindow(GRID_TITLE, CloseGridGUI)
    gridGui := g

    ; --- toggle key
    y := 16
    AddLabel(g, 20, y, 80, "Toggle key")
    gridEdits["toggle"] := AddEdit(g, GRID_COLX[1], y, 90, gridToggleKey)
    AddHint(g, 204, y, 200, "e.g. F1, ^t, #g")
    AddPiPToggle(g, "grid", GRID_W - 20, y + 2)
    y += 40
    AddSeparator(g, y, 20, GRID_W - 40)

    ; --- column labels, then one block per resolution
    y += 8
    for i, head in ["X", "Y", "W", "H", "Color"]
        AddHint(g, GRID_COLX[i] + 3, y, 60, head)
    y += 32
    for i, mode in GRID_MODES {
        y := AddGridModeBlock(g, mode, y)
        if (i < GRID_MODES.Length) {
            y += 8
            AddSeparator(g, y, 20, GRID_W - 40)
            y += 16
        }
    }

    ; --- bottom buttons
    y += 8
    AddSeparator(g, y, 20, GRID_W - 40)
    y += 16
    AddButton(g, 20, y, 168, 32, "Save", SaveGridFromGui, "s10 bold")
    AddButton(g, 196, y, 168, 32, "Reset defaults", ResetGridDefaults, "s10 bold")
    AddButton(g, 372, y, 168, 32, "Close", CloseGridGUI, "s10 bold")

    ShowRemembered(g, "grid", "w" GRID_W " h" (y + 32 + 16))
}

; Closing the window ends the tool, unless a grid is on screen: then the grid
; stays (toggle key + tray icon).
CloseGridGUI(*) {
    global gridGui
    g := gridGui
    gridGui := ""
    if IsObject(g) {
        UntrackWindow(g)
        g.Destroy()
    }
    if IsObject(gridOverlay)
        ShowTip("The grid stays on. [" gridToggleKey "] shows / hides it.", 3500)
}

; Resolution name + Launch button, then a "Grid" row and a "Breed box" row. Returns the next free y.
AddGridModeBlock(g, mode, y) {
    g.SetFont("s10 bold", "Segoe UI")
    g.Add("Text", "x20 y" y " w400 h24 +0x200 c" ACCENT, gridConfigs[mode]["Name"])
    AddButton(g, 432, y, 108, 24, "Launch", StartGridOverlay.Bind(mode))
    AddGridFieldRow(g, mode, "Grid", "Grid", y + 32)
    AddGridFieldRow(g, mode, "Breed box", "Highlight", y + 64)
    return y + 96
}

; One row:  label  [X] [Y] [W] [H] [Color]  [Pick area]
AddGridFieldRow(g, mode, label, prefix, y) {
    AddLabel(g, 20, y, 80, label)
    for i, axis in ["X", "Y", "W", "H"]
        gridEdits[mode "." prefix axis] := AddEdit(g, GRID_COLX[i], y, 52, gridConfigs[mode][prefix axis])
    gridEdits[mode "." prefix "Color"] := AddEdit(g, GRID_COLX[5], y, 70, gridConfigs[mode][prefix "Color"])
    AddButton(g, 432, y, 108, 24, "Pick area", CaptureGridArea.Bind(mode, prefix))
}

; Two Space presses (top-left, bottom-right) fill in X/Y/W/H.
; Space is swallowed while picking, so it doesn't reach the game. Esc cancels.
CaptureGridArea(mode, prefix, *) {
    global gridPicking
    if gridPicking
        return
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
            MouseGetPos(&mx, &my)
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
    gridEdits[mode "." prefix "X"].Value := Min(a[1], b[1])
    gridEdits[mode "." prefix "Y"].Value := Min(a[2], b[2])
    gridEdits[mode "." prefix "W"].Value := aw
    gridEdits[mode "." prefix "H"].Value := ah
    ShowTip("Area set: " aw " × " ah "   (press Save to apply)", 3000)
}

LockPoint(state, *) {
    state.points.Push(MousePos())
    KeyWait("Space")                  ; holding the key must not lock the second corner too
}

SaveGridFromGui(*) {
    global gridToggleKey

    ; validate everything first, so a typo can't leave half-saved settings
    scratch := Map()
    for mode in GRID_MODES {
        cfg := gridConfigs[mode].Clone()
        for field in GRID_FIELDS {
            raw := Trim(gridEdits[mode "." field].Value)
            if IsColorField(field) {
                raw := LTrim(raw, "#")
                if !IsHexColor(raw)
                    return GridBadInput(mode, field, "needs a 6-digit hex color, e.g. 00FFFF")
                if (raw = "000000")
                    return GridBadInput(mode, field, "pure black is see-through. Use 010101 for near-black.")
                cfg[field] := StrUpper(raw)
            } else {
                if (StrLen(raw) > 7 || !IsInteger(raw))
                    return GridBadInput(mode, field, "needs a whole number")
                n := Integer(raw)
                if (Abs(n) > GRID_MAX_PX)
                    return GridBadInput(mode, field, "is too large (limit " GRID_MAX_PX ")")
                if (RegExMatch(field, "[WH]$") && n < 1)
                    return GridBadInput(mode, field, "must be at least 1")
                cfg[field] := n
            }
        }
        scratch[mode] := cfg
    }

    newKey := Trim(gridEdits["toggle"].Value)
    if (newKey = "")
        newKey := gridToggleKey
    if !IsHotkeyAvailable("grid", newKey, ToggleGridOverlay) {
        MsgBox("'" newKey "' can't be used: it's not a valid hotkey, or it is already taken.`nExamples: Up, F1, ^t, #g", GRID_TITLE, "Icon!")
        gridEdits["toggle"].Value := gridToggleKey
        return
    }

    gridToggleKey := newKey
    for mode, cfg in scratch
        gridConfigs[mode] := cfg
    SaveGridSettings()

    if IsObject(gridOverlay) {                 ; apply right away
        SetGridHotkey(gridToggleKey)
        StartGridOverlay(gridMode)
    }
    ShowTip("Saved", 1500)
}

; "1440p / Breed box X needs a whole number" - and the offending field gets the focus.
GridBadInput(mode, field, msg) {
    name := RegExReplace(field, "^Highlight", "Breed box ")
    name := RegExReplace(name, "^Grid", "Grid ")
    MsgBox(mode "p / " name " " msg, GRID_TITLE, "Icon!")
    try gridEdits[mode "." field].Focus()
}

ResetGridDefaults(*) {
    gridEdits["toggle"].Value := "Up"
    for mode in GRID_MODES
        for field in GRID_FIELDS
            gridEdits[mode "." field].Value := GRID_DEFAULTS[mode][field]
    ShowTip("Defaults restored: press Save to apply", 2000)
}
