; ============================================================================
;  Program start. Must come last: every global above is initialised by now.
; ============================================================================
CoordMode("Mouse", "Screen")          ; default for every thread (hotkeys, timers)
; Settings.ini is normally created by PickConfigFile() already; this covers it having been deleted since.
; Only one instance runs (#SingleInstance Force in PokemmoTools.ahk), so nobody else writes it meanwhile.
try CreateConfigFile(CONFIG_FILE)

LoadAudioSettings()
LoadGridSettings()
LoadEggSettings()
StartClockService()
InitHoney()
InitSubway()
if MEDIA_ENABLED
    LoadMediaSettings()               ; media hotkeys work from the start
OnMessage(0x232, OnExitSizeMove)      ; WM_EXITSIZEMOVE: remember where windows were dragged to
OnExit(CleanUpOnExit)                 ; the tray's Exit, the launcher's X and ExitApp all end up here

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

trayTitle := APP_TITLE " " APP_VERSION
A_IconTip := trayTitle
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
A_TrayMenu.Add("Subway Surfers", ToggleSubway)
if MEDIA_ENABLED
    A_TrayMenu.Add("Media Controls", OpenMediaGUI)
A_TrayMenu.Add()
A_TrayMenu.Add("Exit", (*) => ExitApp())
A_TrayMenu.Default := "Open launcher"

BuildLauncher()
