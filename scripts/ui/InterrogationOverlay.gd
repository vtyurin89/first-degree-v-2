extends ColorRect


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	position = Vector2(1245, 401)
	size = Vector2(160, 400)
	var effect := ShaderMaterial.new()
	effect.shader = preload("res://shaders/ember.gdshader")
	effect.set_shader_parameter("smoke", UIPalette.MENU_SMOKE)
	effect.set_shader_parameter("ember", UIPalette.MENU_EMBER)
	material = effect
