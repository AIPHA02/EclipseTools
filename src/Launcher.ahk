; ============================================================================
;  Launcher
;  The main window: one button per tool. Each tool opens in its own window,
;  which can be minimized and has its own PiP (always on top) toggle.
; ============================================================================
APP_TITLE   := "PokeMMO Tools"
LAUNCHER_BG := TEMP_PREFIX "background.jpg"

; name, top and height (as a fraction of the window height) of each label
LAUNCHER_LAYOUT := [["Title", 0.08, 0.15], ["Grid", 0.28, 0.11], ["Egg", 0.41, 0.11]
                  , ["Honey", 0.54, 0.11], ["Subway", 0.67, 0.11]]

launcher := ""

ShowLauncher(*) => ShowWindow(launcher)

BuildLauncher() {
    global launcher

    launcher := Gui("+Resize -MaximizeBox +MinSize250x250", APP_TITLE)
    launcher.BackColor := UI_BG

    ; the picture is inside this script; if it can't be unpacked, the window is just plain dark
    bg := BackgroundB64()
    if (bg != "")
        try WriteBase64File(bg, LAUNCHER_BG)
    if (bg != "" && FileExist(LAUNCHER_BG))
        try launcher.Add("Picture", "x0 y0 w350 h350 vBgPic", LAUNCHER_BG)

    AddShadowLabel(launcher, "Title", APP_TITLE, "s18 bold", "FF0000")
    AddPiPToggle(launcher, "launcher", 340, 12, true)
    AddShadowLabel(launcher, "Grid", "🎯 Grid Overlay", "s14 bold", ACCENT).OnEvent("Click", OpenGridGUI)
    AddShadowLabel(launcher, "Egg", "⏱️ Egg Timer", "s14 bold", ACCENT).OnEvent("Click", OpenEggGUI)
    AddShadowLabel(launcher, "Honey", "🍯 Honey Tree Timer", "s14 bold", ACCENT).OnEvent("Click", OpenHoneyGUI)
    AddShadowLabel(launcher, "Subway", "🚇 Subway Surfers", "s14 bold", ACCENT).OnEvent("Click", ToggleSubway)

    launcher.OnEvent("Size", ResizeLauncher)
    launcher.OnEvent("Close", (*) => ExitApp())
    ShowRemembered(launcher, "launcher", "w350 h350")

    OnMessage(0x0214, OnLauncherSizing)       ; keep the launcher square
}

; Black "shadow" copy underneath, real label on top. Returns the top label.
AddShadowLabel(g, name, text, font, color) {
    g.SetFont(font, "Segoe UI")
    g.Add("Text", "x0 y0 w350 Center BackgroundTrans c000000 v" name "Shadow", text)
    return g.Add("Text", "x0 y0 w350 Center BackgroundTrans c" color " v" name, text)
}

ResizeLauncher(g, minMax, w, h) {
    if (minMax = -1)
        return
    try g["BgPic"].Move(0, 0, w, h)
    g["TxtPiP"].Move(w - 94, 12, 84, 20)
    for item in LAUNCHER_LAYOUT {
        name := item[1]
        y := Round(h * item[2])
        lh := Round(h * item[3])
        g[name "Shadow"].Move(2, y + 2, w, lh)
        g[name].Move(0, y, w, lh)
    }
    WinRedraw(g.Hwnd)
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
