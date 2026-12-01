if SERVER then AddCSLuaFile() return end
if not ACFSwepsTheme then include("acf_sweps/hud_theme.lua") end
local T, M = ACFSwepsTheme, {}
local logo = Material("vgui/acf_sweps/appearance_logo.png", "smooth")
function M.Color(key, alpha)
    local c = T.Color(key)
    return Color(c.r, c.g, c.b, alpha or c.a)
end
function M.Panel(w, h, header)
    draw.RoundedBox(5, 0, 0, w, h, M.Color("COLOR_PRIMARY_BACKGROUND", 50))
    surface.SetDrawColor(M.Color("COLOR_SECONDARY_COLOR", 180)); surface.DrawOutlinedRect(0, 0, w, h, 1)
    if header then
        surface.SetDrawColor(M.Color("COLOR_PRIMARY_COLOR")); surface.DrawRect(0, 0, 3, 30)
        T.Text(header, "DermaDefault", 12, 7, M.Color("COLOR_PRIMARY_COLOR"))
    end
end
function M.Frame(frame, weapon)
    frame:SetTitle(""); frame:ShowCloseButton(false)
    frame:DockPadding(14, 86, 14, 14)
    frame.Paint = function(_, w, h)
        draw.RoundedBox(7, 1, 1, w - 2, h - 2, M.Color("COLOR_PRIMARY_BACKGROUND", 105))
        surface.SetDrawColor(M.Color("COLOR_BORDER_LIGHT_COLOR", 150)); surface.DrawOutlinedRect(0, 0, w, h, 1)
        surface.SetMaterial(logo); surface.SetDrawColor(color_white); surface.DrawTexturedRect(16, 13, 58, 58)
        T.Text("ACF Customization", "DermaLarge", 88, 13, M.Color("COLOR_TEXT"))
        T.Text("APPEARANCE / " .. (weapon.PrintName or "WEAPON"), "DermaDefault", 89, 48, M.Color("COLOR_PRIMARY_COLOR"))
        surface.SetDrawColor(M.Color("COLOR_PRIMARY_COLOR")); surface.DrawRect(16, 77, math.max(1, w - 78), 2)
        surface.SetDrawColor(210, 50, 60); surface.DrawRect(w - 58, 77, 42, 2)
    end
    local close = vgui.Create("DButton", frame)
    close:SetText("X"); close:SetSize(30, 28); close:SetPos(frame:GetWide() - 44, 18)
    M.Button(close, true); close.DoClick = function() frame:Close() end
end
function M.Button(button, secondary)
    button:SetFont("ACFSWEP_OverlayKey")
    button.Paint = function(panel, w, h)
        local hover = panel:IsHovered()
        local accent = secondary and Color(210, 65, 75) or M.Color("COLOR_PRIMARY_COLOR")
        draw.RoundedBox(4, 0, 0, w, h, hover and M.Color("COLOR_TERTIARY_COLOR", 175) or M.Color("COLOR_SECONDARY_COLOR", 130))
        surface.SetDrawColor(accent); surface.DrawRect(0, h - 2, w, 2)
        panel:SetTextColor(M.Color("COLOR_TEXT"))
    end
end
function M.Label(label)
    label:SetFont("ACFSWEP_OverlayValue"); label:SetTextColor(M.Color("COLOR_PRIMARY_COLOR"))
end
function M.Controls(panel)
    panel:DockPadding(10, 38, 10, 10)
    panel.Paint = function(_, w, h) M.Panel(w, h, "PERSONALIZE") end
end
function M.Combo(combo)
    combo:SetFont("ACFSWEP_OverlayKey"); combo:SetTextColor(M.Color("COLOR_TEXT"))
    combo.Paint = function(_, w, h)
        draw.RoundedBox(3, 0, 0, w, h, M.Color("COLOR_SECONDARY_COLOR", 100))
        surface.SetDrawColor(M.Color("COLOR_PRIMARY_COLOR")); surface.DrawRect(0, 0, 2, h)
    end
end
function M.Row(row)
    row.Paint = function(panel, w, h)
        local active = panel:IsSelected()
        local color = active and M.Color("COLOR_TERTIARY_COLOR", 95)
            or panel:IsHovered() and M.Color("COLOR_SECONDARY_COLOR", 100)
            or M.Color("COLOR_DROP_SHADOW", 12)
        surface.SetDrawColor(color); surface.DrawRect(0, 0, w, h)
        if active then surface.SetDrawColor(M.Color("COLOR_PRIMARY_COLOR")); surface.DrawRect(0, 0, 3, h) end
        for _, label in pairs(panel.Columns or {}) do label:SetTextColor(M.Color("COLOR_TEXT")) end
    end
    for _, label in pairs(row.Columns or {}) do label:SetFont("ACFSWEP_OverlayValue"); label:SetTextColor(M.Color("COLOR_TEXT")) end
end
function M.List(list)
    list:SetDataHeight(27); list:SetHeaderHeight(30)
    list.Paint = function(_, w, h) M.Panel(w, h) end
    for _, column in pairs(list.Columns or {}) do
        if IsValid(column.Header) then M.Button(column.Header) end
    end
    local bar = list.VBar
    if IsValid(bar) then
        bar.Paint = function(_, w, h) surface.SetDrawColor(M.Color("COLOR_DROP_SHADOW", 65)); surface.DrawRect(0, 0, w, h) end
        for _, part in ipairs({bar.btnUp, bar.btnDown, bar.btnGrip}) do
            if IsValid(part) then part.Paint = function(_, w, h) surface.SetDrawColor(M.Color("COLOR_SECONDARY_COLOR")); surface.DrawRect(1, 1, w - 2, h - 2) end end
        end
    end
end
function M.Preview(w, h)
    surface.SetDrawColor(M.Color("COLOR_BORDER_LIGHT_COLOR", 110)); surface.DrawOutlinedRect(0, 0, w, h, 1)
    T.Text("LIVE PREVIEW", "DermaDefault", 10, 8, M.Color("COLOR_PRIMARY_COLOR"))
end
return M
