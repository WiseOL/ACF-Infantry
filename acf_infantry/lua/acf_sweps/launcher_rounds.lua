-- Current upstream ACF-3 class/round and crate-free missile APIs.
if SERVER then AddCSLuaFile() end
local Native = include("acf_sweps/native_acf.lua")
local M = {}
local function Report(event, weapon, fields)
    if SERVER and ACFInfantryDiagnostics then ACFInfantryDiagnostics.Log(event, weapon, fields) end
end
local function Type(name) return Native.Type(name) end
local function Convert(weapon)
    local missileName = weapon.InfantryMissileClass or ("ACF.Missiles.AntiTankGuided." .. (weapon.InfantryMissile or ""))
    local gunClass = Type(weapon.InfantryMissile and missileName or (weapon.InfantryGunClass or "ACF.Guns.Cannon"))
    local ammoClass = Type("ACF.Ammunition." .. weapon.ACFType)
    if not gunClass or not ammoClass then return false end
    local projectile = weapon.InfantryProjectile or (weapon.InfantryMissile and gunClass.Round.ProjLength) or 9
    local propellant = weapon.InfantryPropellant or (weapon.InfantryMissile and gunClass.Round.PropLength) or 39
    local input = Native.RoundInputs(projectile, propellant)
    input.FillerRatio = weapon.InfantryFillerRatio or 1
    input.StandoffRatio = weapon.InfantryStandoffRatio or 0
    -- Current HEAT uses a normalized cone field. 1 means the configured 90 degrees;
    -- setting only legacy LinerAngle would be ignored by the class default (0).
    input.LinerAngleRatio = weapon.InfantryLinerAngleRatio or ((weapon.InfantryLinerAngle or 90) == 90 and 1 or nil)
    input.Tracer = false
    input.CoreScale = -1 -- Keep existing APCR's legacy steel-core balance, not a new tungsten round.
    local ammo, data
    if SERVER and weapon.InfantryMissile then
        if not Native.MissilesReady() then return false end
        local spec, err = ACF.Missiles.CreateSpec({
            Missile = missileName, AmmoType = "ACF.Ammunition." .. weapon.ACFType,
            Ammo = input,
            Guidance = {Type = weapon.InfantryGuidance or "ACF.Missiles.Guidance.WireSACLOS"},
            Fuze = {Type = weapon.InfantryFuze or "ACF.Missiles.Fuze.Contact", Data = {
                ArmingDelay = gunClass.ArmDelay or 0.1,
                FuzeDistance = weapon.InfantryFuzeDistance or 40,
            }},
        })
        if not spec then Report("Missile spec refused", weapon, {error = err}) return false end
        weapon.NativeMissileSpec = spec
        ammo, data = spec.Ammo, spec.BulletData
    else
        local gun = gunClass()
        gun.Caliber = weapon.Caliber
        ammo = ammoClass()
        ammo.Weapon = gun
        for key, value in pairs(input) do ammo[key] = value end
        ammo:VerifyData()
        data = SERVER and ammo:ServerConvert() or ammo:BaseConvert()
    end
    data.Type = weapon.ACFType
    data.AmmoType = "ACF.Ammunition." .. weapon.ACFType
    weapon.RoundData, weapon.Bullet, weapon.BulletData = ammo, data, data
    weapon.ACFMuzzleVel, weapon.ACFProjMass = data.MuzzleVel, data.ProjMass
    weapon.ACFHEATStandoff, weapon.ACFProjLen = data.Standoff or 0, data.ProjLength
    weapon.FillerMass = data.FillerMass or 0
    if SERVER and IsValid(weapon) then ammo:Network(weapon, data) end
    return true
end
local function ApplyNative(weapon)
    -- Populate the shared definition as well as each instance (ACF firing mutates bullets).
    weapon.FillerMass = weapon.FillerMass or 0
    weapon:SetupACFBullet()
    -- Q-menu/selection info reads the shared definition, before an instance is equipped.
    -- Previously it retained the placeholder (1 m/s, zero explosive filler).
    Convert(weapon)
    if CLIENT and weapon.ACFType == "HE" then
        function weapon:MeasurePenetration()
            if not self.RoundData then Convert(self) end
            local data = self.Bullet
            if not self.RoundData or not data or not data.FillerMass then
                self.PenText = "ACF round data unavailable"
                return
            end
            local stats = self.RoundData:GetDisplayData(data)
            self.PenText = string.format("HE: %.2f kg filler | %.1f m blast radius",
                data.FillerMass, stats.BlastRadius or 0)
        end
    end
    local baseInitialize = weapon.Initialize
    function weapon:Initialize()
        self.NativeRoundReady = Convert(self)
        baseInitialize(self)
    end
end
function M.ApplyAPCR(weapon)
    ApplyNative(weapon)
    local fire = weapon.PrimaryAttack
    function weapon:PrimaryAttack()
        if not self.NativeRoundReady then self.NativeRoundReady = Convert(self) end
        if not self.NativeRoundReady then return end
        return fire(self)
    end
end
function M.ApplyMissile(weapon)
    weapon.InfantryMissileBuild = "upstream-native-1"
    ApplyNative(weapon)
    local deploy, think, drawHUD = weapon.Deploy, weapon.Think, weapon.DrawHUD
    function weapon:Deploy()
        local result = deploy(self)
        if SERVER then self:SetNW2Float("InfantryArmedAt", CurTime() + (self.LauncherArmingTime or 3)) end
        return result
    end
    function weapon:Think()
        think(self)
        if SERVER then
            local owner = self:GetOwner()
            if IsValid(owner) then
                self.IsComputer = true
                self.Computer = self
                self.HitPos = util.TraceLine({start = owner:GetShootPos(),
                    endpos = owner:GetShootPos() + owner:GetAimVector() * 52488,
                    filter = {owner, self, self.LastFired}, mask = MASK_SHOT}).HitPos
            end
            local finish = self:GetNW2Float("InfantryReloadAt", 0)
            if finish > 0 and CurTime() >= finish then
                self:SetNW2Float("InfantryReloadAt", 0)
                if IsValid(owner) then
                    local amount = math.min(1 - self:Clip1(), owner:GetAmmoCount(self.Primary.Ammo))
                    if amount > 0 then self:SetClip1(self:Clip1() + amount) owner:RemoveAmmo(amount, self.Primary.Ammo) end
                end
                self.Reloading = false
            end
        end
    end
    function weapon:Reload()
        if self:Clip1() >= 1 or self:Ammo1() <= 0 or self:GetNW2Float("InfantryReloadAt", 0) > 0 then return end
        self:SendWeaponAnim(ACT_VM_RELOAD)
        self:SetNWBool("iron", false)
        self:SetNextPrimaryFire(CurTime() + self.LauncherReloadTime)
        if SERVER then
            self.Reloading = true
            self:SetNW2Float("InfantryReloadAt", CurTime() + self.LauncherReloadTime)
        end
    end
    function weapon:PrimaryAttack()
        if CurTime() < self:GetNW2Float("InfantryArmedAt", math.huge) then Report("Blocked: launcher arming", self) return end
        if self:GetNW2Float("InfantryReloadAt", 0) > 0 or not self:CanPrimaryAttack() then return end
        local owner = self:GetOwner()
        if not IsValid(owner) or not owner:KeyDown(IN_ATTACK2) then return end
        if SERVER then
            if not Native.MissilesReady() then return end
            if not Convert(self) then Report("Round conversion unavailable", self) return end
            Report("Converted shot", self, {projectile = self.Bullet.ProjLength,
                propellant = self.Bullet.PropLength, filler = self.Bullet.FillerMass,
                liner = self.Bullet.ConeAng, guidance = self.InfantryGuidance})
            local source = self
            local direction = owner:GetAimVector()
            local pos = owner:GetShootPos() + direction * 40
            -- Native launcher interface: no fake rack, ammo crate or parent entity.
            local launcher = {}
            function launcher:GetEntity() return IsValid(source) and source or nil end
            function launcher:GetMissileFilter() return {source, owner} end
            function launcher:GetLaunchOrigin()
                if IsValid(owner) then return owner:GetShootPos(), owner:GetAimVector():Angle() end
            end
            local missile, err = ACF.Missiles.Create(self.NativeMissileSpec, {
                Owner = owner, Pos = pos, Ang = direction:Angle(),
                Launcher = launcher, Filter = {owner, self},
            })
            if not IsValid(missile) then Report("Missile creation refused", self, {error = err}) return end
            if not self.InfantryAutonomous then
            local guidance = missile.GuidanceData
            -- Feed the native wire guidance from the player's aim directly.
            -- A held SWEP is not a Wire computer entity.
            -- Capture this instance, never the shared SWEP definition.
            local source = self
            function guidance:GetGuidance(entity)
                if not IsValid(owner) or not owner:Alive() or owner:GetActiveWeapon() ~= source
                    or not owner:KeyDown(IN_ATTACK2) then return {} end
                if self.WireSnapped then return {} end
                if not self:OnRange(entity) then self:SnapRope(entity) return {} end
                local start = owner:GetShootPos()
                local trace = util.TraceLine({start = start,
                    endpos = start + owner:GetAimVector() * 52488,
                    filter = {owner, source, entity}, mask = MASK_SHOT})
                return {TargetPos = trace.HitPos}
            end
            end
            if self.ACFType == "HE" then
                -- Keep native arming, impact/proximity detection, removal and motor
                -- shutdown; replace the synthetic missile-self prop hit with an
                -- explicit ACF explosion. Never create a second damaging bullet.
                function missile.FuzeData:HandleDetonation(entity, data)
                    if entity.InfantryHEExploded then return end
                    entity.InfantryHEExploded = true
                    local position = data.Pos or entity:GetPos()
                    local normal = entity.HitNormal
                    if normal then position = position + normal * 2 end
                    local filler = data.FillerMass or 0
                    local fragment = math.max((data.ProjMass or 0) - filler, 0.001)
                    if filler <= 0 then
                        ErrorNoHalt("[ACF Infantry] Stinger HE detonation has no filler.\n")
                        return
                    end
                    local info = ACF.Damage.Objects.DamageInfo(data.Owner, entity)
                    Report("HE damage call", entity, {filler = filler, fragment = fragment, position = position})
                    if ACFInfantryDiagnostics then ACFInfantryDiagnostics.Exploding = entity end
                    ACF.Damage.createExplosion(position, filler, fragment, {entity}, info)
                    if ACFInfantryDiagnostics then ACFInfantryDiagnostics.Exploding = nil end
                    Report("HE damage call completed", entity)
                    local effect = EffectData()
                    effect:SetOrigin(position)
                    effect:SetScale(1)
                    util.Effect("Explosion", effect, true, true)
                end
            end
            if ACFInfantryDiagnostics then
                local guidance = missile.GuidanceData
                local getGuidance = guidance.GetGuidance
                local source = self
                function guidance:GetGuidance(entity)
                    local result = getGuidance(self, entity)
                    if CurTime() >= (self.InfantryNextTrace or 0) then
                        self.InfantryNextTrace = CurTime() + 1
                        Report("Guidance tick", source, {target = result and result.TargetPos,
                            wireSnapped = self.WireSnapped, enabled = entity.UseGuidance,
                            speed = entity.ACF_Velocity and entity.ACF_Velocity:Length()})
                    end
                    return result
                end
            end
            ACF.Missiles.Launch(missile, {Velocity = owner:GetVelocity(), Direction = direction})
            if self.OnInfantryMissileCreated then self:OnInfantryMissileCreated(missile) end
            Report("Missile launched", self, {
                projectile = missile.BulletData.ProjLength, propellant = missile.BulletData.PropLength,
                filler = missile.BulletData.FillerMass})
            self.LastFired = missile
            self:Recoil(self:GetPunch())
        end
        self:PostShot(1)
    end
    if CLIENT then
        local buildSelection = weapon.BuildWepSelectionText
        function weapon:BuildWepSelectionText()
            buildSelection(self)
            local data = self.Bullet
            self.DisplayText[#self.DisplayText + 1] = string.format(
                "Round: %.2f cm projectile / %.2f cm propellant", data.ProjLength or 0, data.PropLength or 0)
            self.DisplayText[#self.DisplayText + 1] = self.InfantryAutonomous and
                "Guidance: Infrared" or "Guidance: Wire (SACLOS)"
        end
        function weapon:DrawHUD()
            drawHUD(self)
            if ACFSwepsTheme and ACFSwepsTheme.VerticalHUD then return end
            local remaining = self:GetNW2Float("InfantryArmedAt", 0) - CurTime()
            local reload = self:GetNW2Float("InfantryReloadAt", 0) - CurTime()
            local label = reload > 0 and string.format("RELOADING %.1fs", reload)
                or remaining > 0 and string.format("ARMING %.1fs", remaining)
                or (self.InfantryAutonomous and "INFRARED | AIM AT TARGET AND FIRE" or "ARMED | HOLD AIM TO GUIDE")
            draw.SimpleText(label, "DermaDefaultBold", ScrW() / 2, ScrH() * 0.65,
                Color(70, 160, 230), TEXT_ALIGN_CENTER)
        end
    end
end
-- Movement caps are derived each tick; player speed settings and EPO are never overwritten.
local function Active(player)
    local weapon = player:GetActiveWeapon()
    if IsValid(weapon) and weapon.InfantryMissile and weapon.ArmingWalkMultiplier
        and weapon.ArmedSprintMultiplier then return weapon end
end
hook.Add("StartCommand", "ACFInfantryLauncherArming", function(player, command)
    local weapon = Active(player)
    if weapon and CurTime() < weapon:GetNW2Float("InfantryArmedAt", math.huge) then
        command:RemoveKey(IN_SPEED)
    end
end)
hook.Add("SetupMove", "ACFInfantryLauncherMovement", function(player, move)
    local weapon = Active(player)
    if not weapon or player:InVehicle() then return end
    local arming = CurTime() < weapon:GetNW2Float("InfantryArmedAt", math.huge)
    local cap = arming and player:GetWalkSpeed() * weapon.ArmingWalkMultiplier
        or move:KeyDown(IN_SPEED) and player:GetRunSpeed() * weapon.ArmedSprintMultiplier
        or nil
    if cap then
        move:SetMaxSpeed(math.min(move:GetMaxSpeed(), cap))
        move:SetMaxClientSpeed(math.min(move:GetMaxClientSpeed(), cap))
    end
end)
return M
