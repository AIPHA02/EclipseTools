; ============================================================================
;  Launcher
;  The main window: one button per tool. Each tool opens in its own window,
;  which can be minimized and has its own "Pin on top" toggle.
; ============================================================================
APP_TITLE   := "PokeMMO Tools"
LAUNCHER_BG := TEMP_PREFIX "background.jpg"

; The picture (assets/background.jpg, 960x1280, 3:4) draws one row per tool, four rows.
; These numbers are fractions of the window and must match tools/make_background.py
; (its pixel values divided by 960 wide / 1280 high).
LAUNCHER_ROW_X  := 0.041667            ; the rows span 40..920 of 960
LAUNCHER_ROW_W  := 0.916667
LAUNCHER_LABEL_X := 0.183333           ; where the text starts, right of the icon (176 of 960)
LAUNCHER_LABEL_W := 0.708333           ; ...and ends before the chevron (856 of 960)
LAUNCHER_PIP_RIGHT := 0.041667         ; footer margin on the right (and on the left for the version)
LAUNCHER_ASPECT := 0.75                ; client width / height (3:4)
LAUNCHER_PIP_Y := 0.96875              ; vertical centre of the footer line (1240 of 1280)
LAUNCHER_ROW_H := 0.1125               ; height of every row (144 of 1280)
LAUNCHER_W := 340, LAUNCHER_H := Round(LAUNCHER_W / LAUNCHER_ASPECT), LAUNCHER_MIN_H := 340
LAUNCHER_LABEL_H := 22                 ; the label (s11) and the description (s8) are stacked, centred in the row
LAUNCHER_DESC_H  := 18                 ; (window units, like the other control sizes)
SUBWAY_DESC_IDLE := "Your clip in a small window"
SUBWAY_DESC_ON   := Chr(0x25CF) " Playing " Chr(0x00B7) " click to stop"     ; a dot, like a "live" badge
; Row text colours. Hover brightens a row a little, a click dims it for a moment (iOS-like feedback
; without repainting the picture). The title rests just below white so that hover can lift it.
LAUNCHER_TITLE_REST  := "E5E5EA"
LAUNCHER_TITLE_PRESS := "AEAEB2"
LAUNCHER_DESC_HOVER  := "AEAEB2"
LAUNCHER_DESC_PRESS  := "636366"
LAUNCHER_ON_HOVER    := "409CFF"           ; the "Playing" accent, a little lighter under the mouse
; one row per tool: control name, top (568, 728, 888, 1048 of 1280), label, description, what a click does
LAUNCHER_LAYOUT := [{name: "Grid", top: 0.44375, text: "Grid Overlay", desc: "Click-through grid for the PC box", open: OpenGridGUI}
                  , {name: "Egg", top: 0.56875, text: "Egg Timer", desc: "Hatch alert synced to the server tick", open: OpenEggGUI}
                  , {name: "Honey", top: 0.69375, text: "Honey Tree Timer", desc: "One-hour respawn timer", open: OpenHoneyGUI}
                  , {name: "Subway", top: 0.81875, text: "Subway Surfers", desc: SUBWAY_DESC_NONE, open: LauncherSubwayClick}]
subwayRowOn := false                   ; what the Subway row currently shows
subwayRowText := ""
launcherRows := Map()                  ; control handle -> name of its row (all three controls of a row)
launcherHover := ""                    ; row under the mouse ("" = none)
launcherPressed := ""                  ; row shown pressed for a moment after a click
launcherFocus := ""                    ; row picked with Tab or the arrow keys ("" = none, no focus cue)
launcherTrayTipShown := false          ; "Still running in the tray" is said once per run
LAUNCHER_FOCUS_X := 0.04375            ; the focus bar: just inside the rows' left edge (42 of 960), before the icon

launcher := ""
startHidden := false                  ; set by Startup.ahk: started by Start with Windows (/tray)
bgImage := 0            ; the full-size picture as a GDI+ bitmap (0 = not available)
bgDrawn := ""           ; size and quality of the picture currently shown

ShowLauncher(*) => ShowWindow(launcher)

BuildLauncher() {
    global launcher, startHidden

    launcher := Gui("+Resize -MaximizeBox +MinSize255x" LAUNCHER_MIN_H, APP_TITLE)
    launcher.BackColor := UI_GROUND            ; the picture's ground; shown alone if it can't be unpacked
    DarkTitleBar(launcher)

    ; the picture is inside this script; if it can't be unpacked, the window is just plain dark
    bg := BackgroundB64()
    if (bg != "")
        try WriteBase64File(bg, LAUNCHER_BG)
    if (bg != "" && FileExist(LAUNCHER_BG)) {
        launcher.Add("Picture", "x0 y0 w" LAUNCHER_W " h" LAUNCHER_H " 0xE vBgPic")      ; 0xE: a bitmap that we set ourselves
        InitBackground()
    }

    for row in LAUNCHER_LAYOUT
        AddLauncherRow(launcher, row)
    ; keyboard focus cue: a short accent bar at the left of the focused row. No click event, so the
    ; control lets clicks through to the row under it.
    launcher.Add("Text", "x0 y0 w3 h10 Hidden Background" ACCENT " vFocusBar")

    ; footer: the version on the left, the pin toggle on the right; same size and alignment as the
    ; toggle (s9, top of a 20-high box), so both sit on one baseline
    launcher.SetFont("s9 norm", UI_FONT)
    launcher.Add("Text", "x0 y0 w140 h20 Left BackgroundTrans c" UI_MUTED " vTxtVer", VersionText())
    AddPiPToggle(launcher, "launcher", LAUNCHER_W, LAUNCHER_H - 24, true)

    launcher.OnEvent("Size", ResizeLauncher)
    launcher.OnEvent("Close", LauncherClose)
    ShowRemembered(launcher, "launcher", "w" LAUNCHER_W " h" LAUNCHER_H (startHidden ? " Hide" : ""))
    RefineBackground()
    RefreshSubwayRow()                        ; "Pick your own clip" or "Your clip", right from the start
    SetTimer(RefreshSubwayRow, 1000)          ; the clip can also be closed from its own right-click menu

    OnMessage(0x0214, OnLauncherSizing)       ; keep the launcher at the picture's shape
    OnMessage(0x200, LauncherMouseMove)       ; WM_MOUSEMOVE: hover
    OnMessage(0x201, LauncherMouseDown)       ; WM_LBUTTONDOWN: pressed
    OnMessage(0x203, LauncherDoubleClick)     ; WM_LBUTTONDBLCLK
    OnMessage(0x100, LauncherKeyDown)         ; WM_KEYDOWN: Tab / arrows / Enter / Space on the rows
}

; One row: an empty click area over the whole row (the picture draws the icon and chevron),
; the label and a muted one-line description on top of it. All three open the tool, so a click
; anywhere in the row counts.
AddLauncherRow(g, row) {
    hit := g.Add("Text", "x0 y0 w10 h10 BackgroundTrans v" row.name "Hit")
    g.SetFont("s11 norm", UI_FONT)
    title := g.Add("Text", "x0 y0 w10 h10 Left +0x200 BackgroundTrans c" LAUNCHER_TITLE_REST " v" row.name, row.text)
    g.SetFont("s8 norm", UI_FONT)
    desc := g.Add("Text", "x0 y0 w10 h10 Left +0x200 BackgroundTrans c" UI_MUTED " v" row.name "Desc", row.desc)
    for ctl in [hit, title, desc] {
        ctl.OnEvent("Click", row.open)
        launcherRows[ctl.Hwnd] := row.name
    }
}

; --- Row feedback -----------------------------------------------------------
; Only the text colours change; the picture under them is redrawn for that one row.

; The colours of one row for its state: pressed wins over hover, hover over resting.
PaintLauncherRow(name) {
    state := (name = launcherPressed) ? "press" : (name = launcherHover || name = launcherFocus) ? "hover" : "rest"
    title := (state = "press") ? LAUNCHER_TITLE_PRESS : (state = "hover") ? UI_TEXT : LAUNCHER_TITLE_REST
    if (name = "Subway" && subwayRowOn)
        desc := (state = "hover") ? LAUNCHER_ON_HOVER : ACCENT
    else
        desc := (state = "press") ? LAUNCHER_DESC_PRESS : (state = "hover") ? LAUNCHER_DESC_HOVER : UI_MUTED
    launcher[name].SetFont("s11 norm c" title, UI_FONT)
    launcher[name "Desc"].SetFont("s8 norm c" desc, UI_FONT)
    RedrawLauncherRow(name)
}

; The text sits on the picture: redraw the row's part of the picture and its text, so the old text
; doesn't stay behind. Cheaper and calmer than redrawing the whole window on every hover.
RedrawLauncherRow(name) {
    rc := Buffer(16, 0)
    if !DllCall("GetWindowRect", "Ptr", launcher[name "Hit"].Hwnd, "Ptr", rc)
        return
    DllCall("MapWindowPoints", "Ptr", 0, "Ptr", launcher.Hwnd, "Ptr", rc, "UInt", 2)   ; screen -> client pixels
    DllCall("InflateRect", "Ptr", rc, "Int", 0, "Int", 4)       ; the text may reach just past a very small row
    DllCall("RedrawWindow", "Ptr", launcher.Hwnd, "Ptr", rc, "Ptr", 0, "UInt", 0x185)   ; INVALIDATE ERASE ALLCHILDREN UPDATENOW
}

SetLauncherHover(name) {
    global launcherHover
    if (name = launcherHover)
        return
    old := launcherHover
    launcherHover := name
    if (old != "")
        PaintLauncherRow(old)
    if (name != "")
        PaintLauncherRow(name)
}

LauncherMouseMove(wParam, lParam, msg, hwnd) {
    if !launcherRows.Has(hwnd)
        return                                ; (no return value: the tooltip handler still runs)
    SetLauncherHover(launcherRows[hwnd])
    SetTimer(LauncherHoverCheck, 50)
}

; Windows sends no "mouse left" for these controls: check where the mouse is until it leaves the rows.
LauncherHoverCheck() {
    ctl := 0
    try MouseGetPos(, , , &ctl, 2)
    name := (ctl && launcherRows.Has(ctl)) ? launcherRows[ctl] : ""
    if (name = "")
        SetTimer(LauncherHoverCheck, 0)
    SetLauncherHover(name)
}

; Runs before the click opens the tool, so the row looks pressed while the tool's window comes up.
; A click hides the keyboard focus cue (like a browser does), and otherwise works as before.
LauncherMouseDown(wParam, lParam, msg, hwnd) {
    if !launcherRows.Has(hwnd)
        return
    SetLauncherFocus("")
    PressLauncherRow(launcherRows[hwnd])
}

PressLauncherRow(name) {
    global launcherPressed
    old := launcherPressed
    launcherPressed := name
    if (old != "" && old != launcherPressed)
        PaintLauncherRow(old)
    PaintLauncherRow(launcherPressed)
    SetTimer(LauncherRelease, -150)
}

LauncherRelease() {
    global launcherPressed
    name := launcherPressed
    launcherPressed := ""
    if (name != "")
        PaintLauncherRow(name)
}

; A double-click on a row opens the tool once: the second click is dropped, so it can't stop the clip
; it just started, and Windows doesn't copy the row's text to the clipboard.
LauncherDoubleClick(wParam, lParam, msg, hwnd) {
    if !launcherRows.Has(hwnd)
        return
    return 0
}

; --- Keyboard ----------------------------------------------------------------
; The rows are Text controls, which Windows never gives the focus. So the launcher keeps its own
; focused row: Tab / Shift+Tab and the arrow keys move it, Enter or Space open it like a click.
LauncherKeyDown(wParam, lParam, msg, hwnd) {
    if (!IsObject(launcher) || DllCall("GetAncestor", "Ptr", hwnd, "UInt", 2, "Ptr") != launcher.Hwnd)
        return                                ; GA_ROOT: only keys meant for the launcher
    switch wParam {
        case 0x09: MoveLauncherFocus(GetKeyState("Shift") ? -1 : 1)     ; Tab
        case 0x28: MoveLauncherFocus(1)                                 ; Down
        case 0x26: MoveLauncherFocus(-1)                                ; Up
        case 0x0D, 0x20:                                                ; Enter, Space
            if (launcherFocus = "")
                return
            if !(lParam & 0x40000000)         ; not while the key repeats: one press opens once
                OpenLauncherRow(launcherFocus)
        default:
            return
    }
    return 0                                  ; handled: the dialog manager doesn't see it
}

MoveLauncherFocus(step) {
    n := LAUNCHER_LAYOUT.Length, i := 0
    for idx, row in LAUNCHER_LAYOUT
        if (row.name = launcherFocus)
            i := idx
    i := (i = 0) ? (step > 0 ? 1 : n) : Mod(i - 1 + step + n, n) + 1
    SetLauncherFocus(LAUNCHER_LAYOUT[i].name)
}

SetLauncherFocus(name) {
    global launcherFocus
    if (name = launcherFocus)
        return
    old := launcherFocus
    launcherFocus := name
    PlaceFocusBar()
    if (old != "")
        PaintLauncherRow(old)
    if (name != "")
        PaintLauncherRow(name)
}

; Same as a click on the row: pressed for a moment, then the tool opens.
OpenLauncherRow(name) {
    for row in LAUNCHER_LAYOUT {
        if (row.name = name) {
            PressLauncherRow(name)
            row.open.Call()
            return
        }
    }
}

; Puts the focus bar on the focused row, or hides it. w, h: client size (window units); 0 = ask.
PlaceFocusBar(w := 0, h := 0) {
    try bar := launcher["FocusBar"]
    catch
        return
    if (launcherFocus = "") {
        bar.Visible := false
        return
    }
    if !w
        launcher.GetClientPos(, , &w, &h)
    for row in LAUNCHER_LAYOUT {
        if (row.name = launcherFocus) {
            rowH := Round(h * LAUNCHER_ROW_H)
            bar.Move(Round(w * LAUNCHER_FOCUS_X), Round(h * row.top) + Round(rowH / 4), 3, Round(rowH / 2))
            bar.Visible := true
            return
        }
    }
}

; The launcher exists, is shown and isn't minimized (a message box it owns would otherwise be hidden).
LauncherOnScreen() {
    try return DllCall("IsWindowVisible", "Ptr", launcher.Hwnd) && !DllCall("IsIconic", "Ptr", launcher.Hwnd)
    return false
}

; "v1.2.3" for a release, "dev" or "dev-abc1234" for a test build.
VersionText() => RegExMatch(APP_VERSION, "^\d") ? "v" APP_VERSION : APP_VERSION

; The Subway row: show the new state right away instead of on the next one-second check.
LauncherSubwayClick(*) {
    ToggleSubway()
    RefreshSubwayRow()
}

; The Subway row says when the clip is playing.
RefreshSubwayRow() {
    global subwayRowOn, subwayRowText
    if !IsObject(launcher)
        return
    on := IsSubwayOpen() ? true : false
    text := on ? SUBWAY_DESC_ON : SubwayIdleDesc()
    if (on = subwayRowOn && text = subwayRowText)
        return
    subwayRowOn := on
    subwayRowText := text
    launcher["SubwayDesc"].Text := text
    PaintLauncherRow("Subway")                ; its colour, and the old text drawn away
}

; The launcher's X hides it to the tray; the program keeps running (Exit in the tray menu quits).
LauncherClose(*) {
    global launcherTrayTipShown
    SetLauncherFocus("")
    launcher.Hide()
    if !launcherTrayTipShown {
        launcherTrayTipShown := true
        ShowTip("Still running in the tray")
    }
    return true                               ; handled: hidden, not destroyed
}

; Exit from the tray menu quits the program, so ask first while a timer is counting.
QuitApp(*) {
    running := false
    try running := EggTimerRunning() || HoneyTimerRunning()
    if LauncherOnScreen()                     ; the question stays in front of a pinned launcher; a minimized
        launcher.Opt("+OwnDialogs")           ; owner would hide it, so only when the launcher is showing
    if (running && MsgBox("A timer is still running. Exit anyway?", APP_TITLE, "YesNo Icon? Default2") != "Yes")
        return
    ExitApp()
}

ResizeLauncher(g, minMax, w, h) {
    if (minMax = -1)
        return
    footerY := Round(h * LAUNCHER_PIP_Y) - 8   ; the s9 line (about 16 high, at the top of its box) centred on 1240
    g["TxtPiP"].Move(w - Round(w * LAUNCHER_PIP_RIGHT) - 84, footerY, 84, 20)
    g["TxtVer"].Move(Round(w * LAUNCHER_ROW_X), footerY, 140, 20)
    blockH := LAUNCHER_LABEL_H + LAUNCHER_DESC_H
    labelX := Round(w * LAUNCHER_LABEL_X), labelW := Round(w * LAUNCHER_LABEL_W)
    rowH := Round(h * LAUNCHER_ROW_H)
    for row in LAUNCHER_LAYOUT {
        top := Round(h * row.top)
        textTop := top + Round((rowH - blockH) / 2)              ; label and description, centred as a block
        g[row.name "Hit"].Move(Round(w * LAUNCHER_ROW_X), top, Round(w * LAUNCHER_ROW_W), rowH)
        g[row.name].Move(labelX, textTop, labelW, LAUNCHER_LABEL_H)
        g[row.name "Desc"].Move(labelX, textTop + LAUNCHER_LABEL_H, labelW, LAUNCHER_DESC_H)
    }
    PlaceFocusBar(w, h)
    DrawBackground(w, h, 6)                   ; quick while dragging, sharp once it settles
    SetTimer(RefineBackground, -150)
    WinRedraw(g.Hwnd)
}

; --- Sharp background -------------------------------------------------------
; A Picture control stretches its image roughly. Instead the 960 px original is
; scaled with GDI+ (high quality bicubic) to the exact pixel size of the window,
; so the picture stays crisp at any size and display scaling.

InitBackground() {
    global bgImage
    if EnsureGdip()
        try DllCall("gdiplus\GdipCreateBitmapFromFile", "WStr", LAUNCHER_BG, "Ptr*", &bgImage)
}

RefineBackground() {
    if !IsObject(launcher)
        return
    launcher.GetClientPos(, , &w, &h)
    DrawBackground(w, h, 7)
}

; mode: 6 = high quality bilinear (fast), 7 = high quality bicubic (sharpest)
DrawBackground(w, h, mode) {
    global bgDrawn
    if (w < 1 || h < 1)
        return
    key := w "x" h "@" A_ScreenDPI ":" mode
    if (key = bgDrawn)
        return
    try pic := launcher["BgPic"]
    catch
        return                                ; no picture could be unpacked: plain dark window
    bgDrawn := key
    pic.Move(0, 0, w, h)
    ; Move() takes DPI-scaled units, but the picture must match the control's real pixels
    WinGetPos(, , &pw, &ph, pic.Hwnd)
    if (pw < 1 || ph < 1)
        return
    if !bgImage {                             ; no GDI+: let the control scale it (less sharp)
        try pic.Value := "*w" pw " *h" ph " " LAUNCHER_BG
        return
    }
    dst := 0, gfx := 0, hbm := 0, srcW := 0, srcH := 0
    if DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", pw, "Int", ph, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", &dst)
        return
    DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", dst, "Ptr*", &gfx)
    DllCall("gdiplus\GdipSetInterpolationMode", "Ptr", gfx, "Int", mode)
    DllCall("gdiplus\GdipSetPixelOffsetMode", "Ptr", gfx, "Int", 2)          ; high quality: no half-pixel shift
    DllCall("gdiplus\GdipGetImageWidth", "Ptr", bgImage, "UInt*", &srcW)
    DllCall("gdiplus\GdipGetImageHeight", "Ptr", bgImage, "UInt*", &srcH)
    DllCall("gdiplus\GdipDrawImageRectRectI", "Ptr", gfx, "Ptr", bgImage
        , "Int", 0, "Int", 0, "Int", pw, "Int", ph, "Int", 0, "Int", 0, "Int", srcW, "Int", srcH
        , "Int", 2, "Ptr", 0, "Ptr", 0, "Ptr", 0)                              ; 2 = source in pixels
    DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "Ptr", dst, "Ptr*", &hbm, "UInt", 0xFF000000 | Integer("0x" UI_GROUND))
    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", gfx)
    DllCall("gdiplus\GdipDisposeImage", "Ptr", dst)
    if !hbm
        return
    old := DllCall("SendMessage", "Ptr", pic.Hwnd, "UInt", 0x172, "Ptr", 0, "Ptr", hbm, "Ptr")   ; STM_SETIMAGE
    if old
        DllCall("DeleteObject", "Ptr", old)
    ; for a bitmap with an alpha channel the control keeps its own copy: then ours must be deleted
    if (DllCall("SendMessage", "Ptr", pic.Hwnd, "UInt", 0x173, "Ptr", 0, "Ptr", 0, "Ptr") != hbm)   ; STM_GETIMAGE
        DllCall("DeleteObject", "Ptr", hbm)
    WinRedraw(launcher.Hwnd)                  ; the new picture covers the labels: draw them on top again
}

; Constrain resizing so the *client area* keeps the shape of the picture.
OnLauncherSizing(wParam, lParam, msg, hwnd) {
    if (!IsObject(launcher) || hwnd != launcher.Hwnd)
        return
    WinGetPos(, , &winW, &winH, hwnd)
    WinGetClientPos(, , &cliW, &cliH, hwnd)
    frameW := winW - cliW
    frameH := winH - cliH

    left   := NumGet(lParam, 0, "Int")
    top    := NumGet(lParam, 4, "Int")
    right  := NumGet(lParam, 8, "Int")
    bottom := NumGet(lParam, 12, "Int")

    if (wParam = 3 || wParam = 6) {            ; top / bottom edge: height decides
        clientH := (bottom - top) - frameH
        NumPut("Int", left + Round(clientH * LAUNCHER_ASPECT) + frameW, lParam, 8)
    } else {                                   ; otherwise width decides
        clientW := (right - left) - frameW
        newH := Round(clientW / LAUNCHER_ASPECT) + frameH
        if (wParam = 4 || wParam = 5)          ; top corners: keep the bottom fixed
            NumPut("Int", bottom - newH, lParam, 4)
        else
            NumPut("Int", top + newH, lParam, 12)
    }
    return true
}
