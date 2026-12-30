-- Snow on the ground and big slow flakes in this player's game (Config.SnowCover, drawn by Day8Core's SetSnowCover and
-- SetSnowfall). The main loop hands over each look at the weather; nothing is sent or asked for.
-- On a Day8 without these natives nothing happens.

ClientSnow = { state = { fallen = 0 }, set = nil, christmas = nil, shown = nil, lastAt = nil, started = false, flakes = nil }

local setCover = rawget(_G, 'SetSnowCover')
local setFall = rawget(_G, 'SetSnowfall')

--- The server's settings and white Christmas, from the weather snapshot.
function ClientSnow.Settings(snap)
    if type(snap) ~= 'table' then return end
    ClientSnow.set = D8Weather.SnowCoverSettings(snap.snowCover)
    ClientSnow.christmas = snap.whiteChristmas
    ClientSnow.forced = snap.snowFloor
    ClientSnow.dirty = true
end

local function send(amount, melt, set)
    if not setCover then return end
    local opts = { melt = melt, sparkle = set.Sparkle, footprints = set.Footprints }
    -- Only a Day8Core that knows real prints has AddSnowPrint; an older one refuses options it does not know.
    if rawget(_G, 'AddSnowPrint') then
        opts.footprintSeconds = set.FootprintMinutes * 60
        opts.footprintMax = set.FootprintMax
    end
    pcall(setCover, amount, opts)
end

--- One look at the weather where the player is (biome name, the biome's weather in d8-weather's units, the wind there).
function ClientSnow.Update(biome, w, wind, nowMs)
    local set = ClientSnow.set
    if not set or not biome then return end
    local floor = D8Weather.SnowCoverFloor(set, biome, ClientSnow.christmas, ClientSnow.forced)
    if not ClientSnow.started then
        ClientSnow.started = true
        ClientSnow.state.fallen = D8Weather.SnowCoverStart(set, w)
        ClientSnow.lastAt = nowMs
    end
    local dt = ((nowMs or 0) - (ClientSnow.lastAt or nowMs or 0)) / 1000
    ClientSnow.lastAt = nowMs
    local show = D8Weather.SnowCoverStep(ClientSnow.state, set, w, dt, floor)
    local last = ClientSnow.shown
    if last == nil or ClientSnow.dirty or math.abs(show - last) >= 0.02 or (show == 0) ~= (last == 0) then
        -- Small steps glide over the next few seconds; a big drop (out of the snow biome, a white Christmas ended)
        -- melts in a minute, a big rise (a fixed winter switched on) comes in half a minute.
        local melt = 6
        if last and show < last - 0.1 then melt = 60 elseif last and show > last + 0.1 then melt = 30 end
        if ClientSnow.dirty and ClientSnow.christmas and ClientSnow.christmas.melt then melt = tonumber(ClientSnow.christmas.melt) or melt end
        if ClientSnow.dirty and ClientSnow.forced and ClientSnow.forced.melt then melt = tonumber(ClientSnow.forced.melt) or melt end
        ClientSnow.dirty = false
        ClientSnow.shown = show
        send(show, melt, set)
    end

    -- Flakes: big and slow in snowfall, many and fast sideways in a blizzard.
    if setFall then
        local snow = set.Enabled and set.Mode ~= 'off' and set.Flakes and ((w and w.snow) or 0) or 0
        local speed = (wind and wind.speed) or 0
        local key = string.format('%.2f %.0f %.0f', snow, speed, (wind and wind.dir) or 0)
        if key ~= ClientSnow.flakes then
            ClientSnow.flakes = key
            pcall(setFall, snow, { size = set.FlakeSize, wind = speed, windDir = (wind and wind.dir) or 0, blend = 8 })
        end
    end
end
