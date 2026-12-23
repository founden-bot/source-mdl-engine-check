-- Loads every model listed in models.txt and prints what the engine reports for it.
file.Write("engine_check.txt", "")
local function out(s)
  print("[check] " .. tostring(s))
  file.Append("engine_check.txt", "[check] " .. tostring(s) .. "\n")
end

local function vec(v) return string.format("%.3f %.3f %.3f", v.x, v.y, v.z) end

local function checkProp(path)
  out("prop " .. path .. " exists=" .. tostring(file.Exists(path, "GAME")) .. " valid=" .. tostring(util.IsValidModel(path)) .. " validprop=" .. tostring(util.IsValidProp(path)))
  local e = ents.Create("prop_physics")
  if not IsValid(e) then out("  could not create prop_physics") return end
  e:SetModel(path)
  e:SetPos(Vector(0, 0, 200))
  e:Spawn()
  e:Activate()
  if not IsValid(e) then out("  removed on spawn") return end
  local mins, maxs = e:GetModelBounds()
  out("  bounds " .. vec(mins) .. " | " .. vec(maxs))
  out("  bones " .. e:GetBoneCount() .. " sequences " .. e:GetSequenceCount() .. " hitboxes " .. tostring(e:GetHitBoxCount(0)) .. " seq0 " .. tostring(e:GetSequenceName(0)))
  out("  materials " .. table.concat(e:GetMaterials() or {}, ","))
  local p = e:GetPhysicsObject()
  if IsValid(p) then
    local a, b = p:GetAABB()
    local mesh = p:GetMeshConvexes()
    out("  physics ok mass " .. p:GetMass() .. " volume " .. tostring(p:GetVolume()) .. " surface " .. tostring(p:GetMaterial()) .. " convexes " .. tostring(mesh and #mesh) .. " center " .. vec(p:GetMassCenter()) .. " inertia " .. vec(p:GetInertia()))
    out("  physics aabb " .. vec(a) .. " | " .. vec(b))
  else
    out("  NO PHYSICS")
  end
  return e
end

local props = {}
local function run()
  local list = file.Read("lua/engine_check_models.lua", "GAME") or ""
  for path in string.gmatch(list, "[^\r\n]+") do
    path = string.Trim(path)
    if path ~= "" and string.sub(path, 1, 2) ~= "--" then
      local ok, err = pcall(checkProp, path)
      if ok then props[#props + 1] = { path, err } else out("  ERROR " .. tostring(err)) end
    end
  end
  timer.Simple(3, function()
    for _, p in ipairs(props) do
      if IsValid(p[2]) then out("after 3s " .. p[1] .. " at " .. vec(p[2]:GetPos()) .. " sleeping " .. tostring(IsValid(p[2]:GetPhysicsObject()) and p[2]:GetPhysicsObject():IsAsleep())) end
    end
    out("done")
    timer.Simple(0.5, function() engine.CloseServer() end)
  end)
end

hook.Add("InitPostEntity", "engine_check", function()
  out("version " .. tostring(VERSION) .. " map " .. game.GetMap())
  timer.Simple(1, function()
    local ok, err = pcall(run)
    if not ok then out("ERROR " .. tostring(err)) engine.CloseServer() end
  end)
end)
