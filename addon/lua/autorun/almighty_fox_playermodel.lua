-- Almighty Fox: a player model made with Almighty (almighty.you). In the game: hold C, then Player Model.
player_manager.AddValidModel("Almighty Fox", "models/player/almighty/almighty_fox.mdl")
list.Set("PlayerOptionsModel", "Almighty Fox", "models/player/almighty/almighty_fox.mdl")
player_manager.AddValidHands("Almighty Fox", "models/weapons/c_arms_almighty_fox.mdl", 0, "00000000")
-- In the spawn menu (Q) under Addon Spawnlists: a click makes a ragdoll of it.
if CLIENT then hook.Add("PopulatePropMenu", "almighty_almighty_fox_ragdoll", function()
	spawnmenu.AddPropCategory("almighty_almighty_fox_ragdoll", "Almighty Fox", { { type = "model", model = "models/player/almighty/almighty_fox.mdl" } }, "icon16/user.png")
end) end
