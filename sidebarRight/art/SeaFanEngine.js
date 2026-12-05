// Sea fan: a branching fractal coral swaying in a slow current.
//
// Each colony grows from the seabed by recursive splitting: every branch forks
// in two, shorter and thinner, down to a fixed depth, and the tips are
// stippled. The current bends each branch by a wave that travels up the
// colony, so the fans ripple instead of rocking stiffly. Bass from the music
// opens the forks, as if the polyps were breathing. The pointer pushes the
// water: branches near it lean away.
.pragma library

function createEngine() {
    const TAU = Math.PI * 2;
    const clamp = (n, a, b) => Math.max(a, Math.min(b, n));
    const mix = (a, b, t) => a + (b - a) * t;

    const design = {
        depth: 11,
        speed: 1,
        // colours as "r,g,b": trunk, tips, a second tip colour, and the snow
        stem: '148,226,213',
        tip: '180,190,254',
        bloom: '245,194,231',
        snow: '205,214,244'
    };
    const state = { w: 400, h: 500, time: 0, push: { x: 0, y: 0, strength: 0 }, pointer: { x: 0, y: 0, inside: false } };
    const music = { live: false, bass: 0, smooth: 0 };

    // colonies along the floor: position (0..1), height (share of frame), lean, phase
    const colonies = [
        { at: .50, size: .62, lean: -.06, phase: 0, spread: .62 },
        { at: .17, size: .42, lean: .2, phase: 1.7, spread: .7 },
        { at: .85, size: .46, lean: -.22, phase: 3.1, spread: .66 },
        { at: .68, size: .26, lean: .1, phase: 4.4, spread: .75 },
        { at: .32, size: .24, lean: -.12, phase: 2.6, spread: .75 }
    ];

    // marine snow drifting down
    let seed = 91;
    const random = () => ((seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0) / 4294967296);
    const snow = Array.from({ length: 70 }, () => ({ x: random(), y: random(), s: .6 + random() * 1.3, v: .006 + random() * .014, w: random() * TAU }));

    // per-depth buckets, filled while walking the tree and stroked in one go
    let segments = [], tips = [], blooms = [];

    function grow(x, y, angle, length, depth, maxDepth, colony, t, path) {
        const level = maxDepth - depth;          // 0 at the trunk
        const k = level / maxDepth;
        // the current: a wave climbing the colony, stronger toward the tips
        let bend = Math.sin(t * .9 - level * .55 + colony.phase) * (.035 + .05 * k)
                 + Math.sin(t * .37 + colony.phase * 2.1) * .02;
        // the pointer pushes nearby water
        if (state.push.strength > .01) {
            const dx = x - state.push.x, dy = y - state.push.y;
            const d2 = dx * dx + dy * dy, r = Math.min(state.w, state.h) * .28;
            if (d2 < r * r * 4) {
                const f = Math.exp(-d2 / (r * r)) * state.push.strength * (.5 + k);
                bend += (dx > 0 ? 1 : -1) * f * .35;
            }
        }
        const a = angle + bend;
        const ex = x + Math.sin(a) * length, ey = y - Math.cos(a) * length;
        segments[level].push(x, y, ex, ey);

        if (depth <= 1 || length < 3) {
            // a fixed few tips flower, chosen by their place in the tree
            const h = Math.sin(path * 12.9898 + colony.phase * 78.233) * 43758.5453;
            (h - Math.floor(h) > .82 ? blooms : tips).push(ex, ey);
            return;
        }
        // the forks open a little with the bass
        const open = colony.spread * (1 + .35 * music.smooth) + .05 * Math.sin(t * .5 + level + colony.phase);
        // coral grows sympodially: the leader carries on almost straight while
        // a shorter shoot splits off to one side, alternating side by side
        const side = (level + path) % 2 ? 1 : -1;
        const lead = length * (.84 + .03 * Math.sin(level * 1.3 + colony.phase));
        const shoot = length * (.66 + .04 * Math.sin(path * .7));
        if (lead > 2.2)
            grow(ex, ey, a + side * open * .32, lead, depth - 1, maxDepth, colony, t, path * 2);
        if (shoot > 2.2)
            grow(ex, ey, a - side * open * 1.15, shoot, depth - 1, maxDepth, colony, t, path * 2 + 1);
    }

    function draw(ctx) {
        const { w, h } = state;
        const t = state.time;
        const maxDepth = design.depth;

        // snow first, behind the coral
        ctx.fillStyle = `rgba(${design.snow},.22)`;
        ctx.beginPath();
        for (const p of snow) {
            const x = (p.x + Math.sin(t * .3 + p.w) * .01) * w, y = p.y * h;
            ctx.rect(x, y, p.s, p.s);
        }
        ctx.fill();

        // the seabed: a faint stippled line
        ctx.fillStyle = `rgba(${design.stem},.16)`;
        ctx.beginPath();
        for (let x = 0; x < w; x += 4)
            ctx.rect(x, h - 3 - Math.abs(Math.sin(x * .05)) * 2, 1.4, 1.4);
        ctx.fill();

        segments = Array.from({ length: maxDepth }, () => []);
        tips = [];
        blooms = [];
        for (const c of colonies) {
            const trunk = h * c.size * .17;
            grow(c.at * w, h - 4, c.lean, trunk, maxDepth, maxDepth, c, t, 1);
        }

        for (let level = 0; level < maxDepth; level++) {
            const list = segments[level];
            const k = level / (maxDepth - 1);
            ctx.strokeStyle = `rgba(${design.stem},${(.55 - .3 * k).toFixed(3)})`;
            ctx.lineWidth = Math.max(.45, 2 * Math.pow(.74, level));
            ctx.beginPath();
            for (let i = 0; i < list.length; i += 4) {
                ctx.moveTo(list[i], list[i + 1]);
                ctx.lineTo(list[i + 2], list[i + 3]);
            }
            ctx.stroke();
        }

        const glow = .55 + .4 * music.smooth;
        ctx.fillStyle = `rgba(${design.tip},${glow.toFixed(3)})`;
        ctx.beginPath();
        for (let i = 0; i < tips.length; i += 2)
            ctx.rect(tips[i] - 1, tips[i + 1] - 1, 2, 2);
        ctx.fill();
        ctx.fillStyle = `rgba(${design.bloom},${glow.toFixed(3)})`;
        ctx.beginPath();
        for (let i = 0; i < blooms.length; i += 2)
            ctx.rect(blooms[i] - 1.2, blooms[i + 1] - 1.2, 2.4, 2.4);
        ctx.fill();
    }

    function advance(dt) {
        state.time += dt * design.speed;
        for (const p of snow) {
            p.y += p.v * dt * design.speed;
            if (p.y > 1) {
                p.y -= 1;
                p.x = random();
            }
        }
        const target = music.live ? music.bass : 0;
        music.smooth = mix(music.smooth, target, 1 - Math.exp(-dt * (target > music.smooth ? 14 : 4)));
        // the push follows the pointer and fades when it leaves
        if (state.pointer.inside) {
            state.push.x = mix(state.push.x, state.pointer.x, Math.min(1, dt * 6));
            state.push.y = mix(state.push.y, state.pointer.y, Math.min(1, dt * 6));
        }
        state.push.strength = mix(state.push.strength, state.pointer.inside ? 1 : 0, Math.min(1, dt * 2));
    }

    return {
        configure(settings) {
            Object.assign(design, settings);
        },
        feed(live, bass) {
            music.live = live;
            music.bass = clamp(bass, 0, 1);
        },
        pointer(kind, x, y) {
            if (kind === 'move' || kind === 'down') {
                if (!state.pointer.inside) {
                    state.push.x = x;
                    state.push.y = y;
                }
                state.pointer.x = x;
                state.pointer.y = y;
                state.pointer.inside = true;
            }
            if (kind === 'leave')
                state.pointer.inside = false;
        },
        reset() {
            state.time = 0;
        },
        render(ctx, w, h, elapsed) {
            state.w = Math.max(1, w);
            state.h = Math.max(1, h);
            advance(Math.min(.05, Math.max(0, elapsed)));
            draw(ctx);
        }
    };
}
