; ============================================================================
;  Launcher
;  The main window: one button per tool. Each tool opens in its own window,
;  which can be minimized and has its own PiP (always on top) toggle.
; ============================================================================
APP_TITLE   := "PokeMMO Tools"
LAUNCHER_BG := TEMP_PREFIX "background.jpg"

; name, top and height (as a fraction of the window height) of each label.
; tools/make_background.py draws the plates behind the buttons with the same numbers.
LAUNCHER_LAYOUT := [["Title", 0.035, 0.10], ["Grid", 0.50, 0.10], ["Egg", 0.62, 0.10]
                  , ["Honey", 0.74, 0.10], ["Subway", 0.86, 0.10]]

launcher := ""
gdipToken := 0          ; GDI+ session, used to scale the background sharply
bgImage := 0            ; the full-size picture as a GDI+ bitmap (0 = not available)
bgDrawn := ""           ; size and quality of the picture currently shown

ShowLauncher(*) => ShowWindow(launcher)

BuildLauncher() {
    global launcher

    launcher := Gui("+Resize -MaximizeBox +MinSize250x250", APP_TITLE)
    launcher.BackColor := UI_BG

    ; the picture is inside this script; if it can't be unpacked, the window is just plain dark
    bg := BackgroundB64()
    if (bg != "")
        try WriteBase64File(bg, LAUNCHER_BG)
    if (bg != "" && FileExist(LAUNCHER_BG)) {
        launcher.Add("Picture", "x0 y0 w350 h350 0xE vBgPic")      ; 0xE: a bitmap that we set ourselves
        InitBackground()
    }

    AddLauncherLabel(launcher, "Title", APP_TITLE, "s18 bold", UI_TEXT)
    AddPiPToggle(launcher, "launcher", 340, 12, true)
    AddLauncherLabel(launcher, "Grid", "🎯 Grid Overlay", "s14 bold", ACCENT).OnEvent("Click", OpenGridGUI)
    AddLauncherLabel(launcher, "Egg", "⏱️ Egg Timer", "s14 bold", ACCENT).OnEvent("Click", OpenEggGUI)
    AddLauncherLabel(launcher, "Honey", "🍯 Honey Tree Timer", "s14 bold", ACCENT).OnEvent("Click", OpenHoneyGUI)
    AddLauncherLabel(launcher, "Subway", "🚇 Subway Surfers", "s14 bold", ACCENT).OnEvent("Click", ToggleSubway)

    launcher.OnEvent("Size", ResizeLauncher)
    launcher.OnEvent("Close", (*) => ExitApp())
    ShowRemembered(launcher, "launcher", "w350 h350")
    RefineBackground()

    OnMessage(0x0214, OnLauncherSizing)       ; keep the launcher square
}

; A centered label that fills its row (so a click anywhere in the row counts).
AddLauncherLabel(g, name, text, font, color) {
    g.SetFont(font, "Segoe UI")
    return g.Add("Text", "x0 y0 w350 h40 Center +0x200 BackgroundTrans c" color " v" name, text)
}

ResizeLauncher(g, minMax, w, h) {
    if (minMax = -1)
        return
    g["TxtPiP"].Move(w - 94, 12, 84, 20)
    for item in LAUNCHER_LAYOUT                ; the title is narrower, so it stays left of the PiP toggle
        g[item[1]].Move(0, Round(h * item[2]), item[1] = "Title" ? Round(w * 0.72) : w, Round(h * item[3]))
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

; Constrain resizing so the *client area* stays square.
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
        size := (bottom - top) - frameH
        NumPut("Int", left + size + frameW, lParam, 8)
    } else {                                   ; otherwise width decides
        size := (right - left) - frameW
        if (wParam = 4 || wParam = 5)          ; top corners: keep the bottom fixed
            NumPut("Int", bottom - (size + frameH), lParam, 4)
        else
            NumPut("Int", top + size + frameH, lParam, 12)
    }
    return true
}
