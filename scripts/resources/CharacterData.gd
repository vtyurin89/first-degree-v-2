extends Resource
class_name CharacterData

@export var id: String = ""
@export var name_key: String = ""
@export var full_name_key: String = ""
@export var role_key: String = ""
@export var name_color: Color = Color.WHITE
@export var default_portrait: Texture2D
@export var portraits: Dictionary = {}
@export var portrait_animations: Dictionary[String, String] = {}
@export var cinematic_portraits: Dictionary[String, String] = {}
var _cinematic_textures: Dictionary[String, Texture2D] = {}
@export var sprite_texture: Texture2D
@export var sprite_portrait_region: Rect2
@export var sprite_emotions: Dictionary[String, Texture2D] = {}
@export var sprite_color: Color = Color(0.5, 0.5, 0.5)
@export var sprite_pixel_size: float = 0.021
@export var sprite_ground_offset: float = 1.0
@export_range(0.5, 2.5) var dialogue_height := 1.08


func get_cinematic_portrait(shot: String) -> Texture2D:
	var path: String = cinematic_portraits.get(shot.to_snake_case(), "")
	if path.is_empty():
		return null
	if not _cinematic_textures.has(path) and ResourceLoader.exists(path, "Texture2D"):
		_cinematic_textures[path] = load(path) as Texture2D
	return _cinematic_textures.get(path)


func get_sprite_texture(emotion: String = "") -> Texture2D:
	var variant: Texture2D = sprite_emotions.get(emotion.to_lower())
	if variant != null and sprite_texture != null and variant.get_size() == sprite_texture.get_size():
		return variant
	return sprite_texture


# Full-canvas poses share one portrait crop and the neutral sprite's ground anchor.
func prepare_sprite_portraits() -> void:
	if sprite_texture == null or not sprite_portrait_region.has_area():
		return
	default_portrait = _crop_portrait(sprite_texture)
	portraits["neutral"] = default_portrait
	for emotion in sprite_emotions:
		var texture := get_sprite_texture(emotion)
		if texture != sprite_texture:
			portraits[emotion] = _crop_portrait(texture)
		else:
			push_warning("%s/%s: expected a sprite on a %s canvas" % [id, emotion, sprite_texture.get_size()])


func _crop_portrait(texture: Texture2D) -> AtlasTexture:
	var portrait := AtlasTexture.new()
	portrait.atlas = texture
	portrait.region = sprite_portrait_region
	portrait.filter_clip = true
	return portrait


func get_portrait(emotion: String = "") -> Texture2D:
	if sprite_portrait_region.has_area():
		emotion = emotion.to_lower()
	if emotion != "" and portraits.has(emotion):
		var value = portraits[emotion]
		if value is Texture2D:
			return value
	return default_portrait


func get_display_name() -> String:
	if name_key != "":
		return tr(name_key)
	return id


func get_full_name() -> String:
	if full_name_key != "":
		return tr(full_name_key)
	return get_display_name()


func get_role() -> String:
	if role_key != "":
		return tr(role_key)
	return ""
