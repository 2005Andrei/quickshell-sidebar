pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."
import "../components"
import "../art"

// Task lists backed by scripts/taskUtil/sync-tasks (~/.local/share/tasks).
// A ledger: hairline rows, square checks, and a + in the corner that opens a
// composer. The two fish from the masthead swim along the bottom, and an
// empty list shows a wire ring that moves with the music.
Item {
    id: page

    readonly property string dataDir: Quickshell.env("HOME") + "/.local/share/tasks"
    readonly property string syncTasks: Quickshell.shellDir + "/scripts/taskUtil/sync-tasks"

    property var lists: []
    property var allTasks: []
    property string listUid: ""
    property int view: 0            // 0 open, 1 done
    property int openCount: 0
    property int doneCount: 0
    // the sidebar is open on this tab
    property bool active: false
    // music, for the resonance ring in the empty state (set by the sidebar)
    property bool musicPlaying: false
    property real bass: 0
    property real treble: 0
    // the composer is open (the + in the corner was pressed, or N)
    property bool composing: false

    function openComposer() {
        composing = true;
        composer.forceActiveFocus();
    }

    function closeComposer() {
        composer.text = "";
        composing = false;
        page.forceActiveFocus();
    }

    // ------------------------------------------------------------ data
    function refresh() {
        tasksFile.reload();
        loadTasks();
    }

    function loadLists() {
        try {
            lists = JSON.parse(listsFile.text()).map(l => ({ "name": l.name.replace(/\.tl$/, ""), "uid": l.uid }));
        } catch (e) {
            lists = [];
        }
        if (listUid === "" || !lists.some(l => l.uid === listUid)) {
            const preferred = lists.find(l => l.name === "task");
            listUid = preferred ? preferred.uid : (lists.length ? lists[0].uid : "");
        }
        loadTasks();
    }

    function loadTasks() {
        try {
            allTasks = JSON.parse(tasksFile.text());
        } catch (e) {
            allTasks = [];
        }
        todoModel.clear();
        for (const t of allTasks)
            if (t.list_uid === listUid && !t.deleted)
                todoModel.append({ "description": t.text, "uid": t.uid, "done": !!t.completed });
        updateCounts();
    }

    function openIn(uid) {
        let n = 0;
        for (const t of allTasks)
            if (t.list_uid === uid && !t.deleted && !t.completed)
                n++;
        return n;
    }

    function updateCounts() {
        let o = 0, d = 0;
        for (let i = 0; i < todoModel.count; i++)
            todoModel.get(i).done ? d++ : o++;
        openCount = o;
        doneCount = d;
    }

    function setTaskDone(uid, done) {
        for (let i = 0; i < todoModel.count; i++)
            if (todoModel.get(i).uid === uid) {
                todoModel.setProperty(i, "done", done);
                break;
            }
        for (const t of allTasks)
            if (t.uid === uid)
                t.completed = done;
        allTasks = allTasks.slice();
        updateCounts();
    }

    function selectList(uid) {
        if (uid === listUid)
            return;
        listUid = uid;
        tasksFile.reload();
        loadTasks();
        listIntro.restart();
    }

    function setView(v) {
        if (v === view)
            return;
        listSlide.from = v > view ? 24 : -24;
        view = v;
        listIntro.restart();
    }

    function addTask() {
        const text = composer.text.trim();
        if (!text || !listUid)
            return;
        todoModel.insert(0, { "description": text, "uid": "pending", "done": false });
        allTasks = allTasks.concat([{ "text": text, "list_uid": listUid, "uid": "pending", "completed": false, "deleted": false }]);
        updateCounts();
        setView(0);
        adder.command = [syncTasks, "--add", text, "--list", listUid];
        adder.running = true;
        composer.text = "";
    }

    function complete(uid) {
        Quickshell.execDetached([syncTasks, "--complete", uid]);
    }

    function remove(index, uid) {
        todoModel.remove(index);
        allTasks = allTasks.filter(t => t.uid !== uid);
        updateCounts();
        Quickshell.execDetached([syncTasks, "--delete", uid]);
    }

    function flyToDone(fromItem) {
        const from = fromItem.mapToItem(page, fromItem.width / 2, fromItem.height / 2);
        const to = viewSwitch.mapToItem(page, viewSwitch.width * 0.75, viewSwitch.height / 2);
        flyDot.x = from.x - flyDot.width / 2;
        flyDot.y = from.y - flyDot.height / 2;
        flyX.to = to.x - flyDot.width / 2;
        flyY.to = to.y - flyDot.height / 2;
        flyAnim.restart();
    }

    function handleKey(event) {
        if (composer.activeFocus) {
            if (event.key === Qt.Key_Escape) {
                closeComposer();
                return true;
            }
            return false;
        }
        switch (event.key) {
        case Qt.Key_N:
        case Qt.Key_A:
            openComposer();
            return true;
        case Qt.Key_Left:
            setView(0);
            return true;
        case Qt.Key_Right:
            setView(1);
            return true;
        case Qt.Key_BracketLeft:
        case Qt.Key_BracketRight: {
            const i = lists.findIndex(l => l.uid === listUid);
            const n = lists.length;
            if (n)
                selectList(lists[(i + (event.key === Qt.Key_BracketRight ? 1 : n - 1)) % n].uid);
            return true;
        }
        }
        return false;
    }

    Component.onCompleted: loadLists()

    FileView {
        id: listsFile
        path: page.dataDir + "/lists.json"
        watchChanges: true
        blockLoading: true
        onFileChanged: {
            reload();
            page.loadLists();
        }
    }

    FileView {
        id: tasksFile
        path: page.dataDir + "/tasks.json"
        blockLoading: true
    }

    Process {
        id: adder
        stdout: StdioCollector {
            onStreamFinished: {
                const uid = this.text.trim();
                for (let i = 0; i < todoModel.count; i++)
                    if (todoModel.get(i).uid === "pending") {
                        todoModel.setProperty(i, "uid", uid);
                        break;
                    }
                for (const t of page.allTasks)
                    if (t.uid === "pending") {
                        t.uid = uid;
                        break;
                    }
            }
        }
    }

    ListModel {
        id: todoModel
    }

    // ------------------------------------------------------------ layout
    ColumnLayout {
        anchors.fill: parent
        spacing: 10

        // list picker
        Flickable {
            Layout.fillWidth: true
            Layout.preferredHeight: 24
            contentWidth: chips.implicitWidth
            boundsBehavior: Flickable.StopAtBounds
            clip: true

            Row {
                id: chips
                spacing: 16

                Repeater {
                    model: page.lists

                    Item {
                        id: chip
                        required property var modelData
                        readonly property bool active: modelData.uid === page.listUid
                        readonly property int open: page.openIn(modelData.uid)

                        width: chipRow.implicitWidth
                        height: 24

                        Row {
                            id: chipRow
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 5

                            Mono {
                                text: chip.modelData.name
                                color: chip.active ? Theme.paper : chipMouse.containsMouse ? Theme.mute : Theme.faint
                                font.pixelSize: 11
                                Behavior on color { ColorAnimation { duration: Theme.fast } }
                            }
                            Mono {
                                visible: chip.open > 0
                                text: chip.open
                                font.pixelSize: 9
                                color: chip.active ? Theme.accent : Theme.ghost
                            }
                        }

                        Rectangle {
                            anchors.bottom: parent.bottom
                            width: chip.active ? parent.width : 0
                            height: 1
                            color: Theme.accent
                            Behavior on width { NumberAnimation { duration: Theme.med; easing.type: Easing.OutCubic } }
                        }

                        MouseArea {
                            id: chipMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: page.selectList(chip.modelData.uid)
                        }
                    }
                }
            }
        }

        Segmented {
            id: viewSwitch
            Layout.fillWidth: true
            options: [{ "label": "Open", "count": page.openCount }, { "label": "Done", "count": page.doneCount }]
            currentIndex: page.view
            onActivated: i => page.setView(i)
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            // the fish, low and quiet, under the list
            Item {
                id: shoal
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                anchors.leftMargin: -Theme.pad + 1
                anchors.rightMargin: -Theme.pad + 1
                height: Math.min(parent.height * 0.45, 170)
                opacity: Settings.tasksFish ? 1 : 0
                visible: opacity > 0.01
                Behavior on opacity { NumberAnimation { duration: Theme.slow } }

                SpaceFish {
                    anchors.fill: parent
                    active: page.active && Theme.artMotion && Settings.tasksFish
                    detail: 0.7
                    fps: 24
                    stars: false
                    tint: Theme.subtext1
                    opacity: 0.5
                }
                // fade them out toward the list
                Rectangle {
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.top: parent.top
                    height: parent.height * 0.6
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Theme.crust }
                        GradientStop { position: 1.0; color: Qt.alpha(Theme.crust, 0) }
                    }
                }
            }

            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.verticalCenter: parent.verticalCenter
                anchors.verticalCenterOffset: -40
                spacing: 8
                visible: (page.view === 0 ? page.openCount : page.doneCount) === 0
                opacity: 0.9

                Resonance {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: page.width
                    height: 190
                    active: page.active && Theme.artMotion
                    live: page.musicPlaying
                    bass: page.bass
                    treble: page.treble
                }

                Mono {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: page.view === 0 ? "00 open" : "00 done"
                    color: Theme.ghost
                    font.pixelSize: 28
                }
                Sans {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: page.view === 0 ? "You should get to work" : "You haven't finished anything young blood"
                    color: Theme.faint
                    font.pixelSize: 13
                }
            }

            ListView {
                id: taskList
                anchors.fill: parent
                clip: true
                model: todoModel
                boundsBehavior: Flickable.StopAtBounds
                // room for the + in the corner
                bottomMargin: 44
                transform: Translate { id: listShift }

                ParallelAnimation {
                    id: listIntro
                    NumberAnimation { id: listSlide; target: listShift; property: "x"; from: 24; to: 0; duration: Theme.med; easing.type: Easing.OutCubic }
                    NumberAnimation { target: taskList; property: "opacity"; from: 0.15; to: 1; duration: 220 }
                }

                add: Transition {
                    NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 200 }
                    NumberAnimation { property: "x"; from: -16; to: 0; duration: Theme.med; easing.type: Easing.OutCubic }
                }
                remove: Transition {
                    NumberAnimation { property: "opacity"; to: 0; duration: 150 }
                    NumberAnimation { property: "x"; to: 30; duration: 150; easing.type: Easing.InQuad }
                }
                displaced: Transition {
                    NumberAnimation { property: "y"; duration: 220; easing.type: Easing.OutCubic }
                }

                delegate: TaskRow {}

                ScrollBar.vertical: ScrollBar {
                    policy: ScrollBar.AsNeeded
                    width: 3
                    contentItem: Rectangle { color: Theme.lineStrong }
                }
            }
        }

    }

    // ------------------------------------------------------------ add a task
    // A square + in the bottom corner. Pressed (or N), it opens leftward into a
    // one-line composer; Enter adds and stays open for the next, Esc or
    // clicking away closes it.
    Rectangle {
        id: adderBox
        z: 50
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 2
        height: 36
        width: page.composing ? page.width : 36
        radius: Theme.radius
        color: page.composing ? Theme.crust : plusMouse.containsMouse ? Theme.accentSoft : Qt.alpha(Theme.crust, 0.85)
        border.width: 1
        border.color: page.composing ? Theme.lineStrong : plusMouse.containsMouse ? Theme.accent : Theme.line
        clip: true

        Behavior on width { NumberAnimation { duration: 320; easing.type: Easing.OutCubic } }
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        Behavior on border.color { ColorAnimation { duration: Theme.fast } }

        // accent edge while typing
        Rectangle {
            width: 2
            height: parent.height
            color: Theme.accent
            opacity: page.composing ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: Theme.fast } }
        }

        TextField {
            id: composer
            anchors.left: parent.left
            anchors.right: hint.left
            anchors.verticalCenter: parent.verticalCenter
            anchors.leftMargin: 14
            anchors.rightMargin: 8
            enabled: page.composing
            opacity: page.composing ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 200 } }
            background: null
            padding: 0
            color: Theme.paper
            font.family: Theme.sans
            font.pixelSize: 14
            placeholderText: page.lists.length ? "New task in " + (page.lists.find(l => l.uid === page.listUid) || { "name": "" }).name.replace(/\.tl$/, "") : "No task lists found"
            placeholderTextColor: Theme.faint
            selectByMouse: true
            onAccepted: page.addTask()
            onActiveFocusChanged: if (!activeFocus && page.composing && text.trim() === "") page.composing = false
        }

        Mono {
            id: hint
            anchors.right: plus.left
            anchors.rightMargin: 6
            anchors.verticalCenter: parent.verticalCenter
            visible: page.composing
            opacity: composer.text.trim().length > 0 ? 1 : 0.0
            Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            text: "↵ add"
            color: Theme.accent
            caps: false
        }

        Item {
            id: plus
            anchors.right: parent.right
            width: 36
            height: 36

            Icon {
                anchors.centerIn: parent
                glyph: String.fromCodePoint(0xF0415)
                font.pixelSize: 16
                color: page.composing ? Theme.mute : plusMouse.containsMouse ? Theme.accent : Theme.paper
                rotation: page.composing ? 45 : 0
                Behavior on rotation { NumberAnimation { duration: 320; easing.type: Easing.OutBack } }
                Behavior on color { ColorAnimation { duration: Theme.fast } }
            }

            MouseArea {
                id: plusMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: page.composing ? page.closeComposer() : page.openComposer()
            }
        }
    }

    // the little dot that carries a finished task to the Done tab
    Rectangle {
        id: flyDot
        z: 100
        width: 7
        height: 7
        color: Theme.accent
        visible: flyAnim.running

        ParallelAnimation {
            id: flyAnim
            NumberAnimation { id: flyX; target: flyDot; property: "x"; duration: 520; easing.type: Easing.InOutSine }
            NumberAnimation { id: flyY; target: flyDot; property: "y"; duration: 520; easing.type: Easing.InBack; easing.overshoot: 1.4 }
            NumberAnimation { target: flyDot; property: "rotation"; from: 0; to: 180; duration: 520 }
        }
    }

    // ------------------------------------------------------------ row
    component TaskRow: Item {
        id: row

        required property int index
        required property string description
        required property string uid
        required property bool done

        readonly property bool shown: page.view === 1 ? done : !done
        property bool ticked: done
        property real strike: done ? 1 : 0
        property real burst: 0
        property real flash: 0
        property real slide: 0
        property int slideDir: 1
        readonly property bool busy: completeAnim.running || undoAnim.running

        function resetVisuals() {
            ticked = done;
            strike = done ? 1 : 0;
            burst = 0;
            flash = 0;
            slide = 0;
            check.scale = 1;
        }

        function commit(value) {
            todoModel.setProperty(index, "done", value);
            for (const t of page.allTasks)
                if (t.uid === uid)
                    t.completed = value;
            page.allTasks = page.allTasks.slice();
            page.updateCounts();
            page.complete(uid);
        }

        function toggle() {
            if (busy || uid === "pending")
                return;
            done ? undoAnim.start() : completeAnim.start();
        }

        onShownChanged: if (shown) resetVisuals()

        width: ListView.view ? ListView.view.width - 6 : 0
        height: shown ? Math.max(label.implicitHeight, 18) + 22 : 0
        opacity: shown ? 1 : 0
        visible: height > 0.5
        clip: !shown

        Behavior on height { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
        Behavior on opacity { NumberAnimation { duration: 160 } }

        SequentialAnimation {
            id: completeAnim
            ScriptAction { script: { row.ticked = true; row.slideDir = 1; } }
            ParallelAnimation {
                SequentialAnimation {
                    NumberAnimation { target: check; property: "scale"; to: 1.4; duration: 110; easing.type: Easing.OutQuad }
                    NumberAnimation { target: check; property: "scale"; to: 1; duration: 320; easing.type: Easing.OutBack; easing.overshoot: 3 }
                }
                NumberAnimation { target: row; property: "burst"; from: 0; to: 1; duration: 650; easing.type: Easing.OutCubic }
                NumberAnimation { target: row; property: "flash"; from: 1; to: 0; duration: 800; easing.type: Easing.OutQuad }
                SequentialAnimation {
                    PauseAnimation { duration: 90 }
                    NumberAnimation { target: row; property: "strike"; from: 0; to: 1; duration: 450; easing.type: Easing.InOutCubic }
                }
            }
            PauseAnimation { duration: 200 }
            ScriptAction { script: page.flyToDone(check) }
            NumberAnimation { target: row; property: "slide"; from: 0; to: 1; duration: 300; easing.type: Easing.InCubic }
            ScriptAction { script: row.commit(true) }
        }

        SequentialAnimation {
            id: undoAnim
            ScriptAction { script: { row.ticked = false; row.slideDir = -1; } }
            NumberAnimation { target: row; property: "strike"; from: 1; to: 0; duration: 300; easing.type: Easing.InOutCubic }
            PauseAnimation { duration: 120 }
            NumberAnimation { target: row; property: "slide"; from: 0; to: 1; duration: 240; easing.type: Easing.InCubic }
            ScriptAction { script: row.commit(false) }
        }

        HoverHandler { id: rowHover }

        Item {
            id: body
            anchors.fill: parent
            opacity: 1 - row.slide
            transform: Translate { x: row.slideDir * 70 * row.slide * row.slide }

            Rectangle {
                anchors.fill: parent
                anchors.bottomMargin: 1
                color: rowHover.hovered && !row.busy ? Theme.hover : "transparent"
                Behavior on color { ColorAnimation { duration: Theme.fast } }
            }
            Rectangle {
                anchors.fill: parent
                color: Theme.accent
                opacity: 0.14 * row.flash
            }
            Rectangle {
                width: 2
                height: parent.height - 1
                color: Theme.accent
                opacity: Math.max(row.flash, rowHover.hovered ? 0.6 : 0)
                Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            }
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Theme.line
            }

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 4
                spacing: 12

                Item {
                    id: check
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: 14
                    implicitHeight: 14

                    // burst of square sparks
                    Repeater {
                        model: 10
                        Rectangle {
                            required property int index
                            readonly property real angle: index * Math.PI / 5 + 0.3
                            readonly property real dist: 9 + 14 * row.burst * (index % 2 ? 0.7 : 1)
                            width: 3.5 * (1 - 0.6 * row.burst)
                            height: width
                            rotation: 45 * row.burst
                            x: check.width / 2 + Math.cos(angle) * dist - width / 2
                            y: check.height / 2 + Math.sin(angle) * dist - height / 2
                            color: index % 3 === 0 ? Theme.paper : Theme.accent
                            opacity: row.burst > 0 && row.burst < 1 ? 1 - row.burst : 0
                        }
                    }

                    Rectangle {
                        anchors.fill: parent
                        radius: 2
                        color: row.ticked ? Theme.accent : checkMouse.containsMouse ? Theme.accentSoft : "transparent"
                        border.width: 1
                        border.color: row.ticked || checkMouse.containsMouse ? Theme.accent : Theme.lineStrong
                        Behavior on color { ColorAnimation { duration: Theme.fast } }

                        Icon {
                            anchors.centerIn: parent
                            glyph: String.fromCodePoint(0xF012C)
                            font.pixelSize: 11
                            color: Theme.ink
                            opacity: row.ticked ? 1 : 0
                            scale: row.ticked ? 1 : 0.3
                            Behavior on opacity { NumberAnimation { duration: 150 } }
                            Behavior on scale { NumberAnimation { duration: 260; easing.type: Easing.OutBack; easing.overshoot: 2.5 } }
                        }
                    }

                    MouseArea {
                        id: checkMouse
                        anchors.fill: parent
                        anchors.margins: -8
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: row.toggle()
                    }
                }

                // two copies of the label; the struck one is revealed left to right
                Item {
                    id: labelBox
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignVCenter
                    implicitHeight: label.implicitHeight

                    Item {
                        x: labelBox.width * row.strike
                        width: labelBox.width - x
                        height: parent.height
                        clip: true
                        Sans {
                            id: label
                            x: -parent.x
                            width: labelBox.width
                            text: row.description
                            wrapMode: Text.Wrap
                            opacity: row.uid === "pending" ? 0.55 : 1
                        }
                    }
                    Item {
                        width: labelBox.width * row.strike
                        height: parent.height
                        clip: true
                        Sans {
                            width: labelBox.width
                            text: row.description
                            wrapMode: Text.Wrap
                            font.strikeout: true
                            color: Theme.faint
                        }
                    }
                }

                TickButton {
                    Layout.alignment: Qt.AlignVCenter
                    implicitWidth: 24
                    implicitHeight: 24
                    glyph: String.fromCodePoint(0xF0156)
                    tint: Theme.bad
                    opacity: rowHover.hovered && !row.busy && row.uid !== "pending" ? 1 : 0
                    enabledState: !row.busy
                    onClicked: page.remove(row.index, row.uid)
                    Behavior on opacity { NumberAnimation { duration: Theme.fast } }
                }
            }
        }
    }
}
