; ============================================================================
;  Program start. Must come last: every global above is initialised by now.
; ============================================================================
CoordMode("Mouse", "Screen")          ; default for every thread (hotkeys, timers)
if !FileExist(CONFIG_FILE)            ; create the settings file as Unicode so any file path survives
    try FileAppend("", CONFIG_FILE, "UTF-16")

LoadAudioSettings()
LoadGridSettings()
LoadEggSettings()
StartClockService()
InitHoney()
InitSubway()
OnMessage(0x232, OnExitSizeMove)      ; WM_EXITSIZEMOVE: remember where windows were dragged to

A_IconTip := APP_TITLE
A_TrayMenu.Delete()
A_TrayMenu.Add("Open launcher", ShowLauncher)
A_TrayMenu.Add("Grid Overlay", OpenGridGUI)
A_TrayMenu.Add("Egg Timer", OpenEggGUI)
A_TrayMenu.Add("Honey Tree Timer", OpenHoneyGUI)
A_TrayMenu.Add("Subway Surfers", ToggleSubway)
A_TrayMenu.Add()
A_TrayMenu.Add("Exit", (*) => ExitApp())
A_TrayMenu.Default := "Open launcher"

BuildLauncher()
