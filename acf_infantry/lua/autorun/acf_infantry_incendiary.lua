if SERVER then AddCSLuaFile("effects/acf_infantry_incendiary_hit/init.lua") end
if CLIENT then
    hook.Add("ACF_OnCreateBulletEffect", "ACFInfantryLauncherBlastVisual", function(_, bullet)
        local weapon = bullet and bullet.Crate
        if not IsValid(weapon) or bullet.AmmoType ~= "ACF.Ammunition.HE" or not bullet.FillerMass then return end
        local class = weapon:GetClass()
        if class ~= "weapon_acf_m32" and class ~= "weapon_acf_grenadelauncher" then return end
        if bullet.InfantryBlastVisualScaled then return end
        bullet.InfantryBlastVisualScaled = true
        bullet.FillerMass = bullet.FillerMass * ((1.15 * 1.15) ^ (1 / .33))
    end)
end
