-- luajit tests/snowcover_test.lua: snow on the ground grows with snowfall, melts when warm, lies in the snow biome, a
-- fixed winter and a white Christmas; the client sends it to SetSnowCover only when it changes.
local n, failed = 0, 0
local function check(ok, what) n = n + 1 if not ok then failed = failed + 1 print('FAIL ' .. what) end end
local function near(a, b) return math.abs(a - b) < 1e-6 end
local R = arg[1] or 'resources/d8-weather/'
dofile(R .. 'shared/snowcover.lua')
local W = D8Weather

local set = W.SnowCoverSettings(nil)
check(set.Enabled and set.Mode == 'weather' and set.GrowMinutes == 10 and set.AlwaysInSnowBiome, 'defaults without a SnowCover table (an old config.lua)')
check(W.SnowCoverSettings({ Mode = 'summer', Sparkle = 9, GrowMinutes = 'x' }).Mode == 'weather', 'an unknown mode is weather')
check(W.SnowCoverSettings({ Sparkle = 9 }).Sparkle == 2 and W.SnowCoverSettings({ GrowMinutes = 'x' }).GrowMinutes == 10, 'clamped, a wrong type is the default')

-- falls and melts
local st = { fallen = 0 }
local v = W.SnowCoverStep(st, set, { snow = 1, temp = 20 }, 60, 0)
check(near(v, 0.1), 'full snowfall: white in GrowMinutes (a tenth a minute)')
for _ = 1, 30 do W.SnowCoverStep(st, set, { snow = 0.5, temp = 20 }, 60, 0) end
check(near(st.fallen, 1), 'never more than 1')
v = W.SnowCoverStep(st, set, { snow = 0, temp = 20 }, 600, 0)
check(near(v, 1), 'cold and dry: it stays')
v = W.SnowCoverStep(st, set, { snow = 0, temp = 42 }, 60, 0)
check(near(v, 1 - 1 / 25), 'ten degrees above melting: gone in MeltMinutes')
v = W.SnowCoverStep(st, set, { snow = 0, temp = 94 }, 60, 0)
check(near(v, 1 - 1 / 25 - 3 / 25), 'the warmer the faster (at most three times)')
v = W.SnowCoverStep(st, set, { snow = 0, temp = 94 }, 3600, 0)
check(v > 0 and v < 1, 'a long pause counts as a minute at most')

-- floors
check(near(W.SnowCoverFloor(set, 'snow', nil), 0.85) and W.SnowCoverFloor(set, 'desert', nil) == 0, 'always white in the snow biome')
check(W.SnowCoverFloor(W.SnowCoverSettings({ AlwaysInSnowBiome = false }), 'snow', nil) == 0, 'the snow biome can follow the weather too')
check(near(W.SnowCoverFloor(W.SnowCoverSettings({ Mode = 'winter', WinterAmount = 0.6 }), 'desert', nil), 0.6), 'a fixed winter everywhere')
check(near(W.SnowCoverFloor(set, 'desert', { on = true, amount = 1 }), 1), 'a white Christmas in every biome')
check(W.SnowCoverFloor(set, 'desert', { on = false }) == 0, 'a white Christmas that ended')
local off = W.SnowCoverSettings({ Mode = 'off' })
check(W.SnowCoverFloor(off, 'snow', { on = true }) == 0 and W.SnowCoverStep({ fallen = 1 }, off, { snow = 1 }, 10, 0) == 0, 'off is off, Christmas or not')
st = { fallen = 0.2 }
check(near(W.SnowCoverStep(st, set, { snow = 0, temp = 90 }, 10, 0.85), 0.85), 'what shows is never less than the floor')
check(near(W.SnowCoverStart(set, { snow = 0.6, temp = 25 }), 0.65) and W.SnowCoverStart(set, { snow = 0, temp = 80 }) == 0, 'a player who comes in while it snows finds snow')

-- the client
local sent = {}
SetSnowCover = function(a, o) sent[#sent + 1] = { a = a, melt = o.melt, sparkle = o.sparkle } return true end
local falls = {}
SetSnowfall = function(a, o) falls[#falls + 1] = { a = a, size = o.size, wind = o.wind } return true end
D8Weather = W
dofile(R .. 'client/snowcover.lua')
local C = ClientSnow
C.Update('snow', { snow = 0, temp = 20 }, {}, 0)
check(#sent == 0, 'nothing before the server said its settings')
C.Settings({ snowCover = { Sparkle = 1.5 } })
C.Update('snow', { snow = 0, temp = 20 }, { speed = 3 }, 1000)
check(#sent == 1 and near(sent[1].a, 0.85) and sent[1].sparkle == 1.5, 'the snow biome at once, with the sparkle of the settings')
C.Update('snow', { snow = 0, temp = 20 }, { speed = 3 }, 3000)
check(#sent == 1, 'no call while nothing changes')
C.Update('desert', { snow = 0, temp = 100 }, { speed = 3 }, 5000)
check(#sent == 2 and math.abs(sent[2].a - 0.25) < 0.01 and sent[2].melt == 60, 'out of the snow biome: down to what fell, in a minute, not at once')
C.Settings({ whiteChristmas = { on = true, amount = 1, melt = 120 } })
C.Update('desert', { snow = 0, temp = 100 }, { speed = 3 }, 7000)
check(#sent == 3 and near(sent[3].a, 1) and sent[3].melt == 120, 'a white Christmas comes in the time it asks')
C.Update('desert', { snow = 0.8, temp = 20 }, { speed = 12, dir = 90 }, 9000)
check(falls[#falls].a == 0.8 and falls[#falls].wind == 12, 'flakes follow the snowfall and the wind')
C.Update('desert', { snow = 0.8, temp = 20 }, { speed = 12, dir = 90 }, 10000)
local nf = #falls
C.Update('desert', { snow = 0.8, temp = 20 }, { speed = 12, dir = 90 }, 11000)
check(#falls == nf, 'flakes are told only when they change')

print(string.format('%d checks, %d failed', n, failed))
if failed > 0 then os.exit(1) end
