-- Fires keep the snow away: burning barrels, torches and embers (always), campfires and forges (while they burn) near
-- the player become warm places for Day8Core's SetSnowWarmSpots: bare ground round them, a wet edge.
-- No scan every frame: one look every Config.Warmth.EverySeconds while snow lies, the two kinds of look on turns, and the
-- list is sent only when it changed. On a Day8 without these natives nothing happens; without GetBurningBlocks
-- (Day8Core before 0.7.240) campfires and forges count also when they are out.

ClientWarmth = { set = nil, sent = nil, names = nil, blocks = {}, burning = {}, turn = 0 }

local findBlocks = rawget(_G, 'GetBlocksNamed')
local findBurning = rawget(_G, 'GetBurningBlocks')
local setWarm = rawget(_G, 'SetSnowWarmSpots')

function ClientWarmth.Settings(snap)
    if type(snap) ~= 'table' then return end
    ClientWarmth.set = D8Weather.WarmthSettings(snap.warmth)
    ClientWarmth.names = D8Weather.WarmNames(ClientWarmth.set, findBurning ~= nil)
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
            wait = set.Every * 500           -- two kinds of look on turns: each comes round every EverySeconds
            ClientWarmth.turn = ClientWarmth.turn + 1
            if ClientWarmth.turn % 2 == 1 or not findBurning then
                local ok, list, ready = pcall(findBlocks, ClientWarmth.names, set.Reach)
                if ok and type(list) == 'table' then ClientWarmth.blocks = list end
                if ok and not ready then wait = 1000 end
            else
                local ok, list = pcall(findBurning, set.Reach)
                if ok and type(list) == 'table' then ClientWarmth.burning = list end
            end
            local spots = D8Weather.WarmSpots(ClientWarmth.blocks, ClientWarmth.burning, set)
            local key = D8Weather.WarmKey(spots)
            if key ~= ClientWarmth.sent then
                ClientWarmth.sent = key
                pcall(setWarm, spots)
            end
        end
        Wait(wait)
    end
end)
