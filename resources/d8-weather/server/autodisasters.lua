-- Disasters that come by themselves (Config.Events.<Kind>.AutoSpawn, off by default).
-- Once every game hour each kind with AutoSpawn gets its chance (ChancePerDay spread over 24 hours). Never in the
-- first days of a world, never during a blood moon, never with nobody online, never sooner than AutoEventCooldownSec
-- after the last one. With WarnSeconds above 0 every player gets a warning first, and the disaster starts after it.

D8WeatherAuto = {}

D8WeatherAuto.Kinds = {
    { kind = 'tornado', cfg = 'Tornado', label = 'Tornado' },
    { kind = 'earthquake', cfg = 'Earthquake', label = 'Earthquake' },
    { kind = 'horde_fog', cfg = 'HordeFog', label = 'Horde fog' },
}

-- The chance in one game hour for a chance per game day: 1 - (1 - p) ^ (1 / 24).
function D8WeatherAuto.HourChance(perDay)
    local p = tonumber(perDay) or 0
    if p <= 0 then return 0 end
    if p >= 1 then return 1 end
    return 1 - (1 - p) ^ (1 / 24)
end

-- Picks the disaster for this game hour, or nil and why not. Pure: everything comes in ctx, the dice in rnd()
-- (a function giving 0 <= x < 1), so tests can hand in their own.
-- ctx = { events = Config.Events, day, players, bloodMoon, now (s), lastAutoAt (s or nil), active, pending }
function D8WeatherAuto.Choose(ctx, rnd)
    local ecfg = ctx.events or {}
    if ctx.pending then return nil, 'warning running' end
    if (ctx.players or 0) <= 0 then return nil, 'nobody online' end
    if ctx.bloodMoon then return nil, 'blood moon' end
    if (ctx.day or 1) <= (ecfg.AutoFirstDays or 3) then return nil, 'first days' end
    if (ctx.active or 0) >= (ecfg.MaxConcurrentEvents or 2) then return nil, 'too many running' end
    if ctx.lastAutoAt and (ctx.now or 0) - ctx.lastAutoAt < (ecfg.AutoEventCooldownSec or 900) then
        return nil, 'quiet time'
    end
    for _, k in ipairs(D8WeatherAuto.Kinds) do
        local c = ecfg[k.cfg] or {}
        if c.Enabled ~= false and c.AutoSpawn == true then
            if rnd() < D8WeatherAuto.HourChance(c.ChancePerDay) then
                return k.kind
            end
        end
    end
    return nil, 'no roll hit'
end

local function label(kind)
    for _, k in ipairs(D8WeatherAuto.Kinds) do
        if k.kind == kind then return k.label end
    end
    return kind
end

local function context(state)
    local day = GetWorldTime()
    local blood = rawget(_G, 'IsBloodMoon') and IsBloodMoon() or false
    local active = 0
    for _ in pairs(WeatherState.activeEvents) do active = active + 1 end
    return {
        events = Config.Events,
        day = tonumber(day) or 1,
        players = #(GetPlayers() or {}),
        bloodMoon = blood,
        now = GetGameTimer() / 1000,
        lastAutoAt = state.lastAutoAt,
        active = active,
        pending = state.pending,
    }
end

function WeatherInitAutoDisasters()
    local any = false
    for _, k in ipairs(D8WeatherAuto.Kinds) do
        local c = (Config.Events or {})[k.cfg] or {}
        if c.Enabled ~= false and c.AutoSpawn == true then any = true end
    end
    if not any then return end

    local state = { lastHour = nil, lastAutoAt = nil, pending = nil }
    CreateThread(function()
        while true do
            Wait(10000)
            local day, hour = GetWorldTime()
            local stamp = (tonumber(day) or 0) * 24 + (tonumber(hour) or 0)
            if WeatherState.ready and stamp ~= state.lastHour then
                state.lastHour = stamp
                local kind, why = D8WeatherAuto.Choose(context(state), math.random)
                if kind then
                    local warn = tonumber(Config.Events.WarnSeconds) or 0
                    state.pending = kind
                    if warn > 0 then
                        Notify(-1, ('%s warning: it comes in %d seconds. Get under a roof.'):format(label(kind), warn),
                            { type = 'error', seconds = 10 })
                        WeatherLog(('Automatic %s in %d s.'):format(kind, warn))
                    end
                    SetTimeout(math.max(0, warn) * 1000, function()
                        state.pending = nil
                        local c = context(state)
                        if c.players > 0 and not c.bloodMoon then
                            local ok, res = WeatherStartEvent(kind, {})
                            if ok then state.lastAutoAt = c.now else WeatherLog('Automatic ' .. kind .. ' not started: ' .. tostring(res)) end
                        end
                    end)
                else
                    WeatherDebug('No automatic disaster this hour: ' .. tostring(why))
                end
            end
        end
    end)
end
