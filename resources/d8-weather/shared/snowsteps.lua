-- The recordings of steps in snow (client/winter.lua plays them): thin for a light layer, deep for a thick one.
-- Real steps, by whom: CREDITS.md. Made ready with tools/snow_steps.py.

D8Weather = D8Weather or {}

local function files(kind, n)
    local t = {}
    for i = 1, n do t[i] = ('audio/snow_%s_%d.ogg'):format(kind, i) end
    return t
end

D8Weather.SnowStepFiles = { thin = files('thin', 8), deep = files('deep', 12) }
