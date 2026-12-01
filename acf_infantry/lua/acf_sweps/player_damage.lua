if SERVER then AddCSLuaFile() end
-- Player balance plus contact incendiaries for NPCs. Never change global ACF ammunition classes.
local M = {}
M.BlastRadiusScale = 1.15 * 1.15 -- Another 15% over the previous blast radius.
M.BlastFillerScale = M.BlastRadiusScale ^ (1 / .33)
M.Values = {
    weapon_acf_ak47 = 30, weapon_acf_m4a1 = 25, weapon_acf_aug = 25,
    weapon_acf_sg550 = 26, weapon_acf_mp5 = 20, weapon_acf_glock = 17,
    weapon_acf_flaregun = 30, weapon_acf_deagle = 50, weapon_acf_357magnum = 55, weapon_acf_garand = 55,
    weapon_acf_kar98kscoped = 85, weapon_acf_lapua = 100,
    weapon_acf_30cal = 32, weapon_acf_m249 = 24, weapon_acf_m3shotgun = 7,
}
-- Peak player-only HE blast damage, before distance/armor/server modifiers.
M.HEValues = {weapon_acf_m32 = 120, weapon_acf_grenadelauncher = 90}
if SERVER then
    hook.Add("PlayerDeath", "ACFInfantryIncendiaryCleanup", function(target)
        timer.Remove("ACFInfantryIncendiary_" .. target:EntIndex())
    end)
    hook.Add("ACF_PreDamageEntity", "ACFInfantryPlayerHE", function(entity, _, info)
        if entity:IsPlayer() and info and info.InfantryPlayerHE then return false end
    end)
end
function M.PlayerBlast(position, radius, peak, owner, weapon)
    if radius <= 0 then return end
    for _, target in ipairs(player.GetAll()) do
        if IsValid(target) and target:Alive() then
            local hit = target:NearestPoint(position)
            local distance = position:Distance(hit)
            if distance < radius then
                local trace = util.TraceLine({start = position, endpos = target:WorldSpaceCenter(),
                    filter = IsValid(weapon) and weapon or nil, mask = MASK_SHOT})
                if not trace.Hit or trace.Entity == target then
                    local amount = peak * (1 - distance / radius)
                    local info = DamageInfo()
                    info:SetDamage(amount); info:SetDamageType(DMG_BLAST)
                    info:SetAttacker(IsValid(owner) and owner or game.GetWorld())
                    info:SetInflictor(IsValid(weapon) and weapon or game.GetWorld())
                    info:SetDamagePosition(position)
                    info:SetDamageForce((target:WorldSpaceCenter() - position):GetNormalized() * amount * 2)
                    target:TakeDamageInfo(info)
                end
            end
        end
    end
end
function M.AttachHE(weapon, round)
    local peak, owner = M.HEValues[weapon:GetClass()], weapon:GetOwner()
    if not peak or weapon.ACFType ~= "HE" then return end
    local previous = round.PreCalcFlight
    round.PreCalcFlight = function(bullet)
        if previous then previous(bullet) end
        if bullet.InfantryPlayerHEProxy then return end
        local original = bullet.TypeDef
        local proxy = setmetatable({}, {__index = original})
        function proxy:PropImpact(projectile, trace)
            if IsValid(trace.Entity) and trace.Entity:IsPlayer() then return false end
            return original.PropImpact(original, projectile, trace)
        end
        function proxy:OnFlightEnd(projectile, trace)
            if projectile.InfantryPlayerHEDetonated then return end
            projectile.InfantryPlayerHEDetonated = true
            -- Preserve contact offset/casing; increase effective explosive energy
            -- to obtain exactly 1.3225 times the native ACF blast radius.
            if not projectile.DetByFuze then
                projectile.Pos = trace.HitPos - projectile.Flight:GetNormalized() * (projectile.ProjLength * .39 * .5)
            end
            local damage = ACF.Damage
            local info = damage.Objects.DamageInfo(projectile.Owner, projectile.Gun)
            info.InfantryPlayerHE = true
            projectile.KillTime = ACF.Utilities.Clock.CurTime
            local blastFiller = projectile.FillerMass * M.BlastFillerScale
            damage.createExplosion(projectile.Pos, blastFiller,
                projectile.ProjMass - projectile.FillerMass, nil, info)
            -- Only our marked blast/fragment damage is suppressed for players.
            -- Props, vehicles and NPCs still use the native ACF explosion.
            M.PlayerBlast(projectile.Pos, damage.getBlastRadius(blastFiller), peak, owner, weapon)
            ACF.Ballistics.RemoveBullet(projectile)
        end
        bullet.TypeDef = proxy
        bullet.InfantryPlayerHEProxy = true
    end
end
function M.Enabled(weapon) return M.Values[weapon:GetClass()] ~= nil end
local function NPC(target)
    return (target.IsNPC and target:IsNPC()) or (target.IsNextBot and target:IsNextBot())
end
function M.Burn(target, owner, weapon, burnOnly)
    if NPC(target) then
        -- Let the engine provide visible flames and NPC burning behavior.
        -- Do not also apply the separate player burn timer on top of this.
        if target:Health() > 0 and target:WaterLevel() < 2 then target:Ignite(3, 0, owner, weapon) end
        return
    end
    if not burnOnly then target:SetNW2Float("ACFInfantryIncendiarySlowUntil", CurTime() + 3) end
    local key = "ACFInfantryIncendiary_" .. target:EntIndex()
    -- One timer per target: another hit refreshes three ticks, never stacks.
    timer.Create(key, 1, 3, function()
        if not IsValid(target) or not target:Alive() or target:WaterLevel() >= 2 then timer.Remove(key) return end
        local info = DamageInfo()
        info:SetDamage(5); info:SetDamageType(DMG_BURN)
        info:SetAttacker(IsValid(owner) and owner or game.GetWorld())
        info:SetInflictor(IsValid(weapon) and weapon or game.GetWorld())
        info:SetDamagePosition(target:WorldSpaceCenter())
        target:TakeDamageInfo(info)
    end)
end
function M.Shot(weapon)
    if not weapon.InfantryPlayerDamageShot then
        local fire = weapon.InfantryAlwaysFire or weapon:GetNW2Bool("InfantryFireRounds", false)
        weapon.InfantryPlayerDamageShot = {
            Fire = fire, Burned = setmetatable({}, {__mode = "k"}),
            Damage = weapon:GetClass() == "weapon_acf_m3shotgun"
                and (fire and 3 or weapon:GetNW2Bool("InfantryShotgunSlug", false) and 85 or 7)
                or (fire and 30 or M.Values[weapon:GetClass()]),
            Cap = weapon:GetClass() == "weapon_acf_m3shotgun"
                and not weapon:GetNW2Bool("InfantryShotgunSlug", false) and (fire and 60 or 110) or nil,
            Hits = setmetatable({}, {__mode = "k"}),
        }
    end
    return weapon.InfantryPlayerDamageShot
end
function M.Hit(shot, owner, weapon, trace, direction)
    local target = trace.Entity
    if not IsValid(target) or (not target:IsPlayer() and not (shot.Fire and NPC(target))) then return false end
    local group = trace.HitGroup
    local multiplier = group == HITGROUP_HEAD and 2
        or ((group == HITGROUP_LEFTARM or group == HITGROUP_RIGHTARM
        or group == HITGROUP_LEFTLEG or group == HITGROUP_RIGHTLEG) and 0.75 or 1)
    local amount = shot.Damage * multiplier
    if shot.Cap then
        local used = shot.Hits[target] or 0
        amount = math.min(amount, math.max(0, shot.Cap - used))
        shot.Hits[target] = used + amount
    end
    if amount > 0 then
        local info = DamageInfo()
        info:SetDamage(amount)
        info:SetDamageType(DMG_BULLET)
        info:SetAttacker(IsValid(owner) and owner or game.GetWorld())
        info:SetInflictor(IsValid(weapon) and weapon or game.GetWorld())
        info:SetDamagePosition(trace.HitPos)
        info:SetDamageForce(direction * amount * 0.3)
        -- Normal bullet armor and EntityTakeDamage hooks (including stim protection)
        -- remain in the engine damage path. Hitgroup scaling is applied once above.
        target:TakeDamageInfo(info)
        if shot.Fire and not shot.Burned[target] then
            shot.Burned[target] = true
            M.Burn(target, owner, weapon)
            local effect = EffectData(); effect:SetOrigin(trace.HitPos)
            util.Effect("acf_infantry_incendiary_hit", effect, true, true)
        end
    end
    return true
end
function M.Attach(weapon, round)
    if M.HEValues[weapon:GetClass()] then M.AttachHE(weapon, round) return end
    if not M.Enabled(weapon) then return end
    local shot, owner = M.Shot(weapon), weapon:GetOwner()
    local previous = round.PreCalcFlight
    round.PreCalcFlight = function(bullet)
        if previous then previous(bullet) end
        if bullet.InfantryPlayerDamageProxy then return end
        local original = bullet.TypeDef
        local proxy = setmetatable({}, {__index = original})
        function proxy:PropImpact(projectile, trace)
            if M.Hit(shot, owner, weapon, trace, projectile.Flight:GetNormalized()) then
                return false -- Stop at a handled character; do not also run ACF squishy damage.
            end
            return original.PropImpact(original, projectile, trace)
        end
        bullet.TypeDef = proxy
        bullet.InfantryPlayerDamageProxy = true
    end
end
return M
