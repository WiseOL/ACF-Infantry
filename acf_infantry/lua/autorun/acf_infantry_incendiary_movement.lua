if SERVER then AddCSLuaFile() end
-- Cap this move only; never overwrite run/walk/EPO settings on the player.
hook.Add("SetupMove", "ACFInfantryIncendiarySlow", function(player, move)
    if not player:Alive() or player:InVehicle() or player:GetMoveType() ~= MOVETYPE_WALK
        or player:GetNW2Float("ACFInfantryIncendiarySlowUntil", 0) <= CurTime() then return end
    move:SetMaxSpeed(move:GetMaxSpeed() * .85)
    move:SetMaxClientSpeed(move:GetMaxClientSpeed() * .85)
end)
if SERVER then
    local function Clear(player)
        player:SetNW2Float("ACFInfantryIncendiarySlowUntil", 0)
        timer.Remove("ACFInfantryIncendiary_" .. player:EntIndex())
    end
    hook.Add("PlayerDeath", "ACFInfantryIncendiarySlowCleanup", Clear)
    hook.Add("PlayerSpawn", "ACFInfantryIncendiarySlowCleanup", Clear)
    hook.Add("PlayerDisconnected", "ACFInfantryIncendiarySlowCleanup", Clear)
end
