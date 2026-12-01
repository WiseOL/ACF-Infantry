AddCSLuaFile("shared.lua")
AddCSLuaFile("cl_init.lua")
include("shared.lua")
local Countermeasure = include("acf_sweps/flare_countermeasure.lua")
local Damage = include("acf_sweps/player_damage.lua")
function ENT:Initialize()
    self:SetModel("models/Items/AR2_Grenade.mdl")
    -- The visual model need not contain a compiled collision mesh.
    self:PhysicsInitSphere(2, "metal")
    self:SetCollisionBounds(Vector(-2, -2, -2), Vector(2, 2, 2))
    self:SetMoveType(MOVETYPE_VPHYSICS)
    self:SetCollisionGroup(COLLISION_GROUP_PROJECTILE)
    self:SetCustomCollisionCheck(true)
    self:SetGravity(.1)
    self.StartTime = CurTime()
    self.ExpiresAt = self.StartTime + Countermeasure.Lifetime
    SafeRemoveEntityDelayed(self, Countermeasure.Lifetime)
    self.LastPosition = self:GetPos()
    local physics = self:GetPhysicsObject()
    if IsValid(physics) then
        physics:SetMass(.1); physics:EnableMotion(true); physics:EnableDrag(false); physics:SetDamping(0, 0); physics:Wake()
    end
    Countermeasure.Add(self)
end
function ENT:Consume()
    if self.Consumed then return end
    self.Consumed = true
    Countermeasure.Remove(self) -- Release affected missiles immediately.
    self:Remove()
end
function ENT:StepContact(target)
    if self.Consumed or not self.HitSurface or self.ExpiresAt <= CurTime() or not IsValid(target) or not target:IsPlayer() or not target:Alive() then return false end
    local position, feet = self:GetPos(), target:GetPos()
    local delta = position - feet
    if delta.x * delta.x + delta.y * delta.y > 20 * 20 or delta.z < -4 or delta.z > 20 then return false end
    local trace = util.TraceLine({start = position, endpos = feet + Vector(0, 0, 8),
        filter = {self, target}, mask = MASK_SOLID})
    if trace.Hit then return false end
    -- Burn-only contact does not deal impact damage or add a new movement slow.
    Damage.Burn(target, self.Thrower, self.Gun, true)
    self:Consume()
    return true
end
function ENT:Contact(target, position, normal, hitgroup, hitWorld)
    if self.Consumed then return end
    if target == self.Thrower and not self.HitSurface then return end
    local valid = IsValid(target)
    local character = valid and (target:IsPlayer() or target:IsNPC() or target:IsNextBot())
    if not self.HitSurface and (hitWorld or valid and not character) then
        self.HitSurface = true
    end
    if valid and target:IsPlayer() and self.HitSurface then
        self:StepContact(target)
        return
    end
    if valid and target:IsPlayer() and target ~= self.Thrower then
        if not self.ContactDone and self.Shot then
            self.ContactDone = true
            Damage.Hit(self.Shot, self.Thrower, self.Gun,
                {Entity = target, HitPos = position, HitGroup = hitgroup or 0}, self:GetVelocity():GetNormalized())
        end
        self:Consume()
        return
    end
    if self.ContactDone then return end
    self.ContactDone = true
    if not valid or target == self.Thrower or not self.Shot then return end
    Damage.Hit(self.Shot, self.Thrower, self.Gun,
        {Entity = target, HitPos = position, HitGroup = hitgroup or 0}, self:GetVelocity():GetNormalized())
end
function ENT:PhysicsCollide(data)
    self:Contact(data.HitEntity, data.HitPos, data.HitNormal, nil, data.HitEntity == game.GetWorld())
end
function ENT:Think()
    if not Countermeasure.Alive(self) then self:Remove() return end
    local position = self:GetPos()
    if not self.ContactDone or not self.HitSurface then
        local trace = util.TraceHull({start = self.LastPosition, endpos = position,
            mins = Vector(-2, -2, -2), maxs = Vector(2, 2, 2),
            filter = {self, self.Thrower, self.Gun}, mask = MASK_SHOT})
        if trace.HitSky then self:Remove() return end
        if trace.Hit then self:Contact(trace.Entity, trace.HitPos, trace.HitNormal, trace.HitGroup, trace.HitWorld) end
    end
    if self.Consumed then return end
    if self.HitSurface and CurTime() >= (self.NextStepCheck or 0) then
        self.NextStepCheck = CurTime() + .05
        for _, target in ipairs(player.GetAll()) do
            if self:StepContact(target) then return end
        end
    end
    self.LastPosition = position
    self:NextThink(CurTime() + .02)
    return true
end
function ENT:OnRemove() Countermeasure.Remove(self) end
function ENT:CanTool() return false end
