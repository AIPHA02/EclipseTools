; PokeMMO Tools without Media Controls: grid overlay, egg timer, honey tree timer.
; Needs AutoHotkey v2 (https://www.autohotkey.com). Run this file, or compile it with Ahk2Exe.
;@Ahk2Exe-SetMainIcon assets\icon.ico
;@Ahk2Exe-SetName PokeMMO Tools
;@Ahk2Exe-SetDescription PokeMMO Tools: grid overlay and timers (no media controls)
;@Ahk2Exe-SetCopyright (c) 2026 Yugi. Code: MIT. Pictures and video: see ASSETS.md
;@Ahk2Exe-SetCompanyName Yugi (open source)
;@Ahk2Exe-SetOrigFilename PokemmoTools-NoMedia.exe
;@Ahk2Exe-SetVersion 0.0.0.0
;@Ahk2Exe-SetProductVersion dev
#Requires AutoHotkey v2.0
#SingleInstance Force

MEDIA_ENABLED := false              ; this edition has no Media Controls (PokemmoTools.ahk: true)

#Include src\Version.ahk            ; first: the build rewrites the version in it
#Include src\Common.ahk
#Include src\Clock.ahk
#Include src\embedded\Sounds.ahk
#Include src\embedded\BackgroundNoMedia.ahk   ; the launcher picture with four rows
#Include src\embedded\SubwayVideo.ahk
#Include src\GridOverlay.ahk
#Include src\EggTimer.ahk
#Include src\HoneyTimer.ahk
#Include src\Subway.ahk
#Include src\Media.ahk
#Include src\Launcher.ahk
#Include src\Startup.ahk              ; keep last
