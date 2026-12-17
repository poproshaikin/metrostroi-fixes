--------------------------------------------------------------------------------
-- Metrostroi: who may do what on a server.
--
-- Some of Metrostroi's commands and messages do not check who sends them.
--   * a debug command and an unused message: removed;
--   * cab buttons, couplers and bogies: who sits in that train, stands by the
--     car, or is an admin. Metrostroi's own checks still run after this one;
--   * throwing switches and recalculating the signalling from the console:
--     admins only.
--------------------------------------------------------------------------------
if not SERVER then return end

MetrostroiFixes = MetrostroiFixes or {}
local F = MetrostroiFixes
F.Wrapped = F.Wrapped or {}    -- what Metrostroi registered, by name: [name] = { orig, ours }

local REACH = 250   -- units (~4.8 m) from the car's hull

-- Is this player at this train: in one of its seats, or next to the car?
function F.AtTrain(ply, ent)
    if not (IsValid(ply) and IsValid(ent)) then return false end
    if game.SinglePlayer() or ply:IsAdmin() then return true end
    local train = ent
    if not ent.WagonList then
        local t = ent:GetNW2Entity("TrainEntity")     -- a coupler or a bogey
        if IsValid(t) then train = t end
    end
    local seat = ply:GetVehicle()
    if IsValid(seat) then
        local mine = seat:GetNW2Entity("TrainEntity")
        if IsValid(mine) then
            if mine == train then return true end
            for _, w in pairs(train.WagonList or {}) do if w == mine then return true end end
        end
    end
    local eye = ply:EyePos()
    return ent:NearestPoint(eye):DistToSqr(eye) < REACH * REACH
        or train:NearestPoint(eye):DistToSqr(eye) < REACH * REACH
end

-- Messages that start with the entity they act on: check the player first, then
-- hand over to Metrostroi's receiver, which reads the same entity again.
local function guardMessage(name)
    local key = name:lower()
    local cur = net.Receivers[key]
    local w = F.Wrapped[key]
    if not cur or (w and w.ours == cur) then return cur ~= nil end
    local ours = function(len, ply)
        local ent = net.ReadEntity()
        if not F.AtTrain(ply, ent) then return end
        local read = net.ReadEntity
        net.ReadEntity = function() net.ReadEntity = read return ent end
        local ok, err = pcall(cur, len, ply)
        net.ReadEntity = read
        if not ok then ErrorNoHalt("[Metrostroi fixes] ", name, ": ", tostring(err), "\n") end
    end
    net.Receive(name, ours)
    F.Wrapped[key] = { orig = cur, ours = ours }
    return true
end

local function adminCommand(name)
    local cur = concommand.GetTable()[name]
    local w = F.Wrapped[name]
    if not cur or (w and w.ours == cur) then return cur ~= nil end
    local ours = function(ply, cmd, args, str)
        if IsValid(ply) and not (game.SinglePlayer() or ply:IsAdmin()) then
            ply:PrintMessage(HUD_PRINTCONSOLE, name .. ": admins only")
            return
        end
        return cur(ply, cmd, args, str)
    end
    concommand.Add(name, ours)
    F.Wrapped[name] = { orig = cur, ours = ours }
    return true
end

function F.InstallAccess()
    concommand.Remove("metrostroi_turbostroi_run")
    net.Receivers["metrostroibindpress"] = nil
    local n, missing = 0, {}
    for _, m in ipairs({ "metrostroi-cabin-button", "metrostroi-mouse-move", "metrostroi-coupler-menu", "metrostroi-bogey-menu" }) do
        if guardMessage(m) then n = n + 1 else missing[#missing + 1] = m end
    end
    for _, c in ipairs({ "metrostroi_track_main", "metrostroi_track_alt", "metrostroi_updatesignals", "metrostroi_updateswitchs" }) do
        if adminCommand(c) then n = n + 1 else missing[#missing + 1] = c end
    end
    print("[Metrostroi fixes] access checks: " .. n .. (#missing > 0 and ", not found: " .. table.concat(missing, ", ") or ""))
end

hook.Add("InitPostEntity", "MetrostroiFixes_Access", F.InstallAccess)
if Metrostroi and Metrostroi.Loaded and CurTime() > 10 then F.InstallAccess() end   -- loaded into a running server
