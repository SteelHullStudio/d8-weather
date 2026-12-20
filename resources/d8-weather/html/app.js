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
    window.addEventListener('resize', resizeCanvas);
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
        const dt = Math.min(0.05, (now - lastFrame) / 1000);
        lastFrame = now;

        ctx.clearRect(0, 0, canvas.width, canvas.height);

        if (state.overlayEnabled) {
            const damp = state.underRoof ? 0.2 : 1.0;
            const alphaScale = state.overlayOpacity * damp;

            // Aurora Borealis: layered curtains with vertical rays across the upper sky
            if (state.phenomena && state.phenomena.aurora && !state.underRoof) {
                const op = state.overlayOpacity;
                const w = canvas.width;
                const h = canvas.height;
                const t = now * 0.00045;

                ctx.save();
                ctx.globalCompositeOperation = 'screen';

                // Soft ambient upper-sky glow
                const skyGlow = ctx.createLinearGradient(0, 0, 0, h * 0.44);
                skyGlow.addColorStop(0.0, `rgba(38, 224, 156, ${0.20 * op})`);
                skyGlow.addColorStop(0.45, `rgba(48, 178, 212, ${0.11 * op})`);
                skyGlow.addColorStop(1.0, 'rgba(30, 90, 140, 0)');
                ctx.fillStyle = skyGlow;
                ctx.fillRect(0, 0, w, h * 0.44);

                const curtains = [
                    { yBase: 0.24, amp: 0.055, rayH: 0.23, freq: 2.4, speed: 1.0, phase: 0.0, peak: 0.50, r1: '46, 255, 168', r2: '52, 206, 232', r3: '148, 92, 245' },
                    { yBase: 0.18, amp: 0.045, rayH: 0.20, freq: 3.3, speed: -0.75, phase: 1.9, peak: 0.36, r1: '64, 242, 198', r2: '82, 168, 248', r3: '172, 98, 248' },
                    { yBase: 0.30, amp: 0.035, rayH: 0.15, freq: 1.8, speed: 0.55, phase: 3.7, peak: 0.28, r1: '42, 235, 142', r2: '46, 198, 192', r3: '112, 130, 238' },
                ];

                const cols = Math.max(64, Math.min(120, Math.floor(w / 14)));
                const colW = (w / cols) + 1.5;

                for (const c of curtains) {
                    for (let i = 0; i < cols; i++) {
                        const u = (i + 0.5) / cols;
                        const edgeFade = Math.sin(u * Math.PI);
                        if (edgeFade < 0.04) continue;

                        const wave = Math.sin(u * Math.PI * c.freq + t * c.speed + c.phase)
                            + 0.45 * Math.sin(u * Math.PI * (c.freq * 1.9) - t * c.speed * 1.3 + c.phase);
                        const fold = 0.55 + 0.45 * Math.sin(u * 26.0 + t * c.speed * 2.2 + c.phase);
                        const shimmer = 0.72 + 0.28 * Math.sin(u * 13.0 - t * 1.8 + c.phase);

                        const bottomY = h * (c.yBase + c.amp * wave);
                        const rayHeight = h * c.rayH * (0.65 + 0.55 * fold);
                        const topY = Math.max(0, bottomY - rayHeight);
                        const alpha = c.peak * edgeFade * fold * shimmer * op;
                        if (alpha < 0.015) continue;

                        const x = i * (w / cols);
                        const rg = ctx.createLinearGradient(0, bottomY, 0, topY);
                        rg.addColorStop(0.0, `rgba(${c.r1}, 0)`);
                        rg.addColorStop(0.14, `rgba(${c.r1}, ${alpha})`);
                        rg.addColorStop(0.48, `rgba(${c.r2}, ${alpha * 0.72})`);
                        rg.addColorStop(0.82, `rgba(${c.r3}, ${alpha * 0.36})`);
                        rg.addColorStop(1.0, `rgba(${c.r3}, 0)`);

                        ctx.fillStyle = rg;
                        ctx.fillRect(x, topY, colW, bottomY - topY);
                    }
                }

                ctx.restore();
            }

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
                            ctx.lineTo(p.x - 4, p.y - 16);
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

        requestAnimationFrame(renderFx);
    }
    requestAnimationFrame(renderFx);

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

        updateVignette();

        if (ui.showHudBadge === false) {
            hudEl.classList.add('hidden');
        } else {
            hudEl.classList.remove('hidden');
            hudEl.classList.remove('pos-top-center', 'pos-top-left', 'pos-top-right');
            hudEl.classList.add('pos-' + (['top-left', 'top-right'].includes(ui.hudPosition) ? ui.hudPosition : 'top-center'));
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
