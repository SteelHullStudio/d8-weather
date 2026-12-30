# d8-weather

Weather for 7 Days to Die servers that run [Day8](https://day8.steelhullstudio.nl/): rain, storms, snow, tornadoes and other disasters that every player sees, plus wind turbines.

**More about it:** https://day8.steelhullstudio.nl/resources/r/7-d8-weather-weather-disasters

**Download:** [Nexus Mods, on the Day8 Addons page](https://www.nexusmods.com/7daystodie/mods/3126) · [CurseForge](https://www.curseforge.com/sdtd/mods/day8-weather) · [GitHub releases](https://github.com/SteelHullStudio/d8-weather/releases)

Install: copy `resources/d8-weather` into your server's `resources/` folder, add `ensure d8-weather` to `day8.cfg` and restart the server (Day8Core 0.7.154 or newer). Questions, bugs and ideas: [issues](https://github.com/SteelHullStudio/d8-weather/issues) or the [Day8 forum](https://day8.steelhullstudio.nl/forum/).

Standalone, server-authoritative weather, atmosphere, natural disasters, survival exposure, and dynamic wind turbine resource for **7 Days to Die 3.5** on **Day8Core** (`0.7.154+`).

## Features

- **Atmosphere & Environment (A31):** Server-synced fog density, indoor fog reduction under roofs (`IsUnderRoof` / `GetSkyExposure`), sun/moon glow, view distance, cloud coverage, and per-biome spectrum overrides.
- **Precipitation & Sky Phenomena:** Rain (with screen droplets even inside vehicles), thunderstorms, snow/blizzard, hail, toxic/acid rain, ashfall/soot, desert sandstorms, aurora borealis at night in snow/forest biomes, post-rain rainbows, and desert heat mirage.
- **Snow & Winter:** snow on the ground that grows with snowfall and melts after it (`Config.SnowCover`), real footprints (shoe soles, bare feet, paws and tyres; `Footprints`, `FootprintMinutes`, `FootprintMax`), big slow flakes that stay outside, breath in the cold on players nearby and soft crunching steps in snow, quieter for a walk than for a run (`Config.Winter`: `StepVolume`, 0 = only the game's own, and `StepDistance`), bare ground round fires (`Config.Warmth`), and a white Christmas with snowfall in waves for event resources.
- **Natural Disasters & Dynamic Events:**
  - **Thunderstorms & Lightning:** Synced sky flash, speed-of-sound delayed positional thunder, optional protection-aware damage/fire.
  - **Tornadoes:** Server-synced moving vortex path across biomes, suction/swirl pull on players and vehicles (`ApplyForceToEntity`), camera shake, roaring 3D audio, and optional protection-aware block damage.
  - **Earthquakes:** Seismic wave envelope with distance-attenuated camera shake, camera roll tilt, rumble audio, and optional protection-aware block damage.
  - **Horde Fog:** Eerie dense fog + ambient audio + `d8-weather:hordeFogWave` hook (toggleable off for peaceful/RP servers).
  - **Vehicle Crosswind:** Strong wind gusts push vehicles laterally via `ApplyForceToEntity`.
- **Survival Exposure & Gear:** Roof/sky-exposure shelter detection, optional environmental debuffs (`Storm Chill`, `Blizzard Exposure`, `Acid Rain Exposure`, `Desert Heat Stress`), and **Insulated Weather Liner T1/T2/T3** armor mods via Content API + direct-layer recipes, loot, and traders.
- **Dynamic Wind Turbines (3 Tiers) with Power Mode Auto-Detection:** Makeshift (150 W), Standard (450 W), and Large (1200 W) wind turbines plus Blades and Support Mast components. Automatically detects the server's power mode (`GetPowerMode()` / `day8_power`):
  - `day8`: Registers turbine blocks on the Day8 A16 Power Grid (`RegisterPowerBlock` / `AddPowerNode`) and dynamically updates live watt output day and night via `SetPowerOutput` from `GetWindAt` + `GetSkyExposure`.
  - `vanilla`: Gracefully skips Day8 grid calls and falls back to vanilla `generatorbank` behavior.
  - `off`: Keeps turbines decorative/inactive cleanly.
- **DAY8 Minimal Dark UI:** Compact weather HUD badge, procedural canvas weather overlays, and an in-game Admin Weather Control Panel (`/weatherui`).
- **Zero External Bundles Required:** Works out of the box using Day8 atmosphere natives, procedural overlays, game particles, and primitives, with optional `.unity3d` bundle hooks in `config.default.lua` for custom tornado/turbine models.

## Requirements

- 7 Days to Die **3.5**
- Day8Core **0.7.154+** (A31 Weather, Atmosphere & Environment + A16 Power Grid + A30 Direct Layer)

## Installation

1. Copy `resources/d8-weather` into your server's `resources/` directory.
2. Add `ensure d8-weather` to your `day8.cfg`.
3. Grant admin access to weather controls via ACE in `day8.cfg`:
   ```cfg
   add_ace group.admin d8.weather.admin allow
   ```
4. Start the server. On first start, Day8Core copies `config.default.lua` to `config.lua`. Edit `config.lua` and run `day8 restart d8-weather` to apply runtime changes live (Content API item/block changes require a server restart).

## Configuration (`config.lua`)

Every subsystem can be toggled and tuned independently:

- `Config.Atmosphere` — fog density (off: the game's own fog), indoor fog reduction, sun/moon glow, view distance (off: the far land shows as far as the player's settings allow), per-biome spectrum.
- `Config.Precipitation` — toggle rain, snow/blizzard, hail, acid rain, ashfall, sandstorm, vehicle droplets, and positional ambience audio.
- `Config.Phenomena` — aurora borealis, post-rain rainbows, desert heat mirage.
- `Config.SnowCover` — snow on the ground, roofs, vehicles and branches (never indoors): `Mode` `'weather'` (grows while it snows, melts when warmer than `MeltAboveF`), `'winter'` (a fixed winter everywhere) or `'off'`; always white in the snow biome (`AlwaysInSnowBiome`), `GrowMinutes`, `MeltMinutes`, `Sparkle`, `Footprints`, and big slow flakes that do not fall through roofs (`Flakes`, `FlakeSize`). Needs a Day8Core with `SetSnowCover`.
- `Config.Events` — `Thunderstorm`, `Tornado`, `Earthquake`, `HordeFog`, `VehicleCrosswind` (with `RespectProtection = true` by default).
- `Config.Survival` — shelter exposure threshold, environmental debuffs, acid tick damage, and T1/T2/T3 liner mitigation.
- `Config.WindTurbines` — `PowerMode` (`'auto'`, `'day8'`, `'vanilla'`, `'off'`), update interval, cut-in/rated wind speeds, and rated watts per tier.
- `Config.Economy` — toggle direct-layer recipes, loot tables, and trader stock.
- `Config.UI` — HUD badge visibility, overlay opacity, camera roll strength, forecast slots.
- `Config.Assets` — optional custom `.unity3d` bundle paths for tornado funnel and turbine models.

## Commands

| Command | Permission | Description |
| --- | --- | --- |
| `/weather <biome\|all> <preset\|reset>` | `d8.weather.admin` | Apply a preset (`clear`, `rain`, `storm`, `snow`, `blizzard`, `fog`, `sandstorm`, `acid`, `hail`, `ashfall`, `aurora`, `rainbow`) or `reset` to natural weather. |
| `/weatherevent <kind\|stop>` | `d8.weather.admin` | Trigger `tornado`, `earthquake`, `horde_fog`, `lightning`, or `stop` all active events. |
| `/weatherforecast [biome]` | Everyone | Display upcoming weather forecast slots for the current or specified biome. |
| `/weatherui` | `d8.weather.admin` | Open the DAY8 Minimal Dark Admin Weather Control Panel. |

## Server Exports

Designed for RP frameworks (`orp-phone`, `orp-electrician`, `orp-railways`, admin panels):

```lua
local cur = exports['d8-weather']:GetCurrentWeather('pine_forest')
local forecast = exports['d8-weather']:GetForecast('desert')
local wind = exports['d8-weather']:GetWindAtPos(120, 65, -300)
local ok, ev = exports['d8-weather']:StartWeatherEvent('tornado', { biome = 'pine_forest' })
exports['d8-weather']:StopWeatherEvent(ev and ev.id or 'all')
local active = exports['d8-weather']:GetActiveEvents()
local turbines = exports['d8-weather']:GetWindTurbines()
local mode = exports['d8-weather']:GetPowerIntegrationMode() -- 'day8' | 'vanilla' | 'off'
-- A white Christmas: snowfall in waves in every biome (no rain, a winter temperature: Config.SnowCover.ChristmasTempF, 28 °F by default; temp = false keeps each biome's own) and snow
-- on the ground everywhere. false puts everything back; safe to call twice; undone by itself when `owner` stops.
exports['d8-weather']:WhiteChristmas(true, { biomes = nil, heavy = 0.6, amount = 1, melt = 120, temp = nil, owner = 'd8-christmas' })
exports['d8-weather']:SetSnowCover(0.8, { melt = 60, owner = 'my-event' })  -- at least this much snow on the ground; 0 = off
exports['d8-weather']:Aurora(true, { owner = 'd8-christmas' })              -- northern lights in every biome at night; false = off
exports['d8-weather']:SetWhiteChristmas(true, { amount = 1, melt = 120 })  -- only the snow on the ground, no snowfall
local white = exports['d8-weather']:IsWhiteChristmas()
local snow = exports['d8-weather']:GetSnowCover()  -- { settings, whiteChristmas, christmas = { whiteChristmas, biomes, heavy, cover, aurora, owner } }
exports['d8-weather']:SetSnowCoverMode('winter')    -- 'weather' | 'winter' | 'off', until the resource restarts
```

## Server Events

| Event | Payload |
| --- | --- |
| `d8-weather:weatherStateChanged` | `(biome, { preset, precip, phenomena, weather, worldTime })` |
| `d8-weather:eventStarted` | `(eventRecord)` |
| `d8-weather:eventEnded` | `(eventRecord)` |
| `d8-weather:hordeFogWave` | `({ eventId, biome, wave, spawnZombies, players })` |
| `d8-weather:turbineOutputChanged` | `({ id, blockName, pos, watts, previousWatts, windSpeed, skyExposure })` |

## Known limits

- This is an alpha version: please report what goes wrong on the [forum](https://day8.steelhullstudio.nl/forum/).
- In rain, the effects on the screen use about two thirds of one processor core at 2560x1440. `UI.EnableOverlays = false` in `config.lua` switches them off.
- Without a model of your own the tornado is drawn as a tall grey column. Set one in `Config.Assets`.

## License

MIT — Copyright (c) 2026 Steel Hull Studio.
