import QtQuick
import ".."
import "ResonanceEngine.js" as Engine

// A wire ring of dotted rows (Chaldea "Resonance sculpture") that listens to
// whatever is playing: bass squeezes it, treble ripples the rim. Without music
// it turns slowly. Only animates while `active`.
Item {
    id: root

    property bool active: true
    property bool paused: false
    property real speed: 1
    // from NowPlaying: music is playing, and its bass / treble (0..1)
    property bool live: false
    property real bass: 0
    property real treble: 0
    property color tint: Theme.text
    property color accent: Theme.lavender
    property int rows: 15
    property var engine: null
    property real lastTick: 0
    readonly property bool running: active && !paused && visible && engine !== null && width > 1 && height > 1

    function configure() {
        if (engine)
            engine.configure({ "rows": rows, "line": Theme.rgb(tint), "accent": Theme.rgb(accent) });
    }

    Component.onCompleted: {
        engine = Engine.createEngine();
        configure();
        lastTick = Date.now();
        canvas.requestPaint();
    }
    onTintChanged: configure()
    onAccentChanged: configure()
    onRowsChanged: configure()

    Timer {
        // quicker while the music drives it, gentle otherwise
        interval: root.live ? 33 : 50
        repeat: true
        running: root.running
        onRunningChanged: root.lastTick = Date.now()
        onTriggered: {
            root.engine.feed(root.live, root.bass, root.treble);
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
            const elapsed = root.running ? Math.max(0, (now - root.lastTick) / 1000) * root.speed : 0;
            root.lastTick = now;
            const ctx = getContext("2d");
            ctx.reset();
            root.engine.render(ctx, width, height, elapsed);
        }
    }
}
