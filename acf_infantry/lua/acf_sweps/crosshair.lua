if SERVER then AddCSLuaFile() return end
if ACFInfantryCrosshair then return ACFInfantryCrosshair end
local M = {}
ACFInfantryCrosshair = M
local path = "acf_infantry/crosshairs.json"
local saved = util.JSONToTable(file.Read(path, "DATA") or "") or {}
if not istable(saved) then saved = {} end
local classes = {}
for _, name in ipairs({"flaregun", "ak47", "m4a1", "aug", "sg550", "mp5", "glock", "deagle", "357magnum", "garand", "kar98kscoped", "lapua", "30cal", "m249", "m3shotgun", "amr", "crossbow", "bazooka", "panzerschreck", "stinger", "grenadelauncher", "m32"}) do classes["weapon_acf_" .. name] = true end
classes.weapon_acf3r_smaw = true
M.Sanitize = include("acf_sweps/crosshair_settings.lua")
for class, settings in pairs(saved) do
    if classes[class] then saved[class] = M.Sanitize(settings) else saved[class] = nil end
end
function M.Allowed(weapon) return IsValid(weapon) and classes[weapon:GetClass()] == true end
function M.Get(weapon) return M.Sanitize(saved[weapon:GetClass()]) end
local function Persist()
    file.CreateDir("acf_infantry")
    file.Write(path, util.TableToJSON(saved, true))
end
function M.Save(weapon, settings)
    if not M.Allowed(weapon) then return end
    saved[weapon:GetClass()] = M.Sanitize(settings)
    Persist()
    M.Queue(weapon:GetClass(), saved[weapon:GetClass()])
end
function M.Reset(weapon)
    if not M.Allowed(weapon) then return end
    saved[weapon:GetClass()] = nil
    Persist()
    M.Queue(weapon:GetClass(), M.Sanitize({}))
end
local pending, known, nextSend = {}, {}, 0
function M.Queue(class, data)
    pending[class] = {Data = M.Sanitize(data), UserEdit = true}
    if M.Flush then M.Flush(true) end
end
net.Receive("ACFInfantryCrosshairProfile", function()
    local class, json = net.ReadString(), net.ReadString()
    if not classes[class] or #json > 1024 then return end
    known[class] = true
    if json == "" then
        if not pending[class] and saved[class] then pending[class] = {Data = M.Sanitize(saved[class]), UserEdit = false} end
        local owner = LocalPlayer()
        local active = IsValid(owner) and owner:GetActiveWeapon()
        if pending[class] and IsValid(active) and active:GetClass() == class then M.Flush(true) end
        return
    end
    local data = util.JSONToTable(json)
    if not istable(data) then return end
    data = M.Sanitize(data)
    local request = pending[class]
    if request and request.UserEdit then
        for _, key in ipairs({"Enabled", "Visible", "Length", "Gap", "Thickness", "Dot", "Outline"}) do
            if request.Data[key] ~= data[key] then return end
        end
        for _, key in ipairs({"r", "g", "b"}) do if request.Data.Color[key] ~= data.Color[key] then return end end
    end
    pending[class] = nil
    saved[class] = data
    Persist()
end)
function M.Flush(force)
    if not force and RealTime() < nextSend then return end
    local owner = LocalPlayer()
    local weapon = IsValid(owner) and owner:GetActiveWeapon()
    if not M.Allowed(weapon) then return end
    local class = weapon:GetClass()
    local request = pending[class]
    if not known[class] then
        nextSend = RealTime() + 1
        net.Start("ACFInfantryCrosshairRequest"); net.SendToServer()
        return
    end
    if not request then return end
    nextSend = RealTime() + .5
    net.Start("ACFInfantryCrosshairSave")
    net.WriteString(class); net.WriteString(util.TableToJSON(request.Data))
    net.SendToServer()
end
hook.Add("Think", "ACFInfantrySaveCrosshair", function() M.Flush(false) end)
hook.Add("InitPostEntity", "ACFInfantryCrosshairServer", function() known = {}; nextSend = 0 end)
function M.Render(settings, x, y, scale)
    if not settings.Visible then return end
    scale = scale or 1
    local length = math.max(1, math.floor(settings.Length * scale + .5))
    local gap = math.floor(settings.Gap * scale + .5)
    local thick = math.max(1, math.floor(settings.Thickness * scale + .5))
    x, y = math.floor(x), math.floor(y)
    local half = math.floor(thick * .5)
    local rects = {
        {x - gap - length, y - half, length, thick}, {x + gap + 1, y - half, length, thick},
        {x - half, y - gap - length, thick, length}, {x - half, y + gap + 1, thick, length},
    }
    if settings.Dot then rects[#rects + 1] = {x - half, y - half, thick, thick} end
    if settings.Outline then
        surface.SetDrawColor(0, 0, 0, 220)
        for _, rect in ipairs(rects) do surface.DrawRect(rect[1] - 1, rect[2] - 1, rect[3] + 2, rect[4] + 2) end
    end
    local color = settings.Color
    surface.SetDrawColor(color.r, color.g, color.b, 255)
    for _, rect in ipairs(rects) do surface.DrawRect(rect[1], rect[2], rect[3], rect[4]) end
end
function M.HasCustom(weapon)
    if not M.Allowed(weapon) then return false end
    local settings = saved[weapon:GetClass()]
    return settings ~= nil and settings.Enabled
end
function M.Draw(weapon, x, y)
    if not M.HasCustom(weapon) then return false end
    M.Render(saved[weapon:GetClass()], x, y, math.Clamp(ScrH() / 1080, .65, 2))
    return true
end
function M.Controls(parent, frame, style)
    local panel = vgui.Create("DScrollPanel", parent)
    panel:Dock(FILL); panel:DockPadding(12, 10, 12, 10); panel:SetVisible(false)
    panel.Paint = function(_, w, h) style.Panel(w, h, "CROSSHAIR SETTINGS") end
    local spacer = vgui.Create("DPanel", panel); spacer:Dock(TOP); spacer:SetTall(30); spacer.Paint = nil
    local sample = vgui.Create("DPanel", panel); sample:Dock(TOP); sample:SetTall(150); sample:DockMargin(0, 0, 0, 12)
    frame.CrosshairSample = sample
    sample.Paint = function(_, w, h)
        style.Panel(w, h, "CROSSHAIR PREVIEW")
        M.Render(M.Sanitize(frame.CrosshairSettings), w * .5, h * .6, 1)
    end
    local checks, sliders = {}, {}
    for _, item in ipairs({{"Enabled", "Use custom crosshair"}, {"Visible", "Show crosshair"}, {"Dot", "Center dot"}, {"Outline", "Black outline"}}) do
        local key = item[1]
        local check = vgui.Create("DCheckBoxLabel", panel); check:Dock(TOP); check:SetTall(30)
        check:SetText(item[2]); style.Label(check)
        check:SetChecked(frame.CrosshairSettings[key])
        check.OnChange = function(_, value) frame.CrosshairSettings[key] = value end
        checks[key] = check
    end
    for _, item in ipairs({{"Length", "Arm length", 2, 40}, {"Gap", "Center gap", 0, 40}, {"Thickness", "Thickness", 1, 8}}) do
        local key = item[1]
        local slider = vgui.Create("DNumSlider", panel); slider:Dock(TOP); slider:SetTall(42)
        slider:SetText(item[2]); slider:SetMinMax(item[3], item[4]); slider:SetDecimals(0)
        slider:SetValue(frame.CrosshairSettings[key]); style.Label(slider.Label)
        slider.TextArea:SetEnabled(false); slider.TextArea:SetTextColor(style.Color("COLOR_TEXT"))
        slider.OnValueChanged = function(_, value) frame.CrosshairSettings[key] = value end
        sliders[key] = slider
    end
    local note = vgui.Create("DLabel", panel); note:Dock(TOP); note:DockMargin(0, 12, 0, 0)
    note:SetText("Use the color picker on the right. Settings are personal and saved for this weapon type.")
    note:SetWrap(true); note:SetAutoStretchVertical(true); style.Label(note)
    function panel:Refresh()
        for key, check in pairs(checks) do check:SetChecked(frame.CrosshairSettings[key]) end
        for key, slider in pairs(sliders) do slider:SetValue(frame.CrosshairSettings[key]) end
    end
    return panel
end
return M
