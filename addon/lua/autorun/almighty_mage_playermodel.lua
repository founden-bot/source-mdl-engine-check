-- Almighty Mage: a player model made with Almighty (almighty.you). In the game: hold C, then Player Model.
player_manager.AddValidModel("Almighty Mage", "models/player/almighty/almighty_mage.mdl")
list.Set("PlayerOptionsModel", "Almighty Mage", "models/player/almighty/almighty_mage.mdl")
player_manager.AddValidHands("Almighty Mage", "models/weapons/c_arms_almighty_mage.mdl", 0, "00000000")
-- In the spawn menu (Q) under Addon Spawnlists: a click makes a ragdoll of it.
if CLIENT then hook.Add("PopulatePropMenu", "almighty_almighty_mage_ragdoll", function()
	spawnmenu.AddPropCategory("almighty_almighty_mage_ragdoll", "Almighty Mage", { { type = "model", model = "models/player/almighty/almighty_mage.mdl" } }, "icon16/user.png")
end) end
