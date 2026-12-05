pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."
import "../components"
import "../art"
import Qt5Compat.GraphicalEffects

// The cover of the sidebar: two dotted fish drifting behind a large clock,
// the weather, three other cities and a strip of system meters.
Panel {
    id: root

    property bool active: true
    property bool artActive: active
    property date now: new Date()

    function greeting() {
        const h = now.getHours();
        const part = h < 5 ? "Still up" : h < 12 ? "Good morning" : h < 18 ? "Good afternoon" : "Good evening";
        const who = Quickshell.env("USER") || "";
        return (part + (who ? ", " + who : "")).toUpperCase();
    }

    function weekNumber(d) {
        const t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()));
        const day = t.getUTCDay() || 7;
        t.setUTCDate(t.getUTCDate() + 4 - day);
        const y0 = new Date(Date.UTC(t.getUTCFullYear(), 0, 1));
        return Math.ceil(((t - y0) / 86400000 + 1) / 7);
    }

    function dayOfYear(d) {
        return Math.floor((d - new Date(d.getFullYear(), 0, 0)) / 86400000);
    }

    function deg(v) {
        const n = Math.round(parseFloat(v));
        return isNaN(n) ? "--" : (n < 0 ? "−" + Math.abs(n) : String(n)) + "°";
    }

    function replay() {
        hello.play();
    }

    onActiveChanged: if (active) replay()

    Timer {
        interval: 1000
        running: root.active
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    // ---------------------------------------------------------------- art
    Item {
        anchors.fill: parent
        anchors.margins: 1
        clip: true

        // Keep the type legible where it sits over the fish by fading the fish
        // out there (left side and the bottom rows), not by darkening the card.
        Item {
            id: fishLayer
            anchors.fill: parent
            visible: fish.opacity > 0.01
            layer.enabled: visible
            layer.effect: OpacityMask { maskSource: bottomFade }

            SpaceFish {
                id: fish
                anchors.fill: parent
                active: root.artActive && Theme.artMotion && Settings.mastheadFish
                detail: 0.8
                fps: 24
                opacity: Settings.mastheadFish ? 0.78 : 0
                Behavior on opacity { NumberAnimation { duration: Theme.slow; easing.type: Easing.InOutQuad } }
                layer.enabled: fishLayer.visible
                layer.effect: OpacityMask { maskSource: sideFade }
            }
        }

        Rectangle {
            id: sideFade
            anchors.fill: parent
            visible: false
            layer.enabled: true
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.45) }
                GradientStop { position: 0.55; color: Qt.rgba(0, 0, 0, 1) }
            }
        }
        Rectangle {
            id: bottomFade
            anchors.fill: parent
            visible: false
            layer.enabled: true
            readonly property real band: 92 / Math.max(1, height)
            gradient: Gradient {
                GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 1) }
                GradientStop { position: 1 - bottomFade.band; color: Qt.rgba(0, 0, 0, 1) }
                GradientStop { position: 1 - bottomFade.band * 0.55; color: Qt.rgba(0, 0, 0, 0.18) }
                GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0.18) }
            }
        }
    }

    // ---------------------------------------------------------------- weather data
    FileView {
        id: weatherFile
        path: Quickshell.env("HOME") + "/.cache/.weather_cache"
        watchChanges: true
        onFileChanged: reload()
    }
    readonly property var weather: {
        try {
            return JSON.parse(weatherFile.text());
        } catch (e) {
            return {};
        }
    }

    // ---------------------------------------------------------------- layout
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Theme.pad
        anchors.topMargin: 14
        spacing: 0

        RowLayout {
            Layout.fillWidth: true

            ScrambleText {
                id: hello
                target: root.greeting()
                color: Theme.mute
                Layout.fillWidth: true
            }
            Mono {
                text: "WK " + Theme.pad2(root.weekNumber(root.now)) + "  ·  D" + String(root.dayOfYear(root.now)).padStart(3, "0")
                color: Theme.faint
            }
            // show or hide the fish behind the clock (also: F)
            Icon {
                Layout.leftMargin: 8
                glyph: String.fromCodePoint(0xF023A)
                font.pixelSize: 13
                color: Settings.mastheadFish ? Theme.accent : fishToggle.containsMouse ? Theme.paper : Theme.ghost
                Behavior on color { ColorAnimation { duration: Theme.fast } }

                MouseArea {
                    id: fishToggle
                    anchors.fill: parent
                    anchors.margins: -6
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Settings.mastheadFish = !Settings.mastheadFish
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 2
            spacing: 0

            // clock
            ColumnLayout {
                spacing: 0

                Row {
                    spacing: 6

                    Sans {
                        id: clock
                        text: Qt.formatTime(root.now, "HH:mm")
                        font.pixelSize: 74
                        font.weight: Font.Thin
                        font.letterSpacing: -3
                        color: Theme.paper
                    }
                    Mono {
                        anchors.baseline: clock.baseline
                        text: Theme.pad2(root.now.getSeconds())
                        font.pixelSize: 13
                        color: Theme.accent
                        caps: false
                    }
                }

                // a seconds ruler: sixty hairlines, the elapsed ones lit
                Row {
                    Layout.topMargin: -4
                    spacing: 2

                    Repeater {
                        model: 60

                        Rectangle {
                            required property int index
                            readonly property bool past: index <= root.now.getSeconds()
                            width: 1
                            height: index % 15 === 0 ? 7 : index % 5 === 0 ? 5 : 3
                            anchors.bottom: parent ? parent.bottom : undefined
                            color: index === root.now.getSeconds() ? Theme.accent : past ? Theme.mute : Theme.ghost
                        }
                    }
                }

                Sans {
                    Layout.topMargin: 8
                    text: Qt.formatDate(root.now, "dddd, d MMMM")
                    font.pixelSize: 14
                    color: Theme.mute
                }
            }

            Item { Layout.fillWidth: true }

            // weather
            ColumnLayout {
                Layout.alignment: Qt.AlignTop | Qt.AlignRight
                Layout.topMargin: 14
                spacing: 2

                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    spacing: 10

                    Text {
                        id: weatherIcon
                        text: root.weather.icon || ""
                        font.family: Theme.weather
                        font.pixelSize: 24
                        color: Theme.paper

                        transform: Translate { id: bob }

                        SequentialAnimation {
                            running: root.active
                            loops: Animation.Infinite
                            NumberAnimation { target: bob; property: "y"; to: -3; duration: 2600; easing.type: Easing.InOutSine }
                            NumberAnimation { target: bob; property: "y"; to: 0; duration: 2600; easing.type: Easing.InOutSine }
                        }
                    }
                    Sans {
                        text: root.deg(root.weather.temp)
                        font.pixelSize: 34
                        font.weight: Font.ExtraLight
                    }
                }
                Mono {
                    Layout.alignment: Qt.AlignRight
                    text: root.weather.description || "no weather yet"
                    color: Theme.paper
                }
                Mono {
                    Layout.alignment: Qt.AlignRight
                    text: (root.weather.location || "").split(",")[0]
                    color: Theme.faint
                }
                Mono {
                    Layout.alignment: Qt.AlignRight
                    Layout.topMargin: 6
                    text: "H " + root.deg(root.weather.high) + "  L " + root.deg(root.weather.low) + "  F " + root.deg(root.weather.feels)
                    color: Theme.mute
                }
            }
        }

        Item { Layout.fillHeight: true }

        WorldClocks {
            Layout.fillWidth: true
            now: root.now
            active: root.active
        }

        Rule { Layout.fillWidth: true; Layout.topMargin: 10; Layout.bottomMargin: 9 }

        SystemStrip {
            Layout.fillWidth: true
            active: root.active
        }
    }

    // ---------------------------------------------------------------- pieces
    component WorldClocks: RowLayout {
        id: wc

        property date now
        property bool active
        property var offsets: ({})
        readonly property var zones: [
            { "city": "New York", "code": "NYC", "tz": "America/New_York" },
            { "city": "Frankfurt", "code": "FRA", "tz": "Europe/Berlin" },
            { "city": "Bangkok", "code": "BKK", "tz": "Asia/Bangkok" }
        ]
        readonly property int localOffset: -now.getTimezoneOffset()

        spacing: 0

        function timeAt(off) {
            if (off === undefined)
                return "--:--";
            const d = new Date(now.getTime() + off * 60000);
            return Theme.pad2(d.getUTCHours()) + ":" + Theme.pad2(d.getUTCMinutes());
        }
        function rel(off) {
            if (off === undefined)
                return "";
            const h = (off - localOffset) / 60;
            return h === 0 ? "±0H" : (h > 0 ? "+" : "−") + Math.abs(h) + "H";
        }
        function hourOf(off) {
            return off === undefined ? 12 : new Date(now.getTime() + off * 60000).getUTCHours();
        }

        Process {
            id: tz
            running: true
            command: ["bash", "-c", "for z in \"$@\"; do echo \"$z $(TZ=$z date +%z)\"; done", "tz"].concat(wc.zones.map(z => z.tz))
            stdout: SplitParser {
                onRead: data => {
                    const m = data.trim().match(/^(\S+) ([+-])(\d\d)(\d\d)$/);
                    if (!m)
                        return;
                    let o = Object.assign({}, wc.offsets);
                    o[m[1]] = (m[2] === "-" ? -1 : 1) * (parseInt(m[3]) * 60 + parseInt(m[4]));
                    wc.offsets = o;
                }
            }
        }
        Timer {
            interval: 30 * 60 * 1000
            running: wc.active
            repeat: true
            onTriggered: tz.running = true
        }

        Repeater {
            model: wc.zones

            ColumnLayout {
                id: cell
                required property var modelData
                required property int index
                readonly property int hour: wc.hourOf(wc.offsets[modelData.tz])
                readonly property bool night: hour < 7 || hour >= 20

                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.maximumWidth: Number.POSITIVE_INFINITY
                spacing: 1

                RowLayout {
                    spacing: 6
                    Mono {
                        text: cell.modelData.code
                        color: Theme.faint
                    }
                    Mono {
                        text: wc.rel(wc.offsets[cell.modelData.tz])
                        color: Theme.ghost
                        font.pixelSize: 9
                    }
                    Icon {
                        glyph: String.fromCodePoint(cell.night ? 0xF0594 : 0xF05A8)
                        font.pixelSize: 9
                        color: cell.night ? Theme.calm : Theme.faint
                    }
                }
                Mono {
                    text: wc.timeAt(wc.offsets[cell.modelData.tz])
                    font.pixelSize: 15
                    color: Theme.paper
                    caps: false
                }
            }
        }
    }

    component SystemStrip: RowLayout {
        id: sys

        property bool active
        property real cpu: 0
        property real mem: 0
        property real memUsedGb: 0
        property int battery: -1
        property string batteryState: ""
        property real uptime: 0
        property var lastCpu: null

        spacing: 14

        function sample() {
            statFile.reload();
            memFile.reload();
            batFile.reload();
            batStateFile.reload();
            upFile.reload();

            const cpuLine = statFile.text().split("\n")[0].trim().split(/\s+/).slice(1).map(Number);
            if (cpuLine.length >= 4) {
                const idle = cpuLine[3] + (cpuLine[4] || 0);
                const total = cpuLine.reduce((a, b) => a + b, 0);
                if (lastCpu) {
                    const dt = total - lastCpu.total;
                    sys.cpu = dt > 0 ? 1 - (idle - lastCpu.idle) / dt : 0;
                }
                lastCpu = { "idle": idle, "total": total };
            }

            const mi = {};
            for (const l of memFile.text().split("\n")) {
                const m = l.match(/^(\w+):\s+(\d+)/);
                if (m)
                    mi[m[1]] = Number(m[2]);
            }
            if (mi.MemTotal) {
                sys.mem = 1 - (mi.MemAvailable || 0) / mi.MemTotal;
                sys.memUsedGb = (mi.MemTotal - (mi.MemAvailable || 0)) / 1048576;
            }

            const b = parseInt(batFile.text());
            sys.battery = isNaN(b) ? -1 : b;
            sys.batteryState = batStateFile.text().trim();
            sys.uptime = parseFloat(upFile.text()) || 0;
        }

        function uptimeText() {
            const h = Math.floor(uptime / 3600), m = Math.floor(uptime % 3600 / 60);
            return h >= 24 ? Math.floor(h / 24) + "D " + (h % 24) + "H" : h + "H " + Theme.pad2(m) + "M";
        }

        FileView { id: statFile; path: "/proc/stat"; blockLoading: true }
        FileView { id: memFile; path: "/proc/meminfo"; blockLoading: true }
        FileView { id: upFile; path: "/proc/uptime"; blockLoading: true }
        FileView { id: batFile; path: "/sys/class/power_supply/BAT0/capacity"; blockLoading: true; printErrors: false }
        FileView { id: batStateFile; path: "/sys/class/power_supply/BAT0/status"; blockLoading: true; printErrors: false }

        Timer {
            interval: 2000
            running: sys.active
            repeat: true
            triggeredOnStart: true
            onTriggered: sys.sample()
        }

        Meter { label: "CPU"; value: sys.cpu; readout: Math.round(sys.cpu * 100) + "%" }
        Meter { label: "MEM"; value: sys.mem; readout: sys.memUsedGb.toFixed(1) + "G" }
        Meter {
            visible: sys.battery >= 0
            label: sys.batteryState === "Charging" ? "BAT+" : "BAT"
            value: sys.battery / 100
            readout: sys.battery + "%"
            hotAbove: 2
        }
        Item { Layout.fillWidth: true }
        Mono {
            text: "UP " + sys.uptimeText()
            color: Theme.faint
        }
    }

    component Meter: RowLayout {
        property string label
        property real value
        property string readout
        property real hotAbove: 0.85

        spacing: 5

        Mono {
            text: parent.label
            color: Theme.faint
        }
        DotMeter {
            Layout.alignment: Qt.AlignVCenter
            value: parent.value
            count: 8
            hotAbove: parent.hotAbove
        }
        Mono {
            text: parent.readout
            color: Theme.mute
            caps: false
        }
    }
}
