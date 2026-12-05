pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."
import "../components"

// Your GitHub year as a stippled field, streaks, and a ledger of recent commits
// across your repositories (scripts/githubUtil/github_util.py, via `gh`).
Item {
    id: page

    property bool active: false
    property var gh: ({})
    property int hovered: -1
    property real nowMs: Date.now()
    readonly property var days: gh.days || []
    readonly property string script: Quickshell.shellDir + "/scripts/githubUtil/github_util.py"
    readonly property bool stale: !gh.fetchedAt || nowMs / 1000 - gh.fetchedAt > 600
    readonly property var rows: buildRows(gh.commits || [])

    function parse(text) {
        try {
            const d = JSON.parse(text);
            if (d && d.login)
                gh = d;
            else if (d && d.error)
                gh = Object.assign({}, gh, { "error": d.error });
        } catch (e) {
            console.warn("github: " + e);
        }
    }

    function refresh() {
        if (!fetcher.running)
            fetcher.running = true;
    }

    function ago(iso) {
        const s = Math.max(0, (nowMs - new Date(iso).getTime()) / 1000);
        if (s < 60)
            return "now";
        if (s < 3600)
            return Math.floor(s / 60) + "m";
        if (s < 86400)
            return Math.floor(s / 3600) + "h";
        return Math.floor(s / 86400) + "d";
    }

    function dayLabel(iso) {
        const d = new Date(iso);
        const t = new Date(nowMs);
        const start = x => new Date(x.getFullYear(), x.getMonth(), x.getDate()).getTime();
        const diff = Math.round((start(t) - start(d)) / 86400000);
        if (diff === 0)
            return "Today";
        if (diff === 1)
            return "Yesterday";
        return Qt.formatDate(d, "ddd dd MMM");
    }

    function buildRows(commits) {
        const out = [];
        let last = "";
        for (const c of commits) {
            const label = dayLabel(c.date);
            if (label !== last) {
                const n = commits.filter(x => dayLabel(x.date) === label).length;
                out.push({ "type": "header", "text": label, "count": n });
                last = label;
            }
            out.push(Object.assign({ "type": "commit" }, c));
        }
        return out;
    }

    function handleKey(event) {
        if (event.key === Qt.Key_R) {
            refresh();
            return true;
        }
        return false;
    }

    onActiveChanged: {
        nowMs = Date.now();
        if (active && stale)
            refresh();
    }

    FileView {
        id: cache
        path: Quickshell.env("HOME") + "/.cache/sidebar/github.json"
        printErrors: false
        onLoaded: page.parse(text())
    }

    Process {
        id: fetcher
        command: ["python3", page.script]
        stdout: StdioCollector {
            onStreamFinished: page.parse(this.text)
        }
    }

    Timer {
        interval: 30 * 60 * 1000
        running: page.active
        repeat: true
        onTriggered: page.refresh()
    }
    Timer {
        interval: 30000
        running: page.active
        repeat: true
        onTriggered: page.nowMs = Date.now()
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 12

        // ---------------------------------------------------- header
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Icon {
                glyph: String.fromCodePoint(0xF02A4)
                font.pixelSize: 16
                color: Theme.paper
            }
            Sans {
                text: page.gh.login ? "@" + page.gh.login : "GitHub"
                font.pixelSize: 16
            }
            Item { Layout.fillWidth: true }
            Mono {
                text: page.gh.error ? "offline" : page.gh.fetchedAt ? "synced " + page.ago(new Date(page.gh.fetchedAt * 1000).toISOString()) : ""
                color: page.gh.error ? Theme.bad : Theme.faint
            }
            TickButton {
                glyph: String.fromCodePoint(0xF0450)
                glyphRotation: spin.angle
                onClicked: page.refresh()

                QtObject {
                    id: spin
                    property real angle: 0
                }
                NumberAnimation {
                    target: spin
                    property: "angle"
                    from: 0
                    to: 360
                    duration: 900
                    loops: Animation.Infinite
                    running: fetcher.running
                    onRunningChanged: if (!running) spin.angle = 0
                }
            }
        }

        Mono {
            Layout.topMargin: -8
            text: {
                if (page.hovered >= 0 && page.days[page.hovered]) {
                    const d = page.days[page.hovered];
                    return Qt.formatDate(new Date(d.date + "T12:00:00"), "ddd dd MMM yyyy") + "  ·  " + d.count + (d.count === 1 ? " contribution" : " contributions");
                }
                return (page.gh.total ?? "--") + " contributions · last 12 months";
            }
            color: page.hovered >= 0 ? Theme.paper : Theme.mute
        }

        // ---------------------------------------------------- field
        Item {
            id: field
            Layout.fillWidth: true
            Layout.preferredHeight: cell * 7 + 14

            readonly property int weeks: Math.max(1, Math.ceil(page.days.length / 7))
            readonly property real cell: width / weeks
            readonly property int firstDow: page.days.length ? new Date(page.days[0].date + "T12:00:00").getDay() : 0

            function indexAt(x, y) {
                const col = Math.floor(x / cell), row = Math.floor(y / cell);
                if (row < 0 || row > 6 || col < 0)
                    return -1;
                const i = col * 7 + row - firstDow;
                return i >= 0 && i < page.days.length ? i : -1;
            }

            Canvas {
                id: fieldCanvas
                width: parent.width
                height: field.cell * 7
                onWidthChanged: requestPaint()
                Connections {
                    target: page
                    function onDaysChanged() { fieldCanvas.requestPaint(); }
                    function onHoveredChanged() { fieldCanvas.requestPaint(); }
                }
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.reset();
                    const c = field.cell, days = page.days, n = days.length;
                    const sizes = [1.4, 2.6, 3.6, 4.6, 5.6];
                    const alpha = [1, 0.55, 0.72, 0.88, 1];
                    for (let i = 0; i < n; i++) {
                        const slot = i + field.firstDow;
                        const col = Math.floor(slot / 7), row = slot % 7;
                        const lv = days[i].level, s = Math.min(c - 1.5, sizes[lv]);
                        const cx = col * c + c / 2, cy = row * c + c / 2;
                        const isToday = i === n - 1;
                        if (lv === 0)
                            ctx.fillStyle = Theme.css(Theme.ghost);
                        else
                            ctx.fillStyle = Theme.css(Theme.accent, alpha[lv]);
                        if (isToday && lv > 0)
                            ctx.fillStyle = Theme.css(Theme.dusk);
                        ctx.fillRect(cx - s / 2, cy - s / 2, s, s);
                        if (isToday || i === page.hovered) {
                            ctx.strokeStyle = i === page.hovered ? Theme.css(Theme.paper) : Theme.css(Theme.dusk);
                            ctx.lineWidth = 1;
                            ctx.strokeRect(Math.round(cx - c / 2) + 0.5, Math.round(cy - c / 2) + 0.5, Math.round(c) - 1, Math.round(c) - 1);
                        }
                    }
                }
            }

            // month initials under the first week of each month
            Repeater {
                model: {
                    const out = [];
                    let last = -1;
                    for (let i = 0; i < page.days.length; i++) {
                        const m = parseInt(page.days[i].date.slice(5, 7));
                        if (m !== last) {
                            out.push({ "col": Math.floor((i + field.firstDow) / 7), "label": ["J", "F", "M", "A", "M", "J", "J", "A", "S", "O", "N", "D"][m - 1] });
                            last = m;
                        }
                    }
                    return out.slice(1);
                }
                Mono {
                    required property var modelData
                    x: modelData.col * field.cell
                    y: field.cell * 7 + 3
                    text: modelData.label
                    font.pixelSize: 8
                    color: Theme.faint
                }
            }

            MouseArea {
                width: parent.width
                height: field.cell * 7
                hoverEnabled: true
                onPositionChanged: mouse => page.hovered = field.indexAt(mouse.x, mouse.y)
                onExited: page.hovered = -1
            }
        }

        // ---------------------------------------------------- stats
        RowLayout {
            Layout.fillWidth: true
            spacing: 0

            Repeater {
                model: [
                    { "label": "Streak", "value": page.gh.streak, "unit": "d" },
                    { "label": "Longest", "value": page.gh.longest, "unit": "d" },
                    { "label": "This week", "value": page.gh.thisWeek, "unit": "" },
                    { "label": "Best day", "value": page.gh.bestDay, "unit": "" }
                ]

                Item {
                    id: stat
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    Layout.preferredWidth: 1
                    implicitHeight: 44

                    Rule {
                        visible: stat.index > 0
                        vertical: true
                        height: parent.height
                    }
                    Column {
                        x: stat.index > 0 ? 12 : 0
                        spacing: 2
                        Mono {
                            text: stat.modelData.label
                            color: Theme.faint
                        }
                        Row {
                            spacing: 2
                            Text {
                                id: big
                                text: stat.modelData.value ?? "--"
                                font.family: Theme.mono
                                font.pixelSize: 24
                                font.weight: Font.Light
                                color: stat.index === 0 && (stat.modelData.value || 0) > 0 ? Theme.accent : Theme.paper
                            }
                            Mono {
                                anchors.baseline: big.baseline
                                text: stat.modelData.unit
                                caps: false
                                color: Theme.faint
                            }
                        }
                    }
                }
            }
        }

        Rule { Layout.fillWidth: true }

        // ---------------------------------------------------- ledger
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Column {
                anchors.centerIn: parent
                spacing: 6
                visible: page.rows.length === 0

                Mono {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: fetcher.running ? "fetching" : page.gh.error ? "no data" : "00"
                    font.pixelSize: 24
                    color: Theme.ghost
                }
                Sans {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: Math.min(implicitWidth, 320)
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.Wrap
                    text: page.gh.error ? page.gh.error : "Commits will show up here. Needs the gh CLI, logged in."
                    font.pixelSize: 12
                    color: Theme.faint
                }
            }

            ListView {
                id: ledger
                anchors.fill: parent
                clip: true
                model: page.rows
                boundsBehavior: Flickable.StopAtBounds
                delegate: LedgerRow {}

                ScrollBar.vertical: ScrollBar {
                    policy: ScrollBar.AsNeeded
                    width: 3
                    contentItem: Rectangle { color: Theme.lineStrong }
                }
            }
        }
    }

    component LedgerRow: Item {
        id: row
        required property var modelData
        required property int index
        readonly property bool header: modelData.type === "header"

        width: ListView.view ? ListView.view.width - 6 : 0
        height: header ? 30 : 46

        RowLayout {
            visible: row.header
            anchors.fill: parent
            anchors.topMargin: row.index === 0 ? 0 : 8
            spacing: 8
            Mono {
                text: row.modelData.text || ""
                color: Theme.mute
            }
            Rule { Layout.fillWidth: true }
            Mono {
                text: Theme.pad2(row.modelData.count || 0)
                color: Theme.faint
            }
        }

        Rectangle {
            visible: !row.header
            anchors.fill: parent
            color: rowMouse.containsMouse ? Theme.hover : "transparent"
            Behavior on color { ColorAnimation { duration: Theme.fast } }

            Rectangle {
                width: 2
                height: parent.height
                color: Theme.accent
                opacity: rowMouse.containsMouse ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            }
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Theme.line
            }
        }

        ColumnLayout {
            visible: !row.header
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 8
            anchors.topMargin: 6
            anchors.bottomMargin: 7
            spacing: 3

            RowLayout {
                Layout.fillWidth: true
                spacing: 10

                Mono {
                    text: row.modelData.sha || ""
                    caps: false
                    color: Theme.accent
                }
                Sans {
                    Layout.fillWidth: true
                    text: row.modelData.title || ""
                    font.pixelSize: 13
                    elide: Text.ElideRight
                }
                Mono {
                    text: row.header ? "" : page.ago(row.modelData.date)
                    caps: false
                    color: Theme.faint
                }
            }

            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: 62
                spacing: 6

                Rectangle {
                    width: 6
                    height: 6
                    color: row.modelData.langColor || Theme.faint
                }
                Mono {
                    text: row.modelData.repo || ""
                    caps: false
                    color: Theme.mute
                }
                Icon {
                    visible: row.modelData.private === true
                    glyph: String.fromCodePoint(0xF033E)
                    font.pixelSize: 9
                    color: Theme.faint
                }
                Item { Layout.fillWidth: true }
                Mono {
                    text: "+" + (row.modelData.additions || 0)
                    caps: false
                    color: Theme.good
                    opacity: 0.85
                }
                Mono {
                    text: "−" + (row.modelData.deletions || 0)
                    caps: false
                    color: Theme.bad
                    opacity: 0.85
                }
            }
        }

        MouseArea {
            id: rowMouse
            anchors.fill: parent
            enabled: !row.header
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Quickshell.execDetached(["xdg-open", row.modelData.url])
        }
    }
}
