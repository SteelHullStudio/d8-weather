-- Client main controller for d8-weather:
-- Receives server weather/event snapshots, samples local biome/wind/shelter/forecast,
-- drives ClientEffects and the DAY8 Minimal Dark NUI HUD/overlays/admin panel.

local RES_NAME = GetCurrentResourceName()

local ClientState = {
    gameTemp = nil,   -- the outside temperature the game shows at the player (°F), from playerStatsChanged
    serverSnap = nil,
    adminOpen = false,
    lastSample = nil,
    lightningFlashUntil = 0,
}

-- The page keeps what it has: it is told only what it does not show yet (force: a new state of the server), and
-- everything every 10 s in case it was opened later.
local told, toldAt = {}, -math.huge
local function sendHudUpdate(force)
    local snap = ClientState.serverSnap
    local s = ClientState.lastSample
    if not snap or not s then return end

    local biomeData = (snap.biomes and snap.biomes[s.biome]) or {}
    local uiCfg = snap.ui or {}
    local precip = biomeData.precip or 'none'
    local phenomena = biomeData.phenomena or {}
    ClientEffects.UpdateAurora(phenomena.aurora == true)

    local activeBanner = nil
    if type(snap.events) == 'table' and #snap.events > 0 then
        activeBanner = snap.events[1]
    end

    local now = GetGameTimer()
    local temp = math.floor((ClientState.gameTemp or biomeData.temp or s.temp or 68) + 0.5)
    local speed, dir = D8Weather.Round(s.windSpeed or 0, 1), math.floor((s.windDir or 0) + 0.5)
    local exposure, flash = D8Weather.Round(s.skyExposure or 1, 2), now < ClientState.lightningFlashUntil
    if not force and now - toldAt < 10000 and told.biome == s.biome and told.temp == temp and told.speed == speed and told.dir == dir
        and told.roof == s.underRoof and told.exposure == exposure and told.flash == flash and told.forecast == s.forecast
        and told.rain == s.rain and told.snow == s.snow and told.fog == s.fog then return end
    toldAt = now
    told.biome, told.temp, told.speed, told.dir, told.roof, told.exposure = s.biome, temp, speed, dir, s.underRoof, exposure
    told.flash, told.forecast, told.rain, told.snow, told.fog = flash, s.forecast, s.rain, s.snow, s.fog

    SendNUIMessage({
        type = 'weatherUpdate',
        biome = s.biome,
        biomeLabel = D8Weather.BiomeLabels[s.biome] or s.biome,
        preset = biomeData.preset,
        precip = precip,
        phenomena = phenomena,
        rain = biomeData.rain or s.rain or 0,
        snow = biomeData.snow or s.snow or 0,
        fog = biomeData.fog or s.fog or 0,
        temp = temp,
        windSpeed = speed,
        windDir = dir,
        windCompass = D8Weather.CompassDir(s.windDir or 0),
        underRoof = s.underRoof,
        skyExposure = exposure,
        activeEvent = activeBanner,
        events = snap.events or {},
        forecast = s.forecast or {},
        powerMode = snap.powerMode or 'day8',
        turbineCount = snap.turbineCount or 0,
        flash = flash,
        ui = uiCfg,
    })
end

-- The game's own outside temperature at the player (what its compass shows), so the badge never disagrees with it
-- One number now and then (GetPlayerStat, in the loop below). An older Day8 has only the event, with a table of every stat
-- up to four times a second.
local getStat = rawget(_G, 'GetPlayerStat')
if not getStat then AddEventHandler('playerStatsChanged', function(stats)
    if type(stats) == 'table' and type(stats.temperature) == 'number' then ClientState.gameTemp = stats.temperature end
end) end
if not getStat then CreateThread(function()
    local get = rawget(_G, 'GetPlayerStats')
    if not get then return end
    for _ = 1, 30 do
        local st = get()
        if type(st) == 'table' and type(st.temperature) == 'number' then
            if ClientState.gameTemp == nil then ClientState.gameTemp = st.temperature end
            return
        end
        Wait(2000)
    end
end) end

-- =============================================================================
-- Server -> Client Net Events
-- =============================================================================
RegisterNetEvent('d8-weather:syncState', function(snapshot)
    if type(snapshot) ~= 'table' then return end
    ClientState.serverSnap = snapshot
    ClientState.lookNow = true
    ClientSnow.Settings(snapshot)
    ClientWinter.Settings(snapshot)
    ClientWarmth.Settings(snapshot)
    sendHudUpdate(true)
    if ClientState.adminOpen then
        SendNUIMessage({
            type = 'adminState',
            snapshot = snapshot,
        })
    end
end)

RegisterNetEvent('d8-weather:openAdminUi', function(snapshot)
    if type(snapshot) == 'table' then
        ClientState.serverSnap = snapshot
    end
    ClientState.adminOpen = true
    SetNuiFocus(true, true)
    SendNUIMessage({
        type = 'setAdminOpen',
        open = true,
        snapshot = ClientState.serverSnap,
        currentBiome = ClientState.lastSample and ClientState.lastSample.biome or 'pine_forest',
    })
end)

RegisterNetEvent('d8-weather:lightningFlash', function(pos)
    ClientState.lightningFlashUntil = GetGameTimer() + 350
    local ped = PlayerPedId()
    local ppos = ped and GetEntityCoords(ped)
    if ppos and pos then
        local dist = D8Weather.Dist3(ppos.x, ppos.y, ppos.z, pos.x or 0, pos.y or 0, pos.z or 0)
        if dist < 240.0 then
            local shake = D8Weather.Clamp((1.0 - dist / 240.0) * 0.45, 0.08, 0.45)
            ShakeCamera(shake, 0.5, 12.0)
        end
    end
    SendNUIMessage({ type = 'lightningFlash' })
end)

RegisterNetEvent('d8-weather:earthquakePulse', function(data)
    if type(data) ~= 'table' or not data.pos then return end
    local ped = PlayerPedId()
    local ppos = ped and GetEntityCoords(ped)
    if not ppos then return end
    local dist = D8Weather.Dist3(ppos.x, ppos.y, ppos.z, data.pos.x or 0, data.pos.y or 0, data.pos.z or 0)
    local radius = data.radius or 350.0
    if dist <= radius then
        local atten = 1.0 - (dist / radius)
        ClientEffects.TriggerEarthquakeRoll((data.maxRoll or 4.0) * atten)
    end
end)

-- =============================================================================
-- NUI Callbacks (Admin Panel)
-- =============================================================================
RegisterNUICallback('closeAdmin', function(_, cb)
    ClientState.adminOpen = false
    SetNuiFocus(false, false)
    SendNUIMessage({ type = 'setAdminOpen', open = false })
    if cb then cb({ ok = true }) end
end)

RegisterNUICallback('setWeather', function(data, cb)
    if type(data) == 'table' and type(data.biome) == 'string' and type(data.preset) == 'string' then
        TriggerServerEvent('d8-weather:adminSetWeather', data.biome, data.preset)
    end
    if cb then cb({ ok = true }) end
end)

RegisterNUICallback('triggerEvent', function(data, cb)
    if type(data) == 'table' and type(data.kind) == 'string' then
        TriggerServerEvent('d8-weather:adminTriggerEvent', data.kind, data.biome)
    end
    if cb then cb({ ok = true }) end
end)

RegisterNUICallback('stopEvent', function(data, cb)
    local id = type(data) == 'table' and data.id or 'all'
    TriggerServerEvent('d8-weather:adminStopEvent', id)
    if cb then cb({ ok = true }) end
end)

RegisterNUICallback('refreshState', function(_, cb)
    TriggerServerEvent('d8-weather:adminRequestState')
    if cb then cb({ ok = true }) end
end)

-- =============================================================================
-- Local Sampling Loop
-- =============================================================================
-- Two looks a second. Whoever walks, or stands in a strong wind, rain or a quake, gets all of it every time, as the camera,
-- the sounds and the particles follow it. Whoever stands still in calm weather is looked at once in 2 s: nothing changes
-- there but a roof that is built, a gust that starts or the temperature.
local place = rawget(_G, 'GetPlayerPlace')
local px, py, pz, facing = nil, nil, nil, 0.0

-- Has the player moved or turned? nil without a player.
local function moved()
    local x, y, z, heading
    if place then
        x, y, z, heading = place(0.1, 1)
        if x == false then return false end
    else
        local ped = PlayerPedId()
        local pos = ped and GetEntityCoords(ped)
        if pos then x, y, z, heading = pos.x, pos.y, pos.z, GetEntityHeading(ped) or 0.0 end
        if x and px and math.abs(x - px) <= 0.1 and math.abs(y - py) <= 0.1 and math.abs(z - pz) <= 0.1 and math.abs(heading - facing) <= 1 then return false end
    end
    if not x then return nil end
    px, py, pz, facing = x, y, z, heading or 0.0
    return true
end

CreateThread(function()
    local cachedForecast, forecastAt = {}, -math.huge
    local lookAt, readAt = -math.huge, -math.huge   -- when everything was looked at last, and when the weather was read
    local busy, quaking = true, false
    local w, wind, biome = {}, {}, nil

    while true do
        Wait(500)
        local went = moved()
        local now = GetGameTimer()
        local quake = now < ClientEffects.earthquakeRollUntil
        if went ~= nil and (went or busy or quake or quaking or ClientState.lookNow or now < ClientState.lightningFlashUntil + 1000 or now - lookAt >= 2000) then
            lookAt, quaking = now, quake
            local x, y, z = px, py, pz
            local here = went and GetBiomeAt(x, z) or biome or GetBiomeAt(x, z) or 'pine_forest'
            if here ~= biome or busy or ClientState.lookNow or now - readAt >= 1000 then
                biome, readAt = here, now
                w = D8Weather.ReadBiome(biome) or {}
                wind = GetWindAt(x, y + 1.5, z) or {}
                if getStat then ClientState.gameTemp = getStat('temperature') or ClientState.gameTemp end
            end
            ClientState.lookNow = false
            ClientSnow.Update(biome, w, wind, now)
            ClientWinter.Look(ClientState.gameTemp or w.temp)
            local underRoof = IsUnderRoof(x, y + 1.0, z)
            local skyExposure = GetSkyExposure(x, y + 1.0, z) or 1.0

            if now - forecastAt >= 5000 or #cachedForecast == 0 then
                forecastAt = now
                local raw = GetWeatherForecast(biome) or {}
                local limit = (ClientState.serverSnap and ClientState.serverSnap.ui and ClientState.serverSnap.ui.forecastSlots) or 5
                cachedForecast = {}
                for i = 1, math.min(#raw, limit) do
                    cachedForecast[i] = raw[i]
                end
            end

            local s = ClientState.lastSample or {}
            ClientState.lastSample = s
            s.biome, s.rain, s.snow, s.fog, s.temp = biome, w.rain or 0, w.snow or 0, w.fog or 0, w.temp or 68
            s.windSpeed, s.windDir = wind.speed or w.wind or 0, wind.dir or 0
            s.underRoof, s.skyExposure, s.forecast = underRoof, skyExposure, cachedForecast

            local snap = ClientState.serverSnap
            local uiCfg = snap and snap.ui or nil
            local bData = snap and snap.biomes and snap.biomes[biome] or nil
            local precip = bData and bData.precip or 'none'
            busy = precip ~= 'none' or (wind.speed or 0) >= 10.0

            ClientEffects.UpdateIndoorAtmosphere(underRoof, skyExposure, uiCfg)
            ClientEffects.UpdateCameraRoll(wind, facing, underRoof, uiCfg)
            if uiCfg then ClientEffects.UpdateAmbienceAudio(vector3(x, y, z), precip, wind, uiCfg) end
            ClientEffects.UpdateLocalParticles(precip ~= 'none' and vector3(x, y, z) or nil, precip, underRoof)

            sendHudUpdate()
        end
    end
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= RES_NAME then return end
    if ClientState.adminOpen then
        SetNuiFocus(false, false)
    end
    ClientEffects.Cleanup()
    ClientWinter.Cleanup()
end)
