// SPDX-License-Identifier: 0BSD
// "Specimen chamber", after Chaldea (github.com/Aleph1-9012/Chaldea,
// widgets/interactive-art/specimen-chamber, commit 21d4138), 0BSD.
//
// Sidebar changes: transparent background, colours from the host, a speed
// factor, and cheaper drawing (dots batched by brightness as squares instead of
// one sorted arc per dot). The pointer still attracts the creature and a click
// still sends a ripple down its spine. The saved-forms archive is left out.
.pragma library

function createEngine() {
    const TAU = Math.PI * 2;
    const clamp = (n, a, b) => Math.max(a, Math.min(b, n));
    const mix = (a, b, t) => a + (b - a) * t;

    const design = { ribs: 64, line: '205,214,244', accent: '180,190,254', motion: .55, speed: 1 };
    const state = { time: 0, w: 400, h: 500, pointer: { x: 0, y: 0, inside: false } };
    const specimen = { ripples: [], offsetX: 0, offsetY: 0 };
    const BUCKETS = 16;

    const tone = a => `rgba(${design.line},${a})`;
    const accent = a => `rgba(${design.accent},${a})`;

    function project(x, y, z, scale, angle, tilt) {
        const x1 = x * Math.cos(angle) + z * Math.sin(angle), z1 = -x * Math.sin(angle) + z * Math.cos(angle);
        const y1 = y * Math.cos(tilt) - z1 * Math.sin(tilt), z2 = y * Math.sin(tilt) + z1 * Math.cos(tilt);
        const p = 4.8 / (4.8 + z2);

        return { x: state.w / 2 + x1 * scale * p, y: state.h / 2 + 5 + y1 * scale * p, z: z2 };
    }

    function polyline(ctx, points) {
        ctx.moveTo(points[0].x, points[0].y);
        for (let i = 1; i < points.length; i++)
            ctx.lineTo(points[i].x, points[i].y);
    }

    function draw(ctx) {
        const time = state.time, motion = design.motion;
        // the creature lies along the long side of the frame
        const tall = state.h > state.w * 1.15;
        const scale = tall ? Math.min(state.h * .225, state.w * .39) : Math.min(state.w * .225, state.h * .39);
        const ribs = design.ribs;
        const phase = time * motion * 1.45;
        const yaw = .35 + Math.sin(phase * .16) * .28;
        const ox = specimen.offsetX, oy = specimen.offsetY;
        const spine = [];
        const dots = [];
        for (let i = 0; i < BUCKETS * 2; i++)
            dots.push([]);

        if (tall) {
            // stand it up: rotate the whole drawing a quarter turn about the centre
            ctx.save();
            ctx.translate(state.w / 2, state.h / 2 + 5);
            ctx.rotate(-Math.PI / 2);
            ctx.translate(-state.w / 2, -(state.h / 2 + 5));
        }

        ctx.lineWidth = .65;
        for (let j = 0; j <= ribs; j++) {
            const u = j / ribs, s = u * 2 - 1, env = Math.pow(Math.max(0, Math.sin(Math.PI * u)), .7);
            const sway = Math.sin(s * 3.2 - phase) * (.12 + motion * .24);
            const cx = s * 1.75 + ox * env, cy = sway + oy * env, cz = .28 * Math.cos(s * 3.8 - phase * .68);
            spine.push(project(cx, cy, cz, scale, yaw, .4));
            let pulse = 0;

            for (const wave of specimen.ripples) {
                const age = time - wave;
                const pos = age * .62;

                if (age >= 0 && age < 2.4)
                    pulse += .2 * Math.exp(-65 * (u - pos) * (u - pos)) * Math.exp(-age * .35);
            }

            const radius = env * (.28 + .07 * Math.sin(u * 9 - phase)) + pulse;
            const rib = [];

            for (let k = 0; k <= 23; k++) {
                const a = -Math.PI * .89 + k / 23 * Math.PI * 1.78;
                const p = project(cx + .10 * env * Math.cos(a), cy + radius * Math.cos(a), cz + radius * .82 * Math.sin(a), scale, yaw, .4);
                rib.push(p);
                const alpha = clamp(.2 + (.7 - p.z * .18) * (.5 + .5 * env), .12, .9);
                const big = k % 4 === 0 ? 1 : 0;
                dots[Math.min(BUCKETS - 1, Math.floor(alpha * BUCKETS)) * 2 + big].push(p.x, p.y);
            }

            ctx.strokeStyle = tone(.16 + .16 * env);
            ctx.beginPath();
            polyline(ctx, rib);

            if (j % 2 === 0) {
                const tip = rib[0], tip2 = rib[rib.length - 1];
                const fin = project(cx - .18 * env, cy + radius * Math.cos(-Math.PI * .89) * 1.8, cz + radius * Math.sin(-Math.PI * .89) * 1.9, scale, yaw, .4);
                ctx.stroke();
                ctx.strokeStyle = tone(.1);
                ctx.beginPath();
                polyline(ctx, [tip, fin, tip2]);
            }
            ctx.stroke();
        }

        ctx.strokeStyle = tone(.82);
        ctx.lineWidth = 1;
        ctx.beginPath();
        polyline(ctx, spine);
        ctx.stroke();

        for (let i = 0; i < dots.length; i++) {
            const list = dots[i];
            if (!list.length)
                continue;
            const s = i % 2 ? 2.2 : 1.3;
            ctx.fillStyle = tone(((i >> 1) + .5) / BUCKETS);
            ctx.beginPath();
            for (let k = 0; k < list.length; k += 2)
                ctx.rect(list[k] - s / 2, list[k + 1] - s / 2, s, s);
            ctx.fill();
        }

        const head = spine[spine.length - 1];
        ctx.fillStyle = accent(1);
        ctx.beginPath();
        ctx.arc(head.x, head.y, 2.6, 0, TAU);
        ctx.fill();

        if (tall)
            ctx.restore();

        if (state.pointer.inside) {
            const { x, y } = state.pointer;
            ctx.strokeStyle = accent(.7);
            ctx.lineWidth = 1;
            ctx.beginPath();
            ctx.moveTo(x - 7, y);
            ctx.lineTo(x + 7, y);
            ctx.moveTo(x, y - 7);
            ctx.lineTo(x, y + 7);
            ctx.stroke();
            ctx.strokeStyle = accent(.17);
            ctx.beginPath();
            ctx.arc(x, y, 23, 0, TAU);
            ctx.stroke();
        }
    }

    function advance(dt) {
        state.time += dt * design.speed;
        let tx = 0, ty = 0;
        if (state.pointer.inside) {
            const tall = state.h > state.w * 1.15;
            const px = state.pointer.x / state.w - .5, py = state.pointer.y / state.h - .5;
            // in the standing pose the creature's axes are turned a quarter
            tx = (tall ? -py : px) * .64;
            ty = (tall ? px : py) * .62;
        }
        specimen.offsetX = mix(specimen.offsetX, tx, Math.min(1, dt * 3));
        specimen.offsetY = mix(specimen.offsetY, ty, Math.min(1, dt * 3));
        specimen.ripples = specimen.ripples.filter(t => state.time - t < 3);
    }

    return {
        configure(settings) {
            Object.assign(design, settings);
        },
        pointer(kind, x, y) {
            if (kind === 'move' || kind === 'down') {
                state.pointer.x = x;
                state.pointer.y = y;
                state.pointer.inside = true;
            }
            if (kind === 'down')
                specimen.ripples.push(state.time);
            if (kind === 'leave')
                state.pointer.inside = false;
        },
        ripple() {
            specimen.ripples.push(state.time);
        },
        reset() {
            specimen.ripples = [];
            specimen.offsetX = specimen.offsetY = 0;
        },
        render(ctx, w, h, elapsed) {
            state.w = Math.max(1, w);
            state.h = Math.max(80, h);
            advance(Math.min(.05, Math.max(0, elapsed)));
            draw(ctx);
        }
    };
}
