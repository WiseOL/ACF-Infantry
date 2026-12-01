if SERVER then AddCSLuaFile("acf_sweps/crosshair.lua") end
local InfantryCrosshair = CLIENT and include("acf_sweps/crosshair.lua") or nil
-- Original ACF adapter informed by the supplied Customizable Weaponry 2.0
-- spread/recoil behavior and weapon tuning. No CW runtime or assets required.
if SERVER then AddCSLuaFile() end
if ACFSwepsCWHandling then return ACFSwepsCWHandling end
local M = {}
ACFSwepsCWHandling = M
-- recoil, hip cone, aimed cone, velocity sensitivity, max bloom, shot bloom, cooldown
M.Profiles = {
    akm   = {1.2, .043, .0055, 1.6, .055, .0095, .15},
    ar15  = {1.05, .045, .003, 1.8, .052, .007, .13},
    famas = {1.05, .045, .0025, 1.7, .055, .007, .16},
    g3    = {1.5, .05, .002, 2, .06, .01, .17},
    svd   = {1.85, .06, .0015, 2.5, .08, .015, .25},
    l115  = {2.5, .075, .001, 2.5, .2, .01, 1.55},
    deagle= {2.8, .045, .011, 1.35, .06, .02, .32},
    mr96  = {2.6, .039, .01, 1.35, .06, .02, .25},
    mp5   = {.63, .035, .009, 1.5, .03, .005, .13},
    -- No direct donors in the attached pack: explicit ACF-specific adaptations.
    glock = {.75, .04, .01, 1.35, .04, .007, .13},
    m249  = {1.1, .055, .006, 2.3, .07, .008, .17},
    m1919 = {1.5, .06, .005, 2.5, .08, .01, .2},
    shotgun={2, .06, .015, 2, .08, .02, .6},
}
function M.UpdateBloom(self, now)
    local p = self.CWHandlingProfile
    local previous = self.CWBloomTime or now
    local dt = math.max(0, now - math.max(previous, self.CWRecoverAt or 0))
    local speed = self.CWRecoverSpeed or 1
    -- Integrate CW's accelerating recovery, rather than depending on frame rate.
    local ramp = math.min(dt, (1 - speed) / 5)
    local decay = .5 * (speed * ramp + 2.5 * ramp * ramp + dt - ramp)
    self.CWBloom = math.Clamp((self.CWBloom or 0) - decay, 0, p[5])
    self.CWRecoverSpeed = math.min(1, speed + 5 * dt)
    self.CWBloomTime = now
    return self.CWBloom
end
function M.Cone(self)
    local p, owner = self.CWHandlingProfile, self:GetOwner()
    if not IsValid(owner) or not owner:IsPlayer() then return p[2] end
    local aimed = self:GetNWBool("iron", false) and not owner:IsSprinting()
    local crouched = owner:Crouching()
    local base = aimed and p[3] or p[2]
    if crouched then base = base * (aimed and .9 or .75) end
    local cone = base + M.UpdateBloom(self, CurTime())
    local movement = owner:GetAbsVelocity():Length() / 10000 * p[4]
    cone = aimed and math.min(cone + movement * 3, p[2]) or cone + movement
    cone = cone + (self.CWTurnSpread or 0)
    if not owner:IsOnGround() then cone = cone * 3 end
    return math.Clamp(cone, 0, .09 + p[5])
end
function M.Apply(weapon, profileName)
    local profile = assert(M.Profiles[profileName], "Unknown ACF handling profile")
    weapon.CWHandlingProfile = profile
    weapon.CWHandlingName = profileName
    local oldThink, oldShot = weapon.Think, weapon.PostShot
    function weapon:GetAimMod()
        -- CW cones are tangent-space values; ACF firing code expects degrees.
        local divisor = self:GetClass() == "weapon_acf_m3shotgun" and .375 or self.Spread
        return math.deg(math.atan(M.Cone(self))) / math.max(divisor, .00001)
    end
    function weapon:Recoil()
        if self:Clip1() <= 0 or self.Reloading or self:GetNW2Bool("ACFInfantrySafety", false)
            or self:GetNW2Bool("ACFInfantryTriggerRelease", false) then return end
        local owner = self:GetOwner()
        if not IsValid(owner) or not owner:IsPlayer() then return end
        local p = self.CWHandlingProfile
        local modifier = owner:Crouching() and .75 or 1
        if self:GetNWBool("iron", false) then modifier = modifier * .85 end
        if owner.IsProne and owner:IsProne() then modifier = modifier * .65 end
        modifier = modifier + M.UpdateBloom(self, CurTime()) / p[5] * .5
        modifier = modifier * .85 * (self.CWRecoilMultiplier or 1) -- General reduction plus per-weapon tuning.
        if (game.SinglePlayer() and SERVER) or (not game.SinglePlayer() and CLIENT and IsFirstTimePredicted()) then
            local angle = owner:EyeAngles()
            angle.p = math.Clamp(angle.p - p[1] * .5 * modifier, -89, 89)
            angle.y = angle.y + math.Rand(-1, 1) * p[1] * .5 * modifier
            owner:SetEyeAngles(angle)
        end
        owner:ViewPunch(Angle(-p[1] * 1.25 * modifier, 0, 0))
    end
    function weapon:PostShot(count)
        oldShot(self, count)
        if SERVER or IsFirstTimePredicted() then
            local p = self.CWHandlingProfile
            local bloom = M.UpdateBloom(self, CurTime())
            self.CWBloom = math.min(p[5], bloom + p[6] * (self:GetOwner():Crouching() and .75 or 1))
            self.CWRecoverAt = CurTime() + p[7]
            self.CWRecoverSpeed = math.max(0, (self.CWRecoverSpeed or 1) - .2)
        end
    end
    function weapon:Think()
        if oldThink then oldThink(self) end
        local owner = self:GetOwner()
        if not IsValid(owner) then return end
        local now, direction = CurTime(), owner:GetAimVector()
        local dt = math.Clamp(now - (self.CWTurnTime or now), 0, .1)
        if dt > 0 then
            local change = self.CWLastAim and (direction - self.CWLastAim):Length() * .5 or 0
            self.CWTurnSpread = Lerp(math.min(dt * 10, 1), self.CWTurnSpread or 0, change)
        end
        self.CWTurnTime, self.CWLastAim = now, direction
    end
    function weapon:DoDrawCrosshair(x, y)
        if InfantryCrosshair and InfantryCrosshair.Draw(self, x, y) then return true end
        if self.HideHipFireCrosshair and not self:GetNWBool("iron", false) then return true end
        local projected = Vector(100, 0, 0)
        projected:Rotate(Angle(math.deg(math.atan(M.Cone(self))), 0, 0))
        projected:Rotate(EyeAngles())
        local size = math.abs((EyePos() + projected):ToScreen().y - ScrH() * .5)
        surface.SetDrawColor(255, 255, 255)
        surface.DrawLine(x - size, y, x - size - 10, y)
        surface.DrawLine(x, y + size, x, y + size + 10)
        surface.SetDrawColor(0, 0, 0)
        surface.DrawLine(x + size, y, x + size + 10, y)
        surface.DrawLine(x, y - size, x, y - size - 10)
        return true
    end
end
return M
