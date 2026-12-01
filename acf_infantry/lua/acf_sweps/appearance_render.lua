if SERVER then AddCSLuaFile() return end
if ACFInfantryAppearanceRender then return ACFInfantryAppearanceRender end
local M = {}; ACFInfantryAppearanceRender = M
local ModelAppearance = include("acf_sweps/appearance_model.lua")
local materials = {}
local function Hands(name)
    name = name:lower():gsub("\\", "/")
    local file = string.StripExtension(string.GetFileFromFilename(name))
    return name:find("/hands/", 1, true) or name:find("/v_hand/", 1, true) or name:find("/arms/", 1, true)
        or file == "hand" or file == "arms" or file == "v_hand" or file == "v_hand_sheet" or file:match("_sleeve$") or file:find("hands", 1, true)
        or file:find("glove", 1, true) or file:match("^arms[_%d]")
end
local function Scope(name)
    return name:lower():find("inf_a35/susat", 1, true) ~= nil
end
-- GetKeyValues contains live ITexture/Vector/VMatrix objects. CreateMaterial
-- accepts texture NAMES, not ITexture objects. Never feed that raw table back.
local function IsTextureReady(texture)
    if not texture then return false end
    if texture.IsErrorTexture then return not texture:IsErrorTexture() end
    return not texture.IsError or not texture:IsError()
end

local FinishTextures = {"$basetexture", "$basetexture2", "$texture", "$detail", "$refracttinttexture"}
local function FinishTexture(source)
    for _, key in ipairs(FinishTextures) do
        local texture = source:GetTexture(key)
        if IsTextureReady(texture) and not string.StartWith(texture:GetName():lower(), "_rt_") then
            return texture, key
        end
    end
end
function M.CanAdjust(path)
    local name = path:lower():gsub("\\", "/")
    local slot = string.StripExtension(string.GetFileFromFilename(name))
    local amrOptics = name:find("/v_sniper/", 1, true) and
        (slot == "amr_scope" or slot == "amr_rendertarget" or slot == "amr_lens")
    return not Hands(name) and not amrOptics
end
local TransformKeys = {"$basetexturetransform", "$bumptransform", "$detailtexturetransform", "$envmapmasktransform"}
function M.Material(path, color, finish, scopeSurface, slot, index)
    if not path or path == "" then return end
    local cacheKey = path .. (scopeSurface and "_scope" or finish and "_opaque" or "_original")
    if slot then cacheKey = cacheKey .. ":slot:" .. index end
    local entry = materials[cacheKey]
    if not entry then
        local source = Material(path)
        if source:IsError() then return nil, "Material is not installed on your client." end
        local shader = source:GetShader()
        if finish and shader:lower() == "wireframe" then return source end
        local diffuse, diffuseKey = FinishTexture(source)
        local native = shader:lower() == "vertexlitgeneric" or shader:lower() == "unlitgeneric"
        if finish and not diffuse and (not native or source:GetTexture("$basetexture")) then
            return nil, "This material has no usable static texture on your client."
        end
        if not native then shader = "VertexLitGeneric" end
        local values, textures, vectors, matrices = {}, {}, {}, {}
        for key, value in pairs(source:GetKeyValues()) do
            local name = key:lower()
            if name:sub(1, 1) == "$" and not name:find("$flags", 1, true) then
                local kind = type(value)
                if kind == "string" or kind == "number" then values[name] = value
                elseif kind == "boolean" then values[name] = value and 1 or 0
                elseif isvector(value) then vectors[name] = value
                elseif ismatrix(value) then matrices[name] = value
                elseif (kind == "ITexture" or kind == "userdata" or kind == "table") and value.GetName then
                    values[name] = value:GetName()
                    textures[name] = value
                end
            end
        end
        -- World/effect shader state (depth, fog, refraction, hidden passes) must
        -- not leak into an ordinary lit weapon finish.
        if not native then
            local bump, detail = values["$bumpmap"], values["$detail"]
            values = {["$bumpmap"] = bump, ["$detail"] = detail}
            for key in pairs(textures) do
                if key ~= "$basetexture" and key ~= "$bumpmap" and key ~= "$detail" then textures[key] = nil end
            end
            vectors, matrices = {}, {}
        else
            -- Preserve legitimate glass/wireframe/alpha flags, but never hide
            -- a whole gun or render it through walls because of a finish.
            local flags = source:GetInt("$flags") or 0
            values["$flags"] = bit.band(flags, bit.bnot(4 + 32768))
        end
        if (finish or not native) and diffuse then
            values["$basetexture"] = diffuse:GetName()
            textures["$basetexture"] = diffuse
            if diffuseKey == "$detail" then
                values["$detail"], textures["$detail"] = nil, nil
            end
        end
        values["$model"], values["$vertexcolor"], values["$vertexalpha"] = 1, 1, 1
        values["$no_draw"], values["$ignorez"] = 0, 0
        if tonumber(values["$alpha"]) and tonumber(values["$alpha"]) <= 0 then values["$alpha"] = 1 end
        if finish or scopeSurface then
            -- A finish is an opaque coating, not the source material's render
            -- pass. Texture alpha/masks must not cut holes into unrelated UVs.
            shader = "VertexLitGeneric"
            values["$flags"] = nil
            values["$alpha"], values["$vertexalpha"] = 1, 0
            for _, key in ipairs({"$translucent", "$alphatest", "$additive", "$nocull",
                "$ignorez", "$no_draw", "$selfillum", "$wireframe", "$decal",
                "$vertexalphatest", "$alphatocoverage", "$distancealpha", "$softedges",
                "$depthblend", "$invertphongmask", "$phongalphamask"}) do values[key] = 0 end
            values["$alphatestreference"] = 0
            -- Imported SUSAT housing needs its back faces when viewed from
            -- the flipped first-person model; keep both faces opaque.
            if scopeSurface then values["$nocull"] = 1 end
        end
        local clone = CreateMaterial("acf_infantry_finish_v18_" .. util.CRC(cacheKey), shader, values)
        if clone:IsError() then return nil, "Garry's Mod could not build a weapon finish from this material." end
        for key, texture in pairs(textures) do clone:SetTexture(key, texture) end
        for key, vector in pairs(vectors) do
            if key ~= "$color" and key ~= "$color2" then clone:SetVector(key, vector) end
        end
        for key, matrix in pairs(matrices) do clone:SetMatrix(key, matrix) end
        clone:SetVector("$color", Vector(1, 1, 1))
        entry = {Material = clone, Matrices = matrices}; materials[cacheKey] = entry
    end
    if slot then
        local key = table.concat({slot.U, slot.V, slot.Width, slot.Height}, ":")
        if entry.Transform ~= key then
            local uv = Matrix()
            uv:SetScale(Vector(1 / slot.Width, 1 / slot.Height, 1))
            uv:SetTranslation(Vector(-slot.U / slot.Width, -slot.V / slot.Height, 0))
            for _, parameter in ipairs(TransformKeys) do
                local base = entry.Matrices[parameter]
                if base or parameter == "$basetexturetransform" then
                    entry.Material:SetMatrix(parameter, base and base * uv or uv)
                end
            end
            entry.Transform = key
        end
    end
    color = color or color_white
    entry.Material:SetVector("$color2", Vector(color.r / 255, color.g / 255, color.b / 255))
    return entry.Material
end
function M.Check(path)
    if not path or path == "" then return true end
    local material, reason = M.Material(path, color_white, true, false)
    return material ~= nil, reason
end

local function ApplyGroups(entity, profile)
    local original = {}
    if not profile then return original end
    for key, value in pairs(profile.Groups) do
        local id = tonumber(key)
        if id and value >= 0 and value < entity:GetBodygroupCount(id) then
            local previous = entity:GetBodygroup(id)
            if previous ~= value then
                original[id] = previous
                entity:SetBodygroup(id, value)
            end
        end
    end
    return original
end
local function RestoreGroups(entity, original)
    for id, value in pairs(original) do entity:SetBodygroup(id, value) end
end
local function Apply(entity, path, color, active, profile, previous)
    entity:SetMaterial("")
    for index, original in ipairs(ModelAppearance.MaterialSlots(entity)) do
        local id = tostring(index - 1)
        local default = profile and profile.Original and profile.Original[id]
        local slot = not default and profile and profile.Slots[id]
        local selected = not default and profile and profile.Finishes and profile.Finishes[id]
        local finish = not default and (active or selected)
        if index <= 32 and M.CanAdjust(original) and (finish or Scope(original) or slot) then
            local source = selected or (finish and path ~= "" and path) or original
            if Scope(source) then source = "acf_infantry/m32_scope_solid_v7" end
            local coated = finish and (selected or path ~= "")
            local material
            if Scope(original) and not finish and not slot then
                material = Material("acf_infantry/m32_scope_solid_v7")
                if material:IsError() then material = nil end
            else
                material = M.Material(source, finish and color or color_white, coated, Scope(original), slot, index)
            end
            if not material and source ~= original then
                material = M.Material(original, finish and color or color_white, false, Scope(original), slot, index)
            end
            if material then
                previous[index - 1] = true
                render.MaterialOverrideByIndex(index - 1, material)
            end
        end
    end
    entity:SetColor(color_white)
end
local function RestoreSlots(previous)
    for index in pairs(previous) do render.MaterialOverrideByIndex(index) end
end
function M.Preview(panel, path, color)
    panel.InfantryFinishPath, panel.InfantryFinishColor = path, color
    panel:SetColor(color_white)
    panel.PreDrawModel = function(_, entity)
        panel.InfantryPreviewGroups = ApplyGroups(entity, panel.InfantryModelAppearance)
        panel.InfantryPreviewSlots = {}
        local finish = panel.InfantryFinishPath or ""
        local tint = panel.InfantryFinishColor or color_white
        local active = finish ~= "" or tint.r ~= 255 or tint.g ~= 255 or tint.b ~= 255
        Apply(entity, finish, tint, active, panel.InfantryModelAppearance, panel.InfantryPreviewSlots)
    end
    panel.PostDrawModel = function(_, entity)
        RestoreGroups(entity, panel.InfantryPreviewGroups or {})
        RestoreSlots(panel.InfantryPreviewSlots or {})
        panel.InfantryPreviewGroups, panel.InfantryPreviewSlots = nil, nil
    end
end
function M.Begin(entity, weapon, viewmodel)
    local active = weapon:GetNW2Bool("InfantryAppearanceActive", false)
    local profile = weapon:GetOwner() == LocalPlayer() and ModelAppearance.Get(weapon, viewmodel, entity:GetModel(), entity)
    if not active and not profile and weapon:GetClass() ~= "weapon_acf_m32" then return end
    local r, g, b = render.GetColorModulation()
    local state = {Entity = entity, Color = entity:GetColor(), Material = entity:GetMaterial(), Sub = {}, RGB = {r, g, b}}
    state.Groups = ApplyGroups(entity, profile)
    state.Model = entity:GetModel()
    local rgb = weapon:GetNW2Vector("InfantryAppearanceColor", Vector(1, 1, 1))
    if active or (profile and (next(profile.Slots) or (profile.Finishes and next(profile.Finishes)))) or weapon:GetClass() == "weapon_acf_m32" then
        Apply(entity, weapon:GetNW2String("InfantryAppearanceMaterial", ""), active and Color(rgb.x * 255, rgb.y * 255, rgb.z * 255) or color_white, active, profile, state.Sub)
        render.SetColorModulation(1, 1, 1)
    end
    return state
end
function M.Finish(state)
    if not state then return end
    local entity = state.Entity
    if IsValid(entity) and entity:GetModel() == state.Model then
        RestoreGroups(entity, state.Groups)
        entity:SetColor(state.Color); entity:SetMaterial(state.Material)
    end
    RestoreSlots(state.Sub)
    render.SetColorModulation(unpack(state.RGB))
end
return M
