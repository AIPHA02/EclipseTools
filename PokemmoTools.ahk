; PokeMMO Tools: grid overlay, egg timer, honey tree timer.
; Needs AutoHotkey v2 (https://www.autohotkey.com). Run this file, or compile it with Ahk2Exe.
;@Ahk2Exe-SetMainIcon assets\icon.ico
;@Ahk2Exe-SetName PokeMMO Tools
;@Ahk2Exe-SetDescription PokeMMO Tools: grid overlay and timers
;@Ahk2Exe-SetCopyright MIT licence
#Requires AutoHotkey v2.0
#SingleInstance Force

#Include src\Common.ahk
#Include src\Clock.ahk
#Include src\embedded\Sounds.ahk
#Include src\embedded\Background.ahk
#Include src\embedded\SubwayVideo.ahk
#Include src\GridOverlay.ahk
#Include src\EggTimer.ahk
#Include src\HoneyTimer.ahk
#Include src\Subway.ahk
#Include src\Launcher.ahk
#Include src\Startup.ahk              ; keep last
