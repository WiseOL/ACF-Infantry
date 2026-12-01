-- Effects are client Lua, not resource-download material files.
if SERVER then
    AddCSLuaFile()
    AddCSLuaFile("effects/acf_infantry_safe_smoke/init.lua")
else
    -- Register explicitly as well: clients joining through server downloads
    -- must not depend on discovering an addon-local effects directory.
    local previous = EFFECT
    EFFECT = {}
    include("effects/acf_infantry_safe_smoke/init.lua")
    effects.Register(EFFECT, "acf_infantry_safe_smoke")
    EFFECT = previous
end
