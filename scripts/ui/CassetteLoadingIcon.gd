extends Control

const HUB := preload("res://assets/loading/tape_hub.svg")
const SHELL := preload("res://assets/loading/case_tape.svg")
const HUB_SIZE := Vector2(20, 20)
var _angle := 0.0


func _process(delta: float) -> void:
	if is_visible_in_tree():
		_angle = fmod(_angle + delta * 1.55, TAU)
		queue_redraw()


func _draw() -> void:
	var scale_factor := minf(size.x / 130.0, size.y / 83.0)
	var origin := (size - Vector2(130, 83) * scale_factor) * 0.5
	var zoom := Vector2.ONE * scale_factor
	draw_set_transform(origin, 0.0, zoom)
	draw_texture_rect(SHELL, Rect2(Vector2.ZERO, Vector2(130, 83)), false)
	for x: float in [39, 91]:
		draw_set_transform(origin + Vector2(x, 39) * scale_factor, _angle, zoom)
		draw_texture_rect(HUB, Rect2(-HUB_SIZE * 0.5, HUB_SIZE), false)
