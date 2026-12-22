-- Server-authoritative natural disasters & dynamic weather events:
-- Thunderstorms & Lightning, Tornadoes, Earthquakes, Horde Fog, and Vehicle Crosswind.

local function countActiveEvents()
    local n = 0
    for _ in pairs(WeatherState.activeEvents) do
        n = n + 1
    end
    return n
end

local function pickAnchorNearPlayers(targetBiome)
    local players = GetPlayers() or {}
    local candidates = {}
    for _, src in ipairs(players) do
        local p = GetPlayer(src)
        local pos = p and (p.position or GetEntityCoords(p.entityId or src))
        if pos then
            local x, y, z = pos.x or pos[1] or 0, pos.y or pos[2] or 0, pos.z or pos[3] or 0
            local b = GetBiomeAt(x, z)
            if not targetBiome or b == targetBiome then
                candidates[#candidates + 1] = { source = src, x = x, y = y, z = z, biome = b }
            end
        end
    end
    if #candidates > 0 then
        return candidates[math.random(1, #candidates)]
    end
    return nil
end

local function triggerLightningStrike(x, y, z, opts)
    local tcfg = (Config.Events and Config.Events.Thunderstorm) or {}
    local strikeOpts = {
        damage = (opts and opts.damage) or tcfg.Damage or 45.0,
        fireRadius = (opts and opts.fireRadius) or tcfg.FireRadius or 2.5,
        respectProtection = (opts and opts.respectProtection ~= nil) and opts.respectProtection or (tcfg.RespectProtection ~= false),
    }
    local ok = TriggerLightning(x, y, z, strikeOpts)
    if ok then
        TriggerClientEvent('d8-weather:lightningFlash', -1, { x = x, y = y, z = z })
    end
    return ok
end

-- =============================================================================
-- Start / Stop Event API
-- =============================================================================
function WeatherStartEvent(kind, opts)
    opts = opts or {}
    local k = type(kind) == 'string' and kind:lower() or ''
    if not D8Weather.EventKinds[k] then
        return false, 'Unknown weather event: ' .. tostring(kind)
    end

    local ecfg = Config.Events or {}

    -- One-shot lightning strike
    if k == 'lightning' then
        local x, y, z
        if opts.pos then
            x, y, z = opts.pos.x or opts.pos[1] or 0, opts.pos.y or opts.pos[2] or 0, opts.pos.z or opts.pos[3] or 0
        else
            local anchor = pickAnchorNearPlayers(opts.biome)
            if not anchor then
                return false, 'No online players to anchor lightning strike.'
            end
            local angle = math.random() * math.pi * 2
            local dist = 25.0 + math.random() * 55.0
            x = anchor.x + math.cos(angle) * dist
            z = anchor.z + math.sin(angle) * dist
            y = GetTerrainHeight(x, z) or anchor.y
        end
        triggerLightningStrike(x, y, z, opts)
        TriggerEvent('d8-weather:eventStarted', { id = 'lightning_' .. GetGameTimer(), kind = 'lightning', pos = { x = x, y = y, z = z } })
        return true, { kind = 'lightning', pos = { x = x, y = y, z = z } }
    end

    if countActiveEvents() >= (ecfg.MaxConcurrentEvents or 2) then
        return false, 'Maximum concurrent weather events reached.'
    end

    local now = GetGameTimer()
    local id = ('ev_%d_%d'):format(WeatherState.nextEventId, now)
    WeatherState.nextEventId = WeatherState.nextEventId + 1

    if k == 'tornado' then
        local cfg = ecfg.Tornado or {}
        if cfg.Enabled == false and not opts.force then
            return false, 'Tornado events are disabled in config.'
        end
        local anchor = pickAnchorNearPlayers(opts.biome)
        local startX, startZ, biome
        if opts.pos then
            startX = opts.pos.x or opts.pos[1] or 0
            startZ = opts.pos.z or opts.pos[3] or 0
            biome = GetBiomeAt(startX, startZ) or 'pine_forest'
        elseif anchor then
            local a = math.random() * math.pi * 2
            startX = anchor.x + math.cos(a) * 95.0
            startZ = anchor.z + math.sin(a) * 95.0
            biome = anchor.biome or 'pine_forest'
        else
            startX, startZ, biome = 0, 0, opts.biome or 'pine_forest'
        end

        local startY = GetTerrainHeight(startX, startZ) or 60.0
        local heading = opts.heading or (math.random() * math.pi * 2)
        local duration = (opts.durationSec or cfg.DurationSec or 150) * 1000

        -- Use custom asset bundle if provided; otherwise fall back to Day8 primitive placeholder.
        local funnelModel = (Config.Assets and Config.Assets.TornadoFunnelModel) or 'primitive:cylinder'
        local funnelHandle = CreateObject(funnelModel, vector3(startX, startY + 18.0, startZ), 0, {
            collision = false,
            scale = (Config.Assets and Config.Assets.TornadoFunnelModel) and 1.0 or 6.0,
            range = 300.0,
        })

        local ev = {
            id = id,
            kind = 'tornado',
            biome = biome,
            pos = { x = startX, y = startY, z = startZ },
            heading = heading,
            speed = opts.speedMps or cfg.SpeedMps or 6.5,
            radius = cfg.PullRadius or 52.0,
            funnelRadius = cfg.FunnelRadius or 12.0,
            intensity = 1.0,
            funnelHandle = funnelHandle,
            startedAt = now,
            endsAt = now + duration,
            lastBlockDamageAt = 0,
            lastRoarAt = 0,
        }
        WeatherState.activeEvents[id] = ev
        TriggerEvent('d8-weather:eventStarted', ev)
        WeatherBroadcastState()
        WeatherLog(('Tornado started (%s) in %s at %.0f, %.0f'):format(id, biome, startX, startZ))
        return true, ev

    elseif k == 'earthquake' then
        local cfg = ecfg.Earthquake or {}
        if cfg.Enabled == false and not opts.force then
            return false, 'Earthquake events are disabled in config.'
        end
        local anchor = pickAnchorNearPlayers(opts.biome)
        local x, y, z, biome
        if opts.pos then
            x = opts.pos.x or opts.pos[1] or 0
            z = opts.pos.z or opts.pos[3] or 0
            y = opts.pos.y or opts.pos[2] or (GetTerrainHeight(x, z) or 60.0)
            biome = GetBiomeAt(x, z) or 'pine_forest'
        elseif anchor then
            x, y, z, biome = anchor.x, anchor.y, anchor.z, anchor.biome
        else
            x, y, z, biome = 0, 60.0, 0, opts.biome or 'pine_forest'
        end

        local duration = (opts.durationSec or cfg.DurationSec or 40) * 1000
        local ev = {
            id = id,
            kind = 'earthquake',
            biome = biome,
            pos = { x = x, y = y, z = z },
            radius = opts.radius or cfg.Radius or 350.0,
            intensity = opts.intensity or cfg.MaxIntensity or 1.15,
            startedAt = now,
            endsAt = now + duration,
            lastWaveAt = 0,
            lastDamageAt = 0,
        }
        WeatherState.activeEvents[id] = ev
        TriggerEvent('d8-weather:eventStarted', ev)
        WeatherBroadcastState()
        WeatherLog(('Earthquake started (%s) at %.0f, %.0f (radius %.0f m)'):format(id, x, z, ev.radius))
        return true, ev

    elseif k == 'horde_fog' then
        local cfg = ecfg.HordeFog or {}
        if cfg.Enabled == false and not opts.force then
            return false, 'Horde Fog events are disabled in config.'
        end
        local duration = (opts.durationSec or cfg.DurationSec or 240) * 1000
        local targetBiome = D8Weather.NormalizeBiome(opts.biome) or 'all'
        local ev = {
            id = id,
            kind = 'horde_fog',
            biome = targetBiome,
            pos = { x = 0, y = 0, z = 0 },
            radius = 9999.0,
            intensity = cfg.FogDensity or 0.92,
            startedAt = now,
            endsAt = now + duration,
            waveCount = 0,
            lastWaveAt = 0,
        }
        WeatherState.activeEvents[id] = ev
        WeatherRefreshGlobalAtmosphere()
        TriggerEvent('d8-weather:eventStarted', ev)
        WeatherBroadcastState()
        WeatherLog(('Horde Fog started (%s) for %d s.'):format(id, math.floor(duration / 1000)))
        return true, ev
    end

    return false, 'Unhandled event kind.'
end

function WeatherStopEvent(id)
    if not id or id == 'all' then
        return WeatherStopAllEvents(false)
    end
    local ev = WeatherState.activeEvents[id]
    if not ev then
        return false, 'No active event with id: ' .. tostring(id)
    end
    if ev.funnelHandle then
        DeleteObject(ev.funnelHandle)
        ev.funnelHandle = nil
    end
    WeatherState.activeEvents[id] = nil
    if ev.kind == 'horde_fog' then
        WeatherRefreshGlobalAtmosphere()
    end
    TriggerEvent('d8-weather:eventEnded', ev)
    WeatherBroadcastState()
    return true
end

function WeatherStopAllEvents(silent)
    local stopped = 0
    for id, ev in pairs(WeatherState.activeEvents) do
        if ev.funnelHandle then
            DeleteObject(ev.funnelHandle)
            ev.funnelHandle = nil
        end
        WeatherState.activeEvents[id] = nil
        stopped = stopped + 1
        if not silent then
            TriggerEvent('d8-weather:eventEnded', ev)
        end
    end
    if stopped > 0 and not silent then
        WeatherRefreshGlobalAtmosphere()
        WeatherBroadcastState()
    end
    return stopped > 0, stopped
end

-- =============================================================================
-- Event Tick Loops
-- =============================================================================
local function tickTornado(ev, dtSec, now)
    local cfg = (Config.Events and Config.Events.Tornado) or {}
    -- Gentle meandering path
    ev.heading = ev.heading + (math.sin(now * 0.0005) * 0.12 * dtSec)
    ev.pos.x = ev.pos.x + math.cos(ev.heading) * ev.speed * dtSec
    ev.pos.z = ev.pos.z + math.sin(ev.heading) * ev.speed * dtSec
    ev.pos.y = GetTerrainHeight(ev.pos.x, ev.pos.z) or ev.pos.y
    ev.biome = GetBiomeAt(ev.pos.x, ev.pos.z) or ev.biome

    if ev.funnelHandle then
        SetObjectPosition(ev.funnelHandle, vector3(ev.pos.x, ev.pos.y + 18.0, ev.pos.z))
    end

    -- Camera shake & roar audio
    TriggerCameraShake(ev.pos.x, ev.pos.y, ev.pos.z, cfg.ShakeRadius or 110.0, cfg.ShakeIntensity or 0.85, 1.2, 10.0)
    if now - (ev.lastRoarAt or 0) >= 3500 then
        ev.lastRoarAt = now
        PlaySoundFromCoord(ev.pos.x, ev.pos.y + 8.0, ev.pos.z, cfg.RoarSound or 'weather_wind_strong', {
            volume = 1.15,
            pitch = 0.72,
            maxDist = 160.0,
            indoorDamp = 0.45,
        })
    end

    -- Vortex pull on players and vehicles
    local pullRadius = cfg.PullRadius or 52.0
    local pullForce = cfg.PullForce or 9.5

    local function applyVortexPull(entityId, ex, ey, ez)
        local dx = ev.pos.x - ex
        local dz = ev.pos.z - ez
        local dist = math.sqrt(dx * dx + dz * dz)
        if dist > 1.0 and dist <= pullRadius then
            local factor = (1.0 - (dist / pullRadius))
            local nx, nz = dx / dist, dz / dist
            -- Tangential swirl + inward pull + gentle updraft near core
            local swirlX = -nz * 0.55 + nx * 0.85
            local swirlZ = nx * 0.55 + nz * 0.85
            local lift = (dist < (ev.funnelRadius or 12.0)) and (pullForce * 0.35 * factor) or 0.0
            ApplyForceToEntity(entityId, swirlX * pullForce * factor, lift, swirlZ * pullForce * factor)
        end
    end

    for _, src in ipairs(GetPlayers() or {}) do
        local p = GetPlayer(src)
        local eid = p and p.entityId
        local pos = p and (p.position or (eid and GetEntityCoords(eid)))
        if eid and pos then
            if not IsUnderRoof(pos.x, pos.y + 1.0, pos.z) then
                applyVortexPull(eid, pos.x, pos.y, pos.z)
            end
        end
    end

    for _, v in ipairs(GetVehicles() or {}) do
        local eid = v.entityId or v.id
        local pos = v.position or (eid and GetEntityCoords(eid))
        if eid and pos then
            applyVortexPull(eid, pos.x, pos.y, pos.z)
        end
    end

    -- Optional protection-aware block damage along funnel path
    if cfg.DamageBlocks and now - (ev.lastBlockDamageAt or 0) >= 2500 then
        ev.lastBlockDamageAt = now
        DamageBlocksInRadius(ev.pos.x, ev.pos.y + 2.0, ev.pos.z, cfg.BlockDamageRadius or 7.0, cfg.BlockDamage or 180, {
            respectProtection = cfg.RespectProtection ~= false,
        })
    end
end

local function tickEarthquake(ev, now)
    local cfg = (Config.Events and Config.Events.Earthquake) or {}
    if now - (ev.lastWaveAt or 0) >= 1500 then
        ev.lastWaveAt = now
        local progress = D8Weather.Clamp((now - ev.startedAt) / math.max(1, ev.endsAt - ev.startedAt), 0, 1)
        -- Bell-curve seismic envelope
        local envelope = math.sin(progress * math.pi)
        local intensity = (ev.intensity or 1.15) * (0.35 + 0.65 * envelope)
        TriggerCameraShake(ev.pos.x, ev.pos.y, ev.pos.z, ev.radius or 350.0, intensity, 1.8, 14.0)
        PlaySoundFromCoord(ev.pos.x, ev.pos.y, ev.pos.z, cfg.RumbleSound or 'weather_thunder', {
            volume = 0.85 * envelope + 0.2,
            pitch = 0.55,
            maxDist = ev.radius or 350.0,
            indoorDamp = 0.75,
        })
        TriggerClientEvent('d8-weather:earthquakePulse', -1, {
            pos = ev.pos,
            radius = ev.radius or 350.0,
            intensity = intensity,
            maxRoll = (cfg.MaxCameraRoll or 5.5) * envelope,
        })
    end

    if cfg.DamageBlocks and now - (ev.lastDamageAt or 0) >= 6000 then
        ev.lastDamageAt = now
        DamageBlocksInRadius(ev.pos.x, ev.pos.y, ev.pos.z, cfg.BlockDamageRadius or 14.0, cfg.BlockDamage or 120, {
            respectProtection = cfg.RespectProtection ~= false,
        })
    end
end

local function tickHordeFog(ev, now)
    local cfg = (Config.Events and Config.Events.HordeFog) or {}
    local waveInterval = (cfg.WaveIntervalSec or 35) * 1000
    if now - (ev.lastWaveAt or 0) >= waveInterval then
        ev.lastWaveAt = now
        ev.waveCount = (ev.waveCount or 0) + 1

        local affected = {}
        for _, src in ipairs(GetPlayers() or {}) do
            local p = GetPlayer(src)
            local pos = p and (p.position or GetEntityCoords(p.entityId or src))
            if pos then
                local b = GetBiomeAt(pos.x, pos.z)
                if ev.biome == 'all' or b == ev.biome then
                    affected[#affected + 1] = { source = src, pos = pos, biome = b }
                    PlaySoundFromCoord(pos.x + math.random(-22, 22), pos.y, pos.z + math.random(-22, 22), cfg.AmbienceSound or 'weather_wind_strong', {
                        volume = 0.75,
                        pitch = 0.68,
                        maxDist = 60.0,
                        indoorDamp = 0.35,
                    })
                end
            end
        end

        TriggerEvent('d8-weather:hordeFogWave', {
            eventId = ev.id,
            biome = ev.biome,
            wave = ev.waveCount,
            spawnZombies = cfg.SpawnZombies == true,
            players = affected,
        })
    end
end

local function tickVehicleCrosswind()
    local cfg = (Config.Events and Config.Events.VehicleCrosswind) or {}
    if cfg.Enabled == false then return end

    local minSpeed = cfg.MinWindSpeed or 12.0
    local scale = cfg.ForceScale or 0.22
    local gustMult = cfg.GustMultiplier or 1.45

    for _, v in ipairs(GetVehicles() or {}) do
        local eid = v.entityId or v.id
        local pos = v.position or (eid and GetEntityCoords(eid))
        if eid and pos then
            local wind = GetWindAt(pos.x, pos.y + 1.5, pos.z)
            if wind and (wind.speed or 0) >= minSpeed then
                local excess = (wind.speed - minSpeed) / 10.0
                local mult = scale * excess * (1.0 + (wind.gust or 0) * (gustMult - 1.0))
                ApplyForceToEntity(eid, (wind.x or 0) * mult, 0.0, (wind.z or 0) * mult)
            end
        end
    end
end

function WeatherInitEvents()
    -- Main disaster update loop (500 ms)
    CreateThread(function()
        local lastTick = GetGameTimer()
        while true do
            Wait(500)
            local now = GetGameTimer()
            local dtSec = math.max(0.1, (now - lastTick) / 1000.0)
            lastTick = now

            if WeatherState.ready then
                local expired = {}
                for id, ev in pairs(WeatherState.activeEvents) do
                    if ev.endsAt and now >= ev.endsAt then
                        expired[#expired + 1] = id
                    else
                        -- one failing tick must not stop the loop (and with it every other event and their ends)
                        local ok, err = true, nil
                        if ev.kind == 'tornado' then
                            ok, err = pcall(tickTornado, ev, dtSec, now)
                        elseif ev.kind == 'earthquake' then
                            ok, err = pcall(tickEarthquake, ev, now)
                        elseif ev.kind == 'horde_fog' then
                            ok, err = pcall(tickHordeFog, ev, now)
                        end
                        if not ok then WeatherLog(('%s tick failed: %s'):format(ev.kind, tostring(err))) end
                    end
                end
                for _, id in ipairs(expired) do
                    WeatherStopEvent(id)
                end
            end
        end
    end)

    -- Thunderstorm lightning loop
    CreateThread(function()
        while true do
            local tcfg = (Config.Events and Config.Events.Thunderstorm) or {}
            local interval = math.max(5, tcfg.StrikeIntervalSec or 28)
            Wait(math.floor(interval * (0.7 + math.random() * 0.6) * 1000))
            if WeatherState.ready and tcfg.Enabled ~= false then
                local players = GetPlayers() or {}
                for _, src in ipairs(players) do
                    local p = GetPlayer(src)
                    local pos = p and (p.position or GetEntityCoords(p.entityId or src))
                    if pos then
                        local b = GetBiomeAt(pos.x, pos.z)
                        local precip = WeatherState.biomePrecip[b]
                        local w = D8Weather.ReadBiome(b)
                        if precip == 'storm' or (w and (w.rain or 0) >= 0.75 and (w.wind or 0) >= 12.0) then
                            local minD = tcfg.MinDistance or 35.0
                            local maxD = tcfg.MaxDistance or 160.0
                            local dist = minD + math.random() * math.max(5.0, maxD - minD)
                            local ang = math.random() * math.pi * 2
                            local lx = pos.x + math.cos(ang) * dist
                            local lz = pos.z + math.sin(ang) * dist
                            local ly = GetTerrainHeight(lx, lz) or pos.y
                            triggerLightningStrike(lx, ly, lz)
                            break
                        end
                    end
                end
            end
        end
    end)

    -- Vehicle crosswind loop
    CreateThread(function()
        while true do
            local interval = (Config.Events and Config.Events.VehicleCrosswind and Config.Events.VehicleCrosswind.IntervalMs) or 500
            Wait(math.max(250, interval))
            if WeatherState.ready then
                tickVehicleCrosswind()
            end
        end
    end)
end
