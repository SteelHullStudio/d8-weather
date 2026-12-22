// d8-weather: the pace of the precipitation drawing. The page's animation frames come at the display's rate (60 a
// second in the engine); falling rain, snow, hail, sand and ash are drawn only on every frame whose time is due at
// PrecipitationFps. Movement goes by the elapsed time, so things fall exactly as fast at any pace.
(function (root) {
    'use strict';
    const Pace = {
        // Frames a second from the config: 30 by default, anything from 15 to 60.
        fps(value) {
            const n = Number(value);
            return Number.isFinite(n) && n > 0 ? Math.max(15, Math.min(60, Math.round(n))) : 30;
        },
        // Is a frame at `now` (ms) due, the last drawing having been at `last`? Half a display frame of slack, so at
        // 30 a second every second 60 Hz frame is drawn and none is skipped by a little jitter.
        due(now, last, fps) {
            return now - last >= 1000 / fps - 8.4;
        },
        // How much longer a streak is drawn at this pace than at 60 a second, so a fast streak still joins up.
        streak(fps) {
            return Math.sqrt(60 / fps);
        },
    };
    root.D8Pace = Pace;
    if (typeof module === 'object' && module.exports) module.exports = Pace;
})(typeof window !== 'undefined' ? window : globalThis);
