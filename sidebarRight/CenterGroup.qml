import QtQuick
import QtQuick.Controls
import QtQuick.Controls.Basic
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell.Io

Rectangle {
    // onVisibleChanged: {
    //     loadTasks();
    // }
    // modal

    id: root

    // colors
    property color taskBorder: Qt.rgba(120 / 255, 130 / 255, 170 / 255, 0.25)
    // "#e0e0e0"
    property color lsTaskBg: Qt.rgba(1, 1, 1, 0.08)
    property color lsTaskBgHover: Qt.rgba(1, 1, 1, 0.12)
    //  Qt.rgba(30 / 255, 34 / 255, 48 / 255, 0.22)
    property color ndtaskColor: "white"
    property color dtaskColor: "#8f90a6"
    // button colors
    property color taskbtnColor: "black"
    property color btnColor: "white"
    property color btnColorHover: "#2ecc71"
    property color btnPressed: "gray"
    property color btnSelected: "#5d5fef" // "#0D1321"
    property color btnTextColor: "white"
    property color btnTextUnselectedColor: "#8f90a6"
    property color secondaryTextColor: "#757575"
    property color dangerColor: "#f38ba8"
    property color modalColor: "#1c1c28"
    property color modalBorderColor: Qt.rgba(255, 255, 255, 0.08)
    property color modalTextColor: "white"
    property bool showAddDialog: false
    property int unfinishedCount: 0
    property int doneCount: 0
    property var lists: []
    property var tasks: []
    property string curr_list_uid: ""

    function loadTasks() {
        let tasks = tasksFile.text();
        if (!tasks)
            console.log("fuckl");

        root.tasks = JSON.parse(tasks);
        todoModel.clear();
        for (let i = 0; i < root.tasks.length; i++) {
            if (root.tasks[i].list_uid == root.curr_list_uid && !root.tasks[i].deleted)
                todoModel.append({
                "description": root.tasks[i].text,
                "list_uid": root.tasks[i].list_uid,
                "uid": root.tasks[i].uid,
                "done": root.tasks[i].completed,
                "deleted": root.tasks[i].deleted
            });

        }
        updateCounts();
    }

    function loadLists() {
        let lists = listsFile.text();
        root.lists = JSON.parse(lists);
        listsModel.clear();
        for (let i = 0; i < root.lists.length; i++) {
            listsModel.append({
                "name": root.lists[i].name,
                "list_uid": root.lists[i].uid
            });
        }
        if (root.curr_list_uid === "") {
            root.curr_list_uid = listsModel.get(4).list_uid;
            control.currentIndex = 0;
        }
        loadTasks();
    }

    function setTaskDone(uid, done) {
        for (let i = 0; i < todoModel.count; i++) {
            if (todoModel.get(i).uid === uid) {
                todoModel.setProperty(i, "done", done);
                break;
            }
        }
        updateCounts();
    }

    function updateCounts() {
        let u = 0;
        let d = 0;
        for (let i = 0; i < todoModel.count; ++i) {
            if (todoModel.get(i).done)
                d++;
            else
                u++;
        }
        unfinishedCount = u;
        doneCount = d;
    }

    function addTask() {
        if (taskInput.text.trim().length > 0) {
            todoModel.append({
                "description": taskInput.text.trim(),
                "uid": "undefined",
                "done": false
            });
            root.showAddDialog = false;
            tabBar.setCurrentIndex(0);
            updateCounts();
            console.log("yup, on add");
            fileProcess.addAsyncTask();
            taskInput.text = "";
        }
    }

    function flyToDone(fromItem) {
        const from = fromItem.mapToItem(root, fromItem.width / 2, fromItem.height / 2);
        const to = tabBtn2.contentItem.badgePoint(root);
        flyDot.x = from.x - flyDot.width / 2;
        flyDot.y = from.y - flyDot.height / 2;
        flyX.to = to.x - flyDot.width / 2;
        flyY.to = to.y - flyDot.height / 2;
        flyAnim.restart();
    }

    color: Qt.rgba(0, 0, 0, 0.7) //  Qt.rgba(103, 105, 124, 0.3)
    focus: true
    implicitWidth: parent.width
    implicitHeight: 20
    Layout.margins: 5
    radius: 15
    Component.onCompleted: {
        loadLists();
    }
    Keys.onPressed: (event) => {
        if ((event.key === Qt.Key_PageDown || event.key === Qt.Key_PageUp) && event.modifiers === Qt.NoModifier) {
            if (event.key === Qt.Key_PageDown)
                tabBar.incrementCurrentIndex();
            else if (event.key === Qt.Key_PageUp)
                tabBar.decrementCurrentIndex();
            event.accepted = true;
        } else if (event.key === Qt.Key_N) {
            root.showAddDialog = true;
            taskInput.forceActiveFocus();
            event.accepted = true;
        } else if (event.key === Qt.Key_Escape && root.showAddDialog) {
            root.showAddDialog = false;
            event.accepted = true;
        }
    }

    FileView {
        id: listsFile

        path: "/home/andrei/.local/share/tasks/lists.json"
        watchChanges: true
        onFileChanged: {
            this.reload();
            loadLists();
        }
        onAdapterUpdated: writeAdapter()
        printErrors: true
        blockLoading: true
    }

    FileView {
        id: tasksFile

        path: "/home/andrei/.local/share/tasks/tasks.json"
        watchChanges: false
        onAdapterUpdated: writeAdapter()
        printErrors: true
        blockLoading: true
    }

    Process {
        id: fileProcess

        function addAsyncTask() {
            command = ["/home/andrei/.config/quickshell/scripts/taskUtil/sync-tasks", "--add", taskInput.text.trim(), "--list", root.curr_list_uid.trim()];
            running = true;
        }

        stdout: StdioCollector {
            onStreamFinished: {
                var uid = this.text.trim();
                console.log("uid: " + uid);
                for (var i = 0; i < todoModel.count; i++) {
                    console.log(todoModel.get(i).uid);
                    if (todoModel.get(i).uid === "undefined") {
                        console.log("yes: " + uid);
                        todoModel.setProperty(i, "uid", uid);
                        break;
                    }
                }
            }
        }

    }

    Process {
        id: editTask

        function deleteTask(task_uid) {
            command = ["/home/andrei/.config/quickshell/scripts/taskUtil/sync-tasks", "--delete", task_uid];
            running = true;
        }

        function completeTask(task_uid) {
            command = ["/home/andrei/.config/quickshell/scripts/taskUtil/sync-tasks", "--complete", task_uid];
            running = true;
        }

    }

    ListModel {
        id: todoModel
    }

    ListModel {
        id: listsModel
    }

    Component {
        id: taskDelegate

        Item {
            id: taskItem

            readonly property bool isDoneTab: ListView.view && ListView.view.objectName === "doneList"
            readonly property bool showItem: isDoneTab ? model.done : !model.done
            // completion animation state
            property bool ticked: model.done
            property real strike: model.done ? 1 : 0
            property real burst: 0
            property real flash: 0
            property real slide: 0
            property int slideDir: 1
            readonly property bool busy: completeAnim.running || undoAnim.running

            function resetVisuals() {
                ticked = model.done;
                strike = model.done ? 1 : 0;
                burst = 0;
                flash = 0;
                slide = 0;
                checkPop.scale = 1;
            }

            function commit(done) {
                var target_uid = model.uid;
                todoModel.setProperty(index, "done", done);
                root.updateCounts();
                editTask.completeTask(target_uid);
            }

            function toggle() {
                if (busy)
                    return ;

                if (model.done)
                    undoAnim.start();
                else
                    completeAnim.start();
            }

            onShowItemChanged: {
                if (showItem) {
                    resetVisuals();
                }
            }
            width: ListView.view ? ListView.view.width : 0
            implicitHeight: showItem ? contentCard.implicitHeight + 10 : 0
            opacity: showItem ? 1 : 0
            visible: opacity > 0
            clip: !showItem

            SequentialAnimation {
                id: completeAnim

                ScriptAction {
                    script: {
                        taskItem.ticked = true;
                        taskItem.slideDir = 1;
                    }
                }

                ParallelAnimation {
                    SequentialAnimation {
                        NumberAnimation {
                            target: checkPop
                            property: "scale"
                            to: 1.35
                            duration: 110
                            easing.type: Easing.OutQuad
                        }

                        NumberAnimation {
                            target: checkPop
                            property: "scale"
                            to: 1
                            duration: 320
                            easing.type: Easing.OutBack
                            easing.overshoot: 3
                        }

                    }

                    NumberAnimation {
                        target: taskItem
                        property: "burst"
                        from: 0
                        to: 1
                        duration: 650
                        easing.type: Easing.OutCubic
                    }

                    NumberAnimation {
                        target: taskItem
                        property: "flash"
                        from: 1
                        to: 0
                        duration: 800
                        easing.type: Easing.OutQuad
                    }

                    SequentialAnimation {
                        PauseAnimation {
                            duration: 90
                        }

                        NumberAnimation {
                            target: taskItem
                            property: "strike"
                            from: 0
                            to: 1
                            duration: 450
                            easing.type: Easing.InOutCubic
                        }

                    }

                }

                PauseAnimation {
                    duration: 220
                }

                ScriptAction {
                    script: root.flyToDone(check)
                }

                NumberAnimation {
                    target: taskItem
                    property: "slide"
                    from: 0
                    to: 1
                    duration: 300
                    easing.type: Easing.InCubic
                }

                ScriptAction {
                    script: taskItem.commit(true)
                }

            }

            SequentialAnimation {
                id: undoAnim

                ScriptAction {
                    script: {
                        taskItem.ticked = false;
                        taskItem.slideDir = -1;
                    }
                }

                NumberAnimation {
                    target: taskItem
                    property: "strike"
                    from: 1
                    to: 0
                    duration: 300
                    easing.type: Easing.InOutCubic
                }

                PauseAnimation {
                    duration: 120
                }

                NumberAnimation {
                    target: taskItem
                    property: "slide"
                    from: 0
                    to: 1
                    duration: 240
                    easing.type: Easing.InCubic
                }

                ScriptAction {
                    script: taskItem.commit(false)
                }

            }

            HoverHandler {
                id: cardHover
            }

            Rectangle {
                id: contentCard

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.topMargin: 5
                implicitHeight: Math.max(rowLayout.implicitHeight, 26) + 20
                radius: 10
                color: Qt.tint(cardHover.hovered && !taskItem.busy ? root.lsTaskBgHover : root.lsTaskBg, Qt.alpha(root.btnSelected, 0.35 * taskItem.flash))
                border.color: taskItem.flash > 0.01 ? Qt.alpha(root.btnSelected, 0.5 + 0.5 * taskItem.flash) : cardHover.hovered ? Qt.alpha(root.btnSelected, 0.5) : root.taskBorder
                opacity: 1 - taskItem.slide

                RowLayout {
                    id: rowLayout

                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 8
                    anchors.topMargin: 10
                    anchors.bottomMargin: 10
                    spacing: 12

                    Item {
                        id: checkPop

                        Layout.alignment: Qt.AlignVCenter
                        implicitWidth: 22
                        implicitHeight: 22

                        Rectangle {
                            anchors.centerIn: parent
                            width: 22 + 24 * taskItem.burst
                            height: width
                            radius: width / 2
                            color: "transparent"
                            border.width: 2.5 * (1 - taskItem.burst)
                            border.color: root.btnSelected
                            opacity: taskItem.burst > 0 && taskItem.burst < 1 ? 0.9 * (1 - taskItem.burst) : 0
                        }

                        Repeater {
                            model: 10

                            Rectangle {
                                required property int index
                                readonly property real angle: index * Math.PI / 5 + 0.3
                                readonly property real dist: 13 + 13 * taskItem.burst * (index % 2 ? 0.75 : 1)

                                width: 4.5 * (1 - 0.6 * taskItem.burst)
                                height: width
                                radius: width / 2
                                x: checkPop.width / 2 + Math.cos(angle) * dist - width / 2
                                y: checkPop.height / 2 + Math.sin(angle) * dist - height / 2
                                color: ["#5d5fef", "#cba6f7", "#89b4fa"][index % 3]
                                opacity: taskItem.burst > 0 && taskItem.burst < 1 ? 1 - taskItem.burst : 0
                            }

                        }

                        Rectangle {
                            id: check

                            anchors.fill: parent
                            radius: 11
                            color: taskItem.ticked ? root.btnSelected : (checkArea.containsMouse ? Qt.alpha(root.btnSelected, 0.2) : "transparent")
                            border.width: 2
                            border.color: taskItem.ticked || checkArea.containsMouse ? root.btnSelected : root.btnTextUnselectedColor
                            scale: checkArea.pressed ? 0.85 : 1

                            Text {
                                anchors.centerIn: parent
                                text: ""
                                font.pixelSize: 11
                                color: "white"
                                opacity: taskItem.ticked ? 1 : 0
                                scale: taskItem.ticked ? 1 : 0.3
                                rotation: taskItem.ticked ? 0 : -30

                                Behavior on opacity {
                                    NumberAnimation {
                                        duration: 150
                                    }

                                }

                                Behavior on scale {
                                    NumberAnimation {
                                        duration: 260
                                        easing.type: Easing.OutBack
                                        easing.overshoot: 2.5
                                    }

                                }

                                Behavior on rotation {
                                    NumberAnimation {
                                        duration: 260
                                        easing.type: Easing.OutBack
                                    }

                                }

                            }

                            MouseArea {
                                id: checkArea

                                anchors.fill: parent
                                anchors.margins: -6
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: taskItem.toggle()
                            }

                            Behavior on color {
                                ColorAnimation {
                                    duration: 150
                                }

                            }

                            Behavior on border.color {
                                ColorAnimation {
                                    duration: 150
                                }

                            }

                            Behavior on scale {
                                NumberAnimation {
                                    duration: 120
                                    easing.type: Easing.OutQuad
                                }

                            }

                        }

                    }

                    Item {
                        id: labelBox

                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                        implicitHeight: baseLabel.implicitHeight

                        Item {
                            x: labelBox.width * taskItem.strike
                            width: labelBox.width - x
                            height: parent.height
                            clip: true

                            Label {
                                id: baseLabel

                                x: -parent.x
                                width: labelBox.width
                                text: model.description
                                wrapMode: Text.Wrap
                                font.pixelSize: 15
                                color: root.ndtaskColor
                            }

                        }

                        Item {
                            width: labelBox.width * taskItem.strike
                            height: parent.height
                            clip: true

                            Label {
                                width: labelBox.width
                                text: model.description
                                wrapMode: Text.Wrap
                                font.pixelSize: 15
                                font.strikeout: true
                                color: root.dtaskColor
                            }

                        }

                    }

                    Rectangle {
                        id: deleteBtn

                        Layout.alignment: Qt.AlignVCenter
                        implicitWidth: 28
                        implicitHeight: 28
                        radius: 8
                        color: deleteArea.containsMouse ? Qt.alpha(root.dangerColor, 0.15) : "transparent"
                        opacity: cardHover.hovered && !taskItem.busy ? 1 : 0

                        Text {
                            anchors.centerIn: parent
                            text: ""
                            font.pixelSize: 14
                            color: deleteArea.containsMouse ? root.dangerColor : root.btnTextUnselectedColor

                            Behavior on color {
                                ColorAnimation {
                                    duration: 120
                                }

                            }

                        }

                        MouseArea {
                            id: deleteArea

                            anchors.fill: parent
                            enabled: !taskItem.busy
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                var uid = model.uid;
                                todoModel.remove(index);
                                root.updateCounts();
                                editTask.deleteTask(uid);
                            }
                        }

                        Behavior on opacity {
                            NumberAnimation {
                                duration: 150
                            }

                        }

                        Behavior on color {
                            ColorAnimation {
                                duration: 120
                            }

                        }

                    }

                }

                transform: Translate {
                    x: taskItem.slideDir * 70 * taskItem.slide * taskItem.slide
                }

                Behavior on color {
                    enabled: !taskItem.busy

                    ColorAnimation {
                        duration: 120
                    }

                }

            }

            Behavior on implicitHeight {
                NumberAnimation {
                    duration: 220
                    easing.type: Easing.OutCubic
                }

            }

            Behavior on opacity {
                NumberAnimation {
                    duration: 160
                }

            }

        }

    }

    Transition {
        id: listAddTransition

        NumberAnimation {
            property: "opacity"
            from: 0
            to: 1
            duration: 200
        }

        NumberAnimation {
            property: "x"
            from: 20
            to: 0
            duration: 250
            easing.type: Easing.OutCubic
        }

    }

    Transition {
        id: listRemoveTransition

        NumberAnimation {
            property: "opacity"
            to: 0
            duration: 150
        }

        NumberAnimation {
            property: "x"
            to: 30
            duration: 150
            easing.type: Easing.InQuad
        }

    }

    Transition {
        id: listDisplacedTransition

        NumberAnimation {
            property: "y"
            duration: 220
            easing.type: Easing.OutCubic
        }

    }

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

                TabButton {
                    id: tabBtn1

                    implicitHeight: 30
                    text: "Unfinished"

                    contentItem: TabLabel {
                        label: tabBtn1.text
                        count: root.unfinishedCount
                        selected: tabBar.currentIndex === 0
                        textColor: root.btnTextColor
                        unselectedColor: root.btnTextUnselectedColor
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

                    text: "Done"
                    implicitHeight: 30

                    contentItem: TabLabel {
                        label: tabBtn2.text
                        count: root.doneCount
                        selected: tabBar.currentIndex === 1
                        textColor: root.btnTextColor
                        unselectedColor: root.btnTextUnselectedColor
                    }

                    background: Rectangle {
                        radius: 15
                        color: "transparent" // tabBar.currentIndex === 1 ? "transparent" : "black"
                    }

                }

                background: Rectangle {
                    topLeftRadius: 15
                }

            }

            Rectangle {
                id: movingBg

                radius: 15
                color: root.btnSelected
                z: -1
                implicitWidth: tabBtn1.width
                implicitHeight: tabBtn1.height
                y: 0
                scale: 1
                states: [
                    State {
                        name: "tab0"
                        when: tabBar.currentIndex === 0

                        PropertyChanges {
                            target: movingBg
                            x: tabBtn1.x
                        }

                    },
                    State {
                        name: "tab1"
                        when: tabBar.currentIndex === 1

                        PropertyChanges {
                            target: movingBg
                            x: tabBtn2.x
                        }

                    }
                ]

                transitions: Transition {
                    SequentialAnimation {
                        NumberAnimation {
                            target: movingBg
                            property: "scale"
                            to: 0.85
                            duration: 100
                            easing.type: Easing.OutQuad
                        }

                        NumberAnimation {
                            target: movingBg
                            property: "x"
                            duration: 200
                            easing.type: Easing.InOutQuad
                        }

                        NumberAnimation {
                            target: movingBg
                            property: "scale"
                            to: 1
                            duration: 150
                            easing.type: Easing.OutBack
                        }

                    }

                }

            }

        }

        SwipeView {
            id: swipeView

            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: tabBar.currentIndex
            clip: true

            Item {
                Label {
                    anchors.centerIn: parent
                    text: "You should get to work"
                    font.pixelSize: 16
                    color: root.secondaryTextColor
                    visible: root.unfinishedCount === 0
                }

                ListView {
                    id: unfinishedList

                    add: listAddTransition
                    remove: listRemoveTransition
                    displaced: listDisplacedTransition
                    objectName: "unfinishedList"
                    anchors.fill: parent
                    clip: true
                    bottomMargin: 60
                    anchors.bottomMargin: 90
                    anchors.topMargin: 20
                    anchors.leftMargin: 5
                    anchors.rightMargin: 5
                    model: todoModel
                    delegate: taskDelegate

                    ScrollBar.vertical: ScrollBar {
                        policy: ScrollBar.AsNeeded
                    }

                }

            }

            Item {
                Label {
                    anchors.centerIn: parent
                    text: "You haven't finished anything young blood"
                    font.pixelSize: 16
                    color: root.secondaryTextColor
                    visible: root.doneCount === 0
                }

                ListView {
                    id: doneList

                    add: listAddTransition
                    remove: listRemoveTransition
                    displaced: listDisplacedTransition
                    objectName: "doneList"
                    anchors.fill: parent
                    bottomMargin: 60
                    anchors.bottomMargin: 90
                    anchors.topMargin: 20
                    anchors.leftMargin: 5
                    anchors.rightMargin: 5
                    model: todoModel
                    delegate: taskDelegate

                    ScrollBar.vertical: ScrollBar {
                        policy: ScrollBar.AsNeeded
                    }

                }

            }

        }

    }

    Rectangle {
        id: dropdown

        implicitWidth: 120
        implicitHeight: 40
        color: "transparent"
        radius: 15
        anchors.left: parent.left
        anchors.bottom: parent.bottom
        anchors.margins: 25

        ComboBox {
            // highlighted: control.highlightedIndex === index

            id: control

            anchors.centerIn: parent
            implicitWidth: parent.implicitWidth
            implicitHeight: parent.implicitHeight
            model: listsModel
            textRole: "name"
            valueRole: "list_uid"
            onActivated: {
                root.curr_list_uid = control.currentValue;
                tasksFile.reload();
                loadTasks();
            }

            delegate: ItemDelegate {
                id: delegate

                required property var model
                required property int index

                implicitWidth: 90
                implicitHeight: 30
                Layout.leftMargin: 15
                hoverEnabled: true

                contentItem: Text {
                    id: modelData

                    text: model.name
                    color: delegate.highlighted ? root.btnSelected : root.btnColor
                    font: control.font
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                }

                background: Rectangle {
                    color: delegate.hovered ? Qt.rgba(255, 255, 255, 0.1) : "transparent"
                    radius: 15

                    Behavior on color {
                        ColorAnimation {
                            duration: 150
                            easing.type: Easing.OutQuad
                        }

                    }

                }

            }

            // from: https://doc.qt.io/qt-6/qtquickcontrols-customize.html
            indicator: Item {
                id: dropdownCanvas

                x: control.width - width - control.rightPadding
                y: control.topPadding + (control.availableHeight - height) / 2
                implicitWidth: 12
                implicitHeight: 8

                Canvas {
                    id: arrowCanvas

                    anchors.centerIn: parent
                    implicitHeight: parent.implicitHeight
                    implicitWidth: parent.implicitWidth
                    // if you get context in the canvas constructor it loses it every time you reopen the sidebar, so it's better to call for it in onPaint
                    onPaint: {
                        var ctx = getContext("2d");
                        ctx.reset();
                        ctx.moveTo(0, 0);
                        ctx.lineTo(width, 0);
                        ctx.lineTo(width / 2, height);
                        ctx.closePath();
                        ctx.fillStyle = control.pressed ? root.btnSelected : root.btnSelected;
                        ctx.fill();
                    }
                    rotation: control.popup.visible ? 180 : 90

                    Connections {
                        function onPressedChanged() {
                            arrowCanvas.requestPaint();
                        }

                        target: control
                    }

                    Behavior on rotation {
                        NumberAnimation {
                            duration: 100
                            easing.type: Easing.OutSine
                        }

                    }

                }

            }

            contentItem: Text {
                leftPadding: 10
                rightPadding: control.indicator.width + control.spacing
                text: control.displayText
                font: control.font
                color: control.pressed || dropdownPopup.visible ? root.btnSelected : "white"
                verticalAlignment: Text.AlignVCenter
                elide: Text.ElideRight

                Behavior on color {
                    ColorAnimation {
                        duration: 100
                    }

                }

            }

            background: Rectangle {
                color: "transparent"
                radius: 15
                implicitWidth: 120
                implicitHeight: 40
                border.color: root.btnSelected
                border.width: control.visualFocus ? 2 : 1

                Behavior on border.color {
                    ColorAnimation {
                        duration: 200
                    }

                }

            }

            popup: Popup {
                id: dropdownPopup

                width: control.width
                height: Math.min(contentItem.implicitHeight, control.Window.height - topMargin - bottomMargin) + 10
                y: -height - 5

                enter: Transition {
                    ParallelAnimation {
                        NumberAnimation {
                            property: "opacity"
                            from: 0
                            to: 1
                            duration: 200
                            easing.type: Easing.OutQuad
                        }

                        NumberAnimation {
                            property: "y"
                            from: -control.height / 2
                            to: -dropdownPopup.height - 5
                            duration: 200
                            easing.type: Easing.OutBack
                        }

                    }

                }

                exit: Transition {
                    ParallelAnimation {
                        NumberAnimation {
                            property: "opacity"
                            from: 1
                            to: 0
                            duration: 150
                            easing.type: Easing.InQuad
                        }

                        NumberAnimation {
                            property: "y"
                            from: -dropdownPopup.height - 5
                            to: -control.height / 2
                            duration: 150
                            easing.type: Easing.InQuad
                        }

                    }

                }

                contentItem: ListView {
                    id: dropdownList

                    clip: true
                    implicitHeight: contentHeight + 14
                    model: control.popup.visible ? control.delegateModel : null
                    currentIndex: control.highlightedIndex

                    ScrollIndicator.vertical: ScrollIndicator {
                    }

                }

                background: Rectangle {
                    implicitWidth: dropdownPopup.implicitWidth
                    Layout.leftMargin: 4
                    // border.color: root.btnSelected
                    color: Qt.rgba(255, 255, 255, 0.3)
                    radius: 15
                }

            }

        }

    }

    Rectangle {
        id: flyDot

        z: 1000
        width: 10
        height: 10
        radius: 5
        color: root.btnSelected
        border.width: 2
        border.color: Qt.lighter(root.btnSelected, 1.5)
        opacity: 0
        visible: flyAnim.running

        ParallelAnimation {
            id: flyAnim

            // x and y on different curves make the path an arc
            NumberAnimation {
                id: flyX

                target: flyDot
                property: "x"
                duration: 520
                easing.type: Easing.InOutSine
            }

            NumberAnimation {
                id: flyY

                target: flyDot
                property: "y"
                duration: 520
                easing.type: Easing.InBack
                easing.overshoot: 1.2
            }

            SequentialAnimation {
                NumberAnimation {
                    target: flyDot
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: 80
                }

                PauseAnimation {
                    duration: 360
                }

                NumberAnimation {
                    target: flyDot
                    property: "opacity"
                    to: 0
                    duration: 80
                }

            }

            SequentialAnimation {
                NumberAnimation {
                    target: flyDot
                    property: "scale"
                    from: 0.6
                    to: 1.2
                    duration: 260
                    easing.type: Easing.OutQuad
                }

                NumberAnimation {
                    target: flyDot
                    property: "scale"
                    to: 0.5
                    duration: 260
                    easing.type: Easing.InQuad
                }

            }

        }

    }

    // add task button
    Rectangle {
        id: addBtn

        width: 45
        height: 45
        radius: 15
        color: root.btnSelected
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 20
        scale: mouseArea.pressed ? 0.85 : 1

        Item {
            anchors.centerIn: parent
            width: 18
            height: 18

            Rectangle {
                width: parent.width
                height: 2.5
                color: "#FFFFFF"
                anchors.centerIn: parent
                radius: 2
            }

            Rectangle {
                width: 2.5
                height: parent.height
                color: "#FFFFFF"
                anchors.centerIn: parent
                radius: 2
            }

        }

        MouseArea {
            id: mouseArea

            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                root.showAddDialog = true;
                taskInput.forceActiveFocus();
            }
        }

        Behavior on scale {
            NumberAnimation {
                duration: 150
                easing.type: Easing.OutQuad
            }

        }

    }

    Item {
        anchors.fill: parent
        z: 999
        visible: opacity > 0
        opacity: root.showAddDialog ? 1 : 0
        onVisibleChanged: {
            if (visible) {
                taskInput.forceActiveFocus();
            } else {
                taskInput.text = "";
                root.forceActiveFocus();
            }
        }

        Rectangle {
            radius: 15
            anchors.fill: parent
            color: "#80000000"

            MouseArea {
                anchors.fill: parent
                hoverEnabled: true
                onClicked: root.showAddDialog = false
            }

        }

        // dialog box
        Rectangle {
            id: dialogBox

            anchors.centerIn: parent
            width: Math.min(parent.width - 40, 400)
            implicitHeight: dialogLayout.implicitHeight + 32
            color: root.modalColor
            radius: 8

            MouseArea {
                anchors.fill: parent
            }

            ColumnLayout {
                id: dialogLayout

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 16
                spacing: 16

                Label {
                    text: "Add Task"
                    font.pixelSize: 18
                    font.bold: true
                    color: root.modalTextColor
                }

                TextField {
                    id: taskInput

                    color: root.modalTextColor
                    Layout.fillWidth: true
                    placeholderText: "Task description"
                    font.pixelSize: 15
                    padding: 13
                    onAccepted: root.addTask()

                    background: Rectangle {
                        radius: 15
                        implicitHeight: 30
                        color: "transparent"
                        border.color: root.modalBorderColor
                        border.width: 2
                    }

                }

                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    spacing: 10

                    Button {
                        id: cancel

                        text: "Cancel"
                        flat: true
                        padding: 10
                        implicitWidth: 80
                        scale: 1
                        onClicked: root.showAddDialog = false
                        states: [
                            State {
                                name: "hovered"
                                when: cancel.hovered

                                PropertyChanges {
                                    target: cancel
                                    scale: 0.9
                                }

                            }
                        ]
                        transitions: [
                            Transition {
                                from: "*"
                                to: "hovered"

                                SequentialAnimation {
                                    NumberAnimation {
                                        target: cancel
                                        property: "scale"
                                        to: 1.05
                                        duration: 120
                                        easing.type: Easing.OutQuad
                                    }

                                    NumberAnimation {
                                        target: cancel
                                        property: "scale"
                                        to: 0.9
                                        duration: 300
                                        easing.type: Easing.OutBack
                                    }

                                }

                            },
                            Transition {
                                from: "hovered"
                                to: "*"

                                NumberAnimation {
                                    target: cancel
                                    property: "scale"
                                    to: 1
                                    duration: 200
                                    easing.type: Easing.OutQuad
                                }

                            }
                        ]

                        // what hapenned in the end could have been simply achieved without states and transitions but it will do for now
                        contentItem: Text {
                            text: parent.text
                            color: root.btnTextColor
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }

                        background: Rectangle {
                            radius: 15
                            color: "transparent"
                            border.color: root.btnSelected
                            border.width: cancel.hovered ? 1 : 0.5

                            Behavior on border.width {
                                NumberAnimation {
                                    duration: 150
                                }

                            }

                        }

                    }

                    Button {
                        id: add

                        text: "Add"
                        flat: true
                        padding: 10
                        implicitWidth: 80
                        scale: 1
                        enabled: taskInput.text.trim().length > 0
                        onClicked: {
                            root.addTask();
                        }
                        states: [
                            State {
                                name: "hovered"
                                when: add.hovered

                                PropertyChanges {
                                    target: add
                                    scale: 1.05
                                }

                            }
                        ]
                        transitions: [
                            Transition {
                                from: "*"
                                to: "hovered"

                                SequentialAnimation {
                                    NumberAnimation {
                                        target: add
                                        property: "scale"
                                        to: 0.9
                                        duration: 120
                                        easing.type: Easing.OutQuad
                                    }

                                    NumberAnimation {
                                        target: add
                                        property: "scale"
                                        to: 1.05
                                        duration: 300
                                        easing.type: Easing.OutBack
                                    }

                                }

                            },
                            Transition {
                                from: "hovered"
                                to: "*"

                                NumberAnimation {
                                    target: add
                                    property: "scale"
                                    to: 1
                                    duration: 200
                                    easing.type: Easing.OutQuad
                                }

                            }
                        ]

                        contentItem: Text {
                            text: parent.text
                            color: root.btnTextColor
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }

                        background: Rectangle {
                            radius: 15
                            color: "transparent"
                            border.color: root.btnSelected
                            border.width: add.hovered ? 1 : 0.5

                            Behavior on border.width {
                                NumberAnimation {
                                    duration: 150
                                }

                            }

                        }

                    }

                }

            }

        }

        Behavior on opacity {
            NumberAnimation {
                duration: 150
                easing.type: Easing.OutQuad
            }

        }

    }

}
