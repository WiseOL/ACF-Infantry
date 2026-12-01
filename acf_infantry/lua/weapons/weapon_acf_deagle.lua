AddCSLuaFile()

include("weapon_acf_base.lua")


SWEP.Base                   = "weapon_acf_base"
SWEP.PrintName              = "ACF Desert Eagle"

SWEP.UseHands               = true
SWEP.ViewModel              = "models/weapons/cstrike/c_pist_deagle.mdl"

SWEP.ShotSound				= Sound(")weapons/deagle/deagle-1.wav")
SWEP.WorldModel             = "models/weapons/w_pist_deagle.mdl"
SWEP.HoldType               = "pistol"

SWEP.Slot                   = 1
SWEP.SlotPos                = 0

SWEP.Spawnable              = true
SWEP.AdminOnly              = false

SWEP.m_WeaponDeploySpeed    = 1.5
SWEP.Spread                 = 0.5
SWEP.RecoilMod              = 0.75
SWEP.CWRecoilMultiplier     = 0.85 -- Additional 15% less actual aim kick/view punch.

SWEP.Primary.ClipSize       = 7
SWEP.Primary.DefaultClip    = 107
SWEP.Primary.Ammo           = "Pistol"
SWEP.Primary.Automatic      = false
SWEP.Primary.Delay          = 0.23
SWEP.CarrySpeedMul			= 1.0

SWEP.CalcDistance			= 25
SWEP.CalcDistance2			= 50

SWEP.Caliber                = 12.7 -- mm diameter of bullet
SWEP.ACFProjMass            = 0.019 -- kg of projectile
SWEP.ACFType                = "AP"
SWEP.ACFMuzzleVel           = 470 -- m/s of bullet leaving the barrel
SWEP.Tracer                 = 0

SWEP.IronSightPos           = Vector(-6.375, 0, 2.1)

SWEP.Zoom					= 1.2
SWEP.Recovery				= 3

SWEP.Handling = 0.5 -- Preserve original bloom while halving firing spread.

SWEP:SetupACFBullet()
-- Additional 2x accuracy while aiming; retains existing hip-fire behavior.
function SWEP:GetAimMod()
    local modifier = self.BaseClass.GetAimMod(self)
    local owner = self:GetOwner()
    if IsValid(owner) and owner:IsPlayer() and self:GetNWBool("iron", false)
        and not owner:IsSprinting() then
        return modifier * 0.5
    end
    return modifier
end

SWEP.SubCategory = "Weapons"

-- CW-inspired handling; keep ACF projectiles and weapon-specific actions.
include("acf_sweps/cw_handling.lua").Apply(SWEP, "deagle")
