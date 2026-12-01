include("shared.lua")
local glow = Material("sprites/light_glow02_add")
function ENT:Initialize()
    ParticleEffectAttach("ACFM_Flare", PATTACH_ABSORIGIN_FOLLOW, self, 0)
end
function ENT:Draw()
    self:DrawModel()
    if self:WaterLevel() >= 2 then self:StopParticles() return end
    render.SetMaterial(glow)
    render.DrawSprite(self:GetPos(), 32, 32, Color(255, 180, 80))
    local light = DynamicLight(self:EntIndex())
    if light then
        light.pos = self:GetPos(); light.r = 255; light.g = 160; light.b = 65
        light.brightness = 2; light.Decay = 512; light.Size = 192; light.DieTime = CurTime() + .1
    end
end
function ENT:OnRemove() self:StopParticles() end
