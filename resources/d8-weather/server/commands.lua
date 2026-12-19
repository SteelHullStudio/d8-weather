-- Admin commands (/weather, /weatherevent, /weatherforecast, /weatherui) and net-guarded NUI admin events.

local function isWeatherAdmin(source)
    if not source or source == 0 then return true end
    local ace = (Config and Config.AdminAce) or 'd8.weather.admin'
    return IsPlayerAceAllowed(source, ace) or IsPlayerAdmin(source)
end

local function reply(source, msg)
    if not source or source == 0 then
        WeatherLog(msg)
    else
        SendChatMessage(source, '[d8-weather] ' .. msg)
    end
end

-- =============================================================================
-- /weather <biome|all> <preset|reset>
-- =============================================================================
RegisterCommand('weather', function(source, args)
    if not isWeatherAdmin(source) then
        reply(source, 'Permission denied (requires ACE ' .. tostring(Config.AdminAce or 'd8.weather.admin') .. ').')
        return
    end

    local biomeArg = args and args[1]
    local presetArg = args and args[2]
    if not biomeArg or not presetArg then
        reply(source, 'Usage: /weather <biome|all> <clear|rain|storm|snow|blizzard|fog|sandstorm|acid|hail|ashfall|aurora|rainbow|reset>')
        return
    end

    if presetArg:lower() == 'reset' or presetArg:lower() == 'auto' then
        local ok, err = WeatherClearOverrides(biomeArg)
        if ok then
            reply(source, ('Cleared weather override for %s.'):format(biomeArg))
        else
            reply(source, tostring(err))
        end
        return
    end

    local ok, err = WeatherApplyPreset(biomeArg, presetArg)
    if ok then
        reply(source, ('Applied %s weather to %s.'):format(presetArg:lower(), biomeArg))
    else
        reply(source, tostring(err))
    end
end)

-- =============================================================================
-- /weatherevent <tornado|earthquake|horde_fog|lightning|stop>
-- =============================================================================
RegisterCommand('weatherevent', function(source, args)
    if not isWeatherAdmin(source) then
        reply(source, 'Permission denied (requires ACE ' .. tostring(Config.AdminAce or 'd8.weather.admin') .. ').')
        return
    end

    local kind = args and args[1] and args[1]:lower()
    if not kind then
        reply(source, 'Usage: /weatherevent <tornado|earthquake|horde_fog|lightning|stop>')
        return
    end

    if kind == 'stop' then
        local ok, count = WeatherStopAllEvents(false)
        if ok then
            reply(source, ('Stopped %d active weather event(s).'):format(count or 0))
        else
            reply(source, 'No active weather events to stop.')
        end
        return
    end

    local opts = { force = true }
    if source and source > 0 then
        local p = GetPlayer(source)
        if p and p.position then
            opts.pos = p.position
            opts.biome = GetBiomeAt(p.position.x, p.position.z)
        end
    end

    local ok, res = WeatherStartEvent(kind, opts)
    if ok then
        reply(source, ('Triggered weather event: %s.'):format(kind))
    else
        reply(source, tostring(res))
    end
end)

-- =============================================================================
-- /weatherforecast [biome]
-- =============================================================================
RegisterCommand('weatherforecast', function(source, args)
    local biome = args and args[1] and D8Weather.NormalizeBiome(args[1]) or nil
    if not biome and source and source > 0 then
        local p = GetPlayer(source)
        if p and p.position then
            biome = GetBiomeAt(p.position.x, p.position.z)
        end
    end
    biome = biome or 'pine_forest'

    local slots = GetWeatherForecast(biome) or {}
    local limit = math.min(#slots, (Config.UI and Config.UI.ForecastSlots) or 5)
    local label = D8Weather.BiomeLabels[biome] or biome
    if limit == 0 then
        reply(source, ('No forecast data available for %s.'):format(label))
        return
    end

    local parts = {}
    for i = 1, limit do
        local s = slots[i]
        local mins = math.floor(s.minutesAhead or (i * 30))
        local cond = 'Clear'
        if (s.snow or 0) >= 0.5 then
            cond = 'Snow'
        elseif (s.rain or 0) >= 0.6 then
            cond = 'Storm'
        elseif (s.rain or 0) >= 0.2 then
            cond = 'Rain'
        elseif (s.fog or 0) >= 0.5 then
            cond = 'Fog'
        end
        parts[#parts + 1] = ('+%dm: %s (%.0fF, %.0fm/s)'):format(mins, cond, s.temp or 68, s.wind or 0)
    end
    reply(source, ('Forecast [%s]: %s'):format(label, table.concat(parts, ' | ')))
end)

-- =============================================================================
-- /weatherui (opens Minimal Dark Admin Control Panel)
-- =============================================================================
RegisterCommand('weatherui', function(source)
    if not source or source == 0 then
        WeatherLog('The /weatherui command must be run by an in-game admin client.')
        return
    end
    if not isWeatherAdmin(source) then
        reply(source, 'Permission denied (requires ACE ' .. tostring(Config.AdminAce or 'd8.weather.admin') .. ').')
        return
    end
    TriggerClientEvent('d8-weather:openAdminUi', source, WeatherBuildClientSnapshot())
end)

-- =============================================================================
-- Net-Guarded Server Net Events (Admin NUI actions)
-- =============================================================================
RegisterNetEvent('d8-weather:adminSetWeather', {
    rate = 4,
    burst = 8,
    maxBytes = 256,
    args = {
        { type = 'string', min = 1, max = 32 },
        { type = 'string', min = 1, max = 32 },
    },
}, function(biomeOrAll, presetName)
    local source = source
    if not isWeatherAdmin(source) then return end

    if presetName == 'reset' then
        WeatherClearOverrides(biomeOrAll)
    else
        WeatherApplyPreset(biomeOrAll, presetName)
    end
end)

RegisterNetEvent('d8-weather:adminTriggerEvent', {
    rate = 2,
    burst = 4,
    maxBytes = 256,
    args = {
        { type = 'string', min = 1, max = 32 },
        { type = 'string', min = 1, max = 32, optional = true },
    },
}, function(kind, biome)
    local source = source
    if not isWeatherAdmin(source) then return end

    local opts = { force = true }
    if biome and biome ~= 'all' then
        opts.biome = D8Weather.NormalizeBiome(biome)
    elseif source and source > 0 then
        local p = GetPlayer(source)
        if p and p.position then
            opts.pos = p.position
            opts.biome = GetBiomeAt(p.position.x, p.position.z)
        end
    end
    WeatherStartEvent(kind, opts)
end)

RegisterNetEvent('d8-weather:adminStopEvent', {
    rate = 4,
    burst = 8,
    maxBytes = 128,
    args = {
        { type = 'string', min = 1, max = 64, optional = true },
    },
}, function(eventId)
    local source = source
    if not isWeatherAdmin(source) then return end

    if eventId and eventId ~= 'all' then
        WeatherStopEvent(eventId)
    else
        WeatherStopAllEvents(false)
    end
end)

RegisterNetEvent('d8-weather:adminRequestState', {
    rate = 4,
    burst = 8,
    maxBytes = 64,
    args = {},
}, function()
    local source = source
    if not isWeatherAdmin(source) then return end
    WeatherSyncClient(source)
end)
