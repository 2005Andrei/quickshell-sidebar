import QtQuick
import ".."
import "FishEngine.js" as Engine

// A clockwise school of white fish and stippled echoes (Chaldea "Fish
// murmuration"). Move the pointer through it to part the school.
Item {
    id: root

    property bool active: true
    property bool paused: false
    property real speed: 1
    property int fps: 30
    property int thinning: 2
    property var scene: null
    property color tint: Theme.lavender
    onTintChanged: if (scene) scene.tint = Theme.rgb(tint)
    property real lastTick: 0
    readonly property bool running: active && !paused && visible && scene !== null && width > 1 && height > 1

    function restart() {
        if (!scene)
            return;
        Engine.reset(scene);
        lastTick = Date.now();
        drawing.requestPaint();
    }

    function point(x, y, on) {
        if (!scene || width <= 0 || height <= 0)
            return;
        // the engine works in a fixed 720 x 954 frame, centred and scaled to fit
        const s = Math.min(width / 720, height / 954);
        const ox = (width - 720 * s) / 2, oy = (height - 954 * s) / 2;
        Engine.setPointer(scene, (x - ox) / (720 * s), (y - oy) / (954 * s), on);
    }

    Component.onCompleted: {
        scene = Engine.create();
        scene.clear = true;
        scene.tint = Theme.rgb(root.tint);
        scene.skipGrain = true;
        Engine.thin(scene, root.thinning);
        lastTick = Date.now();
        drawing.requestPaint();
        grain.requestPaint();
    }

    Timer {
        interval: Math.round(1000 / root.fps)
        repeat: true
        running: root.running
        onRunningChanged: root.lastTick = Date.now()
        onTriggered: {
            const now = Date.now();
            Engine.advance(root.scene, Math.max(0, (now - root.lastTick) / 1000), Math.max(0, root.speed));
            root.lastTick = now;
            drawing.requestPaint();
        }
    }

    // film grain never moves, so paint it once. Off by default: the school
    // draws on a clear background.
    property bool grainVisible: false
    Canvas {
        id: grain
        anchors.fill: parent
        visible: root.grainVisible
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            if (!root.scene)
                return;
            const ctx = getContext("2d");
            ctx.reset();
            const s = Math.min(width / 720, height / 954);
            ctx.translate((width - 720 * s) / 2, (height - 954 * s) / 2);
            ctx.scale(s, s);
            ctx.fillStyle = Theme.css(Theme.text, 0.025);
            ctx.beginPath();
            for (const d of root.scene.grain)
                ctx.rect(d[0], d[1], d[2], d[2]);
            ctx.fill();
        }
    }

    Canvas {
        id: drawing
        anchors.fill: parent
        renderStrategy: Canvas.Threaded
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            if (!root.scene || width < 2 || height < 2)
                return;
            const ctx = getContext("2d");
            ctx.reset();
            Engine.draw(ctx, root.scene, width, height);
        }
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        onPositionChanged: mouse => root.point(mouse.x, mouse.y, true)
        onEntered: root.point(mouseX, mouseY, true)
        onExited: root.point(0, 0, false)
        onCanceled: root.point(0, 0, false)
    }
}
