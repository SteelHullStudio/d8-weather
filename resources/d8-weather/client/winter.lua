-- Winter in this player's game: breath in the cold on the heads of players nearby, and soft crunching steps in snow
-- (the player's own and those of players nearby). Settings come with the weather snapshot (Config.Winter); the main
-- loop says how cold it is. Nothing is sent to the server.

ClientWinter = { set = nil, temp = nil, me = {}, others = {}, breath = {}, heard = { thin = {}, deep = {} }, voice = 0, lookAt = 0 }

-- Real recordings (CREDITS.md): dry and light for a thin layer, the deeper crunch for a thick one.
local STEP_FILES = { thin = D8Weather.SnowStepFiles.thin, deep = D8Weather.SnowStepFiles.deep }
local DEEP_ABOVE = 0.6   -- how much snow lies (0..1)
local STEP_GAP = 300    -- ms: a run is not one sound a footfall but every other one, else it rattles
local VOICES = 8         -- steps that may sound at the same time
local BREATH = 'game:ParticleEffects/p_breath_thirdperson.prefab'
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
    if set.StepVolume <= 0 or (ClientSnow.shown or 0) < set.StepsAbove then return false end
    return (GetSkyExposure(x, y + 1.0, z) or 0) > 0.5
end

local function crunch(wk, now, x, y, z, entity, speed, share)
    if wk.heardAt and now - wk.heardAt < STEP_GAP then return end
    wk.heardAt = now
    local set, amount = ClientWinter.set, ClientSnow.shown or 0
    local kind = amount >= DEEP_ABOVE and 'deep' or 'thin'
    local files = STEP_FILES[kind]
    local volume = set.StepVolume * share * D8Weather.StepLoudness(speed, amount) * (0.85 + math.random() * 0.3)
    ClientWinter.voice = ClientWinter.voice % VOICES + 1
    local opts = {
        url = files[D8Weather.NextStep(ClientWinter.heard[kind], #files)],
        volume = math.min(1, volume), range = set.StepDistance, channel = 'ambient',
    }
    if entity then opts.entity = entity else opts.pos = { x = x, y = y, z = z } end
    pcall(createStream, 'snowstep' .. ClientWinter.voice, opts)
end

-- How fast somebody goes (m/s, smoothed), from where they were the last look.
local function pace(wk, x, z, now)
    if wk.px and now > wk.pt then
        local v = math.sqrt((x - wk.px) ^ 2 + (z - wk.pz) ^ 2) * 1000 / (now - wk.pt)
        if v < 15 then wk.speed = (wk.speed or v) * 0.6 + v * 0.4 end
    end
    wk.px, wk.pz, wk.pt = x, z, now
    return wk.speed or 0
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
            local now = GetGameTimer()
            if c then
                local v = pace(ClientWinter.me, c.x, c.z, now)
                if D8Weather.StepDue(ClientWinter.me, c.x, c.y, c.z, D8Weather.StepLength(v)) and snowUnderFoot(c.x, c.y, c.z) then
                    crunch(ClientWinter.me, now, c.x, c.y, c.z, nil, v, 1)
                end
            end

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
                        local v = pace(wk, e.x, e.z, now)
                        if D8Weather.StepDue(wk, e.x, e.y, e.z, D8Weather.StepLength(v)) and snowUnderFoot(e.x, e.y, e.z) then
                            crunch(wk, now, e.x, e.y, e.z, id, v, 0.8)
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
