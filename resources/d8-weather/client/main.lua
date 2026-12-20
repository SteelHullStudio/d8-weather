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

local function sendHudUpdate()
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
        temp = math.floor((ClientState.gameTemp or biomeData.temp or s.temp or 68) + 0.5),
        windSpeed = D8Weather.Round(s.windSpeed or 0, 1),
        windDir = math.floor((s.windDir or 0) + 0.5),
        windCompass = D8Weather.CompassDir(s.windDir or 0),
        underRoof = s.underRoof,
        skyExposure = D8Weather.Round(s.skyExposure or 1, 2),
        activeEvent = activeBanner,
        events = snap.events or {},
        forecast = s.forecast or {},
        powerMode = snap.powerMode or 'day8',
        turbineCount = snap.turbineCount or 0,
        flash = GetGameTimer() < ClientState.lightningFlashUntil,
        ui = uiCfg,
    })
end

-- The game's own outside temperature at the player (what its compass shows), so the badge never disagrees with it
AddEventHandler('playerStatsChanged', function(stats)
    if type(stats) == 'table' and type(stats.temperature) == 'number' then ClientState.gameTemp = stats.temperature end
end)
CreateThread(function()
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
end)

-- =============================================================================
-- Server -> Client Net Events
-- =============================================================================
RegisterNetEvent('d8-weather:syncState', function(snapshot)
    if type(snapshot) ~= 'table' then return end
    ClientState.serverSnap = snapshot
    sendHudUpdate()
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
CreateThread(function()
    local forecastTick = 0
    local cachedForecast = {}

    while true do
        Wait(500)
        local ped = PlayerPedId()
        local pos = ped and GetEntityCoords(ped)
        if pos then
            local x, y, z = pos.x, pos.y, pos.z
            local heading = GetEntityHeading(ped) or 0.0
            local biome = GetBiomeAt(x, z) or 'pine_forest'
            local w = D8Weather.ReadBiome(biome) or {}
            local wind = GetWindAt(x, y + 1.5, z) or {}
            local underRoof = IsUnderRoof(x, y + 1.0, z)
            local skyExposure = GetSkyExposure(x, y + 1.0, z) or 1.0

            forecastTick = forecastTick + 1
            if forecastTick >= 10 or #cachedForecast == 0 then
                forecastTick = 0
                local raw = GetWeatherForecast(biome) or {}
                local limit = (ClientState.serverSnap and ClientState.serverSnap.ui and ClientState.serverSnap.ui.forecastSlots) or 5
                cachedForecast = {}
                for i = 1, math.min(#raw, limit) do
                    cachedForecast[i] = raw[i]
                end
            end

            ClientState.lastSample = {
                biome = biome,
                rain = w.rain or 0,
                snow = w.snow or 0,
                fog = w.fog or 0,
                temp = w.temp or 68,
                windSpeed = wind.speed or w.wind or 0,
                windDir = wind.dir or 0,
                underRoof = underRoof,
                skyExposure = skyExposure,
                forecast = cachedForecast,
            }

            local snap = ClientState.serverSnap
            local uiCfg = snap and snap.ui or {}
            local bData = snap and snap.biomes and snap.biomes[biome] or {}
            local precip = bData.precip or 'none'

            ClientEffects.UpdateIndoorAtmosphere(underRoof, skyExposure, uiCfg)
            ClientEffects.UpdateCameraRoll(wind, heading, underRoof, uiCfg)
            ClientEffects.UpdateAmbienceAudio(pos, precip, wind, uiCfg)
            ClientEffects.UpdateLocalParticles(pos, precip, underRoof)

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
end)
