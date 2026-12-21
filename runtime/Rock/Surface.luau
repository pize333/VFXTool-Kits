--!strict

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local Pool = require(script.Parent.Pool)
local Settings = require(script.Parent.Settings)
local Types = require(script.Parent.Types)

type Hit = Types.Surface

local fallbackColor = Color3.fromRGB(120, 120, 120)

local castParams = RaycastParams.new()
castParams.FilterType = Enum.RaycastFilterType.Exclude
castParams.IgnoreWater = true
castParams.RespectCanCollide = true

local excluded: { Instance } = {}
local terrainColors: { [Enum.Material]: Color3 } = {}

local function TerrainColor(terrain: Terrain, material: Enum.Material): Color3
	local cached = terrainColors[material]
	if cached then
		return cached
	end
	local success, color = pcall(terrain.GetMaterialColor, terrain, material)
	local resolved = if success then color else fallbackColor
	terrainColors[material] = resolved
	return resolved
end

local function Describe(result: RaycastResult): Hit
	local instance = result.Instance
	local material = result.Material
	local color = fallbackColor
	local variant = ""
	if instance:IsA("Terrain") then
		color = TerrainColor(instance, material)
	elseif instance:IsA("BasePart") then
		color = instance.Color
		variant = instance.MaterialVariant
	end
	return {
		Position = result.Position,
		Normal = result.Normal,
		Material = material,
		MaterialVariant = variant,
		Color = color,
	}
end

local Surface = {}

function Surface.Refresh(ignore: { Instance }?)
	table.clear(excluded)
	table.clear(terrainColors)
	table.insert(excluded, Pool.Container())
	for index, player in Players:GetPlayers() do
		local character = player.Character
		if character then
			table.insert(excluded, character)
		end
	end
	if ignore then
		for index, instance in ignore do
			table.insert(excluded, instance)
		end
	end
	castParams.FilterDescendantsInstances = excluded
end

function Surface.Cast(origin: Vector3, direction: Vector3): Hit?
	local result = Workspace:Raycast(origin, direction, castParams)
	if not result then
		return nil
	end
	return Describe(result)
end

function Surface.Ground(origin: Vector3): Hit?
	return Surface.Cast(origin + Vector3.yAxis * 0.5, Vector3.yAxis * -(Settings.CastDepth + 8))
end

function Surface.Project(point: Vector3, normal: Vector3): Hit?
	local height = Settings.CastHeight
	return Surface.Cast(point + normal * height, -normal * (height + Settings.CastDepth))
end

return Surface
