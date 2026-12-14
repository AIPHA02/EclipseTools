; ============================================================================
;  Launcher
;  The main window: one button per tool. Each tool opens in its own window,
;  which can be minimized and has its own PiP (always on top) toggle.
; ============================================================================
APP_TITLE   := "PokeMMO Tools"
LAUNCHER_BG := TEMP_PREFIX "background.jpg"

; The window is 3:4 and the picture (assets/background.jpg, 960x1280) draws one row per tool.
; These numbers are fractions of the window and must match tools/make_background.py
; (its pixel values divided by 960 wide / 1280 high).
LAUNCHER_ASPECT := 0.75                ; client width / height
LAUNCHER_ROW_X  := 0.041667            ; the rows span 40..920 of 960
LAUNCHER_ROW_W  := 0.916667
LAUNCHER_LABEL_X := 0.183333           ; where the text starts, right of the icon (176 of 960)
LAUNCHER_LABEL_W := 0.708333           ; ...and ends before the chevron (856 of 960)
LAUNCHER_PIP_RIGHT := 0.041667         ; footer margin on the right
LAUNCHER_PIP_Y := 0.9656               ; vertical centre of the footer line (1236 of 1280)
; name, top and height of each row (632, 776, 920, 1064 and 128 of 1280)
LAUNCHER_LAYOUT := [["Grid", 0.49375, 0.1], ["Egg", 0.60625, 0.1]
                  , ["Honey", 0.71875, 0.1], ["Subway", 0.83125, 0.1]]

launcher := ""
gdipToken := 0          ; GDI+ session, used to scale the background sharply
bgImage := 0            ; the full-size picture as a GDI+ bitmap (0 = not available)
bgDrawn := ""           ; size and quality of the picture currently shown

ShowLauncher(*) => ShowWindow(launcher)

BuildLauncher() {
    global launcher

    launcher := Gui("+Resize -MaximizeBox +MinSize255x340", APP_TITLE)
    launcher.BackColor := UI_BG

    ; the picture is inside this script; if it can't be unpacked, the window is just plain dark
    bg := BackgroundB64()
    if (bg != "")
        try WriteBase64File(bg, LAUNCHER_BG)
    if (bg != "" && FileExist(LAUNCHER_BG)) {
        launcher.Add("Picture", "x0 y0 w340 h453 0xE vBgPic")      ; 0xE: a bitmap that we set ourselves
        InitBackground()
    }

    AddLauncherRow(launcher, "Grid", "Grid Overlay", OpenGridGUI)
    AddLauncherRow(launcher, "Egg", "Egg Timer", OpenEggGUI)
    AddLauncherRow(launcher, "Honey", "Honey Tree Timer", OpenHoneyGUI)
    AddLauncherRow(launcher, "Subway", "Subway Surfers", ToggleSubway)
    AddPiPToggle(launcher, "launcher", 340, 430, true)

    launcher.OnEvent("Size", ResizeLauncher)
    launcher.OnEvent("Close", (*) => ExitApp())
    ShowRemembered(launcher, "launcher", "w340 h453")
    RefineBackground()

    OnMessage(0x0214, OnLauncherSizing)       ; keep the launcher at its 3:4 shape
}

; One row: an empty click area over the whole row (the picture draws the icon and chevron)
; and the label on top of it. Both open the tool, so a click anywhere in the row counts.
AddLauncherRow(g, name, text, handler) {
    g.Add("Text", "x0 y0 w10 h10 BackgroundTrans v" name "Hit").OnEvent("Click", handler)
    g.SetFont("s11", "Segoe UI Semibold")
    g.Add("Text", "x0 y0 w10 h10 Left +0x200 BackgroundTrans c" UI_TEXT " v" name, text).OnEvent("Click", handler)
}

ResizeLauncher(g, minMax, w, h) {
    if (minMax = -1)
        return
    g["TxtPiP"].Move(w - Round(w * LAUNCHER_PIP_RIGHT) - 84, Round(h * LAUNCHER_PIP_Y) - 10, 84, 20)
    for item in LAUNCHER_LAYOUT {
        top := Round(h * item[2]), rowH := Round(h * item[3])
        g[item[1] "Hit"].Move(Round(w * LAUNCHER_ROW_X), top, Round(w * LAUNCHER_ROW_W), rowH)
        g[item[1]].Move(Round(w * LAUNCHER_LABEL_X), top, Round(w * LAUNCHER_LABEL_W), rowH)   ; full row height: text is centred
    }
    DrawBackground(w, h, 6)                   ; quick while dragging, sharp once it settles
    SetTimer(RefineBackground, -150)
    WinRedraw(g.Hwnd)
}

; --- Sharp background -------------------------------------------------------
; A Picture control stretches its image roughly. Instead the 1024 px original is
; scaled with GDI+ (high quality bicubic) to the exact pixel size of the window,
; so the picture stays crisp at any size and display scaling.

InitBackground() {
    global gdipToken, bgImage
    si := Buffer(A_PtrSize = 8 ? 24 : 16, 0)  ; GdiplusStartupInput, version 1
    NumPut("UInt", 1, si)
    try {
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
    WinRedraw(launcher.Hwnd)                  ; the new picture covers the labels: draw them on top again
}

; Constrain resizing so the *client area* keeps the 3:4 shape of the picture.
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
