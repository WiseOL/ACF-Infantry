AddCSLuaFile()
include("weapon_acf_base.lua")
local Animation = include("acf_sweps/named_animation.lua")
local ReloadAnimation = include("acf_sweps/m32_animation.lua")
SWEP.Base = "weapon_acf_base"
SWEP.PrintName = "ACF M32 MGL"
SWEP.Category = "ACF Infantry"
SWEP.SubCategory = "Launchers"
SWEP.IconOverride = "vgui/acf_sweps/m32_mgl.png"
SWEP.ACFMenuImage = "vgui/acf_sweps/m32_mgl.png"
SWEP.ACFMenuImageScale = 0.75
SWEP.Spawnable = true
SWEP.Slot = 4
SWEP.SlotPos = 1
SWEP.ViewModel = "models/weapons/v_milkor_mgl1.mdl"
SWEP.WorldModel = "models/weapons/w_milkor_mgl1.mdl"
SWEP.ViewModelFlip = true
SWEP.ViewModelFOV = 70
SWEP.UseHands = false -- Donor viewmodel already includes hands.
SWEP.HoldType = "shotgun"
SWEP.ShotSound = "weapons/m79/40mmthump.wav"
SWEP.Primary.ClipSize = 6
SWEP.Primary.DefaultClip = 106
SWEP.Primary.Ammo = "SMG1_Grenade"
SWEP.Primary.Automatic = false
SWEP.Primary.Delay = 0.4
SWEP.CarrySpeedMul = 1
SWEP.Spread = 0.375
SWEP.RecoilMod = 0.5
SWEP.Caliber = 40
SWEP.ACFType = "HE"
SWEP.ACFProjMass = 0.23
SWEP.FillerMass = 0.12
SWEP.ACFProjLen = 4
SWEP.ACFMuzzleVel = 90
SWEP.Tracer = 0
SWEP.BulletModel = "models/weapons/w_40mm_grenade_launched.mdl"
SWEP.BulletScale = 1
SWEP.IronSightPos = Vector(0, 0, 0)
SWEP.IronSightAng = Vector(0, 0, 0)
SWEP.InfantryScopedCrosshair = true -- Use the shared default aiming mark inside this optic.
SWEP.Scope = true -- Use the shared ACF optic overlay, not a second attached sight.
SWEP.Zoom = 1.4
SWEP.Recovery = 2.5
SWEP.Handling = 0.5
SWEP:SetupACFBullet()
-- Explicit total grenade mass, including the configured filler.
SWEP.Bullet.ProjMass = SWEP.ACFProjMass
SWEP.Bullet.DragCoef = SWEP.Bullet.ProjArea * 0.0001 / SWEP.ACFProjMass

-- Native Milkor Mk1 model durations: (frames - 1) / 30 fps.
local ReloadOpen, ReloadInsert, ReloadClose = 25 / 30, 16 / 30, 18 / 30
local BaseThink, BaseHolster = SWEP.Think, SWEP.Holster
function SWEP:SendWeaponAnim(activity)
    if not SERVER then return end -- One owner-client transport, no duplicate playback.
    if activity == ACT_VM_DRAW then Animation.PlayOwner(self, "draw", 0.8)
    elseif activity == ACT_VM_PRIMARYATTACK then Animation.PlayOwner(self, "shoot1", self.Primary.Delay) end
end
function SWEP:Reload()
    if CLIENT or self.Reloading then return end
    local owner = self:GetOwner()
    if not IsValid(owner) or not owner:Alive() or self:Clip1() >= 6 or self:Ammo1() <= 0 then return end
    local rounds = math.min(6 - self:Clip1(), self:Ammo1())
    self.Reloading = true
    self:SetNW2Bool("M32ReloadActive", true)
    self.M32ReloadStage = "open"
    self.M32NextStage = CurTime() + ReloadOpen
    self:SetNW2Float("M32ReloadUntil", CurTime() + ReloadOpen + rounds * ReloadInsert + ReloadClose)
    self:SetNWBool("iron", false)
    self:SetNextPrimaryFire(self.M32NextStage)
    owner:SetAnimation(PLAYER_RELOAD)
    ReloadAnimation.Start(self, "start_reload", ReloadOpen)
end
function SWEP:CloseCylinder()
    self.M32ReloadStage = "close"
    self.M32NextStage = CurTime() + ReloadClose
    self:SetNextPrimaryFire(self.M32NextStage)
    ReloadAnimation.Start(self, "after_reload", ReloadClose)
end
function SWEP:Think()
    if CLIENT then self.Reloading = self:GetNW2Bool("M32ReloadActive", false) end
    BaseThink(self)
    if SERVER and self.Reloading then self:SetNWBool("iron", false) end
    if CLIENT then
        if not self.Reloading and self:GetNW2String("M32AnimationName", "") == "" then Animation.Idle(self, "idle") end
        return
    end
    if not self.Reloading or CurTime() < (self.M32NextStage or 0) then return end
    local owner = self:GetOwner()
    if not IsValid(owner) or not owner:Alive() then return end
    if self.M32ReloadStage == "close" then
        ReloadAnimation.Clear(self)
        self.Reloading = false
        self.M32ReloadStage = nil
        self:SetNW2Float("M32ReloadUntil", 0)
        self:SetNW2Bool("M32ReloadActive", false)
    elseif self.M32ReloadStage == "insert" then
        if self:Ammo1() > 0 then
            owner:RemoveAmmo(1, self.Primary.Ammo)
            self:SetClip1(self:Clip1() + 1)
        end
        self.M32ReloadStage = "open"
    end
    if self.Reloading and self.M32ReloadStage == "open" then
        if self:Clip1() >= 6 or self:Ammo1() <= 0 then self:CloseCylinder() return end
        self.M32ReloadStage = "insert"
        self.M32NextStage = CurTime() + ReloadInsert
        self:SetNextPrimaryFire(self.M32NextStage)
        ReloadAnimation.Start(self, "insert", ReloadInsert)
    end
end
local BaseCanFire = SWEP.CanPrimaryAttack
function SWEP:CanPrimaryAttack()
    if self.Reloading or self:GetNW2Bool("M32ReloadActive", false) then return false end
    return BaseCanFire(self)
end
function SWEP:Holster()
    ReloadAnimation.Clear(self)
    -- Cancel only unfinished reload work; already inserted rounds stay loaded.
    self.Reloading = false
    self.M32ReloadStage = nil
    self.M32NextStage = nil
    if SERVER then
        self:SetNW2Float("M32ReloadUntil", 0)
        self:SetNW2Bool("M32ReloadActive", false)
    end
    BaseHolster(self)
    -- The shared base can mark an empty weapon as reloading on holster.
    self.Reloading = false
    return true
end
function SWEP:OnDrop()
    ReloadAnimation.Clear(self)
    self.Reloading = false
    self.M32ReloadStage = nil
    self:SetNW2Float("M32ReloadUntil", 0)
        self:SetNW2Bool("M32ReloadActive", false)
end
if CLIENT then
    function SWEP:PreDrawViewModel(vm)
        if IsValid(self.M32Sight) then self.M32Sight:Remove(); self.M32Sight = nil end
        ReloadAnimation.Update(self, vm)
    end
    function SWEP:OnRemove()
        if IsValid(self.M32Sight) then self.M32Sight:Remove() end
    end
end

include("acf_sweps/launcher_smoke.lua").Apply(SWEP, 15, true)
