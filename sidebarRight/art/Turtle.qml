pragma ComponentBehavior: Bound
import QtQuick
import ".."
import "TurtlePaint.js" as Paint

// A painted sea turtle swimming over the dark sea. Its parts (shell, head,
// four flippers) are painted once as watercolour dabs; swimming only moves
// and turns them, so it costs very little.
//
// It swims in bouts: a few strokes of the front flippers (a quick downstroke
// for thrust, a slower feathered recovery), then a glide with the flippers
// tucked back. The rear flippers steer, the shell banks into turns, and the
// head leads. Click anywhere to call it there; click the turtle to make it dart.
Item {
    id: root

    property bool active: true
    property bool paused: false
    property real speed: 1

    // shell length, in pixels
    readonly property real size: Math.max(60, Math.min(width * .48, height * .38))

    // where it is, where it points (radians, 0 = up), how fast it goes
    property real px: width / 2
    property real py: height * .55
    property real heading: -0.3
    property real velocity: 0
    property real turn: 0
    // stroke cycle 0..1, and whether it is stroking or gliding
    property real phase: 0
    property bool stroking: true
    property int strokesLeft: 3
    property real glideLeft: 0
    property real burst: 0
    property real targetX: width * .3
    property real targetY: height * .3
    property real targetAge: 0

    readonly property var palette: ({
        "teal": [148, 226, 213], "sapphire": [116, 199, 236], "blue": [137, 180, 250],
        "deep": [52, 104, 138], "peach": [250, 179, 135], "cream": [249, 226, 175],
        "green": [166, 227, 161], "ink": [17, 17, 27]
    })

    readonly property bool running: active && !paused && visible && width > 10 && height > 10

    function restart() {
        px = width / 2;
        py = height * .6;
        heading = 0;
        velocity = 0;
        pickTarget();
    }

    function pickTarget() {
        const m = size * .7;
        targetX = m + Math.random() * Math.max(1, width - 2 * m);
        targetY = m + Math.random() * Math.max(1, height - 2 * m);
        targetAge = 0;
    }

    // flipper sweep, in degrees: forward (-) to back (+)
    function frontAngle() {
        if (!stroking)
            return 52;
        const f = phase;
        const ease = t => t * t * (3 - 2 * t);
        return f < .38 ? -38 + 92 * ease(f / .38) : 54 - 92 * ease((f - .38) / .62);
    }

    function step(dt) {
        dt *= speed;
        // steer toward the target, the way a turtle does: gradually
        const dx = targetX - px, dy = targetY - py;
        let want = Math.atan2(dx, -dy) - heading;
        while (want > Math.PI) want -= 2 * Math.PI;
        while (want < -Math.PI) want += 2 * Math.PI;
        const turnTo = Math.max(-1, Math.min(1, want * 1.4));
        turn += (turnTo - turn) * Math.min(1, dt * 2.5);
        heading += turn * dt * (.55 + burst * .8);

        // strokes and glides
        if (stroking) {
            const before = phase;
            phase += dt * (.62 + burst * .9);
            const down = phase < .38;
            if (down)
                velocity += dt * size * (1.05 + burst * 2.2);
            if (phase >= 1) {
                phase -= 1;
                strokesLeft -= 1;
                if (strokesLeft <= 0 && burst < .1) {
                    stroking = false;
                    glideLeft = 1.4 + Math.random() * 1.8;
                }
            }
        } else {
            glideLeft -= dt;
            if (glideLeft <= 0) {
                stroking = true;
                phase = 0;
                strokesLeft = 2 + Math.floor(Math.random() * 3);
            }
        }
        burst = Math.max(0, burst - dt * .5);
        velocity *= Math.exp(-dt * 1.15);

        px += Math.sin(heading) * velocity * dt;
        py -= Math.cos(heading) * velocity * dt;

        targetAge += dt;
        if (Math.hypot(dx, dy) < size * .6 || targetAge > 9)
            pickTarget();

        // keep it in the water: if it drifts off one edge, it comes back from the other
        const m = size * .9;
        if (px < -m) px = width + m * .9;
        if (px > width + m) px = -m * .9;
        if (py < -m) py = height + m * .9;
        if (py > height + m) py = -m * .9;
    }

    Component.onCompleted: pickTarget()

    Timer {
        interval: 33
        repeat: true
        running: root.running
        property real last: Date.now()
        onRunningChanged: last = Date.now()
        onTriggered: {
            const now = Date.now();
            root.step(Math.min(.05, (now - last) / 1000));
            last = now;
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.CrossCursor
        onClicked: mouse => {
            const hit = Math.hypot(mouse.x - root.px, mouse.y - root.py) < root.size * .55;
            if (hit) {
                // startled: dart off, away from the pointer
                root.burst = 1;
                root.stroking = true;
                root.strokesLeft = 4;
                const away = Math.atan2(root.px - mouse.x, -(root.py - mouse.y));
                root.targetX = root.px + Math.sin(away) * root.size * 3;
                root.targetY = root.py - Math.cos(away) * root.size * 3;
            } else {
                root.targetX = mouse.x;
                root.targetY = mouse.y;
                root.burst = Math.max(root.burst, .35);
                root.stroking = true;
                root.strokesLeft = Math.max(root.strokesLeft, 3);
            }
            root.targetAge = 0;
        }
    }

    // its shadow on the sea floor, far below
    Canvas {
        id: shadow
        width: root.size * 1.3
        height: root.size * 1.5
        x: root.px - width / 2 + root.size * .18
        y: root.py - height / 2 + root.size * .3
        rotation: root.heading * 180 / Math.PI
        opacity: .55
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const g = ctx.createRadialGradient(width / 2, height / 2, 0, width / 2, height / 2, width * .42);
            g.addColorStop(0, "rgba(5,8,16,0.55)");
            g.addColorStop(1, "rgba(5,8,16,0)");
            ctx.save();
            ctx.translate(width / 2, height / 2);
            ctx.scale(1, height / width);
            ctx.translate(-width / 2, -height / 2);
            ctx.fillStyle = g;
            ctx.fillRect(0, 0, width, width);
            ctx.restore();
        }
    }

    // the turtle: a zero-size frame at its centre, turned to its heading
    Item {
        id: body
        x: root.px
        y: root.py
        rotation: root.heading * 180 / Math.PI

        readonly property real s: root.size
        readonly property real fore: root.frontAngle()
        // rear flippers trail and steer: they splay toward the turn
        readonly property real steer: root.turn * 22

        // ----- rear flippers (under the shell)
        Limb {
            kind: "paddle"
            side: 1
            seed: 61
            rootX: body.s * .15
            rootY: body.s * .36
            w: body.s * .3
            h: body.s * .2
            angle: 58 + body.steer + 6 * Math.sin(root.phase * Math.PI * 2)
        }
        Limb {
            kind: "paddle"
            side: -1
            seed: 67
            rootX: -body.s * .15
            rootY: body.s * .36
            w: body.s * .3
            h: body.s * .2
            angle: 58 - body.steer + 6 * Math.sin(root.phase * Math.PI * 2)
        }

        // ----- front flippers
        Limb {
            kind: "flipper"
            side: 1
            seed: 41
            rootX: body.s * .22
            rootY: -body.s * .22
            w: body.s * .72
            h: body.s * .34
            angle: body.fore - root.turn * 8
        }
        Limb {
            kind: "flipper"
            side: -1
            seed: 43
            rootX: -body.s * .22
            rootY: -body.s * .22
            w: body.s * .72
            h: body.s * .34
            angle: body.fore + root.turn * 8
        }

        // ----- head, leading the turn
        Canvas {
            id: head
            width: body.s * .3
            height: body.s * .38
            x: -width / 2
            y: -body.s * .5 - height * .78
            transform: Rotation {
                origin.x: head.width / 2
                origin.y: head.height
                angle: Math.max(-18, Math.min(18, root.turn * 24))
            }
            onPaint: Paint.paintHead(getContext("2d"), width, height, root.palette)
            onWidthChanged: requestPaint()
        }

        // ----- shell, banking into turns
        Canvas {
            id: shell
            width: body.s * .74
            height: body.s
            x: -width / 2
            y: -height / 2
            transform: Scale {
                origin.x: shell.width / 2
                origin.y: shell.height / 2
                xScale: 1 - Math.min(.14, Math.abs(root.turn) * .1) - (root.stroking ? .03 * Math.sin(root.phase * Math.PI * 2) : 0)
            }
            onPaint: Paint.paintShell(getContext("2d"), width, height, root.palette)
            onWidthChanged: requestPaint()
        }
    }

    // a limb painted once, hinged at its root. side = -1 mirrors it.
    component Limb: Item {
        id: limb

        property string kind: "flipper"
        property int side: 1
        property int seed: 1
        property real rootX: 0
        property real rootY: 0
        property real w: 10
        property real h: 10
        property real angle: 0

        x: rootX
        y: rootY
        transform: Scale { xScale: limb.side }

        Canvas {
            id: paintArea
            x: 0
            y: -limb.h * .3
            width: limb.w
            height: limb.h
            transform: Rotation {
                origin.x: 0
                origin.y: limb.h * .3
                angle: limb.angle
            }
            onPaint: {
                const ctx = getContext("2d");
                if (limb.kind === "flipper")
                    Paint.paintFlipper(ctx, width, height, root.palette, limb.seed);
                else
                    Paint.paintPaddle(ctx, width, height, root.palette, limb.seed);
            }
            onWidthChanged: requestPaint()
        }
    }
}
