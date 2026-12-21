--!strict

local Library = require(script.Parent.Library)
local Motion = require(script.Parent.Motion)
local Pool = require(script.Parent.Pool)
local Settings = require(script.Parent.Settings)
local Surface = require(script.Parent.Surface)
local Types = require(script.Parent.Types)

type Config = Types.Config
type Resolved = Types.Resolved
type Defaults = Types.Defaults
type Debris = Types.Debris
type DebrisConfig = Types.DebrisConfig
type SurfaceHit = Types.Surface
type EffectName = Types.EffectName
type Piece = Types.Piece
type Layer = Types.Layer

type Context = {
	Config: Resolved,
	Random: Random,
	Start: number,
}

type RockSpec = {
	Surface: SurfaceHit,
	Outward: Vector3,
	Size: number,
	Tilt: number,
	Depth: number,
	Delay: number,
	Category: string,
	Hold: number?,
	Twist: number?,
}

type RingSpec = {
	Center: Vector3,
	Normal: Vector3,
	Radius: number,
	Layers: number,
	Count: number,
	MinSize: number,
	MaxSize: number,
	Tilt: number,
	Duration: number,
	Categories: { string },
}

type Appearance = {
	TopColor: Color3,
	TopMaterial: Enum.Material,
	TopVariant: string,
	BaseColor: Color3,
	BaseMaterial: Enum.Material,
	BaseVariant: string,
}

local tau = math.pi * 2
local seedSource = Random.new()
local neutralGround: SurfaceHit = {
	Position = Vector3.zero,
	Normal = Vector3.yAxis,
	Material = Enum.Material.Slate,
	MaterialVariant = "",
	Color = Color3.fromRGB(110, 110, 112),
}

local function Lerp(from: number, to: number, alpha: number): number
	return from + (to - from) * alpha
end

local function Choose(value: number?, fallback: number, minimum: number, maximum: number): number
	local chosen = if typeof(value) == "number" and value == value then value else fallback
	return math.clamp(chosen, minimum, maximum)
end

local function Scaled(count: number): number
	return math.max(0, math.floor(count * Settings.Density + 0.5))
end

local function MergeDebris(base: Debris?, override: (DebrisConfig | boolean)?): Debris?
	if override == false then
		return nil
	end
	if not base and override == nil then
		return nil
	end
	local source: DebrisConfig = if type(override) == "table" then override :: DebrisConfig else {}
	local fallback = base or Settings.DebrisFallback
	return {
		Count = Choose(source.Count, fallback.Count, 0, 120),
		MinSize = Choose(source.MinSize, fallback.MinSize, 0.1, 20),
		MaxSize = Choose(source.MaxSize, fallback.MaxSize, 0.1, 30),
		Speed = Choose(source.Speed, fallback.Speed, 0, 400),
		Lift = Choose(source.Lift, fallback.Lift, 0, 10),
		Gravity = Choose(source.Gravity, fallback.Gravity, 1, 1000),
		Bounce = Choose(source.Bounce, fallback.Bounce, 0, 1),
		Lifetime = Choose(source.Lifetime, fallback.Lifetime, 0, 60),
	}
end

local function Resolve(defaults: Defaults, config: Config): Resolved
	local minSize = Choose(config.MinSize, defaults.MinSize, 0.1, 50)
	return {
		Radius = Choose(config.Radius, defaults.Radius, 0, 300),
		InnerRadius = Choose(config.InnerRadius, defaults.InnerRadius, 0, 300),
		Count = math.floor(Choose(config.Count, defaults.Count, 0, 400)),
		Layers = math.floor(Choose(config.Layers, defaults.Layers, 1, 12)),
		MinSize = minSize,
		MaxSize = Choose(config.MaxSize, defaults.MaxSize, minSize, 80),
		Depth = Choose(config.Depth, defaults.Depth, 0, 0.9),
		Tilt = Choose(config.Tilt, defaults.Tilt, 0, 89),
		Spread = Choose(config.Spread, defaults.Spread, 0, 100),
		Length = Choose(config.Length, defaults.Length, 0, 500),
		Angle = Choose(config.Angle, defaults.Angle, 0, 80),
		Duration = Choose(config.Duration, defaults.Duration, 0, 30),
		Rise = Choose(config.Rise, defaults.Rise, 0.01, 10),
		Sink = Choose(config.Sink, defaults.Sink, 0.01, 10),
		Lifetime = Choose(config.Lifetime, defaults.Lifetime, 0, 120),
		Seed = math.floor(Choose(config.Seed, seedSource:NextInteger(1, 2147483646), -2147483647, 2147483647)),
		Color = config.Color,
		Material = config.Material,
		BaseColor = config.BaseColor,
		BaseMaterial = config.BaseMaterial,
		Debris = MergeDebris(defaults.Debris, config.Debris),
		Ignore = config.Ignore or {},
	}
end

local function NewContext(name: EffectName, config: Config?): Context
	local resolved = Resolve(Settings.Defaults[name], config or {})
	Library.Ensure()
	Surface.Refresh(resolved.Ignore)
	return {
		Config = resolved,
		Random = Random.new(resolved.Seed),
		Start = os.clock(),
	}
end

local function Run(name: EffectName, config: Config?, body: (Context) -> ())
	Motion.Spawn(function()
		body(NewContext(name, config))
	end)
end

local function Flatten(vector: Vector3, normal: Vector3): Vector3
	local flat = vector - normal * vector:Dot(normal)
	if flat.Magnitude > 0.001 then
		return flat.Unit
	end
	local reference = if math.abs(normal.Y) < 0.95 then Vector3.yAxis else Vector3.xAxis
	return (reference - normal * reference:Dot(normal)).Unit
end

local function Basis(normal: Vector3): (Vector3, Vector3)
	local forward = Flatten(Vector3.zAxis, normal)
	return normal:Cross(forward), forward
end

local function Appear(context: Context, surface: SurfaceHit): Appearance
	local config = context.Config
	local random = context.Random
	local topMaterial = config.Material or surface.Material
	if topMaterial == Enum.Material.Water or topMaterial == Enum.Material.Air then
		topMaterial = Enum.Material.Slate
	end
	local topColor = (config.Color or surface.Color):Lerp(Color3.new(0, 0, 0), random:NextNumber(0, 0.12))
	local topVariant = if config.Material then "" else surface.MaterialVariant
	local underlayer: Layer? = Settings.Underlayers[surface.Material]
	local baseMaterial = config.BaseMaterial or (if underlayer then underlayer.Material else topMaterial)
	local baseSource = config.BaseColor
		or (if underlayer then underlayer.Color else (config.Color or surface.Color):Lerp(Color3.new(0, 0, 0), 0.3))
	return {
		TopColor = topColor,
		TopMaterial = topMaterial,
		TopVariant = topVariant,
		BaseColor = baseSource:Lerp(Color3.new(0, 0, 0), random:NextNumber(0, 0.15)),
		BaseMaterial = baseMaterial,
		BaseVariant = if baseMaterial == topMaterial then topVariant else "",
	}
end

local function Dress(piece: Piece, appearance: Appearance)
	for index, part in piece.Parts do
		local isCap = piece.Template.Parts[index].Role == "Cap"
		local material = if isCap then appearance.TopMaterial else appearance.BaseMaterial
		local variant = if isCap then appearance.TopVariant else appearance.BaseVariant
		if part.Material ~= material then
			part.Material = material
		end
		if part.MaterialVariant ~= variant then
			part.MaterialVariant = variant
		end
		part.Color = if isCap then appearance.TopColor else appearance.BaseColor
	end
end

local function Measure(extents: Vector3, size: number, random: Random): Vector3
	local largest = math.max(extents.X, extents.Y, extents.Z, 0.001)
	local scale = math.max(size, 0.15) / largest
	return Vector3.new(
		extents.X * scale * random:NextNumber(0.85, 1.2),
		extents.Y * scale * random:NextNumber(0.8, 1.25),
		extents.Z * scale * random:NextNumber(0.85, 1.2)
	)
end

local function SpawnRock(context: Context, spec: RockSpec)
	Motion.Pace()
	local config = context.Config
	local random = context.Random
	local template = Library.Pick(spec.Category, random)
	local size = Measure(template.Extents, spec.Size, random)
	local surface = spec.Surface
	local up = surface.Normal
	local outward = Flatten(spec.Outward, up)
	local base = CFrame.fromMatrix(surface.Position, outward:Cross(up), up)
	local roll = random:NextNumber(-0.25, 0.25)
	local twistRange = spec.Twist or 0.35
	local twist = CFrame.Angles(0, random:NextNumber(-twistRange, twistRange), 0)
	local leaned = base * CFrame.Angles(spec.Tilt, 0, roll) * twist
	local target = leaned + leaned.UpVector * (size.Y * (0.5 - spec.Depth))
	local reach = size.Magnitude * 0.5 + 0.2
	local buried = (base * CFrame.Angles(spec.Tilt * 0.3, 0, roll * 0.5) * twist) - up * reach
	local sunk = target - up * (reach * 2.2)

	local piece = Pool.Acquire(template)
	Pool.Resize(piece, size)
	Dress(piece, Appear(context, surface))

	Motion.Rise({
		Piece = piece,
		Start = context.Start + spec.Delay,
		Rise = config.Rise * random:NextNumber(0.85, 1.2),
		Hold = spec.Hold or config.Lifetime * random:NextNumber(0.9, 1.1),
		Sink = config.Sink * random:NextNumber(0.85, 1.2),
		Buried = buried,
		Target = target,
		Sunk = sunk,
		Bump = up * (size.Y * 0.14),
		Twist = random:NextNumber(-0.45, 0.45),
		Settled = false,
		Retired = false,
	})
end

local function Fling(context: Context, position: Vector3, direction: Vector3, delay: number, surface: SurfaceHit)
	local debris = context.Config.Debris
	if not debris then
		return
	end
	Motion.Pace()
	local random = context.Random
	local template = Library.Pick(if random:NextNumber() < 0.65 then "Chip" else "Chunk", random)
	local piece = Pool.Acquire(template)
	Pool.Resize(piece, Measure(template.Extents, Lerp(debris.MinSize, debris.MaxSize, random:NextNumber() ^ 1.6), random))
	Dress(piece, Appear(context, surface))
	Motion.Launch(piece, position, direction * debris.Speed * random:NextNumber(0.55, 1.05), delay, debris, random)
end

local function Burst(context: Context, surface: SurfaceHit, center: Vector3, normal: Vector3, bias: Vector3?, radius: number)
	local debris = context.Config.Debris
	if not debris then
		return
	end
	local random = context.Random
	local right, forward = Basis(normal)
	for piece = 1, Scaled(debris.Count) do
		local angle = random:NextNumber(0, tau)
		local horizontal = right * math.cos(angle) + forward * math.sin(angle)
		local spread = horizontal * random:NextNumber(0.35, 1)
		if bias then
			spread = (spread * 0.5 + bias).Unit * random:NextNumber(0.6, 1)
		end
		local direction = spread + normal * debris.Lift * random:NextNumber(0.55, 1.15)
		local start = center + normal * 0.6 + horizontal * random:NextNumber(0, radius)
		Fling(context, start, direction, random:NextNumber(0, 0.05), surface)
	end
end

local function Ring(context: Context, spec: RingSpec)
	local config = context.Config
	local random = context.Random
	local right, forward = Basis(spec.Normal)
	local phaseA = random:NextNumber(0, tau)
	local phaseB = random:NextNumber(0, tau)
	local fractions = table.create(spec.Layers, 1)
	local total = 0
	for layer = 1, spec.Layers do
		local fraction = if spec.Layers == 1 then 1 else Lerp(0.62, 1, (layer - 1) / (spec.Layers - 1))
		fractions[layer] = fraction
		total += fraction
	end
	for layer, fraction in fractions do
		local amount = math.max(3, math.floor(spec.Count * fraction / total + 0.5))
		local layerRadius = spec.Radius * fraction
		local offset = random:NextNumber(0, tau)
		local stretch = random:NextNumber(0.9, 1.1)
		for index = 1, amount do
			local angle = offset + (index - 1 + random:NextNumber(-0.42, 0.42)) / amount * tau
			local wobble = stretch
				+ 0.13 * math.sin(angle * 3 + phaseA)
				+ 0.07 * math.sin(angle * 5 + phaseB + layer)
				+ random:NextNumber(-0.12, 0.12)
			local distance = math.max(0.5, layerRadius * wobble)
			local direction = right * math.cos(angle) + forward * math.sin(angle)
			local surface = Surface.Project(spec.Center + direction * distance, spec.Normal)
			if surface then
				SpawnRock(context, {
					Surface = surface,
					Outward = direction,
					Size = Lerp(spec.MinSize, spec.MaxSize, random:NextNumber() ^ 0.6) * Lerp(0.7, 1, fraction),
					Tilt = math.rad(math.clamp(spec.Tilt * Lerp(1.15, 0.9, fraction) + random:NextNumber(-12, 12), 0, 85)),
					Depth = math.clamp(config.Depth + random:NextNumber(-0.08, 0.1), 0, 0.9),
					Delay = distance / math.max(spec.Radius, 1) * spec.Duration + random:NextNumber(0, 0.035),
					Category = spec.Categories[random:NextInteger(1, #spec.Categories)],
				})
			end
		end
	end
end

local function Scatter(context: Context, center: Vector3, normal: Vector3, radius: number, count: number, delay: number)
	local config = context.Config
	local random = context.Random
	local right, forward = Basis(normal)
	for chip = 1, count do
		local angle = random:NextNumber(0, tau)
		local direction = right * math.cos(angle) + forward * math.sin(angle)
		local distance = radius * math.sqrt(random:NextNumber())
		local surface = Surface.Project(center + direction * distance, normal)
		if surface then
			SpawnRock(context, {
				Surface = surface,
				Outward = direction,
				Size = Lerp(config.MinSize * 0.35, config.MinSize, random:NextNumber()),
				Tilt = math.rad(random:NextNumber(5, 35)),
				Depth = random:NextNumber(0.35, 0.55),
				Delay = delay + random:NextNumber(0, 0.05),
				Category = if random:NextNumber() < 0.7 then "Chip" else "Chunk",
				Twist = math.pi,
			})
		end
	end
end

local Effects = {}

function Effects.Crater(origin: Vector3, config: Config?)
	Run("Crater", config, function(context)
		local resolved = context.Config
		local ground = Surface.Ground(origin)
		if not ground then
			return
		end
		Ring(context, {
			Center = ground.Position,
			Normal = ground.Normal,
			Radius = resolved.Radius,
			Layers = resolved.Layers,
			Count = Scaled(resolved.Count),
			MinSize = resolved.MinSize,
			MaxSize = resolved.MaxSize,
			Tilt = resolved.Tilt,
			Duration = resolved.Duration,
			Categories = { "Slab", "Slab", "Shard", "Shard", "Chunk" },
		})
		Scatter(context, ground.Position, ground.Normal, resolved.Radius * 0.5, Scaled(resolved.Count * 0.3), 0.02)
		Burst(context, ground, ground.Position, ground.Normal, nil, resolved.Radius * 0.3)
		Scatter(context, ground.Position, ground.Normal, resolved.Radius * 0.8, Scaled(resolved.Count * 0.18), 0.32)
	end)
end

function Effects.Trail(origin: Vector3, destination: Vector3, config: Config?)
	Run("Trail", config, function(context)
		local resolved = context.Config
		local random = context.Random
		local path = destination - origin
		if path.Magnitude < 0.5 then
			return
		end
		local along = path.Unit
		local count = Scaled(resolved.Count)
		local side = if random:NextNumber() < 0.5 then 1 else -1
		local debris = resolved.Debris
		local debrisEvery = if debris and debris.Count > 0 then math.max(1, math.floor(count / math.max(1, Scaled(debris.Count)))) else 0
		for index = 1, count do
			local progress = math.clamp((index - 1 + random:NextNumber(0, 0.9)) / math.max(count, 1), 0, 1)
			local center = Surface.Project(origin:Lerp(destination, progress), Vector3.yAxis)
			if center then
				local up = center.Normal
				local forward = Flatten(along, up)
				local lateralAxis = forward:Cross(up)
				if random:NextNumber() < 0.82 then
					side = -side
				end
				local lateral = resolved.Spread * Lerp(0.5, 1, random:NextNumber()) * side
				local point = center.Position + lateralAxis * lateral + forward * random:NextNumber(-0.6, 0.6)
				local surface = Surface.Project(point, up)
				local delay = progress * resolved.Duration
				if surface then
					SpawnRock(context, {
						Surface = surface,
						Outward = lateralAxis * side + forward * 0.45,
						Size = Lerp(resolved.MinSize, resolved.MaxSize, random:NextNumber() ^ 0.8) * Lerp(0.7, 1, progress),
						Tilt = math.rad(math.clamp(resolved.Tilt + random:NextNumber(-14, 14), 0, 85)),
						Depth = math.clamp(resolved.Depth + random:NextNumber(-0.08, 0.1), 0, 0.9),
						Delay = delay,
						Category = if random:NextNumber() < 0.55 then "Slab" elseif random:NextNumber() < 0.6 then "Shard" else "Chunk",
					})
				end
				if index % 3 == 0 then
					SpawnRock(context, {
						Surface = center,
						Outward = forward,
						Size = Lerp(resolved.MinSize * 0.4, resolved.MinSize, random:NextNumber()),
						Tilt = math.rad(random:NextNumber(5, 25)),
						Depth = 0.45,
						Delay = delay,
						Category = "Chip",
						Twist = math.pi,
					})
				end
				if debris and debrisEvery > 0 and index % debrisEvery == 0 then
					local kick = forward * 0.55 + lateralAxis * random:NextNumber(-0.5, 0.5) + up * debris.Lift
					Fling(context, center.Position + up * 0.5, kick, delay, center)
				end
			end
		end
	end)
end

function Effects.Explosion(origin: Vector3, config: Config?)
	Run("Explosion", config, function(context)
		local resolved = context.Config
		local ground = Surface.Ground(origin)
		if not ground then
			local airborne = table.clone(neutralGround)
			airborne.Position = origin
			Burst(context, airborne, origin, Vector3.yAxis, nil, 0.5)
			return
		end
		Ring(context, {
			Center = ground.Position,
			Normal = ground.Normal,
			Radius = resolved.Radius,
			Layers = resolved.Layers,
			Count = Scaled(resolved.Count),
			MinSize = resolved.MinSize,
			MaxSize = resolved.MaxSize,
			Tilt = resolved.Tilt,
			Duration = resolved.Duration,
			Categories = { "Slab", "Shard", "Chunk" },
		})
		Scatter(context, ground.Position, ground.Normal, resolved.Radius * 0.6, Scaled(resolved.Count * 0.4), 0)
		Burst(context, ground, ground.Position, ground.Normal, nil, resolved.Radius * 0.25)
		Scatter(context, ground.Position, ground.Normal, resolved.Radius * 0.9, Scaled(resolved.Count * 0.2), 0.28)
	end)
end

function Effects.Directional(origin: Vector3, direction: Vector3, config: Config?)
	Run("Directional", config, function(context)
		local resolved = context.Config
		local random = context.Random
		local ground = Surface.Ground(origin)
		if not ground or direction.Magnitude < 0.001 then
			return
		end
		local up = ground.Normal
		local forward = Flatten(direction, up)
		local lateralAxis = forward:Cross(up)
		local slope = math.tan(math.rad(resolved.Angle))
		local count = Scaled(resolved.Count)
		for index = 1, count do
			local progress = (index - 1 + random:NextNumber()) / math.max(count, 1)
			local distance = resolved.Length * progress + 1.5
			local width = slope * distance + 1
			local side = if random:NextNumber() < 0.5 then -1 else 1
			local onEdge = random:NextNumber() < 0.7
			local reach = width * (if onEdge then random:NextNumber(0.6, 1) else random:NextNumber(0, 0.5))
			local surface = Surface.Project(ground.Position + forward * distance + lateralAxis * (reach * side), up)
			if surface then
				SpawnRock(context, {
					Surface = surface,
					Outward = forward + lateralAxis * side * (reach / width) * 0.9,
					Size = Lerp(resolved.MinSize, resolved.MaxSize, 0.35 * progress + 0.65 * random:NextNumber() ^ 0.8),
					Tilt = math.rad(math.clamp(resolved.Tilt + random:NextNumber(-12, 12), 0, 85)),
					Depth = math.clamp(resolved.Depth + random:NextNumber(-0.08, 0.1), 0, 0.9),
					Delay = progress * resolved.Duration,
					Category = if random:NextNumber() < 0.6 then "Slab" else "Shard",
				})
			end
		end
		local debris = resolved.Debris
		if debris then
			for piece = 1, Scaled(debris.Count) do
				local progress = random:NextNumber(0, 0.5)
				local start = ground.Position + forward * (resolved.Length * progress + 1) + up * 0.6
				local kick = forward + lateralAxis * random:NextNumber(-slope - 0.2, slope + 0.2) + up * debris.Lift * random:NextNumber(0.6, 1.2)
				Fling(context, start, kick, progress * resolved.Duration, ground)
			end
		end
	end)
end

function Effects.GroundBurst(origin: Vector3, config: Config?)
	Run("GroundBurst", config, function(context)
		local resolved = context.Config
		local random = context.Random
		local ground = Surface.Ground(origin)
		if not ground then
			return
		end
		local up = ground.Normal
		local right, forward = Basis(up)
		local core = resolved.Radius * 0.45
		for spike = 1, Scaled(resolved.Count) do
			local angle = random:NextNumber(0, tau)
			local direction = right * math.cos(angle) + forward * math.sin(angle)
			local distance = core * math.sqrt(random:NextNumber())
			local closeness = 1 - distance / math.max(core, 0.001)
			local surface = Surface.Project(ground.Position + direction * distance, up)
			if surface then
				SpawnRock(context, {
					Surface = surface,
					Outward = direction,
					Size = Lerp(resolved.MinSize, resolved.MaxSize, random:NextNumber()) * Lerp(0.7, 1, closeness),
					Tilt = -math.rad(math.clamp(resolved.Tilt * (1 - closeness) + random:NextNumber(-4, 10), 0, 85)),
					Depth = resolved.Depth,
					Delay = random:NextNumber(0, resolved.Duration),
					Category = if random:NextNumber() < 0.8 then "Spike" else "Shard",
					Twist = math.pi,
				})
			end
		end
		Ring(context, {
			Center = ground.Position,
			Normal = up,
			Radius = resolved.Radius,
			Layers = 1,
			Count = Scaled(resolved.Count * 1.4),
			MinSize = resolved.MinSize * 0.35,
			MaxSize = resolved.MaxSize * 0.4,
			Tilt = 50,
			Duration = resolved.Duration,
			Categories = { "Slab", "Chunk" },
		})
		Burst(context, ground, ground.Position, up, nil, core)
	end)
end

function Effects.WallImpact(origin: Vector3, direction: Vector3, config: Config?)
	Run("WallImpact", config, function(context)
		local resolved = context.Config
		if direction.Magnitude < 0.001 then
			return
		end
		local hit = Surface.Cast(origin, direction.Unit * resolved.Length)
		if not hit then
			return
		end
		local normal = hit.Normal
		Ring(context, {
			Center = hit.Position,
			Normal = normal,
			Radius = resolved.Radius,
			Layers = resolved.Layers,
			Count = Scaled(resolved.Count),
			MinSize = resolved.MinSize,
			MaxSize = resolved.MaxSize,
			Tilt = resolved.Tilt,
			Duration = resolved.Duration,
			Categories = { "Slab", "Shard", "Chunk" },
		})
		Scatter(context, hit.Position, normal, resolved.Radius * 0.45, Scaled(resolved.Count * 0.35), 0)
		Burst(context, hit, hit.Position, normal, -direction.Unit * 0.3, resolved.Radius * 0.3)
	end)
end

function Effects.Shockwave(origin: Vector3, config: Config?)
	Run("Shockwave", config, function(context)
		local resolved = context.Config
		local random = context.Random
		local ground = Surface.Ground(origin)
		if not ground then
			return
		end
		local up = ground.Normal
		local right, forward = Basis(up)
		local layers = resolved.Layers
		local inner = math.min(resolved.InnerRadius, resolved.Radius)
		local radii = table.create(layers, 0)
		local total = 0
		for layer = 1, layers do
			local radius = Lerp(inner, resolved.Radius, layer / layers)
			radii[layer] = radius
			total += radius
		end
		local count = Scaled(resolved.Count)
		local phase = random:NextNumber(0, tau)
		for layer, radius in radii do
			local fraction = layer / layers
			local amount = math.max(4, math.floor(count * radius / math.max(total, 0.001) + 0.5))
			local ringDelay = fraction * resolved.Duration
			local offset = random:NextNumber(0, tau)
			for index = 1, amount do
				local angle = offset + (index - 1 + random:NextNumber(-0.35, 0.35)) / amount * tau
				local wobble = 1 + 0.06 * math.sin(angle * 4 + phase) + random:NextNumber(-0.06, 0.06)
				local direction = right * math.cos(angle) + forward * math.sin(angle)
				local distance = radius * wobble
				local surface = Surface.Project(ground.Position + direction * distance, up)
				if surface then
					SpawnRock(context, {
						Surface = surface,
						Outward = direction,
						Size = Lerp(resolved.MaxSize, resolved.MinSize, fraction) * random:NextNumber(0.7, 1.1),
						Tilt = math.rad(math.clamp(resolved.Tilt + random:NextNumber(-10, 10), 0, 85)),
						Depth = math.clamp(resolved.Depth + random:NextNumber(-0.05, 0.1), 0, 0.9),
						Delay = ringDelay + (distance - radius) / math.max(resolved.Radius, 1) * resolved.Duration + random:NextNumber(0, 0.02),
						Category = if random:NextNumber() < 0.6 then "Slab" else "Shard",
						Hold = resolved.Lifetime * random:NextNumber(0.8, 1.2),
					})
				end
			end
		end
	end)
end

function Effects.Clear()
	Motion.Clear()
end

return Effects
