if SERVER then AddCSLuaFile() end
local function Number(value, fallback, low, high)
    value = tonumber(value)
    if not value or value ~= value or value == math.huge or value == -math.huge then value = fallback end
    return math.Clamp(math.floor(value + .5), low, high)
end
local function Sanitize(settings)
    settings = istable(settings) and settings or {}
    local color = istable(settings.Color) and settings.Color or {}
    return {Enabled = settings.Enabled == true, Visible = settings.Visible ~= false,
        Length = Number(settings.Length, 10, 2, 40), Gap = Number(settings.Gap, 5, 0, 40),
        Thickness = Number(settings.Thickness, 2, 1, 8), Dot = settings.Dot == true,
        Outline = settings.Outline ~= false,
        Color = {r = Number(color.r, 255, 0, 255), g = Number(color.g, 255, 0, 255), b = Number(color.b, 255, 0, 255)}}
end
return Sanitize
