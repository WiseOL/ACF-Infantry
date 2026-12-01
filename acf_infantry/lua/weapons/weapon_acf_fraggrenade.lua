AddCSLuaFile()
SWEP.Base = "weapon_acf_grenade_base"
SWEP.PrintName = "ACF Fragmentation Grenade"
SWEP.Category = "ACF Infantry"
SWEP.SubCategory = "Throwables and Deployables"
SWEP.Spawnable = true
SWEP.GrenadeKind = "frag"
SWEP.ViewModel = "models/weapons/c_grenade.mdl"
SWEP.WorldModel = "models/Items/grenadeAmmo.mdl"
SWEP.UseHands = true
SWEP.IconOverride = "vgui/acf_sweps/combine_frag_grenade.png"
SWEP.ACFMenuImage = "vgui/acf_sweps/combine_frag_grenade.png"
SWEP.ACFMenuImageScale = 0.75
SWEP.Primary = {ClipSize = 1, DefaultClip = 101, Automatic = false, Ammo = "ACFInfantryFragGrenade"}
SWEP.ThrowSpeed = 1000
SWEP.ThrowUpwardSpeed = 100
SWEP.FuseTime = 3
function SWEP:BuildWepSelectionText()
    self.DisplayText = {"3 second fuse after throwing", "Native ACF blast and fragmentation", "0.541 kg TNT-equivalent filler; 0.22 kg fragment casing"}
    self.ControlText = {"Hold primary: pull pin", "Release primary: throw", "Right click: drop at feet", "Reload: ready another grenade"}
end
