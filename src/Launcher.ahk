; ============================================================================
;  Launcher
;  The main window: one button per tool. Each tool opens in its own window,
;  which can be minimized and has its own "Pin on top" toggle.
; ============================================================================
APP_TITLE   := "PokeMMO Tools"
LAUNCHER_BG := TEMP_PREFIX (MEDIA_ENABLED ? "background.jpg" : "background_nomedia.jpg")   ; each version its own file

; The picture (assets/background.jpg, 960x1440, 2:3) draws one row per tool; the edition without Media
; Controls uses assets/background_nomedia.jpg (960x1280, 3:4, four rows). These numbers are fractions of the
; window and must match tools/make_background.py (its pixel values divided by 960 wide / the picture's height).
LAUNCHER_ROW_X  := 0.041667            ; the rows span 40..920 of 960
LAUNCHER_ROW_W  := 0.916667
LAUNCHER_LABEL_X := 0.183333           ; where the text starts, right of the icon (176 of 960)
LAUNCHER_LABEL_W := 0.708333           ; ...and ends before the chevron (856 of 960)
LAUNCHER_PIP_RIGHT := 0.041667         ; footer margin on the right (and on the left for the version)
if MEDIA_ENABLED {
    LAUNCHER_ASPECT := 0.666667        ; client width / height (2:3)
    LAUNCHER_PIP_Y := 0.972222         ; vertical centre of the footer line (1400 of 1440)
    ; name, top and height of each row (568, 728, 888, 1048, 1208 and 144 of 1440)
    LAUNCHER_LAYOUT := [["Grid", 0.394444, 0.1], ["Egg", 0.505556, 0.1], ["Honey", 0.616667, 0.1]
                      , ["Media", 0.727778, 0.1], ["Subway", 0.838889, 0.1]]
    LAUNCHER_H := 510, LAUNCHER_MIN_H := 383
} else {
    LAUNCHER_ASPECT := 0.75            ; 3:4
    LAUNCHER_PIP_Y := 0.96875          ; 1240 of 1280
    ; 568, 728, 888, 1048 and 144 of 1280
    LAUNCHER_LAYOUT := [["Grid", 0.44375, 0.1125], ["Egg", 0.56875, 0.1125]
                      , ["Honey", 0.69375, 0.1125], ["Subway", 0.81875, 0.1125]]
    LAUNCHER_H := 453, LAUNCHER_MIN_H := 340
}
LAUNCHER_LABEL_H := 22                 ; the label (s11) and the description (s8) are stacked, centred in the row
LAUNCHER_DESC_H  := 18                 ; (window units, like the other control sizes)
SUBWAY_DESC_IDLE := "Gameplay clip in a small window"
SUBWAY_DESC_ON   := "Playing - click to stop"
subwayRowOn := false                   ; what the Subway row currently shows

launcher := ""
gdipToken := 0          ; GDI+ session, used to scale the background sharply
bgImage := 0            ; the full-size picture as a GDI+ bitmap (0 = not available)
bgDrawn := ""           ; size and quality of the picture currently shown

ShowLauncher(*) => ShowWindow(launcher)

BuildLauncher() {
    global launcher

    launcher := Gui("+Resize -MaximizeBox +MinSize255x" LAUNCHER_MIN_H, APP_TITLE)
    launcher.BackColor := UI_GROUND            ; the picture's ground; shown alone if it can't be unpacked
    DarkTitleBar(launcher)

    ; the picture is inside this script; if it can't be unpacked, the window is just plain dark
    bg := BackgroundB64()
    if (bg != "")
        try WriteBase64File(bg, LAUNCHER_BG)
    if (bg != "" && FileExist(LAUNCHER_BG)) {
        launcher.Add("Picture", "x0 y0 w340 h" LAUNCHER_H " 0xE vBgPic")      ; 0xE: a bitmap that we set ourselves
        InitBackground()
    }

    AddLauncherRow(launcher, "Grid", "Grid Overlay", "Click-through grid for the PC box", OpenGridGUI)
    AddLauncherRow(launcher, "Egg", "Egg Timer", "Hatch alert synced to the server tick", OpenEggGUI)
    AddLauncherRow(launcher, "Honey", "Honey Tree Timer", "One-hour respawn timer", OpenHoneyGUI)
    if MEDIA_ENABLED
        AddLauncherRow(launcher, "Media", "Media Controls", "Play, pause, skip and volume", OpenMediaGUI)
    AddLauncherRow(launcher, "Subway", "Subway Surfers", SUBWAY_DESC_IDLE, ToggleSubway)

    ; footer: the version on the left, the pin toggle on the right
    launcher.SetFont("s8 norm", UI_FONT)
    launcher.Add("Text", "x0 y0 w140 h20 Left +0x200 BackgroundTrans c" UI_MUTED " vTxtVer", VersionText())
    AddPiPToggle(launcher, "launcher", 340, LAUNCHER_H - 24, true)

    launcher.OnEvent("Size", ResizeLauncher)
    launcher.OnEvent("Close", LauncherClose)
    ShowRemembered(launcher, "launcher", "w340 h" LAUNCHER_H)
    RefineBackground()
    SetTimer(RefreshSubwayRow, 1000)          ; the clip can also be closed from its own right-click menu

    OnMessage(0x0214, OnLauncherSizing)       ; keep the launcher at the picture's shape
}

; One row: an empty click area over the whole row (the picture draws the icon and chevron),
; the label and a muted one-line description on top of it. All three open the tool, so a click
; anywhere in the row counts.
AddLauncherRow(g, name, text, desc, handler) {
    g.Add("Text", "x0 y0 w10 h10 BackgroundTrans v" name "Hit").OnEvent("Click", handler)
    g.SetFont("s11 norm", UI_FONT)
    g.Add("Text", "x0 y0 w10 h10 Left +0x200 BackgroundTrans c" UI_TEXT " v" name, text).OnEvent("Click", handler)
    g.SetFont("s8 norm", UI_FONT)
    g.Add("Text", "x0 y0 w10 h10 Left +0x200 BackgroundTrans c" UI_MUTED " v" name "Desc", desc).OnEvent("Click", handler)
}

; The launcher exists, is shown and isn't minimized (a message box it owns would otherwise be hidden).
LauncherOnScreen() {
    try return DllCall("IsWindowVisible", "Ptr", launcher.Hwnd) && !DllCall("IsIconic", "Ptr", launcher.Hwnd)
    return false
}

; "v1.2.3" for a release, "dev" or "dev-abc1234" for a test build.
VersionText() => RegExMatch(APP_VERSION, "^\d") ? "v" APP_VERSION : APP_VERSION

; The Subway row says when the clip is playing.
RefreshSubwayRow() {
    global subwayRowOn
    if !IsObject(launcher)
        return
    on := IsSubwayOpen() ? true : false
    if (on = subwayRowOn)
        return
    subwayRowOn := on
    ctl := launcher["SubwayDesc"]
    ctl.SetFont("s8 norm c" (on ? ACCENT : UI_MUTED), UI_FONT)
    ctl.Text := on ? SUBWAY_DESC_ON : SUBWAY_DESC_IDLE
    WinRedraw(launcher.Hwnd)                  ; the text sits on the picture: draw the old text away
}

; Closing the launcher quits the whole program, so ask first while a timer is counting.
LauncherClose(*) {
    running := false
    try running := EggTimerRunning() || HoneyTimerRunning()
    if LauncherOnScreen()                     ; the question stays in front of a pinned launcher; a minimized
        launcher.Opt("+OwnDialogs")           ; owner would hide it, so only when the launcher is showing
    if (running && MsgBox("A timer is still running. Exit anyway?", APP_TITLE, "YesNo Icon? Default2") != "Yes")
        return true                           ; keep the window open
    ExitApp()
}

ResizeLauncher(g, minMax, w, h) {
    if (minMax = -1)
        return
    footerY := Round(h * LAUNCHER_PIP_Y) - 10
    g["TxtPiP"].Move(w - Round(w * LAUNCHER_PIP_RIGHT) - 84, footerY, 84, 20)
    g["TxtVer"].Move(Round(w * LAUNCHER_ROW_X), footerY, 140, 20)
    blockH := LAUNCHER_LABEL_H + LAUNCHER_DESC_H
    labelX := Round(w * LAUNCHER_LABEL_X), labelW := Round(w * LAUNCHER_LABEL_W)
    for item in LAUNCHER_LAYOUT {
        top := Round(h * item[2]), rowH := Round(h * item[3])
        textTop := top + Round((rowH - blockH) / 2)              ; label and description, centred as a block
        g[item[1] "Hit"].Move(Round(w * LAUNCHER_ROW_X), top, Round(w * LAUNCHER_ROW_W), rowH)
        g[item[1]].Move(labelX, textTop, labelW, LAUNCHER_LABEL_H)
        g[item[1] "Desc"].Move(labelX, textTop + LAUNCHER_LABEL_H, labelW, LAUNCHER_DESC_H)
    }
    DrawBackground(w, h, 6)                   ; quick while dragging, sharp once it settles
    SetTimer(RefineBackground, -150)
    WinRedraw(g.Hwnd)
}

; --- Sharp background -------------------------------------------------------
; A Picture control stretches its image roughly. Instead the 960 px original is
; scaled with GDI+ (high quality bicubic) to the exact pixel size of the window,
; so the picture stays crisp at any size and display scaling.

InitBackground() {
    global gdipToken, bgImage
    si := Buffer(A_PtrSize = 8 ? 24 : 16, 0)  ; GdiplusStartupInput, version 1
    NumPut("UInt", 1, si)
    try {
        DllCall("LoadLibrary", "Str", "gdiplus", "Ptr")   ; keep it loaded: DllCall would unload it again
        if DllCall("gdiplus\GdiplusStartup", "UPtr*", &gdipToken, "Ptr", si, "Ptr", 0)
            return
        DllCall("gdiplus\GdipCreateBitmapFromFile", "WStr", LAUNCHER_BG, "Ptr*", &bgImage)
    }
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
    if !bgImage {                             ; no GDI+: let the control scale it (less sharp)
        try pic.Value := "*w" w " *h" h " " LAUNCHER_BG
        return
    }
    ; Move() takes DPI-scaled units, but the bitmap must match the control's real pixels
    WinGetPos(, , &pw, &ph, pic.Hwnd)
    if (pw < 1 || ph < 1)
        return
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
    DllCall("gdiplus\GdipCreateHBITMAPFromBitmap", "Ptr", dst, "Ptr*", &hbm, "UInt", 0xFF000000 | Integer("0x" UI_BG))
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
