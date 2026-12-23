pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Proton VPN: WireGuard profiles in NetworkManager, declared by the NixOS
// module profiles/nixos/apps/protonvpn.nix, which also writes the server
// list (/etc/protonvpn/servers.json) and the kill switch units.
//
// One server is up at a time: connecting to another takes the current one
// down first. The exit IP / country / ISP is looked up after a connect or
// disconnect, and cached per server for a day (see locationCache).
//
// After connecting it checks that traffic really flows (free servers can
// be up and pass nothing) and, if not, moves to the next-fastest server in
// the same country. Drops and failed resumes reconnect on their own.
//
//   qs -c nyx ipc call vpn toggle          (last used server)
//   qs -c nyx ipc call vpn connect ch1
//   qs -c nyx ipc call vpn connectCountry jp   (fastest working there)
//   qs -c nyx ipc call vpn connectFastest
//   qs -c nyx ipc call vpn ping            (then: latency, health)
//   qs -c nyx ipc call vpn disconnect
//   qs -c nyx ipc call vpn killSwitch true|false
Singleton {
    id: root

    // ---- servers ----
    // [{ name, id, iface, country, city, label, endpoint }]
    readonly property var servers: config.servers ?? []
    readonly property string killSwitchUnit: config.killSwitchUnit ?? "protonvpn-killswitch.service"
    readonly property bool installed: serversFile.loaded
    property var config: ({})

    function server(name) {
        return servers.find(s => s.name === name) ?? null;
    }

    // Servers by country, countries A-Z by name, servers by city then
    // label (numbers in order: CH#2 before CH#10).
    // [{ country, name, servers: [...] }]
    readonly property var countryGroups: {
        const byCc = {};
        for (const s of servers) {
            if (!byCc[s.country])
                byCc[s.country] = [];
            byCc[s.country].push(s);
        }
        const natural = (a, b) => a.localeCompare(b, undefined, {
                numeric: true
            });
        return Object.keys(byCc).map(cc => ({
                    country: cc,
                    name: countryName(cc),
                    servers: byCc[cc].sort((a, b) => natural(a.city || "", b.city || "") || natural(a.label || a.name, b.label || b.name))
                })).sort((a, b) => a.name.localeCompare(b.name));
    }

    // Best server in a country ("" = anywhere), skipping `exclude`d names
    // and servers that recently connected without passing traffic. Lowest
    // ping first; ones that don't answer ping last. Without ping data: the
    // last one used there, else a random one.
    function pickServer(cc, exclude) {
        const skip = exclude ?? [];
        const pool = servers.filter(s => (!cc || s.country === cc) && !skip.includes(s.name) && !isDead(s.name));
        if (!pool.length)
            return null;
        const ms = s => {
            const l = latency[s.name];
            return l && l.ms >= 0 ? l.ms : Infinity;
        };
        const measured = pool.filter(s => ms(s) < Infinity);
        if (measured.length)
            return measured.sort((a, b) => ms(a) - ms(b))[0];
        const last = pool.find(s => s.name === lastByCountry[cc]);
        return last ?? pool[Math.floor(Math.random() * pool.length)];
    }

    // The fastest server in a country ("" = anywhere). Pings first when the
    // numbers are missing or old, then connects.
    property string fastestPending: "" // country waiting for pings ("*" = any)
    function connectFastest(cc) {
        if (latencyFresh()) {
            const s = pickServer(cc);
            if (s)
                connect(s.name);
            else
                Notifier.send("Proton VPN", "No working server", cc ? `Every server in ${countryName(cc)} failed recently.` : "Every server failed recently.", {
                    icon: "network-vpn-disconnected"
                });
        } else {
            fastestPending = cc || "*";
            measureLatency(true);
        }
    }

    function connectCountry(cc) {
        connectFastest(cc);
    }

    FileView {
        id: serversFile
        property bool loaded: false
        path: "/etc/protonvpn/servers.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                root.config = JSON.parse(text());
                loaded = true;
            } catch (e) {
                root.config = {};
            }
        }
        onLoadFailed: loaded = false
    }

    // ---- connection ----
    // From NetworkManager: the active proton-* connection, if any.
    property string activeName: "" // server name
    property string nmState: "" // activating | activated | deactivating | ""
    // Set by connect() until NetworkManager reports on it.
    property string pending: ""
    property bool userDisconnect: false

    readonly property var current: server(activeName)
    // disconnected | connecting | connected | disconnecting
    readonly property string status: pending !== "" || nmState === "activating" ? "connecting" : nmState === "activated" ? "connected" : nmState === "deactivating" ? "disconnecting" : "disconnected"
    readonly property bool connected: status === "connected"
    readonly property bool busy: status === "connecting" || status === "disconnecting"
    // The server shown while connecting (before NM lists it) or connected.
    readonly property var target: server(pending) ?? current
    property string error: ""
    property real connectedAt: 0

    // ---- last used (saved) ----
    property string lastServer: ""
    property var lastByCountry: ({}) // country code -> server name
    // Settings (VPN page).
    property bool autoReconnect: true // after a drop / failed resume
    property bool autoFailover: true // next server when one passes no traffic
    readonly property string stateFile: `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/nyx/protonvpn.json`
    property bool restored: false

    function save() {
        if (restored)
            store.setText(JSON.stringify({
                lastServer: lastServer,
                lastByCountry: lastByCountry,
                locationCache: locationCache,
                serverHealth: serverHealth,
                autoReconnect: autoReconnect,
                autoFailover: autoFailover
            }));
    }

    FileView {
        id: store
        path: root.stateFile
        printErrors: false
        atomicWrites: true
        onLoaded: {
            try {
                const j = JSON.parse(text());
                root.lastServer = j.lastServer ?? "";
                root.lastByCountry = j.lastByCountry ?? {};
                root.locationCache = j.locationCache ?? {};
                root.serverHealth = j.serverHealth ?? {};
                root.autoReconnect = j.autoReconnect ?? true;
                root.autoFailover = j.autoFailover ?? true;
            } catch (e) {}
            root.restored = true;
            // Connected before the cache was read (shell start): use it now.
            if (root.connected && !root.location && root.locationCache[root.activeName])
                root.locateForStatus();
        }
        onLoadFailed: {
            Quickshell.execDetached(["mkdir", "-p", root.stateFile.replace(/\/[^/]*$/, "")]);
            root.restored = true;
        }
    }

    // ---- actions ----
    // `auto`: started by failover / reconnect, which keep their own state;
    // a connect you ask for starts both afresh.
    function connect(name, auto) {
        const s = server(name);
        if (!s || (connected && activeName === name && !auto))
            return;
        if (!auto) {
            failoverTried = [];
            stopReconnect();
        }
        health = "";
        error = "";
        location = null; // not the old exit while switching
        pending = name;
        lastServer = name;
        lastByCountry = Object.assign({}, lastByCountry, {
            [s.country]: name
        });
        save();
        // Every other proton-* connection down first, then this one up.
        connector.command = ["sh", "-c", `
            target=$1
            nmcli -t -f TYPE,NAME connection show --active | sed -n 's/^wireguard:\\(proton-[a-z0-9]*\\)$/\\1/p' | while read -r c; do
                [ "$c" = "$target" ] || nmcli connection down id "$c" >/dev/null
            done
            nmcli --wait 25 connection up id "$target" 2>&1 >/dev/null
        `, "sh", s.id];
        connector.running = true;
    }

    function disconnect() {
        stopReconnect();
        failoverTried = [];
        health = "";
        if (!activeName && !pending)
            return;
        userDisconnect = true;
        pending = "";
        pendingGuard.stop();
        Quickshell.execDetached(["sh", "-c", "nmcli -t -f TYPE,NAME connection show --active | sed -n 's/^wireguard:\\(proton-[a-z0-9]*\\)$/\\1/p' | while read -r c; do nmcli connection down id \"$c\"; done"]);
    }

    // On: the last used server (or the first one).
    function toggle() {
        if (connected || busy || reconnecting)
            disconnect();
        else if (servers.length)
            connect(server(lastServer) ? lastServer : servers[0].name);
        else
            Notifs.openCenterAt("vpn");
    }

    Process {
        id: connector
        stdout: StdioCollector {
            id: connectorOut
        }
        onExited: code => {
            // Up: `pending` stays until NetworkManager lists the new server
            // as activated (reader below), so the status can't read
            // "connected" on the old one in between.
            if (code === 0) {
                pendingGuard.restart();
                root.check();
                return;
            }
            root.pending = "";
            const msg = connectorOut.text.trim().split("\n").pop() || `nmcli exited with ${code}`;
            root.error = msg.replace(/^Error: /, "");
            // Reconnecting: try again later (e.g. no network yet after
            // resume); it notifies itself when it gives up.
            if (root.reconnecting)
                root.scheduleReconnect();
            else
                Notifier.send("Proton VPN", "Couldn't connect", root.error, {
                    icon: "network-vpn-disconnected"
                });
            root.check();
        }
    }

    // ---- NetworkManager state ----
    // The active Proton tunnel in `nmcli -t -f NAME,TYPE,STATE`: { name, state }.
    // Only a WireGuard connection named proton-<a configured server>. Any
    // network can pick its own name: a Wi-Fi called "proton-x" gets a
    // connection of that name, and must not count as the VPN (or be taken
    // down by disconnect()). nmcli -t writes ":" inside a value as "\\:".
    function activeFrom(text) {
        for (const l of text.split("\n")) {
            const m = /^proton-([a-z0-9]+):wireguard:([a-z]+)$/.exec(l);
            if (m && server(m[1]))
                return {
                    name: m[1],
                    state: m[2]
                };
        }
        return {
            name: "",
            state: ""
        };
    }

    function check() {
        if (reader.running)
            again = true;
        else
            reader.running = true;
    }
    property bool again: false

    Process {
        id: reader
        command: ["nmcli", "-t", "-f", "NAME,TYPE,STATE", "connection", "show", "--active"]
        stdout: StdioCollector {
            onStreamFinished: {
                const active = root.activeFrom(text);
                root.activeName = active.name;
                root.nmState = active.state;
                if (root.pending && root.activeName === root.pending && root.nmState === "activated" && !connector.running) {
                    pendingGuard.stop();
                    root.pending = "";
                }
            }
        }
        onExited: if (root.again) {
            root.again = false;
            running = true;
        }
    }

    // nmcli said it's up but NetworkManager never listed it: stop waiting.
    Timer {
        id: pendingGuard
        interval: 10000
        onTriggered: {
            root.pending = "";
            root.check();
        }
    }

    // Switched server without passing through "disconnected" (failover, or
    // nmcli outside the shell): a new connection all the same.
    onActiveNameChanged: if (activeName && status === "connected" && activeName !== lastActive)
        onConnected()

    Process {
        id: monitor
        running: true
        command: ["nmcli", "monitor"]
        stdout: SplitParser {
            onRead: _ => debounce.restart()
        }
        onExited: retry.restart()
    }

    Timer {
        id: debounce
        interval: 400
        onTriggered: root.check()
    }

    Timer {
        id: retry
        interval: 5000
        onTriggered: monitor.running = true
    }

    property string lastStatus: "disconnected"
    property string lastActive: "" // the server of the last connection
    onStatusChanged: {
        if (status === "connected") {
            onConnected();
        } else if (status === "disconnected") {
            // Dropped without being asked to (tunnel / NM gone, sleep…).
            if (lastStatus === "connected" && !userDisconnect) {
                if (autoReconnect && lastActive) {
                    reconnecting = lastActive;
                    reconnectTries = 0;
                    Notifier.send("Proton VPN", "VPN dropped", `Reconnecting to ${label(server(lastActive))}…`, {
                        icon: "network-vpn-acquiring"
                    });
                    scheduleReconnect();
                } else {
                    notifyUnprotected("VPN disconnected");
                }
            }
            userDisconnect = false;
            connectedAt = 0;
            health = "";
        }
        if (status === "disconnected")
            locateForStatus();
        lastStatus = status;
    }

    function onConnected() {
        connectedAt = Date.now();
        userDisconnect = false;
        lastActive = activeName;
        locateForStatus();
        // Up isn't working: see that traffic flows (health below).
        checkHealth(1000);
    }

    function notifyUnprotected(summary) {
        Notifier.send("Proton VPN", summary, killSwitch ? "Traffic is blocked by the kill switch until you reconnect." : "Traffic is no longer protected.", {
            icon: "network-vpn-disconnected",
            urgency: killSwitch ? "normal" : "critical"
        });
    }

    // "CA-FREE#10 (Canada)"
    function label(s) {
        return s ? `${s.label || s.name} (${place(s)})` : "";
    }

    // ---- health: is traffic actually flowing? ----
    // A tunnel can be "activated" and pass nothing (an overloaded free
    // server: handshakes, but no data). Checked after every connect, on
    // resume, and when the tunnel looks stalled (sending, nothing coming
    // back). Six tries over ~15 s to reach 1.1.1.1 by IP (no DNS
    // involved); any HTTP answer counts.
    property string health: "" // "" | checking | ok | dead
    property string healthFor: ""
    // name -> { dead, at }: a dead server is skipped by failover and
    // "Fastest" for 30 minutes.
    property var serverHealth: ({})
    readonly property int deadFor: 30 * 60 * 1000

    function isDead(name) {
        const h = serverHealth[name];
        return !!h && h.dead && Date.now() - h.at < deadFor;
    }

    function markHealth(name, dead) {
        serverHealth = Object.assign({}, serverHealth, {
            [name]: {
                dead: dead,
                at: Date.now()
            }
        });
        save();
    }

    function checkHealth(delay) {
        if (healthProc.running && healthFor === exitKey())
            return; // already on it
        health = "checking";
        healthDelay.interval = Math.max(delay ?? 0, 1);
        healthDelay.restart();
    }

    Timer {
        id: healthDelay
        onTriggered: {
            if (root.exitKey() === "") {
                root.health = "";
                return;
            }
            // A check for the previous server is still finishing.
            if (healthProc.running) {
                interval = 500;
                restart();
                return;
            }
            root.health = "checking";
            root.healthFor = root.exitKey();
            healthProc.running = true;
        }
    }

    Process {
        id: healthProc
        command: ["sh", "-c", "for i in 1 2 3 4 5 6; do curl -s -o /dev/null --max-time 2 https://1.1.1.1/cdn-cgi/trace && exit 0; sleep 1; done; exit 1"]
        onExited: code => {
            // Switched / disconnected meanwhile: the new state has its own.
            if (root.exitKey() !== root.healthFor) {
                if (root.health === "checking" && !healthDelay.running)
                    root.health = "";
                return;
            }
            const name = root.healthFor;
            if (code === 0) {
                root.health = "ok";
                root.markHealth(name, false);
                root.stopReconnect();
                root.failoverTried = [];
                if (!root.location && !root.locating)
                    root.forceLocation();
            } else {
                root.health = "dead";
                root.markHealth(name, true);
                root.onDead(name);
            }
        }
    }

    // Servers failover already went through since you last picked one.
    property var failoverTried: []

    function onDead(name) {
        const s = server(name);
        if (!autoFailover) {
            Notifier.send("Proton VPN", "VPN not passing traffic", `${label(s)} is connected, but nothing gets through. Try another server.`, {
                icon: "network-vpn-disconnected",
                urgency: "critical"
            });
            return;
        }
        // Failover owns it from here (a reconnect would retry this server).
        stopReconnect();
        failoverTried = [...failoverTried, name];
        // Pick by ping: measure first (~2 s) when the numbers are old.
        if (!latencyFresh()) {
            failoverPending = name;
            measureLatency(true);
            return;
        }
        failoverTo(s);
    }

    property string failoverPending: "" // dead server waiting for pings

    function failoverTo(s) {
        const name = s?.name ?? "";
        const next = pickServer(s?.country ?? "", failoverTried);
        if (next) {
            Notifier.send("Proton VPN", "Switching server", `${s?.label || name} isn't passing traffic. Trying ${next.label || next.name}…`, {
                icon: "network-vpn-acquiring",
                urgency: "low"
            });
            connect(next.name, true);
        } else {
            failoverTried = [];
            disconnect();
            notifyUnprotected(`No working server in ${countryName(s?.country)}`);
        }
    }

    // Stalled: every minute, while connected, compare the tunnel's byte
    // counters. Sending (more than WireGuard's keepalives) with nothing
    // received means it died after connecting: check it.
    property real lastRx: -1
    property real lastTx: -1
    Timer {
        running: root.connected && root.health !== "checking"
        interval: 60000
        repeat: true
        onRunningChanged: root.lastRx = root.lastTx = -1
        onTriggered: if (root.current && !counters.running) {
            counters.command = ["cat", `/sys/class/net/${root.current.iface}/statistics/rx_bytes`, `/sys/class/net/${root.current.iface}/statistics/tx_bytes`];
            counters.running = true;
        }
    }

    Process {
        id: counters
        stdout: StdioCollector {
            onStreamFinished: {
                const [rx, tx] = text.trim().split("\n").map(Number);
                if (root.lastRx >= 0 && rx === root.lastRx && tx - root.lastTx > 2000)
                    root.checkHealth(0);
                root.lastRx = rx;
                root.lastTx = tx;
            }
        }
    }

    // Resume: a 5 s ticker that suddenly sees a long gap slept. The tunnel
    // usually survives sleep but may not pass traffic on the new network,
    // so check it once the network is back.
    property real lastTick: Date.now()
    Timer {
        running: true
        interval: 5000
        repeat: true
        onTriggered: {
            const now = Date.now();
            if (now - root.lastTick > 30000 && root.connected)
                root.checkHealth(4000);
            root.lastTick = now;
        }
    }

    // ---- reconnect after a drop ----
    // Same server again after 2, 5, 15, 30, 60 s; failover takes over if it
    // comes up without traffic. Gives up (and says so) after that.
    property string reconnecting: ""
    property int reconnectTries: 0
    readonly property var reconnectDelays: [2, 5, 15, 30, 60]

    function scheduleReconnect() {
        if (!reconnecting)
            return;
        if (reconnectTries >= reconnectDelays.length) {
            const s = server(reconnecting);
            stopReconnect();
            notifyUnprotected(`Couldn't reconnect to ${s?.label || "the VPN"}`);
            return;
        }
        reconnectTimer.interval = reconnectDelays[reconnectTries++] * 1000;
        reconnectTimer.restart();
    }

    function stopReconnect() {
        reconnecting = "";
        reconnectTries = 0;
        reconnectTimer.stop();
    }

    Timer {
        id: reconnectTimer
        onTriggered: if (root.reconnecting && root.status === "disconnected")
            root.connect(root.reconnecting, true)
    }

    // ---- latency ----
    // Ping each server (3 pings, 200 ms apart, all servers at once) from
    // the physical interface, so a connected tunnel doesn't add its own
    // detour. Measured when the VPN page opens and the numbers are over
    // 10 minutes old, by ↻, and before "Fastest".
    // name -> { ms (-1 = no answer), at }
    property var latency: ({})
    property real latencyAt: 0
    property bool pinging: false
    readonly property int latencyMaxAge: 10 * 60 * 1000

    function latencyFresh() {
        return Date.now() - latencyAt < latencyMaxAge && Object.keys(latency).length > 0;
    }

    function measureLatency(force) {
        if (pinger.running || !servers.length || (!force && latencyFresh()))
            return;
        pinging = true;
        pinger.command = ["sh", "-c", `
            dev=$(ip route show table main default | awk '{ for (i = 1; i < NF; i++) if ($i == "dev") { print $(i + 1); exit } }')
            for pair; do
                (
                    name=\${pair%%=*}; ip=\${pair#*=}
                    ms=$(ping -n -q -c 3 -i 0.2 -W 1 \${dev:+-I "$dev"} "$ip" 2>/dev/null | awk -F/ '/^rtt/ { print $5 }')
                    echo "$name \${ms:--1}"
                ) &
            done
            wait
        `, "sh", ...servers.map(s => `${s.name}=${s.endpoint.split(":")[0]}`)];
        pinger.running = true;
    }

    Process {
        id: pinger
        stdout: StdioCollector {
            id: pingerOut
        }
        onExited: {
            const at = Date.now();
            const next = {};
            for (const line of pingerOut.text.trim().split("\n")) {
                const [name, ms] = line.split(" ");
                if (name)
                    next[name] = {
                        ms: Math.round(parseFloat(ms)),
                        at: at
                    };
            }
            root.latency = next;
            root.latencyAt = at;
            root.pinging = false;
            if (root.failoverPending) {
                const dead = root.server(root.failoverPending);
                root.failoverPending = "";
                // Still on the dead server (you didn't pick another meanwhile).
                if (root.activeName === dead?.name && root.status === "connected")
                    root.failoverTo(dead);
            }
            if (root.fastestPending) {
                const cc = root.fastestPending === "*" ? "" : root.fastestPending;
                root.fastestPending = "";
                root.connectFastest(cc);
            }
        }
    }

    // ---- exit IP / location ----
    // { ip, country, city, isp } or null (unknown / offline / blocked).
    property var location: null
    property real locatedAt: 0
    property bool locating: false
    // Which server the running / last lookup was for ("" = no VPN).
    property string locatingFor: ""

    // Exit per server, saved with the state: a server's exit rarely changes,
    // so connecting to one seen in the last day doesn't ask again. Opening
    // the panel never asks; ↻ (refreshLocation) always does.
    // { name: { ip, country, city, isp, at } }
    property var locationCache: ({})
    readonly property int cacheMaxAge: 24 * 3600 * 1000

    // The server traffic exits through now, "" off the VPN. Reads `status`,
    // not `connected`: inside onStatusChanged that binding can still hold
    // the old value.
    function exitKey() {
        return status === "connected" ? activeName : "";
    }

    // After a connect / disconnect: the cached exit if fresh, else look it
    // up. Off the VPN, always look up (the network may have changed).
    function locateForStatus() {
        const hit = locationCache[exitKey()] ?? null;
        if (hit && Date.now() - hit.at < cacheMaxAge) {
            locate.stop();
            location = hit;
            locatedAt = hit.at;
        } else {
            location = null;
            locateTries = 0;
            locate.interval = 1500;
            locating = true;
            locate.restart();
        }
    }

    function refreshLocation() {
        if (!locator.running) {
            locating = true;
            locatingFor = exitKey();
            locator.running = true;
        }
    }

    // ↻: ask again now, retrying like after a connect.
    function forceLocation() {
        locateTries = 0;
        locate.stop();
        refreshLocation();
    }

    // Settle first: routes and DNS lag a moment behind "activated", and
    // Proton's free servers often pass no traffic for a few seconds after
    // the tunnel is up. A failed lookup is retried after 2, 4, 8, 16 s.
    property int locateTries: 0
    Timer {
        id: locate
        interval: 1500
        onTriggered: root.refreshLocation()
    }

    function locateFailed() {
        if (locateTries < 4 && exitKey() === locatingFor) {
            locate.interval = 2000 * Math.pow(2, locateTries++);
            locating = true; // still "Checking…" while waiting
            locate.restart();
        } else {
            locating = false;
        }
    }

    // Off the VPN: Proton's API, so the real IP isn't handed to a third
    // party. Through the tunnel it refuses (422, "Location cannot be
    // calculated when connected to a VPN server"), and ipinfo.io answers
    // 429 on the free servers' shared exits, so ask get.geojs.io (which
    // then only sees the Proton exit), else Cloudflare's trace (IP and
    // country only, "ip=…\nloc=JP").
    Process {
        id: locator
        // Set from locatingFor (assigned just before each run).
        command: root.locatingFor ? ["sh", "-c", "curl -4sf --max-time 5 https://get.geojs.io/v1/ip/geo.json || curl -sf --max-time 5 https://1.1.1.1/cdn-cgi/trace"] : ["curl", "-sf", "--max-time", "6", "https://api.protonvpn.ch/vpn/location"]
        stdout: StdioCollector {
            id: locatorOut
        }
        onExited: {
            // Answer for a state we've since left (switched server
            // mid-lookup): drop it; the new state looks up its own.
            if (root.exitKey() !== root.locatingFor) {
                root.locating = false;
                return;
            }
            let loc = null;
            const out = locatorOut.text.trim();
            try {
                if (out.startsWith("{")) {
                    // Proton: { IP, Country, ISP }
                    // geojs: { ip, country_code, city, organization_name }
                    const j = JSON.parse(out);
                    const ip = j.IP ?? j.ip ?? "";
                    if (ip)
                        loc = {
                            ip: ip,
                            country: j.Country ?? j.country_code ?? "",
                            city: j.city ?? "",
                            isp: j.ISP ?? j.organization_name ?? "",
                            at: Date.now()
                        };
                } else if (out) {
                    // Cloudflare trace: key=value lines.
                    const kv = {};
                    for (const l of out.split("\n")) {
                        const i = l.indexOf("=");
                        if (i > 0)
                            kv[l.slice(0, i)] = l.slice(i + 1);
                    }
                    if (kv.ip)
                        loc = {
                            ip: kv.ip,
                            country: kv.loc ?? "",
                            city: "",
                            isp: "",
                            at: Date.now()
                        };
                }
            } catch (e) {}
            if (!loc) {
                root.locateFailed();
                return;
            }
            root.locating = false;
            root.location = loc;
            root.locatedAt = loc.at;
            if (root.locatingFor) {
                root.locationCache = Object.assign({}, root.locationCache, {
                    [root.locatingFor]: loc
                });
                root.save();
            }
        }
    }

    // ---- kill switch ----
    property bool killSwitch: false
    property bool killSwitchBusy: false

    function setKillSwitch(on) {
        if (killSwitchBusy)
            return;
        killSwitchBusy = true;
        killSwitch = on; // optimistic; checked when done
        killSwitchSetter.command = ["systemctl", "start", on ? "protonvpn-killswitch-on.service" : "protonvpn-killswitch-off.service"];
        killSwitchSetter.running = true;
    }

    Process {
        id: killSwitchSetter
        stderr: StdioCollector {
            id: setterErr
        }
        onExited: code => {
            root.killSwitchBusy = false;
            if (code !== 0)
                Notifier.send("Proton VPN", "Couldn't change the kill switch", setterErr.text.trim(), {
                    icon: "dialog-error"
                });
            killSwitchReader.running = true;
            if (!root.connected) {
                root.locateForStatus();
            }
        }
    }

    Process {
        id: killSwitchReader
        command: ["systemctl", "is-active", "--quiet", root.killSwitchUnit]
        onExited: code => {
            if (!root.killSwitchBusy)
                root.killSwitch = code === 0;
        }
    }

    // Someone may flip it outside the shell (systemctl, a rebuild).
    Timer {
        running: true
        interval: Notifs.centerOpen ? 3000 : 30000
        repeat: true
        onTriggered: if (!killSwitchReader.running)
            killSwitchReader.running = true
    }

    // ---- helpers ----
    // "CH" -> 🇨🇭
    function flag(cc) {
        if (!cc || cc.length !== 2)
            return "";
        const u = cc.toUpperCase();
        return String.fromCodePoint(0x1F1E6 + u.charCodeAt(0) - 65, 0x1F1E6 + u.charCodeAt(1) - 65);
    }

    // QML's JS engine has no Intl.DisplayNames; the usual Proton exits.
    readonly property var countries: ({
            AE: "UAE",
            AR: "Argentina",
            AT: "Austria",
            AU: "Australia",
            BE: "Belgium",
            BG: "Bulgaria",
            BR: "Brazil",
            CA: "Canada",
            CH: "Switzerland",
            CL: "Chile",
            CO: "Colombia",
            CZ: "Czechia",
            DE: "Germany",
            DK: "Denmark",
            EE: "Estonia",
            ES: "Spain",
            FI: "Finland",
            FR: "France",
            GB: "United Kingdom",
            UK: "United Kingdom",
            GR: "Greece",
            HK: "Hong Kong",
            HR: "Croatia",
            HU: "Hungary",
            IE: "Ireland",
            IL: "Israel",
            IN: "India",
            IS: "Iceland",
            IT: "Italy",
            JP: "Japan",
            KR: "South Korea",
            LU: "Luxembourg",
            LV: "Latvia",
            MA: "Morocco",
            MX: "Mexico",
            MY: "Malaysia",
            NL: "Netherlands",
            NO: "Norway",
            NZ: "New Zealand",
            PL: "Poland",
            PT: "Portugal",
            RO: "Romania",
            RS: "Serbia",
            SE: "Sweden",
            SG: "Singapore",
            SI: "Slovenia",
            SK: "Slovakia",
            TR: "Türkiye",
            TW: "Taiwan",
            UA: "Ukraine",
            US: "United States",
            ZA: "South Africa"
        })

    function countryName(cc) {
        if (!cc)
            return "";
        const u = cc.toUpperCase();
        return countries[u] ?? u;
    }

    // "Zurich, Switzerland" / "Switzerland"
    function place(s) {
        if (!s)
            return "";
        const c = countryName(s.country);
        return s.city ? `${s.city}, ${c}` : c;
    }

    Component.onCompleted: {
        check();
        killSwitchReader.running = true;
        locateForStatus();
    }

    IpcHandler {
        target: "vpn"

        function toggle(): void {
            root.toggle();
        }
        function connect(name: string): void {
            root.connect(name);
        }
        // e.g. "CH": the fastest working server there.
        function connectCountry(cc: string): void {
            root.connectFastest(cc.toUpperCase());
        }
        // The fastest working server anywhere.
        function connectFastest(): void {
            root.connectFastest("");
        }
        function ping(): string {
            root.measureLatency(true);
            return "measuring";
        }
        function latency(): string {
            return root.servers.map(s => `${s.name} ${root.latency[s.name]?.ms ?? "?"}${root.isDead(s.name) ? " dead" : ""}`).join("\n");
        }
        function health(): string {
            return root.health || "none";
        }        function disconnect(): void {
            root.disconnect();
        }
        function killSwitch(on: bool): void {
            root.setKillSwitch(on);
        }
        function status(): string {
            const ip = root.location ? ` ${root.location.ip} ${root.location.country}` : "";
            return (root.connected ? `connected ${root.activeName}` : root.status) + ip;
        }
    }
}
