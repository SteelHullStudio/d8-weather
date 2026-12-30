-- d8-weather default configuration.
-- On first server start, Day8Core copies this file to config.lua.
-- Edit config.lua and run `day8 restart d8-weather` to apply runtime changes live.
-- Note: changes to Content API items/blocks/mods require a server restart.

Config = {
    -- Master switch for runtime weather/atmosphere/event loops.
    Enabled = true,

    -- Print verbose diagnostic logs to the server console.
    Debug = false,

    -- ACE permission required for admin weather commands and /weatherui.
    AdminAce = 'd8.weather.admin',

    -- Persist placed wind turbines to Day8 resource KVP storage.
    EnablePersistence = true,

    -- =========================================================================
    -- Atmosphere & Environment (A31)
    -- =========================================================================
    Atmosphere = {
        -- Enable server-synced atmosphere overrides and client indoor fog reduction.
        Enabled = true,
        -- A base haze that is always there (0.0 .. 1.0). false: the game's own fog, thicker in foggy weather.
        FogDensity = false,
        -- Indoor fog reduction factor when a player is under a roof (0.0 = clear indoors, 1.0 = no reduction).
        IndoorFogFactor = 0.22,
        -- Sun and moon atmospheric glow multipliers (0.0 .. 3.0).
        SunGlow = 1.05,
        MoonGlow = 1.15,
        -- How far players see, in metres, in every weather. false: as far as their own settings show (the game's far land).
        ViewDistance = false,
        -- Cloud coverage floor (0.0 .. 1.0).
        CloudCoverage = 0.35,
        -- Optional per-biome spectrum overrides (e.g. 'PineForest', 'Desert', 'Snow', 'BurntForest', 'Wasteland', 'BloodMoon').
        BiomeSpectrum = {
            pine_forest = nil,
            desert = nil,
            snow = nil,
            burnt_forest = nil,
            wasteland = nil,
        },
    },

    -- =========================================================================
    -- Precipitation & Local Weather Effects
    -- =========================================================================
    Precipitation = {
        -- Enable procedural NUI/audio precipitation overlays (rain droplets, frost, dust, ash).
        Enabled = true,
        -- Render rain droplets on screen even while seated inside a vehicle.
        RainDropletsInVehicles = true,
        -- Enable rain, snow/blizzard, hail, toxic/acid rain, ashfall, and desert sandstorm states.
        EnableRain = true,
        EnableSnowBlizzard = true,
        EnableHail = true,
        EnableAcidRain = true,
        EnableAshfall = true,
        EnableSandstorm = true,
        -- Play positional 3D weather ambience with indoor damping.
        EnableAmbienceAudio = true,
        -- Master volume for positional weather ambience (0.0 .. 1.5).
        AmbienceVolume = 0.65,
        -- Indoor audio damping (0.0 = muted indoors, 1.0 = full volume).
        IndoorAudioDamp = 0.35,
    },

    -- =========================================================================
    -- Snow on the ground (needs a Day8Core with SetSnowCover; an older one shows none)
    -- =========================================================================
    SnowCover = {
        -- Snow lies on everything that faces up under the open sky: ground, roofs, vehicles, branches. Never indoors.
        Enabled = true,
        -- 'weather': grows while it snows and melts when it is warmer than MeltAboveF.
        -- 'winter':  a fixed winter, WinterAmount everywhere whatever the weather (snowfall still adds to it).
        -- 'off':     no snow on the ground.
        Mode = 'weather',
        -- The snow biome is always white (at least SnowBiomeAmount), also in 'weather'.
        AlwaysInSnowBiome = true,
        SnowBiomeAmount = 0.85,
        -- How white a fixed winter is (0.0 .. 1.0).
        WinterAmount = 1.0,
        -- Minutes of full snowfall from bare ground to white (light snowfall takes longer).
        GrowMinutes = 10,
        -- Minutes to melt away all of it just above freezing (faster the warmer it is).
        MeltMinutes = 25,
        -- Warmer than this (°F) the snow melts (32 °F = 0 °C), in MeltMinutes; not in the snow biome, a fixed winter or
        -- a white Christmas.
        MeltAboveF = 32,
        -- The temperature (°F) in every biome during a white Christmas, shown and felt: snow at 27 °C looks wrong.
        -- 28 °F = -2 °C, cold enough for snow, mild enough not to freeze in ordinary clothes. false = each biome keeps its own.
        ChristmasTempF = 28,
        -- Ice glints in the sun and under lamps (0.0 none .. 2.0 much). From close by they are little squares, so they are off.
        Glints = 0.0,
        -- Footprints: the sole of a shoe, a bare foot, paws and tyres. Fresh snow fills them and thaw takes them.
        Footprints = true,
        -- Minutes a print stays when nothing falls. 0 = as long as the snow lies.
        FootprintMinutes = 0,
        -- How many prints each player's game keeps (100 .. 8000), the oldest goes first.
        FootprintMax = 3000,
        -- Big slow flakes that stay outside (they do not fall through roofs), many and fast in a blizzard.
        Flakes = true,
        FlakeSize = 1.0,
    },

    Winter = {
        -- Breath in the cold on the heads of players nearby (also on a white Christmas in a warm biome).
        Breath = true,
        BreathBelowF = 40,
        -- Soft crunching steps outside where snow lies (at least StepsAbove of SnowCover), for this player and those near.
        SnowSteps = true,
        -- 0.0 .. 1.0 for a run; a walk is about half of it, sneaking less. 0 = only the game's own steps.
        StepVolume = 0.55,
        StepsAbove = 0.3,
        -- Metres away you still hear somebody else's.
        StepDistance = 12,
    },

    Warmth = {
        -- No snow round fires near the player: bare ground within half the radius, a wet edge (Day8Core 0.7.239+;
        -- campfires and forges only while they burn from 0.7.240, before that also when they are out).
        Enabled = true,
        -- Metres round the player to look for fires, at most this many, a look every this many seconds.
        Reach = 80,
        Max = 64,
        EverySeconds = 5,
        -- 0..1: 1 = bare ground in the middle.
        Strength = 1.0,
        -- Always warm: block name (blocks.xml) = radius in metres.
        Blocks = {
            burningBarrel = 3.0, burningBarrelPlayer = 3.0, cntWoodBurningStove = 2.0,
            wallTorchLight = 1.2, wallTorchLightPlayer = 1.2, torchWallHolder = 1.2,
            emberPileFireplaceLogsLightPOI = 2.0, emberPileLightPOI1 = 2.0, emberPileLightPOI2 = 2.0,
        },
        -- Your own blocks on top of those (name = radius), e.g. from another mod.
        ExtraBlocks = {},
        -- Warm only while they burn: workstation name = radius; any other burning workstation gets WorkstationRadius.
        Workstations = { campfire = 3.0, forge = 3.5 },
        WorkstationRadius = 2.0,
    },

    -- =========================================================================
    -- Sky & Atmospheric Phenomena
    -- =========================================================================
    Phenomena = {
        -- Aurora borealis in the night sky in snow and pine_forest biomes when skies are clear (needs Day8Core 0.7.186).
        EnableAurora = true,
        -- Rainbows appearing briefly after rain clears during daylight hours.
        EnableRainbows = true,
        -- Duration (seconds) a rainbow remains visible after rain ends.
        RainbowDurationSec = 180,
        -- Heat mirage shimmer in the desert biome during midday high temperatures.
        EnableHeatMirage = true,
        -- Hour window (24h game time) for aurora borealis.
        AuroraStartHour = 22,
        AuroraEndHour = 4,
        -- Hour window (24h game time) for desert heat mirage.
        MirageStartHour = 11,
        MirageEndHour = 16,
    },

    -- =========================================================================
    -- Natural Disasters & Dynamic Weather Events
    -- =========================================================================
    Events = {
        -- Maximum number of simultaneous active natural disaster events.
        MaxConcurrentEvents = 2,
        -- Disasters that come by themselves: set AutoSpawn = true for a kind below. Each kind then gets its
        -- ChancePerDay, spread over the game hours. Never during a blood moon or with nobody online.
        -- Quiet time (seconds) after an automatic disaster before the next one may come.
        AutoEventCooldownSec = 900,
        -- No automatic disasters in the first days of a world (days 1 up to this one).
        AutoFirstDays = 3,
        -- Seconds of warning to every player before an automatic disaster (0 = no warning, it starts at once).
        WarnSeconds = 90,

        -- Thunderstorms & Lightning strikes during storms.
        Thunderstorm = {
            Enabled = true,
            -- Average seconds between random lightning strikes near players in stormy biomes.
            StrikeIntervalSec = 28,
            -- Distance band (metres) from a player for random strikes.
            MinDistance = 35.0,
            MaxDistance = 160.0,
            -- Direct strike damage (0 disables damage; respects protected areas).
            Damage = 45.0,
            -- Fire/scorch radius in metres (0 disables fire).
            FireRadius = 2.5,
            -- Respect Day8 protected areas, land claims, and trader zones.
            RespectProtection = true,
        },

        -- Moving Tornado vortex event.
        Tornado = {
            Enabled = true,
            -- Enable automatic random tornado spawning (admins can still trigger via /weatherevent tornado).
            AutoSpawn = false,
            -- Chance per game day while AutoSpawn is on (0.0 .. 1.0).
            ChancePerDay = 0.1,
            -- Default duration (seconds).
            DurationSec = 150,
            -- Forward travel speed (metres per second).
            SpeedMps = 6.5,
            -- Core funnel radius (metres) and outer suction pull radius (metres).
            FunnelRadius = 12.0,
            PullRadius = 52.0,
            -- Peak vortex pull impulse applied via ApplyForceToEntity.
            PullForce = 9.5,
            -- Camera shake radius and peak intensity.
            ShakeRadius = 110.0,
            ShakeIntensity = 0.85,
            -- Optional block damage along the funnel path.
            DamageBlocks = true,
            BlockDamage = 180,
            BlockDamageRadius = 7.0,
            -- Always skip Day8 protected areas, land claims, and trader areas.
            RespectProtection = true,
            -- Roar sound name (or custom sound).
            RoarSound = 'weather_wind_strong',
        },

        -- Seismic Earthquake event.
        Earthquake = {
            Enabled = true,
            -- Enable automatic random earthquakes (admins can still trigger via /weatherevent earthquake).
            AutoSpawn = false,
            -- Chance per game day while AutoSpawn is on (0.0 .. 1.0).
            ChancePerDay = 0.08,
            -- Default duration (seconds).
            DurationSec = 40,
            -- Epicentre shake radius in metres.
            Radius = 350.0,
            -- Peak camera shake intensity (0.1 .. 2.0) and camera roll tilt in degrees.
            MaxIntensity = 1.15,
            MaxCameraRoll = 5.5,
            -- Optional structural block damage near the epicentre.
            DamageBlocks = false,
            BlockDamage = 120,
            BlockDamageRadius = 14.0,
            RespectProtection = true,
            RumbleSound = 'weather_thunder',
        },

        -- Eerie Horde Fog event (toggle off for peaceful/RP servers).
        HordeFog = {
            Enabled = true,
            -- Automatic spawning disabled by default so peaceful/RP servers are not surprised.
            AutoSpawn = false,
            -- Chance per game day while AutoSpawn is on (0.0 .. 1.0).
            ChancePerDay = 0.15,
            -- Default duration (seconds).
            DurationSec = 240,
            -- Dense fog density and reduced view distance during Horde Fog.
            FogDensity = 0.92,
            ViewDistance = 65.0,
            -- Seconds between eerie wave pulses (emits d8-weather:hordeFogWave).
            WaveIntervalSec = 35,
            -- Whether to trigger zombie spawns if an entity spawner is enabled (set false for peaceful/RP).
            SpawnZombies = false,
            -- Sound cue played in the fog around players.
            AmbienceSound = 'weather_wind_strong',
        },

        -- Vehicle crosswind gusts during high wind speeds.
        VehicleCrosswind = {
            Enabled = true,
            -- Minimum wind speed (m/s) before vehicles feel lateral crosswind gusts.
            MinWindSpeed = 12.0,
            -- Impulse multiplier applied via ApplyForceToEntity.
            ForceScale = 0.22,
            -- Extra multiplier during wind gusts.
            GustMultiplier = 1.45,
            -- Update interval in milliseconds.
            IntervalMs = 500,
        },
    },

    -- =========================================================================
    -- Survival Exposure & Shelter Mechanics
    -- =========================================================================
    Survival = {
        -- Enable shelter/exposure weather debuffs (toggle off for purely visual weather).
        Enabled = true,
        -- Evaluation interval per player (milliseconds).
        CheckIntervalMs = 4000,
        -- Sky exposure below this threshold (0..1) counts as sheltered.
        ShelteredExposureThreshold = 0.25,
        -- Enable individual environmental hazards.
        EnableStormChill = true,
        EnableBlizzardFrost = true,
        EnableAcidBurn = true,
        EnableHeatStroke = true,
        -- Damage per survival tick during exposed acid rain (0 = stat/buff debuff only).
        AcidTickDamage = 2.0,
        -- Weather debuff reduction per Insulated Liner tier (0.0 .. 1.0).
        LinerReduction = {
            T1 = 0.30,
            T2 = 0.60,
            T3 = 0.90,
        },
    },

    -- =========================================================================
    -- Dynamic Wind Turbines (A16 Power Grid + Vanilla Fallback)
    -- =========================================================================
    WindTurbines = {
        Enabled = true,
        -- Power integration mode: 'auto' (uses GetPowerMode()), 'day8', 'vanilla', or 'off'.
        PowerMode = 'auto',
        -- How often (ms) turbines sample wind speed and update Day8 Power Grid watt output.
        UpdateIntervalMs = 5000,
        -- Minimum sky exposure (0..1) required for unobstructed wind capture.
        MinSkyExposure = 0.35,
        -- Optional child object names for custom turbine bundles (animated when present).
        RotorChildName = 'Rotor',
        NacelleChildName = 'Nacelle',
        -- Turbine tier definitions (cut-in speed, rated speed, max watt output).
        Tiers = {
            d8weatherWindTurbineMakeshift = {
                label = 'Makeshift Wind Turbine',
                ratedWatts = 150,
                cutInSpeed = 2.5,
                ratedSpeed = 14.0,
                merit = 0,
                level = 0,
            },
            d8weatherWindTurbineStandard = {
                label = 'Standard Wind Turbine',
                ratedWatts = 450,
                cutInSpeed = 3.0,
                ratedSpeed = 16.0,
                merit = 0,
                level = 0,
            },
            d8weatherWindTurbineLarge = {
                label = 'Large Wind Turbine',
                ratedWatts = 1200,
                cutInSpeed = 3.5,
                ratedSpeed = 18.0,
                merit = 0,
                level = 1,
            },
        },
    },

    -- =========================================================================
    -- Economy (Direct Layer: Recipes, Loot, Traders)
    -- =========================================================================
    Economy = {
        EnableRecipes = true,
        EnableLoot = true,
        EnableTraders = true,
        -- Loot groups where insulated liners & turbine parts may appear.
        -- A group that gives everything in it (count="all" in the game's loot.xml, as groupGarage) needs force_prob = true:
        -- then prob is the chance per box; without it the parts are in every box.
        LootGroups = {
            { group = 'groupWorkingStiffs01', prob = 0.08 },
            { group = 'groupGarage', prob = 0.07, force_prob = true },
            { group = 'groupAutomotive', prob = 0.06 },
        },
        -- Trader item groups where liners & turbine parts may appear.
        TraderGroups = {
            { group = 'generalResources', prob = 0.14 },
            { group = 'groupVehicles', prob = 0.18 },
        },
    },

    -- =========================================================================
    -- Client HUD & Overlays (DAY8 Minimal Dark)
    -- =========================================================================
    UI = {
        -- Show the compact Minimal Dark weather HUD badge on the client.
        ShowHudBadge = true,
        -- Where the badge sits: 'right' (the right edge, below the middle: nothing of the game's own HUD is there),
        -- 'top-center' (under the compass; the health bar of what you aim at and notices come there too), 'top-left' or
        -- 'top-right' (below the game's biome box). The temperature is the one the game shows at the player.
        HudPosition = 'right',
        -- Enable procedural screen weather overlays (rain droplets, frost, sandstorm).
        EnableOverlays = true,
        -- Master overlay opacity scale (0.0 .. 1.0).
        OverlayOpacity = 0.85,
        -- Frames a second for falling rain, snow, hail, sand and ash on the screen overlay (15 .. 60). 30 costs half
        -- the CPU of 60; things fall exactly as fast either way.
        PrecipitationFps = 30,
        -- Maximum camera roll (degrees) in heavy wind gusts.
        MaxGustCameraRoll = 2.2,
        -- Number of forecast slots shown in /weatherforecast and the admin panel.
        ForecastSlots = 5,
    },

    -- =========================================================================
    -- Optional Custom Asset Bundle Hooks (zero bundles required out of the box)
    -- =========================================================================
    Assets = {
        -- Example: 'data/d8weather_vfx.unity3d?TornadoFunnel'
        TornadoFunnelModel = nil,
        -- Example: 'data/d8weather_turbines.unity3d?Turbine_Makeshift'
        TurbineMakeshiftModel = nil,
        TurbineStandardModel = nil,
        TurbineLargeModel = nil,
    },
}
