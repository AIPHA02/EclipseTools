; ============================================================================
;  Media Controls
;  Play/pause, next and previous track for whatever Windows is playing right now
;  (Spotify, YouTube in a browser, ...), plus the Windows volume. The buttons send
;  the same media keys as a keyboard with media keys, so the player doesn't need
;  to have focus. Optional global hotkeys work everywhere, also inside the game,
;  from the moment the program starts.
; ============================================================================
MEDIA_W    := 360
MEDIA_STEP := 5                       ; volume step in percent for the - / + buttons and hotkeys
MEDIA_ICON_FONT := "Segoe MDL2 Assets"   ; icon font built into Windows 10 and 11

; action, label in the window, default hotkey ("" = none)
MEDIA_ACTIONS := [["PlayPause", "Play / pause"], ["Next", "Next track"], ["Prev", "Previous track"]
                , ["VolUp", "Volume up"], ["VolDown", "Volume down"], ["Mute", "Mute"]]
MEDIA_HANDLERS := Map("PlayPause", MediaPlayPause, "Next", MediaNext, "Prev", MediaPrev
                    , "VolUp", MediaVolUp, "VolDown", MediaVolDown, "Mute", MediaMute)

mediaKeys := Map()                    ; action -> hotkey
mediaGui := ""
mediaNow := "", mediaSlider := "", mediaPct := "", mediaMuteBtn := ""
mediaShownVol := -1, mediaShownMute := -1

; [Media] <action>Hotkey in Settings.ini. Hotkeys are bound at start, not only while the window is open.
LoadMediaSettings() {
    for a in MEDIA_ACTIONS
        mediaKeys[a[1]] := Trim(IniRead(CONFIG_FILE, "Media", a[1] "Hotkey", ""))
    bad := ""
    for a in MEDIA_ACTIONS {
        key := mediaKeys[a[1]]
        if (key != "" && !BindHotkey("media" a[1], key, MEDIA_HANDLERS[a[1]]))
            bad .= (bad = "" ? "" : ", ") "'" key "'"
    }
    if (bad != "")
        ShowTip("Media hotkey " bad " can't be used (invalid or taken). Change it in Media Controls.", 4500)
}

; ============================================================================
;  Actions
; ============================================================================
MediaPlayPause(*) => Send("{Media_Play_Pause}")
MediaNext(*) => Send("{Media_Next}")
MediaPrev(*) => Send("{Media_Prev}")
MediaVolUp(*) => MediaChangeVolume(MEDIA_STEP)
MediaVolDown(*) => MediaChangeVolume(-MEDIA_STEP)

MediaMute(*) {
    try SoundSetMute(-1)                          ; -1 = toggle
    MediaRefresh()
    MediaVolumeTip()
}

; Turning the volume up also unmutes, like the volume keys on a keyboard.
MediaChangeVolume(delta) {
    try {
        if (delta > 0 && SoundGetMute())
            SoundSetMute(0)
        SoundSetVolume((delta > 0 ? "+" : "") delta)  ; "+5" / "-5" = relative
    }
    MediaRefresh()
    MediaVolumeTip()
}

; With the window hidden (a hotkey in the game), a short tooltip shows the new volume.
MediaVolumeTip() {
    if (IsObject(mediaGui) && WinActive("ahk_id " mediaGui.Hwnd))
        return
    try ShowTip(SoundGetMute() ? "Muted" : "Volume " Round(SoundGetVolume()) "%", 1000)
}

OnMediaSlider(ctrl, *) {
    try {
        if SoundGetMute()
            SoundSetMute(0)
        SoundSetVolume(ctrl.Value)
    }
    MediaRefresh()
}

; ============================================================================
;  Hotkey fields
; ============================================================================
OnMediaHotkeyEdit(action, ctrl, *) {
    if !IsObject(mediaGui)                        ; the window is closing
        return
    key := Trim(ctrl.Value)
    old := mediaKeys[action]
    if (key = old)
        return
    cb := MEDIA_HANDLERS[action]
    if (!IsHotkeyAvailable("media" action, key, cb) || !BindHotkey("media" action, key, cb)) {
        ShowTip("'" key "' can't be used: not a valid hotkey, or already taken.", 3500)
        ctrl.Value := old
        return
    }
    mediaKeys[action] := key
    try {
        IniWrite(key, CONFIG_FILE, "Media", action "Hotkey")
    } catch {
        ShowTip("Couldn't write " CONFIG_FILE, 4000)
    }
}

; ============================================================================
;  Window
; ============================================================================
OpenMediaGUI(*) {
    global mediaGui, mediaNow, mediaSlider, mediaPct, mediaMuteBtn, mediaShownVol, mediaShownMute

    if IsObject(mediaGui)
        return ShowWindow(mediaGui)
    mediaShownVol := -1, mediaShownMute := -1

    g := NewWindow("Media Controls", CloseMediaGUI)
    AddPiPToggle(g, "media", 340, 12)

    ; --- now playing (Spotify shows the song in its window title) and the three big buttons
    g.SetFont("s10 norm", "Segoe UI")
    mediaNow := g.Add("Text", "x20 y40 w320 h24 Center +0x200 +0x4000 c" UI_MUTED, "")   ; 0x4000: "..." when too long
    MediaIconButton(g, 20, 76, 96, 48, Chr(0xE892), MediaPrev)                            ; previous
    MediaIconButton(g, 124, 76, 112, 48, Chr(0xE768) "  " Chr(0xE769), MediaPlayPause)    ; play / pause
    MediaIconButton(g, 244, 76, 96, 48, Chr(0xE893), MediaNext)                           ; next

    ; --- Windows volume
    y := 140
    AddSeparator(g, y, 20, 320)
    y += 16
    AddLabel(g, 20, y, 200, "Windows volume")
    g.SetFont("s9 norm", "Segoe UI")
    mediaPct := g.Add("Text", Format("x240 y{} w100 h24 +0x200 Right c{}", y, UI_TEXT), "")
    y += 32
    MediaIconButton(g, 20, y, 40, 28, Chr(0xE993), MediaVolDown, "s11")                   ; volume down
    g.SetFont("s9 norm", "Segoe UI")
    mediaSlider := g.Add("Slider", Format("x64 y{} w180 h28 Range0-100 NoTicks -Theme Background{}", y + 2, UI_BG), 0)
    mediaSlider.OnEvent("Change", OnMediaSlider)
    MediaIconButton(g, 248, y, 40, 28, Chr(0xE995), MediaVolUp, "s11")                    ; volume up
    mediaMuteBtn := MediaIconButton(g, 296, y, 44, 28, Chr(0xE74F), MediaMute, "s11")     ; mute
    y += 36
    g.SetFont("s8 norm", "Segoe UI")
    g.Add("Text", Format("x20 y{} w320 h32 c{}", y, UI_MUTED)
        , "The same volume as your keyboard's volume keys: it changes the sound of everything.")
    y += 40

    ; --- hotkeys
    AddSeparator(g, y, 20, 320)
    y += 16
    AddLabel(g, 20, y, 200, "Hotkeys")
    AddHint(g, 150, y, 190, "empty = none").Opt("Right")
    y += 32
    for a in MEDIA_ACTIONS {
        g.SetFont("s9 norm", "Segoe UI")
        g.Add("Text", Format("x20 y{} w200 h24 +0x200 c{}", y, UI_LABEL), a[2])
        ed := AddEdit(g, 250, y, 90, mediaKeys[a[1]], "Center")
        ed.OnEvent("LoseFocus", OnMediaHotkeyEdit.Bind(a[1]))
        y += 32
    }
    g.SetFont("s8 norm", "Segoe UI")
    g.Add("Text", Format("x20 y{} w320 h44 c{}", y, UI_MUTED)
        , "They work everywhere, also in the game. Examples: ^!Space = Ctrl+Alt+Space, F7, #Right = Win+Right. "
        . "Your keyboard's own media keys keep working too.")
    y += 52

    mediaGui := g                                 ; only now can the refresh timer touch the window
    ShowRemembered(g, "media", "w" MEDIA_W " h" y)
    MediaRefresh()
    SetTimer(MediaRefresh, 500)                   ; volume changed elsewhere, a new song in Spotify
}

; An icon button in the Windows icon font.
MediaIconButton(g, x, y, w, h, glyph, onClick, fontSize := "s16") {
    g.SetFont(fontSize " norm", MEDIA_ICON_FONT)
    btn := g.Add("Button", Format("x{} y{} w{} h{}", x, y, w, h), glyph)
    btn.OnEvent("Click", onClick)
    DarkControl(btn)
    return btn
}

; The X hides the window. The hotkeys stay active; the launcher brings the window back.
CloseMediaGUI(g, *) {
    g.Hide()
    return 1
}

MediaRefresh() {
    global mediaShownVol, mediaShownMute
    if (!IsObject(mediaGui) || !DllCall("IsWindowVisible", "Ptr", mediaGui.Hwnd))
        return
    vol := 0, muted := false
    try vol := Round(SoundGetVolume())
    try muted := SoundGetMute() ? true : false
    if (vol != mediaShownVol || muted != mediaShownMute) {
        mediaShownVol := vol, mediaShownMute := muted
        if (mediaSlider.Value != vol)
            mediaSlider.Value := vol
        mediaPct.Text := muted ? "Muted" : vol "%"
        mediaPct.SetFont("s9 norm c" (muted ? COL_WARN : UI_TEXT), "Segoe UI")
        mediaMuteBtn.Text := muted ? Chr(0xE767) : Chr(0xE74F)   ; muted: show "unmute"
    }
    song := SpotifySong()
    SetIfChanged(mediaNow, song != "" ? "Spotify:  " song : "Controls Spotify, YouTube and other players")
}

; The song Spotify shows in its window title ("Artist - Song"), or "" when paused or not running.
SpotifySong() {
    DetectHiddenWindows(true)                     ; Spotify can sit hidden in the tray
    try {
        for hwnd in WinGetList("ahk_exe Spotify.exe") {
            title := WinGetTitle(hwnd)
            if (InStr(title, " - ") && InStr(WinGetClass(hwnd), "Chrome_WidgetWin"))
                return title
        }
    }
    return ""
}
