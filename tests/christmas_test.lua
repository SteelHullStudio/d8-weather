-- luajit tests/christmas_test.lua: a white Christmas with snowfall in waves, a snow cover set by another resource,
-- northern lights on request, all undone when the resource that asked stops; and when a foot takes a step.
local n, failed = 0, 0
local function check(ok, what) n = n + 1 if not ok then failed = failed + 1 print('FAIL ' .. what) end end
local R = arg[1] or 'resources/d8-weather/'

-- a small stand-in for the server
local now, handlers, writes, cleared, broadcasts = 0, {}, {}, {}, 0
function GetCurrentResourceName() return 'd8-weather' end
function GetGameTimer() return now end
function AddEventHandler(name, fn) handlers[name] = handlers[name] or {} table.insert(handlers[name], fn) end
function CreateThread() end
function SetBiomeWeather(b, w) writes[#writes + 1] = { b = b, w = w } end
function ClearBiomeWeather(b) cleared[#cleared + 1] = b end
function WeatherBroadcastState() broadcasts = broadcasts + 1 end
function WeatherRefreshGlobalAtmosphere() end
local refreshed = 0
function WeatherRefreshPhenomena() refreshed = refreshed + 1 end
local applied = {}
function WeatherApplyPreset(b, p) applied[#applied + 1] = b .. '=' .. p end
function WeatherLog() end
D8Weather = { Biomes = { 'pine_forest', 'desert', 'snow' } }
function D8Weather.NormalizeBiome(b) for _, x in ipairs(D8Weather.Biomes) do if x == b then return b end end end
function D8Weather.ToGame(w) return w end
Config = { Atmosphere = { BiomeSpectrum = { desert = 'Desert' } } }
WeatherState = { biomePresets = { snow = 'blizzard' }, ready = true }
dofile(R .. 'shared/winter.lua')
dofile(R .. 'server/christmas.lua')
local W = D8Weather
local function stop(res) for _, fn in ipairs(handlers.onResourceStop) do fn(res) end end

-- waves
local lo, hi = 1, 0
for t = 0, 1800, 5 do local v = W.SnowWave(0.6, 1.7, t) lo = math.min(lo, v) hi = math.max(hi, v) end
check(hi <= 0.6 + 1e-9 and hi > 0.5 and lo >= 0.6 * 0.12 - 1e-9 and lo < 0.2, 'waves: up to heavy, lulls with a few flakes')
check(math.abs(W.SnowWave(0.6, 1.7, 100) - W.SnowWave(0.6, 3.4, 100)) > 0.01, 'waves: every biome its own rhythm')

-- white Christmas
check(WeatherWhiteChristmas(true, { heavy = 0.8 }) == true, 'WhiteChristmas(true) returns true')
check(#writes == 3, 'snowfall in every biome')
local all = true for _, x in ipairs(writes) do if x.w.rain ~= 0 or not (x.w.snow > 0) then all = false end end
check(all, 'snow, no rain')
local winter = true for _, x in ipairs(writes) do if x.w.temp ~= 28 then winter = false end end
check(winter, 'a winter temperature in every biome (28 °F by default)')
check(WeatherState.whiteChristmas.on and WeatherState.whiteChristmas.amount == 1, 'and snow on the ground everywhere')
local n0 = #writes
WeatherWhiteChristmas(true, { heavy = 0.8 })
check(#writes == n0 and #cleared == 0, 'twice is the same (nothing written again)')
check(WeatherChristmasState().whiteChristmas and #WeatherChristmasState().biomes == 3 and WeatherChristmasState().owner == 'd8-christmas', 'the state says what and who')
WeatherWhiteChristmas(false)
check(#cleared == 3 and applied[1] == 'snow=blizzard', 'false: every biome back, the preset again')
local spec = false for _, x in ipairs(writes) do if x.b == 'desert' and x.w.spectrum == 'Desert' then spec = true end end
check(spec, 'false: the colour map of a biome without a preset again')
check(WeatherState.whiteChristmas.on == false and WeatherChristmas.snow == nil, 'false: no snow on the ground from it any more')
cleared = {}
WeatherWhiteChristmas(false)
check(#cleared == 0, 'false twice changes nothing')
WeatherWhiteChristmas(true, { biomes = { 'desert', 'nowhere' }, owner = 'my-event' })
check(#WeatherChristmasState().biomes == 1, 'only the biomes asked for (an unknown one is left out)')
stop('d8-christmas')
check(WeatherChristmas.snow ~= nil, 'another resource that stops changes nothing')
stop('my-event')
check(WeatherChristmas.snow == nil and #cleared == 1, 'the owner stops: all back by itself')

-- snow cover and aurora
WeatherSetSnowCover(0.7, { melt = 40 })
check(WeatherChristmas.cover.amount == 0.7 and WeatherChristmas.cover.melt == 40, 'SetSnowCover: amount and melt')
WeatherSetSnowCover(true)
check(WeatherChristmas.cover.amount == 1, 'SetSnowCover(true) is 1')
stop('d8-christmas')
check(WeatherChristmas.cover.amount == 0, 'SetSnowCover: taken away when its resource stops')
WeatherAurora(true)
check(WeatherChristmas.aurora ~= nil and refreshed == 1 and WeatherChristmasState().aurora, 'Aurora(true): on, the sky looked at now')
stop('d8-christmas')
check(WeatherChristmas.aurora == nil and refreshed == 2, 'Aurora: off when its resource stops')

-- floor with a set cover
dofile(R .. 'shared/snowcover.lua')
local set = W.SnowCoverSettings(nil)
check(math.abs(W.SnowCoverFloor(set, 'desert', nil, { amount = 0.4 }) - 0.4) < 1e-9, 'a set snow cover is a floor everywhere')

-- temperature
check(W.ChristmasTemp(nil, nil) == 28 and W.ChristmasTemp({ ChristmasTempF = 20 }, nil) == 20 and W.ChristmasTemp({ ChristmasTempF = 20 }, 10) == 10,
    'christmas temperature: default, config, asked')
check(W.ChristmasTemp({ ChristmasTempF = false }, nil) == nil and W.ChristmasTemp(nil, false) == nil, 'christmas temperature: false keeps each biome its own')
writes = {}
WeatherWhiteChristmas(true, { temp = false })
local own = true for _, x in ipairs(writes) do if x.w.temp ~= nil then own = false end end
check(own and #writes == 3, 'WhiteChristmas { temp = false }: the biomes keep their temperature')
WeatherWhiteChristmas(false)

-- steps
local wk = {}
check(W.StepDue(wk, 0, 0, 0) == false, 'steps: the first look only remembers')
check(W.StepDue(wk, 0.5, 0, 0) == false and W.StepDue(wk, 0.8, 0, 0) == true, 'steps: a step every 0.75 m')
check(W.StepDue(wk, 10, 0, 0) == false and W.StepDue(wk, 10.9, 0, 0) == true, 'steps: a jump starts again there')
check(W.StepDue(wk, 11.7, 2, 0) == false, 'steps: falling or climbing is no step')
local ws = W.WinterSettings(nil)
check(ws.Breath and ws.SnowSteps and ws.BreathBelowF == 40 and ws.StepVolume == 0.55 and ws.StepDistance == 12, 'winter defaults without a Winter table')
check(W.WinterSettings({ StepVolume = 5, Breath = false }).StepVolume == 1 and not W.WinterSettings({ Breath = false }).Breath, 'winter: clamped, can be switched off')

check(W.StepLength(2.4) > 0.6 and W.StepLength(2.4) < 0.85 and W.StepLength(6) > 1.1 and W.StepLength(30) == 1.35, 'steps: a run takes longer ones')
check(W.StepLoudness(6, 0.5) > 1.5 * W.StepLoudness(2.4, 0.5) and W.StepLoudness(2.4, 1) < W.StepLoudness(2.4, 0.3), 'steps: a walk is softer than a run, thick snow softer than thin')
check(W.StepLoudness(9, 0) <= 0.5 and W.StepLoudness(2.4, 0.5) < 0.3, 'steps: soft, also for a runner')
local heard, okay, used, last = {}, true, {}, {}
for i = 1, 400 do
    local k = W.NextStep(heard, 8)
    for b = 1, 3 do if last[i - b] == k then okay = false end end
    last[i] = k used[k] = true
end
check(okay and #used == 8, 'steps: never one of the last three, all eight are used')
check(W.NextStep({}, 1) == 1 and W.NextStep({ 1 }, 2) == 2, 'steps: one or two recordings work too')

-- the recordings: enough of them, there, and listed for the players
dofile((arg[1] or 'resources/d8-weather/') .. 'shared/snowsteps.lua')
local manifest = io.open((arg[1] or 'resources/d8-weather/') .. 'resource.lua'):read('*a')
local there = true
for _, list in pairs(W.SnowStepFiles) do
    if #list < 8 then there = false end
    for _, f in ipairs(list) do
        local h = io.open((arg[1] or 'resources/d8-weather/') .. f, 'rb')
        if h then h:close() end
        if not h or not manifest:find(f, 1, true) then there = false print('missing: ' .. f) end
    end
end
check(there, 'steps: at least eight recordings for thin and for deep snow, all there and in the manifest')

-- warmth
local wset = W.WarmthSettings(nil)
check(wset.Enabled and wset.Reach == 80 and wset.Blocks.burningBarrel == 3 and wset.Workstations.forge == 3.5 and wset.Every == 5,
    'warmth defaults without a Warmth table')
check(W.WarmthSettings({ Blocks = { myFire = 99 } }).Blocks.myFire == 20 and W.WarmthSettings({ Blocks = { myFire = 4 } }).Blocks.burningBarrel == nil,
    'warmth: own blocks replace the list, radius at most 20 m')
check(W.WarmthSettings({ ExtraBlocks = { myFire = 4 } }).Blocks.burningBarrel == 3 and W.WarmthSettings({ ExtraBlocks = { myFire = 4 } }).Blocks.myFire == 4,
    'warmth: extra blocks are added to the list')
local n1, n2 = W.WarmNames(wset, true), W.WarmNames(wset, false)
local function has(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end
check(not has(n1, 'campfire') and has(n2, 'campfire') and has(n1, 'burningBarrel'),
    'warmth: campfires are looked for by name only when this Day8 cannot tell which burn')
local spots = W.WarmSpots({ { name = 'burningBarrel', x = 10, y = 60, z = -5, distance = 9 }, { name = 'other', x = 0, y = 0, z = 0, distance = 1 } },
    { { name = 'campfire', x = 2, y = 60, z = 2, distance = 3 }, { name = 'chemistryStation', x = 4, y = 60, z = 4, distance = 12 } }, wset)
check(#spots == 3 and spots[1].radius == 3 and spots[1].x == 2.5 and spots[2].x == 10.5 and spots[3].radius == 2,
    'warmth: barrels and burning workstations together, nearest first, the radius per kind, unknown names left out')
check(W.WarmKey(spots) == W.WarmKey(W.WarmSpots({ { name = 'burningBarrel', x = 10, y = 60, z = -5, distance = 9 } },
    { { name = 'campfire', x = 2, y = 60, z = 2, distance = 3 }, { name = 'chemistryStation', x = 4, y = 60, z = 4, distance = 12 } }, wset)) and W.WarmKey({}) == '',
    'warmth: the same fires, the same key (nothing sent again)')
local few = W.WarmthSettings({ Max = 1 })
check(#W.WarmSpots({}, { { name = 'campfire', x = 0, y = 0, z = 0, distance = 2 }, { name = 'forge', x = 1, y = 0, z = 1, distance = 1 } }, few) == 1,
    'warmth: at most Max spots, the nearest')

print(('christmas: %d checks, %d failed'):format(n, failed))
os.exit(failed == 0 and 0 or 1)
