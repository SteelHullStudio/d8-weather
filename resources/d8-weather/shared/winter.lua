-- Winter helpers: snowfall that comes in waves for a white Christmas, and when a foot takes a step. Pure functions;
-- server/christmas.lua and client/winter.lua use them.

D8Weather = D8Weather or {}

--- How hard it snows at t seconds in a biome during a white Christmas: waves of a few minutes, with lulls in which a
--- few flakes still fall. heavy 0..1 is the strongest it gets; phase gives every biome its own rhythm.
function D8Weather.SnowWave(heavy, phase, t)
    heavy = math.max(0, math.min(1, tonumber(heavy) or 0.6))
    local tau = 2 * math.pi
    local w = 0.55 + 0.30 * math.sin(tau * t / 420 + phase) + 0.20 * math.sin(tau * t / 170 + phase * 2.1)
    return heavy * math.max(0.12, math.min(1, w))
end

--- The temperature (°F) of every biome during a white Christmas: opts.temp, else Config.SnowCover.ChristmasTempF
--- (default 28 °F, -2 °C); false in either keeps each biome's own temperature.
function D8Weather.ChristmasTemp(cfg, asked)
    if asked == false then return nil end
    if tonumber(asked) then return math.max(-40, math.min(60, tonumber(asked))) end
    local v = nil
    if type(cfg) == 'table' then v = cfg.ChristmasTempF end
    if v == false then return nil end
    return math.max(-40, math.min(60, tonumber(v) or 28))
end

--- Winter settings with every field filled in (Config.Winter may be missing in an old config.lua).
function D8Weather.WinterSettings(cfg)
    cfg = type(cfg) == 'table' and cfg or {}
    local function num(k, d, lo, hi)
        local v = tonumber(cfg[k]) or d
        return math.max(lo, math.min(hi, v))
    end
    return {
        Breath = cfg.Breath ~= false,
        BreathBelowF = num('BreathBelowF', 40, -60, 120),
        SnowSteps = cfg.SnowSteps ~= false,
        StepVolume = num('StepVolume', 0.55, 0, 1),
        StepsAbove = num('StepsAbove', 0.3, 0, 1),
    }
end

--- One look at a walker (a table that remembers where it was): true when it has gone a step further on the ground.
--- A jump or a teleport (more than 3 m) starts again from there; going up or down more than half a metre is no step.
function D8Weather.StepDue(walker, x, y, z, stepLength)
    stepLength = stepLength or 0.75
    if not walker.x then walker.x, walker.y, walker.z = x, y, z return false end
    local dx, dy, dz = x - walker.x, y - walker.y, z - walker.z
    local d = math.sqrt(dx * dx + dz * dz)
    if d > 3 or math.abs(dy) > 0.5 then walker.x, walker.y, walker.z = x, y, z return false end
    if d < stepLength then return false end
    walker.x, walker.y, walker.z = x, y, z
    return true
end

--- Warmth settings with every field filled in (Config.Warmth may be missing in an old config.lua).
function D8Weather.WarmthSettings(cfg)
    cfg = type(cfg) == 'table' and cfg or {}
    local blocks = {}
    local src = type(cfg.Blocks) == 'table' and cfg.Blocks or {
        campfire = 3.0, burningBarrel = 3.0, burningBarrelPlayer = 3.0, forge = 3.5, cntWoodBurningStove = 2.0,
        wallTorchLight = 1.5, wallTorchLightPlayer = 1.5, torchWallHolder = 1.5,
        emberPileFireplaceLogsLightPOI = 2.0, emberPileLightPOI1 = 2.0, emberPileLightPOI2 = 2.0,
    }
    for name, r in pairs(src) do
        if type(name) == 'string' and tonumber(r) then blocks[name] = math.max(0.5, math.min(20, tonumber(r))) end
    end
    return {
        Enabled = cfg.Enabled ~= false,
        Reach = math.max(10, math.min(200, tonumber(cfg.Reach) or 80)),
        Strength = math.max(0, math.min(1, tonumber(cfg.Strength) or 1)),
        Max = math.max(1, math.min(128, math.floor(tonumber(cfg.Max) or 64))),
        Blocks = blocks,
    }
end

--- The warm places for SetSnowWarmSpots from GetBlocksNamed's list (nearest first): the middle of each block, its radius.
function D8Weather.WarmSpots(list, set)
    local spots = {}
    for i = 1, math.min(#list, set.Max) do
        local b = list[i]
        local r = set.Blocks[b.name]
        if r then spots[#spots + 1] = { x = b.x + 0.5, y = b.y + 0.3, z = b.z + 0.5, radius = r, strength = set.Strength } end
    end
    return spots
end

--- A short text that changes only when the spots change, so they are sent again only then.
function D8Weather.WarmKey(spots)
    local parts = {}
    for i, s in ipairs(spots) do parts[i] = string.format('%.1f,%.1f,%.1f,%.1f', s.x, s.y, s.z, s.radius) end
    return table.concat(parts, ';')
end
