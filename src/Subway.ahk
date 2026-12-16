; ============================================================================
; Subway Surfers (just a meme)
;  No video comes with the program: the first click on its launcher row asks you to pick a video
;  file of your own (a file dialog), and the choice is remembered ([Subway] Clip in Settings.ini).
;  Then a small muted loop plays in the corner of the screen: always on top, no title bar. Drag it
;  anywhere, right-click for options (also "Choose another clip"), click the launcher row again to
;  close it. It plays in a bare Windows Media Player control; if that isn't available, in an
;  Edge / Chrome app window instead. Everything it writes goes under TEMP_PREFIX (a per-user folder).
; ============================================================================
SUBWAY_PAGE_FILE  := TEMP_PREFIX "subway_v2.html"
SUBWAY_SIZE       := [240, 520]       ; at 100% display scaling: a tall (phone-shaped) window, so a vertical clip fits best
SUBWAY_FILTER     := "Video (*.mp4; *.m4v; *.mov; *.wmv; *.avi; *.webm)"
SUBWAY_DESC_NONE  := "Pick your own clip to loop"
SUBWAY_MARGIN     := 12               ; distance from the screen corner

WMP_PLAYING := 3, WMP_BUFFERING := 6, WMP_TRANSITIONING := 9

subwayGui := ""                       ; the video window (Windows Media Player control)
subwayPlayer := ""
subwayMenu := ""
subwayBrowser := 0                    ; window id of the Edge / Chrome fallback
subwayStarting := false               ; the browser fallback is being started
subwayDrag := ""                      ; a drag in progress: {hwnd, mx, my, wx, wy, t, manual}
subwayClip := ""                      ; the video file the user picked ("" = none yet)

InitSubway() {
    global subwayClip
    try subwayClip := Trim(IniRead(CONFIG_FILE, "Subway", "Clip", ""))
    SubwayMouseKeys(false)
    OnExit(CloseSubwayOnExit)
}

; Drag with the left button, menu with the right one, while the mouse is over the video.
; Only switched on while a video window exists: otherwise every click anywhere (also in the game)
; would wait for the script to check where the mouse is.
SubwayMouseKeys(on) {
    HotIf(MouseOverSubway)
    Hotkey("~LButton", DragSubway, on ? "On" : "Off")
    Hotkey("RButton", ShowSubwayMenu, on ? "On" : "Off")
    HotIf()
}

CloseSubwayOnExit(*) {
    StopSubway()
}

IsSubwayOpen() => IsObject(subwayGui) || (subwayBrowser && WinExist("ahk_id " subwayBrowser))

ToggleSubway(*) {
    if subwayStarting
        return
    if IsSubwayOpen()
        StopSubway()
    else
        PlaySubway()
}

PlaySubway() {
    if !SubwayHasClip() {
        if (subwayClip != "")
            ShowTip("The clip " subwayClip " is gone. Pick another one.", 3500)
        if !ChooseSubwayClip()                    ; nothing picked: nothing to play
            return
    }
    if !PlaySubwayInWindow()
        PlaySubwayInBrowser()
}

; The video to play: the one the user picked.
SubwayVideoPath() => subwayClip

SubwayHasClip() => subwayClip != "" && FileExist(subwayClip)

; What the launcher row says while nothing plays.
SubwayIdleDesc() => SubwayHasClip() ? SUBWAY_DESC_IDLE : SUBWAY_DESC_NONE

; A file dialog for the video. Returns true when one was picked (and remembered).
ChooseSubwayClip() {
    global subwayClip
    if LauncherOnScreen()
        launcher.Opt("+OwnDialogs")               ; in front of a pinned launcher
    start := SubwayHasClip() ? subwayClip : A_MyDocuments
    file := FileSelect(3, start, "Choose a video to loop in the Subway Surfers window", SUBWAY_FILTER)
    if (file = "")
        return false
    subwayClip := file
    try IniWrite(subwayClip, CONFIG_FILE, "Subway", "Clip")
    catch
        ShowTip("Couldn't write " CONFIG_FILE ": the clip is used until you quit.", 4000)
    try RefreshSubwayRow()
    return true
}

; From the video window's menu: pick another clip and play it right away.
ChangeSubwayClip(*) {
    old := subwayClip
    StopSubway()
    if ChooseSubwayClip()
        SetTimer(PlaySubway, -1)                  ; (after this menu call has ended)
    else if (old != "")
        SetTimer(PlaySubway, -1)                  ; cancelled: the old clip keeps playing
    try RefreshSubwayRow()
}

StopSubway(*) {
    global subwayGui, subwayPlayer, subwayBrowser, subwayDrag
    subwayDrag := ""
    SubwayMouseKeys(false)
    if IsObject(subwayGui) {
        try subwayPlayer.close()
        g := subwayGui
        UntrackWindow(g)
        subwayGui := ""
        subwayPlayer := ""
        g.Destroy()
    }
    if subwayBrowser {
        UntrackWindow({Hwnd: subwayBrowser})
        try WinClose("ahk_id " subwayBrowser)     ; fails quietly if the browser window is gone already
    }
    subwayBrowser := 0
}

; ============================================================================
;  The video window
; ============================================================================
; Returns false when the Windows Media Player control can't be created.
PlaySubwayInWindow() {
    global subwayGui, subwayPlayer
    r := SubwayRect()
    g := Gui("+AlwaysOnTop -Caption +ToolWindow -DPIScale +0x2000000", "Subway Surfers")   ; 0x2000000: don't repaint under the video
    g.BackColor := "000000"
    g.OnEvent("Close", StopSubway)
    g.MarginX := 0, g.MarginY := 0
    try {
        ax := g.Add("ActiveX", Format("x0 y0 w{} h{}", r.w, r.h), "WMPlayer.OCX")
        player := ax.Value
        player.uiMode := "none"                   ; no buttons, no bars
        player.settings.volume := 0
        player.settings.mute := true
        player.settings.setMode("loop", true)
        player.stretchToFit := true               ; fill the window: no black edges
        player.enableContextMenu := false
        player.URL := SubwayVideoPath()
    } catch {
        g.Destroy()
        return false
    }

    subwayGui := g
    subwayPlayer := player
    SubwayRoundCorners(g.Hwnd)
    g.Show(Format("x{} y{} w{} h{} NoActivate", r.x, r.y, r.w, r.h))
    TrackWindow(g, "subway")
    BuildSubwayMenu()
    SubwayMouseKeys(true)
    SetTimer(CheckSubwayPlaying.Bind(g, 1), -3000)   ; no picture (missing codec)? use the browser
    return true
}

; Windows 11: round corners and a quiet hairline border, like the other windows. A window without
; a caption isn't rounded by itself, so it is asked for. Windows 10 ignores both (no error).
; Only the look changes: dragging, the menu and the click targets stay the same.
SubwayRoundCorners(hwnd) {
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", hwnd, "Int", 33, "Int*", 2, "Int", 4)   ; DWMWCP_ROUND
    try DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", hwnd, "Int", 34, "UInt*", ColorRef(UI_LINE), "Int", 4)   ; border colour
}

; Size and place of the video: where you left it, else the bottom-right corner of the main monitor.
SubwayRect() {
    k := A_ScreenDPI / 96
    w := Round(SUBWAY_SIZE[1] * k), h := Round(SUBWAY_SIZE[2] * k)
    MonitorGetWorkArea(, , , &right, &bottom)
    pos := SavedWindowPos("subway")
    x := IsObject(pos) ? pos[1] : right - w - SUBWAY_MARGIN
    y := IsObject(pos) ? pos[2] : bottom - h - SUBWAY_MARGIN
    return {x: x, y: y, w: w, h: h}
}

; Looks twice (a slow start is fine) before giving up on the player. g: the window it checks,
; so a check left over from a closed video never touches a newer one.
CheckSubwayPlaying(g, attempt) {
    if (!IsObject(subwayGui) || subwayGui != g)
        return
    try state := subwayPlayer.playState
    catch
        state := 0
    if (state = WMP_PLAYING || state = WMP_BUFFERING || state = WMP_TRANSITIONING)
        return
    if (attempt < 2) {
        SetTimer(CheckSubwayPlaying.Bind(g, attempt + 1), -3000)
        return
    }
    StopSubway()
    PlaySubwayInBrowser()
}

BuildSubwayMenu() {
    global subwayMenu
    subwayMenu := Menu()
    subwayMenu.Add("Pin on top", ToggleSubwayTop)
    subwayMenu.Check("Pin on top")
    subwayMenu.Add("Choose another clip…", ChangeSubwayClip)
    subwayMenu.Add()                              ; separator
    subwayMenu.Add("Close", StopSubway)
}

ToggleSubwayTop(*) {
    hwnd := SubwayHwnd()
    if !hwnd
        return
    WinSetAlwaysOnTop(-1, "ahk_id " hwnd)
    subwayMenu.ToggleCheck("Pin on top")
}

; The video window, whichever kind is open (0 = none).
SubwayHwnd() {
    if IsObject(subwayGui)
        return subwayGui.Hwnd
    return (subwayBrowser && WinExist("ahk_id " subwayBrowser)) ? subwayBrowser : 0
}

; ---- mouse: the player swallows clicks, so these hotkeys move and control the window
MouseOverSubway(*) {
    hwnd := SubwayHwnd()
    if !hwnd {                                ; the browser window was closed: switch these hotkeys off
        SetTimer(StopSubway, -1)              ; (not from inside this check)
        return false
    }
    MouseGetPos(, , &win)                     ; win is always a top-level window
    return win = hwnd
}

; Hold the left button on the video and drag. Windows runs its own move loop
; (smooth, and the script does nothing per mouse move); a timer only notices the end.
DragSubway(*) {
    global subwayDrag
    hwnd := SubwayHwnd()
    if (!hwnd || IsObject(subwayDrag))
        return
    MouseGetPos(&mx, &my)
    WinGetPos(&wx, &wy, , , "ahk_id " hwnd)
    subwayDrag := {hwnd: hwnd, mx: mx, my: my, wx: wx, wy: wy, t: A_TickCount, manual: false}
    DllCall("ReleaseCapture")                                     ; the player holds the mouse
    PostMessage(0xA1, 2, ((my & 0xFFFF) << 16) | (mx & 0xFFFF), , "ahk_id " hwnd)   ; WM_NCLBUTTONDOWN, HTCAPTION
    SetTimer(WatchSubwayDrag, 25)
}

WatchSubwayDrag() {
    global subwayDrag
    d := subwayDrag
    if !IsObject(d) {
        SetTimer(WatchSubwayDrag, 0)
        return
    }
    alive := WinExist("ahk_id " d.hwnd)
    if (!alive || !GetKeyState("LButton", "P")) {                 ; the button is up: done
        SetTimer(WatchSubwayDrag, 0)
        subwayDrag := ""
        if alive {
            PostMessage(0x1F, 0, 0, , "ahk_id " d.hwnd)           ; WM_CANCELMODE: never leave a move loop stuck
            h := d.hwnd
            SetTimer(() => WinExist("ahk_id " h) && SaveWindowPos(h), -80)
        }
        return
    }
    MouseGetPos(&mx, &my)
    if (!d.manual && A_TickCount - d.t > 250) {                   ; Windows didn't pick the drag up (some browser windows)
        WinGetPos(&wx, &wy, , , "ahk_id " d.hwnd)
        if (wx = d.wx && wy = d.wy && Abs(mx - d.mx) + Abs(my - d.my) > 12)
            d.manual := true
    }
    if d.manual
        try WinMove(d.wx + mx - d.mx, d.wy + my - d.my, , , "ahk_id " d.hwnd)
}

ShowSubwayMenu(*) {
    subwayMenu.Show()
}

; ============================================================================
;  Fallback: an Edge / Chrome app window showing the clip
; ============================================================================
BrowserPath() {
    pf86 := EnvGet("ProgramFiles(x86)")
    localApp := EnvGet("LocalAppData")
    for p in [pf86 "\Microsoft\Edge\Application\msedge.exe", A_ProgramFiles "\Microsoft\Edge\Application\msedge.exe"
            , A_ProgramFiles "\Google\Chrome\Application\chrome.exe", pf86 "\Google\Chrome\Application\chrome.exe"
            , localApp "\Google\Chrome\Application\chrome.exe"] {
        if FileExist(p)
            return p
    }
    return ""
}

PlaySubwayInBrowser() {
    global subwayStarting
    exe := BrowserPath()
    if (exe = "") {
        ShowTip("Couldn't play the video: needs Windows Media Player, Edge or Chrome.", 4000)
        return
    }
    subwayStarting := true
    try StartSubwayBrowser(exe)
    subwayStarting := false
}

StartSubwayBrowser(exe) {
    global subwayBrowser
    ; the page is written again at every start, so a leftover or swapped file is never used
    html := '<!doctype html><meta charset="utf-8"><title>Subway Surfers</title>'
          . '<style>html,body{margin:0;height:100%;background:#000;overflow:hidden}'
          . 'video{display:block;width:100%;height:100%;object-fit:cover}</style>'
          . '<video src="' FileUrl(SubwayVideoPath()) '" autoplay muted loop playsinline></video>'
    try {
        f := FileOpen(SUBWAY_PAGE_FILE, "w", "UTF-8-RAW")
        f.Write(html)
        f.Close()
    } catch {
        ShowTip("Couldn't write the video page.", 3000)
        return
    }
    profile := A_AppData "\PokemmoTools\subway"
    try DirCreate(profile)
    pageUrl := FileUrl(SUBWAY_PAGE_FILE)
    args := ' --app="' pageUrl '" --no-first-run --mute-audio --autoplay-policy=no-user-gesture-required'
          . ' --user-data-dir="' profile '"'
    try {
        Run('"' exe '"' args)
    } catch {
        ShowTip("Couldn't start the browser.", 3000)
        return
    }
    if !WinWait("Subway Surfers ahk_class Chrome_WidgetWin_1", , 8)    ; by title: a running browser may take over
        return
    subwayBrowser := WinExist()
    PlaceSubwayBrowser()
    BuildSubwayMenu()
    TrackWindow({Hwnd: subwayBrowser}, "subway")
    SubwayMouseKeys(true)
}

; "C:\some dir\a#b.mp4" -> "file:///C:/some%20dir/a%23b.mp4"
FileUrl(path) {
    path := StrReplace(path, "%", "%25")
    path := StrReplace(path, "#", "%23")
    path := StrReplace(path, " ", "%20")
    return "file:///" StrReplace(path, "\", "/")
}

; No title bar if the browser allows it, then the corner of the screen, always on top.
PlaceSubwayBrowser() {
    id := "ahk_id " subwayBrowser
    try {
        WinRestore(id)
        WinSetStyle("-0xC00000", id)
        r := SubwayRect()
        WinMove(r.x, r.y, r.w, r.h, id)
        WinSetAlwaysOnTop(true, id)
    }
    SubwayRoundCorners(subwayBrowser)                 ; the browser may round it already; harmless if not allowed
}
