pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell
import ".."
import "../components"

// Pomodoro (a watch dial of sixty ticks) and a stopwatch with laps.
Item {
    id: page

    property int mode: 0            // 0 pomodoro, 1 stopwatch

    // pomodoro
    property int focusTime: 1500
    property int breakTime: 300
    property int secondsLeft: 1500
    property int lapDuration: 1500
    property bool running: false
    property bool onBreak: false
    property real endsAt: 0
    property int sessions: 0
    readonly property color phaseColor: onBreak ? Theme.calm : Theme.accent

    // stopwatch
    property real swTime: 0
    property real swBase: 0
    property real swStartedAt: 0
    property bool swRunning: false

    readonly property bool busy: running || swRunning

    onRunningChanged: if (running) endsAt = Date.now() + secondsLeft * 1000
    onSwRunningChanged: {
        if (swRunning) {
            swStartedAt = Date.now();
        } else {
            swBase = swBase + (Date.now() - swStartedAt);
            swTime = swBase;
        }
    }

    function setMode(isBreak) {
        running = false;
        onBreak = isBreak;
        lapDuration = isBreak ? breakTime : focusTime;
        secondsLeft = lapDuration;
    }
    function resetPomodoro() {
        running = false;
        secondsLeft = lapDuration;
    }
    function resetStopwatch() {
        swRunning = false;
        swBase = 0;
        swTime = 0;
        laps.clear();
    }
    function lap() {
        if (!swRunning)
            return;
        const prev = laps.count > 0 ? laps.get(0).total : 0;
        laps.insert(0, { "number": laps.count + 1, "split": swTime - prev, "total": swTime });
    }
    function formatMs(ms, withCs) {
        const t = Math.floor(ms / 10);
        const cs = t % 100, sec = Math.floor(t / 100) % 60, min = Math.floor(t / 6000) % 60, h = Math.floor(t / 360000);
        const out = (h > 0 ? h + ":" : "") + Theme.pad2(min) + ":" + Theme.pad2(sec);
        return withCs ? out + "." + Theme.pad2(cs) : out;
    }

    function handleKey(event) {
        if (minutesInput.activeFocus) {
            if (event.key === Qt.Key_Escape) {
                dial.editing = false;
                page.forceActiveFocus();
                return true;
            }
            return false;
        }
        switch (event.key) {
        case Qt.Key_Left:
            mode = 0;
            return true;
        case Qt.Key_Right:
            mode = 1;
            return true;
        case Qt.Key_Space:
        case Qt.Key_S:
            if (mode === 0)
                running = !running;
            else
                swRunning = !swRunning;
            return true;
        case Qt.Key_R:
            mode === 0 ? resetPomodoro() : resetStopwatch();
            return true;
        case Qt.Key_B:
            if (mode === 0)
                setMode(!onBreak);
            return true;
        case Qt.Key_L:
            if (mode === 1)
                lap();
            return true;
        }
        return false;
    }

    ListModel { id: laps }

    Timer {
        interval: 250
        running: page.running
        repeat: true
        onTriggered: {
            page.secondsLeft = Math.max(0, Math.ceil((page.endsAt - Date.now()) / 1000));
            if (page.secondsLeft === 0) {
                const wasBreak = page.onBreak;
                if (!wasBreak)
                    page.sessions++;
                Quickshell.execDetached(["ffplay", "-autoexit", "-nodisp", "-loglevel", "quiet", Quickshell.env("HOME") + "/.local/share/sidebar/mp3/ElevenLabs_Alarm_from_a_kitchen_timer_when_baking_time_is_over,_sharp_and_clear.mp3"]);
                Quickshell.execDetached(["notify-send", "-a", "Pomodoro", "-i", "alarm-symbolic", wasBreak ? "Break's over" : "Focus session done", wasBreak ? "Back to focus." : "Time for a break."]);
                page.setMode(!wasBreak);
            }
        }
    }

    Timer {
        interval: 30
        running: page.swRunning
        repeat: true
        onTriggered: page.swTime = page.swBase + (Date.now() - page.swStartedAt)
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 12

        Segmented {
            Layout.fillWidth: true
            options: ["Pomodoro", "Stopwatch"]
            currentIndex: page.mode
            onActivated: i => page.mode = i
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // -------------------------------------------------- pomodoro
            Item {
                anchors.fill: parent
                opacity: page.mode === 0 ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Theme.med } }

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 18

                    Item {
                        id: dial
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: 220
                        implicitHeight: 220

                        property bool editing: false
                        readonly property real progress: page.lapDuration > 0 ? page.secondsLeft / page.lapDuration : 0
                        readonly property real r: width / 2 - 6

                        Repeater {
                            model: 60

                            Item {
                                id: tick
                                required property int index
                                readonly property bool lit: index < Math.ceil(dial.progress * 60 - 0.001)
                                readonly property bool head: index === Math.ceil(dial.progress * 60 - 0.001) - 1
                                anchors.centerIn: parent
                                width: dial.width
                                height: dial.height
                                rotation: index * 6

                                Rectangle {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    y: 6
                                    width: tick.index % 5 === 0 ? 2 : 1
                                    height: tick.index % 15 === 0 ? 16 : tick.index % 5 === 0 ? 11 : 7
                                    color: tick.head && page.running ? Theme.paper : tick.lit ? page.phaseColor : Theme.ghost
                                    Behavior on color { ColorAnimation { duration: Theme.slow } }
                                }
                            }
                        }

                        // inner dotted orbit; one dot per elapsed minute
                        Repeater {
                            model: Math.min(60, Math.ceil(page.lapDuration / 60))

                            Rectangle {
                                required property int index
                                readonly property int total: Math.min(60, Math.ceil(page.lapDuration / 60))
                                readonly property real a: index / total * Math.PI * 2 - Math.PI / 2
                                readonly property bool spent: index < Math.floor((page.lapDuration - page.secondsLeft) / 60)
                                x: dial.width / 2 + Math.cos(a) * (dial.r - 26) - 1.5
                                y: dial.height / 2 + Math.sin(a) * (dial.r - 26) - 1.5
                                width: 3
                                height: 3
                                color: spent ? Theme.mute : Theme.ghost
                            }
                        }

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 4

                            Mono {
                                Layout.alignment: Qt.AlignHCenter
                                text: page.onBreak ? "Break" : "Focus"
                                color: page.phaseColor
                            }

                            Item {
                                Layout.alignment: Qt.AlignHCenter
                                implicitWidth: timeText.implicitWidth
                                implicitHeight: timeText.implicitHeight

                                Text {
                                    id: timeText
                                    visible: !dial.editing
                                    text: Theme.pad2(Math.floor(page.secondsLeft / 60)) + ":" + Theme.pad2(page.secondsLeft % 60)
                                    font.family: Theme.mono
                                    font.pixelSize: 44
                                    font.weight: Font.Light
                                    color: Theme.paper

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: page.running ? Qt.ArrowCursor : Qt.IBeamCursor
                                        onClicked: {
                                            if (!page.running) {
                                                dial.editing = true;
                                                minutesInput.text = String(Math.floor(page.lapDuration / 60));
                                                minutesInput.forceActiveFocus();
                                                minutesInput.selectAll();
                                            }
                                        }
                                    }
                                }

                                TextField {
                                    id: minutesInput
                                    anchors.centerIn: parent
                                    visible: dial.editing
                                    width: 110
                                    horizontalAlignment: Text.AlignHCenter
                                    font.family: Theme.mono
                                    font.pixelSize: 34
                                    color: Theme.paper
                                    validator: DoubleValidator { bottom: 0.1; top: 300; decimals: 2 }
                                    background: Rectangle {
                                        color: "transparent"
                                        border.width: 1
                                        border.color: Theme.accent
                                        radius: Theme.radius
                                    }
                                    onEditingFinished: {
                                        if (!dial.editing)
                                            return;
                                        dial.editing = false;
                                        // "25" is 25 minutes, "1.30" is 1 min 30 s
                                        const v = parseFloat(text);
                                        if (!isNaN(v) && v > 0) {
                                            const whole = Math.floor(v);
                                            const total = Math.round(whole * 60 + (v - whole) * 100);
                                            if (page.onBreak)
                                                page.breakTime = total;
                                            else
                                                page.focusTime = total;
                                            page.secondsLeft = total;
                                            page.lapDuration = total;
                                        }
                                    }
                                }
                            }

                            Mono {
                                Layout.alignment: Qt.AlignHCenter
                                text: dial.editing ? "minutes · enter" : page.running ? "ends " + Qt.formatTime(new Date(page.endsAt), "HH:mm") : "click to set"
                                caps: false
                                color: Theme.faint
                            }
                        }
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 8

                        Segmented {
                            implicitWidth: 130
                            options: ["Focus", "Break"]
                            accent: page.phaseColor
                            currentIndex: page.onBreak ? 1 : 0
                            onActivated: i => page.setMode(i === 1)
                        }
                        TickButton {
                            implicitWidth: 76
                            text: page.running ? "Pause" : page.secondsLeft === page.lapDuration ? "Start" : "Resume"
                            active: !page.running
                            onClicked: page.running = !page.running
                        }
                        TickButton {
                            text: "Reset"
                            enabledState: page.secondsLeft < page.lapDuration
                            onClicked: page.resetPomodoro()
                        }
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 8

                        Mono {
                            text: "Sessions"
                            color: Theme.faint
                        }
                        Row {
                            spacing: 3
                            Repeater {
                                model: Math.max(4, Math.ceil(page.sessions / 4) * 4)
                                Rectangle {
                                    required property int index
                                    width: 6
                                    height: 6
                                    color: index < page.sessions ? Theme.accent : "transparent"
                                    border.width: 1
                                    border.color: index < page.sessions ? Theme.accent : Theme.lineStrong
                                }
                            }
                        }
                        Mono {
                            text: Theme.pad2(page.sessions)
                            color: Theme.mute
                        }
                    }
                }
            }

            // -------------------------------------------------- stopwatch
            Item {
                anchors.fill: parent
                opacity: page.mode === 1 ? 1 : 0
                visible: opacity > 0
                Behavior on opacity { NumberAnimation { duration: Theme.med } }

                ColumnLayout {
                    anchors.fill: parent
                    spacing: 16

                    Item {
                        Layout.fillHeight: true
                        Layout.maximumHeight: laps.count > 0 ? 20 : Number.POSITIVE_INFINITY
                    }

                    Row {
                        Layout.alignment: Qt.AlignHCenter

                        Text {
                            id: swMain
                            text: page.formatMs(page.swTime, false)
                            font.family: Theme.mono
                            font.pixelSize: 52
                            font.weight: Font.Light
                            color: Theme.paper
                        }
                        Text {
                            anchors.baseline: swMain.baseline
                            text: "." + Theme.pad2(Math.floor(page.swTime / 10 % 100))
                            font.family: Theme.mono
                            font.pixelSize: 22
                            color: Theme.accent
                        }
                    }

                    // a sweeping seconds bar
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 8
                        Layout.leftMargin: 30
                        Layout.rightMargin: 30

                        Repeater {
                            model: 60
                            Rectangle {
                                required property int index
                                x: index / 59 * (parent.width - 1)
                                anchors.bottom: parent.bottom
                                width: 1
                                height: index % 5 === 0 ? 8 : 4
                                color: index <= Math.floor(page.swTime / 1000) % 60 && page.swTime > 0 ? Theme.paper : Theme.ghost
                            }
                        }
                    }

                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 8

                        TickButton {
                            implicitWidth: 86
                            text: page.swRunning ? "Pause" : page.swTime === 0 ? "Start" : "Resume"
                            active: !page.swRunning
                            onClicked: page.swRunning = !page.swRunning
                        }
                        TickButton {
                            implicitWidth: 86
                            text: page.swRunning ? "Lap" : "Reset"
                            enabledState: page.swTime > 0
                            onClicked: page.swRunning ? page.lap() : page.resetStopwatch()
                        }
                    }

                    ListView {
                        id: lapsView
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        model: laps

                        property real fastest: {
                            let m = Infinity;
                            for (let i = 0; i < laps.count; i++)
                                m = Math.min(m, laps.get(i).split);
                            return m;
                        }
                        property real slowest: {
                            let m = 0;
                            for (let i = 0; i < laps.count; i++)
                                m = Math.max(m, laps.get(i).split);
                            return m;
                        }

                        add: Transition {
                            NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 200 }
                        }
                        displaced: Transition {
                            NumberAnimation { property: "y"; duration: 200; easing.type: Easing.OutCubic }
                        }

                        delegate: Item {
                            id: lapRow
                            required property int number
                            required property real split
                            required property real total
                            readonly property bool compare: laps.count >= 3
                            readonly property color splitColor: compare && split === lapsView.fastest ? Theme.good : compare && split === lapsView.slowest ? Theme.bad : Theme.paper

                            width: ListView.view.width
                            height: 30

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 6
                                anchors.rightMargin: 6

                                Mono {
                                    text: "Lap " + Theme.pad2(lapRow.number)
                                    color: Theme.faint
                                    Layout.fillWidth: true
                                }
                                Mono {
                                    text: page.formatMs(lapRow.split, true)
                                    caps: false
                                    font.pixelSize: 12
                                    color: lapRow.splitColor
                                    Layout.preferredWidth: 100
                                    horizontalAlignment: Text.AlignRight
                                }
                                Mono {
                                    text: page.formatMs(lapRow.total, true)
                                    caps: false
                                    font.pixelSize: 12
                                    color: Theme.faint
                                    Layout.preferredWidth: 100
                                    horizontalAlignment: Text.AlignRight
                                }
                            }
                            Rule {
                                anchors.bottom: parent.bottom
                                width: parent.width
                            }
                        }
                    }
                }
            }
        }
    }
}
