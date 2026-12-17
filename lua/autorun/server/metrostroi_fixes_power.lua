--------------------------------------------------------------------------------
-- Metrostroi: the per-frame power supply calculation, lighter.
--
-- Metrostroi's own Metrostroi_ElectricConsumptionThink (metrostroi/sv_util.lua)
-- finds the trains every frame with ents.FindByClass once PER TRAIN CLASS: a
-- full pass over all the map's entities for each of dozens of classes. On
-- Чапаевская that took ~40% of the server's time (6 ms a tick, up to 20 ms).
--
-- This is the same calculation, line for line, with the trains found in one
-- pass. It replaces the hook under the same name once Metrostroi has loaded.
--------------------------------------------------------------------------------
if not SERVER then return end

local function install()
    local M = Metrostroi
    if not (M and M.IsTrainClass and next(M.IsTrainClass) and M.Currents and M.Voltages) then return false end
    local cvLimit = GetConVar("metrostroi_current_limit")
    local cvVoltage = GetConVar("metrostroi_voltage")
    local prevTime

    hook.Add("Think", "Metrostroi_ElectricConsumptionThink", function()
        -- Change in time
        prevTime = prevTime or CurTime()
        local deltaTime = CurTime() - prevTime
        prevTime = CurTime()

        -- Calculate total rate
        M.TotalRateWatts = 0
        M.Current = 0
        local currents = M.Currents
        for k in pairs(currents) do currents[k] = 0 end
        for _, bogey in ipairs(ents.FindByClass("gmod_train_bogey")) do
            if bogey.Feeder then
                currents[bogey.Feeder] = (currents[bogey.Feeder] or 0) + (bogey.DropByPeople or 0)
            else
                M.Current = M.Current + (bogey.DropByPeople or 0)
            end
        end
        local isTrain = M.IsTrainClass
        for _, train in ipairs(ents.FindByClass("gmod_subway_*")) do
            if isTrain[train:GetClass()] and train.Electric then
                M.TotalRateWatts = M.TotalRateWatts + math.max(0, (train.Electric.EnergyChange or 0))
                local current = math.max(0, (train.Electric.Itotal or 0)) - math.max(0, (train.Electric.Iexit or 0))
                local feeder = false
                local fB, rB = train.FrontBogey, train.RearBogey
                if IsValid(fB) then
                    if fB.Feeder then
                        currents[fB.Feeder] = (currents[fB.Feeder] or 0) + (fB.DropByPeople or 0) + current
                        feeder = true
                    else
                        M.Current = M.Current + (fB.DropByPeople or 0)
                    end
                end
                if IsValid(rB) then
                    if rB.Feeder then
                        currents[rB.Feeder] = (currents[rB.Feeder] or 0) + (rB.DropByPeople or 0) + current
                        feeder = true
                    else
                        M.Current = M.Current + (rB.DropByPeople or 0)
                    end
                end
                if not feeder then M.Current = M.Current + current end
            end
        end
        -- Ignore invalid values
        if M.TotalRateWatts > 1e8 then M.TotalRateWatts = 0 end
        if M.TotalRateWatts > 0 then
            -- Calculate total kWh
            M.TotalkWh = M.TotalkWh + (M.TotalRateWatts / (3.6e6)) * deltaTime
        end

        -- Check if exceeded global maximum current
        if M.Current > (cvLimit and cvLimit:GetFloat() or 4000) then
            M.VoltageRestoreTimer = CurTime() + 7.0
            print(Format("[!] Power feed protection tripped: current peaked at %.1f A", M.Current))
        end

        local voltage = math.max(0, cvVoltage and cvVoltage:GetFloat() or 750)

        -- Calculate new voltage
        local Rfeed = 0.03
        M.Voltage = voltage - M.Current * Rfeed
        if CurTime() < M.VoltageRestoreTimer then M.Voltage = 0 end
        for i in pairs(M.Voltages) do
            M.Voltages[i] = math.max(0, voltage - (currents[i] or 0) * Rfeed)
        end
    end)
    print("[Metrostroi fixes] power supply calculation: one pass over the trains")
    return true
end

-- After Metrostroi has registered its own hook (and its train class list)
hook.Add("InitPostEntity", "MetrostroiFixes_Power", function()
    timer.Simple(1, function()
        if not install() then timer.Simple(5, install) end
    end)
end)
-- loaded into a running server (not at start): now
if Metrostroi and Metrostroi.Loaded ~= nil and CurTime() > 10 then install() end
