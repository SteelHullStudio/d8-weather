-- luajit tests/loot_test.lua: a group that gives everything in it (groupGarage) needs force_prob, or every box has every part
local n, failed = 0, 0
local function check(ok, what) n = n + 1; if not ok then failed = failed + 1; print('FAIL ' .. what) end end
local any = setmetatable({}, { __index = function(_, k) return tostring(k) end })
D8Weather = setmetatable({ Items = any, Mods = any }, { __index = function() return any end })
local edits = {}
local env = setmetatable({}, { __index = function(_, k) return _G[k] or function() return true end end })
env.D8Weather, env.WeatherLog = D8Weather, function() end
env.EditLootGroup = function(group, t) edits[group] = t.items; return true end
local function run(f) local fn = assert(loadfile(f)); setfenv(fn, env); return fn() end
run('resources/d8-weather/config.default.lua')
env.AddEventHandler = function(_, fn) if type(fn) == 'function' then pcall(fn, 'd8-weather') end end
env.CreateThread = function(fn) fn() end
run('resources/d8-weather/server/economy.lua')
for name, fn in pairs(env) do if type(fn) == 'function' and tostring(name):lower():find('econom') then pcall(fn) end end
local garage = edits.groupGarage
check(garage and #garage == 5, 'the garage group gets the five parts')
for _, item in ipairs(garage or {}) do check(item.force_prob == true and item.prob > 0 and item.prob < 0.5, item.item .. ' is not in every garage box') end
check(edits.groupAutomotive and edits.groupAutomotive[1].force_prob == nil, 'the other groups are left as they were')
print(('%d checks, %d failed'):format(n, failed)); os.exit(failed == 0 and 0 or 1)
