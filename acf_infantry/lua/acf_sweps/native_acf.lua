if SERVER then AddCSLuaFile() end
local M = {}
function M.Type(name)
    return ACF and ACF.Classes and ACF.Classes.GetTypeByName(name)
end
function M.MissilesReady()
    return ACF and ACF.Missiles and isfunction(ACF.Missiles.CreateSpec)
        and isfunction(ACF.Missiles.Create) and isfunction(ACF.Missiles.Launch)
end
-- Express exact legacy component requests using current normalized inputs.
-- Native ACF bounds still apply; never patch global classes or round limits.
function M.RoundInputs(projectile, propellant)
    local length = projectile + propellant
    return {RoundLength = length, PropRatio = length > 0 and propellant / length or 0,
        PropellantScale = -1, CaseScale = 1, NeckingScale = -1, Tracer = false}
end
function M.SetLengths(ammo, projectile, propellant)
    for key, value in pairs(M.RoundInputs(projectile, propellant)) do ammo[key] = value end
end
return M
