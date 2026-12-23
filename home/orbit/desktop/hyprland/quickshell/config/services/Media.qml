pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

// The "current" MPRIS player for the bar: whatever is playing, else a paused
// one. The bar controls show while playing and linger for a minute after a
// pause, so a long-paused browser tab doesn't keep them around forever.
Singleton {
    id: root

    readonly property var players: Mpris.players.values
    readonly property var player: players.find(p => p.isPlaying) ?? players.find(p => p.playbackState === MprisPlaybackState.Paused) ?? null
    readonly property bool playing: player?.isPlaying ?? false

    // Cover art to load for a player's mpris:artUrl, or "" for none. The
    // player picks the URL, so only two kinds pass: a local file, and https
    // to a host given by name (no IP address, no localhost), so a player
    // can't make the shell send requests into the LAN or to loopback.
    function artUrl(url) {
        const u = String(url ?? "");
        if (/^file:\/\/\//i.test(u))
            return u;
        const m = /^https:\/\/([a-z0-9.-]+)(?::\d+)?(?:[\/?#]|$)/i.exec(u);
        if (!m)
            return "";
        const host = m[1].toLowerCase();
        if (host === "localhost" || host.endsWith(".localhost") || host.endsWith(".local") || !/[a-z]/.test(host.split(".").pop()))
            return "";
        return u;
    }

    property bool lingering: false
    readonly property bool show: !!player && (playing || lingering)

    onPlayingChanged: {
        if (playing) {
            linger.stop();
            lingering = true;
        } else {
            linger.restart();
        }
    }

    Timer {
        id: linger
        interval: 60000
        onTriggered: root.lingering = false
    }
}
