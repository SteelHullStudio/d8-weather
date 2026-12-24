-- Winter in this player's game: breath in the cold on the heads of players nearby, and soft crunching steps in snow
-- (the player's own and those of players nearby). Settings come with the weather snapshot (Config.Winter); the main
-- loop says how cold it is. Nothing is sent to the server.

ClientWinter = { set = nil, temp = nil, me = {}, others = {}, breath = {}, nextStep = 1, lookAt = 0 }

local STEP_FILES = { 'audio/snow_step_1.ogg', 'audio/snow_step_2.ogg', 'audio/snow_step_3.ogg', 'audio/snow_step_4.ogg' }
local BREATH = 'game:ParticleEffects/p_breath_thirdperson.prefab'
local STEP_LENGTH = 0.9
local NEAR = 15          -- metres: players this near crunch and breathe
local MAX_OTHERS = 6

local createStream = rawget(_G, 'CreateAudioStream')
local nearby = rawget(_G, 'GetNearbyEntities')

function ClientWinter.Settings(snap)
    if type(snap) ~= 'table' then return end
    ClientWinter.set = D8Weather.WinterSettings(snap.winter)
end

--- The temperature the game shows at the player (°F), from the main loop.
function ClientWinter.Look(temp)
    ClientWinter.temp = temp
end

local function snowUnderFoot(x, y, z)
    local set = ClientWinter.set
    if not set or not set.SnowSteps or not createStream then return false end
    if (ClientSnow.shown or 0) < set.StepsAbove then return false end
    return (GetSkyExposure(x, y + 1.0, z) or 0) > 0.5
end

local function crunch(x, y, z, entity, volume)
    local i = ClientWinter.nextStep
    ClientWinter.nextStep = i % #STEP_FILES + 1
    local opts = { url = STEP_FILES[i], volume = volume, range = 12, channel = 'ambient' }
    if entity then opts.entity = entity else opts.pos = { x = x, y = y, z = z } end
    pcall(createStream, 'snowstep' .. i, opts)
end

local function cold()
    local set = ClientWinter.set
    if not set or not set.Breath then return false end
    -- Below BreathBelowF, or on a white Christmas in a warm biome: snow on the ground and the breath belong together.
    return (ClientWinter.temp or 68) <= set.BreathBelowF or (ClientSnow.shown or 0) >= 0.6
end

local function clearBreath(id)
    local b = ClientWinter.breath[id]
    if b and b.handle then pcall(DeleteObject, b.handle) end
    ClientWinter.breath[id] = nil
end

-- A puff every few seconds on the head of a player nearby (not this player: in first person it would be inside the camera).
local function breathe(id, now)
    local b = ClientWinter.breath[id]
    if b and now < b.nextAt then return end
    if b and b.handle then pcall(DeleteObject, b.handle) end
    local c = GetEntityCoords(id)
    if not c then return end
    local ok, h = pcall(CreateObject, BREATH, c)
    if not ok or not h then ClientWinter.breath[id] = { nextAt = now + 10000 } return end
    pcall(AttachObjectToEntity, h, id, 'Head')
    ClientWinter.breath[id] = { handle = h, nextAt = now + 3200 + math.random(0, 1400) }
end

function ClientWinter.Cleanup()
    for id in pairs(ClientWinter.breath) do clearBreath(id) end
end

CreateThread(function()
    while true do
        Wait(100)
        local set = ClientWinter.set
        if set then
            local me = PlayerPedId and PlayerPedId()
            local c = me and GetEntityCoords(me)
            if c and D8Weather.StepDue(ClientWinter.me, c.x, c.y, c.z, STEP_LENGTH) and snowUnderFoot(c.x, c.y, c.z) then
                crunch(c.x, c.y, c.z, nil, set.StepVolume)
            end

            local now = GetGameTimer()
            if now - ClientWinter.lookAt >= 200 then
                ClientWinter.lookAt = now
                local seen, isCold = {}, cold()
                local list = nearby and (set.SnowSteps or set.Breath) and nearby(NEAR, 'player') or {}
                for i = 1, math.min(#list, MAX_OTHERS) do
                    local e = list[i]
                    if e.isAlive ~= false then
                        local id = e.entityId
                        seen[id] = true
                        local wk = ClientWinter.others[id] or {}
                        ClientWinter.others[id] = wk
                        if D8Weather.StepDue(wk, e.x, e.y, e.z, STEP_LENGTH) and snowUnderFoot(e.x, e.y, e.z) then
                            crunch(e.x, e.y, e.z, id, set.StepVolume * 0.8)
                        end
                        if isCold then breathe(id, now) else clearBreath(id) end
                    end
                end
                for id in pairs(ClientWinter.others) do if not seen[id] then ClientWinter.others[id] = nil end end
                for id in pairs(ClientWinter.breath) do if not seen[id] then clearBreath(id) end end
            end
        end
    end
end)
