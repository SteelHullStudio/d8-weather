-- Dynamic Wind Turbines with automatic Power Grid mode detection ('day8' / 'vanilla' / 'off').
-- Samples GetWindAt + GetSkyExposure and feeds live wattage into Day8Core A16 Power Grid via SetPowerOutput.

local KVP_TURBINES = 'd8-weather:turbines'

local function detectPowerMode()
    local cfgMode = (Config.WindTurbines and Config.WindTurbines.PowerMode) or 'auto'
    if cfgMode == 'day8' or cfgMode == 'vanilla' or cfgMode == 'off' then
        return cfgMode
    end

    if rawget(_G, 'GetPowerMode') then
        local mode = GetPowerMode()
        if mode == 'day8' or mode == 'vanilla' or mode == 'off' then
            return mode
        end
    end

    local convar = GetConvar('day8_power', 'day8')
    if convar == 'day8' or convar == 'vanilla' or convar == 'off' then
        return convar
    end
    return 'day8'
end

function WeatherCountTurbines()
    local n = 0
    for _ in pairs(WeatherState.turbines) do
        n = n + 1
    end
    return n
end

function WeatherGetTurbinesList()
    local out = {}
    for key, t in pairs(WeatherState.turbines) do
        out[#out + 1] = {
            id = key,
            blockName = t.blockName,
            label = t.label,
            pos = t.pos,
            watts = t.watts or 0,
            ratedWatts = t.ratedWatts or 0,
            windSpeed = t.windSpeed or 0,
            skyExposure = t.skyExposure or 0,
            powerMode = WeatherState.powerMode,
        }
    end
    return out
end

local function computeTurbineWatts(tierCfg, windSpeed, skyExposure)
    local minSky = (Config.WindTurbines and Config.WindTurbines.MinSkyExposure) or 0.35
    if skyExposure < minSky then
        return 0
    end
    local cutIn = tierCfg.cutInSpeed or 2.5
    local rated = tierCfg.ratedSpeed or 15.0
    local maxW = tierCfg.ratedWatts or 150
    if windSpeed < cutIn then
        return 0
    end
    if windSpeed >= rated then
        return math.floor(maxW * D8Weather.Clamp(skyExposure, 0.5, 1.0) + 0.5)
    end
    -- Cubic wind power curve between cut-in and rated wind speed
    local frac = (windSpeed - cutIn) / math.max(0.1, rated - cutIn)
    local curve = frac * frac * frac
    local eff = D8Weather.Clamp(0.4 + 0.6 * skyExposure, 0.4, 1.0)
    return math.floor(maxW * curve * eff + 0.5)
end

local function loadTurbinesFromKvp()
    if Config.EnablePersistence == false then return end
    local saved = GetResourceKvp(KVP_TURBINES)
    if type(saved) ~= 'table' then return end
    local tiers = (Config.WindTurbines and Config.WindTurbines.Tiers) or {}
    local loaded = 0
    for key, rec in pairs(saved) do
        if type(rec) == 'table' and type(rec.pos) == 'table' and tiers[rec.blockName] then
            local tcfg = tiers[rec.blockName]
            WeatherState.turbines[key] = {
                pos = { x = rec.pos.x, y = rec.pos.y, z = rec.pos.z },
                blockName = rec.blockName,
                label = tcfg.label or rec.blockName,
                ratedWatts = tcfg.ratedWatts or 150,
                watts = 0,
                windSpeed = 0,
                skyExposure = 1.0,
                owner = rec.owner,
                nodeAdded = false,
            }
            loaded = loaded + 1
        end
    end
    if loaded > 0 then
        WeatherLog(('Loaded %d persisted wind turbines.'):format(loaded))
    end
end

function WeatherSaveTurbinesNow()
    if Config.EnablePersistence == false then return end
    local payload = {}
    for key, t in pairs(WeatherState.turbines) do
        payload[key] = {
            pos = t.pos,
            blockName = t.blockName,
            owner = t.owner,
        }
    end
    SetResourceKvp(KVP_TURBINES, payload)
    WeatherState.dirtyTurbines = false
end

local function ensureTurbinePowerNode(t)
    if WeatherState.powerMode ~= 'day8' then return end
    if t.nodeAdded then return end
    local tiers = (Config.WindTurbines and Config.WindTurbines.Tiers) or {}
    local tcfg = tiers[t.blockName]
    if not tcfg then return end

    local existing = GetPowerNode(t.pos)
    if not existing then
        AddPowerNode(t.pos, {
            kind = 'wind',
            watts = t.watts or 0,
            on = true,
            merit = tcfg.merit or 0,
            level = tcfg.level or 0,
        })
    end
    t.nodeAdded = true
end

function WeatherRegisterTurbineAt(pos, blockName, owner)
    local tiers = (Config.WindTurbines and Config.WindTurbines.Tiers) or {}
    local tcfg = tiers[blockName]
    if not tcfg then return nil end

    local bx = math.floor((pos.x or pos[1] or 0) + 0.5)
    local by = math.floor((pos.y or pos[2] or 0) + 0.5)
    local bz = math.floor((pos.z or pos[3] or 0) + 0.5)
    local key = D8Weather.PosKey(bx, by, bz)

    local rec = WeatherState.turbines[key]
    if not rec then
        rec = {
            pos = { x = bx, y = by, z = bz },
            blockName = blockName,
            label = tcfg.label or blockName,
            ratedWatts = tcfg.ratedWatts or 150,
            watts = 0,
            windSpeed = 0,
            skyExposure = 1.0,
            owner = owner,
            nodeAdded = false,
        }
        WeatherState.turbines[key] = rec
        WeatherState.dirtyTurbines = true
        ensureTurbinePowerNode(rec)
    end
    return rec
end

local function tickTurbines()
    local wcfg = Config.WindTurbines or {}
    if wcfg.Enabled == false then return end
    if WeatherState.powerMode == 'off' then return end

    local tiers = wcfg.Tiers or {}
    local rotorChild = wcfg.RotorChildName or 'Rotor'
    local nacelleChild = wcfg.NacelleChildName or 'Nacelle'
    local removed = {}

    for key, t in pairs(WeatherState.turbines) do
        local blk = GetBlock(t.pos.x, t.pos.y, t.pos.z)
        -- If chunk is loaded and block was removed/replaced, clean up.
        if blk and blk.name and blk.name ~= t.blockName then
            removed[#removed + 1] = key
        else
            local tcfg = tiers[t.blockName]
            if tcfg then
                local wind = GetWindAt(t.pos.x, t.pos.y + 4.0, t.pos.z) or {}
                local speed = wind.speed or 0.0
                local dir = wind.dir or 0.0
                local sky = GetSkyExposure(t.pos.x, t.pos.y + 2.0, t.pos.z) or 1.0
                local newWatts = computeTurbineWatts(tcfg, speed, sky)
                local prevWatts = t.watts or 0

                t.windSpeed = D8Weather.Round(speed, 1)
                t.skyExposure = D8Weather.Round(sky, 2)
                t.watts = newWatts

                if WeatherState.powerMode == 'day8' then
                    ensureTurbinePowerNode(t)
                    if newWatts ~= prevWatts then
                        SetPowerOutput(t.pos, newWatts)
                        TriggerEvent('d8-weather:turbineOutputChanged', {
                            id = key,
                            blockName = t.blockName,
                            pos = t.pos,
                            watts = newWatts,
                            previousWatts = prevWatts,
                            windSpeed = t.windSpeed,
                            skyExposure = t.skyExposure,
                        })
                    end
                end

                -- Animate custom turbine bundle children when present (safe no-op on vanilla block).
                local spin = D8Weather.Clamp(speed / math.max(1.0, tcfg.ratedSpeed or 16.0), 0.0, 2.0)
                pcall(SetBlockChildAnimationSpeed, t.pos, rotorChild, spin)
                pcall(SetBlockChildRotation, t.pos, nacelleChild, dir, 2.0)

                -- Update hover info text for players inspecting the turbine.
                local statusText = ('%s | %d / %d W | Wind %.1f m/s %s | Sky %d%%'):format(
                    t.label,
                    newWatts,
                    t.ratedWatts,
                    t.windSpeed,
                    D8Weather.CompassDir(dir),
                    math.floor(t.skyExposure * 100)
                )
                pcall(SetBlockInfo, t.pos.x, t.pos.y, t.pos.z, statusText)
            end
        end
    end

    for _, key in ipairs(removed) do
        local t = WeatherState.turbines[key]
        if t and WeatherState.powerMode == 'day8' then
            pcall(RemovePowerNode, t.pos)
        end
        WeatherState.turbines[key] = nil
        WeatherState.dirtyTurbines = true
    end

    if WeatherState.dirtyTurbines then
        WeatherSaveTurbinesNow()
    end
end

-- Auto-discover placed turbine blocks when activated by a player and display live telemetry.
AddEventHandler('blockActivated', function(player, pos, blockName)
    if not WeatherState.ready then return end
    local tiers = (Config.WindTurbines and Config.WindTurbines.Tiers) or {}
    if not tiers[blockName] then return end

    local src = type(player) == 'table' and player.source or player
    local steamId = src and GetPlayerSteamId(src) or nil
    local t = WeatherRegisterTurbineAt(pos, blockName, steamId)
    if not t then return end

    if WeatherState.powerMode == 'off' then
        Notify(src, ('%s: Power system is disabled (decorative mode).'):format(t.label), { type = 'info' })
    elseif WeatherState.powerMode == 'vanilla' then
        Notify(src, ('%s: Vanilla power mode active (wind %.1f m/s).'):format(t.label, t.windSpeed or 0), { type = 'info' })
    else
        Notify(src, ('%s: %d / %d W (Wind %.1f m/s, Sky %d%%)'):format(
            t.label, t.watts or 0, t.ratedWatts or 0, t.windSpeed or 0, math.floor((t.skyExposure or 1) * 100)
        ), { type = 'info' })
    end
end)

function WeatherInitTurbines()
    local wcfg = Config.WindTurbines or {}
    WeatherState.powerMode = detectPowerMode()

    if wcfg.Enabled == false then
        WeatherLog('Wind turbines disabled via Config.WindTurbines.Enabled = false.')
        return
    end

    loadTurbinesFromKvp()

    if WeatherState.powerMode == 'day8' then
        local tiers = wcfg.Tiers or {}
        for blockName, tcfg in pairs(tiers) do
            RegisterPowerBlock(blockName, {
                kind = 'wind',
                watts = tcfg.ratedWatts or 150,
                merit = tcfg.merit or 0,
                level = tcfg.level or 0,
            })
        end
        for _, t in pairs(WeatherState.turbines) do
            ensureTurbinePowerNode(t)
        end
        WeatherLog("Power mode 'day8' detected — wind turbines integrated with Day8 A16 Power Grid.")
    elseif WeatherState.powerMode == 'vanilla' then
        WeatherLog("Power mode 'vanilla' detected — wind turbines falling back to vanilla generator block behavior.")
    else
        WeatherLog("Power mode 'off' detected — wind turbines running in decorative/inactive mode.")
    end

    CreateThread(function()
        while true do
            local interval = (Config.WindTurbines and Config.WindTurbines.UpdateIntervalMs) or 5000
            Wait(math.max(1500, interval))
            if WeatherState.ready then
                tickTurbines()
            end
        end
    end)
end
