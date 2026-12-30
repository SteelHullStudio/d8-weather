-- Snow on the ground (Config.SnowCover): how much lies where the player is, worked out on the player's own game from
-- the weather it already reads. Pure functions; client/snowcover.lua calls them and Day8Core's SetSnowCover draws it.

D8Weather = D8Weather or {}

local DEFAULTS = {
    Enabled = true,
    Mode = 'weather',
    AlwaysInSnowBiome = true,
    SnowBiomeAmount = 0.85,
    WinterAmount = 1.0,
    GrowMinutes = 10,
    MeltMinutes = 25,
    MeltAboveF = 32,
    Sparkle = 1.0,
    Footprints = true,
    FootprintMinutes = 0,
    FootprintMax = 3000,
    Flakes = true,
    FlakeSize = 1.0,
}
D8Weather.SnowCoverDefaults = DEFAULTS

local MODES = { weather = true, winter = true, off = true }

--- The settings with every field filled in and in range (what the server sends its players).
function D8Weather.SnowCoverSettings(cfg)
    cfg = type(cfg) == 'table' and cfg or {}
    local o = {}
    for k, v in pairs(DEFAULTS) do
        local c = cfg[k]
        if type(c) == type(v) then o[k] = c else o[k] = v end
    end
    if not MODES[o.Mode] then o.Mode = DEFAULTS.Mode end
    local function clamp(k, lo, hi) o[k] = math.max(lo, math.min(hi, o[k])) end
    clamp('SnowBiomeAmount', 0, 1); clamp('WinterAmount', 0, 1)
    clamp('GrowMinutes', 0.5, 600); clamp('MeltMinutes', 0.5, 6000)
    clamp('MeltAboveF', -40, 120); clamp('Sparkle', 0, 2); clamp('FlakeSize', 0.3, 3)
    clamp('FootprintMinutes', 0, 1440); clamp('FootprintMax', 100, 8000)
    return o
end

--- The least snow there is here whatever the weather does: a fixed winter, the snow biome, a white Christmas.
function D8Weather.SnowCoverFloor(set, biome, christmas, forced)
    if not set.Enabled or set.Mode == 'off' then return 0 end
    local f = 0
    if set.Mode == 'winter' then f = set.WinterAmount end
    if set.AlwaysInSnowBiome and biome == 'snow' then f = math.max(f, set.SnowBiomeAmount) end
    if type(christmas) == 'table' and christmas.on then f = math.max(f, tonumber(christmas.amount) or 1) end
    if type(forced) == 'table' then f = math.max(f, tonumber(forced.amount) or 0) end
    return math.max(0, math.min(1, f))
end

--- One step of the snow that falls and melts. state = { fallen = 0..1 }; w = { snow = 0..1, temp = °F }; dt in seconds.
--- Snowfall adds to it (full snowfall makes it white in GrowMinutes, light snowfall takes longer); warmer than
--- MeltAboveF and not snowing takes it away (in MeltMinutes, faster the warmer it is). Returns what shows: never less
--- than the floor.
function D8Weather.SnowCoverStep(state, set, w, dt, floor)
    state.fallen = state.fallen or 0
    if not set.Enabled or set.Mode == 'off' then state.fallen = 0 return 0 end
    local snow = math.max(0, math.min(1, (w and w.snow) or 0))
    local temp = (w and w.temp) or 68
    dt = math.max(0, math.min(dt or 0, 60))
    if snow > 0.05 then
        state.fallen = math.min(1, state.fallen + dt * snow / (set.GrowMinutes * 60))
    elseif temp > set.MeltAboveF then
        local warm = math.max(0.5, math.min(3, 0.5 + (temp - set.MeltAboveF) / 20))
        state.fallen = math.max(0, state.fallen - dt * warm / (set.MeltMinutes * 60))
    end
    return math.max(state.fallen, floor or 0)
end

--- Where to start when the player comes in: what the weather here already looks like (it snowed before they came).
function D8Weather.SnowCoverStart(set, w)
    if not set.Enabled or set.Mode == 'off' then return 0 end
    local snow, temp = (w and w.snow) or 0, (w and w.temp) or 68
    if snow > 0.05 then return math.min(1, 0.35 + snow * 0.5) end
    if temp <= set.MeltAboveF then return 0.25 end
    return 0
end
