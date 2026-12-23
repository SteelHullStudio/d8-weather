-- Direct-layer economy registration for d8-weather:
-- crafting recipes, loot groups, and trader stock (all toggleable live via config.lua).

local RECIPES = {
    -- Wind turbine components
    {
        item = D8Weather.Items.TurbineBlades,
        count = 1,
        craft_area = 'workbench',
        craft_time = 25,
        ingredients = {
            resourceForgedIron = 8,
            resourceScrapPolymers = 12,
            resourceMechanicalParts = 4,
            resourceDuctTape = 2,
        },
    },
    {
        item = D8Weather.Items.TurbineMast,
        count = 1,
        craft_area = 'workbench',
        craft_time = 25,
        ingredients = {
            resourceForgedIron = 12,
            resourceMetalPipe = 8,
            resourceConcreteMix = 10,
        },
    },

    -- Wind turbine blocks (3 tiers)
    {
        item = D8Weather.Blocks.TurbineMakeshift,
        count = 1,
        craft_area = 'workbench',
        craft_time = 45,
        ingredients = {
            d8weatherTurbineBlades = 1,
            d8weatherTurbineMast = 1,
            resourceWood = 16,
            resourceMechanicalParts = 8,
            resourceElectricParts = 10,
        },
    },
    {
        item = D8Weather.Blocks.TurbineStandard,
        count = 1,
        craft_area = 'workbench',
        craft_time = 75,
        ingredients = {
            d8weatherTurbineBlades = 2,
            d8weatherTurbineMast = 2,
            resourceForgedIron = 24,
            resourceMechanicalParts = 16,
            resourceElectricParts = 20,
            resourceSpring = 4,
            resourceOil = 4,
        },
    },
    {
        item = D8Weather.Blocks.TurbineLarge,
        count = 1,
        craft_area = 'workbench',
        craft_time = 120,
        ingredients = {
            d8weatherTurbineBlades = 3,
            d8weatherTurbineMast = 3,
            resourceForgedSteel = 30,
            resourceMechanicalParts = 28,
            resourceElectricParts = 36,
            resourceSpring = 8,
            resourceOil = 8,
        },
    },

    -- Insulated Weather Liners (T1 / T2 / T3)
    {
        item = D8Weather.Mods.LinerT1,
        count = 1,
        craft_area = 'workbench',
        craft_time = 20,
        ingredients = {
            resourceCloth = 16,
            resourceLeather = 6,
            resourceDuctTape = 4,
            resourceSewingKit = 1,
        },
    },
    {
        item = D8Weather.Mods.LinerT2,
        count = 1,
        craft_area = 'workbench',
        craft_time = 35,
        ingredients = {
            d8weatherInsulatedLinerT1 = 1,
            resourceLeather = 12,
            resourceScrapPolymers = 14,
            resourceDuctTape = 6,
            resourceSewingKit = 2,
        },
    },
    {
        item = D8Weather.Mods.LinerT3,
        count = 1,
        craft_area = 'workbench',
        craft_time = 55,
        ingredients = {
            d8weatherInsulatedLinerT2 = 1,
            resourceScrapPolymers = 24,
            resourceForgedSteel = 6,
            resourceDuctTape = 10,
            resourceSewingKit = 3,
        },
    },
}

function WeatherInitEconomy()
    local econ = Config.Economy or {}

    if econ.EnableRecipes ~= false then
        local okCount = 0
        for _, r in ipairs(RECIPES) do
            local ok, err = RegisterRecipe(r.item, {
                count = r.count,
                craft_area = r.craft_area,
                craft_time = r.craft_time,
                ingredients = r.ingredients,
            })
            if ok then
                okCount = okCount + 1
            else
                WeatherLog(('Recipe skipped for %s: %s'):format(r.item, tostring(err)))
            end
        end
        WeatherLog(('Registered %d/%d crafting recipes.'):format(okCount, #RECIPES))
    end

    if econ.EnableLoot ~= false and type(econ.LootGroups) == 'table' then
        local added = 0
        for _, entry in ipairs(econ.LootGroups) do
            local prob = entry.prob or 0.07
            -- A config.lua from before 0.1.10: garages were called groupGarageStorage there (the game has no such group), and
            -- groupGarage gives everything in it, so without force_prob every box would hold every part.
            local group, force = entry.group, entry.force_prob
            if group == 'groupGarageStorage' then group = 'groupGarage' end
            if group == 'groupGarage' and force == nil then force = true end
            local ok, err = EditLootGroup(group, {
                items = {
                    { item = D8Weather.Items.TurbineBlades, count = '1', prob = prob, force_prob = force },
                    { item = D8Weather.Items.TurbineMast, count = '1', prob = prob, force_prob = force },
                    { item = D8Weather.Mods.LinerT1, count = '1', prob = prob, force_prob = force },
                    { item = D8Weather.Mods.LinerT2, count = '1', prob = prob * 0.5, force_prob = force },
                    { item = D8Weather.Mods.LinerT3, count = '1', prob = prob * 0.2, force_prob = force },
                },
            })
            if ok then
                added = added + 1
            else
                WeatherLog(('Loot group %s skipped: %s'):format(tostring(entry.group), tostring(err)))
            end
        end
        WeatherLog(('Registered weather gear in %d loot groups.'):format(added))
    end

    if econ.EnableTraders ~= false and type(econ.TraderGroups) == 'table' then
        local added = 0
        for _, entry in ipairs(econ.TraderGroups) do
            local prob = entry.prob or 0.14
            local ok, err = EditTraderItemGroup(entry.group, {
                items = {
                    { item = D8Weather.Items.TurbineBlades, count = '1,2', prob = prob },
                    { item = D8Weather.Items.TurbineMast, count = '1,2', prob = prob },
                    { item = D8Weather.Mods.LinerT1, count = '1', prob = prob },
                    { item = D8Weather.Mods.LinerT2, count = '1', prob = prob * 0.6 },
                    { item = D8Weather.Mods.LinerT3, count = '1', prob = prob * 0.25 },
                    { item = D8Weather.Blocks.TurbineMakeshift, count = '1', prob = prob * 0.45 },
                },
            })
            if ok then
                added = added + 1
            else
                WeatherLog(('Trader group %s skipped: %s'):format(tostring(entry.group), tostring(err)))
            end
        end
        WeatherLog(('Registered weather gear in %d trader groups.'):format(added))
    end
end
