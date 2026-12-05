import QtQuick
import ".."
import "SpaceFishEngine.js" as Art

// Two skeletal, dotted fish drifting through the dark (Chaldea "Fish in space").
// Click to send them darting toward the pointer. Only animates while `active`.
Item {
    id: root

    property bool active: true
    property real detail: 0.8
    property bool trails: true
    property int fps: 30
    property color tint: Theme.text
    property color starTint: Theme.lavender
    property bool stars: true
    property var engine: null
    property real lastTick: 0
    readonly property bool running: active && visible && engine !== null && width > 1 && height > 1

    function configure() {
        if (engine)
            engine.configure({ "detail": detail, "trails": trails, "clear": true, "tint": Theme.rgb(tint), "starTint": Theme.rgb(starTint), "stars": stars });
    }

    function gather() {
        if (engine) {
            engine.action("gather");
            canvas.requestPaint();
        }
    }

    Component.onCompleted: {
        engine = Art.createArtEngine();
        configure();
        lastTick = Date.now();
        canvas.requestPaint();
    }
    onDetailChanged: configure()
    onTrailsChanged: configure()
    onTintChanged: configure()
    onStarsChanged: configure()

    Timer {
        interval: Math.round(1000 / root.fps)
        repeat: true
        running: root.running
        onRunningChanged: root.lastTick = Date.now()
        onTriggered: canvas.requestPaint()
    }

    Canvas {
        id: canvas
        anchors.fill: parent
        renderStrategy: Canvas.Threaded

        onPaint: {
            if (!root.engine || width < 2 || height < 2)
                return;
            const now = Date.now();
            const elapsed = root.running ? Math.max(0, (now - root.lastTick) / 1000) : 0;
            root.lastTick = now;
            const ctx = getContext("2d");
            ctx.reset();
            root.engine.render(ctx, width, height, elapsed);
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.CrossCursor
        onClicked: mouse => {
            if (root.engine) {
                root.engine.pointer("click", mouse.x, mouse.y);
                canvas.requestPaint();
            }
        }
    }
}
