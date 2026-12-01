# ACE flare-gun adaptation

Source: https://github.com/ACE-Project-Team/ArmoredCombatExtended
Commit: 9e799062beaabc476b00e0f04c0932e469c7d72b

Design reference: lua/weapons/weapon_ace_flaregun/shared.lua and lua/entities/ace_flare/.
Bundled assets: materials/entities/weapon_ace_flaregun.png and sound/acf_extra/tankfx/flare_launch.wav, stored under private ACF Infantry paths.
Stock models models/weapons/c_pistol.mdl (GMod hand-compatible replacement for ACE's legacy v_pistol), models/weapons/w_pistol.mdl and models/Items/AR2_Grenade.mdl are referenced from Garry's Mod and are not redistributed.
The ACFM_Flare particle is supplied by the required ACF-3 installation, not copied from ACE.
ACE's MIT license and copyright notice are preserved in ACE-Flare-Gun-LICENSE.md.
The new SWEP/entity/countermeasure adapter uses ACF Infantry's shared damage and current ACF-3 guidance interfaces without modifying ACE/ACF global classes.
