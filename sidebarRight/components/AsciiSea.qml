import QtQuick
import ".."

// The view from the wallpaper, in plain ASCII: two window panes split by a mullion,
// dusk sky with a few stars, a pink glow on the horizon, a low ridge on the
// left, and a sea whose rows drift at different speeds. A breaking line of
// foam runs along the bottom. Only ticks while `running`.
Item {
    id: sea

    property bool running: true
    property int cols: 37
    property real t: 0
    property int fontSize: 11

    // every character sits in its own cell, so the art stays square whatever
    // the font's spacing (Geist Mono has no no-break space, for one)
    readonly property real cell: Math.round(fontSize * 0.62 * 10) / 10
    readonly property real lineH: Math.round(fontSize * 1.2)

    implicitWidth: cols * cell
    implicitHeight: lines.length * lineH

    // the ridge in the left pane, as on the photo; right pane stays flat
    readonly property string ridge: "  __.--''`-.__,-''`--.._____  "
    readonly property int paneA: 18   // left pane width, inside the frame
    readonly property int paneB: cols - paneA - 3

    function hash(n) {
        const v = Math.sin(n * 127.1 + 311.7) * 43758.5453;
        return v - Math.floor(v);
    }

    // a row is a list of runs: [{ "t": text, "c": colour }, ...]
    function span(text, colour) {
        return [{ "t": text, "c": String(colour) }];
    }

    // one row of the view: frame | left pane | mullion | right pane | frame
    function framed(left, right, colour) {
        const f = Theme.surface2;
        return span("|", f).concat(span(left, colour), span("|", f), span(right, colour), span("|", f));
    }

    function stars(row, width, offset) {
        let s = "";
        for (let i = 0; i < width; i++) {
            const h = hash(row * 97 + i + offset);
            if (h > 0.88) {
                const tw = hash(h * 1000 + Math.floor(sea.t * 0.9 + h * 7));
                s += tw > 0.75 ? "*" : tw > 0.2 ? "." : " ";
            } else {
                s += " ";
            }
        }
        return s;
    }

    // the pink band above the horizon, shimmering slowly
    function glow(width, offset) {
        let s = "";
        const drift = Math.floor(sea.t * 0.3);
        for (let i = 0; i < width; i++) {
            const h = hash((i + offset + drift) * 3.1);
            s += h < 0.42 ? "-" : h < 0.62 ? "." : " ";
        }
        return s;
    }

    function water(row, width, offset, speed, density) {
        let s = "";
        const shift = Math.floor(sea.t * speed);
        for (let i = 0; i < width; i++) {
            const h = hash((i + offset + shift) * 13 + row * 31);
            s += h < density * 0.45 ? "~" : h < density ? "-" : " ";
        }
        return s;
    }

    function foam(width, offset) {
        // a wave line that rolls in and pulls back
        const reach = Math.round((Math.sin(sea.t * 0.55) * 0.5 + 0.5) * 3);
        let s = "";
        for (let i = 0; i < width; i++) {
            const h = hash(i + offset + Math.floor(sea.t * 0.8) * 3);
            s += h < 0.18 + reach * 0.12 ? "~" : h < 0.5 ? "." : " ";
        }
        return s;
    }

    function compose() {
        const a = paneA, b = paneB;
        const f = Theme.surface2;
        const out = [];
        out.push(span("+" + "-".repeat(a) + "+" + "-".repeat(b) + "+", f));
        out.push(framed(stars(0, a, 0), stars(0, b, 50), Theme.blue));
        out.push(framed(stars(1, a, 0), stars(1, b, 50), Theme.lavender));
        // dusk: the pink band sits just above the horizon
        out.push(framed(glow(a, 0), glow(b, 30), Theme.pink));
        out.push(span("|", f).concat(span(ridge.slice(0, a), Theme.overlay2), span("|", f), span("_".repeat(b), Theme.overlay1), span("|", f)));
        out.push(framed(water(0, a, 0, 1.6, 0.7), water(0, b, 40, 1.6, 0.7), Theme.sapphire));
        out.push(framed(water(1, a, 0, -1.1, 0.6), water(1, b, 40, -1.1, 0.6), Theme.blue));
        out.push(framed(water(2, a, 0, 0.7, 0.5), water(2, b, 40, 0.7, 0.5), Theme.overlay2));
        // the railing across both panes, then the beach below it
        out.push(span("|" + "=".repeat(a) + "|" + "=".repeat(b) + "|", f));
        out.push(framed(foam(a, 0), foam(b, 70), Theme.overlay0));
        out.push(span("+" + "-".repeat(a) + "+" + "-".repeat(b) + "+", f));
        return out;
    }

    property var lines: compose()

    Timer {
        interval: 420
        repeat: true
        running: sea.running && sea.visible
        onTriggered: {
            sea.t += 1;
            sea.lines = sea.compose();
            canvas.requestPaint();
        }
    }

    Canvas {
        id: canvas
        anchors.fill: parent

        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            ctx.font = sea.fontSize + "px \"" + Theme.mono + "\"";
            ctx.textAlign = "center";
            ctx.textBaseline = "middle";
            const rows = sea.lines;
            for (let r = 0; r < rows.length; r++) {
                let col = 0;
                const y = (r + 0.5) * sea.lineH;
                for (const run of rows[r]) {
                    ctx.fillStyle = run.c;
                    for (const ch of run.t) {
                        if (ch !== " ")
                            ctx.fillText(ch, (col + 0.5) * sea.cell, y);
                        col++;
                    }
                }
            }
        }
    }
}
