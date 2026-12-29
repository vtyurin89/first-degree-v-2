extends RefCounted

const HEIGHT := 1.8
const EYES := 1.6
const CROUCH_HEIGHT := 1.1
const CROUCH_EYES := 0.9
const CROUCH_DURATION := 0.22
const CROUCH_SPEED_FACTOR := 0.5
const FILE := "user://dev_controller.cfg"
# Diameter in cm, vertical degrees, walk and sprint in m/s.
const ORIGINAL := Vector4(80, 75, 4, 6)
const MINIMUM := Vector4(40, 55, 1.2, 4)
const MAXIMUM := Vector4(80, 85, 4, 7)
const STEP := Vector4(2, 1, .1, .1)
const PRESETS := {
	"CTRL_ORIGINAL": ORIGINAL,
	"CTRL_COLLISION": Vector4(60, 75, 4, 6),
	"CTRL_CAMERA_A": Vector4(80, 70, 4, 6),
	"CTRL_CAMERA_B": Vector4(80, 65, 4, 6),
	"CTRL_MOVEMENT": Vector4(80, 75, 2.4, 6),
	"CTRL_EXP_A": Vector4(60, 70, 2.4, 6),
	"CTRL_EXP_B": Vector4(60, 65, 2.4, 6),
}

var current := ORIGINAL
var preset := "CTRL_ORIGINAL"
var _path: String


func _init(path := FILE) -> void:
	_path = path


func valid(value: Vector4) -> bool:
	return value.is_finite() and value == value.clamp(MINIMUM, MAXIMUM) and value.is_equal_approx(value.snapped(STEP)) and value.z <= value.w


func load_local() -> void:
	var file := ConfigFile.new()
	if file.load(_path) != OK:
		return
	var value: Variant = file.get_value("controller", "values", ORIGINAL)
	if value is Vector4 and valid(value):
		current = value
		preset = str(file.get_value("controller", "preset", "CTRL_CUSTOM"))
		if PRESETS.get(preset) != current:
			preset = "CTRL_CUSTOM"


func save_local() -> bool:
	var file := ConfigFile.new()
	file.set_value("controller", "values", current)
	file.set_value("controller", "preset", preset)
	return file.save(_path) == OK


func delete_local() -> bool:
	return not FileAccess.file_exists(_path) or DirAccess.remove_absolute(ProjectSettings.globalize_path(_path)) == OK
