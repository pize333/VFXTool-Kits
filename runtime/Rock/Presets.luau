--!strict

local Types = require(script.Parent.Types)

type Config = Types.Config
type Preset = Types.Preset
type EffectName = Types.EffectName

local nestedKeys: { [string]: boolean } = { Debris = true }

local presets: { [string]: Preset } = {
	Impact = {
		Effect = "Crater",
		Label = "Impacto pequeno",
		Config = { Radius = 5, Layers = 1, Count = 12, MinSize = 0.8, MaxSize = 2.2, Tilt = 40, Duration = 0.08, Lifetime = 3.5, Debris = { Count = 6, Speed = 30, MaxSize = 0.8 } },
	},
	Slam = {
		Effect = "Crater",
		Label = "Pancada media",
		Config = { Radius = 10, Layers = 2, Count = 26, MinSize = 1.2, MaxSize = 4, Lifetime = 5 },
	},
	Meteor = {
		Effect = "Crater",
		Label = "Cratera de meteoro",
		Config = { Radius = 26, Layers = 4, Count = 70, MinSize = 2, MaxSize = 8, Tilt = 55, Depth = 0.4, Duration = 0.2, Lifetime = 9, Debris = { Count = 32, Speed = 85, MaxSize = 3, Lift = 1.3 } },
	},
	Stomp = {
		Effect = "Shockwave",
		Label = "Pisada com onda",
		Config = { Radius = 14, InnerRadius = 2, Layers = 3, Count = 36, MinSize = 0.8, MaxSize = 2.2, Duration = 0.3, Lifetime = 0.3, Tilt = 28 },
	},
	Quake = {
		Effect = "Shockwave",
		Label = "Terremoto",
		Config = { Radius = 70, InnerRadius = 6, Layers = 9, Count = 170, MinSize = 1.5, MaxSize = 4.5, Duration = 1.3, Lifetime = 0.9, Tilt = 35 },
	},
	Dash = {
		Effect = "Trail",
		Label = "Rastro de corrida",
		Config = { Count = 22, Spread = 2.2, MinSize = 0.4, MaxSize = 1.6, Duration = 0.22, Lifetime = 2.5, Tilt = 30, Debris = { Count = 6, Speed = 18 } },
	},
	Charge = {
		Effect = "Trail",
		Label = "Investida pesada",
		Config = { Count = 60, Spread = 6, MinSize = 1, MaxSize = 4, Duration = 0.5, Lifetime = 4, Debris = { Count = 14 } },
	},
	Fissure = {
		Effect = "Directional",
		Label = "Fissura longa",
		Config = { Length = 45, Angle = 7, Count = 46, MinSize = 1.2, MaxSize = 3.6, Duration = 0.45, Tilt = 36 },
	},
	Cone = {
		Effect = "Directional",
		Label = "Cone aberto",
		Config = { Length = 22, Angle = 34, Count = 34, MinSize = 1, MaxSize = 4.5, Duration = 0.25 },
	},
	Spikes = {
		Effect = "GroundBurst",
		Label = "Espinhos",
		Config = { Radius = 9, Count = 14, MinSize = 3.5, MaxSize = 8, Tilt = 18, Duration = 0.14 },
	},
	Eruption = {
		Effect = "GroundBurst",
		Label = "Erupcao gigante",
		Config = { Radius = 20, Count = 28, MinSize = 6, MaxSize = 15, Tilt = 22, Duration = 0.35, Lifetime = 6, Debris = { Count = 36, Lift = 2.4, Speed = 40 } },
	},
	Blast = {
		Effect = "Explosion",
		Label = "Explosao padrao",
		Config = {},
	},
	Detonation = {
		Effect = "Explosion",
		Label = "Detonacao grande",
		Config = { Radius = 12, Layers = 2, Count = 26, MaxSize = 4, Debris = { Count = 44, Speed = 80 } },
	},
	LavaBurst = {
		Effect = "Explosion",
		Label = "Explosao de lava",
		Config = {
			Radius = 9,
			Count = 20,
			Material = Enum.Material.Basalt,
			Color = Color3.fromRGB(48, 40, 38),
			BaseMaterial = Enum.Material.CrackedLava,
			BaseColor = Color3.fromRGB(255, 110, 40),
			Debris = { Count = 40, Speed = 80, Lift = 1.3 },
		},
	},
	FrostShatter = {
		Effect = "Explosion",
		Label = "Estilhaco de gelo",
		Config = {
			Radius = 8,
			Count = 20,
			Material = Enum.Material.Ice,
			Color = Color3.fromRGB(170, 210, 235),
			BaseMaterial = Enum.Material.Glacier,
			BaseColor = Color3.fromRGB(120, 170, 205),
			Debris = { Count = 36, Speed = 70, Lift = 1.2 },
		},
	},
	Rubble = {
		Effect = "WallImpact",
		Label = "Entulho de parede",
		Config = { Radius = 3.5, Count = 10, MaxSize = 1.6, Length = 30 },
	},
	Smash = {
		Effect = "WallImpact",
		Label = "Parede destruida",
		Config = { Radius = 8, Layers = 3, Count = 30, MaxSize = 3.5, Length = 40, Debris = { Count = 24 } },
	},
}

local names: { string } = {}
for name in presets do
	table.insert(names, name)
end
table.sort(names)

local Presets = {}

function Presets.Names(): { string }
	return table.clone(names)
end

function Presets.Label(name: string): string?
	local preset = presets[name]
	return if preset then preset.Label else nil
end

function Presets.Resolve(name: string, overrides: Config?): (EffectName?, Config?)
	local preset = presets[name]
	if not preset then
		return nil, nil
	end
	local merged = table.clone((preset.Config :: any) :: { [string]: any })
	if overrides then
		for key, value in (overrides :: any) :: { [string]: any } do
			local current = merged[key]
			if nestedKeys[key] and type(value) == "table" and type(current) == "table" then
				local nested = table.clone(current)
				for nestedKey, nestedValue in value do
					nested[nestedKey] = nestedValue
				end
				merged[key] = nested
			else
				merged[key] = value
			end
		end
	end
	return preset.Effect, (merged :: any) :: Config
end

return Presets
