-- Spawns each nextbot of engine_check_models.lua ("nextbot <class>") the way the spawn menu does and watches it hunt a
-- player, on this map as it is (no navigation mesh), round a wall, through a door, on a mesh and up a ledge. The drawing half of its
-- script, which only a player's own game runs, is run against stand-ins that count what it asks for.
local function out(s) ENGINE_CHECK_OUT(s) end
local routine
local function wait(seconds) local till = CurTime() + seconds while CurTime() < till do coroutine.yield() end end
local function n(x) return string.format("%.0f", x) end

-- A flat field of the map, away from its buildings: every place below is measured from here.
local FIELD = Vector(4000, 4000, 0)
local floor
local function ground(x, y)
  return util.TraceLine({ start = Vector(FIELD.x + x, FIELD.y + y, floor + 300), endpos = Vector(FIELD.x + x, FIELD.y + y, floor - 300), mask = MASK_SOLID_BRUSHONLY }).HitPos
end

local people = {}
local function person(i, at)
  if not IsValid(people[i]) then people[i] = player.CreateNextBot("Visitor " .. i) end
  local p = people[i]
  if not IsValid(p) then return end
  if not p:Alive() then p:Spawn() end
  p:SetPos(at + Vector(0, 0, 2)) p:SetHealth(100) p:SetVelocity(-p:GetVelocity()) p:RemoveFlags(FL_NOTARGET)
  return p
end

local killed
hook.Add("OnNPCKilled", "nextbot_check", function(npc, attacker) killed = npc:GetClass() .. " by " .. tostring(IsValid(attacker) and attacker:GetClass()) end)

local function call(class, by, at)
  local before = {}
  for _, e in ipairs(ents.FindByClass(class)) do before[e] = true end
  Spawn_NPC(by, class)
  for _, e in ipairs(ents.FindByClass(class)) do if not before[e] then e:SetPos(at + Vector(0, 0, 4)) return e end end
  out("  " .. class .. " DID NOT SPAWN from the menu")
end

-- How the hunt went: how far it was every second, when it arrived, what happened to the person.
local function hunt(label, bot, who, seconds, near)
  local from, began, path, seen = CurTime(), who:Health(), {}, {}
  local last, fastest, arrived = 0, 0, nil
  while IsValid(bot) and CurTime() - from < seconds do
    local d = bot:GetPos():Distance(who:GetPos())
    fastest = math.max(fastest, bot.loco:GetVelocity():Length2D())
    if bot:GetSequence() then seen[tostring(bot:GetSequenceName(bot:GetSequence()))] = true end
    if CurTime() - last > 1 then last = CurTime() path[#path + 1] = n(d) .. "@" .. n(bot:GetPos().z - floor) end
    if d < near or not who:Alive() then arrived = CurTime() - from break end
    coroutine.yield()
  end
  if not arrived and IsValid(bot) then
    local a = bot:GetPos() + Vector(0, 0, 22)
    local t = util.TraceHull({ start = a, endpos = a + (who:GetPos() - bot:GetPos()):GetNormalized() * 90, mins = Vector(-13, -13, 0), maxs = Vector(13, 13, 45), mask = MASK_PLAYERSOLID, filter = { bot, who } })
    label = label .. " (before it: " .. (t.Hit and tostring(t.Entity) .. " at " .. n(t.Fraction * 90) .. (t.StartSolid and " inside" or "") or "nothing") .. ", at " .. tostring(bot:GetPos() - Vector(FIELD.x, FIELD.y, floor)) .. ", person at " .. tostring(who:GetPos() - Vector(FIELD.x, FIELD.y, floor)) .. ")"
  end
  wait(0.3)
  out(string.format("  %s: %s, top speed %s, away and up %s, health %s to %s, alive %s, hunting %s, sequences %s", label, arrived and string.format("REACHED in %.1fs", arrived) or "NOT REACHED", n(fastest), table.concat(path, " "),
    n(began), n(who:Health()), tostring(who:Alive()), tostring(IsValid(bot) and bot:GetHunting()), table.concat(table.GetKeys(seen), ",")))
  return arrived
end

local function wall(at, yaw, model)
  local e = ents.Create("prop_physics")
  e:SetModel(model or "models/hunter/plates/plate4x8.mdl")
  e:SetAngles(Angle(90, yaw, 0))
  e:SetPos(at)
  e:Spawn()
  local lo = e:WorldSpaceAABB()
  e:SetPos(at + Vector(0, 0, floor - lo.z))
  if IsValid(e:GetPhysicsObject()) then e:GetPhysicsObject():EnableMotion(false) end
  return e
end

local function drawing(class)
  local path = "entities/" .. class .. ".lua"
  local f = CompileString(file.Read(path, "LUA") or "error('no file')", path, false)
  if not isfunction(f) then out("  DOES NOT COMPILE: " .. tostring(f)) return end
  local did, hooks, receive = {}, {}, nil
  local function count(name) return function() did[name] = (did[name] or 0) + 1 end end
  local ENT, song = {}, nil
  local env = setmetatable({
    CLIENT = true, SERVER = false, ENT = ENT, AddCSLuaFile = function() end,
    language = { Add = count("language") }, killicon = { Add = count("killicon") }, Material = function(p) did.material = p return { SetInt = count("frame") } end,
    render = { SetMaterial = count("SetMaterial"), DrawQuadEasy = function(at, to, w, h) did.quad = n(w) .. "x" .. n(h) .. " facing " .. tostring(to) end },
    surface = { SetDrawColor = count("SetDrawColor"), SetMaterial = count("surface.SetMaterial"), DrawTexturedRect = count("DrawTexturedRect") },
    EyePos = function() return Vector(100, 50, 60) end, EyeAngles = function() return Angle(0, 0, 0) end, ScrW = function() return 1920 end, ScrH = function() return 1080 end,
    net = { Receive = function(_, r) receive = r end }, hook = { Add = function(e, id, r) hooks[e] = r end, Remove = function(e) hooks[e] = nil end },
    CreateSound = function(_, s)
      did.sound = s
      song = { on = false, SetSoundLevel = function() end, IsPlaying = function(x) return x.on end, PlayEx = function(x, v) x.on = true did.volume = string.format("%.2f", v) end, ChangeVolume = count("ChangeVolume"), Stop = function(x) x.on = false did.stopped = true end }
      return song
    end,
  }, { __index = _G })
  setfenv(f, env)
  local ok, err = pcall(function()
    f()
    local it = setmetatable({ GetPos = function() return Vector(0, 0, 0) end, GetHunting = function() return true end, SetRenderBounds = count("bounds"), DrawModel = count("DrawModel") }, { __index = ENT })
    it:Initialize() it:Think() it:Think() it:Draw()
    if it.DrawTranslucent then it:DrawTranslucent() end
    if receive then receive() if hooks.HUDPaint then hooks.HUDPaint() end end
    it:OnRemove()
  end)
  local said = {}
  for k, v in SortedPairs(did) do said[#said + 1] = k .. "=" .. tostring(v) end
  out("  drawing " .. (ok and "runs" or "FAILS " .. tostring(err)) .. ": " .. table.concat(said, ", "))
end

local function watch(class, again)
  local info = list.Get("NPC")[class]
  local stored = scripted_ents.GetStored(class)
  if again then out("nextbot " .. class .. " with " .. (navmesh.IsLoaded() and navmesh.GetNavAreaCount() .. " areas of mesh" or "NO MESH")) else out("nextbot " .. class .. " in the menu " .. tostring(info and info.Name) .. " under " .. tostring(info and info.Category) .. ", registered " .. tostring(stored ~= nil)) drawing(class) end
  if not info then return end
  local follow, hurt = string.find(class, "follow"), string.find(class, "hurt")
  local near = follow and 125 or 0
  local home = ground(0, 0)
  local who = person(1, home)
  if not who then out("  no player could join") return end
  wait(0.5)
  local bot = call(class, who, ground(1400, 300))
  if not bot then return end
  out("  hull " .. tostring(bot:OBBMins()) .. " | " .. tostring(bot:OBBMaxs()) .. " scale " .. n(bot:GetModelScale() * 100) .. "% health " .. n(bot:Health()) .. " mesh " .. tostring(navmesh.IsLoaded()))
  if hurt then who:SetHealth(100) end
  hunt("open ground", bot, who, 9, hurt and 60 or near)
  if hurt then wait(2) out("  after 2 s beside it health " .. n(who:Health())) end
  if not IsValid(bot) then out("  IT IS GONE") return end
  if not again then

  -- Shots from the front at five places on it and one past its side, then a hit of 150.
  local lo, hi = bot:GetModelBounds()
  local wide, tall, met = hi.y * bot:GetModelScale(), hi.z * bot:GetModelScale(), {}
  for _, at in ipairs({ { 0, 0.5 }, { 0.85, 0.5 }, { -0.85, 0.5 }, { 0, 0.92 }, { 0, 0.08 }, { 1.4, 0.5 } }) do
    local turn = Angle(0, bot:GetAngles().y, 0)
    local c = bot:GetPos() + turn:Right() * at[1] * wide + Vector(0, 0, at[2] * tall)
    local t = util.TraceLine({ start = c + turn:Forward() * 400, endpos = c - turn:Forward() * 400, mask = MASK_SHOT, filter = who })
    met[#met + 1] = tostring(t.Entity == bot)
  end
  killed = nil
  if class == "nextbot_test_hurt" then
    bot:TakeDamage(150, who, who) wait(0.3)
    out("  bullets meet it (middle, right, left, top, foot, past it) " .. table.concat(met, " ") .. "; 150 damage: gone " .. tostring(not IsValid(bot)) .. ", kill feed " .. tostring(killed))
    if IsValid(bot) then bot:Remove() end
    return
  end
  bot:TakeDamage(150, who, who) wait(0.2)
  out("  bullets meet it (middle, right, left, top, foot, past it) " .. table.concat(met, " ") .. "; 150 damage: still here " .. tostring(IsValid(bot)) .. ", kill feed " .. tostring(killed))

  RunConsoleCommand("ai_disabled", "1") wait(0.3)
  who = person(1, home) bot:SetPos(ground(700, 0)) wait(1.5)
  local a = bot:GetPos():Distance2D(ground(700, 0))
  RunConsoleCommand("ai_disabled", "0")
  out("  with ai_disabled it moved " .. n(a))
  end

  -- Round a wall 380 wide, with nothing but its own feeling about.
  local walls = { wall(ground(400, 0), 0) }
  if string.find(class, "kill") then walls[2] = wall(ground(400, 380), 0) end
  local lo, hi = walls[1]:WorldSpaceAABB()
  who = person(1, home) bot:SetPos(ground(800, 0)) wait(0.1)
  hunt("wall " .. n(hi.x - lo.x) .. "x" .. n(hi.y - lo.y) .. "x" .. n(hi.z - lo.z), bot, who, 10, near)
  for _, w in ipairs(walls) do if IsValid(w) then w:Remove() end end

  -- Through a closed door between two walls.
  local door = ents.Create("prop_door_rotating")
  door:SetModel("models/props_c17/door01_left.mdl")
  door:SetKeyValue("distance", "90") door:SetKeyValue("speed", "200") door:SetKeyValue("hardware", "1") door:SetKeyValue("returndelay", "-1")
  door:SetPos(ground(400, 24) + Vector(0, 0, 54)) door:Spawn() door:Activate()
  local d1, d2 = door:WorldSpaceAABB()
  local sides = { wall(ground(400, d1.y - 196), 0), wall(ground(400, d2.y + 196), 0) }
  for _, w in ipairs(sides) do w:SetKeyValue("spawnflags", "8") w.PhysgunDisabled = true w:SetMoveType(MOVETYPE_NONE) w:PhysicsDestroy() w:PhysicsInitStatic(SOLID_VPHYSICS) end
  who = person(1, home) bot:SetPos(ground(800, 0)) wait(0.1)
  hunt("door " .. n(d2.x - d1.x) .. "x" .. n(d2.y - d1.y) .. "x" .. n(d2.z - d1.z), bot, who, 10, near)
  out("  the door is " .. (IsValid(door) and (door:GetNoDraw() and "kicked in" or "turned " .. n(door:GetAngles().y)) or "gone"))
  if IsValid(door) then door:Remove() end
  for _, w in ipairs(sides) do if IsValid(w) then w:Remove() end end
  if IsValid(bot) then bot:Remove() end
end

-- A mesh of our own: a corridor that goes round a real wall, and a ledge at its end.
local function onMesh(class)
  navmesh.Reset()
  local z = floor
  local function area(x0, y0, x1, y1, up) return navmesh.CreateNavArea(FIELD + Vector(x0, y0, z + (up or 0)), FIELD + Vector(x1, y1, z + (up or 0))) end
  local parts = { area(0, 0, 200, 200), area(0, 200, 200, 1200), area(200, 1000, 800, 1200), area(600, 200, 800, 1000), area(600, 0, 800, 200) }
  for i = 1, #parts - 1 do parts[i]:ConnectTo(parts[i + 1]) parts[i + 1]:ConnectTo(parts[i]) end
  local walls = {}
  for i = 0, 2 do walls[#walls + 1] = wall(ground(400, -180 + i * 380), 0) end
  for _, w in ipairs(walls) do w:SetMoveType(MOVETYPE_NONE) w:PhysicsDestroy() w:PhysicsInitStatic(SOLID_VPHYSICS) end
  out("mesh of our own, " .. navmesh.GetNavAreaCount() .. " areas, loaded " .. tostring(navmesh.IsLoaded()))
  local who = person(1, ground(700, 60))
  local bot = call(class, who, ground(100, 60))
  if not bot then return end
  hunt("round the corridor (600 across, 2,600 along)", bot, who, 14, 0)
  if IsValid(bot) then bot:Remove() end
  for _, w in ipairs(walls) do w:Remove() end
  local step = ents.Create("prop_physics")
  step:SetModel("models/hunter/blocks/cube4x4x1.mdl") step:SetPos(ground(700, -300) + Vector(0, 0, 24)) step:Spawn() step:GetPhysicsObject():EnableMotion(false)
  step:SetMoveType(MOVETYPE_NONE) step:PhysicsDestroy() step:PhysicsInitStatic(SOLID_VPHYSICS)
  local lo, hi = step:WorldSpaceAABB()
  lo = lo - FIELD hi = hi - FIELD
  local top = area(lo.x + 5, lo.y + 5, hi.x - 5, hi.y - 5, hi.z - z)
  local join = area(600, hi.y, 800, 0)
  parts[5]:ConnectTo(join) join:ConnectTo(parts[5]) join:ConnectTo(top) top:ConnectTo(join)
  who = person(1, ground(700, -300) + Vector(0, 0, hi.z - z))
  bot = call(class, who, ground(700, 700))
  if not bot then return end
  hunt("up a ledge " .. n(hi.z - z) .. " high", bot, who, 10, 0)
  if IsValid(bot) then bot:Remove() end
end

hook.Add("InitPostEntity", "nextbot_check", function()
  timer.Simple(1.5, function()
    local classes = {}
    for line in string.gmatch(file.Read("lua/engine_check_models.lua", "GAME") or "", "[^\r\n]+") do
      local w = string.Explode(" ", string.Trim(line))
      if w[1] == "nextbot" then classes[#classes + 1] = w[2] end
    end
    if #classes == 0 then ENGINE_CHECK_LEFT("nextbots") return end
    floor = util.TraceLine({ start = FIELD, endpos = FIELD - Vector(0, 0, 20000), mask = MASK_SOLID_BRUSHONLY }).HitPos.z
    out("field at " .. n(floor) .. ", its corners " .. n(ground(-200, -500).z) .. " " .. n(ground(1500, 0).z) .. " " .. n(ground(1500, 1500).z) .. " " .. n(ground(0, 1500).z))
    routine = coroutine.create(function()
      for _, class in ipairs(classes) do watch(class) end
      navmesh.Reset()
      for i = 1, #classes, 2 do watch(classes[i], true) end
      onMesh("nextbot_test_kill")
    end)
    hook.Add("Think", "nextbot_check", function()
      local ok, err = coroutine.resume(routine)
      if not ok then out("ERROR " .. tostring(err)) end
      if not ok or coroutine.status(routine) == "dead" then hook.Remove("Think", "nextbot_check") ENGINE_CHECK_LEFT("nextbots") end
    end)
  end)
end)
