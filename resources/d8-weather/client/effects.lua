-- Client visual, camera, audio, and local particle effects for d8-weather.
-- Handles indoor fog reduction, wind-gust camera roll, positional ambience with indoorDamp,
-- optional game particle emitters, and NUI overlay updates.

ClientEffects = {
    lastAmbienceAt = 0,
    lastParticleCheckAt = 0,
    discoveredParticles = nil,
    activeParticleHandle = nil,
    activeParticleKind = nil,
    earthquakeRollUntil = 0,
    earthquakeRollAngle = 0.0,
    lastIndoorState = nil,
    indoorFog = 1.0,
    aurora = nil,
}

-- Both values go in one call: a resource has one set of local atmosphere overrides, a new call replaces it.
local function pushAtmosphere()
    SetAtmosphereOverrides({ indoorFogFactor = ClientEffects.indoorFog or 1.0, aurora = ClientEffects.aurora or 0.0 })
end

local function discoverParticles()
    if ClientEffects.discoveredParticles ~= nil then
        return ClientEffects.discoveredParticles
    end
    local ok, list = pcall(GetGameParticles)
    local found = {}
    if ok and type(list) == 'table' then
        for _, name in ipairs(list) do
            if type(name) == 'string' then
                local low = name:lower()
                if not found.rain and low:find('rain', 1, true) then
                    found.rain = name
                elseif not found.snow and low:find('snow', 1, true) then
                    found.snow = name
                elseif not found.dust and (low:find('dust', 1, true) or low:find('sand', 1, true)) then
                    found.dust = name
                elseif not found.ash and (low:find('ash', 1, true) or low:find('ember', 1, true)) then
                    found.ash = name
                end
            end
        end
    end
    ClientEffects.discoveredParticles = found
    return found
end

function ClientEffects.CleanupParticles()
    if ClientEffects.activeParticleHandle then
        DeleteObject(ClientEffects.activeParticleHandle)
        ClientEffects.activeParticleHandle = nil
        ClientEffects.activeParticleKind = nil
    end
end

function ClientEffects.UpdateLocalParticles(pos, precip, underRoof)
    if underRoof or not pos or precip == 'none' then
        ClientEffects.CleanupParticles()
        return
    end

    local desired = nil
    if precip == 'ashfall' then
        desired = 'ash'
    elseif precip == 'sandstorm' then
        desired = 'dust'
    end

    if not desired then
        ClientEffects.CleanupParticles()
        return
    end

    local map = discoverParticles()
    local prefab = map[desired]
    if not prefab then
        ClientEffects.CleanupParticles()
        return
    end

    if ClientEffects.activeParticleKind ~= desired then
        ClientEffects.CleanupParticles()
        local handle = CreateObject('game:ParticleEffects/' .. prefab .. '.prefab', vector3(pos.x, pos.y + 3.0, pos.z), 0, {
            collision = false,
            scale = 1.0,
            networked = false,
        })
        if handle and handle ~= 0 then
            ClientEffects.activeParticleHandle = handle
            ClientEffects.activeParticleKind = desired
        end
    elseif ClientEffects.activeParticleHandle then
        SetObjectPosition(ClientEffects.activeParticleHandle, vector3(pos.x, pos.y + 3.0, pos.z))
    end
end

function ClientEffects.UpdateIndoorAtmosphere(underRoof, skyExposure, uiCfg)
    local indoorFactor = (uiCfg and uiCfg.indoorFogFactor) or 0.22
    local isIndoor = underRoof or (skyExposure < 0.25)
    if isIndoor ~= ClientEffects.lastIndoorState then
        ClientEffects.lastIndoorState = isIndoor
        ClientEffects.indoorFog = isIndoor and indoorFactor or 1.0
        pushAtmosphere()
    end
end

--- Northern lights in the night sky (drawn by Day8Core 0.7.186 and newer; older versions ignore the value).
function ClientEffects.UpdateAurora(on)
    local v = on and 1.0 or 0.0
    if v ~= ClientEffects.aurora then
        ClientEffects.aurora = v
        pushAtmosphere()
    end
end

function ClientEffects.UpdateCameraRoll(wind, heading, underRoof, uiCfg)
    local now = GetGameTimer()
    if now < ClientEffects.earthquakeRollUntil then
        SetCameraRoll(ClientEffects.earthquakeRollAngle, 8.0)
        return
    end

    local maxRoll = (uiCfg and uiCfg.maxGustCameraRoll) or 2.2
    if underRoof or not wind or (wind.speed or 0) < 10.0 or maxRoll <= 0 then
        SetCameraRoll(0.0, 3.5)
        return
    end

    local windDir = wind.dir or 0.0
    local relRad = math.rad(windDir - (heading or 0.0))
    local cross = math.sin(relRad)
    local strength = D8Weather.Clamp(((wind.speed or 0) - 10.0) / 14.0, 0.0, 1.0)
    local gustBoost = 1.0 + (wind.gust or 0.0) * 0.4
    local targetRoll = D8Weather.Clamp(cross * strength * gustBoost * maxRoll, -maxRoll, maxRoll)
    SetCameraRoll(targetRoll, 3.0)
end

function ClientEffects.TriggerEarthquakeRoll(maxRoll)
    local sign = (math.random() < 0.5) and -1 or 1
    ClientEffects.earthquakeRollAngle = D8Weather.Clamp(sign * (maxRoll or 3.5), -12.0, 12.0)
    ClientEffects.earthquakeRollUntil = GetGameTimer() + 1400
end

function ClientEffects.UpdateAmbienceAudio(pos, precip, wind, uiCfg)
    if not uiCfg or uiCfg.enableAmbienceAudio == false or not pos then return end
    local now = GetGameTimer()
    if now - ClientEffects.lastAmbienceAt < 4500 then return end

    local sound = nil
    local vol = (uiCfg.ambienceVolume or 0.65)
    local pitch = 1.0

    if precip == 'storm' or precip == 'acid' or precip == 'hail' then
        sound = 'weather_rain_heavy'
        vol = vol * 1.1
    elseif precip == 'rain' then
        sound = 'weather_rain_light'
    elseif precip == 'blizzard' or precip == 'sandstorm' or (wind and (wind.speed or 0) >= 14.0) then
        sound = 'weather_wind_strong'
        pitch = (precip == 'sandstorm') and 0.85 or 1.0
    end

    if sound then
        ClientEffects.lastAmbienceAt = now
        PlaySoundFromCoord(pos.x, pos.y + 4.0, pos.z, sound, {
            volume = D8Weather.Clamp(vol, 0.05, 1.5),
            pitch = pitch,
            maxDist = 45.0,
            indoorDamp = uiCfg.indoorAudioDamp or 0.35,
        })
    end
end

function ClientEffects.Cleanup()
    ClientEffects.CleanupParticles()
    SetCameraRoll(0.0, 0.0)
    ClearAtmosphereOverrides()
end
