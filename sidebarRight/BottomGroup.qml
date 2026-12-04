pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell.Io

Rectangle {
    id: root
    implicitWidth: parent.width
    implicitHeight: 20
    color: Qt.rgba(0, 0, 0, 0.9)
    radius: 15
    focus: true
    Layout.margins: 5

    property color colSurface: Qt.rgba(0, 0, 0, 0.9)
    property color colOnSurface: "#CDD6F4"
    property color colSubtext: "#A6ADC8"
    property color colLayer2: "#313244"
    property color colOnLayer2: "#CDD6F4"
    property color colPrimary: "#5d5fef" // this could work too:#89B4FA
    property color colOnPrimary: "white"
    property color colSecondaryContainer: "#45475A"
    property color colOnSecondaryContainer: "#CDD6F4"
    property color colErrorContainer: "black" // this #F38BA8 worked with #89B4FA
    property color colOnErrorContainer: "white" // #11111B

    // button colors
    property color btnColor: "white"
    property color btnColorHover: "#2ecc71"
    property color btnPressed: "gray"
    property color btnSelected: "#5d5fef"
    property color btnTextColor: "white"
    property color btnTextUnselectedColor: "#8f90a6"

    // two modes only; each keeps the length you last typed for it
    property int focusTime: 1500
    property int breakTime: 300
    property int pomodoroSecondsLeft: 1500
    property int pomodoroLapDuration: 1500
    property bool pomodoroRunning: false
    property bool pomodoroBreak: false
    property real pomodoroEndsAt: 0 // ms timestamp, only meaningful while running

    readonly property color colBreak: "#cba6f7" // catppuccin mauve, sits next to the indigo accent
    readonly property color phaseColor: pomodoroBreak ? colBreak : colPrimary
    readonly property color onPhaseColor: pomodoroBreak ? "#11111b" : colOnPrimary

    // stopwatch keeps wall-clock time so it doesn't drift like a 10ms Timer counter would
    property real stopwatchTime: 0 // elapsed ms
    property real stopwatchBase: 0 // ms accumulated before the current run
    property real stopwatchStartedAt: 0
    property bool stopwatchRunning: false
    property bool showTimeDialog: false

    onPomodoroRunningChanged: {
        if (pomodoroRunning)
            pomodoroEndsAt = Date.now() + pomodoroSecondsLeft * 1000;
    }

    onStopwatchRunningChanged: {
        if (stopwatchRunning) {
            stopwatchStartedAt = Date.now();
        } else {
            stopwatchBase = stopwatchBase + (Date.now() - stopwatchStartedAt);
            stopwatchTime = stopwatchBase;
        }
    }

    function setMode(isBreak) {
        pomodoroRunning = false;
        pomodoroBreak = isBreak;
        pomodoroLapDuration = isBreak ? breakTime : focusTime;
        pomodoroSecondsLeft = pomodoroLapDuration;
    }

    function resetPomodoro() {
        pomodoroRunning = false;
        pomodoroSecondsLeft = pomodoroLapDuration;
    }

    function resetStopwatch() {
        stopwatchRunning = false;
        stopwatchBase = 0;
        stopwatchTime = 0;
        lapsModel.clear();
    }

    function lap() {
        if (!stopwatchRunning)
            return;
        const total = stopwatchTime;
        const previous = lapsModel.count > 0 ? lapsModel.get(0).total : 0;
        lapsModel.insert(0, { "number": lapsModel.count + 1, "split": total - previous, "total": total });
    }

    // ms -> "mm:ss" (or "h:mm:ss"), optionally with ".cc"
    function formatMs(ms, withCs) {
        const t = Math.floor(ms / 10);
        const cs = t % 100;
        const sec = Math.floor(t / 100) % 60;
        const min = Math.floor(t / 6000) % 60;
        const h = Math.floor(t / 360000);
        let out = (h > 0 ? h + ":" : "") + min.toString().padStart(2, '0') + ":" + sec.toString().padStart(2, '0');
        return withCs ? out + "." + cs.toString().padStart(2, '0') : out;
    }

    ListModel {
        id: lapsModel
    }

    Process {
        id: endSound

        function playSound() {
            command = ["ffplay", "/home/andrei/.local/share/sidebar/mp3/ElevenLabs_Alarm_from_a_kitchen_timer_when_baking_time_is_over,_sharp_and_clear.mp3", "-autoexit", "-nodisp"];
            running = true;
        }
    }

    Process {
        id: notifier

        function send(title, body) {
            command = ["notify-send", "-a", "Pomodoro", "-i", "alarm-symbolic", title, body];
            running = true;
        }
    }

    Timer {
        id: pomodoroTimerInternal
        interval: 250
        running: root.pomodoroRunning
        repeat: true
        onTriggered: {
            root.pomodoroSecondsLeft = Math.max(0, Math.ceil((root.pomodoroEndsAt - Date.now()) / 1000));
            if (root.pomodoroSecondsLeft === 0) {
                const wasBreak = root.pomodoroBreak;
                endSound.playSound();
                notifier.send(wasBreak ? "Break's over" : "Focus session done", wasBreak ? "Back to focus." : "Time for a break.");
                root.setMode(!wasBreak); // ready, not started
            }
        }
    }

    Timer {
        id: stopwatchTimerInternal
        interval: 30
        running: root.stopwatchRunning
        repeat: true
        onTriggered: root.stopwatchTime = root.stopwatchBase + (Date.now() - root.stopwatchStartedAt)
    }

    // keybindings
    Keys.onPressed: event => {
        if ((event.key === Qt.Key_PageDown || event.key === Qt.Key_PageUp) && event.modifiers === Qt.NoModifier) {
            if (event.key === Qt.Key_PageDown) {
                tabBar.currentIndex = (tabBar.currentIndex + 1) % 2;
            } else if (event.key === Qt.Key_PageUp) {
                tabBar.currentIndex = (tabBar.currentIndex - 1 + 2) % 2;
            }
            event.accepted = true;
        } else if (event.key === Qt.Key_Space || event.key === Qt.Key_S) {
            if (tabBar.currentIndex === 0)
                root.pomodoroRunning = !root.pomodoroRunning;
            else
                root.stopwatchRunning = !root.stopwatchRunning;
            event.accepted = true;
        } else if (event.key === Qt.Key_R) {
            if (tabBar.currentIndex === 0)
                root.resetPomodoro();
            else
                root.resetStopwatch();
            event.accepted = true;
        } else if (event.key === Qt.Key_L && tabBar.currentIndex === 1) {
            root.lap();
            event.accepted = true;
        } else if (event.key === Qt.Key_Escape) {
            if (timeInput.activeFocus) {
                root.forceActiveFocus();
                pomodoroItem.isEditing = false;
                event.accepted = true;
            }
        }
    }

    TapHandler {
        onTapped: {
            if (timeInput.activeFocus) {
                root.forceActiveFocus();
            }
        }
    }

    // main laoyout
    ColumnLayout {
        anchors.fill: parent
        spacing: 0

        Item {
            Layout.fillWidth: true
            Layout.bottomMargin: 25
            Layout.topMargin: 5
            Layout.leftMargin: 5
            Layout.rightMargin: 5

            TabBar {
                id: tabBar
                anchors.fill: parent
                currentIndex: swipeView.currentIndex
                background: Rectangle {
                    topLeftRadius: 15
                }

                TabButton {
                    id: tabBtn1
                    implicitHeight: 30
                    text: "Pomodoro"

                    contentItem: Text {
                        text: tabBtn1.text
                        color: tabBar.currentIndex === 0 ? root.btnTextColor : root.btnTextUnselectedColor
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        font.pixelSize: 16

                        Behavior on color {
                            ColorAnimation {
                                duration: 100
                            }
                        }
                    }

                    background: Rectangle {
                        radius: 15
                        color: "transparent" // tabBar.currentIndex === 0 ? "transparent" : "black"

                        Behavior on color {
                            ColorAnimation {
                                duration: 150
                            }
                        }
                    }
                }

                TabButton {
                    id: tabBtn2
                    text: "Stopwatch"
                    implicitHeight: 30

                    contentItem: Text {
                        text: tabBtn2.text
                        color: tabBar.currentIndex === 1 ? root.btnTextColor : root.btnTextUnselectedColor
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        font.pixelSize: 16

                        Behavior on color {
                            ColorAnimation {
                                duration: 150
                            }
                        }
                    }

                    background: Rectangle {
                        radius: 15
                        color: "transparent" // tabBar.currentIndex === 1 ? "transparent" : "black"

                        Behavior on color {
                            ColorAnimation {
                                duration: 150
                            }
                        }
                    }
                }
            }

            Rectangle {
                id: movingBg
                radius: 15
                color: root.btnSelected
                z: -1
                width: tabBtn1.width
                height: tabBtn1.height
                y: 0

                states: [
                    State {
                        name: "tab0"
                        when: tabBar.currentIndex === 0
                        PropertyChanges {
                            target: movingBg
                            x: tabBtn1.x
                            width: tabBtn1.width
                        }
                    },
                    State {
                        name: "tab1"
                        when: tabBar.currentIndex === 1
                        PropertyChanges {
                            target: movingBg
                            x: tabBtn2.x
                            width: tabBtn2.width
                        }
                    }
                ]

                transitions: [
                    Transition {
                        from: "tab0"
                        to: "tab1"
                        SequentialAnimation {
                            NumberAnimation {
                                target: movingBg
                                property: "width"
                                to: (tabBtn2.x - tabBtn1.x) + tabBtn2.width
                                duration: 150
                                easing.type: Easing.OutQuad
                            }

                            ParallelAnimation {
                                NumberAnimation {
                                    target: movingBg
                                    property: "x"
                                    to: tabBtn2.x
                                    duration: 200
                                    easing.type: Easing.OutBack
                                }
                                NumberAnimation {
                                    target: movingBg
                                    property: "width"
                                    to: tabBtn2.width
                                    duration: 200
                                    easing.type: Easing.OutBack
                                }
                            }
                        }
                    },
                    Transition {
                        from: "tab1"
                        to: "tab0"
                        SequentialAnimation {
                            ParallelAnimation {
                                NumberAnimation {
                                    target: movingBg
                                    property: "x"
                                    to: tabBtn1.x
                                    duration: 150
                                    easing.type: Easing.OutQuad
                                }
                                NumberAnimation {
                                    target: movingBg
                                    property: "width"
                                    to: (tabBtn2.x - tabBtn1.x) + tabBtn2.width
                                    duration: 150
                                    easing.type: Easing.OutQuad
                                }
                            }
                            NumberAnimation {
                                target: movingBg
                                property: "width"
                                to: tabBtn1.width
                                duration: 200
                                easing.type: Easing.OutBack
                            }
                        }
                    }
                ]
            }
        }

        SwipeView {
            id: swipeView
            Layout.topMargin: 10
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            currentIndex: tabBar.currentIndex

            // ==========================================
            // pomodoro
            // ==========================================
            Item {
                id: pomodoroTab

                TapHandler {
                    onTapped: {
                        if (timeInput.activeFocus) {
                            root.forceActiveFocus();
                        }
                    }
                }

                ColumnLayout {
                    anchors.centerIn: parent
                    spacing: 30

                    Item {
                        Layout.alignment: Qt.AlignHCenter
                        implicitWidth: 200
                        implicitHeight: 200

                        Shape {
                            id: ring

                            property real progress: root.pomodoroLapDuration > 0 ? (root.pomodoroSecondsLeft / root.pomodoroLapDuration) : 0
                            readonly property real r: width / 2 - 8

                            anchors.fill: parent
                            preferredRendererType: Shape.CurveRenderer

                            // ticks once a second; animate between ticks so the arc moves smoothly
                            Behavior on progress {
                                NumberAnimation { duration: 1000; easing.type: Easing.Linear }
                            }

                            ShapePath {
                                strokeColor: root.colLayer2
                                strokeWidth: 8
                                fillColor: "transparent"

                                PathAngleArc {
                                    centerX: ring.width / 2
                                    centerY: ring.height / 2
                                    radiusX: ring.r
                                    radiusY: ring.r
                                    startAngle: 0
                                    sweepAngle: 360
                                }
                            }

                            ShapePath {
                                strokeColor: ring.progress > 0.001 ? ringColor.color : "transparent"
                                strokeWidth: 8
                                fillColor: "transparent"
                                capStyle: ShapePath.RoundCap

                                PathAngleArc {
                                    centerX: ring.width / 2
                                    centerY: ring.height / 2
                                    radiusX: ring.r
                                    radiusY: ring.r
                                    startAngle: -90
                                    sweepAngle: 360 * ring.progress
                                }
                            }

                            // animated copy of the phase colour
                            QtObject {
                                id: ringColor
                                property color color: root.phaseColor
                                Behavior on color {
                                    ColorAnimation { duration: 400 }
                                }
                            }
                        }

                        ColumnLayout {
                            anchors.centerIn: parent
                            spacing: 0

                            Item {
                                id: pomodoroItem
                                Layout.alignment: Qt.AlignHCenter
                                implicitWidth: timeText.implicitWidth
                                implicitHeight: timeText.implicitHeight

                                property bool isEditing: false

                                Text {
                                    id: timeText
                                    Layout.alignment: Qt.AlignHCenter
                                    visible: !parent.isEditing
                                    text: {
                                        let minutes = Math.floor(root.pomodoroSecondsLeft / 60).toString().padStart(2, '0');
                                        let seconds = Math.floor(root.pomodoroSecondsLeft % 60).toString().padStart(2, '0');
                                        return `${minutes}:${seconds}`;
                                    }
                                    font.pixelSize: 40
                                    color: root.colOnSurface

                                    MouseArea {
                                        anchors.fill: parent
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            if (!root.pomodoroRunning) {
                                                parent.parent.isEditing = true;
                                                timeInput.forceActiveFocus();
                                            }
                                        }
                                    }
                                }

                                TextField {
                                    id: timeInput
                                    Layout.alignment: Qt.AlignHCenter
                                    visible: parent.isEditing

                                    font.pixelSize: 30
                                    color: root.colOnSurface
                                    text: Math.floor(root.pomodoroSecondsLeft / 60).toString().padStart(2, '0')

                                    background: Rectangle {
                                        radius: 8
                                        color: "transparent"
                                        border.color: root.colOnSurface
                                        implicitHeight: timeText.implicitHeight - 30
                                        implicitWidth: timeText.implicitWidth
                                    }

                                    validator: DoubleValidator {
                                        bottom: 0.01
                                        top: 300.00
                                        decimals: 2
                                    }

                                    onEditingFinished: {
                                        parent.isEditing = false;
                                        let newTime = parseFloat(text);
                                        let intTime = parseInt(text);
                                        let seconds = newTime - intTime;
                                        if (!isNaN(newTime)) {
                                            // applies to whichever mode is showing
                                            let total = (newTime - seconds) * 60 + seconds * 100;
                                            if (root.pomodoroBreak)
                                                root.breakTime = total;
                                            else
                                                root.focusTime = total;
                                            root.pomodoroSecondsLeft = total;
                                            root.pomodoroLapDuration = total;
                                        }
                                    }
                                }
                            }

                            // Focus / Break switch
                            Item {
                                id: modeSwitch
                                Layout.alignment: Qt.AlignHCenter
                                Layout.topMargin: 6
                                implicitWidth: 112
                                implicitHeight: 24

                                Rectangle {
                                    anchors.fill: parent
                                    radius: height / 2
                                    color: root.colLayer2
                                    opacity: 0.6
                                }

                                Rectangle {
                                    id: modeThumb
                                    width: parent.width / 2
                                    height: parent.height
                                    radius: height / 2
                                    x: root.pomodoroBreak ? parent.width / 2 : 0
                                    color: Qt.alpha(ringColor.color, 0.25)
                                    border.width: 1
                                    border.color: Qt.alpha(ringColor.color, 0.6)

                                    Behavior on x {
                                        NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                                    }
                                }

                                Row {
                                    anchors.fill: parent

                                    Repeater {
                                        model: ["Focus", "Break"]

                                        Item {
                                            id: modeOption
                                            required property string modelData
                                            required property int index
                                            readonly property bool active: (index === 1) === root.pomodoroBreak

                                            width: modeSwitch.width / 2
                                            height: modeSwitch.height

                                            Text {
                                                anchors.centerIn: parent
                                                text: modeOption.modelData
                                                font.pixelSize: 12
                                                font.weight: modeOption.active ? Font.DemiBold : Font.Normal
                                                color: modeOption.active ? root.colOnSurface : root.colSubtext

                                                Behavior on color {
                                                    ColorAnimation { duration: 200 }
                                                }
                                            }

                                            MouseArea {
                                                anchors.fill: parent
                                                cursorShape: Qt.PointingHandCursor
                                                onClicked: {
                                                    if (!modeOption.active)
                                                        root.setMode(modeOption.index === 1);
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }

                        // Rectangle {
                        //     radius: 18
                        //     color: root.colLayer2
                        //     anchors {
                        //         right: parent.right
                        //         bottom: parent.bottom
                        //     }
                        //     width: 36
                        //     height: 36
                        //
                        //     Text {
                        //         anchors.centerIn: parent
                        //         color: root.colOnLayer2
                        //         text: root.pomodoroCycle
                        //     }
                        // }
                    }

                    // pomodoro buttons
                    RowLayout {
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 10

                        Button {
                            id: pomodoroBtn
                            implicitHeight: 35
                            implicitWidth: 90
                            contentItem: Text {
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: root.pomodoroRunning ? "Pause" : (root.pomodoroSecondsLeft === root.pomodoroLapDuration) ? "Start" : "Resume"
                                color: root.pomodoroRunning ? root.colOnSecondaryContainer : root.onPhaseColor
                                font.pixelSize: 16
                            }
                            background: Rectangle {
                                color: parent.down ? Qt.darker(root.pomodoroRunning ? root.colSecondaryContainer : ringColor.color, 1.2) : (root.pomodoroRunning ? root.colSecondaryContainer : ringColor.color)
                                radius: 8
                            }
                            onClicked: root.pomodoroRunning = !root.pomodoroRunning
                        }

                        Button {
                            implicitHeight: 35
                            implicitWidth: 90
                            enabled: root.pomodoroSecondsLeft < root.pomodoroLapDuration
                            contentItem: Text {
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: "Reset"
                                color: root.colOnErrorContainer
                                font.pixelSize: 16
                                opacity: parent.enabled ? 1.0 : 0.5
                            }
                            background: Rectangle {
                                color: parent.down ? Qt.darker(root.colErrorContainer, 1.2) : root.colErrorContainer
                                radius: 8
                                opacity: parent.enabled ? 1.0 : 0.5
                            }
                            onClicked: root.resetPomodoro()
                        }

                    }
                }
            }

            // modal for the time

            // Item {
            //     anchors.fill: parent
            //     z: 999
            //     visible: opacity > 0
            //     opacity: root.showTimeDialog ? 1 : 0
            //     id: modalItem
            //
            //     Behavior on opacity {
            //         NumberAnimation {
            //             duration: 200
            //             easing.type: Easing.InOutQuad
            //         }
            //     }
            //
            //     onVisibleChanged: {
            //         if (visible) {
            //             timeInput.forceActiveFocus();
            //         } else {
            //             timeInput.text = "";
            //             root.forceActiveFocus();
            //         }
            //     }
            //
            //     Rectangle {
            //         radius: 15
            //         anchors.fill: parent
            //         color: "#80000000"
            //         MouseArea {
            //             anchors.fill: parent
            //             hoverEnabled: true
            //             onClicked: root.showTimeDialog = false
            //         }
            //     }
            //
            //     // dialog box
            //     Rectangle {
            //         id: dialogBox
            //         anchors.centerIn: parent
            //         width: 400
            //         implicitHeight: 100
            //         color: "white"
            //         radius: 8
            //
            //         MouseArea {
            //             anchors.fill: parent
            //         }
            //
            //
            //
            //     }
            // }
            //

            // ==========================================
            // stopwatch
            // ==========================================
            Item {
                id: stopwatchTab

                ColumnLayout {
                    anchors {
                        fill: parent
                        topMargin: 8
                        leftMargin: 16
                        rightMargin: 16
                        bottomMargin: 12
                    }
                    spacing: 20

                    // keeps time + buttons centred until there are laps, then shifts them up
                    Item {
                        Layout.fillHeight: true
                        Layout.maximumHeight: lapsModel.count > 0 ? 24 : Number.POSITIVE_INFINITY
                    }

                    Row {
                        id: elapsedIndicator
                        Layout.alignment: Qt.AlignHCenter

                        Text {
                            id: stopwatchMain
                            font.pixelSize: 40
                            color: root.colOnSurface
                            text: root.formatMs(root.stopwatchTime, false)
                        }

                        Text {
                            anchors.baseline: stopwatchMain.baseline
                            font.pixelSize: 22
                            color: root.colSubtext
                            text: "." + Math.floor(root.stopwatchTime / 10 % 100).toString().padStart(2, '0')
                        }
                    }

                    RowLayout {
                        id: controlButtons
                        Layout.alignment: Qt.AlignHCenter
                        spacing: 10

                        Button {
                            implicitHeight: 35
                            implicitWidth: 90
                            contentItem: Text {
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                font.pixelSize: 16
                                color: root.stopwatchRunning ? root.colOnSecondaryContainer : root.colOnPrimary
                                text: root.stopwatchRunning ? "Pause" : root.stopwatchTime === 0 ? "Start" : "Resume"
                            }
                            background: Rectangle {
                                radius: 8
                                color: parent.down ? Qt.darker(root.stopwatchRunning ? root.colSecondaryContainer : root.colPrimary, 1.2) : (root.stopwatchRunning ? root.colSecondaryContainer : root.colPrimary)
                            }
                            onClicked: root.stopwatchRunning = !root.stopwatchRunning
                        }

                        // "Lap" while running, "Reset" while paused
                        Button {
                            implicitHeight: 35
                            implicitWidth: 90
                            enabled: root.stopwatchTime > 0

                            contentItem: Text {
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                font.pixelSize: 16
                                text: root.stopwatchRunning ? "Lap" : "Reset"
                                color: root.colOnErrorContainer
                                opacity: parent.enabled ? 1.0 : 0.5
                            }
                            background: Rectangle {
                                radius: 8
                                color: parent.down ? Qt.darker(root.colErrorContainer, 1.2) : root.colErrorContainer
                                opacity: parent.enabled ? 1.0 : 0.5
                            }
                            onClicked: root.stopwatchRunning ? root.lap() : root.resetStopwatch()
                        }
                    }

                    ListView {
                        id: lapsView

                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        clip: true
                        spacing: 2
                        model: lapsModel

                        // highlight fastest/slowest once there are enough laps to compare
                        property real fastest: {
                            let m = Infinity;
                            for (let i = 0; i < lapsModel.count; i++)
                                m = Math.min(m, lapsModel.get(i).split);
                            return m;
                        }
                        property real slowest: {
                            let m = 0;
                            for (let i = 0; i < lapsModel.count; i++)
                                m = Math.max(m, lapsModel.get(i).split);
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
                            required property int index

                            readonly property bool compare: lapsModel.count >= 3
                            readonly property color splitColor: compare && split === lapsView.fastest ? "#89b4fa" : compare && split === lapsView.slowest ? "#f38ba8" : root.colOnSurface

                            width: ListView.view.width
                            height: 30

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 8
                                anchors.rightMargin: 8

                                Text {
                                    text: "Lap " + lapRow.number
                                    font.pixelSize: 14
                                    color: root.colSubtext
                                    Layout.fillWidth: true
                                }
                                Text {
                                    text: root.formatMs(lapRow.split, true)
                                    font.pixelSize: 14
                                    font.family: "monospace"
                                    color: lapRow.splitColor
                                    Layout.preferredWidth: 100
                                    horizontalAlignment: Text.AlignRight
                                }
                                Text {
                                    text: root.formatMs(lapRow.total, true)
                                    font.pixelSize: 14
                                    font.family: "monospace"
                                    color: root.colSubtext
                                    Layout.preferredWidth: 100
                                    horizontalAlignment: Text.AlignRight
                                }
                            }

                            Rectangle {
                                anchors.bottom: parent.bottom
                                anchors.left: parent.left
                                anchors.right: parent.right
                                height: 1
                                color: root.colLayer2
                                visible: lapRow.index < lapsModel.count - 1
                            }
                        }

                        ScrollBar.vertical: ScrollBar {
                            policy: ScrollBar.AsNeeded
                        }
                    }
                }
            }
        }
    }
}
