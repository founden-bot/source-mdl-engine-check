-- Loads every model listed in engine_check_models.lua and prints what the engine reports for it.
--   prop <path>            spawned as prop_physics above the ground, left to fall, and read again once it lies still
--   player <path> <like>   its animations compared bone by bone with those of the game's own player model <like>,
--                          then spawned as prop_ragdoll and left to fall
--   nextbot <class>        see nextbot_check.lua
file.Write("engine_check.txt", "")
local function out(s)
  print("[check] " .. tostring(s))
  file.Append("engine_check.txt", "[check] " .. tostring(s) .. "\n")
end
local function vec(v) return string.format("%.3f %.3f %.3f", v.x, v.y, v.z) end
local function ang(v) return string.format("%.1f %.1f %.1f", v.p, v.y, v.r) end

local ground
local slot = 0
local function place()
  if not ground then
    local t = util.TraceLine({ start = Vector(0, 0, 0), endpos = Vector(0, 0, -20000), mask = MASK_SOLID })
    ground = t.HitPos
    out("ground " .. vec(ground) .. " hit " .. tostring(t.Hit) .. " world " .. tostring(t.HitWorld))
  end
  slot = slot + 1
  local at = ground + Vector((slot % 6) * 300, math.floor(slot / 6) * 300, 0)
  local t = util.TraceLine({ start = at + Vector(0, 0, 500), endpos = at - Vector(0, 0, 2000), mask = MASK_SOLID })
  if math.abs(t.HitPos.z - at.z) > 0.1 then out("  the ground here is " .. string.format("%.2f", t.HitPos.z - at.z) .. " off") end
  return Vector(at.x, at.y, t.HitPos.z)
end

local falling = {}
local function checkProp(path)
  out("prop " .. path .. " exists=" .. tostring(file.Exists(path, "GAME")) .. " valid=" .. tostring(util.IsValidModel(path)) .. " validprop=" .. tostring(util.IsValidProp(path)))
  local e = ents.Create("prop_physics")
  if not IsValid(e) then out("  could not create prop_physics") return end
  local at = place()
  e:SetModel(path)
  e:SetPos(at + Vector(0, 0, 40))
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
    p:Wake()
  else
    out("  NO PHYSICS")
  end
  -- A bullet from the front, against its hit box and its collision.
  local c = e:LocalToWorld((mins + maxs) / 2)
  local t = util.TraceLine({ start = c + Vector(400, 0, 0), endpos = c - Vector(400, 0, 0), filter = function(o) return o == e end, mask = MASK_SHOT })
  out("  shot hits " .. tostring(t.Entity == e) .. " at x " .. string.format("%.2f", t.HitPos.x - e:GetPos().x) .. " surface " .. tostring(util.GetSurfacePropName(t.SurfaceProps)))
  falling[#falling + 1] = { path, e, at }
end

local SEQUENCES = { "idle_all_01", "walk_all", "run_all_01", "cwalk_all", "idle_ar2", "swimming_all", "sit", "taunt_dance_base", "gesture_wave_original" }
local BONES = { "Pelvis", "Spine", "Spine2", "Spine4", "Neck1", "Head1", "R_Clavicle", "R_UpperArm", "R_Forearm", "R_Hand", "L_Clavicle", "L_UpperArm", "L_Forearm", "L_Hand", "R_Thigh", "R_Calf", "R_Foot", "L_Thigh", "L_Calf", "L_Foot" }

local function dummy(path, at)
  local e = ents.Create("prop_dynamic")
  e:SetModel(path)
  e:SetPos(at)
  e:SetKeyValue("solid", "0")
  e:Spawn()
  e:Activate()
  return e
end

-- One entity for each pose, read half a second later: an entity's bones are worked out in the engine's own time.
local function stand(path, at, name, cycle)
  local e = dummy(path, at)
  local s = e:LookupSequence(name)
  if not s or s < 0 then e:Remove() return nil end
  e:ResetSequence(s)
  e:SetCycle(cycle)
  e:SetPlaybackRate(0)
  e:SetPoseParameter("move_x", 1)
  return e
end

local function read(e, at)
  local r = {}
  for _, b in ipairs(BONES) do
    local i = e:LookupBone("ValveBiped.Bip01_" .. b)
    local m = i and e:GetBoneMatrix(i)
    if m then r[b] = { m:GetTranslation() - at, m:GetAngles() } end
  end
  return r
end

local function dump(e, at, path, name, cycle)
  local line = {}
  for i = 0, e:GetBoneCount() - 1 do
    local m = e:GetBoneMatrix(i)
    local t = {}
    if m then
      m:SetTranslation(m:GetTranslation() - at)
      for _, row in ipairs(m:ToTable()) do for c = 1, 4 do t[#t + 1] = string.format("%.4f", row[c]) end end
      line[#line + 1] = e:GetBoneName(i) .. "=" .. table.concat(t, ",", 1, 12)
    end
  end
  out("POSE " .. path .. " " .. name .. " " .. cycle .. " " .. table.concat(line, ";"))
end

-- The spawn menu is the client's, so its script is run here against a stand-in that prints what it was asked for.
local function checkSpawnList(path)
  local f = CompileString(file.Read(path, "LUA") or "error('no file')", path, false)
  if not isfunction(f) then out("spawnlist " .. path .. " DOES NOT COMPILE: " .. tostring(f)) return end
  setfenv(f, {
    hook = { Add = function(event, id, run) out("spawnlist " .. path .. " on " .. event .. " as " .. id) run() end },
    spawnmenu = { AddPropCategory = function(id, name, items, icon)
      for _, item in ipairs(items) do out("  \"" .. name .. "\" " .. item.type .. " " .. item.model .. " valid=" .. tostring(util.IsValidModel(item.model))) end
    end },
  })
  local ok, err = pcall(f)
  if not ok then out("  FAILED " .. tostring(err)) end
end

local waiting = {}

local function checkPlayer(path, like)
  out("player " .. path .. " exists=" .. tostring(file.Exists(path, "GAME")) .. " valid=" .. tostring(util.IsValidModel(path)) .. " ragdoll=" .. tostring(util.IsValidRagdoll(path)))
  local at = place()
  local a, b = dummy(path, at), dummy(like, at)
  if not IsValid(a) or not IsValid(b) then out("  could not create prop_dynamic") return end
  local mins, maxs = a:GetModelBounds()
  out("  bounds " .. vec(mins) .. " | " .. vec(maxs) .. " bones " .. a:GetBoneCount() .. " sequences " .. a:GetSequenceCount() .. " (" .. like .. " " .. b:GetSequenceCount() .. ") hitboxes " .. tostring(a:GetHitBoxCount(0)))
  out("  materials " .. table.concat(a:GetMaterials() or {}, ","))
  local names = {}
  for i = 1, #(a:GetAttachments() or {}) do names[i] = a:GetAttachments()[i].name end
  out("  attachments " .. table.concat(names, ","))
  for _, s in ipairs({ "reference", unpack(SEQUENCES) }) do
    for _, cycle in ipairs({ 0.05, 0.4 }) do
      local x, y = stand(path, at, s, cycle), stand(like, at, s == "reference" and "ragdoll" or s, cycle)
      if x and y then waiting[#waiting + 1] = { path, s, cycle, x, y, at } else out("  " .. s .. ": found " .. tostring(x ~= nil) .. " " .. tostring(y ~= nil)) end
    end
  end
  a:Remove() b:Remove()
  local r = ents.Create("prop_ragdoll")
  r:SetModel(path)
  r:SetPos(at + Vector(0, 0, 30))
  r:Spawn()
  r:Activate()
  if not IsValid(r) then out("  RAGDOLL removed on spawn") return end
  local parts = {}
  for i = 0, r:GetPhysicsObjectCount() - 1 do
    local p = r:GetPhysicsObjectNum(i)
    parts[#parts + 1] = string.gsub(r:GetBoneName(r:TranslatePhysBoneToBone(i)) or "?", "ValveBiped.Bip01_", "") .. " " .. string.format("%.1f", p:GetMass()) .. "kg z" .. string.format("%.1f", p:GetPos().z - at.z)
    p:Wake()
  end
  out("  ragdoll parts " .. #parts .. ": " .. table.concat(parts, ", "))
  falling[#falling + 1] = { path, r, at }
end

local function run()
  local list = file.Read("lua/engine_check_models.lua", "GAME") or ""
  for line in string.gmatch(list, "[^\r\n]+") do
    local w = string.Explode(" ", string.Trim(line))
    if w[1] == "hands" then
      local e = dummy(w[2], place())
      out("hands " .. w[2] .. " valid=" .. tostring(util.IsValidModel(w[2])) .. " bones " .. e:GetBoneCount() .. " sequences " .. e:GetSequenceCount() .. " materials " .. table.concat(e:GetMaterials() or {}, ","))
      out("  in the game's list: " .. tostring((player_manager.TranslatePlayerHands(table.concat(w, " ", 3)) or {}).model) .. ", " .. tostring(player_manager.TranslatePlayerModel(table.concat(w, " ", 3))))
      e:Remove()
    elseif w[1] == "spawnlist" then
      checkSpawnList(w[2])
    elseif w[1] == "prop" or w[1] == "player" then
      local ok, err = pcall(w[1] == "prop" and checkProp or checkPlayer, w[2], w[3])
      if not ok then out("  ERROR " .. tostring(err)) end
    end
  end
  timer.Simple(1, function()
    for _, w in ipairs(waiting) do
      local x, y, at = read(w[4], w[6]), read(w[5], w[6]), w[6]
      local worst, which, low = 0, "", 1e9
      for name, m in pairs(x) do
        low = math.min(low, m[1].z)
        local o = y[name]
        if o then
          local d = math.deg(math.acos(math.Clamp((m[2]:Forward():Dot(o[2]:Forward()) + m[2]:Right():Dot(o[2]:Right()) + m[2]:Up():Dot(o[2]:Up()) - 1) / 2, -1, 1)))
          if d > worst then worst, which = d, name end
        end
      end
      local function p(t, n) return t[n] and vec(t[n][1]) or "-" end
      out(string.format("anim %s %s@%.2f worst turn %.2f deg at %s, lowest %.2f | pelvis %s (%s) head %s (%s) r_hand %s (%s) l_foot %s (%s)", string.GetFileFromFilename(w[1]), w[2], w[3], worst, which, low,
        p(x, "Pelvis"), p(y, "Pelvis"), p(x, "Head1"), p(y, "Head1"), p(x, "R_Hand"), p(y, "R_Hand"), p(x, "L_Foot"), p(y, "L_Foot")))
      if w[3] > 0.2 then dump(w[4], at, w[1], w[2], w[3]) end
      w[4]:Remove() w[5]:Remove()
    end
  end)
  timer.Simple(8, function()
    for _, p in ipairs(falling) do
      local e = p[2]
      if IsValid(e) then
        local under = 1e9
        for i = 0, e:GetPhysicsObjectCount() - 1 do
          local o = e:GetPhysicsObjectNum(i)
          for _, hull in ipairs(o:GetMeshConvexes() or {}) do for _, v in ipairs(hull) do under = math.min(under, o:LocalToWorld(v.pos).z - p[3].z) end end
        end
        local lo, hi, fast = Vector(1e9, 1e9, 1e9), Vector(-1e9, -1e9, -1e9), 0
        for i = 0, e:GetPhysicsObjectCount() - 1 do
          local o = e:GetPhysicsObjectNum(i)
          local a, b = o:GetAABB()
          for c = 0, 7 do
            local v = o:LocalToWorld(Vector(bit.band(c, 1) == 0 and a.x or b.x, bit.band(c, 2) == 0 and a.y or b.y, bit.band(c, 4) == 0 and a.z or b.z)) - p[3]
            lo = Vector(math.min(lo.x, v.x), math.min(lo.y, v.y), math.min(lo.z, v.z)) hi = Vector(math.max(hi.x, v.x), math.max(hi.y, v.y), math.max(hi.z, v.z))
          end
          fast = math.max(fast, o:GetVelocity():Length())
        end
        out("after 8s " .. p[1] .. " lowest point " .. string.format("%.2f", under) .. " spans " .. vec(lo) .. " | " .. vec(hi) .. " above the ground, turned " .. ang(e:GetAngles()) .. ", speed " .. string.format("%.2f", fast) .. ", asleep " .. tostring(e:GetPhysicsObject():IsAsleep()))
      else
        out("after 8s " .. p[1] .. " IS GONE")
      end
    end
    ENGINE_CHECK_LEFT("models")
  end)
end

-- The server closes once the models and the nextbots (nextbot_check.lua) are both read.
local left = { models = true, nextbots = true }
function ENGINE_CHECK_OUT(s) out(s) end
function ENGINE_CHECK_LEFT(part)
  left[part] = nil
  if next(left) then return end
  out("done")
  timer.Simple(0.5, function() engine.CloseServer() end)
end

hook.Add("InitPostEntity", "engine_check", function()
  out("version " .. tostring(VERSION) .. " map " .. game.GetMap())
  timer.Simple(1, function()
    local ok, err = pcall(run)
    if not ok then out("ERROR " .. tostring(err)) engine.CloseServer() end
  end)
end)
