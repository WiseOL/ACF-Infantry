function EFFECT:Init(data)
    local emitter = ParticleEmitter(data:GetOrigin())
    if not emitter then return end
    for _ = 1, 8 do
        local particle = emitter:Add("effects/fire_cloud1", data:GetOrigin())
        if particle then
            particle:SetVelocity(VectorRand() * 35 + Vector(0, 0, 25))
            particle:SetDieTime(math.Rand(.25, .6)); particle:SetStartAlpha(190); particle:SetEndAlpha(0)
            particle:SetStartSize(3); particle:SetEndSize(8); particle:SetRoll(math.Rand(0, 360))
            particle:SetColor(255, 170, 60)
        end
    end
    emitter:Finish()
end
function EFFECT:Think() return false end
function EFFECT:Render() end
