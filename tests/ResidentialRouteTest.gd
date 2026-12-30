extends Node

# Run with --headless --fixed-fps 60 in an isolated user directory.
var player: PlayerController3D


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	var block := preload("res://scenes/world/ResidentialBlock.tscn").instantiate()
	GameManager.set_state(GameManager.GameState.EXPLORATION_3D)
	get_tree().root.add_child(block)
	get_tree().current_scene = block
	player = block.player
	await get_tree().physics_frame
	await get_tree().physics_frame
	var landing: Vector3 = block.SPAWNS.apartment
	var sight := PhysicsRayQueryParameters3D.create(player.camera.global_position, block.HOUSE + Vector3(0,1.5,.3))
	sight.exclude = [player.get_rid()]
	sight.collision_mask = 1
	for offset: float in [-.58,0,.58]:
		sight.to.x = block.HOUSE.x + offset
		if player.get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
			fail("Entrance visible from bus stop")
			return
	if not block.migrate_position(Vector3(3.1,6.275,-22.325),4).is_equal_approx(landing):
		fail("Previous entrance position")
		return
	if not block.migrate_position(Vector3(11.1,6.275,-39.1),2).is_equal_approx(landing):
		fail("Previous layout landing")
		return
	if not block.migrate_position(Vector3(3.1,6.275,-27.1),3).is_equal_approx(landing):
		fail("Previous compact block landing")
		return
	var ramp: Vector3 = block.HOUSE + Vector3(-.91,.78,-block.House.HEAD-1.4)
	if not block.migrate_position(Vector3(-.91,.78,-30.8),3).is_equal_approx(ramp):
		fail("Previous stair flight")
		return
	var shop: float = block.SHOP + block.Store.ENTRY
	for version in [2,3,4]:
		var old_x := 31.0 if version == 2 else -5.3
		var migrated := player.global_transform
		migrated.origin = block.migrate_position(Vector3(old_x,.035,-3),version)
		if not migrated.origin.is_equal_approx(Vector3(shop,.035,-1.15)) or player.test_move(migrated,Vector3.ZERO,null,.001,true):
			fail("Blocked legacy store spawn")
			return
	await walk(block.CROSSING, block.FAR - 1.5)
	await walk(block.CROSSING, 1.55)
	await walk(shop, 1.55)
	await use_door("block:shop")
	await walk(shop, -1.32)
	# Reserve two standing capsules and walk past them with the real controller.
	var occupants: Array[StaticBody3D] = []
	for id in ["Cashier","CoolerCustomer"]:
		var marker := block.get_node("CornerStore/" + id) as Marker3D
		var body := StaticBody3D.new()
		var shape := CollisionShape3D.new()
		var capsule := CapsuleShape3D.new()
		capsule.radius = .35
		capsule.height = 1.8
		shape.shape = capsule
		shape.position.y = .9
		body.add_child(shape)
		marker.add_child(body)
		await get_tree().physics_frame
		var probe := PhysicsShapeQueryParameters3D.new()
		probe.shape = capsule
		probe.transform = shape.global_transform.translated(Vector3.UP*.025)
		probe.exclude = [body.get_rid()]
		if not player.get_world_3d().direct_space_state.intersect_shape(probe).is_empty():
			fail("NPC collision " + id)
			return
		occupants.append(body)
	await walk(shop,-4.85)
	await walk(block.SHOP-1.52,-4.85)
	await walk(block.SHOP-1.52,-1.8)
	await walk(block.SHOP-1.52,-2.85)
	await walk(shop,-2.85)
	for body in occupants:
		body.queue_free()
	await walk(shop, 1.55)
	await walk(0, 1.55)
	var entry: float = block.HOUSE.z
	var door_x: float = block.HOUSE.x
	var court_z: float = entry + block.COURT.y*.5
	await walk(0,court_z)
	sight.from = player.camera.global_position
	sight.to.x = door_x
	if not player.get_world_3d().direct_space_state.intersect_ray(sight).is_empty():
		fail("Entrance hidden inside courtyard")
		return
	await walk(door_x,court_z)
	await walk(door_x, entry + 1.4)
	await use_door("block:entrance")
	var hall: float = entry - block.House.HALL_AXIS
	var turn: float = entry - block.House.TURN - block.House.LANDING*.5
	await walk(door_x, hall)
	for floor_index in 2:
		await walk(door_x-.91, hall)
		await walk(door_x-.91, turn)
		await walk(door_x+.91, turn)
		await walk(door_x+.91, hall)
		if absf(player.position.y - (floor_index + 1)*block.House.FLOOR) > .1:
			fail("Wrong landing")
	await walk(door_x+block.House.NEIGHBOR_X, hall)
	await walk(door_x+block.House.APARTMENT_X, hall)
	await use_door("block:anna_apartment")
	if get_tree().current_scene.scene_file_path != GameManager.SCENE_APARTMENT:
		fail("Apartment transition")
		return
	player = get_tree().current_scene.player
	await use_door("apartment:exit")
	if get_tree().current_scene.scene_file_path != GameManager.SCENE_BLOCK or get_tree().current_scene.player.position.distance_to(landing) > .15:
		fail("Return to third floor")
		return
	var slot := "route_test_%s" % Time.get_ticks_usec()
	if SaveManager.slot_exists(slot) or not SaveManager.save_game(slot, "Residential route test"):
		fail("Cannot create test save")
		return
	var loaded := await SaveManager.load_game(slot)
	if not SaveManager.delete_slot(slot) or not loaded or get_tree().current_scene.player.position.distance_to(landing) > .15:
		fail("Restore third floor")
		return
	print("Residential route passed")
	get_tree().quit()


func walk(x: float, z: float) -> void:
	var goal := Vector3(x,0,z)
	for tick in 600:
		goal.y = player.position.y
		if player.position.distance_to(goal) < .075:
			Input.action_release("move_forward")
			await get_tree().physics_frame
			return
		player.look_at(goal)
		Input.action_press("move_forward")
		await get_tree().physics_frame
	Input.action_release("move_forward")
	fail("Blocked at %s walking to %s" % [player.position, goal])


func use_door(id: String) -> void:
	for door in get_tree().current_scene.find_children("*","Node3D",true,false):
		if not door is Door3D or door.interact_id != id:
			continue
		var target: Vector3 = door._trigger.global_position
		player.look_at(Vector3(target.x,player.position.y,target.z))
		player.head.look_at(target)
		await get_tree().physics_frame
		if player.get_node("Interactor")._resolve_target(true) != door._trigger:
			fail("Cannot aim at " + id)
			return
		print("Reached ", id, " at ", player.position)
		door._trigger.execute_interaction(player)
		await get_tree().create_timer(1.35).timeout
		return
	fail("Missing door " + id)


func fail(message: String) -> void:
	push_error(message)
	get_tree().quit(1)
