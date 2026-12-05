// Paints the sea turtle's body parts as watercolour dabs: thousands of small,
// overlapping, half-transparent ellipses in teal, sapphire and blue, with warm
// peach and cream in the shell's rim and scattered through the scales. Each
// part is painted once into its own canvas; Turtle.qml only moves them.
// Drawn from simple shapes (no image or traced artwork).
.pragma library

function rng(seed) {
    let s = seed >>> 0;
    return () => ((s = (Math.imul(s, 1664525) + 1013904223) >>> 0) / 4294967296);
}

function rgba(c, a) {
    return "rgba(" + c[0] + "," + c[1] + "," + c[2] + "," + a.toFixed(3) + ")";
}

function pick(random, weighted) {
    let total = 0;
    for (const w of weighted)
        total += w[1];
    let r = random() * total;
    for (const w of weighted) {
        r -= w[1];
        if (r <= 0)
            return w[0];
    }
    return weighted[0][0];
}

// one dab: a soft ellipse, slightly darker at its rim like dried pigment
function dab(ctx, x, y, rx, ry, angle, colour, alpha) {
    ctx.save();
    ctx.translate(x, y);
    ctx.rotate(angle);
    ctx.scale(rx, ry);
    ctx.beginPath();
    ctx.arc(0, 0, 1, 0, Math.PI * 2);
    ctx.restore();
    ctx.fillStyle = rgba(colour, alpha);
    ctx.fill();
}

// fill a shape with dabs. inside(u, v) takes the part's normalised coordinates
// (-1..1 on both axes) and returns 0..1 (1 = solidly inside); colourAt picks a
// colour for a point.
function paint(ctx, w, h, count, size, inside, colourAt, seed) {
    const random = rng(seed);
    ctx.clearRect(0, 0, w, h);
    for (let i = 0; i < count; i++) {
        const u = random() * 2 - 1, v = random() * 2 - 1;
        // soft edges: pigment thins out and a few dabs land past the outline
        const k = inside(u * 1.1, v * 1.1);
        if (k <= 0 || random() > Math.pow(k, 1.6) * .9 + .02)
            continue;
        const x = (u + 1) / 2 * w, y = (v + 1) / 2 * h;
        // mostly small dabs, now and then a broad wash
        const r = size * (random() < .08 ? 1.6 + random() * .8 : .35 + random() * 1.0);
        dab(ctx, x, y, r, r * (.5 + random() * .45), random() * Math.PI, colourAt(u, v, random), .26 + random() * .5);
    }
}

// --------------------------------------------------------------------- shapes

// the shell, front at v = -1: a rounded teardrop
function shellInside(u, v) {
    const half = Math.sqrt(Math.max(0, 1 - v * v)) * (1 - .2 * v) * .98;
    const edge = half - Math.abs(u);
    return edge > .06 ? 1 : edge > 0 ? edge / .06 : 0;
}

// scutes: the large plates, as cell centres in shell coordinates
const SCUTES = [
    [0, -.62], [0, -.22], [0, .18], [0, .55],
    [-.5, -.42], [-.56, -.02], [-.48, .36],
    [.5, -.42], [.56, -.02], [.48, .36]
];

function shellColour(palette) {
    return (u, v, random) => {
        const half = Math.sqrt(Math.max(0, 1 - v * v)) * (1 - .2 * v) * .98;
        const rim = 1 - (half - Math.abs(u)) / Math.max(.01, half);
        // marginal scutes along the rim: warm
        if (rim > .84)
            return pick(random, [[palette.peach, 3], [palette.cream, 1.5], [palette.teal, 2], [palette.deep, 1.5], [palette.sapphire, 1]]);
        // distance to the nearest two scute centres: their seams are dark
        let d1 = 9, d2 = 9;
        for (const c of SCUTES) {
            const d = Math.hypot(u - c[0], (v - c[1]) * 1.15);
            if (d < d1) {
                d2 = d1;
                d1 = d;
            } else if (d < d2) {
                d2 = d;
            }
        }
        if (d2 - d1 < .07)
            return pick(random, [[palette.deep, 5], [palette.blue, 2], [palette.peach, 1]]);
        if (d1 < .14)
            return pick(random, [[palette.teal, 3], [palette.cream, 2], [palette.peach, 1.5]]);
        return pick(random, [[palette.sapphire, 4], [palette.teal, 3], [palette.blue, 2.5], [palette.deep, 1.5], [palette.peach, 1.2], [palette.green, .8]]);
    };
}

// the head, nose at v = -1
function headInside(u, v) {
    const half = Math.sqrt(Math.max(0, 1 - v * v)) * (.78 + .22 * v);
    const edge = half - Math.abs(u);
    return edge > .08 ? 1 : edge > 0 ? edge / .08 : 0;
}

function headColour(palette) {
    return (u, v, random) => pick(random, [[palette.teal, 3], [palette.sapphire, 3], [palette.deep, 2], [palette.peach, 1.5], [palette.cream, 1]]);
}

// a front flipper: a long blade from the shoulder (u = -1) to the tip (u = 1),
// sweeping back toward v = 1
function flipperInside(u, v) {
    const t = (u + 1) / 2;
    const centre = -.55 + 1.25 * Math.pow(t, 1.7);
    const half = .42 * Math.sin(Math.PI * Math.pow(t, .55)) * (1 - .45 * t) + .04;
    const edge = half - Math.abs(v - centre);
    return edge > .05 ? 1 : edge > 0 ? edge / .05 : 0;
}

// a rear flipper: a short round paddle
function paddleInside(u, v) {
    const t = (u + 1) / 2;
    const half = .7 * Math.sin(Math.PI * Math.pow(t, .7)) + .05;
    const edge = half - Math.abs(v);
    return edge > .06 ? 1 : edge > 0 ? edge / .06 : 0;
}

function limbColour(palette) {
    return (u, v, random) => {
        const t = (u + 1) / 2;
        // the leading edge of each flipper is lined with pale scales
        return t > .2 && v < -.1 && random() < .3 ? palette.cream
             : pick(random, [[palette.sapphire, 3], [palette.teal, 2.5], [palette.deep, 2], [palette.blue, 1.5], [palette.peach, 1.2]]);
    };
}

// ------------------------------------------------------------------- the parts

function paintShell(ctx, w, h, palette) {
    paint(ctx, w, h, 4200, Math.max(1.6, w * .03), shellInside, shellColour(palette), 11);
}

function paintHead(ctx, w, h, palette) {
    paint(ctx, w, h, 1100, Math.max(1.4, w * .05), headInside, headColour(palette), 23);
    // eyes
    for (const side of [-1, 1])
        dab(ctx, w / 2 + side * w * .26, h * .3, w * .055, w * .075, 0, palette.ink, .9);
}

function paintFlipper(ctx, w, h, palette, seed) {
    paint(ctx, w, h, 2200, Math.max(1.4, h * .07), flipperInside, limbColour(palette), seed);
}

function paintPaddle(ctx, w, h, palette, seed) {
    paint(ctx, w, h, 900, Math.max(1.3, h * .09), paddleInside, limbColour(palette), seed);
}
