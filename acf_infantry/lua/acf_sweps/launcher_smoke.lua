if SERVER then AddCSLuaFile() end
if ACFInfantryLauncherSmoke then return ACFInfantryLauncherSmoke end
local M = {}
ACFInfantryLauncherSmoke = M
local Native = include("acf_sweps/native_acf.lua")

function M.Convert(caliber, velocity)
    local class = Native.Type("ACF.Ammunition.SM")
    if not class then return end
    local ammo = class()
    ammo.Weapon = {ID = "ACF.Guns.SmokeLauncher", Caliber = caliber,
        CaliberLimits = {Base = caliber, Min = caliber, Max = caliber},
        Round = {MaxLength = 17.5, PropLength = 0.01}}
    Native.SetLengths(ammo, 17.49, 0.01)
    ammo.FillerRatio, ammo.SmokeWPRatio, ammo.Tracer = 1, 0.07, false
    ammo:VerifyData()
    local round = ammo:BaseConvert()
    round.MuzzleVel = velocity
    return round
end

local function Cloud(position, round)
    local data = EffectData()
    data:SetOrigin(position)
    data:SetScale(math.max((round.FillerMass or 0) * 8 * ACF.MeterToInch, 0))
    data:SetMagnitude(math.max((round.WPMass or 0) * 8 * ACF.MeterToInch, 0))
    data:SetRadius(round.Caliber)
    data:SetStart(Vector(190, 195, 200))
    data:SetSurfaceProp(30)
    util.Effect("acf_infantry_safe_smoke", data, true, true)
end

function M.Fire(weapon, position, direction)
    local owner = weapon:GetOwner()
    local round = table.Copy(weapon.Bullet)
    round.Owner, round.Gun, round.Pos = owner, weapon, position
    round.Crate = weapon:EntIndex()
    round.Filter = {owner, weapon}
    if owner:InVehicle() then round.Filter[#round.Filter + 1] = owner:GetVehicle() end
    round.Flight = direction * weapon.ACFMuzzleVel * ACF.MeterToInch + owner:GetVelocity()
    round.Fuze = 15
    round.CrateProfile = 1
    -- AP is only the client flight/impact presentation. Do not run native SM
    -- impact handlers: they can create damaging WP clouds in extensions.
    round.AmmoType = "ACF.Ammunition.AP"
    local base = Native.Type("ACF.Ammunition.AP")
    local safe = setmetatable({
        PropImpact = function() return false end,
        WorldImpact = function() return false end,
        OnFlightEnd = function(_, bullet, trace)
            if bullet.InfantrySmokeScheduled then return end
            bullet.InfantrySmokeScheduled = true
            local hit = not bullet.DetByFuze and trace and trace.Hit
            local origin = hit and (trace.HitPos + trace.HitNormal * 2) or bullet.Pos
            Cloud(origin, bullet) -- Contact deploys now; in-flight fuze ends at 15 seconds.
            ACF.Ballistics.RemoveBullet(bullet)
        end,
    }, {__index = base})
    -- CreateBullet calls PreCalcFlight before its first collision calculation.
    -- Override this bullet only, never the shared ACF ammunition class.
    round.PreCalcFlight = function(bullet) bullet.TypeDef = safe end
    return ACF.Ballistics.CreateBullet(round)
end

function M.Apply(weapon, smokeCaliber, mixed)
    local normal = {Caliber = weapon.Caliber, ACFType = weapon.ACFType, Bullet = table.Copy(weapon.Bullet)}
    local oldThink, oldReload, oldShoot = weapon.Think, weapon.Reload, weapon.ShootBullet
    local oldCanFire, oldShot, oldHolster = weapon.CanPrimaryAttack, weapon.PostShot, weapon.Holster
    weapon.InfantrySmokeSelectable, weapon.InfantryMixedSmoke = true, mixed == true
    function weapon:GetLauncherQueue()
        if not mixed then return "" end
        local queue = self:GetNW2String("InfantryLauncherQueue", "")
        if SERVER and #queue ~= math.max(self:Clip1(), 0) then
            -- Initial cylinders are HE; preserve stored order across holsters.
            queue = string.sub(queue, 1, math.max(self:Clip1(), 0))
            queue = queue .. string.rep("H", math.max(self:Clip1() - #queue, 0))
            self:SetNW2String("InfantryLauncherQueue", queue)
        end
        return queue
    end
    function weapon:UpdateLauncherAmmo()
        local queue = self:GetLauncherQueue()
        local smoke = mixed and string.sub(queue, 1, 1) == "S"
            or not mixed and self:GetNW2Bool("InfantryLauncherSmoke", false)
        if self.InfantryAppliedSmoke == smoke then return true end
        self.InfantrySmokeRound = self.InfantrySmokeRound or M.Convert(smokeCaliber, self.ACFMuzzleVel)
        if smoke and not self.InfantrySmokeRound then return false end
        local round = table.Copy(smoke and self.InfantrySmokeRound or normal.Bullet)
        self.Caliber, self.ACFType = smoke and smokeCaliber or normal.Caliber, smoke and "SM" or normal.ACFType
        self.Bullet, self.InfantryAppliedSmoke = round, smoke
        self.CalcRun, self.PenText = false, nil
        if SERVER and self.InfantrySmokeRound then
            -- Native ACF crate profiles keep HE/smoke tracer metadata stable
            -- even when the next cylinder chamber is a different type.
            local data = self.InfantrySmokeRound
            self:SetNW2Float("Caliber#1", data.Diameter or data.Caliber)
            self:SetNW2Float("ProjMass#1", data.ProjMass)
            self:SetNW2Float("DragCoef#1", data.DragCoef)
            self:SetNW2Float("FillerMass#1", 0)
            self:SetNW2Float("WPMass#1", 0)
            self:SetNW2Float("Tracer#1", 1)
            self:SetNW2String("AmmoType#1", "ACF.Ammunition.AP")
        end
        return true
    end
    function weapon:Reload()
        if CLIENT then return oldReload(self) end
        local owner = self:GetOwner()
        if not IsValid(owner) or not owner:Alive() then return end
        local toggle = owner:KeyDown(IN_USE) and owner:KeyPressed(IN_RELOAD)
        if mixed then
            self:GetLauncherQueue()
            if toggle then
                if not M.Convert(smokeCaliber, self.ACFMuzzleVel) then return end
                self:SetNW2Bool("InfantryLauncherSmoke", not self:GetNW2Bool("InfantryLauncherSmoke", false))
                -- During a reload this changes the next insert, never a loaded chamber.
                if self.Reloading then return end
            end
            return oldReload(self)
        end
        if self.Reloading then return end
        if toggle then
            if self:Clip1() + self:Ammo1() <= 0 then return end
            local smoke = not self:GetNW2Bool("InfantryLauncherSmoke", false)
            if smoke and not M.Convert(smokeCaliber, self.ACFMuzzleVel) then return end
            owner:SetAmmo(owner:GetAmmoCount(self.Primary.Ammo) + math.max(self:Clip1(), 0), self.Primary.Ammo)
            self:SetClip1(0)
            self:SetNW2Bool("InfantryLauncherSmoke", smoke)
            self:UpdateLauncherAmmo()
        end
        return oldReload(self)
    end
    function weapon:Think()
        self:UpdateLauncherAmmo()
        local before = self:Clip1()
        local stage = self.M32ReloadStage
        oldThink(self)
        if SERVER and mixed then
            if self:Clip1() > before then
                local queue = self:GetNW2String("InfantryLauncherQueue", "")
                local inserted = self.InfantryPendingSmoke and "S" or "H"
                self:SetNW2String("InfantryLauncherQueue", queue .. inserted)
            end
            if self.M32ReloadStage == "insert" and (stage ~= "insert" or self:Clip1() > before) then
                self.InfantryPendingSmoke = self:GetNW2Bool("InfantryLauncherSmoke", false)
            end
        end
    end
    function weapon:CanPrimaryAttack()
        if self.Reloading then return false end
        if not self:UpdateLauncherAmmo() then return false end
        return oldCanFire(self)
    end
    function weapon:ShootBullet(position, direction)
        if self.InfantryAppliedSmoke then
            if SERVER then return M.Fire(self, position, direction) end
        else
            return oldShoot(self, position, direction)
        end
    end
    function weapon:PostShot(count)
        -- Capture order before Clip1 is reduced by the shared firing routine.
        local queue = SERVER and mixed and self:GetLauncherQueue()
        oldShot(self, count)
        if queue then self:SetNW2String("InfantryLauncherQueue", string.sub(queue, count + 1)) end
    end
    function weapon:Holster(...)
        local result = oldHolster(self, ...)
        if result ~= false then self.InfantryPendingSmoke = nil end
        return result
    end
end
return M
