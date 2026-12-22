// One compact card with a row per background service: QRL miner, Claude Remote
// Control, Minecraft server, Sunshine, plus the case RGB lighting. Each row polls its ~/scripts/<x>ctl status
// (JSON) every 5 s and has icon-only on/off (and restart for Sunshine) buttons that
// run the action they show, never toggle. Installed by step 41 with kpackagetool6.
// A service whose ctl script isn't installed is hidden.
import QtQuick
import QtQuick.Layouts
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.plasma.components as PlasmaComponents
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as P5Support

PlasmoidItem {
    id: root

    // name, ctl script, state text, states that count as off / broken
    readonly property var services: [
        { key: "qrl", name: "QRL", ctl: "qrl-minerctl", off: ["off"], bad: ["stopped"], restart: false },
        { key: "rc", name: "Claude RC", ctl: "claude-rcctl", off: ["off"], bad: ["failed"], restart: false },
        { key: "mc", name: "Minecraft", ctl: "bedrockctl", off: ["stopped"], bad: ["failed"], restart: false },
        { key: "sun", name: "Sunshine", ctl: "sunshinectl", off: ["off"], bad: ["hung", "failed"], restart: true },
        { key: "rgb", name: "RGB", ctl: "rgbctl", off: ["off"], bad: ["failed"], restart: false }
    ]
    property var st: ({})          // key -> parsed status JSON (missing = not installed)
    property var busy: ({})

    function plural(n, word) { return n + " " + word + (n === 1 ? "" : "s") }
    function rate(h) { return (h === null || h === undefined) ? "—" : (h / 1000).toFixed(2) + " kH/s" }
    function duration(s) {
        if (s === null || s === undefined) return "—"
        if (s < 60) return "<1m"
        const h = Math.floor(s / 3600), m = Math.floor((s % 3600) / 60)
        return h > 0 ? h + "h " + m + "m" : m + "m"
    }
    function stateText(key, s) {
        if (!s) return "…"
        const st = s.state
        switch (key) {
        case "qrl":
            if (st === "paused") return "Paused (" + ({ game: "game", sunshine: "Sunshine start",
                moonlight: "Moonlight", streaming: "streaming", shaders: "Steam shaders" }[s.reason] || "resuming") + ")"
            return ({ mining: "Mining", starting: "Starting…", off: "Off", stopped: "Stopped" })[st] || "…"
        case "rc":
            if (st === "running") return s.sessions > 0 ? plural(s.sessions, "session") : "Ready"
            return ({ connecting: "Connecting…", starting: "Starting…", failed: "Failed", off: "Off" })[st] || "…"
        case "mc":
            if (st === "running") return s.players > 0 ? plural(s.players, "player") : "No players"
            return ({ starting: "Starting…", failed: "Failed", stopped: "Stopped" })[st] || "…"
        case "sun":
            return ({ streaming: "Streaming", connected: "Client connected", ready: "Ready",
                starting: "Starting…", hung: "Hung", failed: "Failed", off: "Off" })[st] || "…"
        case "rgb":
            return ({ on: "On", off: "Off", failed: "Failed" })[st] || "…"
        }
        return "…"
    }
    function detail(key, s) {   // second line, QRL only
        if (key !== "qrl" || !s || !s.state) return ""
        const shares = (s.accepted === null || s.accepted === undefined) ? "—"
            : s.accepted + (s.rejected ? "/" + s.rejected + " rej" : "") + " shares"
        return rate(s.hashrate ? s.hashrate["10s"] : null) + " · " + shares + " · " + duration(s.uptime)
    }
    // One accent for every normal state (the text says which), gray when off, red when broken
    function color(svc, s) {
        if (!s || !s.state) return Kirigami.Theme.disabledTextColor
        if (svc.bad.indexOf(s.state) >= 0) return Kirigami.Theme.negativeTextColor
        if (svc.off.indexOf(s.state) >= 0) return Kirigami.Theme.disabledTextColor
        return Kirigami.Theme.highlightColor
    }
    function isOn(svc, s) { return !!s && svc.off.indexOf(s.state) < 0 && svc.bad.indexOf(s.state) < 0 }

    P5Support.DataSource {
        id: exec
        engine: "executable"
        onNewData: (source, data) => {
            disconnectSource(source)   // otherwise the same command never runs again
            const m = source.match(/scripts\/(\S+) (\S+)$/)
            if (!m) return
            const svc = root.services.find(x => x.ctl === m[1])
            if (!svc) return
            if (m[2] === "status") {
                const next = Object.assign({}, root.st)
                if (data["exit code"] === 127 || !data.stdout) delete next[svc.key]
                else { try { next[svc.key] = JSON.parse(data.stdout) } catch (e) { next[svc.key] = { state: "unknown" } } }
                root.st = next
            } else {
                const b = Object.assign({}, root.busy); delete b[svc.key]; root.busy = b
                run(svc, "status")
            }
        }
    }
    function run(svc, action) { exec.connectSource("$HOME/scripts/" + svc.ctl + " " + action) }
    function act(svc, action) {
        const b = Object.assign({}, busy); b[svc.key] = true; busy = b
        run(svc, action)
    }
    function refresh() { services.forEach(s => run(s, "status")) }

    Timer { interval: 5000; running: true; repeat: true; triggeredOnStart: true; onTriggered: root.refresh() }

    toolTipMainText: "Services"
    toolTipSubText: services.filter(s => st[s.key]).map(s => s.name + ": " + stateText(s.key, st[s.key])).join("\n")

    compactRepresentation: MouseArea {
        onClicked: root.expanded = !root.expanded
        RowLayout {
            anchors.centerIn: parent
            Repeater {
                model: root.services
                Rectangle {
                    required property var modelData
                    visible: !!root.st[modelData.key]
                    width: 8; height: 8; radius: 4; color: root.color(modelData, root.st[modelData.key])
                }
            }
        }
    }

    preferredRepresentation: (Plasmoid.formFactor === PlasmaCore.Types.Horizontal
        || Plasmoid.formFactor === PlasmaCore.Types.Vertical) ? compactRepresentation : fullRepresentation

    fullRepresentation: ColumnLayout {
        Layout.minimumWidth: Kirigami.Units.gridUnit * 10
        Layout.preferredWidth: Kirigami.Units.gridUnit * 11
        Layout.minimumHeight: implicitHeight
        Layout.preferredHeight: implicitHeight
        spacing: 0

        Repeater {
            model: root.services
            ColumnLayout {
                id: row
                required property var modelData
                readonly property var s: root.st[modelData.key]
                visible: !!s
                Layout.fillWidth: true
                spacing: 0

                RowLayout {
                    spacing: Kirigami.Units.smallSpacing
                    Rectangle { width: 8; height: 8; radius: 4; color: root.color(row.modelData, row.s) }
                    PlasmaComponents.Label { text: row.modelData.name; font.bold: true }
                    PlasmaComponents.Label {
                        text: root.stateText(row.modelData.key, row.s)
                        color: root.color(row.modelData, row.s)
                        Layout.fillWidth: true; horizontalAlignment: Text.AlignRight; elide: Text.ElideRight
                    }
                    PlasmaComponents.ToolButton {
                        visible: row.modelData.restart && root.isOn(row.modelData, row.s)
                        enabled: !root.busy[row.modelData.key]
                        icon.name: "view-refresh"
                        display: PlasmaComponents.AbstractButton.IconOnly
                        text: "Restart " + row.modelData.name
                        PlasmaComponents.ToolTip.text: text
                        PlasmaComponents.ToolTip.visible: hovered
                        onClicked: root.act(row.modelData, "restart")
                    }
                    PlasmaComponents.ToolButton {
                        readonly property bool on: root.isOn(row.modelData, row.s)
                        enabled: !root.busy[row.modelData.key] && !!row.s && row.s.state !== "unknown"
                        icon.name: on ? "media-playback-stop" : "media-playback-start"
                        display: PlasmaComponents.AbstractButton.IconOnly
                        text: (on ? "Turn off " : "Turn on ") + row.modelData.name
                        PlasmaComponents.ToolTip.text: text
                        PlasmaComponents.ToolTip.visible: hovered
                        onClicked: root.act(row.modelData, on ? "off" : "on")
                    }
                }
                PlasmaComponents.Label {
                    visible: text !== ""
                    text: root.detail(row.modelData.key, row.s)
                    Layout.fillWidth: true
                    Layout.leftMargin: 8 + Kirigami.Units.smallSpacing
                    Layout.topMargin: -Kirigami.Units.smallSpacing
                    elide: Text.ElideRight
                    font: Kirigami.Theme.smallFont
                    opacity: 0.7
                }
            }
        }

        Item { Layout.fillHeight: true }   // keep rows at the top if the widget is resized
    }
}
