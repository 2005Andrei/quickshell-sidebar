pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import ".."
import "../components"

// Month grid + day agenda over khal's vdir calendars (scripts/calendarUtil).
// Logic is the original CalendarView's; the drawing is new.
Item {
    id: cal

    readonly property color colOnSurface: Theme.paper
    readonly property color colSubtext: Theme.mute
    readonly property color colPrimary: Theme.accent
    readonly property color colReminder: Theme.calm
    readonly property color colTask: Theme.paper
    readonly property color colDanger: Theme.bad

    signal taskToggled(string uid, bool completed)

    readonly property string helper: Quickshell.shellDir + "/scripts/calendarUtil/calendar_util.py"
    readonly property string syncTasks: Quickshell.shellDir + "/scripts/taskUtil/sync-tasks"
    readonly property var monthNames: ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    readonly property var dayNames: ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

    property date today: startOfDay(new Date())
    property date selectedDate: today
    property int viewYear: today.getFullYear()
    property int viewMonth: today.getMonth()

    property var events: []
    property var dueTasks: []
    property var periodTasks: ({ "day": [], "week": [], "month": [] })
    property var calendars: []
    property string defaultCalendar: ""
    property bool syncConfigured: false
    property bool loadedOnce: false
    property string loadError: ""

    property var dayMarkers: ({})
    property var agendaEvents: []
    property var agendaTasks: []
    property int openTaskCount: 0
    property int agendaView: 0
    readonly property var agenda: agendaView === 0 ? agendaEvents : agendaTasks
    readonly property int todayEventCount: events.filter(ev => eventOnDay(ev, today) && ev.kind !== "reminder").length

    function startOfDay(d) {
        return new Date(d.getFullYear(), d.getMonth(), d.getDate());
    }
    function addDays(d, n) {
        return new Date(d.getFullYear(), d.getMonth(), d.getDate() + n);
    }
    function ymd(d) {
        return d.getFullYear() + "-" + String(d.getMonth() + 1).padStart(2, '0') + "-" + String(d.getDate()).padStart(2, '0');
    }
    function sameDay(a, b) {
        return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
    }
    function parseLocal(s) {
        const m = s.match(/^(\d{4})-(\d\d)-(\d\d)(?:T(\d\d):(\d\d))?/);
        return m ? new Date(+m[1], +m[2] - 1, +m[3], +(m[4] || 0), +(m[5] || 0)) : new Date(NaN);
    }
    function hhmm(d) {
        return String(d.getHours()).padStart(2, '0') + ":" + String(d.getMinutes()).padStart(2, '0');
    }
    function gridStart() {
        const first = new Date(viewYear, viewMonth, 1);
        return addDays(first, -((first.getDay() + 6) % 7));
    }
    function weekStart(d) {
        return addDays(startOfDay(d), -((d.getDay() + 6) % 7));
    }
    function dayTitle(d) {
        if (sameDay(d, today))
            return "Today";
        if (sameDay(d, addDays(today, 1)))
            return "Tomorrow";
        if (sameDay(d, addDays(today, -1)))
            return "Yesterday";
        return dayNames[d.getDay()] + ", " + d.getDate() + " " + monthNames[d.getMonth()].slice(0, 3);
    }

    function selectDate(d) {
        selectedDate = startOfDay(d);
        if (d.getFullYear() !== viewYear || d.getMonth() !== viewMonth)
            showMonth(d.getFullYear(), d.getMonth());
        else
            rebuildAgenda();
    }

    function showMonth(year, month) {
        const dir = (year * 12 + month) > (viewYear * 12 + viewMonth) ? 1 : -1;
        const d = new Date(year, month, 1);
        viewYear = d.getFullYear();
        viewMonth = d.getMonth();
        gridSlide.from = dir * 24;
        gridIntro.restart();
        rebuildMarkers();
        rebuildAgenda();
        refresh();
    }

    function handleKey(event) {
        if (addDialog.open) {
            if (event.key === Qt.Key_Escape) {
                addDialog.open = false;
                return true;
            }
            return false;
        }
        switch (event.key) {
        case Qt.Key_Left: selectDate(addDays(selectedDate, -1)); return true;
        case Qt.Key_Right: selectDate(addDays(selectedDate, 1)); return true;
        case Qt.Key_Up: selectDate(addDays(selectedDate, -7)); return true;
        case Qt.Key_Down: selectDate(addDays(selectedDate, 7)); return true;
        case Qt.Key_T: selectDate(today); return true;
        case Qt.Key_N: openAddDialog(); return true;
        case Qt.Key_V: setAgendaView(1 - agendaView); return true;
        }
        return false;
    }


    function eventOnDay(ev, day) {
        const s = parseLocal(ev.start), e = parseLocal(ev.end);
        const dayEnd = addDays(day, 1);
        if (ev.allDay)
            return s < dayEnd && e > day;
        return s < dayEnd && (e > day || (e.getTime() === s.getTime() && s >= day));
    }

    function rebuildMarkers() {
        const start = gridStart();
        let m = {};
        const add = (key, color) => {
            if (!m[key])
                m[key] = [];
            if (m[key].indexOf(color) < 0 && m[key].length < 3)
                m[key].push(color);
        };
        for (let i = 0; i < 42; i++) {
            const day = addDays(start, i);
            const key = ymd(day);
            for (const ev of events)
                if (eventOnDay(ev, day))
                    add(key, ev.kind === "reminder" ? colReminder : ev.color);
            for (const t of dueTasks)
                if (!t.completed && t.due.slice(0, 10) === key)
                    add(key, colTask);
        }
        if (periodTasks.day.some(t => !t.completed))
            add(ymd(today), colTask);
        dayMarkers = m;
    }

    function rebuildAgenda() {
        const day = selectedDate;
        const key = ymd(day);

        let evItems = [];
        for (const ev of events.filter(ev => eventOnDay(ev, day))) {
            const s = parseLocal(ev.start), e = parseLocal(ev.end);
            let time = "All day", until = "";
            if (!ev.allDay) {
                time = sameDay(s, day) ? hhmm(s) : "\u2192";
                until = ev.kind === "reminder" ? "" : (sameDay(e, day) || e.getTime() === addDays(day, 1).getTime() ? hhmm(e) : "\u2192");
            }
            evItems.push({ "type": ev.kind === "reminder" ? "reminder" : "event", "title": ev.title, "time": time, "until": until,
                "sub": ev.location || ev.calendar, "color": ev.color, "uid": ev.uid, "writable": ev.writable,
                "past": !ev.allDay && e < new Date() });
        }

        let taskItems = [];
        let open = 0;
        const pushTasks = (title, list) => {
            if (list.length === 0)
                return;
            taskItems.push({ "type": "header", "text": title, "icon": "\uf0ae" });
            const sorted = list.slice().sort((a, b) => a.completed - b.completed);
            for (const t of sorted) {
                if (!t.completed)
                    open++;
                taskItems.push({ "type": "task", "title": t.text, "uid": t.uid, "completed": t.completed, "sub": t.due && !t.allDay ? "due " + hhmm(parseLocal(t.due)) : "" });
            }
        };
        pushTasks("Due", dueTasks.filter(t => t.due.slice(0, 10) === key));
        if (sameDay(day, today))
            pushTasks("Today", periodTasks.day);
        if (sameDay(weekStart(day), weekStart(today)))
            pushTasks("This week", periodTasks.week);
        if (day.getFullYear() === today.getFullYear() && day.getMonth() === today.getMonth())
            pushTasks("This month", periodTasks.month);

        agendaEvents = evItems;
        agendaTasks = taskItems;
        openTaskCount = open;
    }

    function setAgendaView(v) {
        if (v === agendaView)
            return;
        listSlide.from = v > agendaView ? 18 : -18;
        agendaView = v;
        listSwap.restart();
    }

    property bool refreshQueued: false
    function refresh() {
        if (listProc.running) {
            refreshQueued = true;
            return;
        }
        const start = new Date(Math.min(gridStart().getTime(), addDays(today, -1).getTime()));
        const end = new Date(Math.max(addDays(gridStart(), 42).getTime(), addDays(today, 3).getTime()));
        listProc.command = ["python3", helper, "list", "--from", ymd(start), "--to", ymd(end)];
        listProc.running = true;
    }

    Process {
        id: listProc
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const data = JSON.parse(this.text);
                    cal.events = data.events;
                    cal.dueTasks = data.tasks.due;
                    cal.periodTasks = data.tasks.period;
                    cal.calendars = data.calendars;
                    cal.defaultCalendar = data.defaultCalendar || "";
                    cal.syncConfigured = data.syncConfigured === true;
                    cal.loadError = "";
                } catch (e) {
                    cal.loadError = "Couldn't read calendars";
                    console.warn("calendar: " + e + " " + this.text.slice(0, 200));
                }
                cal.loadedOnce = true;
                cal.rebuildMarkers();
                cal.rebuildAgenda();
            }
        }
        stderr: StdioCollector {
            onStreamFinished: if (this.text.trim()) console.warn("calendar_util: " + this.text.trim())
        }
        onExited: {
            if (cal.refreshQueued) {
                cal.refreshQueued = false;
                cal.refresh();
            }
        }
    }

    Process {
        id: editProc
        stderr: StdioCollector {
            onStreamFinished: if (this.text.trim()) console.warn("calendar_util: " + this.text.trim())
        }
        onExited: {
            cal.refresh();
            cal.sync();
        }
    }

    function sync() {
        if (syncConfigured && !syncProc.running)
            syncProc.running = true;
    }

    Process {
        id: syncProc
        command: ["vdirsyncer", "sync"]
        stderr: StdioCollector {
            onStreamFinished: if (this.text.includes("error")) console.warn("vdirsyncer: " + this.text.trim().slice(-300))
        }
        onExited: cal.refresh()
    }

    function deleteEvent(uid) {
        events = events.filter(e => e.uid !== uid);
        rebuildMarkers();
        rebuildAgenda();
        editProc.command = ["python3", helper, "delete", "--uid", uid];
        editProc.running = true;
    }

    function toggleTask(uid) {
        let done = false;
        const flip = list => list.map(t => {
            if (t.uid !== uid)
                return t;
            done = !t.completed;
            return Object.assign({}, t, { "completed": done });
        });
        dueTasks = flip(dueTasks);
        periodTasks = { "day": flip(periodTasks.day), "week": flip(periodTasks.week), "month": flip(periodTasks.month) };
        rebuildMarkers();
        rebuildAgenda();
        Quickshell.execDetached([syncTasks, "--complete", uid]);
        taskToggled(uid, done);
    }

    Component.onCompleted: refresh()

    FileView {
        path: Quickshell.env("HOME") + "/.local/share/tasks/tasks.json"
        watchChanges: true
        onFileChanged: cal.refresh()
    }

    Timer {
        interval: 120000
        running: true
        repeat: true
        onTriggered: {
            const now = cal.startOfDay(new Date());
            if (!cal.sameDay(now, cal.today)) {
                if (cal.sameDay(cal.selectedDate, cal.today))
                    cal.selectedDate = now;
                cal.today = now;
            }
            cal.refresh();
        }
    }


    property real lastAlarmCheck: Date.now()

    Timer {
        interval: 15000
        running: true
        repeat: true
        onTriggered: {
            const now = Date.now();
            for (const ev of cal.events) {
                for (const a of ev.alarms) {
                    const t = cal.parseLocal(a).getTime();
                    if (t > cal.lastAlarmCheck && t <= now)
                        cal.notify(ev, t);
                }
            }
            cal.lastAlarmCheck = now;
        }
    }

    function notify(ev, alarmTime) {
        const s = parseLocal(ev.start);
        const mins = Math.round((s.getTime() - alarmTime) / 60000);
        let body;
        if (ev.kind === "reminder")
            body = hhmm(s);
        else if (ev.allDay)
            body = "All day";
        else
            body = (mins > 0 ? "In " + (mins >= 60 && mins % 60 === 0 ? (mins / 60) + " h" : mins + " min") + " · " : "Now · ") + hhmm(s) + " – " + hhmm(parseLocal(ev.end));
        if (ev.location)
            body += "\n" + ev.location;
        Quickshell.execDetached(["notify-send", "-a", "Calendar", "-i", ev.kind === "reminder" ? "alarm-symbolic" : "x-office-calendar",
            "-u", ev.kind === "reminder" ? "critical" : "normal", ev.title, body]);
    }


    function openAddDialog() {
        addDialog.reset();
        addDialog.open = true;
        titleInput.forceActiveFocus();
    }

    function submitAdd() {
        const title = titleInput.text.trim();
        if (title.length === 0)
            return;
        let cmd = ["python3", helper, "add", "--title", title, "--date", ymd(addDialog.date), "--kind", addDialog.isReminder ? "reminder" : "event"];
        if (addDialog.isReminder || !addDialog.allDay)
            cmd.push("--start", startInput.text);
        if (!addDialog.isReminder && !addDialog.allDay)
            cmd.push("--end", endInput.text);
        if (addDialog.allDay && !addDialog.isReminder)
            cmd.push("--allday");
        if (!addDialog.isReminder && addDialog.remindMinutes >= 0)
            cmd.push("--remind", String(addDialog.remindMinutes));
        if (addDialog.calendarName)
            cmd.push("--calendar", addDialog.calendarName);
        editProc.command = cmd;
        editProc.running = true;
        selectDate(addDialog.date);
        addDialog.open = false;
    }


    // ============================================================ layout
    ColumnLayout {
        anchors.fill: parent
        spacing: 6

        RowLayout {
            Layout.fillWidth: true
            spacing: 4

            Sans {
                text: cal.monthNames[cal.viewMonth]
                font.pixelSize: 20
                font.weight: Font.Light
            }
            Mono {
                Layout.leftMargin: 6
                text: cal.viewYear
                color: Theme.faint
                font.pixelSize: 11
            }
            Item { Layout.fillWidth: true }

            TickButton {
                text: "Today"
                visible: opacity > 0
                opacity: (cal.viewYear !== cal.today.getFullYear() || cal.viewMonth !== cal.today.getMonth() || !cal.sameDay(cal.selectedDate, cal.today)) ? 1 : 0
                implicitHeight: 22
                onClicked: cal.selectDate(cal.today)
                Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            }
            TickButton {
                visible: cal.syncConfigured
                glyph: String.fromCodePoint(0xF0450)
                glyphRotation: syncSpin.angle
                onClicked: cal.sync()

                QtObject {
                    id: syncSpin
                    property real angle: 0
                }
                NumberAnimation {
                    target: syncSpin
                    property: "angle"
                    from: 0
                    to: 360
                    duration: 900
                    loops: Animation.Infinite
                    running: syncProc.running
                    onRunningChanged: if (!running) syncSpin.angle = 0
                }
            }
            TickButton {
                glyph: String.fromCodePoint(0xF0141)
                onClicked: cal.showMonth(cal.viewYear, cal.viewMonth - 1)
            }
            TickButton {
                glyph: String.fromCodePoint(0xF0142)
                onClicked: cal.showMonth(cal.viewYear, cal.viewMonth + 1)
            }
        }

        Row {
            Layout.fillWidth: true
            Layout.topMargin: 2

            Repeater {
                model: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]

                Mono {
                    required property string modelData
                    required property int index
                    width: cal.width / 7
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    font.pixelSize: 9
                    color: index >= 5 ? Theme.ghost : Theme.faint
                }
            }
        }

        Item {
            id: gridBox
            Layout.fillWidth: true
            implicitHeight: 6 * 31

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                property real acc: 0
                onWheel: event => {
                    acc += event.angleDelta.y;
                    if (Math.abs(acc) >= 120) {
                        cal.showMonth(cal.viewYear, cal.viewMonth + (acc > 0 ? -1 : 1));
                        acc = 0;
                    }
                }
            }

            Grid {
                id: dayGrid
                anchors.fill: parent
                columns: 7

                transform: Translate { id: gridShift }

                ParallelAnimation {
                    id: gridIntro
                    NumberAnimation { id: gridSlide; target: gridShift; property: "x"; to: 0; duration: Theme.med; easing.type: Easing.OutCubic }
                    NumberAnimation { target: dayGrid; property: "opacity"; from: 0.2; to: 1; duration: 220 }
                }

                Repeater {
                    model: 42

                    Item {
                        id: cell
                        required property int index
                        readonly property date day: cal.addDays(cal.gridStart(), index)
                        readonly property bool inMonth: day.getMonth() === cal.viewMonth
                        readonly property bool isToday: cal.sameDay(day, cal.today)
                        readonly property bool isSelected: cal.sameDay(day, cal.selectedDate)
                        readonly property bool weekend: index % 7 >= 5
                        readonly property var markers: cal.dayMarkers[cal.ymd(day)] || []

                        width: dayGrid.width / 7
                        height: 31

                        Rectangle {
                            id: bubble
                            anchors.centerIn: parent
                            width: 34
                            height: 27
                            radius: 2
                            color: cell.isToday ? Theme.accent : cellMouse.containsMouse ? Theme.hover : "transparent"
                            border.width: cell.isSelected && !cell.isToday ? 1 : 0
                            border.color: Theme.paper
                            scale: cellMouse.pressed ? 0.9 : 1
                            Behavior on color { ColorAnimation { duration: Theme.fast } }
                            Behavior on scale { NumberAnimation { duration: 120 } }
                        }

                        Mono {
                            anchors.centerIn: bubble
                            anchors.verticalCenterOffset: cell.markers.length > 0 ? -3 : 0
                            text: Theme.pad2(cell.day.getDate())
                            caps: false
                            font.pixelSize: 12
                            font.weight: cell.isToday || cell.isSelected ? Font.DemiBold : Font.Normal
                            color: cell.isToday ? Theme.ink : !cell.inMonth ? Theme.ghost : cell.weekend ? Theme.mute : Theme.paper
                        }

                        Row {
                            anchors.horizontalCenter: bubble.horizontalCenter
                            anchors.bottom: bubble.bottom
                            anchors.bottomMargin: 4
                            spacing: 2
                            opacity: cell.inMonth ? 1 : 0.4

                            Repeater {
                                model: cell.markers
                                Rectangle {
                                    required property color modelData
                                    width: 3
                                    height: 3
                                    color: cell.isToday ? Theme.ink : modelData
                                }
                            }
                        }

                        MouseArea {
                            id: cellMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: cal.selectDate(cell.day)
                            onDoubleClicked: {
                                cal.selectDate(cell.day);
                                cal.openAddDialog();
                            }
                        }
                    }
                }
            }
        }

        Rule {
            Layout.fillWidth: true
            Layout.topMargin: 4
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 4
            spacing: 8

            ColumnLayout {
                spacing: 0
                Sans {
                    text: cal.dayTitle(cal.selectedDate)
                    font.pixelSize: 16
                }
                Mono {
                    text: cal.dayNames[cal.selectedDate.getDay()].slice(0, 3) + " " + Theme.pad2(cal.selectedDate.getDate()) + "." + Theme.pad2(cal.selectedDate.getMonth() + 1)
                    color: Theme.faint
                }
            }
            Item { Layout.fillWidth: true }

            Segmented {
                implicitWidth: 156
                options: [{ "label": "Events", "count": cal.agendaEvents.length }, { "label": "Tasks", "count": cal.openTaskCount }]
                currentIndex: cal.agendaView
                onActivated: i => cal.setAgendaView(i)
            }
            TickButton {
                glyph: String.fromCodePoint(0xF0415)
                active: true
                opacity: cal.agendaView === 0 ? 1 : 0
                enabledState: cal.agendaView === 0
                onClicked: cal.openAddDialog()
                Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            }
        }

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Column {
                anchors.centerIn: parent
                spacing: 6
                visible: cal.loadedOnce && cal.agenda.length === 0

                Mono {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: cal.loadError !== "" ? "err" : "00"
                    font.pixelSize: 28
                    color: Theme.ghost
                }
                Sans {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: cal.loadError !== "" ? cal.loadError : cal.agendaView === 0 ? "Nothing planned" : "No tasks for this day"
                    font.pixelSize: 13
                    color: Theme.faint
                }
            }

            ListView {
                id: agendaList
                anchors.fill: parent
                clip: true
                model: cal.agenda
                boundsBehavior: Flickable.StopAtBounds
                transform: Translate { id: listShift }

                ParallelAnimation {
                    id: listSwap
                    NumberAnimation { id: listSlide; target: listShift; property: "x"; to: 0; duration: 240; easing.type: Easing.OutCubic }
                    NumberAnimation { target: agendaList; property: "opacity"; from: 0.2; to: 1; duration: 200 }
                }

                add: Transition {
                    NumberAnimation { property: "opacity"; from: 0; to: 1; duration: 180 }
                }

                delegate: AgendaRow {}

                ScrollBar.vertical: ScrollBar {
                    policy: ScrollBar.AsNeeded
                    width: 3
                    contentItem: Rectangle { color: Theme.lineStrong }
                }
            }
        }
    }

    // ============================================================ rows
    component AgendaRow: Item {
        id: row
        required property var modelData
        required property int index
        readonly property string type: modelData.type

        width: ListView.view ? ListView.view.width - 6 : 0
        height: type === "header" ? 28 : 44

        HoverHandler { id: rowHover }

        RowLayout {
            visible: row.type === "header"
            anchors.fill: parent
            anchors.topMargin: row.index === 0 ? 0 : 8
            spacing: 8

            Mono {
                text: row.modelData.text || ""
                color: Theme.mute
            }
            Rule { Layout.fillWidth: true }
        }

        Rectangle {
            visible: row.type !== "header"
            anchors.fill: parent
            color: rowHover.hovered ? Theme.hover : "transparent"
            Behavior on color { ColorAnimation { duration: Theme.fast } }

            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Theme.line
            }
        }

        RowLayout {
            visible: row.type !== "header"
            anchors.fill: parent
            anchors.leftMargin: 4
            anchors.rightMargin: 4
            spacing: 10
            opacity: row.modelData.past ? 0.45 : 1

            Item {
                implicitWidth: 16
                implicitHeight: 30

                Rectangle {
                    visible: row.type === "event"
                    anchors.centerIn: parent
                    width: 2
                    height: 30
                    color: row.modelData.color || Theme.accent
                }
                Icon {
                    visible: row.type === "reminder"
                    anchors.centerIn: parent
                    glyph: String.fromCodePoint(0xF009C)
                    color: Theme.calm
                }
                Rectangle {
                    visible: row.type === "task"
                    anchors.centerIn: parent
                    width: 14
                    height: 14
                    radius: 2
                    color: row.modelData.completed ? Theme.accent : checkMouse.containsMouse ? Theme.accentSoft : "transparent"
                    border.width: 1
                    border.color: row.modelData.completed || checkMouse.containsMouse ? Theme.accent : Theme.lineStrong
                    scale: checkMouse.pressed ? 0.85 : 1

                    Icon {
                        anchors.centerIn: parent
                        glyph: String.fromCodePoint(0xF012C)
                        font.pixelSize: 11
                        color: Theme.ink
                        visible: row.modelData.completed === true
                    }
                    MouseArea {
                        id: checkMouse
                        anchors.fill: parent
                        anchors.margins: -8
                        enabled: row.type === "task"
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: cal.toggleTask(row.modelData.uid)
                    }
                    Behavior on color { ColorAnimation { duration: Theme.fast } }
                    Behavior on scale { NumberAnimation { duration: 120 } }
                }
            }

            Column {
                visible: row.type === "event" || row.type === "reminder"
                Layout.preferredWidth: 44
                spacing: 1

                Mono {
                    text: row.modelData.time || ""
                    caps: row.modelData.time === "All day"
                    font.pixelSize: row.modelData.time === "All day" ? 9 : 12
                    color: Theme.paper
                }
                Mono {
                    visible: text !== ""
                    text: row.modelData.until || ""
                    caps: false
                    color: Theme.faint
                }
            }

            Column {
                Layout.fillWidth: true
                spacing: 2

                Sans {
                    width: parent.width
                    text: row.modelData.title || ""
                    elide: Text.ElideRight
                    font.strikeout: row.modelData.completed === true
                    color: row.modelData.completed === true ? Theme.faint : Theme.paper
                }
                Mono {
                    width: parent.width
                    visible: text !== ""
                    text: row.modelData.sub || ""
                    elide: Text.ElideRight
                    font.pixelSize: 9
                    color: Theme.faint
                }
            }

            TickButton {
                visible: (row.type === "event" || row.type === "reminder") && row.modelData.writable === true
                implicitWidth: 24
                implicitHeight: 24
                glyph: String.fromCodePoint(0xF0A7A)
                glyphSize: 12
                tint: Theme.bad
                opacity: rowHover.hovered ? 1 : 0
                onClicked: cal.deleteEvent(row.modelData.uid)
                Behavior on opacity { NumberAnimation { duration: Theme.fast } }
            }
        }
    }

    component Chip: Rectangle {
        id: chip
        property string text: ""
        property bool selected: false
        property color accent: Theme.accent
        signal clicked

        implicitWidth: chipText.implicitWidth + 18
        implicitHeight: 24
        radius: Theme.radius
        color: selected ? Qt.alpha(accent, 0.16) : chipMouse.containsMouse ? Theme.hover : "transparent"
        border.width: 1
        border.color: selected ? accent : Theme.line

        Mono {
            id: chipText
            anchors.centerIn: parent
            text: chip.text
            color: chip.selected ? Theme.paper : Theme.mute
        }
        MouseArea {
            id: chipMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.clicked()
        }
        Behavior on color { ColorAnimation { duration: Theme.fast } }
        Behavior on border.color { ColorAnimation { duration: Theme.fast } }
    }

    component DialogField: TextField {
        color: Theme.paper
        font.family: Theme.sans
        font.pixelSize: 14
        padding: 9
        leftPadding: 12
        placeholderTextColor: Theme.faint
        selectByMouse: true
        background: Rectangle {
            radius: Theme.radius
            implicitHeight: 30
            color: "transparent"
            border.width: 1
            border.color: parent.activeFocus ? Theme.accent : Theme.line
            Behavior on border.color { ColorAnimation { duration: Theme.fast } }
        }
    }

    // ============================================================ add dialog
    Item {
        id: addDialog

        property bool open: false
        property bool isReminder: false
        property bool allDay: false
        property date date: cal.selectedDate
        property int remindMinutes: 15
        property string calendarName: cal.defaultCalendar
        readonly property var writableCalendars: cal.calendars.filter(c => c.writable)
        readonly property bool timesValid: /^([01]\d|2[0-3]):[0-5]\d$/.test(startInput.text) && (isReminder || allDay || /^([01]\d|2[0-3]):[0-5]\d$/.test(endInput.text))
        readonly property bool canAdd: titleInput.text.trim().length > 0 && (allDay && !isReminder || timesValid)

        function reset() {
            titleInput.text = "";
            isReminder = false;
            allDay = false;
            date = cal.selectedDate;
            remindMinutes = 15;
            calendarName = cal.defaultCalendar;
            const now = new Date();
            const h = cal.sameDay(cal.selectedDate, cal.today) ? Math.min(now.getHours() + 1, 23) : 9;
            startInput.text = String(h).padStart(2, '0') + ":00";
            endInput.text = String(Math.min(h + 1, 23)).padStart(2, '0') + ":" + (h + 1 > 23 ? "59" : "00");
        }

        anchors.fill: parent
        anchors.margins: -Theme.pad
        z: 999
        visible: opacity > 0
        opacity: open ? 1 : 0
        onOpenChanged: if (!open) cal.forceActiveFocus()

        Keys.onEscapePressed: open = false

        Behavior on opacity { NumberAnimation { duration: 150; easing.type: Easing.OutQuad } }

        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0.02, 0.02, 0.024, 0.86)

            MouseArea {
                anchors.fill: parent
                onClicked: addDialog.open = false
            }
        }

        Panel {
            id: dialogBox
            anchors.centerIn: parent
            width: parent.width - 28
            implicitHeight: dialogCol.implicitHeight + 32
            color: Theme.raised
            label: "NEW // " + (addDialog.isReminder ? "REMINDER" : "EVENT")
            scale: addDialog.open ? 1 : 0.96
            Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }

            MouseArea { anchors.fill: parent }

            ColumnLayout {
                id: dialogCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 16
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true

                    Sans {
                        text: addDialog.isReminder ? "New reminder" : "New event"
                        font.pixelSize: 18
                        font.weight: Font.Light
                        Layout.fillWidth: true
                    }
                    Chip {
                        text: "Event"
                        selected: !addDialog.isReminder
                        onClicked: addDialog.isReminder = false
                    }
                    Chip {
                        text: "Reminder"
                        accent: Theme.calm
                        selected: addDialog.isReminder
                        onClicked: addDialog.isReminder = true
                    }
                }

                DialogField {
                    id: titleInput
                    Layout.fillWidth: true
                    placeholderText: addDialog.isReminder ? "Remind me to…" : "Title"
                    onAccepted: if (addDialog.canAdd) cal.submitAdd()
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 4

                    TickButton {
                        glyph: String.fromCodePoint(0xF0141)
                        onClicked: addDialog.date = cal.addDays(addDialog.date, -1)
                    }
                    Mono {
                        Layout.preferredWidth: 84
                        horizontalAlignment: Text.AlignHCenter
                        text: cal.dayNames[addDialog.date.getDay()].slice(0, 3) + " " + Theme.pad2(addDialog.date.getDate()) + " " + cal.monthNames[addDialog.date.getMonth()].slice(0, 3)
                        color: Theme.paper
                    }
                    TickButton {
                        glyph: String.fromCodePoint(0xF0142)
                        onClicked: addDialog.date = cal.addDays(addDialog.date, 1)
                    }

                    Item { Layout.fillWidth: true }

                    DialogField {
                        id: startInput
                        visible: addDialog.isReminder || !addDialog.allDay
                        Layout.preferredWidth: 62
                        font.family: Theme.mono
                        font.pixelSize: 13
                        leftPadding: 8
                        horizontalAlignment: Text.AlignHCenter
                        inputMask: "99:99"
                        onAccepted: if (addDialog.canAdd) cal.submitAdd()
                    }
                    Mono {
                        visible: !addDialog.isReminder && !addDialog.allDay
                        text: "–"
                    }
                    DialogField {
                        id: endInput
                        visible: !addDialog.isReminder && !addDialog.allDay
                        Layout.preferredWidth: 62
                        font.family: Theme.mono
                        font.pixelSize: 13
                        leftPadding: 8
                        horizontalAlignment: Text.AlignHCenter
                        inputMask: "99:99"
                        onAccepted: if (addDialog.canAdd) cal.submitAdd()
                    }
                    Chip {
                        visible: !addDialog.isReminder
                        text: "All day"
                        selected: addDialog.allDay
                        onClicked: addDialog.allDay = !addDialog.allDay
                    }
                }

                Flow {
                    visible: !addDialog.isReminder
                    Layout.fillWidth: true
                    spacing: 6

                    Mono {
                        height: 24
                        verticalAlignment: Text.AlignVCenter
                        text: "Notify"
                        color: Theme.faint
                        rightPadding: 4
                    }

                    Repeater {
                        model: [{ "label": "None", "min": -1 }, { "label": "At start", "min": 0 }, { "label": "5m", "min": 5 }, { "label": "15m", "min": 15 }, { "label": "1h", "min": 60 }, { "label": "1d", "min": 1440 }]

                        Chip {
                            required property var modelData
                            text: modelData.label
                            selected: addDialog.remindMinutes === modelData.min
                            onClicked: addDialog.remindMinutes = modelData.min
                        }
                    }
                }

                Flow {
                    visible: addDialog.writableCalendars.length > 1
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: addDialog.writableCalendars

                        Chip {
                            required property var modelData
                            text: "■ " + modelData.name
                            accent: modelData.color
                            selected: addDialog.calendarName === modelData.name
                            onClicked: addDialog.calendarName = modelData.name
                        }
                    }
                }

                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    spacing: 8

                    TickButton {
                        text: "Cancel"
                        onClicked: addDialog.open = false
                    }
                    TickButton {
                        text: "Add"
                        active: addDialog.canAdd
                        enabledState: addDialog.canAdd
                        onClicked: cal.submitAdd()
                    }
                }
            }
        }
    }
}
