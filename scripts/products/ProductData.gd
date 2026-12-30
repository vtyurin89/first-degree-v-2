extends Resource

const Brand := preload("res://scripts/products/BrandData.gd")

@export var id: StringName
@export var brand: Brand
@export_enum("soda", "nuts", "cookies", "chips", "gum", "tobacco", "alcohol") var category: String
@export_enum("can", "bag", "box", "pack", "bottle", "gum") var package: String
@export var print_texture: Texture2D
@export var color_override := Color.TRANSPARENT
@export_range(.055,.11,.001) var bottle_diameter := .074
# UV corners of the printed face, clockwise from top left. Used for existing cutouts.
@export var print_uv := PackedVector2Array([Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN])


func body_color() -> Color:
	return color_override if color_override.a > 0 else brand.color


func allowed_in_vending() -> bool:
	return category in ["soda", "nuts", "cookies", "chips", "gum"]
