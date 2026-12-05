// SPDX-License-Identifier: 0BSD
// "Resonance sculpture", after Chaldea (github.com/Aleph1-9012/Chaldea,
// widgets/interactive-art/resonance-sculpture, commit 21d4138), 0BSD.
//
// Sidebar changes: the silent demo beat is replaced by real audio. The host
// feeds bass and treble (0..1, from cava) with feed(); bass squeezes the ring
// and treble ripples its rim, as in the original. Without music the ring keeps
// turning slowly. Transparent background, colours from the host, square dots.
.pragma library

function createEngine() {
    const TAU = Math.PI * 2;
    const clamp = (n, a, b) => Math.max(a, Math.min(b, n));
    const mix = (a, b, t) => a + (b - a) * t;

    const design = { rows: 15, line: '205,214,244', accent: '180,190,254', response: .8, idle: .45 };
    const state = { w: 400, h: 220 };
    const input = { live: false, bass: 0, treble: 0 };
    const res = { energy: 0, clock: 0, phase: 0, bass: 0, treble: 0 };

    const tone = a => `rgba(${design.line},${a})`;
    const accent = a => `rgba(${design.accent},${a})`;

    function ellipse(ctx, cx, cy, rx, ry, angle) {
        const k = .5522847498307936;
        ctx.save();
        ctx.translate(cx, cy);
        ctx.rotate(angle);
        ctx.moveTo(rx, 0);
        ctx.bezierCurveTo(rx, k * ry, k * rx, ry, 0, ry);
        ctx.bezierCurveTo(-k * rx, ry, -rx, k * ry, -rx, 0);
        ctx.bezierCurveTo(-rx, -k * ry, -k * rx, -ry, 0, -ry);
        ctx.bezierCurveTo(k * rx, -ry, rx, -k * ry, rx, 0);
        ctx.restore();
    }

    function project(x, y, z, scale, angle, tilt, cx, cy) {
        const x1 = x * Math.cos(angle) + z * Math.sin(angle), z1 = -x * Math.sin(angle) + z * Math.cos(angle);
        const y1 = y * Math.cos(tilt) - z1 * Math.sin(tilt), z2 = y * Math.sin(tilt) + z1 * Math.cos(tilt);
        const p = 4.8 / (4.8 + z2);

        return { x: cx + x1 * scale * p, y: cy + y1 * scale * p, p };
    }

    function advance(dt) {
        if (dt <= 0)
            return;

        // energy eases toward 1 while music plays and back to 0 after
        const target = input.live ? 1 : 0;
        const decay = Math.exp(-3 * dt);
        res.energy = target + (res.energy - target) * decay;
        if (!input.live && res.energy < .002)
            res.energy = 0;

        // the ring always turns; music speeds it up a little
        res.clock += dt * (design.idle + (1 - design.idle) * res.energy);
        res.phase += dt * (.9 + 1.6 * res.bass);

        const bass = input.live ? input.bass : 0, treble = input.live ? input.treble : 0;
        res.bass = mix(res.bass, bass, 1 - Math.exp(-dt * (bass > res.bass ? 28 : 10)));
        res.treble = mix(res.treble, treble, 1 - Math.exp(-dt * (treble > res.treble ? 42 : 18)));
    }

    function draw(ctx) {
        const { w, h } = state;
        const t = res.clock, b = res.phase, f = b % 1;
        const amplitude = res.energy * design.response;
        const bass = res.bass * amplitude, hit = res.treble * amplitude;
        const scale = Math.min(w * .26, h * .31), rows = design.rows;
        const cx = w / 2, cy = h / 2 + 5;
        const dots = Array.from({ length: 32 }, () => []);

        for (let j = 0; j < rows; j++) {
            const q = (j / (rows - 1) - .5) * 2, edge = j === 0 || j === rows - 1;
            ctx.beginPath();

            for (let i = 0; i <= 170; i++) {
                const a = i / 170 * TAU, r = 1.12 - .27 * bass + q * .24 + .03 * hit * Math.sin(a * 16 - t * 8);
                const z = .40 * q * Math.sin(3 * a + t * .2) + .18 * hit * Math.sin(a * 9 - b * 14);
                const p = project(r * Math.cos(a), r * Math.sin(a), z, scale, t * .13 + .3, .62, cx, cy);

                if (i === 0)
                    ctx.moveTo(p.x, p.y);
                else
                    ctx.lineTo(p.x, p.y);

                if (i < 170 && i % 2 === 0) {
                    const depth = clamp(Math.floor((.25 + .25 * p.p - .4) * 80), 0, 15);
                    dots[depth * 2 + (edge ? 1 : 0)].push(p.x, p.y);
                }
            }

            ctx.strokeStyle = edge ? tone(.65) : tone(.11 + .1 * res.energy);
            ctx.lineWidth = edge ? .9 : .55;
            ctx.stroke();
        }

        for (let i = 0; i < dots.length; i++) {
            const list = dots[i];
            if (!list.length)
                continue;

            const s = i % 2 ? 1.6 : 1.1;
            ctx.fillStyle = tone(.40625 + Math.floor(i / 2) * .0125);
            ctx.beginPath();
            for (let k = 0; k < list.length; k += 2)
                ctx.rect(list[k] - s / 2, list[k + 1] - s / 2, s, s);
            ctx.fill();
        }

        // ripples ride out from the ring on the beat
        if (res.energy > .03) {
            ctx.lineWidth = .7;
            for (let k = 0; k < 3; k++) {
                const age = (f + k / 3) % 1;
                const fade = Math.pow(Math.sin(Math.PI * age), 2) * (1 - age);
                ctx.strokeStyle = accent(fade * .6 * amplitude);
                ctx.beginPath();
                ellipse(ctx, cx, cy, scale * (1.35 + age * .7), scale * (.55 + age * .3), .05);
                ctx.stroke();
            }
        }
    }

    return {
        configure(settings) {
            Object.assign(design, settings);
        },
        // live: music is playing; bass, treble: 0..1
        feed(live, bass, treble) {
            input.live = live;
            input.bass = clamp(bass, 0, 1);
            input.treble = clamp(treble, 0, 1);
        },
        get energy() {
            return res.energy;
        },
        render(ctx, w, h, elapsed) {
            state.w = Math.max(1, w);
            state.h = Math.max(1, h);
            advance(Math.min(.05, Math.max(0, elapsed)));
            draw(ctx);
        }
    };
}
