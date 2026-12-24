-- Fires keep the snow away: burning barrels, campfires, forges, torches near the player become warm places for
-- Day8Core's SetSnowWarmSpots (bare ground round them, a wet edge). Found with GetBlocksNamed, every few seconds while
-- snow lies. On a Day8 without these natives nothing happens.

ClientWarmth = { set = nil, sent = nil, names = nil }

local findBlocks = rawget(_G, 'GetBlocksNamed')
local setWarm = rawget(_G, 'SetSnowWarmSpots')

function ClientWarmth.Settings(snap)
    if type(snap) ~= 'table' then return end
    ClientWarmth.set = D8Weather.WarmthSettings(snap.warmth)
    local names = {}
    for name in pairs(ClientWarmth.set.Blocks) do names[#names + 1] = name end
    table.sort(names)
    ClientWarmth.names = names
end

local function clear()
    if ClientWarmth.sent and setWarm then pcall(setWarm, nil) end
    ClientWarmth.sent = nil
end

CreateThread(function()
    while true do
        local set = ClientWarmth.set
        local wait = 5000
        if not set or not set.Enabled or not findBlocks or not setWarm or (ClientSnow.shown or 0) <= 0 then
            clear()
        else
            local ok, list, ready = pcall(findBlocks, ClientWarmth.names, set.Reach)
            if ok and type(list) == 'table' then
                local spots = D8Weather.WarmSpots(list, set)
                local key = D8Weather.WarmKey(spots)
                if key ~= ClientWarmth.sent then
                    ClientWarmth.sent = key
                    pcall(setWarm, spots)
                end
                if not ready then wait = 1000 end
            end
        end
        Wait(wait)
    end
end)
