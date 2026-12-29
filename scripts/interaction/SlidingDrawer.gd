extends Interactable3D
class_name SlidingDrawer

# Place under the moving assembly alongside Front, Tray and Contents.
# Travel is relative to the assembly's closed pose, in its local axes.
@export var travel := Vector3(0, 0, .38)
@export var duration := .32
@export var front: MeshInstance3D
@export var contents: Node3D

var opened := false
var _assembly: Node3D
var _closed: Vector3
var _motion: Tween


func _ready() -> void:
	_assembly = get_parent_node_3d()
	transform = front.transform
	_closed = _assembly.position
	allow_primary_click = true
	highlight_enabled = true
	prompt_key = "PROMPT_DRAWER_OPEN"
	contents.process_mode = PROCESS_MODE_DISABLED
	var volume := InteractionVolume.new()
	_add_surface(volume, front)
	add_child(volume)
	super._ready()


func _find_highlight_meshes() -> Array[MeshInstance3D]:
	return [front]


func execute_interaction(_player) -> void:
	if _motion != null and _motion.is_running():
		return
	opened = not opened
	prompt_key = "PROMPT_DRAWER_CLOSE" if opened else "PROMPT_DRAWER_OPEN"
	contents.process_mode = PROCESS_MODE_DISABLED
	var target := _closed + _assembly.basis * travel if opened else _closed
	_motion = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	_motion.tween_property(_assembly, "position", target, duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	if opened:
		_motion.tween_callback(func(): contents.process_mode = PROCESS_MODE_INHERIT)


# Non-interactive surfaces stop the interaction ray without blocking the player.
static func block_ray(mesh: MeshInstance3D) -> void:
	var blocker := Area3D.new()
	blocker.collision_layer = InteractionVolume.INTERACTION_LAYER
	blocker.collision_mask = 0
	blocker.monitoring = false
	_add_surface(blocker, mesh)
	mesh.add_child(blocker)


static func _add_surface(area: Area3D, mesh: MeshInstance3D) -> void:
	var surface := CollisionShape3D.new()
	surface.shape = mesh.mesh.create_trimesh_shape()
	area.add_child(surface)
