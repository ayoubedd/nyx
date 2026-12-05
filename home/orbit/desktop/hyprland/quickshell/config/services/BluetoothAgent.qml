pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Bluetooth

// Runs the bt-agent user unit (NoInputNoOutput, see quickshell/default.nix)
// only while pairing can happen: scanning, visible to other devices, a
// device mid-pairing, or a pair() requested from the panel (held 2 min).
// With no agent registered BlueZ rejects pairing, so nothing in range can
// "Just Works"-pair the rest of the time. Stopped 10 s after it's no longer
// needed, so a pairing that just finished isn't cut off.
Singleton {
    id: root

    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property bool pairing: (adapter?.devices.values ?? []).some(d => d.pairing)
    property bool held: false

    readonly property bool wanted: (adapter?.enabled ?? false) && ((adapter?.discovering ?? false) || (adapter?.discoverable ?? false) || pairing || held)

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
        interval: 120000
        onTriggered: root.held = false
    }

    Timer {
        id: stopTimer
        interval: 10000
        onTriggered: if (!root.wanted) {
            root.running = false;
            Quickshell.execDetached(["systemctl", "--user", "stop", "bt-agent.service"]);
        }
    }
}
