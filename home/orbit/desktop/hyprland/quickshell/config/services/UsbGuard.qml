pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// USBGuard front end (hosts/x1/security.nix): devices USBGuard blocked,
// for the prompt in dialogs/UsbPrompt.qml.
//
// `usbguard watch` streams daemon events; on any event the blocked list is
// re-read (`usbguard list-devices --blocked`). The user's IPC access comes
// from services.usbguard.IPCAllowedUsers.
//
// pending: [{ id, vid, pid, name, vendor, serial, port, interfaces[],
//             kinds[], canType, suspicious }]
Singleton {
    id: root

    property var blocked: []
    property var dismissed: [] // device ids kept blocked this session
    readonly property var pending: blocked.filter(d => !dismissed.includes(d.id))
    property bool available: false // daemon reachable

    // ---- actions ---------------------------------------------------------

    // Allows device number $1 only if the daemon still lists that number as
    // blocked with the same vendor:product ($2) and port ($3): the number on
    // a card can be stale (daemon restart, replug). $4 is "-p" or "".
    readonly property string allowScript: `
        line=$(usbguard list-devices --blocked | grep -E "^$1: [a-z]+ id $2 ") || exit 3
        case $line in *" via-port \\"$3\\" "*) ;; *) exit 3 ;; esac
        exec usbguard allow-device $4 "$1"`

    function allow(dev, flag) {
        if (!/^\d+$/.test(dev.id) || !/^[0-9a-f]{4}$/.test(dev.vid) || !/^[0-9a-f]{4}$/.test(dev.pid) || !/^[a-z0-9.-]+$/i.test(dev.port))
            return;
        run(["sh", "-c", allowScript, "sh", dev.id, `${dev.vid}:${dev.pid}`, dev.port, flag]);
    }

    function allowOnce(dev) {
        allow(dev, "");
    }

    // Appends a rule for this exact device (with its hash) to the rules file.
    function allowAlways(dev) {
        allow(dev, "-p");
    }

    // Leave it blocked (and stop asking until it is plugged in again).
    function keepBlocked(dev) {
        dismissed = [...dismissed, dev.id];
    }

    // Actions run one at a time, in order: a busy Process ignores a new
    // command, so a quick second Allow (another device) would be lost.
    property var actionQueue: []

    function run(cmd) {
        actionQueue = [...actionQueue, cmd];
        nextAction();
    }

    function nextAction() {
        if (actionProc.running || actionQueue.length === 0)
            return;
        actionProc.command = actionQueue[0];
        actionQueue = actionQueue.slice(1);
        actionProc.running = true;
    }

    function refresh() {
        if (lister.running)
            again = true;
        else
            lister.running = true;
    }
    property bool again: false

    // ---- parsing ---------------------------------------------------------

    // USB interface classes (bInterfaceClass) -> what the device can do.
    readonly property var classNames: ({
            "01": "Audio",
            "02": "Network/modem",
            "03": "Input",
            "05": "Physical",
            "06": "Camera/photos",
            "07": "Printer",
            "08": "Storage",
            "09": "Hub",
            "0a": "Network/modem",
            "0b": "Smart card",
            "0d": "Security",
            "0e": "Video",
            "0f": "Health",
            "10": "Audio/video",
            "11": "Billboard",
            "e0": "Wireless",
            "ef": "Misc",
            "fe": "Firmware update",
            "ff": "Vendor specific"
        })

    function kinds(interfaces) {
        const out = [];
        const add = k => {
            if (!out.includes(k))
                out.push(k);
        };
        for (const i of interfaces) {
            const [cls, sub, proto] = i.split(":");
            if (cls === "03" && proto === "01")
                add("Keyboard");
            else if (cls === "03" && proto === "02")
                add("Mouse");
            else if (cls === "03")
                add("Input");
            else if (cls === "e0" && sub === "01" && proto === "01")
                add("Bluetooth");
            else
                add(classNames[cls] ?? `Class ${cls}`);
        }
        return out;
    }

    // The attributes of a usbguard rule, read in order from the start:
    // `serial "" name "..." via-port "3-1" with-interface { 03:01:01 }`
    // -> { serial: "", name: "...", "with-interface": " 03:01:01 " }.
    // Each value is a quoted string, a { set } or a bare word, so text
    // inside a quoted string (a name or serial that the device chose) is
    // never read as another attribute. The first value of a key is kept.
    function attrs(text) {
        const out = {};
        const re = /\s*([a-z-]+)\s+(?:"((?:[^"\\]|\\.)*)"|\{([^}]*)\}|([^\s"{}]+))/iy;
        let m;
        while ((m = re.exec(text)) !== null) {
            if (!(m[1] in out))
                out[m[1]] = m[2] ?? m[3] ?? m[4];
        }
        return out;
    }

    // `id 1050:0407 serial "" name "..." hash "..." via-port "3-1"
    //  with-interface { 03:01:01 03:00:00 } with-connect-type "hotplug"`
    function parse(text) {
        const out = [];
        for (const raw of text.split("\n")) {
            const tab = raw.indexOf("\t");
            if (tab < 0)
                continue;
            const vendor = raw.slice(0, tab).trim();
            const line = raw.slice(tab + 1);
            const m = line.match(/^(\d+):\s+\w+\s+id\s+([0-9a-f]{4}):([0-9a-f]{4})\b/i);
            if (!m)
                continue;
            const a = attrs(line.slice(m[0].length));
            const str = key => (a[key] ?? "").replace(/\\(.)/g, "$1");
            const interfaces = (a["with-interface"] ?? "").trim().split(/\s+/).filter(s => /^[0-9a-f*]{2}:[0-9a-f*]{2}:[0-9a-f*]{2}$/i.test(s)).map(s => s.toLowerCase());
            const k = kinds(interfaces);
            // Any HID interface can send keystrokes: the kernel takes the
            // keys from the report descriptor, whatever protocol (keyboard,
            // mouse, none) the interface declares.
            const canType = interfaces.some(i => i.startsWith("03:"));
            // HID that is also storage / network / vendor-specific is the
            // classic BadUSB disguise (a "flash drive" that types).
            const suspicious = canType && k.some(x => ["Storage", "Network/modem", "Vendor specific", "Wireless"].includes(x));
            out.push({
                id: m[1],
                vid: m[2].toLowerCase(),
                pid: m[3].toLowerCase(),
                name: str("name"),
                serial: str("serial"),
                port: str("via-port"),
                connectType: str("with-connect-type"),
                vendor: vendor,
                interfaces: interfaces,
                kinds: k,
                canType: canType,
                suspicious: suspicious
            });
        }
        return out;
    }

    // ---- processes -------------------------------------------------------

    // Blocked devices, each prefixed with its manufacturer string from sysfs
    // (readable while the device is blocked): "<vendor>\t<usbguard line>".
    Process {
        id: lister
        command: ["bash", "-c", `
            out=$(usbguard list-devices --blocked) || exit 2
            [ -n "$out" ] || exit 0
            while IFS= read -r line; do
                if [[ $line =~ \\ id\\ ([0-9a-f]{4}):([0-9a-f]{4}) ]]; then
                    vid=\${BASH_REMATCH[1]} pid=\${BASH_REMATCH[2]}
                else
                    continue
                fi
                vendor=""
                for d in /sys/bus/usb/devices/*; do
                    [ -r "$d/idVendor" ] || continue
                    [ "$(<"$d/idVendor")" = "$vid" ] && [ "$(<"$d/idProduct")" = "$pid" ] || continue
                    [ "$(<"$d/authorized")" = 0 ] || continue
                    # The device chose this string: without its control
                    # characters it cannot add a tab or a line to the output.
                    vendor=$(cat "$d/manufacturer" 2>/dev/null | tr -d '[:cntrl:]')
                    break
                done
                printf '%s\\t%s\\n' "$vendor" "$line"
            done <<<"$out"`]
        stdout: StdioCollector {
            onStreamFinished: root.blocked = root.parse(text)
        }
        onExited: code => {
            root.available = code === 0;
            if (root.again) {
                root.again = false;
                running = true;
            }
        }
    }

    // Any daemon event (insert, remove, policy change) -> re-read.
    Process {
        id: watcher
        running: true
        command: ["usbguard", "watch"]
        stdout: SplitParser {
            onRead: debounce.restart()
        }
        // Daemon down / restarted: it numbers the devices again, so the
        // numbers of the cards on screen may now name other devices.
        onExited: {
            root.blocked = [];
            root.dismissed = [];
            retry.restart();
        }
    }

    Timer {
        id: debounce
        interval: 200
        onTriggered: root.refresh()
    }

    Timer {
        id: retry
        interval: 30000
        onTriggered: {
            watcher.running = true;
            root.refresh();
        }
    }

    Process {
        id: actionProc
        onExited: {
            root.refresh();
            root.nextAction();
        }
    }

    Component.onCompleted: refresh()

    // qs -c nyx ipc call usbguard list   -> what the prompt sees
    IpcHandler {
        target: "usbguard"

        function list(): string {
            return JSON.stringify(root.pending, null, 1);
        }
    }
}
