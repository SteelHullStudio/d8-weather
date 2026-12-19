-- Content API definitions for d8-weather.
-- Runs once at server start to register wind turbine components, 3 tiers of placeable
-- wind turbine blocks, Insulated Weather Liner T1/T2/T3 armor mods, and environmental buffs.
-- Recipes, loot and trader entries are registered live via server/economy.lua (direct layer).

local assets = (Config and Config.Assets) or {}

-- =============================================================================
-- Wind Turbine Components
-- =============================================================================
Item('d8weatherTurbineBlades', {
    extends = 'resourceMechanicalParts',
    name = 'Wind Turbine Blades',
    description = 'Balanced aerodynamic rotor blades used to assemble makeshift, standard, and large wind turbines.',
    tags = 'd8weather,d8weatherTurbinePart',
    properties = {
        Stacknumber = 10,
        EconomicValue = 280,
        SellableToTrader = true,
    },
})

Item('d8weatherTurbineMast', {
    extends = 'resourceForgedIron',
    name = 'Wind Turbine Support Mast',
    description = 'A reinforced tubular steel mast that elevates a wind turbine nacelle into cleaner airflow.',
    tags = 'd8weather,d8weatherTurbinePart',
    properties = {
        Stacknumber = 10,
        EconomicValue = 340,
        SellableToTrader = true,
    },
})

-- =============================================================================
-- Wind Turbine Placeable Blocks (3 Tiers, extending vanilla generatorbank)
-- =============================================================================
local function buildTurbineProps(maxDamage, maxPower, econValue, customModel)
    local props = {
        MaxDamage = maxDamage,
        MaxPower = maxPower,
        Stacknumber = 5,
        EconomicValue = econValue,
        CanPickup = true,
        SellableToTrader = true,
    }
    if type(customModel) == 'string' and customModel ~= '' then
        props.Model = customModel
    end
    return props
end

Block('d8weatherWindTurbineMakeshift', {
    extends = 'generatorbank',
    name = 'Makeshift Wind Turbine',
    description = 'A scrap-built wind generator delivering up to 150 W depending on local wind speed and sky exposure. Integrates with the Day8 Power Grid or falls back to vanilla generator mode.',
    tags = 'd8weather,d8weatherTurbine,power',
    properties = buildTurbineProps(1200, 150, 950, assets.TurbineMakeshiftModel),
})

Block('d8weatherWindTurbineStandard', {
    extends = 'generatorbank',
    name = 'Standard Wind Turbine',
    description = 'A medium-duty wind turbine delivering up to 450 W day and night based on wind speed and altitude. Integrates with the Day8 Power Grid or falls back to vanilla generator mode.',
    tags = 'd8weather,d8weatherTurbine,power',
    properties = buildTurbineProps(2400, 450, 2400, assets.TurbineStandardModel),
})

Block('d8weatherWindTurbineLarge', {
    extends = 'generatorbank',
    name = 'Large Wind Turbine',
    description = 'An industrial high-capacity wind turbine delivering up to 1200 W in strong winds. Integrates with the Day8 Power Grid or falls back to vanilla generator mode.',
    tags = 'd8weather,d8weatherTurbine,power',
    properties = buildTurbineProps(4000, 1200, 5600, assets.TurbineLargeModel),
})

-- =============================================================================
-- Insulated Weather Liner Armor Mods (T1 / T2 / T3)
-- =============================================================================
local LINER_TIERS = {
    {
        id = 'd8weatherInsulatedLinerT1',
        name = 'Insulated Weather Liner T1',
        desc = 'Basic weather-sealed armor lining that cushions against storm chill, heat, and light acid exposure (30% weather debuff reduction).',
        icon = 'modArmorInsulatedLinerT1',
        coldResist = '10',
        heatResist = '10',
        value = '420',
    },
    {
        id = 'd8weatherInsulatedLinerT2',
        name = 'Insulated Weather Liner T2',
        desc = 'Reinforced thermal and chemical barrier lining for severe blizzards, sandstorms, and acid rain (60% weather debuff reduction).',
        icon = 'modArmorInsulatedLinerT2',
        coldResist = '20',
        heatResist = '20',
        value = '1150',
    },
    {
        id = 'd8weatherInsulatedLinerT3',
        name = 'Insulated Weather Liner T3',
        desc = 'All-weather expedition lining providing near-complete insulation from extreme cold, desert heat, and toxic precipitation (90% weather debuff reduction).',
        icon = 'modArmorInsulatedLinerT3',
        coldResist = '35',
        heatResist = '35',
        value = '2600',
    },
}

local linerNodes = {}
for _, tier in ipairs(LINER_TIERS) do
    Text(tier.id, tier.name)
    Text(tier.id .. 'Desc', tier.desc)
    linerNodes[#linerNodes + 1] = {
        'item_modifier',
        name = tier.id,
        installable_tags = 'armor',
        modifier_tags = 'd8weatherLiner',
        blocked_tags = 'noMods',
        type = 'attachment',
        { 'property', name = 'CustomIcon', value = tier.icon },
        { 'property', name = 'Stacknumber', value = '1' },
        { 'property', name = 'EconomicValue', value = tier.value },
        { 'property', name = 'SellableToTrader', value = 'true' },
        { 'property', name = 'Group', value = 'Mods' },
        {
            'effect_group',
            tiered = 'false',
            { 'passive_effect', name = 'HypothermalResist', operation = 'base_add', value = tier.coldResist },
            { 'passive_effect', name = 'HyperthermalResist', operation = 'base_add', value = tier.heatResist },
        },
    }
end

PatchXml('item_modifiers.xml', 'append', '/item_modifiers', linerNodes)

-- =============================================================================
-- Environmental Survival Buffs
-- =============================================================================
local WEATHER_BUFFS = {
    {
        id = 'd8weatherStormChill',
        name = 'Storm Chill',
        desc = 'Exposed to driving rain and wind. Seek shelter under a roof or equip an Insulated Weather Liner.',
        icon = 'ui_game_symbol_cold',
        color = '130,175,215',
    },
    {
        id = 'd8weatherBlizzardFrost',
        name = 'Blizzard Exposure',
        desc = 'Freezing blizzard winds are draining your stamina and slowing movement. Find shelter immediately.',
        icon = 'ui_game_symbol_cold',
        color = '165,210,245',
    },
    {
        id = 'd8weatherAcidBurn',
        name = 'Acid Rain Exposure',
        desc = 'Corrosive precipitation is burning exposed skin. Take cover under a solid roof.',
        icon = 'ui_game_symbol_radiation',
        color = '143,207,60',
    },
    {
        id = 'd8weatherHeatStroke',
        name = 'Desert Heat Stress',
        desc = 'Extreme desert heat and hot gusts are sapping your endurance. Cool down in the shade.',
        icon = 'ui_game_symbol_hot',
        color = '227,86,26',
    },
}

local buffNodes = {}
for _, b in ipairs(WEATHER_BUFFS) do
    Text(b.id, b.name)
    Text(b.id .. 'Desc', b.desc)
    buffNodes[#buffNodes + 1] = {
        'buff',
        name = b.id,
        name_key = b.id,
        description_key = b.id .. 'Desc',
        icon = b.icon,
        icon_color = b.color,
        { 'stack_type', value = 'replace' },
        { 'duration', value = '12' },
    }
end

PatchXml('buffs.xml', 'append', '/buffs', buffNodes)
