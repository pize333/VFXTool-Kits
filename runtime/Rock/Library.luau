--!strict

local AssetService = game:GetService("AssetService")

local Shapes = require(script.Parent.Shapes)
local Types = require(script.Parent.Types)

type Template = Types.Template
type TemplatePart = Types.TemplatePart
type Shape = Shapes.Shape
type ShapePart = Shapes.ShapePart

type Catalog = {
	ByCategory: { [string]: { Template } },
	All: { Template },
}

type Bounds = {
	Minimum: Vector3,
	Maximum: Vector3,
}

local categories = { "Slab", "Shard", "Spike", "Chunk", "Chip" }
local roles = { "Body", "Cap" }

local templatesByCategory: { [string]: { Template } } = {}
local allTemplates: { Template } = {}
local loadState: "Idle" | "Loading" | "Ready" = "Idle"

local function Prepare(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.AudioCanCollide = false
	part.Massless = true
	part.CastShadow = true
	part.Locked = true
	part.Material = Enum.Material.Slate
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
end

local function NewCatalog(): Catalog
	return { ByCategory = {}, All = {} }
end

local function Register(catalog: Catalog, template: Template)
	local bucket = catalog.ByCategory[template.Category]
	if not bucket then
		bucket = {}
		catalog.ByCategory[template.Category] = bucket
	end
	table.insert(bucket, template)
	table.insert(catalog.All, template)
end

local function Publish(catalog: Catalog)
	templatesByCategory = catalog.ByCategory
	allTemplates = catalog.All
end

local function NewBounds(): Bounds
	return {
		Minimum = Vector3.new(math.huge, math.huge, math.huge),
		Maximum = Vector3.new(-math.huge, -math.huge, -math.huge),
	}
end

local function Grow(bounds: Bounds, minimum: Vector3, maximum: Vector3)
	bounds.Minimum = bounds.Minimum:Min(minimum)
	bounds.Maximum = bounds.Maximum:Max(maximum)
end

local function Center(bounds: Bounds): Vector3
	return (bounds.Minimum + bounds.Maximum) * 0.5
end

local function Size(bounds: Bounds): Vector3
	return bounds.Maximum - bounds.Minimum
end

local function CategoryOf(name: string, part: Instance): string
	local attribute = part:GetAttribute("Category")
	if typeof(attribute) == "string" then
		return attribute
	end
	for index, category in categories do
		if string.sub(name, 1, #category) == category then
			return category
		end
	end
	return "Chunk"
end

local function SplitRole(name: string): (string, string)
	for index, role in roles do
		if #name > #role and string.sub(name, -#role) == role then
			return string.sub(name, 1, #name - #role), role
		end
	end
	return name, "Body"
end

local function PartBounds(shapePart: ShapePart): Bounds
	local bounds = NewBounds()
	local vertices = shapePart.Vertices
	for index = 1, #vertices, 3 do
		local point = Vector3.new(vertices[index], vertices[index + 1], vertices[index + 2])
		Grow(bounds, point, point)
	end
	return bounds
end

local function BuildMesh(shapePart: ShapePart, center: Vector3): MeshPart?
	local vertices = shapePart.Vertices
	local triangles = shapePart.Triangles
	local holder: { EditableMesh } = {}
	local success, result = pcall(function(): MeshPart?
		local created = AssetService:CreateEditableMesh()
		if not created then
			return nil
		end
		holder[1] = created
		for index = 1, #triangles, 3 do
			local corners = table.create(3, 0)
			for corner = 0, 2 do
				local offset = (triangles[index + corner] - 1) * 3
				local point = Vector3.new(vertices[offset + 1], vertices[offset + 2], vertices[offset + 3]) - center
				corners[corner + 1] = created:AddVertex(point)
			end
			created:AddTriangle(corners[1], corners[2], corners[3])
		end
		return AssetService:CreateMeshPartAsync(Content.fromObject(created), {
			CollisionFidelity = Enum.CollisionFidelity.Box,
			RenderFidelity = Enum.RenderFidelity.Automatic,
		})
	end)
	local leftover = holder[1]
	if leftover then
		leftover:Destroy()
	end
	if success and result then
		return result
	end
	return nil
end

local function BuildBlock(): BasePart
	local part = Instance.new("Part")
	part.Shape = Enum.PartType.Block
	return part
end

local function BuildTemplate(shape: Shape, generateMeshes: boolean): Template
	local combined = NewBounds()
	local partBounds: { Bounds } = {}
	for index, shapePart in shape.Parts do
		local bounds = PartBounds(shapePart)
		partBounds[index] = bounds
		Grow(combined, bounds.Minimum, bounds.Maximum)
	end
	local combinedCenter = Center(combined)
	local parts: { TemplatePart } = {}
	for index, shapePart in shape.Parts do
		local bounds = partBounds[index]
		local center = Center(bounds)
		local extents = Size(bounds)
		local mesh = if generateMeshes then BuildMesh(shapePart, center) else nil
		local part: BasePart = mesh or BuildBlock()
		part.Name = shape.Name .. shapePart.Role
		part.Size = extents
		Prepare(part)
		table.insert(parts, {
			Role = shapePart.Role,
			Part = part,
			Extents = extents,
			Offset = center - combinedCenter,
			Generated = false,
		})
	end
	return {
		Name = shape.Name,
		Category = shape.Category,
		Extents = Size(combined),
		Parts = parts,
	}
end

local function LoadImported(catalog: Catalog, folder: Instance?): boolean
	if not folder then
		return false
	end
	local grouped: { [string]: { [string]: BasePart } } = {}
	local order: { string } = {}
	for index, descendant in folder:GetDescendants() do
		if descendant:IsA("BasePart") then
			local name, role = SplitRole(descendant.Name)
			local group = grouped[name]
			if not group then
				group = {}
				grouped[name] = group
				table.insert(order, name)
			end
			group[role] = descendant
		end
	end
	table.sort(order)
	for index, name in order do
		local group = grouped[name]
		local combined = NewBounds()
		for role, source in group do
			local half = source.Size * 0.5
			Grow(combined, source.Position - half, source.Position + half)
		end
		local combinedCenter = Center(combined)
		local parts: { TemplatePart } = {}
		local category = "Chunk"
		for position, role in roles do
			local source = group[role]
			if source then
				local part = source:Clone()
				Prepare(part)
				category = CategoryOf(name, source)
				table.insert(parts, {
					Role = role,
					Part = part,
					Extents = source.Size,
					Offset = source.Position - combinedCenter,
					Generated = false,
				})
			end
		end
		Register(catalog, {
			Name = name,
			Category = category,
			Extents = Size(combined),
			Parts = parts,
		})
	end
	return #order > 0
end

local Library = {}

function Library.Load()
	if loadState ~= "Idle" then
		return
	end
	loadState = "Loading"
	local catalog = NewCatalog()
	if not LoadImported(catalog, script.Parent:FindFirstChild("Assets")) then
		for index, shape in Shapes do
			Register(catalog, BuildTemplate(shape, true))
		end
	end
	Publish(catalog)
	loadState = "Ready"
end

function Library.Ensure()
	if loadState == "Ready" then
		return
	end
	if loadState == "Idle" then
		task.spawn(Library.Load)
	end
	if loadState ~= "Ready" and #allTemplates == 0 then
		local catalog = NewCatalog()
		for index, shape in Shapes do
			Register(catalog, BuildTemplate(shape, false))
		end
		Publish(catalog)
	end
end

function Library.Pick(category: string, random: Random): Template
	local bucket = templatesByCategory[category]
	if not bucket or #bucket == 0 then
		bucket = allTemplates
	end
	return bucket[random:NextInteger(1, #bucket)]
end

function Library.All(): { Template }
	return table.clone(allTemplates)
end

function Library.IsReady(): boolean
	return loadState == "Ready"
end

return Library
