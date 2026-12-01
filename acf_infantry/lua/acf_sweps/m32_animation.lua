if SERVER then AddCSLuaFile() end
local M = {}
-- Verified sequence indices in the bundled v_milkor_mgl1.mdl.
local sequences = {start_reload = 5, insert = 3, after_reload = 4}
function M.Start(weapon, name, duration)
    if not SERVER then return end
    weapon:SetNW2Float("M32AnimationStart", CurTime())
    weapon:SetNW2Float("M32AnimationDuration", duration)
    weapon:SetNW2String("M32AnimationName", name)
    weapon:SetNW2Int("M32AnimationSerial", weapon:GetNW2Int("M32AnimationSerial", 0) + 1)
    -- Keep the server viewmodel in the same sequence as the owner. Named
    -- sequence lookup can fail on a dedicated server, so use bundled indices.
    local owner = weapon:GetOwner()
    local vm = IsValid(owner) and owner:GetViewModel()
    if IsValid(vm) then
        local sequence = vm:LookupSequence(name)
        if not sequence or sequence < 0 then sequence = sequences[name] end
        if sequence then
            vm:SendViewModelMatchingSequence(sequence)
            vm:SetPlaybackRate(math.max(vm:SequenceDuration(sequence), .05) / duration)
        end
    end
end
function M.Clear(weapon)
    if SERVER then weapon:SetNW2String("M32AnimationName", "") end
    weapon.M32LocalAnimationSerial = nil
end
function M.Update(weapon, vm)
    if not CLIENT or not IsValid(vm) then return end
    local name = weapon:GetNW2String("M32AnimationName", "")
    if not sequences[name] then weapon.M32LocalAnimationSerial = nil return end
    local duration = weapon:GetNW2Float("M32AnimationDuration", 0)
    if duration <= 0 then return end
    local sequence = vm:LookupSequence(name)
    if not sequence or sequence < 0 then return end
    local serial = weapon:GetNW2Int("M32AnimationSerial", 0)
    if weapon.M32LocalAnimationSerial ~= serial or vm:GetSequence() ~= sequence then
        vm:SendViewModelMatchingSequence(sequence)
        weapon.M32LocalAnimationSerial = serial
    end
    -- The server owns timing and ammunition. Explicit cycle progression keeps
    -- replicated idle/draw state from cancelling the visible reload mid-stage.
    vm:SetPlaybackRate(math.max(vm:SequenceDuration(sequence), .05) / duration)
    vm:SetCycle(math.Clamp((CurTime() - weapon:GetNW2Float("M32AnimationStart", CurTime())) / duration, 0, .999))
end
return M
