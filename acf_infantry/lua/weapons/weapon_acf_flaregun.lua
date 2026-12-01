AddCSLuaFile()
include("weapon_acf_base.lua")
local PlayerDamage = include("acf_sweps/player_damage.lua")
local Countermeasure = SERVER and include("acf_sweps/flare_countermeasure.lua")
SWEP.Base = "weapon_acf_base"
SWEP.PrintName = "ACF Flare Launcher"
SWEP.Category = "ACF Infantry"
SWEP.SubCategory = "Launchers"
SWEP.Spawnable = true
SWEP.AdminOnly = false
-- Use GMod's standard hand-compatible pistol viewmodel.
SWEP.ViewModel = "models/weapons/c_pistol.mdl"
SWEP.WorldModel = "models/weapons/w_pistol.mdl"
SWEP.UseHands = true
SWEP.DrawViewModel = true
SWEP.ViewModelFOV = 62
SWEP.ViewModelFlip = false
SWEP.HoldType = "pistol"
SWEP.Slot = 1
SWEP.SlotPos = 2
SWEP.IconOverride = "vgui/acf_sweps/flare_gun.png"
SWEP.ACFMenuImage = nil -- Use Infantry's matching model-rendered firearm tile.
SWEP.Primary.ClipSize = 1
SWEP.Primary.DefaultClip = 101
SWEP.Primary.Ammo = "ACFInfantryFlare"
SWEP.Primary.Automatic = false
SWEP.Primary.Delay = 2
SWEP.ShotSound = ")acf_infantry/flare/launch.wav"
SWEP.Spread = .25
SWEP.RecoilMod = .25
SWEP.CarrySpeedMul = 1
SWEP.Caliber = 26.5
SWEP.ACFProjMass = .03
SWEP.ACFType = "AP" -- Base HUD metadata only; this SWEP fires a physical countermeasure.
SWEP.ACFMuzzleVel = 13000 / 39.37
SWEP.Tracer = 0
SWEP.InfantryAlwaysFire = true
SWEP.Scope = false
SWEP.Zoom = 1.2
SWEP.IronSightPos = Vector(-5.8, -2, 2.8)
SWEP:SetupACFBullet()
local BaseDeploy = SWEP.Deploy
function SWEP:Deploy()
    local owner = self:GetOwner()
    if IsValid(owner) then
        owner:DrawViewModel(true)
        local vm = owner:GetViewModel()
        if IsValid(vm) then
            vm:SetNoDraw(false)
            vm:SetWeaponModel(self.ViewModel, self)
        end
    end
    return BaseDeploy(self)
end
function SWEP:PrimaryAttack()
    if not self:CanPrimaryAttack() then return end
    if SERVER then
        if not Countermeasure.Ready() then
            self:SetNextPrimaryFire(CurTime() + .25)
            return
        end
        local owner = self:GetOwner()
        local origin, direction = owner:GetShootPos(), owner:GetAimVector()
        local muzzle = origin + direction * 12
        local clearance = util.TraceHull({start = origin, endpos = muzzle,
            mins = Vector(-2, -2, -2), maxs = Vector(2, 2, 2), filter = {owner, self}, mask = MASK_SHOT})
        if clearance.StartSolid then self:SetNextPrimaryFire(CurTime() + .2) return end
        local flare = ents.Create("acf_infantry_flare")
        if not IsValid(flare) then return end
        flare.Thrower, flare.Gun, flare.Shot = owner, self, PlayerDamage.Shot(self)
        flare:SetPos(clearance.Hit and origin or muzzle); flare:SetAngles(direction:Angle())
        flare:SetOwner(owner); flare:Spawn()
        if CPPI and flare.CPPISetOwner then flare:CPPISetOwner(owner) end
        local physics = flare:GetPhysicsObject()
        if not IsValid(physics) then flare:Remove() return end
        physics:EnableMotion(true)
        physics:EnableDrag(false)
        physics:SetDamping(0, 0)
        physics:Wake()
        physics:SetVelocityInstantaneous(direction * 3250 + owner:GetVelocity())
    end
    self:Recoil(self:GetPunch())
    self:PostShot(1)
    self:SetNextPrimaryFire(CurTime() + self.Primary.Delay)
end
function SWEP:BuildWepSelectionText()
    self.ControlText = {"Left click: Fire flare", "Reload: Load flare", "B: Safety"}
    self.DisplayText = {"30 direct + up to 15 burn damage / 3s", "15% player slowdown / 3s",
        "80% per eligible IR / radar missile", "Expires 5s after launch"}
end
