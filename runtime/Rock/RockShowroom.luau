--!strict

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local rockModule = ReplicatedStorage:WaitForChild("Rock")
local Rock = require(rockModule)
local Library = require(rockModule:WaitForChild("Library"))
local Pool = require(rockModule:WaitForChild("Pool"))
local Types = require(rockModule:WaitForChild("Types"))

type Piece = Types.Piece

type Binding = {
	Key: Enum.KeyCode,
	Label: string,
	Run: (root: BasePart) -> (),
}

type PresetKey = {
	Key: Enum.KeyCode,
	Preset: string,
	Mode: "Ahead" | "Self" | "Trail" | "Direction" | "Wall" | "Sky",
}

local displaySize = 4
local displaySpacing = 6
local displayDistance = 12

local player = Players.LocalPlayer
local lineup: { Piece } = {}
local labels: { BillboardGui } = {}
local helpLabel: TextLabel? = nil

local function GetRoot(): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function Facing(root: BasePart): Vector3
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	return if flat.Magnitude > 0.001 then flat.Unit else Vector3.zAxis
end

local function Ahead(root: BasePart, distance: number): Vector3
	return root.Position + Facing(root) * distance
end

local function CameraDirection(): Vector3
	local camera = Workspace.CurrentCamera
	return if camera then camera.CFrame.LookVector else Vector3.zAxis
end

local function ClearLineup()
	for index, piece in lineup do
		Pool.Release(piece)
	end
	for index, label in labels do
		label:Destroy()
	end
	table.clear(lineup)
	table.clear(labels)
end

local function GroundBelow(position: Vector3, ignore: { Instance }): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = ignore
	local result = Workspace:Raycast(position + Vector3.yAxis * 10, Vector3.yAxis * -60, params)
	return if result then result.Position else position
end

local function CreateLabel(part: BasePart, title: string, subtitle: string)
	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(160, 44)
	billboard.StudsOffsetWorldSpace = Vector3.new(0, displaySize * 0.9, 0)
	billboard.AlwaysOnTop = true
	billboard.Adornee = part

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Size = UDim2.fromScale(1, 0.6)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Font = Enum.Font.GothamBold
	titleLabel.TextScaled = true
	titleLabel.TextColor3 = Color3.new(1, 1, 1)
	titleLabel.TextStrokeTransparency = 0.4
	titleLabel.Text = title
	titleLabel.Parent = billboard

	local subtitleLabel = Instance.new("TextLabel")
	subtitleLabel.Size = UDim2.fromScale(1, 0.4)
	subtitleLabel.Position = UDim2.fromScale(0, 0.6)
	subtitleLabel.BackgroundTransparency = 1
	subtitleLabel.Font = Enum.Font.Gotham
	subtitleLabel.TextScaled = true
	subtitleLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
	subtitleLabel.TextStrokeTransparency = 0.6
	subtitleLabel.Text = subtitle
	subtitleLabel.Parent = billboard

	billboard.Parent = part
	table.insert(labels, billboard)
end

local function ShowLineup(root: BasePart)
	ClearLineup()
	Rock.Preload()
	local templates = Library.All()
	table.sort(templates, function(first, second)
		return first.Name < second.Name
	end)

	local forward = Facing(root)
	local right = forward:Cross(Vector3.yAxis)
	local center = root.Position + forward * displayDistance
	local ignore: { Instance } = { Pool.Container() }
	if player.Character then
		table.insert(ignore, player.Character)
	end

	for index, template in templates do
		local offset = (index - (#templates + 1) / 2) * displaySpacing
		local extents = template.Extents
		local scale = displaySize / math.max(extents.X, extents.Y, extents.Z, 0.001)
		local size = extents * scale
		local ground = GroundBelow(center + right * offset, ignore)
		local piece = Pool.Acquire(template)
		Pool.Resize(piece, size)
		for partIndex, part in piece.Parts do
			local isCap = template.Parts[partIndex].Role == "Cap"
			part.Material = if isCap then Enum.Material.Grass else Enum.Material.Ground
			part.Color = if isCap then Color3.fromRGB(75, 151, 75) else Color3.fromRGB(112, 82, 58)
			part.MaterialVariant = ""
		end
		local height = ground + Vector3.yAxis * (size.Y * 0.5 + 0.2)
		Pool.Place(piece, CFrame.lookAt(height, height - forward))
		table.insert(lineup, piece)
		CreateLabel(piece.Parts[1], template.Name, template.Category)
	end
end

local presetKeys: { PresetKey } = {
	{ Key = Enum.KeyCode.One, Preset = "Slam", Mode = "Self" },
	{ Key = Enum.KeyCode.Two, Preset = "Charge", Mode = "Trail" },
	{ Key = Enum.KeyCode.Three, Preset = "Blast", Mode = "Ahead" },
	{ Key = Enum.KeyCode.Four, Preset = "Fissure", Mode = "Direction" },
	{ Key = Enum.KeyCode.Five, Preset = "Spikes", Mode = "Ahead" },
	{ Key = Enum.KeyCode.Six, Preset = "Smash", Mode = "Wall" },
	{ Key = Enum.KeyCode.Seven, Preset = "Quake", Mode = "Self" },
	{ Key = Enum.KeyCode.Z, Preset = "Impact", Mode = "Ahead" },
	{ Key = Enum.KeyCode.X, Preset = "Meteor", Mode = "Self" },
	{ Key = Enum.KeyCode.C, Preset = "Detonation", Mode = "Sky" },
	{ Key = Enum.KeyCode.V, Preset = "LavaBurst", Mode = "Ahead" },
	{ Key = Enum.KeyCode.B, Preset = "FrostShatter", Mode = "Ahead" },
	{ Key = Enum.KeyCode.N, Preset = "Dash", Mode = "Trail" },
	{ Key = Enum.KeyCode.M, Preset = "Eruption", Mode = "Ahead" },
	{ Key = Enum.KeyCode.Q, Preset = "Stomp", Mode = "Self" },
	{ Key = Enum.KeyCode.E, Preset = "Cone", Mode = "Direction" },
	{ Key = Enum.KeyCode.R, Preset = "Rubble", Mode = "Wall" },
}

local function RunPreset(entry: PresetKey, root: BasePart)
	local name = entry.Preset
	local mode = entry.Mode
	if mode == "Self" then
		Rock.Preset(name, root.Position)
	elseif mode == "Ahead" then
		Rock.Preset(name, Ahead(root, 12))
	elseif mode == "Sky" then
		Rock.Preset(name, Ahead(root, 16) + Vector3.yAxis * 40)
	elseif mode == "Trail" then
		Rock.Preset(name, root.Position, Ahead(root, 55))
	elseif mode == "Direction" then
		Rock.Preset(name, root.Position, Facing(root))
	else
		Rock.Preset(name, root.Position, CameraDirection())
	end
end

local bindings: { Binding } = {}

for index, entry in presetKeys do
	table.insert(bindings, {
		Key = entry.Key,
		Label = string.format("%s - %s", entry.Preset, Rock.PresetLabel(entry.Preset) or ""),
		Run = function(root)
			RunPreset(entry, root)
		end,
	})
end

table.insert(bindings, {
	Key = Enum.KeyCode.G,
	Label = "Mostrar todos os modelos de rocha",
	Run = ShowLineup,
})

table.insert(bindings, {
	Key = Enum.KeyCode.H,
	Label = "Esconder modelos",
	Run = function()
		ClearLineup()
	end,
})

table.insert(bindings, {
	Key = Enum.KeyCode.Zero,
	Label = "Limpar efeitos",
	Run = function()
		Rock.Clear()
	end,
})

local bindingByKey: { [Enum.KeyCode]: Binding } = {}

local function BuildHelp()
	local lines = { "ROCK SHOWROOM  (F esconde)" }
	for index, binding in bindings do
		bindingByKey[binding.Key] = binding
		local keyName = UserInputService:GetStringForKeyCode(binding.Key)
		table.insert(lines, string.format("[%s]  %s", if keyName ~= "" then keyName else binding.Key.Name, binding.Label))
	end

	local screen = Instance.new("ScreenGui")
	screen.Name = "RockShowroomHelp"
	screen.ResetOnSpawn = false

	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0, 0.5)
	label.Position = UDim2.new(0, 16, 0.5, 0)
	label.Size = UDim2.fromOffset(360, #lines * 18 + 16)
	label.BackgroundColor3 = Color3.new(0, 0, 0)
	label.BackgroundTransparency = 0.45
	label.Font = Enum.Font.Code
	label.TextSize = 15
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Top
	label.Text = table.concat(lines, "\n")

	local padding = Instance.new("UIPadding")
	padding.PaddingLeft = UDim.new(0, 10)
	padding.PaddingTop = UDim.new(0, 8)
	padding.Parent = label

	label.Parent = screen
	screen.Parent = player:WaitForChild("PlayerGui")
	helpLabel = label
end

BuildHelp()

UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.F then
		local label = helpLabel
		if label then
			label.Visible = not label.Visible
		end
		return
	end
	local binding = bindingByKey[input.KeyCode]
	local root = GetRoot()
	if binding and root then
		binding.Run(root)
	end
end)
