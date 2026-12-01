<img width="256" height="256" alt="Acfinfantrysmall" src="https://github.com/user-attachments/assets/42ee951a-8789-446b-9355-8d200f6212d8" />

# ACF Infantry

This is an unofficial weapons pack for ACF Volumetrics that adds many new additions, being based originally on ACF-3-SWEPS.

ACF Infantry adds ACF-based small arms, launchers, throwables, deployables, and support equipment to Garry's Mod. The pack includes **35 spawnable items** and a unified ACF Customization menu.

If you find any issues, please report them in the issues area of the GitHub, or if you are in the VSS Discord, just look for "Wise" and you can DM me about it; I am more than welcome to talk!

Here is our discord link: https://discord.gg/YhvVnC7qMY

<img width="2048" height="1170" alt="vsslogowhite" src="https://github.com/user-attachments/assets/451980b2-761e-4fcd-be4c-e7a8576e9a25" />

## Major recent changes

The table summarizes the major changes since the previous GitHub version at commit `4c8b3da`. [ACF Infantry on GitHub](https://github.com/WiseOL/ACF-Infantry) · [Previous version](https://github.com/WiseOL/ACF-Infantry/commit/4c8b3da8bc2906585ad579424de11149de8a0543)

| Area | Previous version | This version |
| --- | --- | --- |
| ACF support | Targets the ACF-3 VSS fork. | Targets upstream ACF-3 and its integrated missile system. |
| Equipment | 31 spawnable items. | 35 items with the **M32 MGL**, **Flare Launcher**, **Fragmentation Grenade**, and **Anti-Tank Mine**. |
| Weapon appearance | No C-key appearance editor. | One live preview for per-part finishes, weapon color, bodygroups, and horizontal/vertical texture offsets and scaling. Matching parts share edits across the first-person and world models. |
| Materials and saved profiles | No searchable finish catalog or customization profiles. | Search and page through mounted server materials. Applied appearance, tracer color, and crosshair settings are saved per player and weapon and restored when the player rejoins the same server. |
| Aiming and handling | Original handling and aiming displays. | Rebalanced firearm handling and player damage, plus configurable crosshairs for supported weapons and launchers, including while scoped. |
| Ammunition | XM25 with its original HE setup and a buckshot shotgun. | M32 and XM25 support HE and smoke. The M32 supports mixed cylinders. The shotgun can select buckshot, slug, or Dragon’s Breath, and the revolver also supports Dragon’s Breath. |
| Support equipment | Existing Health Stim and Suit Armor. | Right-click treatment or armor sharing for nearby players. |

The in-game **Flare Launcher** fires a physical countermeasure that expires **five seconds after launch**. It can distract eligible guided missiles, and player contact can apply its Dragon’s Breath effects.

Here is some showcase photography of the ACF Infantry pack below:

Showcase of different usable SWEPS:

<img width="2299" height="835" alt="showcase" src="https://github.com/user-attachments/assets/ef4f0e76-d7fd-463b-95e0-fda125facd0f" />

Showcase of weapon skin on the AK47:

<img width="3200" height="2000" alt="20EC70~1" src="https://github.com/user-attachments/assets/859ad6aa-f9b2-40bd-827e-4460dbf19a21" />

Showcase of the weapon appearance menu:

<img width="1920" height="1080" alt="203426~1" src="https://github.com/user-attachments/assets/4d941147-dd2d-4705-945d-c7ee9892edc0" />

Showcase of the tracer color menu:

<img width="1920" height="1080" alt="2028D8~1" src="https://github.com/user-attachments/assets/dbe70910-b990-4a55-9725-3b335e33a0ce" />

Showcase of the Crosshair menu:

<img width="1920" height="1080" alt="2071AD~1" src="https://github.com/user-attachments/assets/53b99574-d8b5-494e-9001-9c3bfc7b8b19" />

*Disclaimer*

**Some materials shown on weapons in this photography are not in the standalone pack.**

## Install and use

1. Install upstream [ACF-3](https://github.com/ACF-Team/ACF-3) and its dependencies, including [Contraption Framework](https://github.com/ACF-Team/CFW). Install [Wiremod](https://github.com/wiremod/wire) for thermal goggles.
2. Mount Counter-Strike: Source content where required. Server materials also need to be installed or distributed to clients.
3. Extract `acf_infantry` into `garrysmod/addons/`. For an upgrade, replace the existing addon folder, then restart the server and reconnect.
4. Open **Q → Weapons → ACF Infantry**. Equip a supported weapon or launcher while grounded and press **C**. Use **Weapon appearance**, **Tracer color** where available, or **Crosshair**, then click **Apply** in that section.

Some models share one texture across several parts, so those parts change together. The material picker can convert supported world textures to weapon finishes. Effect-only shaders or missing client assets may be unavailable. The menu remembers your material search and page when you reopen it during the same game session.

## Credits and license

ACF Infantry is based on the [ACF-3-SWEPs project](https://github.com/ACF-Team/ACF-3-SWEPs). Thanks to the ACF and Wiremod contributors, Valve, and the creators of the bundled presentation assets, including Rocks (Stinger), FrazierWing (seeker tone), Mazima Gofo (HL:A Gear credit), and Hoff (BO1 Claymore credit). AT4/C4 presentation assets are from Insurgency.

**ACF Suit Armor assets.** The armor plate model, materials, and sound come from the Garry's Mod Workshop addon by Sunny. Sunny credits Infinity Ward for the original Call of Duty: Warzone plate and sound, datæ for the Warzone plate port, and CyborgParrot for the Half-Life 2 battery replacement. [Armor Plate for Battery Replacement](https://steamcommunity.com/sharedfiles/filedetails/?id=2622292371)

The code is distributed under the [MIT license](LICENSE.md). Third-party assets retain their original rights and terms. ACE attribution for the mine and flare launcher is included in [licenses/](licenses/).
