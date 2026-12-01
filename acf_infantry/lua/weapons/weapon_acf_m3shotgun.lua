AddCSLuaFile()

include("weapon_acf_base.lua")

SWEP.Base                   = "weapon_acf_base"
SWEP.PrintName              = "ACF Shotgun"

SWEP.UseHands               = true
SWEP.ViewModel              = "models/weapons/cstrike/c_shot_m3super90.mdl"

SWEP.ShotSound				= Sound(")weapons/m3/m3-1.wav")
SWEP.WorldModel             = "models/weapons/w_shot_m3super90.mdl"
SWEP.HoldType               = "shotgun"

SWEP.Slot                   = 3
SWEP.SlotPos                = 0

SWEP.Spawnable              = true
SWEP.AdminOnly              = false

SWEP.m_WeaponDeploySpeed    = 1.1
SWEP.Spread                 = 1.25
SWEP.PelletSpread            = 0.9375 -- 25% tighter pellet cone; preserve aim/bloom handling.
SWEP.RecoilMod              = 0.5

SWEP.NextShell              = 0

SWEP.Primary.ClipSize       = 7
SWEP.Primary.DefaultClip    = 107
SWEP.Primary.Ammo           = "Buckshot"
SWEP.Primary.Automatic      = false
SWEP.Primary.Delay          = 0.9
SWEP.CarrySpeedMul			= 1.0

SWEP.CalcDistance			= 25
SWEP.CalcDistance2			= 50

SWEP.Caliber                = 2.5
SWEP.ACFProjMass            = 0.001 -- kg of projectile
SWEP.ACFType                = "AP"
SWEP.ACFMuzzleVel           = 400 -- m/s of bullet leaving the barrel
SWEP.Tracer                 = 0

SWEP.IronSightPos           = Vector(-7.65, -8, 3.48)

-- Overrides the Spread variable used in drawing the crosshair
-- Used pretty much just for shotguns due to spread being calculated differently
SWEP.CrosshairScale			= 0.375

SWEP.Zoom					= 1.2
SWEP.Recovery				= 5

SWEP.Handling = 0.5 -- Preserve original bloom while halving firing spread.

SWEP:SetupACFBullet()

local BaseThink, BaseHolster = SWEP.Think, SWEP.Holster
function SWEP:ApplyShellType()
    local slug = self:GetNW2Bool("InfantryShotgunSlug", false)
    if self.AppliedSlug == slug then return end
    self.AppliedSlug = slug
    self.Caliber = slug and 18.5 or 2.5
    self.ACFProjMass = slug and 0.028 or 0.001
    self:SetupACFBullet()
    self.PenText = nil
    if SERVER then
        self:SetNW2Float("Caliber", self.Bullet.Diameter)
        self:SetNW2Float("ProjMass", self.Bullet.ProjMass)
        self:SetNW2Float("DragCoef", self.Bullet.DragCoef)
    end
end
function SWEP:FinishReload()
    if SERVER then
        if self:GetNW2Bool("InfantryShellSwitch", false) then
            self:SetNW2Bool("InfantryShotgunSlug", self.PendingShellMode == 1)
            self:SetNW2Bool("InfantryFireRounds", self.PendingShellMode == 2)
            self:SetNW2Int("InfantryShotgunMode", self.PendingShellMode or 0)
            self:SetNW2Bool("InfantryShellSwitch", false)
            self.PendingShellMode = nil
            self:ApplyShellType()
        end
        self:SetNW2Bool("InfantryShotgunReload", false)
    end
    self.Reloading = false
    self:SendWeaponAnim(ACT_SHOTGUN_RELOAD_FINISH)
    self:SetNextPrimaryFire(CurTime() + 0.5)
end
function SWEP:Reload()
    if CLIENT then return end
    local owner = self:GetOwner()
    if not IsValid(owner) or not owner:Alive() then return end
    local loaded = self:GetNW2Int("InfantryShotgunMode", self:GetNW2Bool("InfantryShotgunSlug", false) and 1 or 0)
    if owner:KeyDown(IN_USE) then
        -- Select freely without unloading or starting an animation. One step per press.
        if not owner:KeyPressed(IN_RELOAD) then return end
        local selected = (self:GetNW2Int("InfantrySelectedShellMode", loaded) + 1) % 3
        self:SetNW2Int("InfantrySelectedShellMode", selected)
        if self:GetNW2Bool("InfantryShellSwitch", false) then
            self.PendingShellMode = selected
            self:SetNW2Int("InfantryPendingShellMode", selected)
        end
        return
    end
    if self.Reloading or self:GetNW2Bool("InfantryShotgunReload", false) then return end
    local selected = self:GetNW2Int("InfantrySelectedShellMode", loaded)
    local switching = selected ~= loaded
    if switching then
        -- Shared shell reserve: unload first, with no ammunition loss or creation.
        if self:Ammo1() + self:Clip1() < self:GetMaxClip1() then return end
        self.PendingShellMode = selected
        self:SetNW2Int("InfantryPendingShellMode", self.PendingShellMode)
        owner:SetAmmo(owner:GetAmmoCount(self.Primary.Ammo) + self:Clip1(), self.Primary.Ammo)
        self:SetClip1(0)
        self:SetNW2Bool("InfantryShellSwitch", true)
    elseif self:Clip1() >= self:GetMaxClip1() or self:Ammo1() <= 0 then return end
    self.Reloading = true
    self:SetNW2Bool("InfantryShotgunReload", true)
    self:SetNWBool("iron", false)
    self:SendWeaponAnim(ACT_SHOTGUN_RELOAD_START)
    self.NextShell = CurTime() + 0.6
    self:SetNextPrimaryFire(self.NextShell)
end
function SWEP:Think()
    self:ApplyShellType()
    if CLIENT then self.Reloading = self:GetNW2Bool("InfantryShotgunReload", false) end
    if BaseThink then BaseThink(self) end
    if CLIENT or not self.Reloading then return end
    local owner = self:GetOwner()
    if not IsValid(owner) or not owner:Alive() then return end
    if CurTime() < self.NextShell then return end
    if self:Clip1() >= self:GetMaxClip1() then self:FinishReload() return end
    if self:Ammo1() <= 0 then
        -- A forced switch remains locked if another addon removes reserve ammo.
        if not self:GetNW2Bool("InfantryShellSwitch", false) then self:FinishReload() end
        return
    end
    owner:RemoveAmmo(1, self.Primary.Ammo)
    self:SetClip1(self:Clip1() + 1)
    self:SendWeaponAnim(ACT_VM_RELOAD)
    self.NextShell = CurTime() + 0.55
    self:SetNextPrimaryFire(self.NextShell)
end
function SWEP:Holster()
    if self:GetNW2Bool("InfantryShellSwitch", false) then return false end
    self.Reloading = false
    if SERVER then self:SetNW2Bool("InfantryShotgunReload", false) end
    if BaseHolster then BaseHolster(self) end
    self.Reloading = false
    return true
end

function SWEP:PrimaryAttack()
	if self:GetNW2Bool("InfantryShellSwitch", false) then return end
    if self.Reloading then
        if SERVER and self:Clip1() > 0 then self:FinishReload() end
        return
    end
    self:ApplyShellType()

	if not self:CanPrimaryAttack() then return end

	local Punch = self:GetPunch()
	self:Recoil(Punch)

	local Ply = self:GetOwner()
	local AimMod = self:GetAimMod()

	if SERVER then
		local Aim = self:ResolveAim()
		local Right = Aim:Right()
		local Up = Aim:Up()

		local Cone = math.tan(math.rad(0.375 * AimMod))
		local randUnitSquare = (Up * (2 * math.random() - 1) + Right * (2 * math.random() - 1))
		local Spread = randUnitSquare:GetNormalized() * Cone * (math.random() ^ (1 / ACF.GunInaccuracyBias))
		local Dir = (Aim:Forward() + Spread):GetNormalized()

		local slug = self:GetNW2Bool("InfantryShotgunSlug", false)
        for _ = 1, (slug and 1 or 24) do
			local BCone = slug and 0 or math.tan(math.rad(self.PelletSpread))
			local BrandUnitSquare = (Up * (2 * math.random() - 1) + Right * (2 * math.random() - 1))
			local BSpread = BrandUnitSquare:GetNormalized() * BCone * (math.random() ^ (1 / ACF.GunInaccuracyBias))
			local AimSpread = (Dir + BSpread):GetNormalized()

			self:ShootBullet(Ply:GetShootPos(), AimSpread)
		end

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
include("acf_sweps/cw_handling.lua").Apply(SWEP, "shotgun")
