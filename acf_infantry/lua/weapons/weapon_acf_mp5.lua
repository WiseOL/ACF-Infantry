AddCSLuaFile()

include("weapon_acf_base.lua")


SWEP.Base                   = "weapon_acf_base"
SWEP.PrintName              = "ACF MP5"

SWEP.UseHands               = true
SWEP.ViewModel              = "models/weapons/cstrike/c_smg_mp5.mdl"

SWEP.ShotSound				= Sound(")weapons/mp5navy/mp5-1.wav")
SWEP.WorldModel             = "models/weapons/w_smg_mp5.mdl"
SWEP.HoldType               = "ar2"

SWEP.Slot                   = 2
SWEP.SlotPos                = 0

SWEP.Spawnable              = true
SWEP.AdminOnly              = false

SWEP.m_WeaponDeploySpeed    = 1.3
SWEP.Spread                 = 0.25
SWEP.RecoilMod              = 0.25

SWEP.Primary.ClipSize       = 30
SWEP.Primary.DefaultClip    = 130
SWEP.Primary.Ammo           = "Pistol"
SWEP.Primary.Automatic      = true
SWEP.Primary.Delay          = 0.075
SWEP.CarrySpeedMul			= 1.0
SWEP.FiremodeSetting		= 2

SWEP.CalcDistance			= 25
SWEP.CalcDistance2			= 50

SWEP.Caliber                = 9 -- mm diameter of bullet
SWEP.ACFProjMass            = 0.00814 -- kg of projectile
SWEP.ACFType                = "AP"
SWEP.ACFMuzzleVel           = 400 -- m/s of bullet leaving the barrel
SWEP.Tracer                 = 0

SWEP.IronSightPos           = Vector(-5.34, -6, 1.91)
SWEP.IronSightAng           = Angle(1, 0, 0)

SWEP.Zoom					= 1.2
SWEP.Recovery				= 3.5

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
include("acf_sweps/cw_handling.lua").Apply(SWEP, "mp5")
