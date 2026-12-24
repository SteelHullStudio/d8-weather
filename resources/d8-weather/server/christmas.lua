-- A white Christmas, snow on the ground set by another resource, and northern lights on request. Another resource
-- (d8-christmas) calls these exports; d8-weather keeps the sky, so two resources never fight over it. When the resource
-- that asked stops, everything goes back as it was by itself.

local RES_NAME = GetCurrentResourceName()

WeatherChristmas = {
    snow = nil,     -- { owner, biomes = { name = phase }, heavy, startedAt } while snowfall comes in waves
    cover = nil,    -- { owner, amount, melt } snow on the ground for everybody, from SetSnowCover
    aurora = nil,   -- { owner, preset, strength } northern lights in every biome
}

local function ownerOf(opts)
    local o = type(opts) == 'table' and opts.owner or nil
    return type(o) == 'string' and o ~= '' and o or 'd8-christmas'
end

local function biomeSet(list)
    local out, i = {}, 0
    local src = (type(list) == 'table' and #list > 0) and list or D8Weather.Biomes
    for _, b in ipairs(src) do
        local norm = D8Weather.NormalizeBiome(b)
        if norm and not out[norm] then i = i + 1 out[norm] = i * 1.7 end
    end
    return out
end

-- Puts a biome back the way d8-weather had it: its preset again, or the natural weather with its colour map.
local function restoreBiome(b)
    ClearBiomeWeather(b)
    local preset = WeatherState.biomePresets[b]
    if preset then
        WeatherApplyPreset(b, preset)
    else
        local spec = (Config.Atmosphere and Config.Atmosphere.BiomeSpectrum or {})[b]
        if type(spec) == 'string' and spec ~= '' then SetBiomeWeather(b, { spectrum = spec }) end
    end
end

local function snowTick()
    local s = WeatherChristmas.snow
    if not s then return end
    local t = (GetGameTimer() - s.startedAt) / 1000
    s.sent = s.sent or {}
    for b, phase in pairs(s.biomes) do
        local snow = D8Weather.SnowWave(s.heavy, phase, t)
        -- Only a real change goes out: every write reaches every player. No rain while it snows, clouds that fit the
        -- snow, and a winter temperature (Config.SnowCover.ChristmasTempF; nil leaves the biome's own), so what the
        -- player sees and feels fits the snow.
        if not s.sent[b] or math.abs(s.sent[b] - snow) >= 0.04 then
            s.sent[b] = snow
            SetBiomeWeather(b, D8Weather.ToGame({ snow = snow, rain = 0, cloud = 0.45 + 0.5 * snow, temp = s.temp }))
        end
    end
end

--- WhiteChristmas(true, { biomes = nil (all), heavy = 0.6, amount = 1, melt = 120, temp = °F, owner = 'd8-christmas' }):
--- snowfall in waves in those biomes and snow on the ground everywhere. WhiteChristmas(false): all back as it was.
--- Safe to call twice.
function WeatherWhiteChristmas(on, opts)
    opts = type(opts) == 'table' and opts or {}
    local melt = math.max(0, math.min(3600, tonumber(opts.melt) or 120))
    local old = WeatherChristmas.snow
    if on then
        local biomes = biomeSet(opts.biomes)
        if old then for b in pairs(old.biomes) do if not biomes[b] then restoreBiome(b) end end end
        WeatherChristmas.snow = {
            owner = ownerOf(opts), biomes = biomes,
            heavy = math.max(0, math.min(1, tonumber(opts.heavy) or 0.6)),
            temp = D8Weather.ChristmasTemp(Config.SnowCover, opts.temp),
            startedAt = old and old.startedAt or GetGameTimer(),
        }
        if old and old.heavy == WeatherChristmas.snow.heavy and old.temp == WeatherChristmas.snow.temp then WeatherChristmas.snow.sent = old.sent end
        WeatherState.whiteChristmas = { on = true, amount = math.max(0, math.min(1, tonumber(opts.amount) or 1)), melt = melt }
        snowTick()
    else
        WeatherChristmas.snow = nil
        if old then for b in pairs(old.biomes) do restoreBiome(b) end end
        if WeatherState.whiteChristmas and WeatherState.whiteChristmas.on then
            WeatherState.whiteChristmas = { on = false, melt = melt }
        end
    end
    WeatherRefreshGlobalAtmosphere()
    WeatherBroadcastState()
    return true
end

--- SetSnowCover(amount, { melt = 30, owner = 'd8-christmas' }): at least this much snow on the ground for everybody
--- (0..1, true = 1); 0, false or nil takes it away again.
function WeatherSetSnowCover(amount, opts)
    if amount == true then amount = 1 end
    amount = math.max(0, math.min(1, tonumber(amount) or 0))
    local melt = math.max(0, math.min(3600, tonumber(type(opts) == 'table' and opts.melt or opts) or 30))
    if amount > 0 then
        WeatherChristmas.cover = { owner = ownerOf(opts), amount = amount, melt = melt }
    else
        WeatherChristmas.cover = WeatherChristmas.cover and { owner = WeatherChristmas.cover.owner, amount = 0, melt = melt } or nil
    end
    WeatherBroadcastState()
    return true
end

--- Aurora(true, { preset = nil, strength = 1, owner = 'd8-christmas' }): northern lights in every biome until Aurora(false).
--- They show where the night is dark; by day nothing changes.
function WeatherAurora(on, opts)
    opts = type(opts) == 'table' and opts or {}
    if on then
        WeatherChristmas.aurora = { owner = ownerOf(opts), preset = type(opts.preset) == 'string' and opts.preset or nil,
            strength = math.max(0, math.min(2, tonumber(opts.strength) or 1)) }
        local presets = rawget(_G, 'SetAuroraPreset')
        if WeatherChristmas.aurora.preset and presets then pcall(presets, WeatherChristmas.aurora.preset, WeatherChristmas.aurora.strength) end
    else
        if WeatherChristmas.aurora and WeatherChristmas.aurora.preset then
            local clear = rawget(_G, 'ClearAurora')
            if clear then pcall(clear) end
        end
        WeatherChristmas.aurora = nil
    end
    WeatherRefreshPhenomena()
    return true
end

--- What a white Christmas, a set snow cover and the northern lights are doing now.
function WeatherChristmasState()
    local s, c, a = WeatherChristmas.snow, WeatherChristmas.cover, WeatherChristmas.aurora
    local biomes = nil
    if s then biomes = {} for b in pairs(s.biomes) do biomes[#biomes + 1] = b end table.sort(biomes) end
    return {
        whiteChristmas = s ~= nil, biomes = biomes, heavy = s and s.heavy or nil,
        cover = c and c.amount or 0, aurora = a ~= nil,
        owner = (s and s.owner) or (c and c.amount > 0 and c.owner) or (a and a.owner) or nil,
    }
end

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName == RES_NAME then return end
    local s, c, a = WeatherChristmas.snow, WeatherChristmas.cover, WeatherChristmas.aurora
    if s and s.owner == resourceName then WeatherWhiteChristmas(false) WeatherLog('White Christmas ended: ' .. resourceName .. ' stopped.') end
    if c and c.owner == resourceName and c.amount > 0 then WeatherSetSnowCover(0, { melt = 60 }) end
    if a and a.owner == resourceName then WeatherAurora(false) end
end)

function WeatherInitChristmas()
    CreateThread(function()
        while true do
            Wait(20000)
            if WeatherState.ready and WeatherChristmas.snow then snowTick() end
        end
    end)
end
