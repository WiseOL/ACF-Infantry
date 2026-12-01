if SERVER then
    AddCSLuaFile()
    AddCSLuaFile("acf_sweps/flare_countermeasure.lua")
    resource.AddSingleFile("materials/vgui/acf_sweps/flare_gun.png")
    resource.AddSingleFile("sound/acf_infantry/flare/launch.wav")
    include("acf_sweps/flare_countermeasure.lua")
end
game.AddAmmoType({name = "ACFInfantryFlare", dmgtype = DMG_BURN, tracer = TRACER_NONE})
if CLIENT then
    language.Add("ACFInfantryFlare_ammo", "ACF Flares")
    game.AddParticles("particles/flares_fx.pcf")
    PrecacheParticleSystem("ACFM_Flare")
end

util.PrecacheModel("models/weapons/c_pistol.mdl")
util.PrecacheModel("models/weapons/w_pistol.mdl")
util.PrecacheModel("models/Items/AR2_Grenade.mdl")

-- Exclude only the firing player from physical collision. Ground stepping is
-- handled explicitly by the flare's feet test, including its own shooter.
hook.Add("ShouldCollide", "ACFInfantryFlareOwnerCollision", function(first, second)
    local flare, other
    if IsValid(first) and first:GetClass() == "acf_infantry_flare" then flare, other = first, second
    elseif IsValid(second) and second:GetClass() == "acf_infantry_flare" then flare, other = second, first end
    if flare and IsValid(other) and other == flare:GetOwner() then return false end
end)
