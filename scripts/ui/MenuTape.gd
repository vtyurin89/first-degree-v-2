extends RefCounted

const SHADER := preload("res://shaders/tape.gdshader")


static func create(lettering: bool, intensity: float) -> ShaderMaterial:
	var tape := ShaderMaterial.new()
	tape.shader = SHADER
	tape.set_shader_parameter("lettering", lettering)
	tape.set_shader_parameter("intensity", intensity)
	tape.set_shader_parameter("red_tint", UIPalette.VHS_RED)
	tape.set_shader_parameter("blue_tint", UIPalette.VHS_BLUE)
	tape.set_shader_parameter("noise_tint", UIPalette.VHS_NOISE)
	return tape
