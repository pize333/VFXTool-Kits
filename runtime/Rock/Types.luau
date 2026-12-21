--!strict

export type DebrisConfig = {
	Count: number?,
	MinSize: number?,
	MaxSize: number?,
	Speed: number?,
	Lift: number?,
	Gravity: number?,
	Bounce: number?,
	Lifetime: number?,
}

export type Config = {
	Radius: number?,
	InnerRadius: number?,
	Count: number?,
	Layers: number?,
	MinSize: number?,
	MaxSize: number?,
	Depth: number?,
	Tilt: number?,
	Spread: number?,
	Length: number?,
	Angle: number?,
	Duration: number?,
	Rise: number?,
	Sink: number?,
	Lifetime: number?,
	Seed: number?,
	Color: Color3?,
	Material: Enum.Material?,
	BaseColor: Color3?,
	BaseMaterial: Enum.Material?,
	Debris: (DebrisConfig | boolean)?,
	Ignore: { Instance }?,
	Except: Player?,
}

export type Debris = {
	Count: number,
	MinSize: number,
	MaxSize: number,
	Speed: number,
	Lift: number,
	Gravity: number,
	Bounce: number,
	Lifetime: number,
}

export type Resolved = {
	Radius: number,
	InnerRadius: number,
	Count: number,
	Layers: number,
	MinSize: number,
	MaxSize: number,
	Depth: number,
	Tilt: number,
	Spread: number,
	Length: number,
	Angle: number,
	Duration: number,
	Rise: number,
	Sink: number,
	Lifetime: number,
	Seed: number,
	Color: Color3?,
	Material: Enum.Material?,
	BaseColor: Color3?,
	BaseMaterial: Enum.Material?,
	Debris: Debris?,
	Ignore: { Instance },
}

export type Defaults = {
	Radius: number,
	InnerRadius: number,
	Count: number,
	Layers: number,
	MinSize: number,
	MaxSize: number,
	Depth: number,
	Tilt: number,
	Spread: number,
	Length: number,
	Angle: number,
	Duration: number,
	Rise: number,
	Sink: number,
	Lifetime: number,
	Debris: Debris?,
}

export type Surface = {
	Position: Vector3,
	Normal: Vector3,
	Material: Enum.Material,
	MaterialVariant: string,
	Color: Color3,
}

export type TemplatePart = {
	Role: string,
	Part: BasePart,
	Extents: Vector3,
	Offset: Vector3,
	Generated: boolean,
}

export type Template = {
	Name: string,
	Category: string,
	Extents: Vector3,
	Parts: { TemplatePart },
}

export type Piece = {
	Template: Template,
	Parts: { BasePart },
	Offsets: { CFrame },
	Size: Vector3,
	Faded: boolean,
}

export type Layer = {
	Material: Enum.Material,
	Color: Color3,
}

export type EffectName = "Crater" | "Trail" | "Explosion" | "Directional" | "GroundBurst" | "WallImpact" | "Shockwave"

export type Preset = {
	Effect: EffectName,
	Label: string,
	Config: Config,
}

return {}
