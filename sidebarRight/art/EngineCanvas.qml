import QtQuick

// Hosts one of the canvas art engines (render(ctx, w, h, elapsed), and
// optionally pointer(kind, x, y)). Ticks at `fps` only while active, visible
// and not paused; `tick` fires before each frame so the host can feed it.
Item {
    id: root

    property var engine: null
    property bool active: true
    property bool paused: false
    property int fps: 30
    property bool pointerEnabled: true
    property real lastTick: 0
    readonly property bool running: active && !paused && visible && engine !== null && width > 1 && height > 1

    signal tick()
    signal clicked(real x, real y)

    function repaint() {
        canvas.requestPaint();
    }

    onEngineChanged: {
        lastTick = Date.now();
        canvas.requestPaint();
    }

    Timer {
        interval: Math.round(1000 / root.fps)
        repeat: true
        running: root.running
        onRunningChanged: root.lastTick = Date.now()
        onTriggered: {
            root.tick();
            canvas.requestPaint();
        }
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
        enabled: root.pointerEnabled
        hoverEnabled: true
        cursorShape: Qt.CrossCursor
        onPositionChanged: mouse => {
            if (root.engine && root.engine.pointer)
                root.engine.pointer("move", mouse.x, mouse.y);
        }
        onPressed: mouse => {
            if (root.engine && root.engine.pointer)
                root.engine.pointer("down", mouse.x, mouse.y);
            root.clicked(mouse.x, mouse.y);
            canvas.requestPaint();
        }
        onExited: if (root.engine && root.engine.pointer) root.engine.pointer("leave", 0, 0)
    }
}
