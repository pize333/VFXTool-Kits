--!strict

local Workspace = game:GetService("Workspace")

local Settings = require(script.Parent.Settings)
local Types = require(script.Parent.Types)

type Template = Types.Template
type Piece = Types.Piece

local hiddenFrame = CFrame.new(0, 100000, 0)
local shadowThreshold = 2.4

local container: Folder? = nil
local freePieces: { [Template]: { Piece } } = {}
local activeCount = 0

local function GetContainer(): Folder
	local current = container
	if current and current.Parent then
		return current
	end
	local folder = Instance.new("Folder")
	folder.Name = "RockEffects"
	folder.Archivable = false
	folder.Parent = Workspace
	container = folder
	return folder
end

local function Instantiate(template: Template): Piece
	local folder = GetContainer()
	local parts: { BasePart } = {}
	local offsets: { CFrame } = {}
	for index, source in template.Parts do
		local part = source.Part:Clone()
		part.CFrame = hiddenFrame
		part.Parent = folder
		parts[index] = part
		offsets[index] = CFrame.new(source.Offset)
	end
	return {
		Template = template,
		Parts = parts,
		Offsets = offsets,
		Size = template.Extents,
		Faded = false,
	}
end

local function IsIntact(piece: Piece): boolean
	local folder = GetContainer()
	for index, part in piece.Parts do
		if part.Parent ~= folder then
			return false
		end
	end
	return true
end

local function Destroy(piece: Piece)
	for index, part in piece.Parts do
		part:Destroy()
	end
end

local Pool = {}

function Pool.Container(): Folder
	return GetContainer()
end

function Pool.Fade(piece: Piece, transparency: number)
	for index, part in piece.Parts do
		part.Transparency = transparency
	end
	piece.Faded = transparency > 0
end

function Pool.Acquire(template: Template): Piece
	local bucket = freePieces[template]
	local piece = if bucket then table.remove(bucket) else nil
	local acquired = piece or Instantiate(template)
	if acquired.Faded then
		Pool.Fade(acquired, 0)
	end
	activeCount += 1
	return acquired
end

function Pool.Release(piece: Piece)
	activeCount = math.max(0, activeCount - 1)
	if not IsIntact(piece) then
		Destroy(piece)
		return
	end
	local bucket = freePieces[piece.Template]
	if not bucket then
		bucket = {}
		freePieces[piece.Template] = bucket
	end
	if #bucket >= Settings.FreePerTemplate then
		Destroy(piece)
		return
	end
	for index, part in piece.Parts do
		part.CFrame = hiddenFrame
	end
	table.insert(bucket, piece)
end

function Pool.Resize(piece: Piece, size: Vector3)
	local template = piece.Template
	local ratio = size / template.Extents
	local shadow = size.Magnitude > shadowThreshold
	for index, source in template.Parts do
		local part = piece.Parts[index]
		part.Size = source.Extents * ratio
		if part.CastShadow ~= shadow then
			part.CastShadow = shadow
		end
		piece.Offsets[index] = CFrame.new(source.Offset * ratio)
	end
	piece.Size = size
end

function Pool.Collect(piece: Piece, frame: CFrame, parts: { BasePart }, frames: { CFrame })
	for index, part in piece.Parts do
		table.insert(parts, part)
		table.insert(frames, frame * piece.Offsets[index])
	end
end

function Pool.Place(piece: Piece, frame: CFrame)
	for index, part in piece.Parts do
		part.CFrame = frame * piece.Offsets[index]
	end
end

function Pool.Prewarm(template: Template, amount: number)
	local bucket = freePieces[template]
	if not bucket then
		bucket = {}
		freePieces[template] = bucket
	end
	for slot = #bucket + 1, amount do
		table.insert(bucket, Instantiate(template))
	end
end

function Pool.Warm(templates: { Template }, amount: number)
	for round = 1, amount do
		for index, template in templates do
			local bucket = freePieces[template]
			if not bucket then
				bucket = {}
				freePieces[template] = bucket
			end
			if #bucket < round then
				table.insert(bucket, Instantiate(template))
			end
		end
		task.wait()
	end
end

function Pool.Trim()
	for template, bucket in freePieces do
		for index = #bucket, Settings.KeepPerTemplate + 1, -1 do
			local piece = table.remove(bucket, index)
			if piece then
				Destroy(piece)
			end
		end
	end
end

function Pool.ActiveCount(): number
	return activeCount
end

return Pool
