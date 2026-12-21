--!strict

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Pool = require(script.Parent.Pool)
local Settings = require(script.Parent.Settings)
local Surface = require(script.Parent.Surface)
local Types = require(script.Parent.Types)

type Debris = Types.Debris
type Piece = Types.Piece

export type StaticRock = {
	Piece: Piece,
	Start: number,
	Rise: number,
	Hold: number,
	Sink: number,
	Buried: CFrame,
	Target: CFrame,
	Sunk: CFrame,
	Bump: Vector3,
	Twist: number,
	Settled: boolean,
	Retired: boolean,
}

type Segment = {
	Start: number,
	Finish: number,
	Origin: Vector3,
	Velocity: Vector3,
}

type FlyingRock = {
	Piece: Piece,
	Start: number,
	Segments: { Segment },
	Gravity: Vector3,
	Rotation: CFrame,
	Axis: Vector3,
	Rate: number,
	Landed: number,
	Impact: CFrame?,
	Rest: CFrame?,
	Sunk: CFrame?,
	Hold: number,
	Sink: number,
	Settled: boolean,
}

local settleTime = 0.12
local fadeStart = 0.65

local staticRocks: { StaticRock } = {}
local flyingRocks: { FlyingRock } = {}
local pendingJobs: { thread } = {}
local movedParts: { BasePart } = {}
local movedFrames: { CFrame } = {}
local retiring = 0
local epoch = 0
local sliceStart = 0
local stepConnection: RBXScriptConnection? = nil

local function EaseOutCubic(alpha: number): number
	local inverse = 1 - alpha
	return 1 - inverse * inverse * inverse
end

local function StepStatic(rock: StaticRock, now: number): (CFrame?, boolean)
	local elapsed = now - rock.Start
	if elapsed < 0 then
		return nil, false
	end
	if elapsed < rock.Rise then
		local alpha = elapsed / rock.Rise
		local eased = EaseOutCubic(alpha)
		local frame = rock.Buried:Lerp(rock.Target, eased) * CFrame.Angles(0, rock.Twist * (1 - eased), 0)
		return frame + rock.Bump * math.sin(alpha * math.pi), false
	end
	elapsed -= rock.Rise
	if elapsed < rock.Hold then
		if rock.Settled then
			return nil, false
		end
		rock.Settled = true
		return rock.Target, false
	end
	elapsed -= rock.Hold
	if elapsed < rock.Sink then
		local alpha = elapsed / rock.Sink
		if alpha > fadeStart then
			Pool.Fade(rock.Piece, (alpha - fadeStart) / (1 - fadeStart))
		end
		return rock.Target:Lerp(rock.Sunk, alpha * alpha), false
	end
	return nil, true
end

local function Airborne(rock: FlyingRock, elapsed: number): CFrame
	local segments = rock.Segments
	local segment = segments[#segments]
	for index, candidate in segments do
		if elapsed < candidate.Finish then
			segment = candidate
			break
		end
	end
	local time = (if rock.Rest then math.min(elapsed, segment.Finish) else elapsed) - segment.Start
	local position = segment.Origin + segment.Velocity * time + rock.Gravity * (0.5 * time * time)
	return CFrame.new(position) * CFrame.fromAxisAngle(rock.Axis, rock.Rate * elapsed) * rock.Rotation
end

local function StepFlying(rock: FlyingRock, now: number): (CFrame?, boolean)
	local elapsed = now - rock.Start
	if elapsed < 0 then
		return nil, false
	end
	if elapsed < rock.Landed then
		return Airborne(rock, elapsed), false
	end
	local rest = rock.Rest
	local impact = rock.Impact
	local sunk = rock.Sunk
	local over = elapsed - rock.Landed
	if not rest or not impact or not sunk then
		local alpha = over / rock.Sink
		if alpha >= 1 then
			return nil, true
		end
		Pool.Fade(rock.Piece, alpha)
		return Airborne(rock, elapsed), false
	end
	if over < settleTime then
		return impact:Lerp(rest, EaseOutCubic(over / settleTime)), false
	end
	over -= settleTime
	if over < rock.Hold then
		if rock.Settled then
			return nil, false
		end
		rock.Settled = true
		return rest, false
	end
	over -= rock.Hold
	if over < rock.Sink then
		local alpha = over / rock.Sink
		if alpha > fadeStart then
			Pool.Fade(rock.Piece, (alpha - fadeStart) / (1 - fadeStart))
		end
		return rest:Lerp(sunk, alpha * alpha), false
	end
	return nil, true
end

local function Compact<T>(list: { T }, count: number)
	for index = #list, count + 1, -1 do
		list[index] = nil
	end
end

local function Resume(thread: thread)
	local success, message = coroutine.resume(thread)
	if not success then
		warn("Rock: efeito falhou: " .. tostring(message))
		return
	end
	if coroutine.status(thread) == "suspended" then
		table.insert(pendingJobs, thread)
	end
end

local function IsIdle(): boolean
	return #staticRocks == 0 and #flyingRocks == 0 and #pendingJobs == 0
end

local function Step()
	local now = os.clock()
	sliceStart = now

	if #pendingJobs > 0 then
		local jobs = pendingJobs
		pendingJobs = {}
		for index, thread in jobs do
			Resume(thread)
		end
	end

	table.clear(movedParts)
	table.clear(movedFrames)

	local kept = 0
	for index, rock in staticRocks do
		local frame, finished = StepStatic(rock, now)
		if finished then
			if rock.Retired then
				retiring -= 1
			end
			Pool.Release(rock.Piece)
		else
			kept += 1
			staticRocks[kept] = rock
			if frame then
				Pool.Collect(rock.Piece, frame, movedParts, movedFrames)
			end
		end
	end
	Compact(staticRocks, kept)

	kept = 0
	for index, rock in flyingRocks do
		local frame, finished = StepFlying(rock, now)
		if finished then
			Pool.Release(rock.Piece)
		else
			kept += 1
			flyingRocks[kept] = rock
			if frame then
				Pool.Collect(rock.Piece, frame, movedParts, movedFrames)
			end
		end
	end
	Compact(flyingRocks, kept)

	if #movedParts > 0 then
		Workspace:BulkMoveTo(movedParts, movedFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end

	if IsIdle() then
		local connection = stepConnection
		if connection then
			connection:Disconnect()
			stepConnection = nil
		end
		local scheduled = epoch
		task.delay(Settings.TrimDelay, function()
			if scheduled == epoch and stepConnection == nil then
				Pool.Trim()
			end
		end)
	end
end

local function EnsureRunning()
	if stepConnection then
		return
	end
	if RunService:IsClient() and RunService:IsRunning() then
		stepConnection = RunService.PreRender:Connect(Step)
	else
		stepConnection = RunService.Heartbeat:Connect(Step)
	end
end

local function Retire(now: number): boolean
	for index, rock in staticRocks do
		if not rock.Retired then
			local held = now - rock.Start - rock.Rise
			if held >= 0 and held < rock.Hold then
				rock.Retired = true
				rock.Hold = held
				rock.Sink = Settings.RetireSink
				retiring += 1
				return true
			end
		end
	end
	return false
end

local function Trace(origin: Vector3, velocity: Vector3, gravity: Vector3, limit: number): (number, Types.Surface?)
	local step = Settings.FlightStep
	local previous = origin
	local time = 0
	while time < limit do
		local nextTime = math.min(time + step, limit)
		local current = origin + velocity * nextTime + gravity * (0.5 * nextTime * nextTime)
		local hit = Surface.Cast(previous, current - previous)
		if hit then
			local travelled = (current - previous).Magnitude
			local fraction = if travelled > 0 then (hit.Position - previous).Magnitude / travelled else 0
			return time + (nextTime - time) * fraction, hit
		end
		previous = current
		time = nextTime
	end
	return limit, nil
end

local function RestingFrame(hit: Types.Surface, size: Vector3, random: Random): CFrame
	local up = hit.Normal
	local reference = if math.abs(up.Y) < 0.95 then Vector3.yAxis else Vector3.xAxis
	local forward = (reference - up * reference:Dot(up)).Unit
	local right = forward:Cross(up)
	local base = CFrame.fromMatrix(hit.Position + up * (size.Y * 0.32), right, up)
	return base * CFrame.Angles(random:NextNumber(-0.25, 0.25), random:NextNumber(0, math.pi * 2), random:NextNumber(-0.25, 0.25))
end

local Motion = {}

function Motion.Spawn(job: () -> ())
	sliceStart = os.clock()
	Resume(coroutine.create(job))
	if #pendingJobs > 0 then
		EnsureRunning()
	end
end

function Motion.Pace()
	if os.clock() - sliceStart < Settings.FrameBudget then
		return
	end
	if coroutine.isyieldable() then
		coroutine.yield()
	end
end

function Motion.Rise(rock: StaticRock)
	local now = os.clock()
	while #staticRocks - retiring >= Settings.MaxRocks do
		if not Retire(now) then
			local oldest = table.remove(staticRocks, 1)
			if not oldest then
				break
			end
			if oldest.Retired then
				retiring -= 1
			end
			Pool.Release(oldest.Piece)
		end
	end
	rock.Start = math.max(rock.Start, now)
	table.insert(staticRocks, rock)
	EnsureRunning()
end

function Motion.Launch(piece: Piece, origin: Vector3, velocity: Vector3, delay: number, debris: Debris, random: Random)
	if #flyingRocks >= Settings.MaxDebris then
		Pool.Release(piece)
		return
	end

	local gravity = Vector3.new(0, -debris.Gravity, 0)
	local segments: { Segment } = {}
	local clock = 0
	local position = origin
	local speed = velocity
	local rest: CFrame? = nil
	local impact: CFrame? = nil
	local sunk: CFrame? = nil
	local axis = random:NextUnitVector()
	local rate = random:NextNumber(6, 16) * (if random:NextNumber() < 0.5 then -1 else 1)
	local rotation = CFrame.fromAxisAngle(random:NextUnitVector(), random:NextNumber(0, math.pi * 2))

	for bounce = 1, 2 do
		local flight, hit = Trace(position, speed, gravity, Settings.MaxFlight)
		table.insert(segments, {
			Start = clock,
			Finish = clock + flight,
			Origin = position,
			Velocity = speed,
		})
		clock += flight
		if not hit then
			break
		end
		local normal = hit.Normal
		local arriving = speed + gravity * flight
		local reflected = arriving - normal * (2 * arriving:Dot(normal))
		local tangent = reflected - normal * reflected:Dot(normal)
		speed = normal * reflected:Dot(normal) * debris.Bounce + tangent * (debris.Bounce + 0.15)
		position = hit.Position + normal * 0.05
		if bounce == 2 or speed.Magnitude < 6 then
			local airborneRotation = CFrame.fromAxisAngle(axis, rate * clock) * rotation
			impact = CFrame.new(hit.Position + normal * (piece.Size.Y * 0.4)) * airborneRotation
			local restFrame = RestingFrame(hit, piece.Size, random)
			rest = restFrame
			sunk = restFrame - normal * (piece.Size.Magnitude * 0.9)
			break
		end
	end

	table.insert(flyingRocks, {
		Piece = piece,
		Start = os.clock() + delay,
		Segments = segments,
		Gravity = gravity,
		Rotation = rotation,
		Axis = axis,
		Rate = rate,
		Landed = clock,
		Impact = impact,
		Rest = rest,
		Sunk = sunk,
		Hold = debris.Lifetime,
		Sink = 0.5,
		Settled = false,
	})
	EnsureRunning()
end

function Motion.Clear()
	epoch += 1
	for index, thread in pendingJobs do
		pcall(coroutine.close, thread)
	end
	table.clear(pendingJobs)
	for index, rock in staticRocks do
		Pool.Release(rock.Piece)
	end
	for index, rock in flyingRocks do
		Pool.Release(rock.Piece)
	end
	table.clear(staticRocks)
	table.clear(flyingRocks)
	retiring = 0
	local connection = stepConnection
	if connection then
		connection:Disconnect()
		stepConnection = nil
	end
end

function Motion.Counts(): (number, number)
	return #staticRocks, #flyingRocks
end

return Motion
