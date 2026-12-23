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
local function groups(list)
    edits = {}
    if list then env.Config.Economy.LootGroups = list end
    for name, fn in pairs(env) do if type(fn) == 'function' and tostring(name):lower():find('econom') then pcall(fn) end end
end
for _, old in ipairs({ { group = 'groupGarageStorage', prob = 0.07 }, { group = 'groupGarage', prob = 0.07 } }) do
    local keep = env.Config.Economy.LootGroups
    groups({ old, { group = 'groupAutomotive', prob = 0.06 } })
    local g = edits.groupGarage
    check(g and #g == 5 and g[1].force_prob == true and g[1].prob == 0.07 and not edits.groupGarageStorage and edits.groupAutomotive and edits.groupAutomotive[1].force_prob == nil,
        'a config.lua from before 0.1.10 with ' .. old.group .. ': garages have some of the parts')
    groups(keep)
end
local garage = edits.groupGarage
check(garage and #garage == 5, 'the garage group gets the five parts')
for _, item in ipairs(garage or {}) do check(item.force_prob == true and item.prob > 0 and item.prob < 0.5, item.item .. ' is not in every garage box') end
check(edits.groupAutomotive and edits.groupAutomotive[1].force_prob == nil, 'the other groups are left as they were')
print(('%d checks, %d failed'):format(n, failed)); os.exit(failed == 0 and 0 or 1)
