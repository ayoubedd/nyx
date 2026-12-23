import QtQuick
import qs.common
import qs.services
import qs.components

// Proton VPN in the bar (services/ProtonVpn.qml), with the status items
// next to the privacy indicator. Shows the flag of the country traffic
// exits in; faded while connecting / reconnecting / checking traffic, with
// a red mark when the tunnel is up but passes nothing. A red block sign
// while the kill switch cuts the internet off. Hidden while off otherwise.
// Click: the VPN page of the notification center; middle-click: on/off.
BarButton {
    id: root

    readonly property bool reconnecting: ProtonVpn.reconnecting !== "" && ProtonVpn.status !== "connected"
    readonly property bool blocking: ProtonVpn.killSwitch && ProtonVpn.status === "disconnected" && !reconnecting
    readonly property bool dead: ProtonVpn.connected && ProtonVpn.health === "dead"
    // Settled: connected and traffic seen (or not checked yet).
    readonly property bool settled: ProtonVpn.connected && ProtonVpn.health !== "checking" && !dead
    readonly property var shown: reconnecting ? ProtonVpn.server(ProtonVpn.reconnecting) : ProtonVpn.target
    readonly property string flag: ProtonVpn.flag(shown?.country ?? "")

    visible: ProtonVpn.status !== "disconnected" || blocking || reconnecting
    // Glyph only for the alarm states; otherwise just the flag.
    icon: blocking ? "block" : dead ? "error" : ""
    iconColor: Theme.urgent
    label: blocking ? "" : flag || "VPN"
    // Flags read small at text size.
    labelSize: flag ? Theme.fontSize + 3 : Theme.fontSize - 1
    opacity: settled || blocking || dead ? 1 : 0.5

    Behavior on opacity {
        NumberAnimation {
            duration: Theme.animDuration
        }
    }

    tooltip: {
        const where = shown ? `${ProtonVpn.flag(shown.country)} ${ProtonVpn.place(shown)}${shown.label ? ` · ${shown.label}` : ""}` : "";
        if (reconnecting)
            return `VPN dropped · reconnecting to ${where}…`;
        if (blocking)
            return "VPN off · kill switch blocking the internet";
        if (dead)
            return `VPN · ${where} · no traffic getting through`;
        if (ProtonVpn.connected)
            return `VPN · ${where}${ProtonVpn.health === "checking" ? " · checking…" : ProtonVpn.location?.ip ? ` · ${ProtonVpn.location.ip}` : ""}`;
        return ProtonVpn.status === "connecting" ? `VPN · connecting to ${where}…` : "VPN · disconnecting…";
    }
    acceptedButtons: Qt.LeftButton | Qt.MiddleButton
    onClicked: mouse => {
        if (mouse.button === Qt.MiddleButton)
            ProtonVpn.toggle();
        else
            Notifs.openCenterAt("vpn");
    }
}
