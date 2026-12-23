import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.common
import qs.services
import qs.components

// VPN detail view of the notification center (services/ProtonVpn.qml):
// on/off with the server in use, the exit IP / country / ISP and traffic,
// the kill switch, and the server list (tap one to connect or switch).
ColumnLayout {
    id: root

    spacing: 12

    readonly property bool shown: Notifs.centerOpen && Notifs.centerDetail === "vpn"
    readonly property var target: ProtonVpn.target
    readonly property var loc: ProtonVpn.location

    // Countries opened / closed by hand (code -> bool) for as long as the
    // page is loaded; unset ones follow "is the VPN using it".
    property var expanded: ({})

    function setExpanded(cc, on) {
        expanded = Object.assign({}, expanded, {
            [cc]: on
        });
    }

    // ---- traffic through the tunnel (sysfs counters) ----
    readonly property string statsDir: ProtonVpn.connected && ProtonVpn.current ? `/sys/class/net/${ProtonVpn.current.iface}/statistics` : ""
    readonly property real rx: parseFloat(rxFile.text()) || 0
    readonly property real tx: parseFloat(txFile.text()) || 0

    FileView {
        id: rxFile
        path: root.statsDir ? `${root.statsDir}/rx_bytes` : ""
        printErrors: false
    }

    FileView {
        id: txFile
        path: root.statsDir ? `${root.statsDir}/tx_bytes` : ""
        printErrors: false
    }

    Timer {
        running: root.shown && root.statsDir !== ""
        interval: 2000
        repeat: true
        onTriggered: {
            rxFile.reload();
            txFile.reload();
        }
    }

    function bytes(n) {
        const u = ["B", "KB", "MB", "GB", "TB"];
        let i = 0;
        while (n >= 1000 && i < u.length - 1) {
            n /= 1000;
            i++;
        }
        return `${n.toFixed(i && n < 10 ? 1 : 0)} ${u[i]}`;
    }

    // Pings when the page opens, if the numbers are over 10 minutes old.
    onShownChanged: if (shown)
        ProtonVpn.measureLatency(false)

    // "42 ms" / "No reply" / "" (not measured), with its colour.
    function pingText(name) {
        const l = ProtonVpn.latency[name];
        return !l ? "" : l.ms < 0 ? "No reply" : `${l.ms} ms`;
    }

    function pingColor(name) {
        const l = ProtonVpn.latency[name];
        if (!l || l.ms < 0)
            return Theme.foregroundDim;
        return l.ms < 80 ? Theme.success : l.ms < 200 ? Theme.foreground : Theme.privacyMic;
    }

    // Lowest ping among a country's working servers, or -1.
    function bestPing(servers) {
        const ms = servers.filter(s => !ProtonVpn.isDead(s.name)).map(s => ProtonVpn.latency[s.name]?.ms ?? -1).filter(m => m >= 0);
        return ms.length ? Math.min(...ms) : -1;
    }

    readonly property string statusTitle: ProtonVpn.reconnecting && ProtonVpn.status !== "connected" ? "Reconnecting…" : ({
                connected: ProtonVpn.health === "dead" ? "No traffic" : "Connected",
                connecting: "Connecting…",
                disconnecting: "Disconnecting…",
                disconnected: "Off"
            })[ProtonVpn.status]

    readonly property string statusDetail: {
        if (ProtonVpn.status !== "disconnected" && root.target) {
            const where = `${ProtonVpn.flag(root.target.country)} ${ProtonVpn.place(root.target)}${root.target.label ? ` · ${root.target.label}` : ""}`;
            if (ProtonVpn.connected && ProtonVpn.health === "checking")
                return `${where} · checking traffic…`;
            if (ProtonVpn.connected && ProtonVpn.health === "dead")
                return `${where} · server isn't passing traffic`;
            return where;
        }
        if (ProtonVpn.reconnecting)
            return `Reconnecting to ${ProtonVpn.label(ProtonVpn.server(ProtonVpn.reconnecting))}…`;
        if (ProtonVpn.killSwitch)
            return "Kill switch on: internet blocked";
        return ProtonVpn.servers.length ? "Traffic is not protected" : "No servers set up";
    }

    // ---- status + switch ----
    Tile {
        Layout.fillWidth: true

        RowLayout {
            width: parent.width
            spacing: 12

            Rectangle {
                implicitWidth: 44
                implicitHeight: 44
                radius: 22
                color: ProtonVpn.connected ? (ProtonVpn.health === "dead" ? Theme.urgent : Theme.accent) : ProtonVpn.killSwitch && !ProtonVpn.busy ? Theme.urgent : Theme.surfaceHigh

                Behavior on color {
                    ColorAnimation {
                        duration: Theme.animDuration
                    }
                }

                Icon {
                    id: statusGlyph
                    anchors.centerIn: parent
                    name: ProtonVpn.connected ? "vpn_lock" : ProtonVpn.killSwitch ? "block" : "vpn_key"
                    size: 22
                    color: ProtonVpn.connected || (ProtonVpn.killSwitch && !ProtonVpn.busy) ? Theme.background : Theme.foreground

                    // Pulse while connecting / checking / reconnecting.
                    SequentialAnimation on opacity {
                        running: ProtonVpn.busy || ProtonVpn.health === "checking" || ProtonVpn.reconnecting !== ""
                        loops: Animation.Infinite
                        onStopped: statusGlyph.opacity = 1
                        NumberAnimation {
                            to: 0.35
                            duration: Theme.ms(600)
                        }
                        NumberAnimation {
                            to: 1
                            duration: Theme.ms(600)
                        }
                    }
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    textFormat: Text.PlainText
                    text: root.statusTitle
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize + 2
                    font.weight: Font.DemiBold
                    color: Theme.foreground
                }

                Text {
                    textFormat: Text.PlainText
                    Layout.fillWidth: true
                    text: root.statusDetail
                    elide: Text.ElideRight
                    font.family: Theme.font
                    font.pixelSize: Theme.fontSize - 2
                    color: Theme.foregroundDim
                }
            }

            Toggle {
                visible: ProtonVpn.servers.length > 0
                checked: ProtonVpn.connected || ProtonVpn.status === "connecting"
                onToggled: ProtonVpn.toggle()
            }
        }

        Text {
            textFormat: Text.PlainText
            visible: ProtonVpn.error !== "" && ProtonVpn.status === "disconnected"
            width: parent.width
            wrapMode: Text.WordWrap
            text: `Couldn't connect: ${ProtonVpn.error}`
            font.family: Theme.font
            font.pixelSize: Theme.fontSize - 3
            color: Theme.urgent
        }
    }

    // ---- exit IP / location ----
    Tile {
        Layout.fillWidth: true
        spacing: 8

        RowLayout {
            width: parent.width

            Text {
                textFormat: Text.PlainText
                Layout.fillWidth: true
                text: ProtonVpn.connected ? "Exit" : "Your connection"
                font.family: Theme.font
                font.pixelSize: Theme.fontSize - 2
                font.weight: Font.DemiBold
                color: Theme.foregroundDim
            }

            PillButton {
                icon: "refresh"
                enabled: !ProtonVpn.locating
                opacity: enabled ? 1 : 0.5
                onClicked: ProtonVpn.forceLocation()
            }
        }

        Text {
            textFormat: Text.PlainText
            visible: !root.loc
            width: parent.width
            wrapMode: Text.WordWrap
            text: ProtonVpn.locating || ProtonVpn.busy ? "Checking…" : ProtonVpn.killSwitch && !ProtonVpn.connected ? "Offline: the kill switch blocks traffic outside the VPN." : "Couldn't check the public IP."
            font.family: Theme.font
            font.pixelSize: Theme.fontSize - 2
            color: Theme.foregroundDim
        }

        GridLayout {
            visible: !!root.loc
            width: parent.width
            columns: 2
            columnSpacing: 12
            rowSpacing: 4

            Repeater {
                model: [
                    ["Public IP", root.loc?.ip ?? ""],
                    ["Location", root.loc?.country ? `${ProtonVpn.flag(root.loc.country)} ${root.loc.city ? `${root.loc.city}, ` : ""}${ProtonVpn.countryName(root.loc.country)}` : ""],
                    ["Provider", root.loc?.isp ?? ""],
                    ["Server", ProtonVpn.connected ? ProtonVpn.current?.endpoint ?? "" : ""],
                    ["Received", root.statsDir ? root.bytes(root.rx) : ""],
                    ["Sent", root.statsDir ? root.bytes(root.tx) : ""]
                ].filter(r => r[1])

                Item {
                    required property var modelData
                    Layout.columnSpan: 2
                    Layout.fillWidth: true
                    implicitHeight: 20

                    Text {
                        textFormat: Text.PlainText
                        anchors.left: parent.left
                        anchors.verticalCenter: parent.verticalCenter
                        text: parent.modelData[0]
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 2
                        color: Theme.foregroundDim
                    }

                    Text {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, parent.width - 110)
                        horizontalAlignment: Text.AlignRight
                        elide: Text.ElideRight
                        text: parent.modelData[1]
                        textFormat: Text.PlainText
                        font.family: Theme.font
                        font.pixelSize: Theme.fontSize - 2
                        font.features: {
                            "tnum": 1
                        }
                        color: Theme.foreground
                    }
                }
            }
        }
    }

    // ---- kill switch ----
    Tile {
        Layout.fillWidth: true

        SwitchRow {
            icon: ProtonVpn.killSwitch ? "gpp_good" : "gpp_maybe"
            label: "Kill switch"
            detail: !ProtonVpn.killSwitch ? "Off · traffic flows normally when the VPN is down" : ProtonVpn.connected ? "On · blocks the internet if the VPN drops" : "On · internet blocked until the VPN connects"
            checked: ProtonVpn.killSwitch
            onToggled: ProtonVpn.setKillSwitch(!ProtonVpn.killSwitch)
        }

        SwitchRow {
            icon: "sync"
            label: "Reconnect automatically"
            detail: ProtonVpn.autoReconnect ? "After a drop or when waking from sleep" : "Off · a drop leaves the VPN off"
            checked: ProtonVpn.autoReconnect
            onToggled: {
                ProtonVpn.autoReconnect = !ProtonVpn.autoReconnect;
                ProtonVpn.save();
            }
        }

        SwitchRow {
            icon: "swap_horiz"
            label: "Switch server if one stalls"
            detail: ProtonVpn.autoFailover ? "Next-fastest in the same country when no traffic gets through" : "Off · you get a notification instead"
            checked: ProtonVpn.autoFailover
            onToggled: {
                ProtonVpn.autoFailover = !ProtonVpn.autoFailover;
                ProtonVpn.save();
            }
        }
    }

    // ---- servers ----
    RowLayout {
        Layout.fillWidth: true
        Layout.leftMargin: 4
        spacing: 6

        Text {
            textFormat: Text.PlainText
            Layout.fillWidth: true
            text: ProtonVpn.servers.length ? `Servers (${ProtonVpn.servers.length} in ${ProtonVpn.countryGroups.length} countr${ProtonVpn.countryGroups.length === 1 ? "y" : "ies"})` : "Servers"
            elide: Text.ElideRight
            font.family: Theme.font
            font.pixelSize: Theme.fontSize - 2
            font.weight: Font.DemiBold
            color: Theme.foregroundDim
        }

        // Re-ping every server.
        PillButton {
            visible: ProtonVpn.servers.length > 0
            icon: "refresh"
            enabled: !ProtonVpn.pinging
            opacity: enabled ? 1 : 0.5
            onClicked: ProtonVpn.measureLatency(true)
        }

        PillButton {
            visible: ProtonVpn.servers.length > 0
            text: ProtonVpn.fastestPending ? "Pinging…" : "Fastest"
            onClicked: ProtonVpn.connectFastest("")
        }
    }

    Tile {
        Layout.fillWidth: true
        spacing: 2

        Text {
            textFormat: Text.PlainText
            visible: ProtonVpn.servers.length === 0
            width: parent.width
            wrapMode: Text.WordWrap
            text: !ProtonVpn.installed ? "Proton VPN isn't set up on this machine (nyx.protonvpn in the NixOS config)." : "No servers yet. Download WireGuard configs from account.protonvpn.com and add them to nyx.protonvpn.servers (profiles/nixos/apps/protonvpn.nix)."
            font.family: Theme.font
            font.pixelSize: Theme.fontSize - 2
            color: Theme.foregroundDim
        }

        // One section per country: header (flag, name, server count,
        // Connect), its servers below while expanded. The country in use
        // is expanded unless collapsed by hand.
        Repeater {
            model: ProtonVpn.countryGroups

            Column {
                id: section
                required property var modelData
                required property int index
                readonly property string cc: modelData.country
                readonly property bool inUse: !!root.target && root.target.country === cc && ProtonVpn.status !== "disconnected"
                readonly property bool expanded: root.expanded[cc] ?? inUse

                width: parent.width

                // Hairline between countries.
                Rectangle {
                    visible: section.index > 0
                    width: parent.width
                    height: 1
                    color: Theme.glassBorder
                }

                MouseArea {
                    id: header
                    width: parent.width
                    implicitHeight: 44
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.setExpanded(section.cc, !section.expanded)

                    Rectangle {
                        anchors.fill: parent
                        anchors.leftMargin: -6
                        anchors.rightMargin: -6
                        anchors.topMargin: 2
                        anchors.bottomMargin: 2
                        radius: 10
                        color: header.containsMouse ? Theme.glassTileHover : "transparent"
                    }

                    RowLayout {
                        anchors.fill: parent
                        spacing: 10

                        Text {
                            textFormat: Text.PlainText
                            text: ProtonVpn.flag(section.cc)
                            font.pixelSize: Theme.fontSize + 4
                        }

                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 0

                            Text {
                                textFormat: Text.PlainText
                                Layout.fillWidth: true
                                text: section.modelData.name
                                elide: Text.ElideRight
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize - 1
                                font.weight: section.inUse ? Font.DemiBold : Font.Normal
                                color: Theme.foreground
                            }

                            Text {
                                textFormat: Text.PlainText
                                Layout.fillWidth: true
                                readonly property int n: section.modelData.servers.length
                                readonly property int best: root.bestPing(section.modelData.servers)
                                text: section.inUse ? (ProtonVpn.connected ? `Connected · ${root.target.label || root.target.city || root.target.name}` : "Connecting…") : `${n} server${n === 1 ? "" : "s"}${best >= 0 ? ` · ${best} ms` : ""}`
                                elide: Text.ElideRight
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize - 3
                                color: section.inUse ? Theme.accent : Theme.foregroundDim
                            }
                        }

                        // Fastest working server there: one click without expanding.
                        PillButton {
                            visible: !section.inUse
                            text: "Connect"
                            onClicked: ProtonVpn.connectCountry(section.cc)
                        }

                        Icon {
                            name: section.expanded ? "expand_less" : "expand_more"
                            size: 18
                            color: Theme.foregroundDim
                        }
                    }
                }

                Repeater {
                    model: section.expanded ? section.modelData.servers : []

                    MouseArea {
                        id: row
                        required property var modelData
                        readonly property bool isActive: ProtonVpn.activeName === modelData.name && ProtonVpn.status !== "disconnected"
                        readonly property bool isPending: ProtonVpn.pending === modelData.name
                        // Connected recently without passing traffic (kept
                        // 30 min; still clickable to try again).
                        readonly property bool isDead: !isActive && !isPending && ProtonVpn.isDead(modelData.name)

                        width: section.width
                        opacity: isDead ? 0.55 : 1
                        implicitHeight: 36
                        hoverEnabled: true
                        cursorShape: row.isActive ? Qt.ArrowCursor : Qt.PointingHandCursor
                        onClicked: if (!row.isActive)
                            ProtonVpn.connect(modelData.name)

                        Rectangle {
                            anchors.fill: parent
                            anchors.leftMargin: 22
                            anchors.rightMargin: -6
                            radius: 10
                            color: row.containsMouse && !row.isActive ? Theme.glassTileHover : "transparent"
                        }

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: 32 // under the country name
                            spacing: 8

                            Text {
                                textFormat: Text.PlainText
                                Layout.fillWidth: true
                                text: row.modelData.label || row.modelData.name
                                elide: Text.ElideRight
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize - 2
                                font.weight: row.isActive ? Font.DemiBold : Font.Normal
                                color: row.isActive || row.isPending ? Theme.accent : Theme.foreground
                            }

                            Text {
                                textFormat: Text.PlainText
                                visible: text !== ""
                                text: row.isPending ? "Connecting…" : row.modelData.city
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize - 3
                                color: Theme.foregroundDim
                            }

                            Text {
                                textFormat: Text.PlainText
                                visible: text !== "" && !row.isPending
                                text: row.isDead ? "No traffic" : root.pingText(row.modelData.name)
                                font.family: Theme.font
                                font.pixelSize: Theme.fontSize - 3
                                font.features: {
                                    "tnum": 1
                                }
                                color: row.isDead ? Theme.urgent : root.pingColor(row.modelData.name)
                            }

                            // Last used: what the switch / bar toggle connects to.
                            Icon {
                                visible: !row.isActive && !row.isPending && ProtonVpn.lastServer === row.modelData.name
                                name: "history"
                                size: 15
                                color: Theme.foregroundDim
                            }

                            Icon {
                                visible: row.isActive && ProtonVpn.connected
                                name: "check"
                                size: 17
                                color: Theme.accent
                            }

                            PillButton {
                                visible: row.isActive && ProtonVpn.connected
                                text: "Disconnect"
                                onClicked: ProtonVpn.disconnect()
                            }
                        }
                    }
                }
            }
        }
    }

    Text {
        Layout.fillWidth: true
        Layout.leftMargin: 4
        Layout.rightMargin: 4
        wrapMode: Text.WordWrap
        text: "Pings are measured from your own connection (not through the VPN) and refreshed every 10 minutes at most. A server marked \"No traffic\" connected but passed nothing; it's skipped by Fastest and failover for 30 minutes. The kill switch stays on across restarts; while it's on, only the local network and the VPN servers are reachable outside the tunnel."
        font.family: Theme.font
        font.pixelSize: Theme.fontSize - 3
        color: Theme.foregroundDim
    }
}
