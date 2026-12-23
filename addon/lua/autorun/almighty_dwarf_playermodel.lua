-- Almighty Dwarf: a player model made with Almighty (almighty.you). In the game: hold C, then Player Model.
player_manager.AddValidModel("Almighty Dwarf", "models/player/almighty/almighty_dwarf.mdl")
list.Set("PlayerOptionsModel", "Almighty Dwarf", "models/player/almighty/almighty_dwarf.mdl")
player_manager.AddValidHands("Almighty Dwarf", "models/weapons/c_arms_almighty_dwarf.mdl", 0, "00000000")
-- In the spawn menu (Q) under Addon Spawnlists: a click makes a ragdoll of it.
if CLIENT then hook.Add("PopulatePropMenu", "almighty_almighty_dwarf_ragdoll", function()
	spawnmenu.AddPropCategory("almighty_almighty_dwarf_ragdoll", "Almighty Dwarf", { { type = "model", model = "models/player/almighty/almighty_dwarf.mdl" } }, "icon16/user.png")
end) end
