-- potted cactus: a prop made with Almighty (almighty.you). In the spawn menu (Q) under Addon Spawnlists.
hook.Add("PopulatePropMenu", "almighty_potted_cactus", function()
	spawnmenu.AddPropCategory("almighty_potted_cactus", "potted cactus", { { type = "model", model = "models/almighty/potted_cactus.mdl" } }, "icon16/brick.png")
end)
