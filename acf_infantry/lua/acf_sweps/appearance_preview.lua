if SERVER then AddCSLuaFile() return end
local M = {}
function M.Attach(panel)
    if not IsValid(panel.Entity) then return end
    local low, high = panel.Entity:GetRenderBounds()
    local center = (low + high) * .5
    local radius = math.max((high - low):Length() * .5, 4)
    local distance = radius / math.tan(math.rad(20)) * 1.15
    local minimum, maximum = radius * .65, distance * 4
    local yaw, pitch, dragging, lastX, lastY = 45, -18, false, 0, 0
    panel:SetFOV(40)
    panel.LayoutEntity = function() end -- The camera orbits; the model stays still.
    local function Update()
        local y, p = math.rad(yaw), math.rad(pitch)
        local direction = Vector(math.cos(p) * math.cos(y), math.cos(p) * math.sin(y), -math.sin(p))
        panel:SetLookAt(center)
        panel:SetCamPos(center + direction * distance)
    end
    local function Release()
        dragging = false
        panel:MouseCapture(false)
        panel:SetCursor("hand")
    end
    panel:SetMouseInputEnabled(true)
    panel:SetCursor("hand")
    panel.OnMousePressed = function(_, button)
        if button ~= MOUSE_LEFT then return end
        dragging = true
        lastX, lastY = gui.MousePos()
        panel:MouseCapture(true)
        panel:SetCursor("sizeall")
    end
    panel.OnMouseReleased = function(_, button)
        if button == MOUSE_LEFT then Release() end
    end
    panel.OnMouseWheeled = function(_, delta)
        if not panel:IsHovered() then return false end
        distance = math.Clamp(distance * .88 ^ delta, minimum, maximum)
        Update()
        return true -- Consume wheel only over the preview, not the material list.
    end
    if not panel.InfantryOrbitAttached then
        panel.InfantryOrbitAttached = true
        panel.InfantryOrbitThink = panel.Think
        panel.InfantryOrbitRemove = panel.OnRemove
    end
    local oldThink = panel.InfantryOrbitThink
    panel.Think = function(self)
        if oldThink then oldThink(self) end
        if not dragging then return end
        if not input.IsMouseDown(MOUSE_LEFT) then Release() return end
        local x, y = gui.MousePos()
        yaw = (yaw - (x - lastX) * .4) % 360
        pitch = math.Clamp(pitch + (y - lastY) * .4, -80, 80)
        lastX, lastY = x, y
        Update()
    end
    local oldRemove = panel.InfantryOrbitRemove
    panel.OnRemove = function(self)
        Release()
        if oldRemove then oldRemove(self) end
    end
    Update()
end
return M
