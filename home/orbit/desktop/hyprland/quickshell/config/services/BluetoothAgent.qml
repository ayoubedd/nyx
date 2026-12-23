pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth

// Runs the bt-agent user unit (NoInputNoOutput, see quickshell/default.nix)
// only for a pair() requested from the panel: from acquire() until that
// pairing ends (release()), or 60 s at most. With no agent registered BlueZ
// rejects pairing, so nothing in range can "Just Works"-pair the rest of
// the time. A scan, "visible to other devices", or a pairing that another
// device starts do not start the agent: bt-agent accepts every request
// while it runs, so its window is kept to the pairing the owner asked for.
Singleton {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    property bool held: false

    readonly property bool wanted: (adapter?.enabled ?? false) && held

    // Last state requested from systemd (not whether bt-agent has registered).
    property bool running: false

    // Called before pairing. Returns true if the agent was already up, false
    // if it was just started: then pair after a short delay so it can
    // register with BlueZ first.
    function acquire() {
        held = true;
        holdTimer.restart();
        const wasRunning = running;
        sync();
        return wasRunning;
    }

    // Called when the requested pairing succeeded or failed.
    function release() {
        holdTimer.stop();
        held = false;
    }

    function sync() {
        if (wanted) {
            stopTimer.stop();
            if (!running) {
                running = true;
                Quickshell.execDetached(["systemctl", "--user", "start", "bt-agent.service"]);
            }
        } else if (running) {
            stopTimer.restart();
        }
    }

    onWantedChanged: sync()

    // Not wanted at startup: stop one left running (e.g. by a shell restart).
    Component.onCompleted: {
        if (wanted)
            sync();
        else
            Quickshell.execDetached(["systemctl", "--user", "stop", "bt-agent.service"]);
    }

    Timer {
        id: holdTimer
        interval: 60000
        onTriggered: root.held = false
    }

    // Short delay, so a pairing that just finished isn't cut off.
    Timer {
        id: stopTimer
        interval: 2000
        onTriggered: if (!root.wanted) {
            root.running = false;
            Quickshell.execDetached(["systemctl", "--user", "stop", "bt-agent.service"]);
        }
    }
}
