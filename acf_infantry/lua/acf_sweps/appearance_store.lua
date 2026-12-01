-- Server-owned, per-player/per-weapon preferences. PData survives disconnects.
if not SERVER then return end
if ACFInfantryAppearanceStore then return ACFInfantryAppearanceStore end
local M = {}; ACFInfantryAppearanceStore = M
local cache = setmetatable({}, {__mode = "k"})
local SanitizeCrosshair = include("acf_sweps/crosshair_settings.lua")
util.AddNetworkString("ACFInfantryCrosshairProfile")
util.AddNetworkString("ACFInfantryModelProfile")
util.AddNetworkString("ACFInfantryCrosshairSave")
util.AddNetworkString("ACFInfantryCrosshairRequest")
local function Preferences(owner)
    if not cache[owner] then
        local data = util.JSONToTable(owner:GetPData("ACFInfantryCustomization", "{}"), false, true)
        cache[owner] = istable(data) and data or {}
    end
    return cache[owner]
end
local function RGB(value)
    value = istable(value) and value or {}
    return Vector(math.Clamp(tonumber(value.r) or 255, 0, 255) / 255,
        math.Clamp(tonumber(value.g) or 255, 0, 255) / 255,
        math.Clamp(tonumber(value.b) or 255, 0, 255) / 255)
end
function M.Configure(allowed, normalize, tracerAllowed)
    M.Allowed, M.Normalize, M.TracerAllowed = allowed, normalize, tracerAllowed
end
function M.Save(owner, weapon, section, value, models)
    local all = Preferences(owner)
    local class = weapon:GetClass()
    local settings = istable(all[class]) and all[class] or {}
    settings[section] = value
    if models ~= nil then settings.Models = models end
    all[class] = next(settings) and settings or nil
    owner:SetPData("ACFInfantryCustomization", util.TableToJSON(all))
end
function M.Apply(owner, weapon, force)
    if not IsValid(owner) or not owner:IsPlayer() or not M.Allowed(weapon) or weapon:GetOwner() ~= owner then return end
    if not force and weapon.InfantryPreferenceOwner == owner then return end
    if not weapon.InfantryOriginalAppearance then
        weapon.InfantryOriginalAppearance = {Material = weapon:GetMaterial(), Color = weapon:GetColor()}
    end
    local original = weapon.InfantryOriginalAppearance
    local settings = Preferences(owner)[weapon:GetClass()]
    settings = istable(settings) and settings or {}
    local finish = istable(settings.Finish) and settings.Finish
    local material = finish and (finish.Material == "" and "" or M.Normalize(finish.Material))
    if finish and material and (material == "" or file.Exists("materials/" .. material .. ".vmt", "GAME")) then
        local rgb = RGB(finish.Color)
        weapon:SetMaterial(material == "" and original.Material or material)
        weapon:SetColor(Color(rgb.x * 255, rgb.y * 255, rgb.z * 255, 255))
        weapon:SetNW2String("InfantryAppearanceMaterial", material)
        weapon:SetNW2Vector("InfantryAppearanceColor", rgb)
        weapon:SetNW2Bool("InfantryAppearanceActive", true)
    else
        weapon:SetMaterial(original.Material); weapon:SetColor(original.Color)
        weapon:SetNW2Bool("InfantryAppearanceActive", false)
        weapon:SetNW2String("InfantryAppearanceMaterial", "")
    end
    local tracer = istable(settings.Tracer) and settings.Tracer
    weapon:SetNW2Bool("InfantryCustomTracer", M.TracerAllowed(weapon) and tracer and tracer.Enabled == true or false)
    if tracer then weapon:SetNW2Vector("InfantryTracerColor", RGB(tracer.Color)) end
    net.Start("ACFInfantryCrosshairProfile")
    net.WriteString(weapon:GetClass())
    net.WriteString(istable(settings.Crosshair) and util.TableToJSON(SanitizeCrosshair(settings.Crosshair)) or "")
    net.Send(owner)
    if weapon.InfantryPreferenceOwner ~= owner and istable(settings.Models) then
        net.Start("ACFInfantryModelProfile")
        net.WriteString(weapon:GetClass())
        net.WriteString(util.TableToJSON(settings.Models))
        net.Send(owner)
    end
    weapon.InfantryPreferenceOwner = owner
end
local nextSave = setmetatable({}, {__mode = "k"})
net.Receive("ACFInfantryCrosshairSave", function(_, owner)
    local class, json = net.ReadString(), net.ReadString()
    local weapon = owner:GetActiveWeapon()
    if #json > 1024 or not M.Allowed(weapon) or weapon:GetOwner() ~= owner
        or weapon:GetClass() ~= class or CurTime() < (nextSave[owner] or 0) then return end
    local settings = util.JSONToTable(json)
    if not istable(settings) then return end
    nextSave[owner] = CurTime() + .1
    M.Save(owner, weapon, "Crosshair", SanitizeCrosshair(settings))
    M.Apply(owner, weapon, true)
end)
local nextProfile = setmetatable({}, {__mode = "k"})
net.Receive("ACFInfantryCrosshairRequest", function(_, owner)
    local weapon = owner:GetActiveWeapon()
    if not M.Allowed(weapon) or weapon:GetOwner() ~= owner or CurTime() < (nextProfile[owner] or 0) then return end
    nextProfile[owner] = CurTime() + .5
    M.Apply(owner, weapon, true)
end)
hook.Add("WeaponEquip", "ACFInfantryRestoreCustomization", function(weapon, owner)
    timer.Simple(.1, function() if IsValid(weapon) and IsValid(owner) then M.Apply(owner, weapon, true) end end)
end)
local nextCheck = 0
hook.Add("Think", "ACFInfantryRestoreCustomization", function()
    if CurTime() < nextCheck then return end
    nextCheck = CurTime() + .5
    for _, owner in ipairs(player.GetAll()) do M.Apply(owner, owner:GetActiveWeapon()) end
end)
hook.Add("PlayerDisconnected", "ACFInfantryPreferenceCache", function(owner) cache[owner] = nil end)
return M
