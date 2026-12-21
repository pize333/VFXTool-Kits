--!strict

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Effects = require(script.Effects)
local Library = require(script.Library)
local Motion = require(script.Motion)
local Network = require(script.Network)
local Pool = require(script.Pool)
local Presets = require(script.Presets)
local Settings = require(script.Settings)
local Types = require(script.Types)

export type Config = Types.Config
export type DebrisConfig = Types.DebrisConfig

local needsTarget: { [string]: boolean } = { Trail = true, Directional = true, WallImpact = true }

local broadcasts = RunService:IsRunning() and RunService:IsServer() and not RunService:IsClient()
local warming = false

local function Visible(origin: Vector3, target: Vector3?): boolean
	local camera = Workspace.CurrentCamera
	if not camera then
		return true
	end
	local viewer = camera.CFrame.Position
	local distance = (viewer - origin).Magnitude
	if target then
		distance = math.min(distance, (viewer - target).Magnitude)
	end
	return distance <= Settings.RenderDistance
end

local function Play(name: string, origin: Vector3, target: Vector3?, config: Config?)
	if name == "Clear" then
		Effects.Clear()
		return
	end
	if not Visible(origin, if name == "Trail" then target else nil) then
		return
	end
	if name == "Crater" then
		Effects.Crater(origin, config)
	elseif name == "Explosion" then
		Effects.Explosion(origin, config)
	elseif name == "GroundBurst" then
		Effects.GroundBurst(origin, config)
	elseif name == "Shockwave" then
		Effects.Shockwave(origin, config)
	elseif target and name == "Trail" then
		Effects.Trail(origin, target, config)
	elseif target and name == "Directional" then
		Effects.Directional(origin, target, config)
	elseif target and name == "WallImpact" then
		Effects.WallImpact(origin, target, config)
	end
end

local function Dispatch(name: string, origin: Vector3, target: Vector3?, config: Config?)
	if broadcasts then
		Network.Broadcast(name, origin, target, config)
		return
	end
	Play(name, origin, target, config)
end

local Rock = {}

Rock.Settings = Settings

function Rock.Crater(origin: Vector3, config: Config?)
	Dispatch("Crater", origin, nil, config)
end

function Rock.Trail(origin: Vector3, destination: Vector3, config: Config?)
	Dispatch("Trail", origin, destination, config)
end

function Rock.Explosion(origin: Vector3, config: Config?)
	Dispatch("Explosion", origin, nil, config)
end

function Rock.Directional(origin: Vector3, direction: Vector3, config: Config?)
	Dispatch("Directional", origin, direction, config)
end

function Rock.GroundBurst(origin: Vector3, config: Config?)
	Dispatch("GroundBurst", origin, nil, config)
end

function Rock.WallImpact(origin: Vector3, direction: Vector3, config: Config?)
	Dispatch("WallImpact", origin, direction, config)
end

function Rock.Shockwave(origin: Vector3, config: Config?)
	Dispatch("Shockwave", origin, nil, config)
end

function Rock.Preset(name: string, origin: Vector3, target: Vector3?, overrides: Config?)
	local effect, config = Presets.Resolve(name, overrides)
	if not effect then
		warn("Rock: preset desconhecido: " .. name)
		return
	end
	if needsTarget[effect] and not target then
		warn("Rock: o preset " .. name .. " precisa de um destino ou direcao")
		return
	end
	Dispatch(effect, origin, target, config)
end

function Rock.PresetNames(): { string }
	return Presets.Names()
end

function Rock.PresetLabel(name: string): string?
	return Presets.Label(name)
end

function Rock.AtPlayer(name: string, distance: number?)
	local player = game:GetService("Players").LocalPlayer
	if not player then
		warn("Rock.AtPlayer needs a LocalScript")
		return false
	end
	local character = player.Character or player.CharacterAdded:Wait()
	local root = character:WaitForChild("HumanoidRootPart", 10)
	if not root or not root:IsA("BasePart") then
		return false
	end
	local effect = Presets.Resolve(name)
	if not effect then
		return false
	end
	local reach = math.clamp(distance or 10, 1, 100)
	local deadline = os.clock() + 3
	while not Library.IsReady() and os.clock() < deadline do
		task.wait()
	end
	if not root.Parent then
		return false
	end
	local origin = root.Position
	local facing = root.CFrame.LookVector
	local ahead = origin + facing * reach
	if effect == "Trail" then
		Rock.Preset(name, origin, ahead)
	elseif effect == "Directional" or effect == "WallImpact" then
		Rock.Preset(name, origin, facing)
	elseif effect == "Shockwave" or name == "Slam" or name == "Meteor" then
		Rock.Preset(name, origin)
	else
		Rock.Preset(name, ahead)
	end
	return true
end

function Rock.Clear()
	Dispatch("Clear", Vector3.zero, nil, nil)
end

function Rock.Preload()
	Library.Load()
	if warming or broadcasts then
		return
	end
	warming = true
	task.spawn(Pool.Warm, Library.All(), Settings.PrewarmPerTemplate)
end

function Rock.Stats(): (number, number)
	return Motion.Counts()
end

if RunService:IsRunning() and RunService:IsClient() then
	Network.Listen(Play)
	task.spawn(Library.Load)
end

return Rock
