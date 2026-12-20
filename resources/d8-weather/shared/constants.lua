-- Shared constants, presets, item/block identifiers and math helpers for d8-weather.

D8Weather = D8Weather or {}

-- d8-weather thinks in cloud and fog cover 0..1 and wind in m/s; Day8Core (and the game) take cloud and wind as 0..100
-- (rain, snow and fog are 0..1 on both sides). Everything written to or read from the game goes through these two.
local WIND_TO_GAME = 3.6   -- m/s -> the game's 0..100 wind scale (km/h-like)
function D8Weather.ToGame(w)
    if type(w) ~= 'table' then return w end
    local o = {}
    for k, v in pairs(w) do o[k] = v end
    if type(o.cloud) == 'number' then o.cloud = math.max(0, math.min(100, o.cloud * 100)) end
    if type(o.wind) == 'number' then o.wind = math.max(0, math.min(100, o.wind * WIND_TO_GAME)) end
    return o
end
function D8Weather.FromGame(w)
    if type(w) ~= 'table' then return w end
    local o = {}
    for k, v in pairs(w) do o[k] = v end
    if type(o.cloud) == 'number' then o.cloud = o.cloud / 100 end
    if type(o.wind) == 'number' then o.wind = o.wind / WIND_TO_GAME end
    return o
end
-- GetBiomeWeather in d8-weather's own units
function D8Weather.ReadBiome(biome)
    local get = rawget(_G, 'GetBiomeWeather')
    if not get then return nil end
    return D8Weather.FromGame(get(biome))
end

D8Weather.Biomes = {
    'pine_forest',
    'desert',
    'snow',
    'burnt_forest',
    'wasteland',
}

D8Weather.BiomeLabels = {
    pine_forest = 'Pine Forest',
    desert = 'Desert',
    snow = 'Snow',
    burnt_forest = 'Burnt Forest',
    wasteland = 'Wasteland',
}

D8Weather.BiomeSet = {}
for _, b in ipairs(D8Weather.Biomes) do
    D8Weather.BiomeSet[b] = true
end

D8Weather.Items = {
    TurbineBlades = 'd8weatherTurbineBlades',
    TurbineMast = 'd8weatherTurbineMast',
}

D8Weather.Blocks = {
    TurbineMakeshift = 'd8weatherWindTurbineMakeshift',
    TurbineStandard = 'd8weatherWindTurbineStandard',
    TurbineLarge = 'd8weatherWindTurbineLarge',
}

D8Weather.Mods = {
    LinerT1 = 'd8weatherInsulatedLinerT1',
    LinerT2 = 'd8weatherInsulatedLinerT2',
    LinerT3 = 'd8weatherInsulatedLinerT3',
}

D8Weather.Buffs = {
    StormChill = 'd8weatherStormChill',
    BlizzardFrost = 'd8weatherBlizzardFrost',
    AcidBurn = 'd8weatherAcidBurn',
    HeatStroke = 'd8weatherHeatStroke',
}

-- Weather presets for /weather <biome|all> <preset> and server API.
-- Fields map directly to Day8Core SetBiomeWeather + atmosphere/precipitation overlays.
D8Weather.Presets = {
    clear = {
        label = 'Clear',
        weather = { rain = 0.0, snow = 0.0, cloud = 0.12, fog = 0.03, wind = 4.0, temp = 68.0 },
        atmosphere = { fogDensity = 0.04, fogHeight = 120.0, viewDistance = 750.0, cloudCoverage = 0.15 },
        precip = 'none',
        phenomenon = nil,
    },
    rain = {
        label = 'Rain',
        weather = { rain = 0.72, snow = 0.0, cloud = 0.82, fog = 0.28, wind = 9.5, temp = 56.0 },
        atmosphere = { fogDensity = 0.24, fogHeight = 85.0, viewDistance = 380.0, cloudCoverage = 0.85 },
        precip = 'rain',
        phenomenon = nil,
    },
    storm = {
        label = 'Thunderstorm',
        weather = { rain = 1.0, snow = 0.0, cloud = 1.0, fog = 0.45, wind = 18.5, temp = 50.0 },
        atmosphere = { fogDensity = 0.42, fogHeight = 70.0, viewDistance = 240.0, cloudCoverage = 1.0, sunGlow = 0.45 },
        precip = 'storm',
        phenomenon = nil,
    },
    snow = {
        label = 'Snowfall',
        weather = { rain = 0.0, snow = 0.65, cloud = 0.78, fog = 0.30, wind = 8.0, temp = 28.0 },
        atmosphere = { fogDensity = 0.26, fogHeight = 90.0, viewDistance = 340.0, cloudCoverage = 0.80 },
        precip = 'snow',
        phenomenon = nil,
    },
    blizzard = {
        label = 'Blizzard',
        weather = { rain = 0.0, snow = 1.0, cloud = 1.0, fog = 0.75, wind = 22.0, temp = 12.0 },
        atmosphere = { fogDensity = 0.68, fogHeight = 60.0, viewDistance = 120.0, cloudCoverage = 1.0, sunGlow = 0.35 },
        precip = 'blizzard',
        phenomenon = nil,
    },
    fog = {
        label = 'Dense Fog',
        weather = { rain = 0.0, snow = 0.0, cloud = 0.65, fog = 0.38, wind = 3.5, temp = 54.0 },
        atmosphere = {
            fogDensity = 0.34,
            fogHeight = 140.0,
            fogColor = { r = 0.50, g = 0.55, b = 0.60, a = 1.0 },
            viewDistance = 260.0,
            cloudCoverage = 0.65,
        },
        precip = 'none',
        phenomenon = nil,
    },
    sandstorm = {
        label = 'Sandstorm',
        weather = { rain = 0.0, snow = 0.0, cloud = 0.60, fog = 0.78, wind = 21.0, temp = 104.0, spectrum = 'Desert' },
        atmosphere = {
            fogDensity = 0.72,
            fogHeight = 58.0,
            fogColor = { r = 0.76, g = 0.56, b = 0.32, a = 1.0 },
            viewDistance = 115.0,
            cloudCoverage = 0.65,
        },
        precip = 'sandstorm',
        phenomenon = 'mirage',
    },
    acid = {
        label = 'Acid Rain',
        weather = { rain = 0.88, snow = 0.0, cloud = 0.95, fog = 0.55, wind = 12.0, temp = 62.0, spectrum = 'Wasteland' },
        atmosphere = {
            fogDensity = 0.52,
            fogHeight = 65.0,
            fogColor = { r = 0.34, g = 0.48, b = 0.24, a = 1.0 },
            viewDistance = 190.0,
            cloudCoverage = 0.95,
        },
        precip = 'acid',
        phenomenon = nil,
    },
    hail = {
        label = 'Hailstorm',
        weather = { rain = 0.80, snow = 0.25, cloud = 0.96, fog = 0.38, wind = 16.0, temp = 36.0 },
        atmosphere = { fogDensity = 0.35, fogHeight = 75.0, viewDistance = 260.0, cloudCoverage = 0.95 },
        precip = 'hail',
        phenomenon = nil,
    },
    ashfall = {
        label = 'Ashfall',
        weather = { rain = 0.0, snow = 0.0, cloud = 0.85, fog = 0.62, wind = 11.0, temp = 78.0, spectrum = 'BurntForest' },
        atmosphere = {
            fogDensity = 0.58,
            fogHeight = 72.0,
            fogColor = { r = 0.32, g = 0.28, b = 0.26, a = 1.0 },
            viewDistance = 165.0,
            cloudCoverage = 0.88,
        },
        precip = 'ashfall',
        phenomenon = nil,
    },
    aurora = {
        label = 'Aurora Borealis',
        weather = { rain = 0.0, snow = 0.0, cloud = 0.05, fog = 0.02, wind = 3.5, temp = 24.0 },
        atmosphere = { fogDensity = 0.02, fogHeight = 140.0, viewDistance = 750.0, moonGlow = 1.45, cloudCoverage = 0.05 },
        precip = 'none',
        phenomenon = 'aurora',
    },
    rainbow = {
        label = 'Rainbow',
        weather = { rain = 0.08, snow = 0.0, cloud = 0.32, fog = 0.10, wind = 5.0, temp = 66.0 },
        atmosphere = { fogDensity = 0.10, fogHeight = 110.0, viewDistance = 680.0, sunGlow = 1.35, cloudCoverage = 0.32 },
        precip = 'none',
        phenomenon = 'rainbow',
    },
}

D8Weather.EventKinds = {
    tornado = true,
    earthquake = true,
    horde_fog = true,
    lightning = true,
}

function D8Weather.Clamp(v, lo, hi)
    if v < lo then return lo end
    if v > hi then return hi end
    return v
end

function D8Weather.Round(v, decimals)
    local mult = 10 ^ (decimals or 0)
    return math.floor(v * mult + 0.5) / mult
end

function D8Weather.Dist2(x1, z1, x2, z2)
    local dx = x1 - x2
    local dz = z1 - z2
    return math.sqrt(dx * dx + dz * dz)
end

function D8Weather.Dist3(x1, y1, z1, x2, y2, z2)
    local dx = x1 - x2
    local dy = y1 - y2
    local dz = z1 - z2
    return math.sqrt(dx * dx + dy * dy + dz * dz)
end

function D8Weather.PosKey(x, y, z)
    return string.format('%d,%d,%d', math.floor(x + 0.5), math.floor(y + 0.5), math.floor(z + 0.5))
end

function D8Weather.NormalizeBiome(biome)
    if type(biome) ~= 'string' then return nil end
    local b = biome:lower():gsub('%s+', '_')
    if b == 'forest' or b == 'pineforest' then return 'pine_forest' end
    if b == 'burnt' or b == 'burntforest' then return 'burnt_forest' end
    if D8Weather.BiomeSet[b] then return b end
    return nil
end

function D8Weather.CompassDir(deg)
    local dirs = { 'N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW' }
    local idx = math.floor(((deg % 360) + 22.5) / 45) % 8 + 1
    return dirs[idx]
end
