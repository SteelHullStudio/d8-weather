-- luajit tests/farview_test.lua: the weather leaves the far land and the game's fog alone, unless a server asks for it.
local n, failed = 0, 0
local function check(ok, what) n = n + 1 if not ok then failed = failed + 1 print('FAIL ' .. what) end end
local R = arg[1] or 'resources/d8-weather/'
local got
function SetAtmosphereOverrides(o) got = o end
function ClearAtmosphereOverrides() got = nil end
function AddEventHandler() end
function CreateThread() end
D8Weather = { Biomes = { 'pine_forest' }, Presets = {} }
WeatherState = { activeEvents = {}, biomePresets = {}, ready = true }
dofile(R .. 'config.default.lua')
dofile(R .. 'server/atmosphere.lua')
local function base() got = nil WeatherRefreshGlobalAtmosphere() return got or {} end
local a = base()
check(a.viewDistance == nil, 'by default nothing cuts the view off')
check(a.fogDensity == nil and a.fogHeight == nil, 'by default the fog is the game\'s')
check(a.sunGlow == 1.05, 'the rest of the atmosphere still goes out')
Config.Atmosphere.ViewDistance, Config.Atmosphere.FogDensity, Config.Atmosphere.FogHeight = 650.0, 0.08, 95.0
a = base()
check(a.viewDistance == nil and a.fogDensity == nil, 'an old copy of the defaults does not cut it off either')
Config.Atmosphere.ViewDistance, Config.Atmosphere.FogDensity, Config.Atmosphere.FogHeight = 400, 0.2, nil
a = base()
check(a.viewDistance == 400 and a.fogDensity == 0.2, 'a server that wants it, gets it')
WeatherState.activeEvents.x = { kind = 'horde_fog' }
a = base()
check(a.viewDistance == 65 and a.fogDensity == 0.92 and a.fogHeight == nil, 'horde fog still closes in')
dofile(R .. 'shared/constants.lua')
local seen = 0
for name, p in pairs(D8Weather.Presets) do
    local t = p.atmosphere
    if t then
        seen = seen + 1
        check(t.fogHeight == nil, name .. ': no fog height, the game has none')
        check(t.viewDistance == nil or (t.fogDensity or 0) >= 0.5, name .. ': the view ends only where dense fog hides the edge')
    end
end
check(seen >= 8, 'the presets were read')
print(('farview_test: %d checks, %d failed'):format(n, failed))
os.exit(failed == 0 and 0 or 1)
