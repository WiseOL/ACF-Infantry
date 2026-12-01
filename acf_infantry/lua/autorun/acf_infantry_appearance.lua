if SERVER then resource.AddSingleFile("materials/acf_infantry/m32_scope_solid_v7.vmt") end
if SERVER then
    AddCSLuaFile()
    AddCSLuaFile("acf_sweps/appearance_theme.lua")
    AddCSLuaFile("acf_sweps/appearance_preview.lua")
    AddCSLuaFile("acf_sweps/crosshair.lua")
    AddCSLuaFile("acf_sweps/crosshair_settings.lua")
    AddCSLuaFile("acf_sweps/appearance_render.lua")
    AddCSLuaFile("acf_sweps/appearance_model.lua")
    resource.AddSingleFile("materials/vgui/acf_sweps/appearance_logo.png")
end
local TracerColor = include("acf_sweps/tracer_color.lua")
local eligible = {}
for _, name in ipairs({"flaregun", "ak47", "m4a1", "aug", "sg550", "mp5", "glock", "deagle", "357magnum", "garand", "kar98kscoped", "lapua", "30cal", "m249", "m3shotgun", "amr", "crossbow", "bazooka", "panzerschreck", "stinger", "grenadelauncher", "m32"}) do eligible["weapon_acf_" .. name] = true end
eligible.weapon_acf3r_smaw = true
local function Allowed(weapon) return IsValid(weapon) and eligible[weapon:GetClass()] == true end
local function Normalize(name)
    if not isstring(name) then return end
    name = name:gsub("\\", "/"):gsub("^[Mm]aterials/", ""):gsub("%.[Vv][Mm][Tt]$", "")
    if #name == 0 or #name > 260 or name:sub(1, 1) == "/" or name:sub(1, 1) == "!"
        or name:find("[%c:*?]") then return end
    for part in name:gmatch("[^/]+") do
        if part == "." or part == ".." then return end
    end
    return name
end
if SERVER then
    local Store = include("acf_sweps/appearance_store.lua")
    Store.Configure(Allowed, Normalize, TracerColor.Allowed)
    util.AddNetworkString("ACFInfantryAppearanceList")
    util.AddNetworkString("ACFInfantryAppearanceRequest")
    util.AddNetworkString("ACFInfantryAppearanceApply")
    util.AddNetworkString("ACFInfantryTracerApply")
    local sessions = setmetatable({}, {__mode = "k"})
    local PageSize = 100
    local cachedMaterials, cachedSet, cacheUntil, catalogScan = nil, nil, 0, nil

    local function IndexMaterials()
        if catalogScan then return end
        local directories, materials, indexed = {"materials/"}, {}, {}
        local function Add(name)
            name = Normalize(name)
            if name and not indexed[name] then
                indexed[name] = true
                materials[#materials + 1] = name
            end
        end
        for key, value in pairs(list.Get("OverrideMaterials") or {}) do
            local name = Normalize(isstring(value) and value or key)
            if name and file.Exists("materials/" .. name .. ".vmt", "GAME") then Add(name) end
        end
        catalogScan = true
        local cursor = 1
        timer.Create("ACFInfantryMaterialCatalog", .01, 0, function()
            local stop = math.min(cursor + 31, #directories)
            for index = cursor, stop do
                local dir = directories[index]
                local files, children = file.Find(dir .. "*", "GAME")
                for _, name in ipairs(files or {}) do
                    if name:lower():sub(-4) == ".vmt" then Add(dir .. name) end
                end
                for _, child in ipairs(children or {}) do
                    if child ~= "." and child ~= ".." then directories[#directories + 1] = dir .. child .. "/" end
                end
            end
            cursor = stop + 1
            if cursor <= #directories then return end
            timer.Remove("ACFInfantryMaterialCatalog")
            table.sort(materials)
            cachedMaterials, cachedSet, cacheUntil = materials, indexed, CurTime() + 120
            catalogScan = nil
        end)
    end

    net.Receive("ACFInfantryAppearanceRequest", function(_, player)
        local token, request = net.ReadUInt(16), net.ReadUInt(16)
        local query, page = net.ReadString():lower():sub(1, 260), net.ReadUInt(32)
        local weapon = player:GetActiveWeapon()
        if not player:Alive() or not player:IsOnGround() or not Allowed(weapon) or weapon:GetOwner() ~= player then return end
        local session = sessions[player]
        if session and CurTime() < session.NextRequest then return end
        if not session or session.Token ~= token or session.Weapon ~= weapon then
            session = {Weapon = weapon, Token = token, NextApply = 0}
            sessions[player] = session
        end
        session.NextRequest = CurTime() + .15
        if not cachedMaterials or CurTime() >= cacheUntil then IndexMaterials() end
        if not cachedMaterials then return end
        session.Materials = cachedSet
        Store.Apply(player, weapon)

        if session.Query ~= query or session.Catalog ~= cachedMaterials then
            session.Query, session.Catalog = query, cachedMaterials
            if query == "" then
                session.Results = cachedMaterials
            else
                local results = {}
                for _, name in ipairs(cachedMaterials) do
                    if name:lower():find(query, 1, true) then results[#results + 1] = name end
                end
                session.Results = results
            end
        end
        local results = session.Results
        local pages = math.max(1, math.ceil(#results / PageSize))
        page = math.Clamp(page, 1, pages)
        local first = (page - 1) * PageSize + 1
        local last = math.min(first + PageSize - 1, #results)
        net.Start("ACFInfantryAppearanceList")
        net.WriteUInt(token, 16); net.WriteUInt(request, 16); net.WriteEntity(weapon)
        net.WriteUInt(page, 32); net.WriteUInt(pages, 32); net.WriteUInt(#results, 32)
        net.WriteUInt(math.max(0, last - first + 1), 7)
        for i = first, last do net.WriteString(results[i]) end
        net.Send(player)
    end)
    local function SanitizeModels(weapon, owner, data, catalog)
        if not istable(data) then return end
        local models = {}
        local function Accept(view, model)
            if not isstring(model) or model == "" then return end
            models[weapon:GetClass() .. "|" .. view .. "|" .. model:lower()] = true
        end
        Accept("world", weapon:GetModel())
        Accept("world", weapon.WorldModel)
        Accept("view", weapon.ViewModel)
        local vm = owner:GetViewModel()
        if IsValid(vm) then Accept("view", vm:GetModel()) end
        local function Number(value, min, max, default)
            return isnumber(value) and value == value and math.Clamp(value, min, max) or default
        end
        local result = {}
        for key in pairs(models) do
            local source = data[key]
            if istable(source) then
                local profile = {Groups = {}, Slots = {}, Original = {}, Finishes = {}, IndexedSlots = true}
                for index = 0, 127 do
                    local id = tostring(index)
                    local group = istable(source.Groups) and Number(source.Groups[id] or source.Groups[index], 0, 127)
                    if group then profile.Groups[id] = math.floor(group) end
                    if index < 32 then
                        local slot = istable(source.Slots) and (source.Slots[id] or source.Slots[index])
                        if istable(slot) then
                            profile.Slots[id] = {U = Number(slot.U, -2, 2, 0), V = Number(slot.V, -2, 2, 0),
                                Width = Number(slot.Width, .1, 8, 1), Height = Number(slot.Height, .1, 8, 1)}
                        end
                        local original = istable(source.Original) and (source.Original[id] or source.Original[index])
                        if original == true then profile.Original[id] = true end
                        local finish = istable(source.Finishes) and Normalize(source.Finishes[id] or source.Finishes[index])
                        if finish and catalog and catalog[finish] then profile.Finishes[id] = finish end
                    end
                end
                if next(profile.Groups) or next(profile.Slots) or next(profile.Original) or next(profile.Finishes) then
                    result[key] = profile
                end
            end
        end
        return result
    end
    net.Receive("ACFInfantryAppearanceApply", function(_, player)
        local token, reset, material = net.ReadUInt(16), net.ReadBool(), net.ReadString()
        local r, g, b = net.ReadUInt(8), net.ReadUInt(8), net.ReadUInt(8)
        local session = sessions[player]
        local weapon = player:GetActiveWeapon()
        if not session or session.Token ~= token or session.Weapon ~= weapon
            or not player:Alive() or not Allowed(weapon) or weapon:GetOwner() ~= player then return end
        if not reset and material ~= "" and (not session.Materials or not session.Materials[material]) then
            material = ""
        end
        local json = net.ReadString()
        if #json > 24576 then return end
        local models = reset and {} or SanitizeModels(weapon, player, util.JSONToTable(json, false, true), session.Materials)
        if not models then return end
        local custom = not reset and (material ~= "" or r ~= 255 or g ~= 255 or b ~= 255)
        local finish = custom and {Material = material, Color = {r = r, g = g, b = b}} or nil
        Store.Save(player, weapon, "Finish", finish, models)
        Store.Apply(player, weapon, true)
    end)
    net.Receive("ACFInfantryTracerApply", function(_, player)
        local token, enabled = net.ReadUInt(16), net.ReadBool()
        local r, g, b = net.ReadUInt(8), net.ReadUInt(8), net.ReadUInt(8)
        local session = sessions[player]
        local weapon = player:GetActiveWeapon()
        if not session or session.Token ~= token or session.Weapon ~= weapon
            or not player:Alive() or not TracerColor.Allowed(weapon) or weapon:GetOwner() ~= player
            or CurTime() < session.NextApply then return end
        session.NextApply = CurTime() + .15
        Store.Save(player, weapon, "Tracer", enabled and {Enabled = true, Color = {r = r, g = g, b = b}} or nil)
        Store.Apply(player, weapon, true)
    end)
    return
end

local Style = include("acf_sweps/appearance_theme.lua")
local PreviewControls = include("acf_sweps/appearance_preview.lua")
local Crosshair = include("acf_sweps/crosshair.lua")
local AppearanceRender = include("acf_sweps/appearance_render.lua")
local ModelAppearance = include("acf_sweps/appearance_model.lua")
local menu, serial, nextRequest = nil, 0, 0
local lastFinishQuery, lastFinishPage = "", 1
local blue = Style.Color("COLOR_PRIMARY_COLOR")
local function Close()
    if IsValid(menu) then menu:Close() end
end
local function SendApply(frame, reset)
    if frame.EditorMode == "crosshair" then
        if reset then Crosshair.Reset(frame.Weapon) else Crosshair.Save(frame.Weapon, frame.CrosshairSettings) end
        return true
    end
    if frame.Loading then return false end
    local color = frame.Mixer:GetColor()
    if frame.EditorMode == "tracer" then
        net.Start("ACFInfantryTracerApply")
        net.WriteUInt(frame.Token, 16)
        net.WriteBool(not reset and frame.CustomTracer:GetChecked())
        net.WriteUInt(color.r, 8); net.WriteUInt(color.g, 8); net.WriteUInt(color.b, 8)
        net.SendToServer()
        return true
    end
    frame.ModelControls:Save(reset)
    net.Start("ACFInfantryAppearanceApply")
    net.WriteUInt(frame.Token, 16); net.WriteBool(reset); net.WriteString(frame.MaterialChoice or "")
    net.WriteUInt(color.r, 8); net.WriteUInt(color.g, 8); net.WriteUInt(color.b, 8)
    net.WriteString(util.TableToJSON(ModelAppearance.Export(frame.Weapon)))
    net.SendToServer()
    return true
end
local function Open()
    local player = LocalPlayer()
    if not IsValid(player) or not player:IsOnGround() then Close() return end
    if IsValid(menu) then Close() return end
    local weapon = IsValid(player) and player:GetActiveWeapon()
    if not Allowed(weapon) then return end
    serial = (serial + 1) % 65536
    local frame = vgui.Create("DFrame"); menu = frame
    frame.Token, frame.Weapon, frame.Loading = serial, weapon, true
    frame.CrosshairSettings = Crosshair.Get(weapon)
    frame:SetSize(math.min(ScrW() - 40, 1000), math.min(ScrH() - 40, 740))
    frame:Center(); frame:SetTitle("ACF Customization")
    frame:MakePopup(); frame:SetKeyboardInputEnabled(false)
    Style.Frame(frame, weapon)
    local footer = vgui.Create("DPanel", frame); footer:Dock(BOTTOM); footer:SetTall(74); footer:DockMargin(0, 12, 0, 0); footer:DockPadding(10, 8, 10, 8); footer.Paint = function(_, w, h) Style.Panel(w, h) end
    local hint = vgui.Create("DLabel", footer); hint:Dock(TOP); hint:SetText("C / jump: close | Enter: finish searching | Esc: close"); hint:SetTextColor(blue); hint:SetTall(23); Style.Label(hint)
    local apply = vgui.Create("DButton", footer); apply:Dock(RIGHT); apply:SetWide(170); apply:DockMargin(8, 2, 0, 0); Style.Button(apply); apply:SetText("Apply appearance"); apply.DoClick = function() SendApply(frame, false) end
    local reset = vgui.Create("DButton", footer); reset:Dock(RIGHT); reset:SetWide(160); reset:DockMargin(8, 2, 0, 0); Style.Button(reset, true); reset:SetText("Restore original"); reset.DoClick = function()
        if not SendApply(frame, true) then return end
        if frame.EditorMode == "crosshair" then
            frame.CrosshairSettings = Crosshair.Get(weapon)
            frame.CrosshairControls:Refresh()
            local color = frame.CrosshairSettings.Color
            frame.Mixer:SetColor(Color(color.r, color.g, color.b))
        elseif frame.EditorMode == "tracer" then
            frame.CustomTracer:SetChecked(false); frame.Mixer:SetColor(TracerColor.Default(weapon))
        else
            frame.MaterialChoice = ""
            frame.ModelControls:RefreshFinishes()
            AppearanceRender.Preview(frame.Preview, "", color_white)
            frame.Mixer:SetColor(color_white)
        end
    end
    local controls = vgui.Create("DPanel", frame); controls:Dock(RIGHT); controls:SetWide(math.min(350, frame:GetWide() * .4)); controls:DockMargin(10, 4, 0, 4); Style.Controls(controls)
    local editor = vgui.Create("DComboBox", controls); editor:Dock(TOP); editor:SetTall(32); editor:DockMargin(0, 0, 0, 8); Style.Combo(editor)
    editor:AddChoice("Weapon appearance", "appearance", true)
    if TracerColor.Allowed(weapon) then editor:AddChoice("Tracer color", "tracer") end
    editor:AddChoice("Crosshair", "crosshair")
    local customTracer = vgui.Create("DCheckBoxLabel", controls); frame.CustomTracer = customTracer
    customTracer:Dock(TOP); customTracer:SetTall(24); customTracer:SetText("Use custom tracer color"); Style.Label(customTracer)
    customTracer:SetChecked(weapon:GetNW2Bool("InfantryCustomTracer", false)); customTracer:SetVisible(false)
    local preview = vgui.Create("DModelPanel", controls); frame.Preview = preview; preview:SetZPos(10); preview:Dock(FILL); preview:DockMargin(0, 4, 0, 12)
    preview:SetModel(weapon.WorldModel or weapon:GetModel())
    PreviewControls.Attach(preview)
    preview.InfantryModelAppearance = ModelAppearance.Get(weapon, false, weapon:GetModel(), weapon)
    local mixer = vgui.Create("DColorMixer", controls); frame.Mixer = mixer; mixer:Dock(BOTTOM); mixer:SetTall(210); mixer.Paint = function(_, w, h) Style.Panel(w, h) end; mixer:SetPalette(true); mixer:SetAlphaBar(false); mixer:SetWangs(false)
    local rgb = weapon:GetNW2Vector("InfantryAppearanceColor", Vector(1, 1, 1))
    mixer:SetColor(weapon:GetNW2Bool("InfantryAppearanceActive", false) and Color(rgb.x * 255, rgb.y * 255, rgb.z * 255) or color_white)
    frame.FinishColor, frame.TracerColor = mixer:GetColor(), TracerColor.Color(weapon)
    mixer.ValueChanged = function(_, color)
        if frame.EditorMode == "crosshair" then
            frame.CrosshairSettings.Color = {r = color.r, g = color.g, b = color.b}
        elseif frame.EditorMode == "tracer" then
            frame.TracerColor = color
        else
            frame.FinishColor = color
            AppearanceRender.Preview(preview, frame.MaterialChoice or "", color)
        end
    end
    preview.PaintOver = function(_, w, h)
        Style.Preview(w, h)
        draw.SimpleText("DRAG: ROTATE / WHEEL: ZOOM", "DermaDefault", w * .5, 31, Style.Color("COLOR_PRIMARY_COLOR"), TEXT_ALIGN_CENTER)
        if frame.EditorMode == "crosshair" then return end
        if frame.EditorMode ~= "tracer" then return end
        local color = frame.TracerColor
        local maximum = math.max(color.r, color.g, color.b)
        color = maximum < 8 and color_white or Color(color.r * 255 / maximum, color.g * 255 / maximum, color.b * 255 / maximum)
        surface.SetDrawColor(color); surface.DrawRect(20, h - 36, math.max(w - 40, 1), 5)
        draw.SimpleText("Tracer hue preview", "DermaDefault", w * .5, h - 23, blue, TEXT_ALIGN_CENTER)
    end
    frame.MaterialPaths = {}
    frame.FinishQuery, frame.FinishPage, frame.FinishPages = lastFinishQuery, lastFinishPage, 1
    frame.FinishRequest, frame.FinishPending = 0, true
    function frame:FindFinishes(query, page)
        self.FinishQuery, self.FinishPage = query:sub(1, 260), page
        lastFinishQuery, lastFinishPage = self.FinishQuery, self.FinishPage
        self.FinishRequest = (self.FinishRequest + 1) % 65536
        self.FinishPending = true
        nextRequest = math.min(nextRequest, RealTime() + .2)
    end
    frame.MaterialChoice = weapon:GetNW2String("InfantryAppearanceMaterial", "")
    local crosshairControls = Crosshair.Controls(frame, frame, Style)
    frame.CrosshairControls = crosshairControls
    local modelControls = ModelAppearance.Controls(frame, frame, Style, preview, PreviewControls, AppearanceRender)
    frame.ModelControls = modelControls
    editor.OnSelect = function(_, _, _, mode)
        local wasAppearance = frame.EditorMode == "appearance"
        frame.EditorMode = mode
        modelControls:SetVisible(mode == "appearance")
        preview:SetVisible(mode ~= "crosshair")
        if mode == "appearance" then modelControls:Enter() elseif wasAppearance then modelControls:Leave() end
        customTracer:SetVisible(mode == "tracer")
        crosshairControls:SetVisible(mode == "crosshair")
        apply:SetText(mode == "crosshair" and "Apply crosshair" or mode == "tracer" and "Apply tracer color" or "Apply appearance")
        reset:SetText(mode == "crosshair" and "Default crosshair" or mode == "tracer" and "Default tracer" or "Restore original")
        local color = mode == "crosshair" and frame.CrosshairSettings.Color or mode == "tracer" and frame.TracerColor or frame.FinishColor
        mixer:SetColor(Color(color.r, color.g, color.b))
        controls:InvalidateLayout(true)
    end
    editor.OnSelect(editor, nil, nil, "appearance")
    local function Request()
        nextRequest = RealTime() + .6
        net.Start("ACFInfantryAppearanceRequest")
        net.WriteUInt(frame.Token, 16); net.WriteUInt(frame.FinishRequest, 16)
        net.WriteString(frame.FinishQuery); net.WriteUInt(frame.FinishPage, 32)
        net.SendToServer()
    end
    frame.Think = function()
        local current = LocalPlayer()
        if not IsValid(current) or not current:Alive() or not current:IsOnGround() or current:GetActiveWeapon() ~= weapon then Close() return end
        if frame.FinishPending and RealTime() >= nextRequest then Request() end
        if modelControls:HasFinishSearchFocus() then return end
        local jump = input.GetKeyCode(input.LookupBinding("+jump") or "SPACE")
        if jump and jump > 0 and input.IsKeyDown(jump) then Close() end
    end
    frame.OnRemove = function() if menu == frame then menu = nil end end
    if RealTime() >= nextRequest then Request() end
end
net.Receive("ACFInfantryModelProfile", function()
    local class, json = net.ReadString(), net.ReadString()
    local profiles = util.JSONToTable(json, false, true)
    if not istable(profiles) then return end
    ModelAppearance.Import(class, profiles)
    if IsValid(menu) and IsValid(menu.Weapon) and menu.Weapon:GetClass() == class then
        menu.ModelControls:Reload()
    end
end)
net.Receive("ACFInfantryAppearanceList", function()
    local token, request, weapon = net.ReadUInt(16), net.ReadUInt(16), net.ReadEntity()
    local page, pages, total = net.ReadUInt(32), net.ReadUInt(32), net.ReadUInt(32)
    local count, results = net.ReadUInt(7), {}
    for index = 1, count do results[index] = net.ReadString() end
    local frame = menu
    if not IsValid(frame) or frame.Token ~= token or frame.Weapon ~= weapon or frame.FinishRequest ~= request then return end
    frame.MaterialPaths, frame.FinishPage, frame.FinishPages, frame.FinishTotal = results, page, pages, total
    frame.Loading, frame.FinishPending = false, false
    lastFinishPage = page
    if frame.EditorMode == "appearance" then frame.ModelControls:RefreshFinishes() end
end)
hook.Add("OnContextMenuOpen", "ACFInfantryAppearanceMenu", function()
    local player = LocalPlayer()
    if not IsValid(player) or not player:IsOnGround() then
        Close()
        return -- Let the normal GMod context menu open while airborne.
    end
    if IsValid(menu) and IsValid(menu.ModelControls) and menu.ModelControls:HasFinishSearchFocus() then return true end
    if IsValid(menu) or (IsValid(player) and Allowed(player:GetActiveWeapon())) then
        Open()
        return true -- Prevent the sandbox context panel from opening underneath.
    end
end)
hook.Add("OnContextMenuClose", "ACFInfantryAppearanceMenu", function()
    if IsValid(menu) then return true end -- Releasing C leaves this toggle menu open.
end)
hook.Add("PlayerBindPress", "ACFInfantryAppearanceJump", function(_, bind, pressed)
    if pressed and string.lower(bind) == "+jump" and IsValid(menu) then
        if IsValid(menu.ModelControls) and menu.ModelControls:HasFinishSearchFocus() then return true end
        Close()
    end
end)
concommand.Add("acf_infantry_appearance", Open)

-- Apply only while rendering this viewmodel, then restore it. This keeps a
-- finish from leaking onto the next weapon or the separately rendered hands.
local viewState = setmetatable({}, {__mode = "k"})
hook.Add("PreDrawViewModel", "ACFInfantryAppearance", function(vm, _, weapon)
    if not Allowed(weapon) then return end
    AppearanceRender.Finish(viewState[vm])
    viewState[vm] = AppearanceRender.Begin(vm, weapon, true)
end)
local function RestoreView(vm)
    local state = viewState[vm]
    if not state then return end
    AppearanceRender.Finish(state)
    viewState[vm] = nil
end
hook.Add("PostDrawViewModel", "ACFInfantryAppearance", RestoreView)
hook.Add("Think", "ACFInfantryAppearanceRestore", function()
    for vm in pairs(viewState) do RestoreView(vm) end
end)
