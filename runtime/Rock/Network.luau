--!strict

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Settings = require(script.Parent.Settings)
local Types = require(script.Parent.Types)

type Config = Types.Config

export type Handler = (name: string, origin: Vector3, target: Vector3?, config: Config?) -> ()

local effectNames = { "Crater", "Trail", "Explosion", "Directional", "GroundBurst", "WallImpact", "Shockwave", "Clear" }
local effectIds: { [string]: number } = {}
for index, name in effectNames do
	effectIds[name] = index
end

local nestedKeys = { Debris = true }
local skippedKeys = { Ignore = true, Except = true }
local seedSource = Random.new()

local function GetRemote(): RemoteEvent
	local existing = script.Parent:FindFirstChild("Replicate")
	if existing and existing:IsA("RemoteEvent") then
		return existing
	end
	if RunService:IsServer() then
		local remote = Instance.new("RemoteEvent")
		remote.Name = "Replicate"
		remote.Parent = script.Parent
		return remote
	end
	return script.Parent:WaitForChild("Replicate") :: RemoteEvent
end

local function Sanitize(config: Config?, seed: number): { [string]: any }
	local packet: { [string]: any } = {}
	if config then
		for key, value in (config :: any) :: { [string]: any } do
			if skippedKeys[key] then
				continue
			end
			if nestedKeys[key] and type(value) == "table" then
				packet[key] = table.clone(value)
			else
				packet[key] = value
			end
		end
	end
	if packet.Seed == nil then
		packet.Seed = seed
	end
	return packet
end

local function RootPosition(player: Player): Vector3?
	local character = player.Character
	local root = character and character.PrimaryPart
	return if root then root.Position else nil
end

local Network = {}

function Network.Broadcast(name: string, origin: Vector3, target: Vector3?, config: Config?)
	local remote = GetRemote()
	local id = effectIds[name]
	if not id then
		return
	end
	if name == "Clear" then
		remote:FireAllClients(id)
		return
	end
	local packet = Sanitize(config, seedSource:NextInteger(1, 2147483646))
	local except = config and config.Except
	local span = if target and name == "Trail" then (target - origin).Magnitude else 0
	local reach = Settings.RenderDistance + span
	for index, player in Players:GetPlayers() do
		if player == except then
			continue
		end
		local position = RootPosition(player)
		if position and (position - origin).Magnitude > reach then
			continue
		end
		remote:FireClient(player, id, origin, target, packet)
	end
end

function Network.Listen(handler: Handler): RBXScriptConnection
	local remote = GetRemote()
	return remote.OnClientEvent:Connect(function(id: unknown, origin: unknown, target: unknown, config: unknown)
		if type(id) ~= "number" then
			return
		end
		local name = effectNames[id]
		if not name then
			return
		end
		if name == "Clear" then
			handler(name, Vector3.zero, nil, nil)
			return
		end
		if typeof(origin) ~= "Vector3" then
			return
		end
		local resolvedTarget = if typeof(target) == "Vector3" then target else nil
		local resolvedConfig = if type(config) == "table" then (config :: any) :: Config else nil
		handler(name, origin, resolvedTarget, resolvedConfig)
	end)
end

return Network
