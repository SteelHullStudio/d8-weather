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
        StepDistance = num('StepDistance', 12, 3, 40),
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

--- How far apart two steps are at this speed (m/s): the same as the footprints of Day8Core, so each print has its sound.
function D8Weather.StepLength(speed)
    return math.max(0.42, math.min(1.35, 0.40 + 0.135 * (speed or 0)))
end

--- How loud a step is: a walk is half of a run, a slow sneak hardly to be heard, and thick snow swallows a little.
--- STEP_SOFT keeps the crunch under the game's own steps; it is here and not in the config, so servers with a StepVolume
--- of their own get the softer steps too.
local STEP_SOFT = 0.5
function D8Weather.StepLoudness(speed, amount)
    local s = math.max(0, math.min(1, ((speed or 0) - 0.8) / 5))
    return STEP_SOFT * (0.35 + 0.65 * s) * (1 - 0.2 * math.max(0, math.min(1, amount or 0)))
end

--- The next recording out of n: never one of the last three (state remembers them), so no two steps in a row sound alike.
function D8Weather.NextStep(state, n, random)
    random = random or math.random
    if n <= 1 then return 1 end
    local keep = math.min(3, n - 1)
    local i
    repeat
        i = random(1, n)
        local again = false
        for k = 1, keep do if state[k] == i then again = true end end
    until not again
    for k = keep, 2, -1 do state[k] = state[k - 1] end
    state[1] = i
    return i
end

--- Warmth settings with every field filled in (Config.Warmth may be missing in an old config.lua).
--- Blocks: name = radius, always warm (burning barrels, torches, embers). Workstations: name = radius, warm only while
--- they burn (campfire, forge); any other burning workstation gets WorkstationRadius. ExtraBlocks are added to Blocks.
function D8Weather.WarmthSettings(cfg)
    cfg = type(cfg) == 'table' and cfg or {}
    local function radii(src, into)
        for name, r in pairs(src) do
            if type(name) == 'string' and tonumber(r) then into[name] = math.max(0.5, math.min(20, tonumber(r))) end
        end
        return into
    end
    local blocks = radii(type(cfg.Blocks) == 'table' and cfg.Blocks or {
        burningBarrel = 3.0, burningBarrelPlayer = 3.0, cntWoodBurningStove = 2.0,
        wallTorchLight = 1.2, wallTorchLightPlayer = 1.2, torchWallHolder = 1.2,
        emberPileFireplaceLogsLightPOI = 2.0, emberPileLightPOI1 = 2.0, emberPileLightPOI2 = 2.0,
    }, {})
    radii(type(cfg.ExtraBlocks) == 'table' and cfg.ExtraBlocks or {}, blocks)
    local stations = radii(type(cfg.Workstations) == 'table' and cfg.Workstations or { campfire = 3.0, forge = 3.5 }, {})
    return {
        Enabled = cfg.Enabled ~= false,
        Reach = math.max(10, math.min(200, tonumber(cfg.Reach) or 80)),
        Strength = math.max(0, math.min(1, tonumber(cfg.Strength) or 1)),
        Max = math.max(1, math.min(128, math.floor(tonumber(cfg.Max) or 64))),
        Every = math.max(1, math.min(60, tonumber(cfg.EverySeconds) or 5)),
        WorkstationRadius = math.max(0.5, math.min(20, tonumber(cfg.WorkstationRadius) or 2.0)),
        Blocks = blocks,
        Workstations = stations,
    }
end

--- The names to look for with GetBlocksNamed: the always-warm blocks, plus the workstations when this Day8 cannot say
--- which of them burn (no GetBurningBlocks).
function D8Weather.WarmNames(set, canTellBurning)
    local names = {}
    for name in pairs(set.Blocks) do names[#names + 1] = name end
    if not canTellBurning then for name in pairs(set.Workstations) do names[#names + 1] = name end end
    table.sort(names)
    return names
end

--- The warm places for SetSnowWarmSpots from the always-warm blocks (GetBlocksNamed) and the burning workstations
--- (GetBurningBlocks), nearest first, at most set.Max: the middle of each block, its radius.
function D8Weather.WarmSpots(blocks, burning, set)
    local all = {}
    for _, b in ipairs(blocks or {}) do
        local r = set.Blocks[b.name] or set.Workstations[b.name]
        if r then all[#all + 1] = { b = b, r = r } end
    end
    for _, b in ipairs(burning or {}) do
        all[#all + 1] = { b = b, r = set.Workstations[b.name] or set.WorkstationRadius }
    end
    table.sort(all, function(p, q) return (p.b.distance or 0) < (q.b.distance or 0) end)
    local spots = {}
    for i = 1, math.min(#all, set.Max) do
        local b, r = all[i].b, all[i].r
        spots[i] = { x = b.x + 0.5, y = b.y + 0.3, z = b.z + 0.5, radius = r, strength = set.Strength }
    end
    return spots
end

--- A short text that changes only when the spots change, so they are sent again only then.
function D8Weather.WarmKey(spots)
    local parts = {}
    for i, s in ipairs(spots) do parts[i] = string.format('%.1f,%.1f,%.1f,%.1f', s.x, s.y, s.z, s.radius) end
    return table.concat(parts, ';')
end
