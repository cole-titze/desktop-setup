// QRL miner desktop widget. Polls `qrl-minerctl status` (JSON) and toggles
// with `qrl-minerctl toggle`. Installed by step 40 with kpackagetool6.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root

    readonly property string ctl: "$HOME/scripts/qrl-minerctl"
    property var st: ({ state: "unknown" })
    property bool busy: false
    readonly property bool isOn: st.state !== "off" && st.state !== "stopped"

    // Dot + hashrate in a panel, full stats everywhere else (desktop)
    preferredRepresentation: (Plasmoid.formFactor === PlasmaCore.Types.Horizontal
        || Plasmoid.formFactor === PlasmaCore.Types.Vertical) ? compactRepresentation : fullRepresentation

    readonly property var labels: ({
        mining: "Mining", starting: "Starting…", paused: "Paused",
        off: "Off", stopped: "Stopped", unknown: "…"
    })
    readonly property var reasons: ({
        game: "game running", sunshine: "Sunshine just started",
        moonlight: "Moonlight open", streaming: "streaming"
    })
    function stateText() {
        if (st.state !== "paused") return labels[st.state] || "…"
        return "Paused (" + (st.reason ? reasons[st.reason] : "resuming soon") + ")"
    }
    readonly property color stateColor: st.state === "mining" ? Kirigami.Theme.positiveTextColor
        : (st.state === "starting" || st.state === "paused") ? Kirigami.Theme.neutralTextColor
        : st.state === "stopped" ? Kirigami.Theme.negativeTextColor
        : Kirigami.Theme.disabledTextColor

    function rate(h) {
        if (h === null || h === undefined) return "—"
        return (h / 1000).toFixed(2) + " kH/s"
    }
    function duration(s) {
        if (s === null || s === undefined) return "—"
        if (s < 60) return "<1m"
        const h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60)
        return h > 0 ? h + "h " + m + "m" : m + "m"
    }

    P5Support.DataSource {
        id: exec
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source)   // otherwise the same command never runs again
            if (source.endsWith(" status")) {
                try { root.st = JSON.parse(data.stdout) }
                catch (e) { root.st = { state: "unknown" } }
            } else {
                root.busy = false
                refresh()
            }
        }
    }
    function refresh() { exec.connectSource(ctl + " status") }
    function setOn(on) { busy = true; exec.connectSource(ctl + (on ? " on" : " off")) }

    Timer { interval: 5000; running: true; repeat: true; triggeredOnStart: true; onTriggered: refresh() }

    toolTipMainText: "QRL miner"
    toolTipSubText: stateText() + (st.state === "mining" ? " · " + rate(st.hashrate["10s"]) : "")

    compactRepresentation: MouseArea {
        onClicked: root.expanded = !root.expanded
        RowLayout {
            anchors.centerIn: parent
            Rectangle { width: 8; height: 8; radius: 4; color: root.stateColor }
            PlasmaComponents.Label { text: st.state === "mining" ? rate(st.hashrate["10s"]) : stateText() }
        }
    }

    fullRepresentation: ColumnLayout {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 13
        Layout.preferredWidth: Kirigami.Units.gridUnit * 15
        Layout.minimumHeight: implicitHeight
        Layout.preferredHeight: implicitHeight
        spacing: Kirigami.Units.smallSpacing

        RowLayout {
            Rectangle { width: 10; height: 10; radius: 5; color: root.stateColor }
            Kirigami.Heading { level: 4; text: "QRL miner"; Layout.fillWidth: true }
            PlasmaComponents.Label { text: stateText(); color: root.stateColor }
        }

        GridLayout {
            columns: 2
            columnSpacing: Kirigami.Units.largeSpacing
            rowSpacing: 0
            opacity: (st.state === "mining" || st.state === "starting") ? 1 : 0.5

            PlasmaComponents.Label { text: "Hashrate" }
            PlasmaComponents.Label { text: rate(st.hashrate ? st.hashrate["10s"] : null); font.bold: true }
            PlasmaComponents.Label { text: "15 min avg" }
            PlasmaComponents.Label { text: rate(st.hashrate ? st.hashrate["15m"] : null) }
            PlasmaComponents.Label { text: "Shares" }
            PlasmaComponents.Label {
                text: st.accepted === null || st.accepted === undefined ? "—"
                    : st.accepted + " accepted" + (st.rejected ? ", " + st.rejected + " rejected" : "")
            }
            PlasmaComponents.Label { text: "Uptime" }
            PlasmaComponents.Label { text: duration(st.uptime) }
            PlasmaComponents.Label { text: "Huge pages" }
            PlasmaComponents.Label {
                text: st.hugepages ? Math.round(100 * st.hugepages[0] / st.hugepages[1]) + "%" : "—"
            }
        }

        Item { Layout.fillHeight: true }   // keep rows at the top if the widget is resized

        PlasmaComponents.Button {
            Layout.fillWidth: true
            enabled: !root.busy && st.state !== "unknown"
            // Run the action the label names (not toggle), so a stale poll can't invert it
            icon.name: root.isOn ? "media-playback-stop" : "media-playback-start"
            text: root.isOn ? "Turn off" : "Turn on"
            onClicked: root.setOn(!root.isOn)
        }
    }
}
