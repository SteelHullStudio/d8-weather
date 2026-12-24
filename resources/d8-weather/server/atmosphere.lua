-- Atmosphere, biome weather presets, precipitation classification, and sky phenomena (aurora, rainbow, mirage).

local function classifyNaturalPrecip(biome, w)
    local pcfg = Config.Precipitation or {}
    if not w then return 'none' end
    local rain = w.rain or 0
    local snow = w.snow or 0
    local wind = w.wind or 0
    local fog = w.fog or 0

    if biome == 'desert' and wind >= 16.0 and fog >= 0.45 and pcfg.EnableSandstorm ~= false then
        return 'sandstorm'
    end
    if biome == 'burnt_forest' and fog >= 0.45 and wind >= 9.0 and pcfg.EnableAshfall ~= false then
        return 'ashfall'
    end
    if snow >= 0.75 and wind >= 14.0 and pcfg.EnableSnowBlizzard ~= false then
        return 'blizzard'
    end
    if snow >= 0.20 and pcfg.EnableSnowBlizzard ~= false then
        return 'snow'
    end
    if rain >= 0.75 and wind >= 14.0 and pcfg.EnableRain ~= false then
        return 'storm'
    end
    if rain >= 0.15 and pcfg.EnableRain ~= false then
        return 'rain'
    end
    return 'none'
end

local function buildBaseAtmosphere()
    local acfg = Config.Atmosphere or {}
    local opts = {}
    -- 0.08 with 95 and 650 were the defaults until 0.1.17: they hid the far land for everybody. A config.lua copied from
    -- that time still has them, so exactly these count as "not set".
    if acfg.FogDensity and not (acfg.FogDensity == 0.08 and acfg.FogHeight == 95) then opts.fogDensity = acfg.FogDensity end
    if acfg.IndoorFogFactor ~= nil then opts.indoorFogFactor = acfg.IndoorFogFactor end
    if acfg.SunGlow ~= nil then opts.sunGlow = acfg.SunGlow end
    if acfg.MoonGlow ~= nil then opts.moonGlow = acfg.MoonGlow end
    if acfg.ViewDistance and acfg.ViewDistance ~= 650 then opts.viewDistance = acfg.ViewDistance end
    if acfg.CloudCoverage ~= nil then opts.cloudCoverage = acfg.CloudCoverage end
    return opts
end

function WeatherRefreshGlobalAtmosphere()
    if Config.Atmosphere and Config.Atmosphere.Enabled == false then
        ClearAtmosphereOverrides()
        return
    end

    local opts = buildBaseAtmosphere()

    -- Horde Fog event takes priority over normal global fog settings.
    for _, ev in pairs(WeatherState.activeEvents) do
        if ev.kind == 'horde_fog' then
            local hcfg = (Config.Events and Config.Events.HordeFog) or {}
            opts.fogDensity = hcfg.FogDensity or 0.92
            opts.viewDistance = hcfg.ViewDistance or 65.0
            opts.fogColor = { r = 0.28, g = 0.34, b = 0.28, a = 1.0 }
            opts.sunGlow = 0.25
            opts.moonGlow = 0.60
            SetAtmosphereOverrides(opts)
            return
        end
    end

    -- If all biomes share a single active preset with atmosphere overrides, apply them globally.
    local sharedPreset = nil
    local same = true
    for _, b in ipairs(D8Weather.Biomes) do
        local p = WeatherState.biomePresets[b]
        if sharedPreset == nil then
            sharedPreset = p
        elseif p ~= sharedPreset then
            same = false
            break
        end
    end

    if same and sharedPreset and D8Weather.Presets[sharedPreset] then
        local atmo = D8Weather.Presets[sharedPreset].atmosphere
        if type(atmo) == 'table' then
            for k, v in pairs(atmo) do
                opts[k] = v
            end
        end
    end

    SetAtmosphereOverrides(opts)
end

function WeatherApplyPreset(biomeOrAll, presetName)
    local key = type(presetName) == 'string' and presetName:lower() or ''
    local preset = D8Weather.Presets[key]
    if not preset then
        return false, 'Unknown weather preset: ' .. tostring(presetName)
    end

    local targets = {}
    if not biomeOrAll or biomeOrAll == 'all' or biomeOrAll == '*' then
        targets = D8Weather.Biomes
    else
        local norm = D8Weather.NormalizeBiome(biomeOrAll)
        if not norm then
            return false, 'Unknown biome: ' .. tostring(biomeOrAll)
        end
        targets = { norm }
    end

    local acfg = Config.Atmosphere or {}
    local specMap = acfg.BiomeSpectrum or {}

    for _, b in ipairs(targets) do
        local w = {}
        for k, v in pairs(preset.weather) do
            w[k] = v
        end
        if not w.spectrum and specMap[b] then
            w.spectrum = specMap[b]
        end

        SetBiomeWeather(b, D8Weather.ToGame(w))
        WeatherState.biomePresets[b] = key
        WeatherState.biomePrecip[b] = preset.precip or 'none'

        local phen = { aurora = false, rainbow = false, mirage = false }
        if preset.phenomenon == 'aurora' then phen.aurora = true end
        if preset.phenomenon == 'rainbow' then phen.rainbow = true end
        if preset.phenomenon == 'mirage' then phen.mirage = true end
        WeatherState.biomePhenomena[b] = phen

        TriggerEvent('d8-weather:weatherStateChanged', b, {
            preset = key,
            precip = WeatherState.biomePrecip[b],
            phenomena = phen,
            weather = D8Weather.ReadBiome(b) or w,
        })
    end

    WeatherRefreshGlobalAtmosphere()
    WeatherBroadcastState()
    return true
end

function WeatherClearOverrides(biomeOrAll)
    if not biomeOrAll or biomeOrAll == 'all' or biomeOrAll == '*' then
        ClearBiomeWeather()
        for _, b in ipairs(D8Weather.Biomes) do
            WeatherState.biomePresets[b] = nil
            WeatherState.biomePrecip[b] = classifyNaturalPrecip(b, D8Weather.ReadBiome(b))
            WeatherState.biomePhenomena[b] = { aurora = false, rainbow = false, mirage = false }
        end
    else
        local norm = D8Weather.NormalizeBiome(biomeOrAll)
        if not norm then
            return false, 'Unknown biome: ' .. tostring(biomeOrAll)
        end
        ClearBiomeWeather(norm)
        WeatherState.biomePresets[norm] = nil
        WeatherState.biomePrecip[norm] = classifyNaturalPrecip(norm, D8Weather.ReadBiome(norm))
        WeatherState.biomePhenomena[norm] = { aurora = false, rainbow = false, mirage = false }
    end

    WeatherRefreshGlobalAtmosphere()
    WeatherBroadcastState()
    return true
end

function WeatherOnBiomeChanged(biome, state, worldTime)
    local b = D8Weather.NormalizeBiome(biome)
    if not b then return end

    local now = GetGameTimer()
    local wasRaining = WeatherState.lastRainState[b] == true
    local isRaining = (state and (state.rain or 0) >= 0.25) or false
    WeatherState.lastRainState[b] = isRaining

    -- Trigger a rainbow window when rain stops during daylight.
    local phcfg = Config.Phenomena or {}
    if phcfg.EnableRainbows ~= false and wasRaining and not isRaining then
        local dur = (phcfg.RainbowDurationSec or 180) * 1000
        WeatherState.rainbowUntil[b] = now + dur
    end

    if not WeatherState.biomePresets[b] then
        WeatherState.biomePrecip[b] = classifyNaturalPrecip(b, state)
    end

    TriggerEvent('d8-weather:weatherStateChanged', b, {
        preset = WeatherState.biomePresets[b],
        precip = WeatherState.biomePrecip[b],
        phenomena = WeatherState.biomePhenomena[b] or {},
        weather = state,
        worldTime = worldTime,
    })

    WeatherBroadcastState()
end

local function isNightWindow(hour, startHour, endHour)
    if startHour > endHour then
        return hour >= startHour or hour < endHour
    end
    return hour >= startHour and hour < endHour
end

local function updateNaturalPhenomena()
    local phcfg = Config.Phenomena or {}
    local wtDay, wtHour = GetWorldTime()
    local hour = (type(wtDay) == 'table' and (wtDay.hour or wtDay.hours)) or tonumber(wtHour) or 12
    local now = GetGameTimer()
    local changed = false

    for _, b in ipairs(D8Weather.Biomes) do
        local preset = WeatherState.biomePresets[b]
        if preset ~= 'aurora' and preset ~= 'rainbow' then
            local w = D8Weather.ReadBiome(b) or {}
            local cur = WeatherState.biomePhenomena[b] or { aurora = false, rainbow = false, mirage = false }

            local forced = WeatherChristmas and WeatherChristmas.aurora ~= nil
            local wantAurora = forced or phcfg.EnableAurora ~= false
                and (b == 'snow' or b == 'pine_forest')
                and isNightWindow(hour, phcfg.AuroraStartHour or 22, phcfg.AuroraEndHour or 4)
                and (w.cloud or 0) <= 0.35
                and (w.rain or 0) <= 0.05

            local wantRainbow = phcfg.EnableRainbows ~= false
                and (WeatherState.rainbowUntil[b] or 0) > now
                and hour >= 7 and hour <= 18
                and (w.rain or 0) <= 0.15

            local wantMirage = phcfg.EnableHeatMirage ~= false
                and b == 'desert'
                and hour >= (phcfg.MirageStartHour or 11)
                and hour <= (phcfg.MirageEndHour or 16)
                and (w.temp or 70) >= 88.0

            if cur.aurora ~= wantAurora or cur.rainbow ~= wantRainbow or cur.mirage ~= wantMirage then
                WeatherState.biomePhenomena[b] = {
                    aurora = wantAurora,
                    rainbow = wantRainbow,
                    mirage = wantMirage,
                }
                changed = true
            end
        end
    end

    if changed then
        WeatherBroadcastState()
    end
end

--- Looks at the sky phenomena now (after Aurora on or off) instead of at the next round.
function WeatherRefreshPhenomena()
    updateNaturalPhenomena()
end

function WeatherInitAtmosphere()
    for _, b in ipairs(D8Weather.Biomes) do
        local w = D8Weather.ReadBiome(b)
        WeatherState.biomePrecip[b] = classifyNaturalPrecip(b, w)
        WeatherState.biomePhenomena[b] = { aurora = false, rainbow = false, mirage = false }
        WeatherState.lastRainState[b] = (w and (w.rain or 0) >= 0.25) or false
    end

    -- Apply optional per-biome spectrum overrides if configured.
    local specMap = (Config.Atmosphere and Config.Atmosphere.BiomeSpectrum) or {}
    for _, b in ipairs(D8Weather.Biomes) do
        if type(specMap[b]) == 'string' and specMap[b] ~= '' then
            SetBiomeWeather(b, { spectrum = specMap[b] })
        end
    end

    WeatherRefreshGlobalAtmosphere()

    CreateThread(function()
        while true do
            Wait(10000)
            if WeatherState.ready then
                updateNaturalPhenomena()
            end
        end
    end)
end
