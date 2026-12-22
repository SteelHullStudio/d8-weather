// node tests/pace.test.js - the pace of the precipitation drawing (resources/d8-weather/html/pace.js)
'use strict';
const assert = require('assert');
const Pace = require('../resources/d8-weather/html/pace.js');

assert.strictEqual(Pace.fps(undefined), 30, 'default 30');
assert.strictEqual(Pace.fps(60), 60, '60 allowed');
assert.strictEqual(Pace.fps(120), 60, 'at most 60');
assert.strictEqual(Pace.fps(5), 15, 'at least 15');
assert.strictEqual(Pace.fps('abc'), 30, 'nonsense gives the default');

// Animation frames at 60 Hz with a little jitter for 10 s: count the drawings and add up the time each one moves by.
function run(fps, jitter) {
    let now = 0, last = 0, drawn = 0, moved = 0, seed = 7;
    const rnd = () => { seed = (seed * 1664525 + 1013904223) >>> 0; return seed / 4294967296; };
    for (let i = 1; i <= 600; i++) {
        now = i * 1000 / 60 + (rnd() - 0.5) * jitter;
        if (!Pace.due(now, last, fps)) continue;
        moved += Math.min(0.05, (now - last) / 1000);
        last = now; drawn++;
    }
    return { perSecond: drawn / 10, moved, end: last / 1000 };
}
for (const jitter of [0, 3]) {
    const a = run(30, jitter), b = run(60, jitter);
    assert(Math.abs(a.perSecond - 30) <= 0.5, `30 a second (jitter ${jitter}): ${a.perSecond}`);
    assert(Math.abs(b.perSecond - 60) <= 0.5, `60 a second (jitter ${jitter}): ${b.perSecond}`);
    // movement goes by the elapsed time: both paces cover the whole 10 s, so rain falls exactly as far
    assert(Math.abs(a.moved - a.end) < 1e-9 && Math.abs(b.moved - b.end) < 1e-9, 'moved by the elapsed time');
    assert(Math.abs(a.moved - b.moved) < 0.04, `same distance at 30 and 60: ${a.moved} vs ${b.moved}`);
}
assert(Pace.streak(30) > 1 && Pace.streak(30) < 1.5 && Pace.streak(60) === 1, 'streaks a little longer at 30');
console.log('pace: all passed');
