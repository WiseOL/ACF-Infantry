if SERVER then AddCSLuaFile() return end
local function InvisibleShellModel() end
hook.Add("ACF_OnCreateBulletEffect", "ACFInfantryInvisibleShellModels", function(effect, bullet)
    local weapon = bullet and bullet.Crate
    if not IsValid(weapon) or weapon.Base ~= "weapon_acf_base"
        or not string.StartWith(weapon:GetClass(), "weapon_acf") then return end
    -- Native Render only draws the mesh. Keep DrawEffect, Think, ApplyMovement,
    -- tracer particles, and all impact callbacks completely intact.
    effect.Render = InvisibleShellModel
end)
