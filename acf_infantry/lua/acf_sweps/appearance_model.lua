if ACFInfantryModelAppearance then return ACFInfantryModelAppearance end

local M = {}
ACFInfantryModelAppearance = M
local path = "acf_infantry_model_appearance.json"
local contents = file.Read(path, "DATA")
local saved = contents and util.JSONToTable(contents, false, true) or {}

local function Key(weapon, view, model)
    return weapon:GetClass() .. "|" .. (view and "view" or "world") .. "|" .. string.lower(model or "")
end

local function Profiles(class)
    local results = {}
    for key, profile in pairs(saved) do
        if string.StartWith(key, class .. "|") then results[key] = profile end
    end
    return results
end

function M.Export(weapon)
    return Profiles(weapon:GetClass())
end

function M.Import(class, profiles)
    for key in pairs(Profiles(class)) do saved[key] = nil end
    for key, profile in pairs(profiles) do saved[key] = profile end
    file.Write(path, util.TableToJSON(saved, true))
end

local modelSlots = {}
local function UInt32(data, offset)
    local a, b, c, d = string.byte(data, offset + 1, offset + 4)
    if d then return a + b * 256 + c * 65536 + d * 16777216 end
end

local function ModelString(data, offset)
    if not offset or offset >= #data then return end
    local finish = data:find("\0", offset + 1, true)
    if finish and finish - offset <= 260 then
        return data:sub(offset + 1, finish - 1):lower():gsub("\\", "/")
    end
end

local function ReadSlots(model)
    local data = file.Read(model, "GAME")
    if not data or data:sub(1, 4) ~= "IDST" or #data < 220 then return end
    -- Source studio headers retain texture entries even when the VMT is missing.
    local textureCount, textureOffset = UInt32(data, 204), UInt32(data, 208)
    local dirCount, dirOffset = UInt32(data, 212), UInt32(data, 216)
    if textureCount > 128 or dirCount > 128 or textureOffset + textureCount * 64 > #data
        or dirOffset + dirCount * 4 > #data then return end

    local dirs, slots = {}, {}
    for index = 0, dirCount - 1 do
        local dir = ModelString(data, UInt32(data, dirOffset + index * 4))
        if not dir then return end
        dirs[#dirs + 1] = dir ~= "" and dir:gsub("/+$", "") .. "/" or ""
    end
    for index = 0, textureCount - 1 do
        local offset = textureOffset + index * 64
        local name = ModelString(data, offset + UInt32(data, offset))
        if not name or name == "" then return end
        name = name:gsub("%.vmt$", "")
        local resolved = (dirs[1] or "") .. name
        for _, dir in ipairs(dirs) do
            local candidate = dir .. name
            if file.Exists("materials/" .. candidate .. ".vmt", "GAME") then
                resolved = candidate
                break
            end
        end
        slots[index + 1] = resolved
    end
    return slots
end

function M.MaterialSlots(entity)
    local model = (entity:GetModel() or ""):lower()
    if modelSlots[model] == nil then modelSlots[model] = ReadSlots(model) or false end
    return modelSlots[model] or entity:GetMaterials()
end

local function UpgradeSlots(profile, entity)
    if profile.IndexedSlots then return end
    local oldPaths, slots = entity:GetMaterials(), M.MaterialSlots(entity)
    local indices = {}
    for index, material in ipairs(slots) do indices[material] = indices[material] or index end
    for _, field in ipairs({"Slots", "Original", "Finishes"}) do
        local upgraded = {}
        for id, value in pairs(profile[field] or {}) do
            local oldIndex = tonumber(id)
            local material = oldIndex and oldPaths[oldIndex + 1]
            local index = material and indices[material:lower():gsub("\\", "/"):gsub("%.vmt$", "")]
            if index and index <= 32 then upgraded[tostring(index - 1)] = value end
        end
        profile[field] = upgraded
    end
    profile.IndexedSlots = true
end

function M.Get(weapon, view, model, entity)
    local profile = saved[Key(weapon, view, model)]
    if profile and IsValid(entity) then UpgradeSlots(profile, entity) end
    return profile
end

local function Store(weapon, view, model, profile)
    local hasSettings = profile and (next(profile.Groups) or next(profile.Slots)
        or (profile.Original and next(profile.Original)) or (profile.Finishes and next(profile.Finishes)))
    if hasSettings then profile.IndexedSlots = true end
    saved[Key(weapon, view, model)] = hasSettings and table.Copy(profile) or nil
end

function M.Save(weapon, view, model, profile, other)
    Store(weapon, view, model, profile)
    if other then Store(weapon, not view, other.Model, other.Profile) end
    file.Write(path, util.TableToJSON(saved, true))
end

local function MaterialName(name)
    local part = string.StripExtension(string.GetFileFromFilename(string.lower(name)))
    return part:gsub("^[vw]_", ""):gsub("^viewmodel_", ""):gsub("^worldmodel_", "")
        :gsub("_viewmodel$", ""):gsub("_worldmodel$", ""):gsub("_[vw]$", "")
end

local function MatchUnique(first, second, links, normalize)
    local names, counts, used = {}, {}, {}
    for _, id in pairs(links) do used[id] = true end
    for id, name in pairs(first) do
        if not links[id] then
            name = normalize(name)
            counts[name] = (counts[name] or 0) + 1
            names[name] = id
        end
    end
    local otherCounts = {}
    for id, name in pairs(second) do
        if not used[id] then
            name = normalize(name)
            otherCounts[name] = (otherCounts[name] or 0) + 1
        end
    end
    for id, name in pairs(second) do
        if not used[id] then
            name = normalize(name)
            if name ~= "" and counts[name] == 1 and otherCounts[name] == 1 then links[names[name]] = id end
        end
    end
end

local function ModelParts(entity, renderAppearance)
    local materials, names, groups = {}, {}, {}
    for index, material in ipairs(M.MaterialSlots(entity)) do
        if index <= 32 and renderAppearance.CanAdjust(material) then materials[tostring(index - 1)] = material end
    end
    for _, group in ipairs(entity:GetBodyGroups()) do
        if group.num > 1 then
            local id = tostring(group.id)
            names[id], groups[id] = group.name, group
        end
    end
    return {Materials = materials, Names = names, Groups = groups}
end

local function VariantNames(group)
    local variants = {}
    local models = group.submodels or {}
    local first = models[0] ~= nil and 0 or 1
    for index = 0, group.num - 1 do
        local name = models[index + first]
        if name and name ~= "" then variants[index] = name end
    end
    return variants
end

local RifleBodySlots = {
    weapon_acf_amr = {World = "amr_sheet", View = "amr_sheet1", Secondary = "amr_sheet2"},
    weapon_acf_lapua = {World = "snip_awp", View = "awp"}
}

local function LinkParts(world, firstPerson, class)
    local links = {Materials = {}, Groups = {}}
    local rifle = RifleBodySlots[class]
    if rifle then
        local worldBody, firstBody, secondary
        for id, path in pairs(world.Materials) do
            if MaterialName(path) == rifle.World then worldBody = id end
        end
        for id, path in pairs(firstPerson.Materials) do
            local name = MaterialName(path)
            if name == rifle.View then firstBody = id end
            if name == rifle.Secondary then secondary = id end
        end
        if worldBody and firstBody then
            links.Materials[worldBody] = firstBody
            links.RifleWorldBody, links.RifleViewSecondary = worldBody, secondary
        end
    end
    MatchUnique(world.Materials, firstPerson.Materials, links.Materials, string.lower)
    MatchUnique(world.Materials, firstPerson.Materials, links.Materials, MaterialName)
    local function StockName(path)
        return MaterialName(path):gsub("^rif_", ""):gsub("^pist_", ""):gsub("^smg_", "")
            :gsub("^mach_", ""):gsub("^shot_", ""):gsub("^snip_", "")
    end
    MatchUnique(world.Materials, firstPerson.Materials, links.Materials, StockName)
    if next(links.Materials) == nil and table.Count(world.Materials) == 1 and table.Count(firstPerson.Materials) == 1 then
        links.Materials[next(world.Materials)] = next(firstPerson.Materials)
    end
    local groups = {}
    MatchUnique(world.Names, firstPerson.Names, groups, string.lower)
    for worldID, viewID in pairs(groups) do
        local first, second = world.Groups[worldID], firstPerson.Groups[viewID]
        local firstNames, secondNames = VariantNames(first), VariantNames(second)
        local variants = {}
        MatchUnique(firstNames, secondNames, variants, MaterialName)
        if first.num == second.num then
            local used = {}
            for _, value in pairs(variants) do used[value] = true end
            for value = 0, first.num - 1 do
                if not variants[value] and not used[value] and (not firstNames[value] or not secondNames[value]) then
                    variants[value] = value
                end
            end
        end
        links.Groups[worldID] = {ViewID = viewID, Variants = variants}
    end
    return links
end

local function CopySlot(source, sourceID, target, targetID)
    local settings = source.Slots[sourceID]
    target.Slots[targetID] = settings and table.Copy(settings) or nil
    target.Finishes[targetID] = source.Finishes[sourceID]
    target.Original[targetID] = source.Original[sourceID]
end

local function SlotDiffers(world, worldID, firstPerson, viewID)
    if world.Finishes[worldID] ~= firstPerson.Finishes[viewID]
        or world.Original[worldID] ~= firstPerson.Original[viewID] then return true end
    local worldSlot, viewSlot = world.Slots[worldID], firstPerson.Slots[viewID]
    if not worldSlot or not viewSlot then return worldSlot ~= viewSlot end
    return worldSlot.U ~= viewSlot.U or worldSlot.V ~= viewSlot.V
        or worldSlot.Width ~= viewSlot.Width or worldSlot.Height ~= viewSlot.Height
end

local function SyncParts(links, world, firstPerson, fromView, merge)
    for worldID, viewID in pairs(links.Materials) do
        local useView = fromView or (merge and not
            (world.Slots[worldID] or world.Finishes[worldID] or world.Original[worldID]))
        if useView then
            CopySlot(firstPerson, viewID, world, worldID)
        else
            if worldID == links.RifleWorldBody and links.RifleViewSecondary
                and SlotDiffers(world, worldID, firstPerson, viewID) then
                CopySlot(world, worldID, firstPerson, links.RifleViewSecondary)
            end
            CopySlot(world, worldID, firstPerson, viewID)
        end
    end
    for worldID, group in pairs(links.Groups) do
        local viewID = group.ViewID
        if fromView or (merge and world.Groups[worldID] == nil) then
            local value = firstPerson.Groups[viewID]
            if value == nil and group.Variants[world.Groups[worldID]] ~= nil then world.Groups[worldID] = nil end
            for original, variant in pairs(group.Variants) do
                if variant == value then world.Groups[worldID] = original break end
            end
        else
            local value = world.Groups[worldID]
            if value ~= nil then
                if group.Variants[value] ~= nil then firstPerson.Groups[viewID] = group.Variants[value] end
            else
                for _, counterpart in pairs(group.Variants) do
                    if counterpart == firstPerson.Groups[viewID] then firstPerson.Groups[viewID] = nil break end
                end
            end
        end
    end
end

function M.Controls(parent, frame, style, preview, orbit, renderAppearance)
    local panel = vgui.Create("DPanel", parent)
    panel:Dock(FILL)
    panel.Paint = nil
    panel:SetVisible(false)

    local scroll = vgui.Create("DScrollPanel", panel)
    scroll:Dock(FILL)
    local world, firstPerson, links, slots, groups
    local draft
    local finishSearch, finishPicker, finishSlot, previousPage, nextPage, pageStatus
    local pageInput, goToPage
    local lastSlot

    local function Label(text)
        local label = scroll:Add("DLabel")
        label:Dock(TOP)
        label:DockMargin(6, 8, 6, 2)
        label:SetText(text)
        label:SetTall(24)
        style.Label(label)
    end

    local function RefreshPreview()
        preview.InfantryModelAppearance = draft
        renderAppearance.Preview(preview, frame.MaterialChoice, frame.FinishColor)
    end

    function panel:RefreshFinishes()
        if not IsValid(finishPicker) then return end
        local selected = draft.Finishes[finishSlot]
        local default = "Use weapon finish"
        finishPicker:Clear()
        finishPicker:AddChoice(default, "")
        if not frame.FinishPending then
            for _, path in ipairs(frame.MaterialPaths) do
                if path == selected then selected = nil end
                finishPicker:AddChoice(path, path)
            end
        end
        if selected then finishPicker:AddChoice(selected, selected) end
        finishPicker:SetValue(draft.Finishes[finishSlot] or default)
        if not pageInput:HasFocus() then pageInput:SetText(tostring(frame.FinishPage)) end
        goToPage:SetEnabled(not frame.FinishPending)
        previousPage:SetEnabled(not frame.FinishPending and frame.FinishPage > 1)
        nextPage:SetEnabled(not frame.FinishPending and frame.FinishPage < frame.FinishPages)
        pageStatus:SetText(frame.FinishPending and "Loading materials..." or
            string.format("Page %d of %d  /  %d materials", frame.FinishPage, frame.FinishPages, frame.FinishTotal or 0))
    end

    function panel:HasFinishSearchFocus()
        return (IsValid(finishSearch) and finishSearch:HasFocus()) or (IsValid(pageInput) and pageInput:HasFocus())
    end

    local function EnableTextInput(entry, onEnter)
        local pressed, keyTyped = entry.OnMousePressed, entry.OnKeyCodeTyped
        entry.OnMousePressed = function(input, code)
            frame:SetKeyboardInputEnabled(true)
            if pressed then pressed(input, code) end
            input:RequestFocus()
            frame:SetKeyboardInputEnabled(true)
        end
        entry.OnLoseFocus = function() frame:SetKeyboardInputEnabled(false) end
        entry.OnKeyCodeTyped = function(input, code)
            if code == KEY_ESCAPE then frame:Close() return end
            if code == KEY_ENTER or code == KEY_PAD_ENTER then
                if onEnter then onEnter() else input:KillFocus() end
                return
            end
            if keyTyped then keyTyped(input, code) end
        end
    end

    local function Show(entry)
        if not entry then return end
        if not IsValid(preview.Entity) or preview.Entity:GetModel() ~= entry.Model then
            preview:SetModel(entry.Model)
            orbit.Attach(preview)
        end
        if IsValid(preview.Entity) and IsValid(entry.Entity) then preview.Entity:SetSkin(entry.Entity:GetSkin()) end
        preview.InfantryModelAppearance = entry.Profile
    end

    local function ApplySlot(slot)
        if not slot.Other then return end
        CopySlot(slot.Entry.Profile, slot.ID, slot.Other.Profile, slot.OtherID)
        if links.RifleWorldBody == slot.ID and slot.Entry == world and links.RifleViewSecondary then
            CopySlot(slot.Entry.Profile, slot.ID, slot.Other.Profile, links.RifleViewSecondary)
        end
    end

    local function Build(slotIndex)
        lastSlot = slotIndex or lastSlot or 1
        scroll:Clear()
        finishSearch, finishPicker, finishSlot = nil, nil, nil
        local selected = slots[lastSlot]
        local previewModel = selected and selected.Entry or world or firstPerson
        if not previewModel then Label("This model is unavailable.") return end
        draft = previewModel.Profile
        Show(previewModel)
        RefreshPreview()

        if selected then
            local id = selected.ID
            local sliders = {}
            local checks = {}

            Label("Finish target")
            local picker = scroll:Add("DComboBox")
            picker:Dock(TOP)
            picker:SetTall(28)
            picker:DockMargin(6, 2, 6, 2)
            style.Combo(picker)
            picker:SetSortItems(false)
            picker:SetTooltip(selected.Path)
            for index, slot in ipairs(slots) do
                picker:AddChoice(index .. " / " .. string.GetFileFromFilename(slot.Path), index, slot == selected)
            end
            picker.OnSelect = function(_, _, _, index) Build(index) end

            Label("Finish for selected slot")
            finishSlot = id
            finishSearch = scroll:Add("DTextEntry")
            finishSearch:Dock(TOP)
            finishSearch:SetTall(28)
            finishSearch:DockMargin(6, 2, 6, 2)
            finishSearch:SetPlaceholderText("Search server materials")
            finishSearch:SetText(frame.FinishQuery)
            finishSearch:SetUpdateOnType(true)
            finishSearch.OnValueChange = function(_, text)
                frame:FindFinishes(text, 1)
                panel:RefreshFinishes()
            end
            EnableTextInput(finishSearch)

            finishPicker = scroll:Add("DComboBox")
            finishPicker:Dock(TOP)
            finishPicker:SetTall(28)
            finishPicker:DockMargin(6, 2, 6, 2)
            finishPicker:SetSortItems(false)
            style.Combo(finishPicker)
            finishPicker.OnSelect = function(_, _, _, path)
                local valid, reason = renderAppearance.Check(path)
                if not valid then
                    notification.AddLegacy(reason, NOTIFY_ERROR, 5)
                    panel:RefreshFinishes()
                    return
                end
                Show(selected.Entry)
                draft.Finishes[id] = path ~= "" and path or nil
                checks[selected]:SetChecked(true)
                draft.Original[id] = nil
                ApplySlot(selected)
                for _, slider in ipairs(sliders) do slider:SetEnabled(true) end
            end
            local paging = scroll:Add("DPanel")
            paging:Dock(TOP)
            paging:SetTall(28)
            paging:DockMargin(6, 2, 6, 2)
            paging.Paint = nil
            previousPage = vgui.Create("DButton", paging)
            previousPage:Dock(LEFT)
            previousPage:SetWide(82)
            previousPage:SetText("Previous")
            style.Button(previousPage)
            nextPage = vgui.Create("DButton", paging)
            nextPage:Dock(RIGHT)
            nextPage:SetWide(82)
            nextPage:SetText("Next")
            style.Button(nextPage)
            goToPage = vgui.Create("DButton", paging)
            goToPage:Dock(RIGHT)
            goToPage:SetWide(42)
            goToPage:SetText("Go")
            style.Button(goToPage)
            pageInput = vgui.Create("DTextEntry", paging)
            pageInput:Dock(RIGHT)
            pageInput:SetWide(62)
            pageInput:SetNumeric(true)
            pageInput:SetTooltip("Enter a page number for the current search.")
            local function Jump()
                if frame.FinishPending then return end
                local number = tonumber(pageInput:GetValue())
                if not number or number ~= number then return end
                local page = math.Clamp(math.floor(number), 1, frame.FinishPages)
                pageInput:KillFocus()
                frame:FindFinishes(frame.FinishQuery, page)
                panel:RefreshFinishes()
            end
            EnableTextInput(pageInput, Jump)
            goToPage.DoClick = Jump
            pageStatus = vgui.Create("DLabel", paging)
            pageStatus:Dock(FILL)
            pageStatus:SetContentAlignment(5)
            style.Label(pageStatus)
            previousPage.DoClick = function()
                frame:FindFinishes(frame.FinishQuery, frame.FinishPage - 1)
                panel:RefreshFinishes()
            end
            nextPage.DoClick = function()
                frame:FindFinishes(frame.FinishQuery, frame.FinishPage + 1)
                panel:RefreshFinishes()
            end
            panel:RefreshFinishes()
            Label("Texture placement")
            local defaults = {U = 0, V = 0, Width = 1, Height = 1}
            for _, config in ipairs({
                {"U", "Horizontal offset", -2, 2}, {"V", "Vertical offset", -2, 2},
                {"Width", "Texture width", .1, 8}, {"Height", "Texture height", .1, 8}
            }) do
                local field = config[1]
                local control = scroll:Add("DNumSlider")
                control:Dock(TOP)
                control:DockMargin(6, 2, 6, 2)
                control:SetText(config[2])
                control:SetMinMax(config[3], config[4])
                control:SetDecimals(2)
                control:SetValue((draft.Slots[id] or defaults)[field])
                control:SetEnabled(not draft.Original[id])
                sliders[#sliders + 1] = control
                control.OnValueChanged = function(_, value)
                    Show(selected.Entry)
                    local slot = draft.Slots[id] or table.Copy(defaults)
                    slot[field] = math.Round(math.Clamp(value, config[3], config[4]), 2)
                    draft.Slots[id] = (slot.U ~= 0 or slot.V ~= 0 or slot.Width ~= 1 or slot.Height ~= 1) and slot or nil
                    ApplySlot(selected)
                end
            end
            local reset = scroll:Add("DButton")
            reset:Dock(TOP)
            reset:DockMargin(6, 6, 6, 2)
            reset:SetText("Restore selected slot to original")
            style.Button(reset, true)
            reset.DoClick = function()
                Show(selected.Entry)
                draft.Original[id] = true
                draft.Finishes[id] = nil
                panel:RefreshFinishes()
                checks[selected]:SetChecked(false)
                for i, field in ipairs({"U", "V", "Width", "Height"}) do sliders[i]:SetValue(defaults[field]) end
                draft.Slots[id] = nil
                ApplySlot(selected)
                for _, slider in ipairs(sliders) do slider:SetEnabled(false) end
            end
            Label("Apply finish to these material slots")
            for index, slot in ipairs(slots) do
                local key, path, profile = slot.ID, slot.Path, slot.Entry.Profile
                local checkbox = scroll:Add("DCheckBoxLabel")
                checkbox:Dock(TOP)
                checkbox:SetTall(24)
                checkbox:DockMargin(6, 2, 6, 2)
                checkbox:SetText(index .. " / " .. string.GetFileFromFilename(path))
                checkbox:SetTooltip(path .. "\nUncheck to use this slot's original material.")
                style.Label(checkbox)
                checkbox:SetChecked(not profile.Original[key])
                checkbox.OnChange = function(_, checked)
                    profile.Original[key] = not checked and true or nil
                    ApplySlot(slot)
                    if slot == selected then
                        for _, slider in ipairs(sliders) do slider:SetEnabled(checked) end
                    end
                end
                checks[slot] = checkbox
            end

        else
            Label("This model has no editable material slots.")
        end

        Label("Bodygroups")
        local found = false
        for _, body in ipairs(groups) do
            local group, entry = body.Group, body.Entry
            found = true
            local id = tostring(group.id)
            local choices = scroll:Add("DComboBox")
            choices:Dock(TOP)
            choices:SetTall(28)
            choices:DockMargin(6, 2, 6, 2)
            style.Combo(choices)
            local default = entry.Entity:GetBodygroup(group.id)
            choices:AddChoice(group.name .. " / Model default", false, entry.Profile.Groups[id] == nil)
            for value = 0, group.num - 1 do
                local name = group.submodels and group.submodels[group.submodels[0] ~= nil and value or value + 1]
                local option = name and name ~= "" and string.StripExtension(string.GetFileFromFilename(name)) or tostring(value)
                if value == default then option = option .. " (default)" end
                choices:AddChoice(group.name .. " / " .. option, value, entry.Profile.Groups[id] == value)
            end
            choices.OnSelect = function(_, _, _, value)
                entry.Profile.Groups[id] = value ~= false and value or nil
                if body.Other and (value == false or body.Link.Variants[value] ~= nil) then
                    body.Other.Profile.Groups[body.Link.ViewID] = value ~= false and body.Link.Variants[value] or nil
                end
                Show(entry)
            end
        end
        if not found then Label("This model has no adjustable bodygroups.") end

    end

    local function LoadModel(entity, firstPersonModel)
        if not IsValid(entity) then return end
        local path = entity:GetModel()
        if not path or path == "" then return end
        local profile = table.Copy(M.Get(frame.Weapon, firstPersonModel, path, entity) or {Groups = {}, Slots = {}})
        profile.Original = profile.Original or {}
        profile.Finishes = profile.Finishes or {}
        return {Model = path, Entity = entity, Profile = profile}
    end

    local function AddTargets(entry, parts, other, skipSlots, skipGroups)
        if not entry then return end
        for index = 1, math.min(32, #M.MaterialSlots(entry.Entity)) do
            local id = tostring(index - 1)
            local material = parts.Materials[id]
            if material and not skipSlots[id] then
                local otherID = other and links.Materials[id]
                slots[#slots + 1] = {Entry = entry, ID = id, Path = material,
                    Other = otherID and other, OtherID = otherID}
            end
        end
        for _, group in ipairs(entry.Entity:GetBodyGroups()) do
            local id = tostring(group.id)
            if parts.Groups[id] and not skipGroups[id] then
                local link = other and links.Groups[id]
                groups[#groups + 1] = {Entry = entry, Group = group, Link = link, Other = link and other}
            end
        end
    end

    local function Initialize()
        if slots then return end
        world = LoadModel(frame.Weapon, false)
        firstPerson = LoadModel(LocalPlayer():GetViewModel(), true)
        local worldParts = world and ModelParts(world.Entity, renderAppearance)
        local viewParts = firstPerson and ModelParts(firstPerson.Entity, renderAppearance)
        local linkedSlots, linkedGroups = {}, {}
        if world and firstPerson then
            links = LinkParts(worldParts, viewParts, frame.Weapon:GetClass())
            SyncParts(links, world.Profile, firstPerson.Profile, false, true)
            for _, viewID in pairs(links.Materials) do linkedSlots[viewID] = true end
            for _, group in pairs(links.Groups) do
                local count = 0
                for _ in pairs(group.Variants) do count = count + 1 end
                linkedGroups[group.ViewID] = count == viewParts.Groups[group.ViewID].num
            end
        end
        slots, groups = {}, {}
        AddTargets(world, worldParts, firstPerson, {}, {})
        AddTargets(firstPerson, viewParts, nil, linkedSlots, linkedGroups)
    end

    function panel:Reload()
        slots, groups, links, draft, lastSlot = nil, nil, nil, nil, nil
        world, firstPerson = nil, nil
        if frame.EditorMode == "appearance" then self:Enter() end
    end

    function panel:Enter()
        Initialize()
        preview:SetVisible(world ~= nil or firstPerson ~= nil)
        Build()
    end

    function panel:Leave()
        Show(world or firstPerson)
    end

    function panel:Save(reset)
        if reset then
            local prefix = frame.Weapon:GetClass() .. "|"
            for key in pairs(saved) do
                if string.StartWith(key, prefix) then saved[key] = nil end
            end
            for _, entry in pairs({world = world, firstPerson = firstPerson}) do
                entry.Profile.Groups, entry.Profile.Slots, entry.Profile.Original, entry.Profile.Finishes = {}, {}, {}, {}
            end
            lastSlot = nil
            Build()
        end
        if world then
            M.Save(frame.Weapon, false, world.Model, world.Profile, firstPerson)
        elseif firstPerson then
            M.Save(frame.Weapon, true, firstPerson.Model, firstPerson.Profile)
        elseif reset then
            file.Write(path, util.TableToJSON(saved, true))
        end
    end

    return panel
end

return M
