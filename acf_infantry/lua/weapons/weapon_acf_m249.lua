AddCSLuaFile()

include("weapon_acf_base.lua")


SWEP.Base                   = "weapon_acf_base"
SWEP.PrintName              = "ACF M249"

SWEP.IconOffset				= Vector(0, 0, -3)
SWEP.IconAngOffset			= Angle()

SWEP.UseHands               = true
SWEP.ViewModel              = "models/weapons/cstrike/c_mach_m249para.mdl"

SWEP.ShotSound				= Sound(")weapons/m249/m249-1.wav")
SWEP.WorldModel             = "models/weapons/w_mach_m249para.mdl"
SWEP.HoldType               = "ar2"

SWEP.Slot                   = 3
SWEP.SlotPos                = 0

SWEP.Spawnable              = true
SWEP.AdminOnly              = false

SWEP.m_WeaponDeploySpeed    = 0.7
SWEP.Spread                 = 0.25
SWEP.RecoilMod              = 0.25
SWEP.CWRecoilMultiplier     = 0.85 -- Additional 15% less actual aim kick/view punch.

SWEP.Primary.ClipSize       = 100
SWEP.Primary.DefaultClip    = 200
SWEP.Primary.Ammo           = "SMG1"
SWEP.Primary.Automatic      = true
SWEP.Primary.Delay          = 0.075
SWEP.CarrySpeedMul			= 1.0
SWEP.FiremodeSetting		= 2

SWEP.Caliber                = 5.56
SWEP.ACFProjMass            = 0.004 -- kg of projectile
SWEP.ACFType                = "AP"
SWEP.ACFMuzzleVel           = 900 -- m/s of bullet leaving the barrel
SWEP.Tracer                 = 1

SWEP.IronToggle             = true
SWEP.IronSightPos           = Vector(-5.95, -4, 2.3)

SWEP.Zoom					= 1.2
SWEP.Recovery				= 5

SWEP.AimFocused				= 1.2
SWEP.AimUnfocused			= 10

SWEP.Handling = 0.5 -- Preserve original bloom while halving firing spread.

SWEP:SetupACFBullet()

function SWEP:PrimaryAttack()
	if self:Clip1() <= 0 then
		self:EmitSound( "Weapon_Pistol.Empty" )
		self:Reload()
		self:SetNextPrimaryFire(CurTime() + 0.25)

		self.LastShot = CurTime()
		if SERVER then self:SetNWFloat("lastshot", self.LastShot) end

		return false
	end

	local Punch = self:GetPunch()
	self:Recoil(Punch)
	self:SetNextPrimaryFire(CurTime() + self.Primary.Delay)

	if not self:CanPrimaryAttack() then return end

	local Ply = self:GetOwner()
	local AimMod = self:GetAimMod()

	if SERVER then
		local Aim = self:ResolveAim()
		local Right = Aim:Right()
		local Up = Aim:Up()

		local Cone = math.tan(math.rad(self.Spread * AimMod))
		local randUnitSquare = (Up * (2 * math.random() - 1) + Right * (2 * math.random() - 1))
		local Spread = randUnitSquare:GetNormalized() * Cone * (math.random() ^ (1 / ACF.GunInaccuracyBias))
		local Dir = (Aim:Forward() + Spread):GetNormalized()

		if self:Clip1() % 4 == 0 then self:SetNW2Float("Tracer", 1) else self:SetNW2Float("Tracer", 1) end

		self:ShootBullet(Ply:GetShootPos(), Dir)

	end

	self:PostShot(1)
end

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
include("acf_sweps/cw_handling.lua").Apply(SWEP, "m249")
