-- d8-weather server core: shared state, lifecycle, client sync, and public exports.

local RES_NAME = GetCurrentResourceName()

WeatherState = {
    ready = false,
    powerMode = 'off',         -- 'day8' | 'vanilla' | 'off'
    biomePresets = {},         -- biome -> presetName (nil = natural)
    biomePhenomena = {},       -- biome -> { aurora = bool, rainbow = bool, mirage = bool }
    biomePrecip = {},          -- biome -> 'none'|'rain'|'storm'|'snow'|'blizzard'|'hail'|'acid'|'ashfall'|'sandstorm'
    rainbowUntil = {},         -- biome -> gameTimer ms
    lastRainState = {},        -- biome -> boolean
    activeEvents = {},         -- eventId -> event record
    nextEventId = 1,
    turbines = {},             -- posKey -> { pos, blockName, tier, watts, windSpeed, skyExposure, owner, nodeAdded }
    playerLiners = {},         -- source -> { tier = 0..3, updatedAt = ms }
    dirtyTurbines = false,
}

function WeatherLog(msg)
    print('[d8-weather] ' .. tostring(msg))
end

function WeatherDebug(msg)
    if Config and Config.Debug then
        print('[d8-weather:debug] ' .. tostring(msg))
    end
end

-- Build a compact state snapshot for clients (HUD, overlays, phenomena, active events).
function WeatherBuildClientSnapshot()
    local eventsList = {}
    for _, ev in pairs(WeatherState.activeEvents) do
        eventsList[#eventsList + 1] = {
            id = ev.id,
            kind = ev.kind,
            biome = ev.biome,
            pos = ev.pos,
            radius = ev.radius,
            intensity = ev.intensity,
            endsAt = ev.endsAt,
            remainingSec = math.max(0, math.floor(((ev.endsAt or 0) - GetGameTimer()) / 1000)),
        }
    end

    local biomes = {}
    for _, b in ipairs(D8Weather.Biomes) do
        local w = D8Weather.ReadBiome(b) or {}
        biomes[b] = {
            preset = WeatherState.biomePresets[b],
            precip = WeatherState.biomePrecip[b] or 'none',
            phenomena = WeatherState.biomePhenomena[b] or {},
            rain = w.rain or 0,
            snow = w.snow or 0,
            cloud = w.cloud or 0,
            fog = w.fog or 0,
            wind = w.wind or 0,
            temp = w.temp or 68,
            spectrum = w.spectrum,
        }
    end

    return {
        biomes = biomes,
        events = eventsList,
        powerMode = WeatherState.powerMode,
        turbineCount = WeatherCountTurbines(),
        snowCover = D8Weather.SnowCoverSettings(Config.SnowCover),
        whiteChristmas = WeatherState.whiteChristmas,
        snowFloor = WeatherChristmas and WeatherChristmas.cover or nil,
        winter = D8Weather.WinterSettings(Config.Winter),
        warmth = Config.Warmth,
        ui = {
            showHudBadge = not (Config.UI and Config.UI.ShowHudBadge == false),
            hudPosition = (Config.UI and Config.UI.HudPosition) or 'top-center',
            enableOverlays = not (Config.UI and Config.UI.EnableOverlays == false),
            overlayOpacity = (Config.UI and Config.UI.OverlayOpacity) or 0.85,
            precipitationFps = (Config.UI and Config.UI.PrecipitationFps) or 30,
            maxGustCameraRoll = (Config.UI and Config.UI.MaxGustCameraRoll) or 2.2,
            rainDropletsInVehicles = not (Config.Precipitation and Config.Precipitation.RainDropletsInVehicles == false),
            enableAmbienceAudio = not (Config.Precipitation and Config.Precipitation.EnableAmbienceAudio == false),
            ambienceVolume = (Config.Precipitation and Config.Precipitation.AmbienceVolume) or 0.65,
            indoorAudioDamp = (Config.Precipitation and Config.Precipitation.IndoorAudioDamp) or 0.35,
            indoorFogFactor = (Config.Atmosphere and Config.Atmosphere.IndoorFogFactor) or 0.22,
            forecastSlots = (Config.UI and Config.UI.ForecastSlots) or 5,
        },
    }
end

function WeatherSyncClient(source)
    if not source then return end
    TriggerClientEvent('d8-weather:syncState', source, WeatherBuildClientSnapshot())
end

function WeatherBroadcastState()
    local snap = WeatherBuildClientSnapshot()
    TriggerClientEvent('d8-weather:syncState', -1, snap)
end

-- =============================================================================
-- Server Exports (for RP frameworks, phone apps, electrician jobs, admin panels)
-- =============================================================================
exports('GetCurrentWeather', function(biome)
    local b = D8Weather.NormalizeBiome(biome) or 'pine_forest'
    local w = D8Weather.ReadBiome(b) or {}
    return {
        biome = b,
        preset = WeatherState.biomePresets[b],
        precip = WeatherState.biomePrecip[b] or 'none',
        phenomena = WeatherState.biomePhenomena[b] or {},
        rain = w.rain or 0,
        snow = w.snow or 0,
        cloud = w.cloud or 0,
        fog = w.fog or 0,
        wind = w.wind or 0,
        temp = w.temp or 68,
        spectrum = w.spectrum,
        changedAt = w.changedAt,
    }
end)

-- Snow on the ground (Config.SnowCover). Every player's game works out its own snow from the weather; these change
-- what it starts from, for everybody.
-- WhiteChristmas(true, { biomes = nil (all), heavy = 0.6, amount = 1, melt = 120, owner = 'd8-christmas' }):
-- snowfall in waves in every biome (no rain; the temperature is left alone) and snow on the ground everywhere.
-- WhiteChristmas(false): everything back as it was. Safe to call twice; undone by itself when the owner stops.
exports('WhiteChristmas', function(on, opts) return WeatherWhiteChristmas(on, opts) end)

-- SetSnowCover(amount, { melt = 30, owner }): at least this much snow on the ground for everybody; 0 takes it away.
exports('SetSnowCover', function(amount, opts) return WeatherSetSnowCover(amount, opts) end)

-- Aurora(true, { preset = nil, strength = 1, owner }): northern lights in every biome at night until Aurora(false).
exports('Aurora', function(on, opts) return WeatherAurora(on, opts) end)

-- SetWhiteChristmas(true, { amount = 1, melt = 120 }): only the snow on the ground in every biome (no snowfall), until
-- SetWhiteChristmas(false). melt: seconds to get there (and back when it ends).
exports('SetWhiteChristmas', function(on, opts)
    opts = type(opts) == 'table' and opts or {}
    local amount = math.max(0, math.min(1, tonumber(opts.amount) or 1))
    local melt = math.max(0, math.min(3600, tonumber(opts.melt) or 120))
    WeatherState.whiteChristmas = on and { on = true, amount = amount, melt = melt } or { on = false, melt = melt }
    WeatherBroadcastState()
    return true
end)

exports('IsWhiteChristmas', function()
    local w = WeatherState.whiteChristmas
    return w ~= nil and w.on == true
end)

-- The snow settings as the players get them (Config.SnowCover with every field filled in) and the white Christmas.
exports('GetSnowCover', function()
    return { settings = D8Weather.SnowCoverSettings(Config.SnowCover), whiteChristmas = WeatherState.whiteChristmas,
        christmas = WeatherChristmasState() }
end)

-- 'weather' (grows with snowfall, melts after), 'winter' (a fixed winter everywhere) or 'off', until the resource restarts.
exports('SetSnowCoverMode', function(mode)
    if mode ~= 'weather' and mode ~= 'winter' and mode ~= 'off' then return false end
    Config.SnowCover = type(Config.SnowCover) == 'table' and Config.SnowCover or {}
    Config.SnowCover.Mode = mode
    WeatherBroadcastState()
    return true
end)

exports('GetForecast', function(biome)
    local b = D8Weather.NormalizeBiome(biome) or 'pine_forest'
    local raw = GetWeatherForecast(b) or {}
    local limit = (Config.UI and Config.UI.ForecastSlots) or 5
    local out = {}
    for i = 1, math.min(#raw, limit) do
        out[i] = raw[i]
    end
    return out
end)

exports('GetWindAtPos', function(x, y, z)
    if type(x) == 'table' then
        return GetWindAt(x.x or x[1] or 0, x.y or x[2] or 0, x.z or x[3] or 0)
    end
    return GetWindAt(tonumber(x) or 0, tonumber(y) or 0, tonumber(z) or 0)
end)

exports('StartWeatherEvent', function(kind, opts)
    return WeatherStartEvent(kind, opts)
end)

exports('StopWeatherEvent', function(id)
    return WeatherStopEvent(id)
end)

-- A preset by name, as the admin panel sets it: biome weather, atmosphere and phenomena together (a cutscene or
-- showcase that wants a real blizzard). biomeOrAll: a biome or 'all'.
exports('ApplyPreset', function(biomeOrAll, presetName)
    return WeatherApplyPreset(biomeOrAll, presetName)
end)

-- Back to the natural weather (what ApplyPreset or the admin panel set is dropped).
exports('ResetWeather', function(biomeOrAll)
    return WeatherClearOverrides(biomeOrAll)
end)

exports('GetActiveEvents', function()
    local list = {}
    local now = GetGameTimer()
    for _, ev in pairs(WeatherState.activeEvents) do
        list[#list + 1] = {
            id = ev.id,
            kind = ev.kind,
            biome = ev.biome,
            pos = ev.pos,
            radius = ev.radius,
            intensity = ev.intensity,
            startedAt = ev.startedAt,
            endsAt = ev.endsAt,
            remainingSec = math.max(0, math.floor(((ev.endsAt or 0) - now) / 1000)),
        }
    end
    return list
end)

exports('GetWindTurbines', function()
    return WeatherGetTurbinesList()
end)

exports('GetPowerIntegrationMode', function()
    return WeatherState.powerMode
end)

-- =============================================================================
-- Core Event Hooks & Lifecycle
-- =============================================================================
AddEventHandler('weatherChanged', function(biome, state, worldTime)
    if not WeatherState.ready then return end
    WeatherOnBiomeChanged(biome, state, worldTime)
end)

AddEventHandler('playerSpawned', function(player)
    if not WeatherState.ready then return end
    local src = type(player) == 'table' and player.source or player
    if src then
        WeatherSyncClient(src)
    end
end)

AddEventHandler('playerDropped', function(player)
    local src = type(player) == 'table' and player.source or player
    if src then
        WeatherState.playerLiners[src] = nil
    end
end)

AddEventHandler('onResourceStart', function(resourceName)
    if resourceName ~= RES_NAME then return end
    if Config and Config.Enabled == false then
        WeatherLog('Disabled via Config.Enabled = false.')
        return
    end

    WeatherInitEconomy()
    WeatherInitAtmosphere()
    WeatherInitTurbines()
    WeatherInitEvents()
    WeatherInitAutoDisasters()
    WeatherInitSurvival()
    WeatherInitChristmas()

    WeatherState.ready = true
    WeatherBroadcastState()
    WeatherLog(('Started (power mode: %s).'):format(WeatherState.powerMode))
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= RES_NAME then return end
    WeatherStopAllEvents(true)
    WeatherSaveTurbinesNow()
    ClearAtmosphereOverrides()
    ClearBiomeWeather()
    WeatherState.ready = false
    WeatherLog('Stopped and restored vanilla weather/atmosphere state.')
end)
