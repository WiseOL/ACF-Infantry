AddCSLuaFile()

include("weapon_acf_base.lua")


SWEP.Base                   = "weapon_acf_base"
SWEP.PrintName              = "ACF Revolver"

SWEP.IconOffset				= Vector(-6, 24, 2)
SWEP.IconAngOffset			= Angle(4, 0, 0)

SWEP.UseHands               = true
SWEP.ViewModel              = "models/weapons/c_357.mdl"

SWEP.ShotSound				= Sound("Weapon_357.Single")
SWEP.WorldModel             = "models/weapons/w_357.mdl"
SWEP.HoldType               = "revolver"

SWEP.Slot                   = 1
SWEP.SlotPos                = 0

SWEP.Spawnable              = true
SWEP.AdminOnly              = false

SWEP.m_WeaponDeploySpeed    = 2
SWEP.Spread                 = 0.375
SWEP.RecoilMod              = 0.75
SWEP.CWRecoilMultiplier     = 0.85 -- Additional 15% less actual aim kick/view punch.

SWEP.Primary.ClipSize       = 6
SWEP.Primary.DefaultClip    = 106
SWEP.Primary.Ammo           = "357"
SWEP.Primary.Automatic      = false
SWEP.Primary.Delay          = 0.2
SWEP.CarrySpeedMul			= 1.0

SWEP.Caliber                = 9.06 -- mm diameter of bullet
SWEP.ACFProjMass            = 0.014 -- kg of projectile
SWEP.ACFType                = "AP"
SWEP.ACFMuzzleVel           = 450 -- m/s of bullet leaving the barrel
SWEP.Tracer                 = 0

SWEP.IronSightPos           = Vector(-4.71, -6, 0.62)
SWEP.IronSightAng           = Angle(0, -0.2, 0)

SWEP.Zoom					= 1.3

SWEP.AimFocused				= 0.1
SWEP.AimUnfocused			= 2
SWEP.Recovery				= 2.5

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
include("acf_sweps/cw_handling.lua").Apply(SWEP, "mr96")

-- E + reload changes the entire cylinder, sharing the existing reserve.
local InfantryBaseReload = SWEP.Reload
function SWEP:Reload()
    if self.Reloading or self:GetNW2Bool("InfantryRevolverSwitch", false) then return end
    local owner = self:GetOwner()
    if not IsValid(owner) or not owner:Alive() then return end
    if owner:KeyDown(IN_USE) then
        if CLIENT then return end
        if self:Ammo1() + self:Clip1() < self:GetMaxClip1() then return end
        owner:SetAmmo(owner:GetAmmoCount(self.Primary.Ammo) + self:Clip1(), self.Primary.Ammo)
        self:SetClip1(0)
        self:SetNW2Bool("InfantryRevolverSwitch", true)
        self:SetNWBool("iron", false)
        self:SendWeaponAnim(ACT_VM_RELOAD)
        local duration = math.max(self:SequenceDuration(), .5)
        self:SetNextPrimaryFire(CurTime() + duration)
        timer.Simple(duration, function()
            if not IsValid(self) then return end
            local current = self:GetOwner()
            if current == owner and IsValid(owner) and owner:Alive() and self:Ammo1() >= self:GetMaxClip1() then
                owner:RemoveAmmo(self:GetMaxClip1(), self.Primary.Ammo)
                self:SetClip1(self:GetMaxClip1())
                self:SetNW2Bool("InfantryFireRounds", not self:GetNW2Bool("InfantryFireRounds", false))
            end
            self:SetNW2Bool("InfantryRevolverSwitch", false)
        end)
        return
    end
    InfantryBaseReload(self)
end
local InfantryPrimary, InfantryHolster = SWEP.PrimaryAttack, SWEP.Holster
function SWEP:PrimaryAttack()
    if self:GetNW2Bool("InfantryRevolverSwitch", false) then return end
    InfantryPrimary(self)
end
function SWEP:Holster()
    if self:GetNW2Bool("InfantryRevolverSwitch", false) then return false end
    return InfantryHolster(self)
end
