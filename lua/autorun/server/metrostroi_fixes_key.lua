--------------------------------------------------------------------------------
-- Metrostroi's train key (train_key) opens the map's "adminlock" doors and
-- buttons with ent:Fire(input, "", ""). Garry's Mod now wants a number for the
-- delay, so every use was an error and nothing opened. Same action, with 0.
--------------------------------------------------------------------------------
if not SERVER then return end

local function install()
    local SWEP = weapons.GetStored("train_key")
    if not SWEP then return false end
    function SWEP:PrimaryAttack()
        local tr = util.GetPlayerTrace(self.Owner)
        tr.ignoreworld = true
        tr.filter = function(ent)
            local c = ent:GetClass()
            return (c == "func_door" or c == "func_button") and ent:GetName():find("adminlock") ~= nil
        end
        local trace = util.TraceLine(tr)
        if not trace.Hit or not IsValid(trace.Entity) then return end
        trace.Entity:Fire("Toggle", "", 0)
        trace.Entity:Fire("Press", "", 0)
        self:SetNextPrimaryFire(CurTime() + 0.5)
    end
    print("[Metrostroi fixes] train key")
    return true
end

hook.Add("InitPostEntity", "MetrostroiFixes_Key", install)
if Metrostroi and Metrostroi.Loaded and CurTime() > 10 then install() end
