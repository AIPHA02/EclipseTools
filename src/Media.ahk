; ============================================================================
;  Media controls: a small strip of buttons in the Egg Timer and the Honey Tree Timer.
;  Play/pause, next and previous track for whatever Windows is playing right now
;  (Spotify, YouTube in a browser, ...). The buttons send the same media keys as a
;  keyboard with media keys, so the player doesn't need to have focus.
;  The volume buttons change only the app that is playing (like the Windows volume
;  mixer), never the Windows volume and never the game.
;  Optional global hotkeys, set in Settings.ini ([Media]), work everywhere, also
;  inside the game, from the moment the program starts. The tray's "Reload settings"
;  applies a changed key without a restart (ApplyMediaHotkeys).
; ============================================================================
MEDIA_STEP := 5                       ; volume step in percent for the - / + buttons and hotkeys
; apps that count as players: when several apps make sound, these win (e.g. over a Discord call)
MEDIA_PLAYERS := "spotify.exe,chrome.exe,msedge.exe,firefox.exe,opera.exe,opera_gx.exe,brave.exe,vivaldi.exe,arc.exe,"
               . "vlc.exe,wmplayer.exe,applemusic.exe,itunes.exe,deezer.exe,tidal.exe,amazon music.exe,music.ui.exe,"
               . "video.ui.exe,mpc-hc64.exe,potplayermini64.exe,foobar2000.exe,aimp.exe"
MEDIA_SKIP := "pokemmo.exe,java.exe,javaw.exe"    ; never change the game's own volume
MEDIA_NAMES := Map("spotify.exe", "Spotify", "chrome.exe", "Chrome", "msedge.exe", "Edge", "firefox.exe", "Firefox"
                 , "opera.exe", "Opera", "opera_gx.exe", "Opera GX", "brave.exe", "Brave", "vlc.exe", "VLC")
MEDIA_ICON_FONT := "Segoe MDL2 Assets"   ; icon font built into Windows 10 and 11

; action -> what it does; [Media] <action>Hotkey in Settings.ini sets its key (empty = none)
MEDIA_HANDLERS := Map("PlayPause", MediaPlayPause, "Next", MediaNext, "Prev", MediaPrev
                    , "VolUp", MediaVolUp, "VolDown", MediaVolDown, "Mute", MediaMute)

mediaTargetExe := ""                  ; the app the volume buttons controlled last

; Binds the [Media] hotkeys at start.
LoadMediaSettings() => ApplyMediaHotkeys()

; Reads the [Media] hotkeys from Settings.ini again and binds them, without a restart: a changed key
; replaces the old one, an emptied one is switched off. A key that can't be used (invalid, a media key,
; or taken) is switched off too, so what works always matches the file, and a tooltip names it.
; Returns true if every key could be used.
ApplyMediaHotkeys() {
    for action in MEDIA_HANDLERS                  ; all off first: two actions may have swapped keys
        UnbindHotkey("media" action)
    bad := ""
    for action, handler in MEDIA_HANDLERS {
        slot := "media" action
        key := ""
        try key := Trim(IniRead(CONFIG_FILE, "Media", action "Hotkey", ""))
        if (key != "" && (MediaIsMediaKey(key) || MediaKeyClash(key)
                          || !IsHotkeyAvailable(slot, key, handler) || !BindHotkey(slot, key, handler, false)))
            bad .= (bad = "" ? "" : ", ") "'" key "'"
    }
    if (bad != "")
        ShowTip("Media hotkey " bad " can't be used (invalid or taken). Change it in Settings.ini, section [Media], then use Reload settings in the tray menu.", 5000)
    return bad = ""
}

; ============================================================================
;  Actions
; ============================================================================
; {Blind}: keys held for the hotkey (e.g. Ctrl+Alt) stay as they are. Without it AutoHotkey would
; release and press them again around the media key, and those key events would reach the game.
MediaPlayPause(*) => Send("{Blind}{Media_Play_Pause}")
MediaNext(*) => Send("{Blind}{Media_Next}")
MediaPrev(*) => Send("{Blind}{Media_Prev}")
MediaVolUp(*) => MediaChangeVolume(MEDIA_STEP)
MediaVolDown(*) => MediaChangeVolume(-MEDIA_STEP)

MediaMute(*) {
    global mediaTargetExe
    sessions := MediaSessions()
    exe := MediaTarget(sessions)
    if (exe = "")
        return ShowTip("No app is playing sound right now", 1500)
    mediaTargetExe := exe
    st := MediaAppState(sessions, exe)
    MediaApplyApp(sessions, exe, "", !st.muted)
    MediaVolumeTip(exe, st.pct, !st.muted)
}

; Changes the volume of the playing app by delta percent. Turning it up also unmutes it.
MediaChangeVolume(delta) {
    global mediaTargetExe
    sessions := MediaSessions()
    exe := MediaTarget(sessions)
    if (exe = "")
        return ShowTip("No app is playing sound right now", 1500)
    mediaTargetExe := exe
    st := MediaAppState(sessions, exe)
    pct := Min(100, Max(0, st.pct + delta))
    MediaApplyApp(sessions, exe, pct, delta > 0 ? false : "")
    MediaVolumeTip(exe, pct, delta > 0 ? false : st.muted)
}

; A short tooltip shows the new volume, e.g. "Spotify 45 %" (from the timer strip or a hotkey).
MediaVolumeTip(exe, pct, muted) {
    SetTimer(ShowButtonTip, 0)                    ; the button's hover tip would sit right next to it
    ToolTip(, , , 2)
    ShowTip(MediaAppName(exe) " " (muted ? "muted" : pct " %"), 1000)
}

; ============================================================================
;  App volume (Windows Core Audio: one audio session per app, like the volume mixer)
; ============================================================================
; Every audio session on the default output device, except this program and the game:
; [{exe, vol (ISimpleAudioVolume), sound (true while it is making sound)}]
MediaSessions() {
    list := []
    try {
        pDev := 0, pMgr := 0, pEnum := 0, count := 0
        enum := ComObject("{BCDE0395-E52F-467C-8E3D-C4579291692E}", "{A95664D2-9614-4F35-A746-DE8DB63617E6}")
        ComCall(4, enum, "Int", 0, "Int", 1, "Ptr*", &pDev)          ; GetDefaultAudioEndpoint(eRender, eMultimedia)
        dev := ComValue(13, pDev)
        ComCall(3, dev, "Ptr", MediaGuid("{77AA99A0-1BD6-484F-8BC7-2C654C9A9B6F}"), "UInt", 0x17, "Ptr", 0, "Ptr*", &pMgr)
        mgr := ComValue(13, pMgr)                                      ; IAudioSessionManager2
        ComCall(5, mgr, "Ptr*", &pEnum)                                ; GetSessionEnumerator
        sessions := ComValue(13, pEnum)
        ComCall(3, sessions, "Int*", &count)
        own := DllCall("GetCurrentProcessId", "UInt")
        Loop count {
            try {
                pCtl := 0, pid := 0, state := 0, peak := 0.0
                ComCall(4, sessions, "Int", A_Index - 1, "Ptr*", &pCtl)
                ctl := ComValue(13, pCtl)                              ; IAudioSessionControl
                ctl2 := ComObjQuery(ctl, "{BFB7FF88-7239-4FC9-8FA2-07C950BE9C6D}")
                ComCall(14, ctl2, "UInt*", &pid)                       ; GetProcessId
                if (pid = 0 || pid = own)                              ; 0 = Windows system sounds
                    continue
                exe := StrLower(ProcessGetName(pid))
                if InStr("," MEDIA_SKIP ",", "," exe ",")
                    continue
                ComCall(3, ctl, "Int*", &state)                        ; GetState: 1 = active
                try {
                    meter := ComObjQuery(ctl, "{C02216F6-8C67-4B5B-9D00-D008E73E0064}")
                    ComCall(3, meter, "Float*", &peak)                 ; IAudioMeterInformation.GetPeakValue
                }
                vol := ComObjQuery(ctl, "{87CE5498-68D6-44E5-9215-6DA47EF883D8}")   ; ISimpleAudioVolume
                list.Push({exe: exe, vol: vol, sound: (state = 1 && peak > 0.0001)})
            }
        }
    }
    return list
}

MediaGuid(str) {
    buf := Buffer(16)
    DllCall("ole32\CLSIDFromString", "Str", str, "Ptr", buf, "HRESULT")
    return buf
}

; Which app the volume buttons change: a player making sound, then any app making sound,
; then the app changed last time, then Spotify. "" if none of them has an audio session.
MediaTarget(sessions) {
    best := "", bestScore := 0
    for x in sessions {
        if x.sound
            score := InStr("," MEDIA_PLAYERS ",", "," x.exe ",") ? 4 : 3
        else
            score := (x.exe = mediaTargetExe) ? 2 : (x.exe = "spotify.exe") ? 1 : 0
        if (score > bestScore)
            best := x.exe, bestScore := score
    }
    return best
}

; {pct, muted} of an app, or "" if it has no session. A browser can have old idle sessions,
; so a session that is making sound is preferred.
MediaAppState(sessions, exe) {
    pick := ""
    for x in sessions {
        if (x.exe = exe && (!IsObject(pick) || x.sound)) {
            pick := x
            if x.sound
                break
        }
    }
    if IsObject(pick) {
        x := pick
        v := 0.0, m := 0
        try ComCall(4, x.vol, "Float*", &v)                            ; GetMasterVolume
        try ComCall(6, x.vol, "Int*", &m)                              ; GetMute
        return {pct: Round(v * 100), muted: (m != 0)}
    }
    return ""
}

; Sets the volume (0..100) and/or mute of every session of an app ("" = leave as it is).
; A browser can have several sessions; they all change together.
MediaApplyApp(sessions, exe, newPct := "", mute := "") {
    for x in sessions {
        if (x.exe != exe)
            continue
        if (newPct != "")
            try ComCall(3, x.vol, "Float", newPct / 100, "Ptr", 0)     ; SetMasterVolume
        if (mute != "")
            try ComCall(5, x.vol, "Int", mute ? 1 : 0, "Ptr", 0)       ; SetMute
    }
}

MediaAppName(exe) => MEDIA_NAMES.Has(exe) ? MEDIA_NAMES[exe] : StrTitle(RegExReplace(exe, "i)\.exe$"))

; A small row of buttons for the timer windows, x 20..340 like everything on the cards:
; the track buttons as icons (play / pause a little wider, as the main one), a wider gap,
; then the volume buttons as "Vol −" / "Vol +". 6 px between buttons, 16 px between the groups.
; Play / pause stays a grey pill: the timer's own blue button sits right above the strip.
AddMediaStrip(g, y) {
    MediaButton(g, 20, y, 56, Chr(0xE892), MediaPrev, "Previous track")
    MediaButton(g, 82, y, 74, Chr(0xE768) " " Chr(0xE769), MediaPlayPause, "Play / pause")
    MediaButton(g, 162, y, 56, Chr(0xE893), MediaNext, "Next track")
    MediaButton(g, 234, y, 50, "Vol " Chr(0x2212), MediaVolDown, "Volume down (the playing app)", "s9 w600", UI_FONT)
    MediaButton(g, 290, y, 50, "Vol +", MediaVolUp, "Volume up (the playing app)", "s9 w600", UI_FONT)
}

; One button of the strip: the same flat pill as every button (an icon by default), with a hover tip.
MediaButton(g, x, y, w, text, onClick, tip, font := "s10 norm", face := MEDIA_ICON_FONT) {
    SetButtonTip(AddButton(g, x, y, w, 28, text, onClick, font, "", face), tip)
}

; Is the key one the Egg Timer or the grid uses? Those are only registered when their window or
; overlay opens, so the general "taken" check can't see them yet when the media keys are set.
MediaKeyClash(key) {
    id := HotkeyId(key)
    for other in [eggResetKey, eggOneMinKey, gridToggleKey]
        if (other != "" && HotkeyId(other) = id)
            return true
    return false
}

; The keyboard's own media keys can't be hotkeys here: sending the key from its own hotkey would loop.
MediaIsMediaKey(key) => RegExMatch(key, "i)(Media_|Volume_|Launch_Media)") ? true : false
