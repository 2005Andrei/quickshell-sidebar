pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

// Month grid + agenda for the selected day.
// Data comes from scripts/calendarUtil/calendar_util.py (khal/vdirsyncer calendars + tasks).
Item {
    id: cal

    // colours (BottomGroup passes its own in)
    property color colOnSurface: "#CDD6F4"
    property color colSubtext: "#A6ADC8"
    property color colLayer2: "#313244"
    property color colPrimary: "#5d5fef"
    property color colReminder: "#cba6f7"
    property color colTask: "#89b4fa"
    property color colDanger: "#f38ba8"
    property color colModal: "#1c1c28"

    signal taskToggled(string uid, bool completed)

    readonly property string helper: Quickshell.shellDir + "/scripts/calendarUtil/calendar_util.py"
    readonly property string syncTasks: Quickshell.shellDir + "/scripts/taskUtil/sync-tasks"
    readonly property var monthNames: ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"]
    readonly property var dayNames: ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"]

    property date today: startOfDay(new Date())
    property date selectedDate: today
    property int viewYear: today.getFullYear()
    property int viewMonth: today.getMonth()

    // from the helper
    property var events: []
    property var dueTasks: []
    property var periodTasks: ({ "day": [], "week": [], "month": [] })
    property var calendars: []
    property string defaultCalendar: ""
    property bool syncConfigured: false
    property bool loadedOnce: false
    property string loadError: ""

    // derived
    property var dayMarkers: ({})
    property var agendaEvents: []  // events + reminders for the selected day
    property var agendaTasks: []   // due / day / week / month tasks, with section headers
    property int openTaskCount: 0
    property int agendaView: 0     // 0 = events, 1 = tasks; kept while changing days
    readonly property var agenda: agendaView === 0 ? agendaEvents : agendaTasks

    // ---------------------------------------------------------------- dates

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
    // "2026-12-04" or "2026-12-04T14:30" as local time (Date() would read the first as UTC)
    function parseLocal(s) {
        const m = s.match(/^(\d{4})-(\d\d)-(\d\d)(?:T(\d\d):(\d\d))?/);
        return m ? new Date(+m[1], +m[2] - 1, +m[3], +(m[4] || 0), +(m[5] || 0)) : new Date(NaN);
    }
    function hhmm(d) {
        return String(d.getHours()).padStart(2, '0') + ":" + String(d.getMinutes()).padStart(2, '0');
    }
    // monday-first grid start for the viewed month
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

    // keyboard, called from BottomGroup while this tab is showing
    function handleKey(event) {
        if (addDialog.open)
            return false;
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

    // ---------------------------------------------------------------- data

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

    // fetch the visible grid plus the next two days (for reminders)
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

    // add/delete, then reload (and push to iCloud/Google right away if vdirsyncer is set up)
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

    // the sidebar's tasks file changes whenever a task is added/completed anywhere
    FileView {
        path: Quickshell.env("HOME") + "/.local/share/tasks/tasks.json"
        watchChanges: true
        onFileChanged: cal.refresh()
    }

    // periodic refresh picks up vdirsyncer syncs; also rolls "today" over at midnight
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

    // ---------------------------------------------------------------- reminders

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

    // ---------------------------------------------------------------- add dialog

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

    // ================================================================ layout

    ColumnLayout {
        anchors.fill: parent
        anchors.leftMargin: 14
        anchors.rightMargin: 14
        anchors.bottomMargin: 10
        spacing: 6

        // month header
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: cal.monthNames[cal.viewMonth]
                font.pixelSize: 18
                font.weight: Font.DemiBold
                color: cal.colOnSurface
            }
            Text {
                text: cal.viewYear
                font.pixelSize: 18
                color: cal.colSubtext
            }

            Item {
                Layout.fillWidth: true
            }

            // back to today
            Rectangle {
                visible: opacity > 0
                opacity: (cal.viewYear !== cal.today.getFullYear() || cal.viewMonth !== cal.today.getMonth() || !cal.sameDay(cal.selectedDate, cal.today)) ? 1 : 0
                implicitWidth: todayText.implicitWidth + 20
                implicitHeight: 24
                radius: 12
                color: todayMouse.containsMouse ? Qt.alpha(cal.colPrimary, 0.25) : "transparent"
                border.width: 1
                border.color: Qt.alpha(cal.colPrimary, 0.7)

                Text {
                    id: todayText
                    anchors.centerIn: parent
                    text: "Today"
                    font.pixelSize: 12
                    color: cal.colOnSurface
                }
                MouseArea {
                    id: todayMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: cal.selectDate(cal.today)
                }
                Behavior on opacity {
                    NumberAnimation { duration: 150 }
                }
                Behavior on color {
                    ColorAnimation { duration: 120 }
                }
            }

            // vdirsyncer (only once setup-sync.sh has been run)
            IconButton {
                visible: cal.syncConfigured
                icon: "\uf021"
                iconRotation: syncSpin.angle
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

            IconButton {
                icon: ""
                onClicked: cal.showMonth(cal.viewYear, cal.viewMonth - 1)
            }
            IconButton {
                icon: ""
                onClicked: cal.showMonth(cal.viewYear, cal.viewMonth + 1)
            }
        }

        // weekday initials
        Row {
            Layout.fillWidth: true
            Layout.topMargin: 4

            Repeater {
                model: ["M", "T", "W", "T", "F", "S", "S"]

                Text {
                    required property string modelData
                    required property int index
                    width: (cal.width - 28) / 7
                    horizontalAlignment: Text.AlignHCenter
                    text: modelData
                    font.pixelSize: 11
                    font.weight: Font.DemiBold
                    color: cal.colSubtext
                    opacity: index >= 5 ? 0.55 : 0.8
                }
            }
        }

        // day grid
        Item {
            id: gridBox
            Layout.fillWidth: true
            implicitHeight: 6 * 34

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

                transform: Translate {
                    id: gridShift
                }

                ParallelAnimation {
                    id: gridIntro
                    NumberAnimation {
                        id: gridSlide
                        target: gridShift
                        property: "x"
                        to: 0
                        duration: 260
                        easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        target: dayGrid
                        property: "opacity"
                        from: 0.2
                        to: 1
                        duration: 220
                    }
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
                        readonly property var markers: cal.dayMarkers[cal.ymd(day)] || []

                        width: dayGrid.width / 7
                        height: 34

                        Rectangle {
                            id: dayBubble
                            anchors.centerIn: parent
                            width: 30
                            height: 30
                            radius: 15
                            color: cell.isToday ? cal.colPrimary : cell.isSelected ? Qt.alpha(cal.colPrimary, 0.18) : cellMouse.containsMouse ? Qt.alpha(cal.colLayer2, 0.9) : "transparent"
                            border.width: cell.isSelected && !cell.isToday ? 1.5 : 0
                            border.color: cal.colPrimary
                            scale: cellMouse.pressed ? 0.88 : 1

                            Behavior on color {
                                ColorAnimation { duration: 120 }
                            }
                            Behavior on scale {
                                NumberAnimation { duration: 120; easing.type: Easing.OutQuad }
                            }
                        }

                        Text {
                            anchors.centerIn: dayBubble
                            anchors.verticalCenterOffset: cell.markers.length > 0 ? -3 : 0
                            text: cell.day.getDate()
                            font.pixelSize: 13
                            font.weight: cell.isToday || cell.isSelected ? Font.DemiBold : Font.Normal
                            color: cell.isToday ? "white" : cal.colOnSurface
                            opacity: cell.inMonth ? 1 : 0.3
                        }

                        Row {
                            anchors.horizontalCenter: dayBubble.horizontalCenter
                            anchors.bottom: dayBubble.bottom
                            anchors.bottomMargin: 5
                            spacing: 2
                            opacity: cell.inMonth ? 1 : 0.4

                            Repeater {
                                model: cell.markers

                                Rectangle {
                                    required property color modelData
                                    width: 4
                                    height: 4
                                    radius: 2
                                    color: cell.isToday ? "white" : modelData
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

        Rectangle {
            Layout.fillWidth: true
            Layout.topMargin: 4
            implicitHeight: 1
            color: cal.colLayer2
        }

        // agenda header
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 4

            Text {
                text: cal.dayTitle(cal.selectedDate)
                font.pixelSize: 15
                font.weight: Font.DemiBold
                color: cal.colOnSurface
            }
            Text {
                visible: text !== ""
                text: cal.sameDay(cal.selectedDate, cal.today) || cal.sameDay(cal.selectedDate, cal.addDays(cal.today, 1)) || cal.sameDay(cal.selectedDate, cal.addDays(cal.today, -1)) ? cal.dayNames[cal.selectedDate.getDay()] + ", " + cal.selectedDate.getDate() + " " + cal.monthNames[cal.selectedDate.getMonth()].slice(0, 3) : ""
                font.pixelSize: 12
                color: cal.colSubtext
                Layout.leftMargin: 4
            }
            Item {
                Layout.fillWidth: true
            }

            // Events / Tasks switch, same look as the pomodoro Focus/Break one
            Item {
                id: viewSwitch
                implicitWidth: 2 * 76
                implicitHeight: 26

                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: cal.colLayer2
                    opacity: 0.6
                }

                Rectangle {
                    width: parent.width / 2
                    height: parent.height
                    radius: height / 2
                    x: cal.agendaView * parent.width / 2
                    color: Qt.alpha(cal.colPrimary, 0.25)
                    border.width: 1
                    border.color: Qt.alpha(cal.colPrimary, 0.6)

                    Behavior on x {
                        NumberAnimation { duration: 250; easing.type: Easing.OutCubic }
                    }
                }

                Row {
                    anchors.fill: parent

                    Repeater {
                        model: [{ "label": "Events", "count": cal.agendaEvents.length }, { "label": "Tasks", "count": cal.openTaskCount }]

                        Item {
                            id: viewOption
                            required property var modelData
                            required property int index
                            readonly property bool active: cal.agendaView === index

                            width: viewSwitch.width / 2
                            height: viewSwitch.height

                            Row {
                                anchors.centerIn: parent
                                spacing: 5

                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: viewOption.modelData.label
                                    font.pixelSize: 12
                                    font.weight: viewOption.active ? Font.DemiBold : Font.Normal
                                    color: viewOption.active ? cal.colOnSurface : cal.colSubtext

                                    Behavior on color {
                                        ColorAnimation { duration: 200 }
                                    }
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    visible: viewOption.modelData.count > 0
                                    text: viewOption.modelData.count
                                    font.pixelSize: 11
                                    font.weight: Font.DemiBold
                                    color: viewOption.active ? Qt.lighter(cal.colPrimary, 1.5) : cal.colSubtext
                                    opacity: viewOption.active ? 1 : 0.7
                                }
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: cal.setAgendaView(viewOption.index)
                            }
                        }
                    }
                }
            }

            // add event / reminder (events view only)
            Rectangle {
                Layout.leftMargin: 4
                implicitWidth: 28
                implicitHeight: 28
                radius: 9
                opacity: cal.agendaView === 0 ? 1 : 0
                enabled: cal.agendaView === 0

                Behavior on opacity {
                    NumberAnimation { duration: 150 }
                }
                color: addMouse.containsMouse ? Qt.lighter(cal.colPrimary, 1.15) : cal.colPrimary
                scale: addMouse.pressed ? 0.85 : 1

                Rectangle {
                    anchors.centerIn: parent
                    width: 12
                    height: 2
                    radius: 1
                    color: "white"
                }
                Rectangle {
                    anchors.centerIn: parent
                    width: 2
                    height: 12
                    radius: 1
                    color: "white"
                }
                MouseArea {
                    id: addMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: cal.openAddDialog()
                }
                Behavior on scale {
                    NumberAnimation { duration: 120; easing.type: Easing.OutQuad }
                }
            }
        }

        // agenda list
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            Column {
                anchors.centerIn: parent
                spacing: 6
                visible: cal.loadedOnce && cal.agenda.length === 0
                opacity: 0.8

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: cal.loadError !== "" ? "" : cal.agendaView === 0 ? "" : ""
                    font.pixelSize: 20
                    color: cal.colSubtext
                }
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: cal.loadError !== "" ? cal.loadError : cal.agendaView === 0 ? "Nothing planned" : "No tasks for this day"
                    font.pixelSize: 14
                    color: "#757575"
                }
            }

            ListView {
                id: agendaList
                anchors.fill: parent
                clip: true
                spacing: 2
                model: cal.agenda
                boundsBehavior: Flickable.StopAtBounds

                transform: Translate {
                    id: listShift
                }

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
                }
            }
        }
    }

    // ================================================================ components

    component IconButton: Rectangle {
        id: iconBtn
        property string icon: ""
        property real iconRotation: 0
        signal clicked

        implicitWidth: 26
        implicitHeight: 26
        radius: 13
        color: iconMouse.containsMouse ? Qt.alpha(cal.colLayer2, 0.9) : "transparent"

        Text {
            anchors.centerIn: parent
            text: iconBtn.icon
            rotation: iconBtn.iconRotation
            font.pixelSize: 11
            color: iconMouse.containsMouse ? cal.colOnSurface : cal.colSubtext
        }
        MouseArea {
            id: iconMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: iconBtn.clicked()
        }
        Behavior on color {
            ColorAnimation { duration: 120 }
        }
    }

    component AgendaRow: Item {
        id: row
        required property var modelData
        required property int index
        readonly property string type: modelData.type

        width: ListView.view ? ListView.view.width : 0
        height: type === "header" ? 26 : 42

        HoverHandler {
            id: rowHover
        }

        // section header, same style as the world clock title
        RowLayout {
            visible: row.type === "header"
            anchors.fill: parent
            anchors.topMargin: row.index === 0 ? 0 : 6
            spacing: 7

            Text {
                text: row.modelData.icon || ""
                font.pixelSize: 11
                color: cal.colTask
            }
            Text {
                text: row.modelData.text || ""
                font.pixelSize: 11
                font.weight: Font.Bold
                font.capitalization: Font.AllUppercase
                color: cal.colSubtext
                Layout.fillWidth: true
            }
        }

        Rectangle {
            visible: row.type !== "header"
            anchors.fill: parent
            radius: 8
            color: rowHover.hovered ? Qt.alpha(cal.colLayer2, 0.55) : "transparent"
            Behavior on color {
                ColorAnimation { duration: 120 }
            }
        }

        RowLayout {
            visible: row.type !== "header"
            anchors.fill: parent
            anchors.leftMargin: 6
            anchors.rightMargin: 4
            spacing: 10
            opacity: row.modelData.past ? 0.5 : 1

            // event: colour bar; reminder: bell; task: checkbox
            Item {
                implicitWidth: 18
                implicitHeight: 30

                Rectangle {
                    visible: row.type === "event"
                    anchors.centerIn: parent
                    width: 4
                    height: 28
                    radius: 2
                    color: row.modelData.color || cal.colPrimary
                }
                Text {
                    visible: row.type === "reminder"
                    anchors.centerIn: parent
                    text: ""
                    font.pixelSize: 14
                    color: cal.colReminder
                }
                Rectangle {
                    id: taskCheck
                    visible: row.type === "task"
                    anchors.centerIn: parent
                    width: 18
                    height: 18
                    radius: 9
                    color: row.modelData.completed ? cal.colPrimary : (checkMouse.containsMouse ? Qt.alpha(cal.colPrimary, 0.2) : "transparent")
                    border.width: 2
                    border.color: row.modelData.completed || checkMouse.containsMouse ? cal.colPrimary : "#8f90a6"
                    scale: checkMouse.pressed ? 0.85 : 1

                    Text {
                        anchors.centerIn: parent
                        text: ""
                        font.pixelSize: 9
                        color: "white"
                        visible: row.modelData.completed === true
                    }
                    MouseArea {
                        id: checkMouse
                        anchors.fill: parent
                        anchors.margins: -6
                        enabled: row.type === "task"
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: cal.toggleTask(row.modelData.uid)
                    }
                    Behavior on color {
                        ColorAnimation { duration: 150 }
                    }
                    Behavior on scale {
                        NumberAnimation { duration: 120 }
                    }
                }
            }

            // time column
            Column {
                visible: row.type === "event" || row.type === "reminder"
                Layout.preferredWidth: 42
                spacing: 1

                Text {
                    text: row.modelData.time || ""
                    font.pixelSize: row.modelData.time === "All day" ? 11 : 13
                    font.weight: Font.Medium
                    color: cal.colOnSurface
                }
                Text {
                    visible: text !== ""
                    text: row.modelData.until || ""
                    font.pixelSize: 11
                    color: cal.colSubtext
                }
            }

            Column {
                Layout.fillWidth: true
                spacing: 1

                Text {
                    width: parent.width
                    text: row.modelData.title || ""
                    elide: Text.ElideRight
                    font.pixelSize: 14
                    font.strikeout: row.modelData.completed === true
                    color: row.modelData.completed === true ? "#8f90a6" : cal.colOnSurface
                }
                Text {
                    width: parent.width
                    visible: text !== ""
                    text: row.modelData.sub || ""
                    elide: Text.ElideRight
                    font.pixelSize: 11
                    color: cal.colSubtext
                }
            }

            // delete (events/reminders in writable calendars)
            Rectangle {
                visible: (row.type === "event" || row.type === "reminder") && row.modelData.writable === true
                implicitWidth: 26
                implicitHeight: 26
                radius: 8
                opacity: rowHover.hovered ? 1 : 0
                color: delMouse.containsMouse ? Qt.alpha(cal.colDanger, 0.15) : "transparent"

                Text {
                    anchors.centerIn: parent
                    text: ""
                    font.pixelSize: 13
                    color: delMouse.containsMouse ? cal.colDanger : "#8f90a6"
                }
                MouseArea {
                    id: delMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: cal.deleteEvent(row.modelData.uid)
                }
                Behavior on opacity {
                    NumberAnimation { duration: 150 }
                }
            }
        }
    }

    // small pill used for choices in the dialog
    component Chip: Rectangle {
        id: chip
        property string text: ""
        property bool selected: false
        property color accent: cal.colPrimary
        signal clicked

        implicitWidth: chipText.implicitWidth + 18
        implicitHeight: 26
        radius: 13
        color: selected ? Qt.alpha(accent, 0.25) : chipMouse.containsMouse ? Qt.rgba(1, 1, 1, 0.06) : "transparent"
        border.width: 1
        border.color: selected ? Qt.alpha(accent, 0.8) : Qt.rgba(1, 1, 1, 0.1)

        Text {
            id: chipText
            anchors.centerIn: parent
            text: chip.text
            font.pixelSize: 12
            font.weight: chip.selected ? Font.DemiBold : Font.Normal
            color: chip.selected ? cal.colOnSurface : cal.colSubtext
        }
        MouseArea {
            id: chipMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: chip.clicked()
        }
        Behavior on color {
            ColorAnimation { duration: 120 }
        }
        Behavior on border.color {
            ColorAnimation { duration: 120 }
        }
    }

    component DialogField: TextField {
        color: "white"
        font.pixelSize: 15
        padding: 10
        leftPadding: 13
        placeholderTextColor: "#6c7086"
        selectByMouse: true
        background: Rectangle {
            radius: 12
            implicitHeight: 30
            color: "transparent"
            border.color: parent.activeFocus ? Qt.alpha(cal.colPrimary, 0.8) : Qt.rgba(1, 1, 1, 0.08)
            border.width: 2
            Behavior on border.color {
                ColorAnimation { duration: 150 }
            }
        }
    }

    // ---------------------------------------------------------------- dialog (same look as "Add Task")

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
            // next full hour (today) or 09:00
            const now = new Date();
            const h = cal.sameDay(cal.selectedDate, cal.today) ? Math.min(now.getHours() + 1, 23) : 9;
            startInput.text = String(h).padStart(2, '0') + ":00";
            endInput.text = String(Math.min(h + 1, 23)).padStart(2, '0') + ":" + (h + 1 > 23 ? "59" : "00");
        }

        anchors.fill: parent
        z: 999
        visible: opacity > 0
        opacity: open ? 1 : 0
        onOpenChanged: if (!open) cal.forceActiveFocus()

        Keys.onEscapePressed: open = false

        Behavior on opacity {
            NumberAnimation { duration: 150; easing.type: Easing.OutQuad }
        }

        Rectangle {
            anchors.fill: parent
            radius: 15
            color: "#80000000"

            MouseArea {
                anchors.fill: parent
                onClicked: addDialog.open = false
            }
        }

        Rectangle {
            id: dialogBox
            anchors.centerIn: parent
            width: Math.min(parent.width - 24, 420)
            implicitHeight: dialogCol.implicitHeight + 32
            color: cal.colModal
            radius: 8
            scale: addDialog.open ? 1 : 0.96

            Behavior on scale {
                NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
            }

            MouseArea {
                anchors.fill: parent
            }

            ColumnLayout {
                id: dialogCol
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 16
                spacing: 12

                RowLayout {
                    Layout.fillWidth: true

                    Label {
                        text: addDialog.isReminder ? "New reminder" : "New event"
                        font.pixelSize: 18
                        font.bold: true
                        color: "white"
                        Layout.fillWidth: true
                    }

                    Chip {
                        text: "Event"
                        selected: !addDialog.isReminder
                        onClicked: addDialog.isReminder = false
                    }
                    Chip {
                        text: "Reminder"
                        accent: cal.colReminder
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

                // date + time
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6

                    IconButton {
                        icon: ""
                        onClicked: addDialog.date = cal.addDays(addDialog.date, -1)
                    }
                    Text {
                        Layout.preferredWidth: 86
                        horizontalAlignment: Text.AlignHCenter
                        text: cal.dayNames[addDialog.date.getDay()].slice(0, 3) + " " + addDialog.date.getDate() + " " + cal.monthNames[addDialog.date.getMonth()].slice(0, 3)
                        font.pixelSize: 13
                        font.weight: Font.Medium
                        color: cal.colOnSurface
                    }
                    IconButton {
                        icon: ""
                        onClicked: addDialog.date = cal.addDays(addDialog.date, 1)
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    DialogField {
                        id: startInput
                        visible: addDialog.isReminder || !addDialog.allDay
                        Layout.preferredWidth: 66
                        font.pixelSize: 14
                        leftPadding: 10
                        horizontalAlignment: Text.AlignHCenter
                        inputMask: "99:99"
                        onAccepted: if (addDialog.canAdd) cal.submitAdd()
                    }
                    Text {
                        visible: !addDialog.isReminder && !addDialog.allDay
                        text: "–"
                        color: cal.colSubtext
                    }
                    DialogField {
                        id: endInput
                        visible: !addDialog.isReminder && !addDialog.allDay
                        Layout.preferredWidth: 66
                        font.pixelSize: 14
                        leftPadding: 10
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

                // notification lead time (reminders always fire at their time)
                Flow {
                    visible: !addDialog.isReminder
                    Layout.fillWidth: true
                    spacing: 6

                    Text {
                        height: 26
                        verticalAlignment: Text.AlignVCenter
                        text: "  Notify"
                        font.pixelSize: 12
                        color: cal.colSubtext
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

                // which calendar (only when there's a choice, e.g. after adding iCloud)
                Flow {
                    visible: addDialog.writableCalendars.length > 1
                    Layout.fillWidth: true
                    spacing: 6

                    Repeater {
                        model: addDialog.writableCalendars

                        Chip {
                            required property var modelData
                            text: "●  " + modelData.name
                            accent: modelData.color
                            selected: addDialog.calendarName === modelData.name
                            onClicked: addDialog.calendarName = modelData.name
                        }
                    }
                }

                RowLayout {
                    Layout.alignment: Qt.AlignRight
                    spacing: 10

                    DialogButton {
                        text: "Cancel"
                        onClicked: addDialog.open = false
                    }
                    DialogButton {
                        text: "Add"
                        enabled: addDialog.canAdd
                        onClicked: cal.submitAdd()
                    }
                }
            }
        }
    }

    component DialogButton: Button {
        id: dbtn
        flat: true
        padding: 10
        implicitWidth: 80
        hoverEnabled: true
        scale: hovered ? 1.05 : 1
        opacity: enabled ? 1 : 0.4

        contentItem: Text {
            text: dbtn.text
            color: "white"
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle {
            radius: 15
            color: "transparent"
            border.color: cal.colPrimary
            border.width: dbtn.hovered ? 1 : 0.5
        }
        Behavior on scale {
            NumberAnimation { duration: 200; easing.type: Easing.OutBack }
        }
    }
}
