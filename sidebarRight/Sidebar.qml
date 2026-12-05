pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import "."
import "components"
import "modules"

// The whole right sidebar: masthead, now playing, and a tabbed ledger.
//
// Keys (sidebar focused):
//   1-5 / PgUp PgDn   switch tab        Esc   close (or cancel an edit)
//   P , .             play/pause, prev, next
//   F                 fish behind the clock on/off
//   /                 search Spotify (the player card's second page)
//   per tab: Tasks N [ ] <- ->  ·  Agenda arrows T N V  ·  Focus Space R B L
//            Commits R  ·  Sea Space R <- ->
Item {
    id: sidebar

    property bool shown: false
    property int current: 0
    property int direction: 1
    readonly property var tabs: [
        { "key": "tasks", "label": "Tasks" },
        { "key": "agenda", "label": "Agenda" },
        { "key": "focus", "label": "Focus" },
        { "key": "commits", "label": "Commits" },
        { "key": "sea", "label": "Sea" }
    ]
    readonly property var pages: [tasks, agenda, focusPage, commits, sea]

    // corner ticks and catalogue labels draw in once the cards have faded up
    property real ticks: 0

    signal closeRequested()

    // Opening: the three cards fade up one after another, like lights coming on,
    // then their corner ticks draw in. No movement, only light.
    ParallelAnimation {
        id: fadeIn
        SequentialAnimation {
            PropertyAction { targets: [masthead, nowPlaying, main]; property: "opacity"; value: 0 }
            PropertyAction { target: sidebar; property: "ticks"; value: 0 }
            NumberAnimation { target: masthead; property: "opacity"; to: 1; duration: 620; easing.type: Easing.OutQuad }
        }
        SequentialAnimation {
            PauseAnimation { duration: 140 }
            NumberAnimation { target: nowPlaying; property: "opacity"; to: 1; duration: 620; easing.type: Easing.OutQuad }
        }
        SequentialAnimation {
            PauseAnimation { duration: 280 }
            NumberAnimation { target: main; property: "opacity"; to: 1; duration: 620; easing.type: Easing.OutQuad }
        }
        SequentialAnimation {
            PauseAnimation { duration: 620 }
            NumberAnimation { target: sidebar; property: "ticks"; to: 1; duration: 480; easing.type: Easing.OutCubic }
        }
    }

    function select(i) {
        const n = tabs.length;
        i = (i + n) % n;
        if (i === current)
            return;
        direction = i > current ? 1 : -1;
        current = i;
        sidebar.forceActiveFocus();
    }

    function selectKey(key) {
        const i = tabs.findIndex(t => t.key === key);
        if (i >= 0)
            select(i);
    }

    function badge(i) {
        switch (tabs[i].key) {
        case "tasks": return tasks.openCount;
        case "agenda": return agenda.todayEventCount;
        case "commits": return commits.gh.streak || 0;
        }
        return 0;
    }

    onShownChanged: {
        if (shown) {
            fadeIn.restart();
            nowPlaying.showPage(0);
            agenda.refresh();
            tasks.refresh();
            masthead.replay();
            sidebar.forceActiveFocus();
        }
    }

    focus: true
    Keys.onPressed: event => {
        const page = pages[current];
        if (event.key === Qt.Key_Escape) {
            if (!(page.handleKey && page.handleKey(event)))
                sidebar.closeRequested();
            event.accepted = true;
            return;
        }
        if (page.handleKey && page.handleKey(event)) {
            event.accepted = true;
            return;
        }
        if (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))
            return;
        if (event.key >= Qt.Key_1 && event.key < Qt.Key_1 + tabs.length) {
            select(event.key - Qt.Key_1);
        } else if (event.key === Qt.Key_PageDown || event.key === Qt.Key_Tab) {
            select(current + 1);
        } else if (event.key === Qt.Key_PageUp || event.key === Qt.Key_Backtab) {
            select(current - 1);
        } else if (event.key === Qt.Key_Slash) {
            nowPlaying.showPage(1);
        } else if (event.key === Qt.Key_F) {
            Settings.mastheadFish = !Settings.mastheadFish;
        } else if (event.key === Qt.Key_P) {
            nowPlaying.togglePlaying();
        } else if (event.key === Qt.Key_Period) {
            if (nowPlaying.player) nowPlaying.player.next();
        } else if (event.key === Qt.Key_Comma) {
            if (nowPlaying.player) nowPlaying.player.previous();
        } else {
            return;
        }
        event.accepted = true;
    }

    ColumnLayout {
        anchors.fill: parent
        spacing: 8

        Masthead {
            id: masthead
            Layout.fillWidth: true
            Layout.preferredHeight: 246
            active: sidebar.shown
            // the sea tab has its own school; let these two rest meanwhile
            artActive: sidebar.shown && sidebar.tabs[sidebar.current].key !== "sea"
            drawn: sidebar.ticks
        }

        NowPlaying {
            id: nowPlaying
            Layout.fillWidth: true
            Layout.preferredHeight: implicitHeight
            active: sidebar.shown
            drawn: sidebar.ticks
        }

        Panel {
            id: main
            Layout.fillWidth: true
            Layout.fillHeight: true
            drawn: sidebar.ticks

            // ------------------------------------------------ tab header
            Item {
                id: tabBar
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.leftMargin: Theme.pad
                anchors.rightMargin: Theme.pad
                anchors.topMargin: 12
                height: 34

                readonly property real slot: width / sidebar.tabs.length
                property real leftEdge: 0
                property real rightEdge: slot
                property int previous: 0

                function snap() {
                    leftEdge = sidebar.current * slot + 4;
                    rightEdge = (sidebar.current + 1) * slot - 4;
                }
                onSlotChanged: if (!stretch.running) snap()
                Component.onCompleted: snap()

                Connections {
                    target: sidebar
                    function onCurrentChanged() {
                        const right = sidebar.current > tabBar.previous;
                        tabBar.previous = sidebar.current;
                        lead.property = right ? "rightEdge" : "leftEdge";
                        lead.to = right ? (sidebar.current + 1) * tabBar.slot - 4 : sidebar.current * tabBar.slot + 4;
                        trail.property = right ? "leftEdge" : "rightEdge";
                        trail.to = right ? sidebar.current * tabBar.slot + 4 : (sidebar.current + 1) * tabBar.slot - 4;
                        stretch.restart();
                    }
                }

                ParallelAnimation {
                    id: stretch
                    NumberAnimation { id: lead; target: tabBar; duration: 180; easing.type: Easing.OutCubic }
                    NumberAnimation { id: trail; target: tabBar; duration: 380; easing.type: Easing.OutCubic }
                }

                Rectangle {
                    anchors.bottom: parent.bottom
                    width: parent.width
                    height: 1
                    color: Theme.line
                }
                Rectangle {
                    anchors.bottom: parent.bottom
                    x: tabBar.leftEdge
                    width: tabBar.rightEdge - tabBar.leftEdge
                    height: 2
                    color: Theme.accent
                }

                Row {
                    anchors.fill: parent

                    Repeater {
                        model: sidebar.tabs

                        Item {
                            id: tab
                            required property var modelData
                            required property int index
                            readonly property bool active: sidebar.current === index
                            readonly property int count: sidebar.badge(index)

                            width: tabBar.slot
                            height: tabBar.height

                            Column {
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.top: parent.top
                                spacing: 3

                                Row {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    spacing: 4
                                    Mono {
                                        text: Theme.pad2(tab.index + 1)
                                        font.pixelSize: 8
                                        color: tab.active ? Theme.accent : Theme.ghost
                                    }
                                    Mono {
                                        visible: tab.count > 0
                                        text: tab.count
                                        font.pixelSize: 8
                                        color: tab.active ? Theme.mute : Theme.faint
                                    }
                                    Rectangle {
                                        visible: tab.modelData.key === "focus" && focusPage.busy
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 4
                                        height: 4
                                        color: focusPage.onBreak ? Theme.calm : Theme.accent
                                        SequentialAnimation on opacity {
                                            running: focusPage.busy && sidebar.shown
                                            loops: Animation.Infinite
                                            NumberAnimation { to: 0.2; duration: 600 }
                                            NumberAnimation { to: 1; duration: 600 }
                                        }
                                    }
                                }
                                Mono {
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    text: tab.modelData.label
                                    font.pixelSize: 11
                                    color: tab.active ? Theme.paper : tabMouse.containsMouse ? Theme.mute : Theme.faint
                                    Behavior on color { ColorAnimation { duration: Theme.fast } }
                                }
                            }

                            MouseArea {
                                id: tabMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: sidebar.select(tab.index)
                            }
                        }
                    }
                }
            }

            // ------------------------------------------------ pages
            Item {
                id: stage
                anchors.fill: parent
                anchors.margins: Theme.pad
                anchors.topMargin: tabBar.height + 26
                clip: false

                PageSlot {
                    index: 0
                    TasksPage {
                        id: tasks
                        anchors.fill: parent
                        active: sidebar.shown && sidebar.current === 0
                    }
                }
                PageSlot {
                    index: 1
                    AgendaPage {
                        id: agenda
                        anchors.fill: parent
                        onTaskToggled: (uid, completed) => tasks.setTaskDone(uid, completed)
                    }
                }
                PageSlot { index: 2; FocusPage { id: focusPage; anchors.fill: parent } }
                PageSlot {
                    index: 3
                    CommitsPage {
                        id: commits
                        anchors.fill: parent
                        active: sidebar.shown && sidebar.current === 3
                    }
                }
                PageSlot {
                    index: 4
                    clip: true
                    SeaPage {
                        id: sea
                        anchors.fill: parent
                        active: sidebar.shown && sidebar.current === 4
                        musicPlaying: nowPlaying.playing
                        bass: nowPlaying.bass
                        treble: nowPlaying.treble
                    }
                }
            }
        }
    }

    // A page that fades and drifts in from the side it was approached from.
    component PageSlot: Item {
        id: slot

        required property int index
        readonly property bool current: sidebar.current === index
        default property alias content: holder.data

        anchors.fill: parent
        opacity: current ? 1 : 0
        visible: opacity > 0.01
        enabled: current
        z: current ? 1 : 0

        Behavior on opacity { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }

        transform: Translate { id: drift }

        onCurrentChanged: {
            if (current) {
                driftAnim.from = 18 * sidebar.direction;
                driftAnim.restart();
            }
        }

        NumberAnimation {
            id: driftAnim
            target: drift
            property: "x"
            to: 0
            duration: Theme.slow
            easing.type: Easing.OutCubic
        }

        Item {
            id: holder
            anchors.fill: parent
        }
    }
}
