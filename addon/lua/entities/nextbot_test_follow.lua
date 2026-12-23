-- Test Follow: a nextbot for Garry's Mod, made with Almighty (almighty.you/nextbot-maker).
-- Everything it does is set here. Change a value, save this file, and spawn it again.
local BOT = {
	name = "Test Follow",
	picture = "nextbots/test_follow/face",
	body = "models/nextbots/test_follow.mdl", bodyHeight = 150, -- unseen, as large as the picture: what bullets hit
	frames = 1, fps = 10, -- for a moving picture
	width = 150, height = 150, -- a player is 72 tall
	speed = 200, -- a player walks at 200 and sprints at 400
	catch = "follow", -- what it does to whoever it reaches: "kill", "hurt" or "follow"
	damage = 25, -- health taken at each hit, for "hurt"
	health = 0, -- 0: nothing can kill it
	breaks = false, -- breaks doors, windows and props in its way
	jumpscare = false, -- its picture fills the screen of whoever it catches
	range = 0, -- how far it notices players; 0: the whole map
	chaseSound = "nextbots/test_follow/chase.wav", chaseHeard = 2000, -- how far away the chase is heard
	caughtSound = "nextbots/test_follow/caught.wav",
}
local CLASS = "nextbot_test_follow"

AddCSLuaFile()

ENT.Base = "base_nextbot"
ENT.PrintName = BOT.name
ENT.Category = "Nextbots"
ENT.Spawnable = false
ENT.RenderGroup = BOT.model and RENDERGROUP_OPAQUE or RENDERGROUP_TRANSLUCENT

list.Set("NPC", CLASS, { Name = BOT.name, Class = CLASS, Category = "Nextbots" })

local STEP, UP = 20, Vector(0, 0, 1)
-- True on a map whose mesh was only just generated too.
local function meshed() return navmesh.GetNavAreaCount() > 0 end
local HALF = 13 -- narrow enough for every doorway, whatever the picture's size
local TALL = math.Clamp(BOT.height, 24, 68)

function ENT:SetupDataTables()
	self:NetworkVar("Bool", 0, "Hunting")
end

if CLIENT then
	language.Add(CLASS, BOT.name)

	function ENT:Initialize()
		local w = BOT.width / 2
		self:SetRenderBounds(Vector(-w, -w, 0), Vector(w, w, BOT.height))
	end

	function ENT:Think()
		if BOT.chaseSound == "" then return end
		local volume = self:GetHunting() and math.Clamp(1.1 - EyePos():Distance(self:GetPos()) / BOT.chaseHeard, 0, 1) or 0
		if volume > 0 then
			if not self.song then
				self.song = CreateSound(self, BOT.chaseSound)
				self.song:SetSoundLevel(0)
			end
			if self.song:IsPlaying() then self.song:ChangeVolume(volume, 0.1) else self.song:PlayEx(volume, 100) end
		elseif self.song and self.song:IsPlaying() then
			self.song:Stop()
		end
	end

	function ENT:OnRemove()
		if self.song then self.song:Stop() end
	end

	if BOT.model then
		function ENT:Draw() self:DrawModel() end
		return
	end

	local face = Material(BOT.picture)
	killicon.Add(CLASS, BOT.picture .. "_icon", color_white)

	local function frame()
		if BOT.frames > 1 then face:SetInt("$frame", math.floor(CurTime() * BOT.fps) % BOT.frames) end
	end

	-- The picture stands upright and turns to whoever looks at it.
	function ENT:Draw() end
	function ENT:DrawTranslucent()
		local at = self:GetPos() + UP * (BOT.height / 2)
		local to = EyePos() - at
		to.z = 0
		if to:LengthSqr() < 1 then to = -EyeAngles():Forward() end
		to:Normalize()
		frame()
		render.SetMaterial(face)
		render.DrawQuadEasy(at, to, BOT.width, BOT.height, color_white, 180)
	end

	net.Receive(CLASS, function()
		local from = CurTime()
		hook.Add("HUDPaint", CLASS, function()
			local t = CurTime() - from
			if t > 1.3 then hook.Remove("HUDPaint", CLASS) return end
			local h = ScrH() * (0.5 + math.min(t * 4, 0.6) + t * 0.1)
			local w = h * BOT.width / BOT.height
			frame()
			surface.SetDrawColor(255, 255, 255, 255)
			surface.SetMaterial(face)
			surface.DrawTexturedRect((ScrW() - w) / 2 + math.random(-14, 14), (ScrH() - h) / 2 + math.random(-14, 14), w, h)
		end)
	end)
	return
end

util.AddNetworkString(CLASS)
-- Friends who join get the picture and the sounds from your game.
if BOT.picture then
	resource.AddFile("materials/" .. BOT.picture .. ".vmt")
	resource.AddFile("materials/" .. BOT.picture .. "_icon.vmt")
	resource.AddSingleFile("materials/entities/" .. CLASS .. ".png")
	resource.AddFile(BOT.body)
end
for _, s in ipairs({ BOT.chaseSound, BOT.caughtSound }) do
	if s ~= "" then resource.AddSingleFile("sound/" .. s) end
end

function ENT:Initialize()
	self:SetModel(BOT.model or BOT.body)
	local scale = BOT.model and 1 or BOT.height / BOT.bodyHeight
	if not BOT.model then
		self:SetModelScale(scale)
		self:DrawShadow(false)
	end
	self:SetHealth(BOT.health > 0 and BOT.health or 1e6)
	self:SetMaxHealth(self:Health())
	-- The game multiplies these by the model's scale; its way through a door stays the same at any size.
	self:SetCollisionBounds(Vector(-HALF, -HALF, 0) / scale, Vector(HALF, HALF, TALL) / scale)
	-- A shot counts anywhere on it, also where it is wider or taller than what it walks with.
	local around = BOT.width * 0.75
	self:SetSurroundingBounds(Vector(-around, -around, -8), Vector(around, around, BOT.height + 8))
	self.loco:SetStepHeight(STEP)
	self.loco:SetJumpHeight(80)
	self.loco:SetDeathDropHeight(1e5)
	self.loco:SetAcceleration(math.max(BOT.speed * 3, 600))
	self.loco:SetDeceleration(math.max(BOT.speed * 3, 600))
	self.loco:SetMaxYawRate(720)
	self.nextCatch, self.nextClear, self.nextLook, self.nextNoise = 0, 0, 0, 0
	self.stuck, self.side, self.sideTill, self.feeling = 0, 1, 0, 0
end

-- Heard and seen from anywhere, not only from the next room.
function ENT:UpdateTransmitState() return TRANSMIT_ALWAYS end

local function huntable(ply)
	return IsValid(ply) and ply:Alive() and not ply:IsFlagSet(FL_NOTARGET) and ply:GetObserverMode() == OBS_MODE_NONE
end

function ENT:NearestPlayer()
	if cvars.Bool("ai_disabled", false) or cvars.Bool("ai_ignoreplayers", false) then return end
	local best, least = nil, BOT.range > 0 and BOT.range * BOT.range or math.huge
	for _, ply in ipairs(player.GetAll()) do
		local d = huntable(ply) and ply:GetPos():DistToSqr(self:GetPos())
		if d and d < least then best, least = ply, d end
	end
	return best
end

local function flat(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) end

local function clear(a, b, filter)
	return not util.TraceLine({ start = a, endpos = b, mask = MASK_SOLID_BRUSHONLY, filter = filter }).Hit
end

-- Reaching someone

function ENT:Reaches(ply)
	local me, at = self:GetPos(), ply:GetPos()
	return flat(me, at) < math.max(50, BOT.width * 0.3 + 20) and at.z < me.z + BOT.height + 10 and at.z + 72 > me.z - 10 and clear(self:WorldSpaceCenter(), ply:WorldSpaceCenter())
end

function ENT:Catch(ply)
	local kill = BOT.catch == "kill"
	self.nextCatch = CurTime() + (kill and 0.4 or 0.8)
	if ply:InVehicle() then ply:ExitVehicle() end
	local away = ply:WorldSpaceCenter() - self:WorldSpaceCenter()
	away:Normalize()
	local hit = DamageInfo()
	hit:SetAttacker(self)
	hit:SetInflictor(self)
	hit:SetDamageType(DMG_CLUB)
	hit:SetDamage(kill and 1e5 or BOT.damage)
	hit:SetDamagePosition(ply:WorldSpaceCenter())
	hit:SetDamageForce((away + UP * 0.5) * 12000)
	ply:TakeDamageInfo(hit)
	if CurTime() < self.nextNoise then return end
	self.nextNoise = CurTime() + 1.5
	if BOT.caughtSound ~= "" then self:EmitSound(BOT.caughtSound, 95) end
	if BOT.jumpscare then net.Start(CLASS) net.Send(ply) end
end

-- One tick of its mind: every loop below comes through here.
function ENT:Tick()
	if BOT.catch ~= "follow" and CurTime() >= self.nextCatch and not cvars.Bool("ai_disabled", false) then
		for _, ply in ipairs(player.GetAll()) do
			if huntable(ply) and self:Reaches(ply) then self:Catch(ply) break end
		end
	end
	coroutine.yield()
end

function ENT:Rest(seconds)
	local till = CurTime() + seconds
	while CurTime() < till and not self:NearestPlayer() do self:Tick() end
end

-- What stands in its way

local function kick(door, push)
	if door.nextbotKicked then return end
	door.nextbotKicked = true
	door:Fire("Unlock")
	door:Fire("Open")
	door:SetNoDraw(true)
	door:SetNotSolid(true)
	local slab = ents.Create("prop_physics")
	if IsValid(slab) then
		slab:SetModel(door:GetModel())
		slab:SetSkin(door:GetSkin() or 0)
		slab:SetPos(door:GetPos())
		slab:SetAngles(door:GetAngles())
		slab:SetCollisionGroup(COLLISION_GROUP_DEBRIS)
		slab:Spawn()
		local body = slab:GetPhysicsObject()
		if IsValid(body) then body:SetVelocity(push) end
	end
	-- The door is back in its frame after a while, so the map stays playable.
	timer.Simple(20, function()
		if IsValid(slab) then slab:Remove() end
		if IsValid(door) then
			door:SetNoDraw(false)
			door:SetNotSolid(false)
			door.nextbotKicked = nil
		end
	end)
end

function ENT:ClearTheWay()
	if CurTime() < self.nextClear then return end
	self.nextClear = CurTime() + 0.25
	local ahead = self:GetForward()
	local push = ahead * 350 + UP * 120
	for _, e in ipairs(ents.FindInSphere(self:GetPos() + UP * 36 + ahead * 36, 52)) do
		local class = e:GetClass()
		if class == "prop_door_rotating" and BOT.breaks then
			self:EmitSound("Wood_Panel.Break")
			kick(e, push)
		elseif class == "prop_door_rotating" or class == "func_door" or class == "func_door_rotating" then
			e:Fire("Unlock")
			e:Fire("Open", "", 0, self, self)
		elseif BOT.breaks and class == "func_breakable_surf" then
			e:Fire("Shatter", "0.5 0.5 64")
		elseif BOT.breaks and class == "func_breakable" then
			e:Fire("Break")
		elseif BOT.breaks and string.StartWith(class, "prop_physics") then
			local body = e:GetPhysicsObject()
			if e:Health() > 0 then
				e:TakeDamage(200, self, self)
			elseif IsValid(body) then
				constraint.RemoveAll(e)
				body:EnableMotion(true)
				body:Wake()
				body:SetVelocity(push)
			end
		end
	end
end

-- Moving

function ENT:HopTo(goal)
	if not self.loco:IsOnGround() then return end
	local to = goal - self:GetPos()
	local g = self.loco:GetGravity()
	local rise = math.Clamp(to.z, 0, 200) + 30
	local up = math.sqrt(2 * g * rise)
	local time = up / g + math.sqrt(2 * math.max(rise - to.z, 1) / g)
	to.z = 0
	local along = to / time
	local fast = along:Length()
	if fast > 900 then along = along * (900 / fast) end
	self.loco:Jump()
	self.loco:SetVelocity(along + UP * up)
end

local TURNS = { 30, 60, 90, 120, 150 }

-- Straight at them, feeling its way round walls: for maps without a navigation mesh, and for the last few steps.
function ENT:Toward(goal, target)
	local me = self:GetPos()
	local want = (goal - me):Angle().y
	local reach = math.Clamp(flat(goal, me), 30, 90)
	local low, high = Vector(-HALF, -HALF, 0), Vector(HALF, HALF, TALL - STEP)
	local filter = { self, target }
	local function free(yaw, lift)
		local from = me + UP * lift
		return not util.TraceHull({ start = from, endpos = from + Angle(0, yaw, 0):Forward() * reach, mins = low, maxs = high, mask = MASK_PLAYERSOLID, filter = filter }).Hit
	end
	local go = want
	if not free(want, STEP) then
		self:ClearTheWay()
		if free(want, 70) then
			self:HopTo(me + Angle(0, want, 0):Forward() * 80 + UP * 50)
		else
			-- One hand on the wall: it keeps to the side it chose, and tries the other when that led nowhere.
			local function turned(side)
				for _, turn in ipairs(TURNS) do if free(want + turn * side, STEP) then return turn end end
				return 180
			end
			local turn = turned(self.side)
			if CurTime() > self.sideTill then
				local other = turned(-self.side)
				if other < turn or (other == turn and self.sideTill > 0) then self.side, turn = -self.side, other end
				self.sideTill = CurTime() + 7
			end
			go = want + turn * self.side
		end
	elseif goal.z - me.z > 40 and flat(goal, me) < 130 then
		self:HopTo(goal)
	end
	local at = me + Angle(0, go, 0):Forward() * 100
	self.loco:FaceTowards(at)
	self.loco:Approach(at, 1)
end

-- What each stretch of the way costs; -1 where it cannot go.
function ENT:WayCost(area, from, ladder, _, length)
	if not IsValid(from) then return 0 end
	if IsValid(ladder) or not self.loco:IsAreaTraversable(area) then return -1 end
	local far = length > 0 and length or area:GetCenter():Distance(from:GetCenter())
	local rise = from:ComputeAdjacentConnectionHeightChange(area)
	if rise > 150 then return -1 end
	if rise > STEP then far = far * 3 elseif rise < -300 then far = far * 2 end
	return from:GetCostSoFar() + far
end

function ENT:OnMesh()
	return meshed() and IsValid(navmesh.GetNearestNavArea(self:GetPos(), false, 300, false, false))
end

function ENT:Unstick(target)
	if CurTime() < (self.nextStuck or 0) then return end
	self.nextStuck = CurTime() + 0.8
	local at = self:GetPos()
	local moved = self.wasAt and at:Distance(self.wasAt) or 1e3
	self.wasAt = at
	if moved > 24 or self:Reaches(target) then self.stuck = 0 return end
	self.stuck = self.stuck + 1
	-- Something the mesh knows nothing of (a prop, a closed gate): it feels its way round that until it is past it.
	if CurTime() > self.feeling then self.feelFrom = flat(at, target:GetPos()) end
	self.feeling = CurTime() + 8
	self.loco:ClearStuck()
	self:ClearTheWay()
	if self.stuck % 5 == 0 then
		local area = meshed() and navmesh.GetNearestNavArea(at, false, 2000, false, false)
		if IsValid(area) then self:SetPos(area:GetClosestPointOnArea(at) + UP * 4) return end
	end
	if self.stuck > 1 then
		local yaw = (target:GetPos() - at):Angle().y + math.Rand(-35, 35) * self.stuck
		self:HopTo(at + Angle(0, yaw, 0):Forward() * 110 + UP * 40)
	end
end

function ENT:HandleStuck() self.loco:ClearStuck() end

function ENT:Chase(target)
	self.loco:SetDesiredSpeed(BOT.speed)
	local way = Path("Follow")
	way:SetMinLookAheadDistance(200)
	way:SetGoalTolerance(20)
	local cost = function(...) return self:WayCost(...) end
	local nextWay, onMesh, whole = 0, false, false
	while huntable(target) do
		if CurTime() >= self.nextLook then
			self.nextLook = CurTime() + 0.5
			target = self:NearestPlayer()
			if not target then return end
			onMesh = self:OnMesh()
		end
		local me, goal = self:GetPos(), target:GetPos()
		local far = me:Distance(goal)
		if BOT.catch == "follow" and far < 110 and clear(self:WorldSpaceCenter(), target:WorldSpaceCenter()) then
			self.loco:FaceTowards(goal)
			self.stuck = 0
		elseif self.loco:IsOnGround() then
			if onMesh and CurTime() >= nextWay then
				whole = way:Compute(self, goal, cost)
				nextWay = CurTime() + math.Clamp(far / 2500, 0.1, 1.5)
			end
			-- Beside them, or where the way ends before it reaches them: straight on.
			local close = far < 160 and clear(self:WorldSpaceCenter(), target:WorldSpaceCenter())
			if CurTime() < self.feeling and flat(me, goal) < self.feelFrom - 80 then self.feeling = 0 end
			if onMesh and way:IsValid() and not close and CurTime() > self.feeling and (whole or way:GetCursorPosition() < way:GetLength() - 40) then
				way:Update(self)
				local step = way:GetCurrentGoal()
				if step and (step.type == 2 or step.type == 3) and flat(step.pos, me) < 100 then self:HopTo(step.pos) end
				if self.loco:GetVelocity():Length2D() < BOT.speed * 0.3 then self:ClearTheWay() end
			else
				self:Toward(goal, target)
			end
			self:Unstick(target)
		end
		self:Tick()
	end
end

function ENT:Stroll()
	local areas = self:OnMesh() and navmesh.Find(self:GetPos(), 1500, 60, 60) or {}
	local area = areas[math.random(math.max(#areas, 1))]
	if area and not cvars.Bool("ai_disabled", false) then
		self.loco:SetDesiredSpeed(math.min(BOT.speed, 110))
		local way = Path("Follow")
		way:Compute(self, area:GetRandomPoint(), function(...) return self:WayCost(...) end)
		local till = CurTime() + 8
		while way:IsValid() and CurTime() < till and not self:NearestPlayer() and not cvars.Bool("ai_disabled", false) do
			way:Update(self)
			self:Tick()
		end
	end
	self:Rest(math.Rand(0.5, 2))
end

local told
function ENT:RunBehaviour()
	if not meshed() and not told then
		told = true
		PrintMessage(HUD_PRINTTALK, BOT.name .. ": this map has no navigation mesh, so I walk straight at you. For one, type sv_cheats 1 and then nav_generate in the console.")
	end
	while true do
		local target = self:NearestPlayer()
		self:SetHunting(target ~= nil)
		if target then self:Chase(target) else self:Stroll() end
		self:Tick()
	end
end

-- How a 3D character moves

local MOVES = BOT.gait == "zombie" and { idle = ACT_HL2MP_IDLE_ZOMBIE, walk = ACT_HL2MP_WALK_ZOMBIE_01, run = ACT_HL2MP_RUN_ZOMBIE_FAST, jump = ACT_HL2MP_JUMP_ZOMBIE }
	or { idle = ACT_HL2MP_IDLE, walk = ACT_HL2MP_WALK, run = ACT_HL2MP_RUN, jump = ACT_HL2MP_JUMP_SLAM }

function ENT:BodyUpdate()
	if not BOT.model then return end
	local fast = self.loco:GetVelocity():Length2D()
	local move = not self.loco:IsOnGround() and MOVES.jump or fast > 160 and MOVES.run or fast > 10 and MOVES.walk or MOVES.idle
	if self:GetActivity() ~= move then self:StartActivity(move) end
	if move == MOVES.run or move == MOVES.walk then self:BodyMoveXY() else self:FrameAdvance() end
end

-- Being hurt

function ENT:OnInjured(hit)
	if BOT.health <= 0 then hit:SetDamage(0) end
end

function ENT:OnKilled(hit)
	hook.Run("OnNPCKilled", self, hit:GetAttacker(), hit:GetInflictor())
	if BOT.model then self:BecomeRagdoll(hit) return end
	local puff = EffectData()
	puff:SetOrigin(self:GetPos() + UP * (BOT.height / 2))
	util.Effect("cball_explode", puff)
	self:Remove()
end
