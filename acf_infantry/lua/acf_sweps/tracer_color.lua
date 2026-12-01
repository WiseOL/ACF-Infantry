if SERVER then AddCSLuaFile() end
local M = {}
local classes = {}
for _, name in ipairs({"ak47", "m4a1", "aug", "sg550", "mp5", "glock", "deagle", "357magnum", "garand", "kar98kscoped", "lapua", "30cal", "m249", "m3shotgun", "amr", "crossbow", "m32", "grenadelauncher"}) do classes["weapon_acf_" .. name] = true end
classes.weapon_acf3r_smaw = true
function M.Allowed(weapon) return IsValid(weapon) and classes[weapon:GetClass()] == true end
function M.Default(weapon)
    local owner = weapon:GetOwner()
    return IsValid(owner) and owner:IsPlayer() and team.GetColor(owner:Team()) or color_white
end
function M.Color(weapon)
    if weapon:GetNW2Bool("InfantryCustomTracer", false) then
        local rgb = weapon:GetNW2Vector("InfantryTracerColor", Vector(1, 1, 1))
        return Color(rgb.x * 255, rgb.y * 255, rgb.z * 255)
    end
    return M.Default(weapon)
end
if CLIENT then
    hook.Add("ACF_OnCreateBulletEffect", "ACFInfantryTracerColor", function(_, bullet)
        local weapon = bullet and bullet.Crate
        if not M.Allowed(weapon) or not bullet.Color then return end
        local color = M.Color(weapon)
        bullet.Color = color
        -- Match native ACF's luminous tracer: hue is selected, dark colors
        -- are normalized to full brightness and near-black burns white.
        local maximum = math.max(color.r, color.g, color.b)
        local glow = maximum < 8 and Vector(255, 255, 255)
            or Vector(color.r, color.g, color.b) * (255 / maximum)
        local core = LerpVector(.75, glow, Vector(255, 255, 255))
        bullet.TracerGlow, bullet.TracerCore = glow, core
        local tracer = bullet.Tracer
        if tracer and tracer:IsValid() then
            tracer:SetControlPoint(3, glow); tracer:SetControlPoint(4, core)
            tracer:SetControlPoint(5, glow); tracer:SetControlPoint(6, core)
        end
    end)
end
return M
