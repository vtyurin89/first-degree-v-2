extends TextureRect
class_name PortraitAnimationPlayer

signal frame_changed(index: int)
signal animation_finished

var clip: PortraitAnimation
var frame := 0
var speed := 1.0
var paused := false
var looping := false
var _elapsed := 0.0


func _init() -> void:
	expand_mode = EXPAND_IGNORE_SIZE
	stretch_mode = STRETCH_SCALE
	texture_filter = TEXTURE_FILTER_LINEAR


func _ready() -> void:
	# Godot enables _process when the node enters the tree, after _init.
	set_process(clip != null)


func play(animation: PortraitAnimation, repeat := false) -> void:
	stop()
	if animation == null or animation.frames.is_empty():
		return
	clip = animation
	looping = repeat or clip.loop
	paused = false
	material = clip.material
	seek(0)
	set_process(true)


func seek(index: int) -> void:
	if clip == null or index < 0 or index >= clip.frames.size():
		return
	frame = index
	_elapsed = 0.0
	texture = clip.frames[index].texture
	frame_changed.emit(index)


func stop() -> void:
	set_process(false)
	texture = null
	material = null
	clip = null


func _process(delta: float) -> void:
	if clip == null:
		set_process(false)
		return
	if paused: return
	_elapsed += delta * speed
	var duration := maxf(clip.frames[frame].duration, 0.01)
	if _elapsed < duration: return
	var remainder := _elapsed - duration
	if frame + 1 == clip.frames.size() and not looping:
		set_process(false)
		if not clip.hold_last_frame: stop()
		animation_finished.emit()
		return
	seek((frame + 1) % clip.frames.size())
	_elapsed = remainder
