-- luajit tests/client_test.lua: the client loop. Everything follows a player who walks or stands in bad weather, and a look at
-- one who stands still in calm weather costs next to nothing.
local n, failed = 0, 0
local function check(ok, what) n = n + 1 if not ok then failed = failed + 1 print('FAIL ' .. what) end end
local R = arg[1] or 'resources/d8-weather/'

local function world()
    local me = { x = 100, y = 50, z = 100, h = 10, there = true }
    local sky = { roof = false, biomes = { pine_forest = { temp = 60, rain = 0, snow = 0, fog = 0.1, cloud = 20, wind = 3 }, desert = { temp = 95, rain = 0, snow = 0, fog = 0.2, cloud = 5, wind = 8 } } }
    return me, sky, function(x) return x < 200 and 'pine_forest' or 'desert' end
end
local function natives(S, C, me, sky, biomeAt, new)
    S.GetGameTimer = function() return C.now end
    S.PlayerPedId = function() C.calls = C.calls + 1 return me.there and 7 or nil end
    S.GetEntityCoords = function() C.calls = C.calls + 1 return { x = me.x, y = me.y, z = me.z } end
    S.GetEntityHeading = function() C.calls = C.calls + 1 return me.h end
    S.GetBiomeAt = function(x) C.calls = C.calls + 1 return biomeAt(x) end
    S.GetBiomeWeather = function(b) C.tables = C.tables + 1 local t = {} for k, v in pairs(sky.biomes[b]) do t[k] = v end return t end
    S.GetWindAt = function(x) C.tables = C.tables + 1 return { speed = sky.biomes[biomeAt(x)].wind, dir = 90, gust = 0 } end
    S.IsUnderRoof = function() C.calls = C.calls + 1 return sky.roof end
    S.GetSkyExposure = function() return sky.roof and 0 or 1 end
    S.GetWeatherForecast = function() return { { hour = 1 }, { hour = 2 } } end
    if new then
        local told = {}
        S.GetPlayerPlace = function(moved, turned)
            local key = moved .. ' ' .. turned
            if not me.there then return nil end
            local t = told[key]
            local turn = t and math.abs(((me.h - t.h + 540) % 360) - 180)
            if t and (me.x - t.x) ^ 2 + (me.y - t.y) ^ 2 + (me.z - t.z) ^ 2 <= moved * moved and turn <= turned then return false end
            told[key] = { x = me.x, y = me.y, z = me.z, h = me.h }
            return me.x, me.y, me.z, me.h
        end
    end
end

for _, new in ipairs({ true, false }) do
    local day8 = new and ' (with GetPlayerPlace)' or ' (older Day8)'
    local C = { now = 0, calls = 0, tables = 0, net = {}, on = {}, sent = 0, sounds = 0, rolls = {}, atmosphere = nil }
    local page, threads = {}, {}
    local S = setmetatable({}, { __index = _G })
    S._G = S
    local me, sky, biomeAt = world()
    natives(S, C, me, sky, biomeAt, new)
    if new then S.GetPlayerStat = function(k) return k == 'temperature' and sky.outside or nil end end
    S.SendNUIMessage = function(m) if m.type == 'weatherUpdate' then C.sent = C.sent + 1 page = {} for k, v in pairs(m) do page[k] = v end end end
    S.AddEventHandler = function(name, fn) C.on[name] = fn end
    S.RegisterNetEvent = function(name, fn) C.net[name] = fn end
    for _, f in ipairs({ 'RegisterNUICallback', 'TriggerServerEvent', 'SetNuiFocus', 'ShakeCamera', 'ClearAtmosphereOverrides', 'DeleteObject', 'SetObjectPosition' }) do S[f] = function() end end
    S.vector3 = function(x, y, z) return { x = x, y = y, z = z } end
    S.GetGameParticles = function() return {} end
    S.SetCameraRoll = function(a) C.roll = a end
    S.SetAtmosphereOverrides = function(t) C.atmosphere = t end
    S.PlaySoundFromCoord = function() C.sounds = C.sounds + 1 end
    S.GetCurrentResourceName = function() return 'd8-weather' end
    S.CreateThread = function(fn) threads[#threads + 1] = { co = coroutine.create(fn), at = 0 } end
    S.Wait = function(ms) coroutine.yield(ms) end
    for _, f in ipairs({ 'shared/constants.lua', 'shared/snowcover.lua', 'shared/winter.lua', 'shared/snowsteps.lua', 'client/effects.lua', 'client/snowcover.lua', 'client/winter.lua', 'client/warmth.lua', 'client/main.lua' }) do local c = assert(loadfile(R .. f)) setfenv(c, S) c() end
    local function run(ms, each)
        for _ = 100, ms, 100 do
            C.now = C.now + 100
            if each then each() end
            for _, t in ipairs(threads) do
                if t.at <= C.now and coroutine.status(t.co) ~= 'dead' then local ok, w = coroutine.resume(t.co) assert(ok, w) t.at = C.now + (w or 0) end
            end
        end
    end
    local function state(precip) return { ui = { enableAmbienceAudio = true }, events = {}, biomes = { pine_forest = { precip = precip or 'none', phenomena = {} } } } end
    run(1000) check(page.type == nil, 'nothing before the state of the server' .. day8)
    C.net['d8-weather:syncState'](state()) run(1500)
    check(page.biome == 'pine_forest' and page.precip == 'none' and page.underRoof == false, 'the page has the weather' .. day8)
    run(20000) C.tables, C.calls = 0, 0 local sent = C.sent
    run(20000) check(C.tables <= 22, 'standing still in calm weather it is read once in 2 s (' .. C.tables .. ' tables in 20 s)' .. day8)
    check(C.sent - sent <= 5, 'and the page is told little (' .. C.sent - sent .. ' in 20 s)' .. day8)
    sky.roof = true run(2500) check(page.underRoof == true and C.atmosphere.indoorFogFactor == 0.22, 'a roof that is built over them counts within 2.5 s' .. day8)
    sky.roof = false run(2500)
    local turning = function() me.h = (me.h + 2) % 360 end
    me.x = 150 sky.roof = true run(600, turning) check(page.underRoof == true, 'walking in: at the next look' .. day8)
    sky.roof = false run(600, turning) check(page.underRoof == false, 'walking out: too' .. day8)
    me.x = 300 run(600) check(page.biome == 'desert', 'another biome: at the next look' .. day8)
    me.x = 100 run(600)
    if new then sky.outside = 41 run(2500) check(page.temp == 41 and C.on.playerStatsChanged == nil, 'the temperature of the game shows, without the table of all stats' .. day8)
    else C.on.playerStatsChanged({ temperature = 41 }) run(2500) check(page.temp == 41, 'the temperature of the game shows' .. day8) end
    sky.biomes.pine_forest.wind = 20 run(2500) check(C.roll and math.abs(C.roll) > 0.5, 'a strong wind that starts moves the camera within 2.5 s' .. day8)
    local r = C.roll me.h = (me.h + 180) % 360 run(600) check(C.roll * r < 0, 'and follows at every look' .. day8)
    sky.biomes.pine_forest.wind = 3 run(2500) check(C.roll == 0, 'over: the camera is level' .. day8)
    C.net['d8-weather:earthquakePulse']({ pos = { x = 100, y = 50, z = 100 }, maxRoll = 4 }) run(600) check(C.roll ~= 0, 'a quake shakes at the next look' .. day8)
    run(2000) check(C.roll == 0, 'and is over in time' .. day8)
    C.net['d8-weather:syncState'](state('rain')) run(100) check(page.precip == 'rain', 'rain shows at once' .. day8)
    C.sounds = 0 run(20000) check(C.sounds >= 4, 'and is heard without gaps (' .. C.sounds .. ' in 20 s)' .. day8)
end
print(('%d checks, %d failed'):format(n, failed)) os.exit(failed == 0 and 0 or 1)
