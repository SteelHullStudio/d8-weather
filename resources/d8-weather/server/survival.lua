-- Server-authoritative weather survival & shelter exposure mechanics.
-- Uses IsUnderRoof, GetSkyExposure, AddPlayerBuff/RemovePlayerBuff, and SetPlayerStatModifier.

local STAT_ID_WALK = 'd8weather:walk'
local STAT_ID_STAMINA = 'd8weather:stamina'

local function clearPlayerWeatherEffects(source)
    for _, buff in pairs(D8Weather.Buffs) do
        if HasPlayerBuff(source, buff) then
            RemovePlayerBuff(source, buff)
        end
    end
    ClearPlayerStatModifier(source, STAT_ID_WALK)
    ClearPlayerStatModifier(source, STAT_ID_STAMINA)
end

local function refreshPlayerLinerTier(source)
    local cache = WeatherState.playerLiners[source]
    local now = GetGameTimer()
    if cache and (now - cache.updatedAt) < 15000 then
        return cache.tier
    end

    -- Refresh asynchronously from inventory/equipment; return cached tier immediately.
    WeatherState.playerLiners[source] = cache or { tier = 0, updatedAt = now }
    WeatherState.playerLiners[source].updatedAt = now

    GetInventory(source, function(items)
        if type(items) ~= 'table' then return end
        local best = 0
        local function checkItemName(name)
            if type(name) ~= 'string' then return end
            if name == D8Weather.Mods.LinerT3 or name == 'modArmorInsulatedLinerT3' then
                best = math.max(best, 3)
            elseif name == D8Weather.Mods.LinerT2 or name == 'modArmorInsulatedLinerT2' then
                best = math.max(best, 2)
            elseif name == D8Weather.Mods.LinerT1 or name == 'modArmorInsulatedLinerT1' then
                best = math.max(best, 1)
            end
        end

        for _, entry in pairs(items) do
            if type(entry) == 'table' then
                checkItemName(entry.name or entry.item)
                if type(entry.mods) == 'table' then
                    for _, m in pairs(entry.mods) do
                        checkItemName(type(m) == 'table' and (m.name or m.item) or m)
                    end
                end
            end
        end

        if WeatherState.playerLiners[source] then
            WeatherState.playerLiners[source].tier = best
        end
    end)

    return WeatherState.playerLiners[source].tier
end

local function getLinerReduction(tier)
    local red = (Config.Survival and Config.Survival.LinerReduction) or {}
    if tier == 3 then return D8Weather.Clamp(red.T3 or 0.90, 0, 1) end
    if tier == 2 then return D8Weather.Clamp(red.T2 or 0.60, 0, 1) end
    if tier == 1 then return D8Weather.Clamp(red.T1 or 0.30, 0, 1) end
    return 0.0
end

local function evaluatePlayerSurvival(source)
    local scfg = Config.Survival or {}
    if scfg.Enabled == false then return end

    local p = GetPlayer(source)
    if not p then return end
    local pos = p.position or (p.entityId and GetEntityCoords(p.entityId))
    if not pos then return end

    local x, y, z = pos.x or pos[1] or 0, pos.y or pos[2] or 0, pos.z or pos[3] or 0
    local underRoof = IsUnderRoof(x, y + 1.0, z)
    local sky = GetSkyExposure(x, y + 1.0, z) or 1.0
    local sheltered = underRoof or sky < (scfg.ShelteredExposureThreshold or 0.25)

    if sheltered then
        clearPlayerWeatherEffects(source)
        return
    end

    local biome = GetBiomeAt(x, z) or 'pine_forest'
    local precip = WeatherState.biomePrecip[biome] or 'none'
    local w = D8Weather.ReadBiome(biome) or {}
    local linerTier = refreshPlayerLinerTier(source)
    local mitigation = getLinerReduction(linerTier)
    local severity = 1.0 - mitigation

    local targetBuff = nil
    local walkMult = 1.0
    local staminaMult = 1.0
    local acidDmg = 0.0

    if precip == 'acid' and scfg.EnableAcidBurn ~= false then
        targetBuff = D8Weather.Buffs.AcidBurn
        walkMult = 1.0 - (0.12 * severity)
        staminaMult = 1.0 - (0.25 * severity)
        acidDmg = (scfg.AcidTickDamage or 2.0) * severity
    elseif precip == 'blizzard' and scfg.EnableBlizzardFrost ~= false then
        targetBuff = D8Weather.Buffs.BlizzardFrost
        walkMult = 1.0 - (0.22 * severity)
        staminaMult = 1.0 - (0.35 * severity)
    elseif (precip == 'storm' or precip == 'hail') and scfg.EnableStormChill ~= false then
        targetBuff = D8Weather.Buffs.StormChill
        walkMult = 1.0 - (0.10 * severity)
        staminaMult = 1.0 - (0.20 * severity)
    elseif (precip == 'sandstorm' or (biome == 'desert' and (w.temp or 70) >= 98.0)) and scfg.EnableHeatStroke ~= false then
        targetBuff = D8Weather.Buffs.HeatStroke
        walkMult = 1.0 - (0.08 * severity)
        staminaMult = 1.0 - (0.30 * severity)
    end

    for _, buff in pairs(D8Weather.Buffs) do
        if buff ~= targetBuff and HasPlayerBuff(source, buff) then
            RemovePlayerBuff(source, buff)
        end
    end

    if targetBuff and severity > 0.05 then
        AddPlayerBuff(source, targetBuff, 12)
        SetPlayerStatModifier(source, STAT_ID_WALK, 'walk', D8Weather.Clamp(walkMult, 0.5, 1.0), 12)
        SetPlayerStatModifier(source, STAT_ID_STAMINA, 'stamina', D8Weather.Clamp(staminaMult, 0.4, 1.0), 12)
        if acidDmg >= 0.25 then
            DamagePlayer(source, acidDmg, 'Acid')
        end
    else
        clearPlayerWeatherEffects(source)
    end
end

function WeatherInitSurvival()
    if Config.Survival and Config.Survival.Enabled == false then
        WeatherLog('Survival exposure debuffs disabled via Config.Survival.Enabled = false.')
        return
    end

    CreateThread(function()
        while true do
            local interval = (Config.Survival and Config.Survival.CheckIntervalMs) or 4000
            Wait(math.max(1500, interval))
            if WeatherState.ready then
                for _, src in ipairs(GetPlayers() or {}) do
                    evaluatePlayerSurvival(src)
                end
            end
        end
    end)
end
