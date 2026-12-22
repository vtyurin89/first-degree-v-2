extends Control

# World nodes stay owned by the location. Only their original visibility is borrowed.
var billboards: Dictionary = {}
var _visibility := {}
var _sprites := {}
var _fades := {}
var state: Dictionary = {}


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	resized.connect(_layout)


func present(next: Dictionary, fade_seconds := 0.0) -> void:
	state = next
	for id in state.actors:
		var actor: Dictionary = state.actors[id]
		var world := billboards.get(id) as Sprite3D
		var pose := str(actor.get("emotion", "neutral"))
		var character := CharacterDatabase.get_character(id)
		if character == null:
			continue
		if not _sprites.has(id):
			var image := TextureRect.new()
			image.mouse_filter = MOUSE_FILTER_IGNORE
			image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			image.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			image.hide()
			add_child(image)
			_sprites[id] = image
		var sprite: TextureRect = _sprites[id]
		var previous := sprite.texture if sprite.visible else null
		if sprite.get_meta("pose", "") != pose or sprite.texture == null:
			var texture := character.get_sprite_texture(pose)
			if texture == null or (pose != "neutral" and texture == character.sprite_texture):
				push_warning("[Dialogue] %s.%s: missing sprite, using fallback" % [id, pose])
			if texture != null:
				sprite.texture = texture
			sprite.set_meta("pose", pose)
		if sprite.texture == null:
			continue
		if is_instance_valid(world) and not _visibility.has(world):
			_visibility[world] = world.visible
			world.hide()
		var shown := not bool(actor.get("hidden", false))
		if previous != (sprite.texture if shown else null):
			if _fades.has(id):
				_fades[id].kill()
				_fades.erase(id)
			sprite.visible = shown
			sprite.self_modulate.a = 1.0
			if shown and fade_seconds > 0:
				sprite.self_modulate.a = 0.0
				var fade := sprite.create_tween()
				_fades[id] = fade
				fade.tween_property(sprite, "self_modulate:a", 1.0, fade_seconds)
				fade.finished.connect(func(): _fades.erase(id))
	_layout()


func _layout() -> void:
	for id in _sprites:
		var image: TextureRect = _sprites[id]
		if image.texture == null:
			continue
		var actor: Dictionary = state.actors[id]
		var canvas := image.texture.get_size()
		var framing := CharacterDatabase.get_character(id).dialogue_height
		var height := minf(size.y * framing, size.x) * float(actor.get("scale", 1.0))
		image.size = canvas * (height / canvas.y)
		image.position = Vector2(size.x * float(actor.get("x", 0.5)) - image.size.x * .5, 12)


func clear() -> void:
	for fade in _fades.values():
		fade.kill()
	_fades.clear()
	for world in _visibility:
		if is_instance_valid(world):
			world.visible = _visibility[world]
	_visibility.clear()
	for sprite in _sprites.values():
		sprite.hide()
		sprite.queue_free()
	_sprites.clear()
	state = {}


func _exit_tree() -> void:
	clear()
