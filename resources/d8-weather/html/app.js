// d8-weather NUI controller: procedural precipitation/phenomena canvas,
// DAY8 Minimal Dark weather HUD badge, and Admin Weather Control Panel.

(() => {
    const RES_NAME = 'd8-weather';

    const canvas = document.getElementById('fx-canvas');
    const ctx = canvas.getContext('2d');
    const vignetteEl = document.getElementById('fx-vignette');
    const flashEl = document.getElementById('fx-flash');

    const hudEl = document.getElementById('weather-hud');
    const hudBiome = document.getElementById('hud-biome');
    const hudShelter = document.getElementById('hud-shelter');
    const hudCondition = document.getElementById('hud-condition');
    const hudTemp = document.getElementById('hud-temp');
    const hudWind = document.getElementById('hud-wind');
    const hudPhenomenon = document.getElementById('hud-phenomenon');
    const hudAlert = document.getElementById('hud-alert');
    const hudAlertText = document.getElementById('hud-alert-text');

    const adminEl = document.getElementById('admin-panel');
    const metaPower = document.getElementById('meta-power');
    const metaTurbines = document.getElementById('meta-turbines');
    const activeEventsEl = document.getElementById('active-events');
    const forecastStripEl = document.getElementById('forecast-strip');

    const state = {
        selectedBiome: 'all',
        precip: 'none',
        phenomena: { aurora: false, rainbow: false, mirage: false },
        windSpeed: 0,
        underRoof: false,
        overlayEnabled: true,
        overlayOpacity: 0.85,
        fps: 30,   // precipitation frames a second (Config.UI.PrecipitationFps)
        particles: [],
        droplets: [],
    };

    const CONDITION_LABELS = {
        none: 'Clear',
        rain: 'Rain',
        storm: 'Thunderstorm',
        snow: 'Snowfall',
        blizzard: 'Blizzard',
        hail: 'Hailstorm',
        acid: 'Acid Rain',
        ashfall: 'Ashfall',
        sandstorm: 'Sandstorm',
    };

    function postNui(action, payload) {
        fetch(`https://${RES_NAME}/${action}`, {
            method: 'POST',
            headers: { 'Content-Type': 'application/json' },
            body: JSON.stringify(payload || {}),
        }).catch(() => {});
    }

    function resizeCanvas() {
        canvas.width = window.innerWidth;
        canvas.height = window.innerHeight;
    }
    window.addEventListener('resize', () => { resizeCanvas(); wakeFx(); });   // a new size clears the canvas: draw again
    resizeCanvas();

    function ensureParticlePool(count) {
        while (state.particles.length < count) {
            state.particles.push({
                x: Math.random() * canvas.width,
                y: Math.random() * canvas.height,
                speed: 0.6 + Math.random() * 0.9,
                size: 1 + Math.random() * 2.5,
                phase: Math.random() * Math.PI * 2,
            });
        }
        if (state.particles.length > count) {
            state.particles.length = count;
        }
    }

    function ensureDropletPool(count) {
        while (state.droplets.length < count) {
            state.droplets.push({
                x: Math.random() * canvas.width,
                y: Math.random() * canvas.height,
                r: 2 + Math.random() * 3.5,
                vy: 18 + Math.random() * 45,
                alpha: 0.12 + Math.random() * 0.22,
            });
        }
        if (state.droplets.length > count) {
            state.droplets.length = count;
        }
    }

    function updateVignette() {
        if (!state.overlayEnabled) {
            vignetteEl.style.opacity = '0';
            return;
        }
        const damp = state.underRoof ? 0.25 : 1.0;
        const op = state.overlayOpacity * damp;

        if (state.precip === 'blizzard' || state.precip === 'snow') {
            vignetteEl.style.background = 'radial-gradient(circle, transparent 58%, rgba(185, 215, 240, 0.34) 100%)';
            vignetteEl.style.opacity = String((state.precip === 'blizzard' ? 0.85 : 0.4) * op);
        } else if (state.precip === 'sandstorm') {
            vignetteEl.style.background = 'radial-gradient(circle, rgba(196, 146, 86, 0.14) 30%, rgba(168, 114, 54, 0.46) 100%)';
            vignetteEl.style.opacity = String(0.85 * op);
        } else if (state.precip === 'acid') {
            vignetteEl.style.background = 'radial-gradient(circle, transparent 52%, rgba(122, 168, 54, 0.32) 100%)';
            vignetteEl.style.opacity = String(0.8 * op);
        } else if (state.phenomena && state.phenomena.mirage) {
            vignetteEl.style.background = 'radial-gradient(circle, transparent 62%, rgba(227, 134, 54, 0.22) 100%)';
            vignetteEl.style.opacity = String(0.6 * op);
        } else {
            vignetteEl.style.opacity = '0';
        }
    }

    let lastFrame = performance.now();
    function renderFx(now) {
        // Precipitation is drawn at its own pace (D8Pace); the frames in between change nothing, so nothing is painted.
        if (fxKind() === 'moving' && fxDrawn && !D8Pace.due(now, lastFrame, state.fps)) { requestAnimationFrame(renderFx); return; }
        fxDrawn = true;
        const dt = Math.min(0.05, (now - lastFrame) / 1000);
        lastFrame = now;

        ctx.clearRect(0, 0, canvas.width, canvas.height);

        if (state.overlayEnabled) {
            const damp = state.underRoof ? 0.2 : 1.0;
            const alphaScale = state.overlayOpacity * damp;

            // Rainbow subtle arc
            if (state.phenomena && state.phenomena.rainbow && !state.underRoof) {
                const cx = canvas.width * 0.5;
                const cy = canvas.height * 0.65;
                const baseR = Math.min(canvas.width, canvas.height) * 0.42;
                const bands = [
                    'rgba(227, 86, 26, 0.07)',
                    'rgba(232, 178, 62, 0.07)',
                    'rgba(143, 207, 60, 0.07)',
                    'rgba(96, 176, 224, 0.07)',
                ];
                bands.forEach((col, i) => {
                    ctx.beginPath();
                    ctx.arc(cx, cy, baseR - i * 8, Math.PI * 1.12, Math.PI * 1.88);
                    ctx.strokeStyle = col;
                    ctx.lineWidth = 7;
                    ctx.stroke();
                });
            }

            // Screen rain droplets (works in vehicles too)
            const isWet = state.precip === 'rain' || state.precip === 'storm' || state.precip === 'acid';
            if (isWet && alphaScale > 0.05) {
                const dropCount = state.precip === 'storm' ? 42 : 24;
                ensureDropletPool(dropCount);
                const tint = state.precip === 'acid' ? '156, 208, 72' : '225, 232, 240';
                for (const d of state.droplets) {
                    d.y += d.vy * dt;
                    if (d.y > canvas.height + 10) {
                        d.y = -10;
                        d.x = Math.random() * canvas.width;
                    }
                    ctx.beginPath();
                    ctx.ellipse(d.x, d.y, d.r * 0.72, d.r * 1.3, 0, 0, Math.PI * 2);
                    ctx.fillStyle = `rgba(${tint}, ${d.alpha * alphaScale})`;
                    ctx.fill();
                }
            } else {
                state.droplets.length = 0;
            }

            // Falling / blowing particles (snow, blizzard, hail, sandstorm, ashfall)
            if (state.precip !== 'none' && alphaScale > 0.05) {
                let pCount = 0;
                if (state.precip === 'blizzard' || state.precip === 'sandstorm') pCount = 95;
                else if (state.precip === 'snow' || state.precip === 'hail' || state.precip === 'ashfall') pCount = 55;
                else if (state.precip === 'storm') pCount = 50;

                if (pCount > 0) {
                    ensureParticlePool(pCount);
                    const windPush = (state.windSpeed || 4) * 14;
                    const streak = D8Pace.streak(state.fps);
                    for (const p of state.particles) {
                        if (state.precip === 'sandstorm') {
                            p.x += (280 + windPush) * p.speed * dt;
                            p.y += (25 + Math.sin(now * 0.002 + p.phase) * 20) * dt;
                        } else if (state.precip === 'hail' || state.precip === 'storm') {
                            p.x += windPush * 0.45 * dt;
                            p.y += 580 * p.speed * dt;
                        } else {
                            p.x += (windPush * 0.35 + Math.sin(now * 0.0015 + p.phase) * 24) * dt;
                            p.y += (state.precip === 'blizzard' ? 210 : 95) * p.speed * dt;
                        }

                        if (p.y > canvas.height + 8) { p.y = -8; p.x = Math.random() * canvas.width; }
                        if (p.x > canvas.width + 8) { p.x = -8; p.y = Math.random() * canvas.height; }
                        if (p.x < -8) { p.x = canvas.width + 8; }

                        if (state.precip === 'storm') {
                            ctx.strokeStyle = `rgba(215, 224, 232, ${0.22 * alphaScale})`;
                            ctx.lineWidth = 1;
                            ctx.beginPath();
                            ctx.moveTo(p.x, p.y);
                            ctx.lineTo(p.x - 4 * streak, p.y - 16 * streak);
                            ctx.stroke();
                        } else if (state.precip === 'sandstorm') {
                            ctx.fillStyle = `rgba(214, 174, 118, ${0.32 * alphaScale})`;
                            ctx.fillRect(p.x, p.y, p.size * 2.2, p.size * 0.8);
                        } else if (state.precip === 'ashfall') {
                            ctx.fillStyle = `rgba(182, 168, 158, ${0.38 * alphaScale})`;
                            ctx.fillRect(p.x, p.y, p.size, p.size);
                        } else {
                            ctx.fillStyle = `rgba(235, 242, 248, ${0.42 * alphaScale})`;
                            ctx.beginPath();
                            ctx.arc(p.x, p.y, p.size * 0.75, 0, Math.PI * 2);
                            ctx.fill();
                        }
                    }
                }
            }
        }

        if (fxKind() === 'moving') requestAnimationFrame(renderFx);
        else fxRunning = false;   // nothing moves: the last frame stays as it is (a rainbow), or wakeFx hides the canvas
    }

    // The canvas is drawn only while something is on it. Rain, snow and the other precipitation move, so they are drawn
    // every animation frame; a rainbow alone stands still and is drawn once; with nothing to show the canvas is cleared
    // once and taken out of the page (display none), so the page does not repaint at all until weather comes back.
    let fxRunning = false, fxDrawn = false;
    const MOVING = ['rain', 'storm', 'acid', 'snow', 'blizzard', 'hail', 'sandstorm', 'ashfall'];
    function fxKind() {
        if (!state.overlayEnabled) return 'none';
        const alphaScale = state.overlayOpacity * (state.underRoof ? 0.2 : 1.0);
        if (alphaScale > 0.05 && MOVING.includes(state.precip)) return 'moving';
        if (state.phenomena && state.phenomena.rainbow && !state.underRoof) return 'still';
        return 'none';
    }
    function wakeFx() {
        if (fxKind() === 'none') {
            if (state.overlayEnabled) state.droplets.length = 0;   // as the drawing loop did on a frame without rain
            if (canvas.style.display !== 'none') {
                ctx.clearRect(0, 0, canvas.width, canvas.height);
                canvas.style.display = 'none';
            }
            return;
        }
        canvas.style.display = '';
        if (fxRunning) return;
        fxRunning = true;
        fxDrawn = false;   // the first frame after a start is drawn at once
        lastFrame = performance.now();
        requestAnimationFrame(renderFx);
    }
    wakeFx();

    function triggerFlash() {
        flashEl.classList.add('active');
        setTimeout(() => flashEl.classList.remove('active'), 90);
    }

    function renderActiveEvents(events) {
        if (!Array.isArray(events) || events.length === 0) {
            activeEventsEl.innerHTML = '<span class="muted">No active weather events.</span>';
            return;
        }
        activeEventsEl.innerHTML = events.map((ev) => {
            const label = String(ev.kind || 'event').replace('_', ' ').toUpperCase();
            const rem = typeof ev.remainingSec === 'number' ? `${ev.remainingSec}s` : '';
            return `<div class="event-item">
                <span>${label} · ${ev.biome || 'all'} ${rem ? `(${rem})` : ''}</span>
                <button class="btn btn-sm" data-stop-id="${ev.id}" type="button">Stop</button>
            </div>`;
        }).join('');
    }

    function renderForecast(slots) {
        if (!Array.isArray(slots) || slots.length === 0) {
            forecastStripEl.innerHTML = '<span class="muted">No forecast slots available.</span>';
            return;
        }
        forecastStripEl.innerHTML = slots.map((s, idx) => {
            const mins = Math.round(s.minutesAhead || ((idx + 1) * 30));
            let cond = 'Clear';
            if ((s.snow || 0) >= 0.5) cond = 'Snow';
            else if ((s.rain || 0) >= 0.6) cond = 'Storm';
            else if ((s.rain || 0) >= 0.2) cond = 'Rain';
            else if ((s.fog || 0) >= 0.5) cond = 'Fog';
            return `<div class="forecast-card">
                <span class="forecast-time">+${mins}m</span>
                <span class="forecast-cond">${cond}</span>
                <span class="forecast-meta">${Math.round(s.temp || 68)}°F · ${Math.round(s.wind || 0)} m/s</span>
            </div>`;
        }).join('');
    }

    function handleWeatherUpdate(msg) {
        const ui = msg.ui || {};
        state.precip = msg.precip || 'none';
        state.phenomena = msg.phenomena || {};
        state.windSpeed = msg.windSpeed || 0;
        state.underRoof = !!msg.underRoof;
        state.overlayEnabled = ui.enableOverlays !== false;
        state.overlayOpacity = typeof ui.overlayOpacity === 'number' ? ui.overlayOpacity : 0.85;
        state.fps = D8Pace.fps(ui.precipitationFps);

        updateVignette();
        wakeFx();

        if (ui.showHudBadge === false) {
            hudEl.classList.add('hidden');
        } else {
            hudEl.classList.remove('hidden');
            hudEl.classList.remove('pos-right', 'pos-top-center', 'pos-top-left', 'pos-top-right');
            hudEl.classList.add('pos-' + (['top-center', 'top-left', 'top-right'].includes(ui.hudPosition) ? ui.hudPosition : 'right'));
            hudBiome.textContent = (msg.biomeLabel || msg.biome || 'UNKNOWN').toUpperCase();
            hudShelter.textContent = msg.underRoof ? 'SHELTERED' : 'EXPOSED';
            hudShelter.classList.toggle('sheltered', !!msg.underRoof);

            const cond = CONDITION_LABELS[state.precip] || (msg.preset ? msg.preset : 'Clear');
            hudCondition.textContent = cond;
            hudTemp.textContent = `${msg.temp ?? 68}°F`;
            hudWind.textContent = `${msg.windSpeed ?? 0} m/s ${msg.windCompass || 'N'}`;

            const phenList = [];
            if (state.phenomena.aurora) phenList.push('AURORA');
            if (state.phenomena.rainbow) phenList.push('RAINBOW');
            if (state.phenomena.mirage) phenList.push('MIRAGE');
            hudPhenomenon.textContent = phenList.join(' · ');

            if (msg.activeEvent) {
                const kind = String(msg.activeEvent.kind || '').replace('_', ' ').toUpperCase();
                hudAlertText.textContent = `${kind} ACTIVE`;
                hudAlert.classList.remove('hidden');
            } else {
                hudAlert.classList.add('hidden');
            }
        }

        metaPower.textContent = `POWER: ${String(msg.powerMode || 'day8').toUpperCase()}`;
        metaTurbines.textContent = `TURBINES: ${msg.turbineCount || 0}`;
        renderActiveEvents(msg.events || []);
        if (Array.isArray(msg.forecast)) {
            renderForecast(msg.forecast);
        }
    }

    window.addEventListener('message', (event) => {
        const msg = event.data;
        if (!msg || typeof msg !== 'object') return;

        if (msg.type === 'weatherUpdate') {
            handleWeatherUpdate(msg);
        } else if (msg.type === 'lightningFlash') {
            triggerFlash();
        } else if (msg.type === 'setAdminOpen') {
            adminEl.classList.toggle('hidden', !msg.open);
            if (msg.snapshot) {
                metaPower.textContent = `POWER: ${String(msg.snapshot.powerMode || 'day8').toUpperCase()}`;
                metaTurbines.textContent = `TURBINES: ${msg.snapshot.turbineCount || 0}`;
                renderActiveEvents(msg.snapshot.events || []);
            }
        } else if (msg.type === 'adminState' && msg.snapshot) {
            metaPower.textContent = `POWER: ${String(msg.snapshot.powerMode || 'day8').toUpperCase()}`;
            metaTurbines.textContent = `TURBINES: ${msg.snapshot.turbineCount || 0}`;
            renderActiveEvents(msg.snapshot.events || []);
        }
    });

    // Admin UI interactions
    document.getElementById('btn-close').addEventListener('click', () => postNui('closeAdmin'));
    document.getElementById('btn-refresh').addEventListener('click', () => postNui('refreshState'));
    document.getElementById('btn-stop-events').addEventListener('click', () => postNui('stopEvent', { id: 'all' }));

    document.getElementById('biome-tabs').addEventListener('click', (e) => {
        const btn = e.target.closest('[data-biome]');
        if (!btn) return;
        state.selectedBiome = btn.dataset.biome;
        document.querySelectorAll('#biome-tabs .tab').forEach((t) => t.classList.remove('active'));
        btn.classList.add('active');
    });

    adminEl.addEventListener('click', (e) => {
        const presetBtn = e.target.closest('[data-preset]');
        if (presetBtn) {
            postNui('setWeather', { biome: state.selectedBiome, preset: presetBtn.dataset.preset });
            return;
        }
        const evBtn = e.target.closest('[data-event]');
        if (evBtn) {
            postNui('triggerEvent', { kind: evBtn.dataset.event, biome: state.selectedBiome });
            return;
        }
        const stopBtn = e.target.closest('[data-stop-id]');
        if (stopBtn) {
            postNui('stopEvent', { id: stopBtn.dataset.stopId });
        }
    });

    window.addEventListener('keydown', (e) => {
        if (e.key === 'Escape' && !adminEl.classList.contains('hidden')) {
            postNui('closeAdmin');
        }
    });
})();
