AddCSLuaFile()
SWEP.Base = "weapon_acf_deployable_base"
SWEP.PrintName = "ACF Anti-Tank Mine"
SWEP.Category = "ACF Infantry"
SWEP.SubCategory = "Throwables and Deployables"
SWEP.Spawnable = true
SWEP.DeployableKind = "atmine"
SWEP.MaxDeployed = 8
SWEP.ViewModel = "models/weapons/v_slam.mdl"
SWEP.WorldModel = "models/weapons/w_slam.mdl"
SWEP.UseHands = false
SWEP.HoldType = "slam"
SWEP.Primary.ClipSize = 1
SWEP.Primary.DefaultClip = 101
SWEP.Primary.Ammo = "ACFInfantryAntiTankMine"
SWEP.Primary.Automatic = false
SWEP.Instructions = "Left click: plant on world ground. Arms after 2 seconds. Vehicles or props of 100 kg or more trigger it. Use your own mine to recover it."
SWEP.IconOverride = "vgui/acf_sweps/antitankmine.png"
SWEP.ACFMenuImage = "vgui/acf_sweps/antitankmine.png"
SWEP.ACFMenuImageScale = 0.95
-- Stock SLAM model uses engine activities, not the donor named-animation helper.
function SWEP:PlayDeployableAnimation(name)
    local activity = name == "draw" and ACT_SLAM_TRIPMINE_DRAW
        or name == "drawbackhigh" and ACT_SLAM_TRIPMINE_ATTACH or ACT_SLAM_TRIPMINE_IDLE
    self:SendWeaponAnim(activity)
end
