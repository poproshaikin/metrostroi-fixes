--------------------------------------------------------------------------------
-- Some maps place signals of types Metrostroi has no models for (it defines
-- 0..2, Chapaevskaya uses 3..5). Such a signal fails in ENT:Think
-- (gmod_track_signal/init.lua:624) several times a second, never works out its
-- lights and floods the log. It gets the standard tunnel signal's models (type
-- 0). Types a map's own addon defines are left alone.
-- The type goes to clients as a 3-bit signed number: 4 and 5 arrive there as -4
-- and -3, hence the negative ones. Shared: the server and the clients.
--------------------------------------------------------------------------------
if SERVER then AddCSLuaFile() end

local function patch()
    local stored = scripted_ents.GetStored("gmod_track_signal")
    local ENT = stored and stored.t
    if not (ENT and ENT.TrafficLightModels and ENT.TrafficLightModels[0]) then return false end
    local n = 0
    for t = -4, 15 do
        if not ENT.TrafficLightModels[t] then
            ENT.TrafficLightModels[t] = ENT.TrafficLightModels[0]
            if ENT.RenderOffset then ENT.RenderOffset[t] = ENT.RenderOffset[t] or ENT.RenderOffset[0] end
            n = n + 1
        end
    end
    if SERVER then print("[Metrostroi fixes] signal types without models: " .. n .. " use type 0") end
    return true
end

-- The entity is registered after autorun, and map addons add their types up to
-- a second later: after them
timer.Simple(2, function() if not patch() then timer.Simple(5, patch) end end)
