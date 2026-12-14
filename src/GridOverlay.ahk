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

GRID_COLX := [104, 164, 224, 284, 344]     ; settings window columns: X, Y, W, H, Color (52 wide, 8 apart; Color 72)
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
gridGui := ""                         ; settings window
gridProfileDdl := ""                  ; its profile dropdown
gridOverlay := ""                     ; the overlay window, while one exists
gridVisible := false
gridPicking := false                  ; an area is being picked right now

; ============================================================================
;  Settings
; ============================================================================
LoadGridSettings() {
    global gridToggleKey, gridProfiles, gridActive
    gridToggleKey := Trim(IniRead(CONFIG_FILE, "General", "ToggleKey", GRID_DEFAULT_KEY))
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
    ids := []
    try sections := IniRead(CONFIG_FILE)
    catch
        return ids
    Loop Parse, sections, "`n", "`r" {
        if RegExMatch(A_LoopField, "^GridProfile (\d{1,6})$", &m)
            ids.Push(Integer(m[1]))
    }
    Loop ids.Length - 1 {                     ; a few numbers: insertion sort
        i := A_Index + 1
        v := ids[i]
        j := i - 1
        while (j >= 1 && ids[j] > v) {
            ids[j + 1] := ids[j]
            j -= 1
        }
        ids[j + 1] := v
    }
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
IsValidGridName(name) => (name = Trim(name) && RegExMatch(name, "^[\p{L}\p{N} .@()×-]{1,32}$"))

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
StartGridOverlay(*) {
    global gridOverlay, gridVisible, gridToggleKey

    if (gridActive < 1 || gridActive > gridProfiles.Length)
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

    ov.Show(Format("x{} y{} w{} h{} NoActivate", left, top, Max(right - left, 1), Max(bottom - top, 1)))

    gridOverlay := ov
    gridVisible := true
    if IsObject(prev)
        prev.Destroy()

    ; the toggle key is only grabbed while an overlay exists
    if !SetGridHotkey(gridToggleKey) {
        gridToggleKey := GRID_DEFAULT_KEY
        SetGridHotkey(gridToggleKey)
    }
    note := cfg["Name"] "`n[" gridToggleKey "] shows / hides the grid"
    if (!GridMonitorAt(cfg["GridX"] + cfg["GridW"] // 2, cfg["GridY"] + cfg["GridH"] // 2)
     && !GridMonitorAt(cfg["BreedX"] + cfg["BreedW"] // 2, cfg["BreedY"] + cfg["BreedH"] // 2))
        note .= "`nIt is outside every screen: use Pick area or change X / Y to bring it back."
    ShowTip(note, 4000)
}

AddBar(g, x, y, w, h, color) {
    g.Add("Text", Format("x{} y{} w{} h{} Background{}", Round(x), Round(y), Round(w), Round(h), color))
}

; [x, y, w, h] of every line of the 10x6 grid whose top-left corner is at x0, y0.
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

GridClamp(v, lo, hi) => Max(lo, Min(v, hi))

; The number of the monitor that contains the point, or 0 if it is on none.
GridMonitorAt(x, y) {
    Loop MonitorGetCount() {
        MonitorGet(A_Index, &l, &t, &r, &b)
        if (x >= l && x < r && y >= t && y < b)
            return A_Index
    }
    return 0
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
    gridGui := g

    ; --- toggle key
    y := 16
    AddLabel(g, 20, y, 80, "Toggle key")
    gridEdits["toggle"] := AddEdit(g, GRID_COLX[1], y, 90, gridToggleKey)
    AddHint(g, 204, y, 248, "e.g. F9, ^t, #g.  ~F9 passes the key to the game.")
    AddPiPToggle(g, "grid", GRID_W - 20, y + 2)
    y += 40
    AddSeparator(g, y, 20, GRID_W - 40)

    ; --- profiles: dropdown, actions, sharing
    y += 8
    AddLabel(g, 20, y, 80, "Profile")
    g.SetFont("s9 norm", "Segoe UI")
    gridProfileDdl := g.Add("DropDownList", Format("x{} y{} w{} Choose{}", GRID_COLX[1], y, GRID_W - 20 - GRID_COLX[1], Max(gridActive, 1)), ProfileNames())
    gridProfileDdl.OnEvent("Change", OnGridProfileChange)
    DarkControl(gridProfileDdl, "DarkMode_CFD")
    y += 32
    AddButton(g, 20, y, 124, 24, "New", NewGridProfile)
    AddButton(g, 152, y, 124, 24, "Duplicate", DuplicateGridProfile)
    AddButton(g, 284, y, 124, 24, "Rename", RenameGridProfile)
    AddButton(g, 416, y, 124, 24, "Delete", DeleteGridProfile)
    y += 32
    AddButton(g, 20, y, 256, 24, "Copy share code", CopyGridCode)
    AddButton(g, 284, y, 256, 24, "Paste share code", PasteGridCode)
    y += 40
    AddSeparator(g, y, 20, GRID_W - 40)

    ; --- the selected profile: column labels, then the Grid and Breed box rows
    y += 8
    for i, head in ["X", "Y", "W", "H", "Color"]
        AddHint(g, GRID_COLX[i] + 3, y, 60, head)
    y += 32
    AddGridFieldRow(g, "Grid", "Grid", y)
    AddGridFieldRow(g, "Breed box", "Breed", y + 32)
    y += 64
    AddLabel(g, 20, y, 80, "Line width")
    gridEdits["LineWidth"] := AddEdit(g, GRID_COLX[1], y, 52, "")
    AddHint(g, GRID_COLX[2] + 3, y, 52, "1–6 px")
    AddLabel(g, GRID_COLX[3], y, 56, "Opacity")
    gridEdits["Opacity"] := AddEdit(g, GRID_COLX[4], y, 52, "")
    AddHint(g, GRID_COLX[5] + 3, y, 80, "20–100 %")
    AddButton(g, 440, y, 100, 24, "Reset", ResetGridStyle)   ; back to 3 px and 100 %
    y += 40
    AddSeparator(g, y, 20, GRID_W - 40)

    ; --- bottom buttons
    y += 16
    AddButton(g, 20, y, 164, 32, "Launch", LaunchGrid, "s10 bold")
    AddButton(g, 198, y, 164, 32, "Save", SaveGridFromGui, "s10 bold")
    AddButton(g, 376, y, 164, 32, "Close", CloseGridGUI, "s10 bold")
    y += 40
    AddHint(g, 20, y, GRID_W - 40, "Needs borderless or windowed mode. Exclusive fullscreen hides the overlay.")

    LoadGridEditor()
    ShowRemembered(g, "grid", "w" GRID_W " h" (y + 24 + 16))
}

; Closing the window ends the tool, unless a grid is on screen: then the grid
; stays (toggle key + tray icon).
CloseGridGUI(*) {
    global gridGui, gridProfileDdl
    g := gridGui
    gridGui := ""
    gridProfileDdl := ""
    if IsObject(g) {
        UntrackWindow(g)
        g.Destroy()
    }
    if IsObject(gridOverlay)
        ShowTip("The grid stays on. [" gridToggleKey "] shows / hides it.", 3500)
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
        gridEdits[prefix axis] := AddEdit(g, GRID_COLX[i], y, 52, "")
    gridEdits[prefix "Color"] := AddEdit(g, GRID_COLX[5], y, 70, "")
    AddButton(g, 432, y, 108, 24, "Pick area", CaptureGridArea.Bind(prefix))
}

; Shows the active profile in the X / Y / W / H / Color fields.
LoadGridEditor() {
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
        StartGridOverlay()
}

OnGridProfileChange(ctrl, *) {
    idx := ctrl.Value
    if (idx < 1 || idx = gridActive)
        return
    SelectGridProfile(idx)                    ; typed but unsaved numbers of the old profile are dropped
}

NewGridProfile(*) {
    if !ApplyGridEditor(false, false)             ; keep what is typed before the editor reloads
        return
    def := GRID_DEFAULT_PROFILES[1]
    p := Map("Id", NextGridId(), "Name", UniqueGridName("New profile", gridProfiles))
    for field in GRID_FIELDS
        p[field] := def[field]
    gridProfiles.Push(p)
    SaveGridProfile(p)
    SelectGridProfile(gridProfiles.Length)
    ShowTip("New profile: set the numbers (Pick area) and press Save.", 3500)
}

DuplicateGridProfile(*) {
    if !ApplyGridEditor(false, false)             ; keep what is typed before the editor reloads
        return
    if (gridActive < 1)
        return
    src := gridProfiles[gridActive]
    p := src.Clone()
    p["Id"] := NextGridId()
    p["Name"] := UniqueGridName(src["Name"], gridProfiles)      ; the name is taken by the original: "name (2)"
    gridProfiles.Push(p)
    SaveGridProfile(p)
    SelectGridProfile(gridProfiles.Length)
}

RenameGridProfile(*) {
    try gridGui.Opt("+OwnDialogs")                ; keep dialogs in front of a pinned window
    if !ApplyGridEditor(false, false)             ; keep what is typed before the editor reloads
        return
    if (gridActive < 1)
        return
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
    if !ApplyGridEditor(false, false)             ; share what the fields show, not older saved numbers
        return
    try {
        A_Clipboard := GridShareCode(gridProfiles[gridActive])
    } catch {
        ShowTip("Could not use the clipboard. Another program may be holding it, try again.", 3500)
        return
    }
    ShowTip("Share code copied. Paste it into a post or a message.", 3000)
}

PasteGridCode(*) {
    try gridGui.Opt("+OwnDialogs")                ; keep dialogs in front of a pinned window
    if !ApplyGridEditor(false, false)             ; keep what is typed before the editor reloads
        return
    try clip := A_Clipboard
    catch {
        ShowTip("Could not read the clipboard. Another program may be holding it, try again.", 3500)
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
    p["Id"] := NextGridId()
    p["Name"] := UniqueGridName(p["Name"], gridProfiles)
    gridProfiles.Push(p)
    SaveGridProfile(p)
    SelectGridProfile(gridProfiles.Length)
    ShowTip("Profile added: " p["Name"], 3000)
}

; Two Space presses (top-left, bottom-right) fill in X/Y/W/H.
; Space is swallowed while picking, so it doesn't reach the game. Esc cancels.
CaptureGridArea(prefix, *) {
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
    gridEdits[prefix "X"].Value := Min(a[1], b[1])
    gridEdits[prefix "Y"].Value := Min(a[2], b[2])
    gridEdits[prefix "W"].Value := aw
    gridEdits[prefix "H"].Value := ah
    ShowTip("Area set: " aw " × " ah "   (press Save to apply)", 3000)
}

LockPoint(state, *) {
    state.points.Push(MousePos())
    KeyWait("Space")                  ; holding the key must not lock the second corner too
}

SaveGridFromGui(*) {
    ApplyGridEditor(true, true)
}

; Reset: line width and opacity back to their defaults, saved right away (the other fields stay as typed).
ResetGridStyle(*) {
    gridEdits["LineWidth"].Value := GRID_LINE_PX
    gridEdits["Opacity"].Value := 100
    ApplyGridEditor(true, true)
}

; Launch = save what the fields show, then show the grid.
LaunchGrid(*) {
    if ApplyGridEditor(false, false)
        StartGridOverlay()
}

; Checks everything in the window first, so a typo can't leave half-saved settings, then
; saves the toggle key and the active profile. Returns true when it was saved.
ApplyGridEditor(announce, refresh) {
    try gridGui.Opt("+OwnDialogs")                ; keep dialogs in front of a pinned window
    global gridToggleKey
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
                GridBadInput(cfg, field, "pure black is see-through. Use 010101 for near-black.")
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

    gridToggleKey := newKey
    gridProfiles[gridActive] := cfg
    SaveGridProfile(cfg)
    try {
        IniWrite(gridToggleKey, CONFIG_FILE, "General", "ToggleKey")
        IniWrite(cfg["Name"], CONFIG_FILE, "Grid", "ActiveProfile")
    }

    if (refresh && IsObject(gridOverlay)) {       ; apply right away
        SetGridHotkey(gridToggleKey)
        StartGridOverlay()
    }
    if announce
        ShowTip("Saved", 1500)
    return true
}

; "Name / Breed box X needs a whole number" - and the offending field gets the focus.
GridBadInput(cfg, field, msg) {
    try gridGui.Opt("+OwnDialogs")                ; keep dialogs in front of a pinned window
    label := RegExReplace(field, "^Breed", "Breed box ")
    label := RegExReplace(label, "^Grid", "Grid ")
    label := StrReplace(label, "LineWidth", "Line width")
    MsgBox(cfg["Name"] " / " label " " msg, GRID_TITLE, "Icon!")
    try gridEdits[field].Focus()
}
