-- elephant: a prop made with Almighty (almighty.you). In the spawn menu (Q) under Addon Spawnlists.
hook.Add("PopulatePropMenu", "almighty_elephant", function()
	spawnmenu.AddPropCategory("almighty_elephant", "elephant", { { type = "model", model = "models/almighty/elephant.mdl" } }, "icon16/brick.png")
end)
