; TEST ONLY (branch screenshot-test): opens each window of PokeMMO Tools and saves a picture of it.
; Runs on GitHub's Windows runner. Nothing here touches the game.
#Requires AutoHotkey v2.0
#SingleInstance Force
FileAppend("load: start`\n", A_ScriptDir "\screenshots\load.txt")
#Include PokemmoTools.ahk              ; its startup code runs first, then the steps below
FileAppend("load: app loaded`\n", A_ScriptDir "\screenshots\load.txt")

OUT_DIR := A_ScriptDir "\screenshots"
DirCreate(OUT_DIR)
TEST_LOG := OUT_DIR "\log.txt"

Snap(name, target) {
    hwnd := IsObject(target) ? target.Hwnd : WinGetID(target)
    WinGetPos(&x, &y, &w, &h, "ahk_id " hwnd)
    RunWait(Format('powershell -NoProfile -ExecutionPolicy Bypass -File "{1}\tools\snap-window.ps1" {2} {3} {4} "{5}\{6}.png"'
        , A_ScriptDir, hwnd, w, h, OUT_DIR, name))
    WriteLog(name " " w "x" h)
}

Steps() {
    global eggNoteText, eggNoteUntil, eggGoal, eggHatched
    WriteLog("start; screen " A_ScreenWidth "x" A_ScreenHeight)
    RunWait(Format('powershell -NoProfile -ExecutionPolicy Bypass -File "{1}\tools\snap.ps1" 0 0 {2} {3} "{4}\0-desktop.png"', A_ScriptDir, A_ScreenWidth, A_ScreenHeight, OUT_DIR))
    try {
        Sleep 1500
        WriteLog("windows: " WinGetList().Length)
        ShowLauncher()
        Sleep 900
        Snap("1-launcher", launcher)

        OpenEggGUI()
        Sleep 900
        Snap("2-egg-full", eggGui)
        ToggleEggCompact()
        Sleep 600
        Snap("3-egg-compact", eggGui)

        ; the warning two hatches before a goal of 600: 584 eggs = 73 hatches
        eggGoal := 600
        eggHatched := 73
        eggNoteText := "2 egg hatches left"
        eggNoteUntil := A_TickCount + 120000
        UpdateEggUI(AtomicNowMs())
        Sleep 600
        Snap("4-egg-compact-warning", eggGui)

        OpenHoneyGUI()
        Sleep 900
        Snap("5-honey-full", honeyGui)
        ToggleHoneyCompact()
        Sleep 600
        Snap("6-honey-compact", honeyGui)

        OpenGridGUI()
        Sleep 900
        Snap("7-grid-settings", "Grid Overlay")
    } catch as e {
        WriteLog("ERROR: " e.Message " (line " e.Line ")")
    }
    WriteLog("done")
    ExitApp()
}

SetTimer(Steps, -100)
