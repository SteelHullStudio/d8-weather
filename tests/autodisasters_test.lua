-- luajit tests/autodisasters_test.lua: choosing automatic disasters (server/autodisasters.lua), dice handed in
dofile('resources/d8-weather/server/autodisasters.lua')
local A = D8WeatherAuto
local n, failed = 0, 0
local function check(ok, what) n = n + 1; if not ok then failed = failed + 1; print('FAIL ' .. what) end end
local function dice(...) local v, i = { ... }, 0; return function() i = i + 1; return v[i] or 0.999 end end

local function events(t)
    local e = { MaxConcurrentEvents = 2, AutoEventCooldownSec = 900, AutoFirstDays = 3,
        Tornado = { AutoSpawn = true, ChancePerDay = 0.5 },
        Earthquake = { AutoSpawn = true, ChancePerDay = 0.5 },
        HordeFog = { AutoSpawn = false, ChancePerDay = 1.0 } }
    for k, v in pairs(t or {}) do e[k] = v end
    return e
end
local function ctx(t)
    local c = { events = events(), day = 10, players = 2, bloodMoon = false, now = 5000, lastAutoAt = nil, active = 0 }
    for k, v in pairs(t or {}) do c[k] = v end
    return c
end

-- the hour chance gives the day chance over 24 hours
local h = A.HourChance(0.5)
check(math.abs((1 - (1 - h) ^ 24) - 0.5) < 1e-9, 'hour chance adds up to the day chance')
check(A.HourChance(0) == 0 and A.HourChance(1) == 1 and A.HourChance(nil) == 0, 'hour chance limits')

-- a low roll picks the first kind that is on; a high roll picks nothing
check(A.Choose(ctx(), dice(0.0)) == 'tornado', 'low roll: tornado')
check(A.Choose(ctx(), dice(0.99, 0.0)) == 'earthquake', 'tornado misses, earthquake hits')
local k, why = A.Choose(ctx(), dice(0.99, 0.99))
check(k == nil and why == 'no roll hit', 'both miss')

-- off by default: AutoSpawn false never rolls, even at chance 1
check(A.Choose(ctx({ events = events({ Tornado = { ChancePerDay = 1 }, Earthquake = { ChancePerDay = 1 } }) }), dice(0.0)) == nil, 'AutoSpawn off: nothing')
check(A.Choose(ctx({ events = events({ Tornado = { AutoSpawn = true, Enabled = false, ChancePerDay = 1 }, Earthquake = { AutoSpawn = false } }) }), dice(0.0)) == nil, 'disabled kind skipped')

-- the conditions, each with a roll that would hit
local cases = {
    { { players = 0 }, 'nobody online' },
    { { bloodMoon = true }, 'blood moon' },
    { { day = 3 }, 'first days' },
    { { active = 2 }, 'too many running' },
    { { lastAutoAt = 4500 }, 'quiet time' },
    { { pending = 'tornado' }, 'warning running' },
}
for _, c in ipairs(cases) do
    local kind, reason = A.Choose(ctx(c[1]), dice(0.0))
    check(kind == nil and reason == c[2], 'refused: ' .. c[2] .. ' (got ' .. tostring(reason) .. ')')
end
check(A.Choose(ctx({ day = 4 }), dice(0.0)) == 'tornado', 'day after the first days')
check(A.Choose(ctx({ lastAutoAt = 4099 }), dice(0.0)) == 'tornado', 'after the quiet time')
check(A.Choose(ctx({ events = events({ AutoFirstDays = 0 }), day = 1 }), dice(0.0)) == 'tornado', 'AutoFirstDays 0 allows day 1')

-- over many game days the rate comes out near the day chance (a fixed sequence, not the dice of the run)
math.randomseed(20261223)   -- LuaJIT's generator with a fixed seed: the same sequence every run
local hits = 0
local function lcg() return math.random() end
local only = events({ Earthquake = { AutoSpawn = false } })
for day = 1, 2000 do
    local hit = false
    for hour = 0, 23 do
        if not hit and A.Choose(ctx({ events = only, day = 10 }), lcg) == 'tornado' then hit = true end
    end
    if hit then hits = hits + 1 end
end
check(math.abs(hits / 2000 - 0.5) < 0.04, ('about half the days: %.3f'):format(hits / 2000))

-- no call to SetEntityCoords: Day8Core has no such function, the tornado tick stopped on it (0.1.8 and older)
for _, f in ipairs({ 'resources/d8-weather/server/events.lua', 'resources/d8-weather/client/effects.lua' }) do
    local src = io.open(f):read('*a')
    check(not src:find('SetEntityCoords', 1, true), f .. ' uses SetObjectPosition')
end

print(('autodisasters: %d checks, %d failed'):format(n, failed))
os.exit(failed == 0 and 0 or 1)
