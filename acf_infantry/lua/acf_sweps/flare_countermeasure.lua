if SERVER then AddCSLuaFile() else return end
if ACFInfantryFlareCountermeasure then return ACFInfantryFlareCountermeasure end
local M = {Active = {}, Bindings = setmetatable({}, {__mode = "k"}), Chance = .8, Lifetime = 5, Range = 8192}
ACFInfantryFlareCountermeasure = M
local allowed = {
    ["ACF.Missiles.Guidance.Infrared"] = true,
    ["ACF.Missiles.Guidance.ActiveRadar"] = true,
    ["ACF.Missiles.Guidance.SemiActiveRadar"] = true,
}
function M.Ready()
    return ACF and ACF.Missiles and ACF.Missiles.IterateActive
        and ACF.Classes and ACF.Classes.GetTypeName
        and ACF.Countermeasures and ACF.Countermeasures.ConeContainsPos
end
function M.Eligible(guidance)
    return guidance and guidance.GetType and M.Ready()
        and allowed[ACF.Classes.GetTypeName(guidance:GetType())] == true
end
function M.Alive(flare)
    return IsValid(flare) and not flare.Consumed and (not flare.ExpiresAt or flare.ExpiresAt > CurTime()) and flare:WaterLevel() < 2
end
function M.Visible(flare, missile, guidance)
    if not M.Alive(flare) or not IsValid(missile) or missile.Broken or missile.Disabled
        or missile.UseGuidance == false or not M.Eligible(guidance) then return false end
    local cone = guidance.SeekCone or guidance.ViewCone
    if not cone or cone <= 0 then return false end
    local start, finish = missile:GetPos(), flare:GetPos()
    if start:DistToSqr(finish) > M.Range * M.Range then return false end
    if not ACF.Countermeasures.ConeContainsPos(start, missile:GetForward(), cone, finish) then return false end
    local trace = util.TraceLine({start = start, endpos = finish, filter = {missile, flare}, mask = MASK_SOLID})
    return not trace.Hit
end
local function Release(guidance, binding)
    if guidance.Override == binding.Override then guidance.Override = binding.Previous end
    if guidance.GetGuidance == binding.Method then guidance.GetGuidance = binding.OriginalMethod end
    M.Bindings[guidance] = nil
end
function M.Add(flare)
    flare.InfantryFlareRolls = setmetatable({}, {__mode = "k"})
    M.Active[flare] = true
end
function M.Remove(flare)
    M.Active[flare] = nil
    for guidance, binding in pairs(M.Bindings) do
        if binding.Flare == flare then Release(guidance, binding) end
    end
end
function M.Tick()
    if not M.Ready() then return end
    for guidance, binding in pairs(M.Bindings) do
        if not M.Visible(binding.Flare, binding.Missile, guidance)
            or binding.Missile.GuidanceData ~= guidance then Release(guidance, binding) end
    end
    if not next(M.Active) then return end
    for missile in ACF.Missiles.IterateActive() do
        local guidance = IsValid(missile) and missile.GuidanceData
        if M.Eligible(guidance) and not M.Bindings[guidance] then
            local existing = guidance.Override
            -- Preserve another countermeasure while it is actively supplying guidance.
            local busy = existing and existing.GetGuidanceOverride and existing:GetGuidanceOverride(missile, guidance)
            if not busy then
                for flare in pairs(M.Active) do
                    if M.Visible(flare, missile, guidance) then
                        local rolls = flare.InfantryFlareRolls
                        if rolls[missile] == nil then rolls[missile] = math.random() < M.Chance end
                        if rolls[missile] then
                            local override = {}
                            function override:GetGuidanceOverride(currentMissile, currentGuidance)
                                if M.Visible(flare, currentMissile, currentGuidance) then
                                    return {TargetPos = flare:GetPos()}
                                end
                            end
                            guidance.Override = override
                            local originalMethod = guidance.GetGuidance
                            local function method(self, currentMissile, ...)
                                local binding = M.Bindings[self]
                                if binding and self.Override == binding.Override then
                                    local result = binding.Override:GetGuidanceOverride(currentMissile, self)
                                    if result then
                                        result.ViewCone = self.ViewCone or 0
                                        result.ViewConeRad = math.rad(self.ViewCone or 0)
                                        return result
                                    end
                                end
                                return originalMethod(self, currentMissile, ...)
                            end
                            M.Bindings[guidance] = {Override = override, Previous = existing, Flare = flare,
                                Missile = missile, OriginalMethod = originalMethod, Method = method}
                            -- Radar GetGuidance currently ignores native Override. Wrap only
                            -- this affected instance, and restore its exact method on release.
                            guidance.GetGuidance = method
                            break
                        end
                    end
                end
            end
        end
    end
end
local nextUpdate = 0
hook.Add("Think", "ACFInfantryFlareCountermeasures", function()
    if CurTime() < nextUpdate then return end
    nextUpdate = CurTime() + .05
    M.Tick()
end)
hook.Add("PostCleanupMap", "ACFInfantryFlareCountermeasures", function()
    for guidance, binding in pairs(M.Bindings) do Release(guidance, binding) end
    M.Active = {}
end)
return M
