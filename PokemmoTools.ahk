; PokeMMO Tools: grid overlay, egg timer, honey tree timer, Subway Surfers clip; music buttons in the timers.
; Needs AutoHotkey v2 (https://www.autohotkey.com). Run this file, or compile it with Ahk2Exe.
; (No commas in ;@Ahk2Exe- lines: Ahk2Exe reads a comma as the start of another parameter.)
;@Ahk2Exe-SetMainIcon assets\icon.ico
;@Ahk2Exe-SetName PokeMMO Tools
;@Ahk2Exe-SetDescription PokeMMO Tools: grid overlay and timers
;@Ahk2Exe-SetCopyright (c) 2026 Yugi. Code: MIT. Pictures and video: see ASSETS.md
;@Ahk2Exe-SetCompanyName Yugi (open source)
;@Ahk2Exe-SetOrigFilename PokemmoTools.exe
;@Ahk2Exe-SetVersion 0.0.0.0
;@Ahk2Exe-SetProductVersion dev
#Requires AutoHotkey v2.0
#SingleInstance Force

MEDIA_ENABLED := true               ; this edition has the music buttons and media hotkeys (PokemmoTools-NoMedia.ahk: false)

#Include src\Version.ahk            ; first: the build rewrites the version in it
#Include src\Common.ahk
#Include src\Clock.ahk
#Include src\embedded\Sounds.ahk
#Include src\embedded\Background.ahk
#Include src\embedded\SubwayVideo.ahk
#Include src\GridOverlay.ahk
#Include src\EggTimer.ahk
#Include src\HoneyTimer.ahk
#Include src\Subway.ahk
#Include src\Media.ahk
#Include src\Launcher.ahk
#Include src\Startup.ahk              ; keep last
