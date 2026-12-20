; ============================================================================
;  Program start. Must come last: every global above is initialised by now.
; ============================================================================
CoordMode("Mouse", "Screen")          ; default for every thread (hotkeys, timers)
Persistent                            ; the launcher's X only hides it: the program lives in the tray
; No SetThreadDpiAwarenessContext(-4) (per-monitor v2) here on purpose: AutoHotkey scales a Gui's controls
; once, by A_ScreenDPI, and doesn't rescale them on WM_DPICHANGED; under per-monitor v2 Windows would no
; longer stretch them either, so windows moved to a monitor with another scaling would lay out wrongly.
; The -DPIScale window (the grid) also size themselves from A_ScreenDPI. System DPI awareness stays.

; Only one copy runs (also a second copy of the exe in another folder: they would share Settings.ini and
; hotkeys). The copy that is already running is never closed: a second start asks it to show its launcher
; (the launcher's X only hides it to the tray) and ends silently. A reload of this program starts a new copy
; while the old one is still ending: that one is waited for, up to 3 s.
; Both "PokeMMOTools_" names below must never change: they are how a copy from before the rename (up to 3.0.2)
; and a newer one see each other.
SHOW_LAUNCHER_MSG := DllCall("RegisterWindowMessage", "Str", "PokeMMOTools_ShowLauncher", "UInt")
asked := false
Loop 30 {
    otherCopy := false
    oneCopyMutex := DllCall("CreateMutex", "Ptr", 0, "Int", 0, "Str", "PokeMMOTools_OneCopy", "Ptr")   ; held until exit
    if (A_LastError != 183)           ; ERROR_ALREADY_EXISTS
        break
    otherCopy := true
    DllCall("CloseHandle", "Ptr", oneCopyMutex)
    if !asked {                       ; HWND_BROADCAST: only the running copy has a handler for this message
        asked := true
        DllCall("PostMessage", "Ptr", 0xFFFF, "UInt", SHOW_LAUNCHER_MSG, "Ptr", 0, "Ptr", 0)
    }
    Sleep(100)
}
if otherCopy
    ExitApp()
startHidden := false                  ; started by Start with Windows (/tray): no launcher window at boot
for arg in A_Args
    if (arg = "/tray")
        startHidden := true
; Settings.ini is normally created by PickConfigFile() already; this covers it having been deleted since.
try CreateConfigFile(CONFIG_FILE)

LoadAudioSettings()
LoadGridSettings()
LoadEggSettings()
StartClockService()
InitHoney()
LoadMediaSettings()                   ; media hotkeys work from the start
try BindEggHotkeysAtStart()
OnMessage(0x232, OnExitSizeMove)      ; WM_EXITSIZEMOVE: remember where windows were dragged to
OnExit(CleanUpOnExit)                 ; the tray's Exit and ExitApp both end up here

; Last thing before the program ends: release hotkeys, stop sounds, hide tooltips. Never blocks the exit.
CleanUpOnExit(*) {
    try {
        for slot in slotKeys.Clone()
            UnbindHotkey(slot)
    }
    try DllCall("winmm\mciSendStringW", "Str", "close all", "Ptr", 0, "UInt", 0, "Ptr", 0)
    try ToolTip()
    return 0
}

trayTitle := APP_TITLE " " VersionText()
STARTUP_LINK := A_Startup "\" APP_TITLE ".lnk"   ; "Start with Windows": opt-in, never created by itself
try TakeOverOldStartupLink()
TRAY_GRID := "Show grid"
TRAY_HONEY_START := "Start honey timer", TRAY_HONEY_CLEAR := "Clear honey timer"
IS_STORE_APP := RunsAsStoreApp()
TRAY_STARTUP := IS_STORE_APP ? "Start with Windows..." : "Start with Windows"     ; the Store version opens a page
trayHoneyItem := TRAY_HONEY_START     ; the honey item's current name (it changes with the timer)
UpdateTrayTip()                       ; name and version, or a honey timer saved from last time
if (!A_IsCompiled && FileExist(A_ScriptDir "\assets\icon.ico"))    ; the exe carries its icon already
    try TraySetIcon(A_ScriptDir "\assets\icon.ico")
A_TrayMenu.Delete()
A_TrayMenu.Add(trayTitle, ShowLauncher)         ; first line: name and version (greyed out)
A_TrayMenu.Disable(trayTitle)
A_TrayMenu.Add()
A_TrayMenu.Add("Open launcher", ShowLauncher)
A_TrayMenu.Add("Grid Overlay", OpenGridGUI)
A_TrayMenu.Add("Egg Timer", OpenEggGUI)
A_TrayMenu.Add("Honey Tree Timer", OpenHoneyGUI)
A_TrayMenu.Add()
A_TrayMenu.Add(TRAY_GRID, TrayToggleGrid)       ; same as the grid's toggle key
A_TrayMenu.Add(trayHoneyItem, TrayHoneyStartClear)
A_TrayMenu.Add()
A_TrayMenu.Add(TRAY_STARTUP, ToggleStartWithWindows)
if IS_STORE_APP                                 ; Windows keeps its Settings.ini in a hidden package folder
    A_TrayMenu.Add("Show settings file", ShowSettingsFile)
A_TrayMenu.Add("Reload settings", TrayReloadSettings)
A_TrayMenu.Add()
A_TrayMenu.Add("Exit", QuitApp)                 ; asks first while a timer is running
A_TrayMenu.Default := "Open launcher"
A_TrayMenu.ClickCount := 1                      ; a single left click opens (or raises) the launcher
RefreshTrayMenu()
OnMessage(0x404, OnTrayIcon)                    ; AHK_NOTIFYICON: mouse over or on the tray icon

BuildLauncher()
OnMessage(SHOW_LAUNCHER_MSG, (*) => SetTimer(ShowLauncher, -1))   ; a second start of the program asks for this

; --- Tray --------------------------------------------------------------------
; Native tray menus can't take the app's colours, so the menu stays plain; it is kept short and
; its check marks and the honey item are brought up to date just before it opens.

OnTrayIcon(wParam, lParam, msg, hwnd) {
    switch lParam & 0xFFFF {
        case 0x200: UpdateTrayTip()                  ; WM_MOUSEMOVE: the tooltip is about to show
        case 0x204, 0x205: RefreshTrayMenu()         ; right button down / up: the menu is about to open
    }
}

RefreshTrayMenu() {
    global trayHoneyItem
    try {
        name := HoneyTimerRunning() ? TRAY_HONEY_CLEAR : TRAY_HONEY_START
        if (name != trayHoneyItem) {
            A_TrayMenu.Rename(trayHoneyItem, name)
            trayHoneyItem := name
        }
    }
    gridOn := false
    try gridOn := IsObject(gridOverlay) && gridVisible
    try gridOn ? A_TrayMenu.Check(TRAY_GRID) : A_TrayMenu.Uncheck(TRAY_GRID)
    try (!IS_STORE_APP && StartupLinkIsOurs()) ? A_TrayMenu.Check(TRAY_STARTUP) : A_TrayMenu.Uncheck(TRAY_STARTUP)
}

TrayToggleGrid(*) {
    if (IsSet(gridSetup) && IsObject(gridSetup)) {
        ShowTip("Finish or cancel “Fit on screen” first.", 3000)
        return
    }
    try ToggleGridOverlay()
    RefreshTrayMenu()
}

TrayHoneyStartClear(*) {
    running := false
    try running := HoneyTimerRunning()
    try running ? HoneyClear() : HoneyStart()
    RefreshTrayMenu()
    UpdateTrayTip()
}

OldStartupLink(old) => A_Startup "\" old ".lnk"

; "Start with Windows" was ticked in a version with an old name, in this same folder: keep it ticked, but for
; this exe. A copy in another folder keeps its shortcut, like with any moved exe.
TakeOverOldStartupLink() {
    for old in OLD_APP_TITLES {
        link := OldStartupLink(old)
        if !FileExist(link)
            continue
        FileGetShortcut(link, &target)
        SplitPath(target, , &dir)
        if (dir != A_ScriptDir)
            continue
        CreateStartupLink()
        FileDelete(link)
    }
}

; True when this exe itself is inside an installed Store package. Having a package identity isn't enough: a normal
; exe inherits one when a Store app (a terminal, for example) starts it.
RunsAsStoreApp() {
    len := 1024, path := Buffer(len * 2, 0)
    if DllCall("GetCurrentPackagePath", "UInt*", &len, "Ptr", path)      ; not 0: no package
        return false
    return StrGet(path) = A_ScriptDir
}

; The Store version's Settings.ini is redirected into the package's own storage: show the real file in
; Explorer (which runs outside the package and would not find it under the redirected path).
ShowSettingsFile(*) {
    try {
        f := FileOpen(CONFIG_FILE, "r")
        buf := Buffer(65536, 0)
        n := DllCall("GetFinalPathNameByHandleW", "Ptr", f.Handle, "Ptr", buf, "UInt", 32768, "UInt", 0, "UInt")
        f.Close()
        if (!n || n >= 32768)
            throw Error("no path")
        path := RegExReplace(StrGet(buf), "^\\\\\?\\UNC\\", "\\")     ; \\?\UNC\server\x -> \\server\x
        path := RegExReplace(path, "^\\\\\?\\")                        ; \\?\C:\x -> C:\x
        Run('explorer.exe /select,"' path '"')
    } catch {
        ShowTip("Couldn't open the folder of Settings.ini.", 4000)
    }
}

CreateStartupLink() {
    FileCreateShortcut(A_ScriptFullPath, STARTUP_LINK, A_ScriptDir, "/tray", "Start " APP_TITLE)
}

; Adds or removes the shortcut in the user's Startup folder. Only this menu item touches it, apart from the
; one-time takeover above.
; True when the shortcut exists and starts THIS exe (a moved or renamed exe leaves it pointing elsewhere).
StartupLinkIsOurs() {
    if !FileExist(STARTUP_LINK)
        return false
    try FileGetShortcut(STARTUP_LINK, &target)
    catch
        return false
    return target = A_ScriptFullPath
}

; The Store version (store/AppxManifest.xml) has a startup entry that Windows manages: a shortcut would point into a
; folder that is renamed with every update, and a switch the user turned off there can't be turned on from here.
ToggleStartWithWindows(*) {
    if IS_STORE_APP {
        try {
            Run("ms-settings:startupapps")
            ShowTip("Turn " APP_TITLE " on or off in this list.", 5000)
        } catch {
            ShowTip("Open Settings > Apps > Startup to turn " APP_TITLE " on or off.", 5000)
        }
        return
    }
    try {
        if StartupLinkIsOurs()
            FileDelete(STARTUP_LINK)
        else        ; also re-points a shortcut that a moved exe left behind
            CreateStartupLink()
        for old in OLD_APP_TITLES         ; it would start the old version next to, or instead of, this one
            if FileExist(OldStartupLink(old))
                FileDelete(OldStartupLink(old))
    } catch {
        ShowTip("Couldn't change the shortcut in the Startup folder.", 4000)
    }
    RefreshTrayMenu()
}

TrayReloadSettings(*) {
    try ApplyHoneyHotkey()
    try {
        if ApplyMediaHotkeys()            ; a bad key keeps its own tip on screen
            ShowTip("Settings reloaded.")
    }
}

; The tray tooltip: "EclipseTools · Egg 3:12 · Honey 41:05" while a timer runs, else name and version.
; Its 1 s timer runs only while a timer counts; hovering the icon starts it again.
UpdateTrayTip() {
    status := ""
    try {
        if eggRunning
            status .= " " Chr(0xB7) " Egg " TrayClock(eggEndMs - AtomicNowMs())
    }
    try {
        if HoneyTimerRunning()
            status .= " " Chr(0xB7) " Honey " TrayClock(honeyEnd - AtomicNowMs())
    }
    tip := SubStr((status = "") ? trayTitle : APP_TITLE status, 1, 127)   ; Windows' limit for the tip
    if (A_IconTip != tip)
        A_IconTip := tip
    SetTimer(UpdateTrayTip, (status = "") ? 0 : 1000)
}

; "3:12" from milliseconds left (rounded up, like the timers' own countdowns).
TrayClock(ms) {
    s := Max(0, Ceil(ms / 1000))
    return (s // 60) ":" Format("{:02d}", Mod(s, 60))
}
