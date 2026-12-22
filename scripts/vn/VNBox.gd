extends DialogueUI
class_name VNBox


func _init() -> void:
	interrogation_mode = false


func enter_world_dialogue(player: PlayerController3D, billboards: Dictionary, restore_control: bool, release: Callable, on_finish: Callable) -> void:
	bind_billboards(billboards)
	GameManager.set_state(GameManager.GameState.DIALOGUE_VN)
	player.release_mouse()
	player.set_physics_process(false)
	var cleanup := func():
		release.call()
		if GameManager.current_state == GameManager.GameState.DIALOGUE_VN and is_instance_valid(player) and player.is_inside_tree():
			GameManager.set_state(GameManager.GameState.EXPLORATION_3D)
			if restore_control:
				player.set_physics_process(true)
				player.capture_mouse()
	tree_exiting.connect(cleanup, CONNECT_ONE_SHOT)
	finished.connect(func():
		tree_exiting.disconnect(cleanup)
		cleanup.call()
		queue_free()
		if not interrupted and on_finish.is_valid():
			on_finish.call()
	, CONNECT_ONE_SHOT)
