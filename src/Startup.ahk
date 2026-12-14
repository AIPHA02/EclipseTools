; ============================================================================
;  Program start. Must come last: every global above is initialised by now.
; ============================================================================
CoordMode("Mouse", "Screen")          ; default for every thread (hotkeys, timers)
; Settings.ini is normally created by PickConfigFile() already; this covers it having been deleted since.
; Only one copy runs: #SingleInstance covers the same exe, this mutex covers the other version
; (PokemmoTools.exe and PokemmoTools-NoMedia.exe share Settings.ini, hotkeys and sounds).
Loop 30 {                             ; a copy that #SingleInstance Force just closed may need a moment
    otherCopy := false
    oneCopyMutex := DllCall("CreateMutex", "Ptr", 0, "Int", 0, "Str", "PokeMMOTools_OneCopy", "Ptr")   ; held until exit
    if (A_LastError != 183)           ; ERROR_ALREADY_EXISTS
        break
    otherCopy := true
    DllCall("CloseHandle", "Ptr", oneCopyMutex)
    Sleep(100)
}
if otherCopy {
    MsgBox("PokeMMO Tools is already running (maybe the other version). Close it first.", "PokeMMO Tools", "Icon!")
    ExitApp()
}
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

trayTitle := APP_TITLE " " VersionText()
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
if MEDIA_ENABLED
    A_TrayMenu.Add("Media Controls", OpenMediaGUI)
A_TrayMenu.Add("Subway Surfers", ToggleSubway)
A_TrayMenu.Add()
A_TrayMenu.Add("Exit", LauncherClose)         ; asks first while a timer is running, like the launcher's X
A_TrayMenu.Default := "Open launcher"

BuildLauncher()
