ENT.Type = "anim"
ENT.Base = "base_anim"
ENT.PrintName = "ACF Infantry Explosive"
ENT.Spawnable = false
ENT.DoNotDuplicate = true
ENT.DisableDuplicator = true
ENT.C4Filler = 0.625 -- kg TNT-equivalent input to native ACF blast
ENT.C4FragmentMass = 0.125 -- kg total casing mass
ENT.ClaymoreFiller = 0.0625 -- kg: small omnidirectional blast; forward fragments are separate
ENT.ClaymoreFragmentMass = 0.025 -- kg native blast casing mass
ENT.ClaymorePellets = 60
ENT.C4Pellets = 60 -- omnidirectional native AP fragments
ENT.FragmentCaliber = 12 -- mm; native AP conversion supplies mass and drag
ENT.FragmentPenetration = 120 -- mm RHA at launch; native ACF calculates required speed
ENT.ClaymoreBlastReachMultiplier = 1.1 -- blast extends beyond the full trigger range
ENT.ClaymoreRange = 180 -- Source units, proximity trigger range
ENT.ClaymoreTriggerCos = math.cos(math.rad(40)) -- 80 degree full trigger cone

-- ACE ATL source settings, adapted to native ACF-3 explosion inputs.
ENT.AntiTankFiller = 50 -- kg TNT-equivalent, ACE's heweight
ENT.AntiTankFragmentMass = 50 -- kg casing, ACE's fragmass
ENT.AntiTankMinMass = 100 -- kg trigger threshold, ignores small debris
