extends Node

# Run as a scene with --headless --fixed-fps 60. Only this scene creates ramps.
const Config := preload("res://scripts/exploration/ControllerSettings.gd")
const DevPage := preload("res://scripts/ui/DevController.gd")
var station := preload("res://scenes/world/PoliceStationFloor.tscn").instantiate()
var p: PlayerController3D
var failed := 0
var local_file := "user://controller_test_%s.cfg" % Time.get_ticks_usec()


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		print("FAIL ", what)


func _ready() -> void:
	process_mode = PROCESS_MODE_ALWAYS
	await get_tree().process_frame
	GameSettings.dev_tools_enabled = true
	GameSettings.controller = Config.new(local_file)
	# Keep the runner alive when SaveManager replaces the current scene.
	get_tree().root.add_child(station)
	get_tree().current_scene = station
	p = station.player
	await get_tree().physics_frame
	await get_tree().physics_frame
	_table()
	await _menu()
	await _crouch()
	await _drawers()
	await _camera()
	await _speeds()
	await _doors()
	await _ramps()
	await _save_load()
	print("Controller failures: ", failed)
	get_tree().quit(int(failed > 0))


func _table() -> void:
	var items: Array[AABB] = []
	for child in station.get_children():
		if not child is Node3D or child.position.distance_to(Vector3(6.9,.79,3)) > .4:
			continue
		for mesh: MeshInstance3D in child.find_children("*", "MeshInstance3D", true, false):
			var bounds := mesh.global_transform * mesh.get_aabb()
			print(child.scene_file_path, " ", bounds)
			if child.scene_file_path.ends_with("interview_table.glb"):
				check(absf(bounds.position.y - .03) < .001 and absf(bounds.end.y - .79) < .001, "legs/top")
				check(absf(bounds.size.x - 1.3) < .001 and absf(bounds.size.z - .8) < .001, "footprint")
				for i in mesh.mesh.get_surface_count():
					var points: PackedVector3Array = mesh.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
					var levels := {}
					for point in points:
						levels[roundi((mesh.to_global(point).y - .03) * 1000)] = true
					print("surface mm ", levels.keys().slice(0,20))
			elif child.scene_file_path.ends_with(".glb"):
				check(absf(bounds.position.y - .79) < .001, "prop height")
				for other in items:
					check(not other.intersects(bounds), "prop overlap")
				items.append(bounds)
	check(items.size() == 3, "three props")
	var ray := PhysicsRayQueryParameters3D.create(Vector3(6.9,1,3), Vector3(6.9,0,3))
	var hit := p.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not hit.is_empty() and absf(hit.position.y - .79) < .001, "table collision")
	ray.from = Vector3(6.9,.6,2.5)
	ray.to = Vector3(6.9,.6,3.5)
	check(p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "knee room")
	ray.from.x = 7.463
	ray.to.x = 7.463
	check(not p.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), "leg")


func _menu() -> void:
	p.position = Vector3(0,.001,0)
	MenuController.open_dev_menu()
	var menu := MenuController._dev_menu
	for button: Button in menu.find_children("*", "Button", true, false):
		if button.text == "CTRL_TITLE":
			button.pressed.emit()
	var page: DevPage
	for node in menu.find_children("*", "VBoxContainer", true, false):
		if node is DevPage:
			page = node
	check(page != null and not p.can_process(), "DEV pause")
	var locale := TranslationServer.get_locale()
	for language in ["en","ru"]:
		TranslationServer.set_locale(language)
		page._translate()
		check(page.numbers[0].suffix == ("cm" if language == "en" else "см"), "units")
		check(page.chooser.get_item_text(0).begins_with("ORIGINAL"), "localized preset")
		check(tr("CTRL_CLEAR_HINT") != "CTRL_CLEAR_HINT", "localized calculation")
	TranslationServer.set_locale(locale)
	page._translate()
	for key in Config.PRESETS:
		page.chooser.item_selected.emit(Config.PRESETS.keys().find(key))
		await get_tree().physics_frame
		await get_tree().physics_frame
		check(GameSettings.controller.current == Config.PRESETS[key], key)
		check(is_equal_approx(p.collision.shape.radius, Config.PRESETS[key].x / 200.0), "radius")
		check(is_equal_approx(p.collision.shape.height,1.8) and is_equal_approx(p.collision.position.y,.9), "height")
		check(is_equal_approx(p.head.position.y,1.6) and p.camera.keep_aspect == Camera3D.KEEP_HEIGHT, "eyes")
	page.numbers[0].value = 52
	page._when_applied(page._save)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(GameSettings.controller.preset == "CTRL_CUSTOM" and is_equal_approx(p.collision.shape.radius, .26), "manual diameter")
	var local := Config.new(local_file)
	local.load_local()
	check(local.current == Vector4(52,65,2.4,6) and local.preset == "CTRL_CUSTOM", "local round trip")
	check(local.delete_local() and not FileAccess.file_exists(local_file), "local delete")
	var old_size := get_window().size
	for size in [Vector2i(1280,720),Vector2i(1024,768)]:
		get_window().size = size
		await get_tree().process_frame
		await get_tree().process_frame
		print("resize ", get_viewport().get_visible_rect().size, " ", page.details[1].text)
		check(page.details[1].text.contains("97.1" if size.x == 1280 else "80.7"), "horizontal FOV")
	get_window().size = old_size
	print("panel ", page.size, " ", page.details[0].text, " ", page.details[1].text)
	p.position = Vector3(7.87, .001, 3)
	var before := p.position
	page._preset("CTRL_ORIGINAL")
	page._when_applied(page._save)
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(page.status.text == "CTRL_BLOCKED" and GameSettings.controller.current == Vector4(52,65,2.4,6), "blocked preset")
	check(p.position == before and p.camera.fov == 65, "no displacement")
	check(not FileAccess.file_exists(local_file), "blocked config not saved")
	page.back.emit()
	check(menu._interrogation_button.is_visible_in_tree(), "back to DEV")
	MenuController.close_dev_menu()
	await get_tree().physics_frame
	check(p.can_process() and not get_tree().paused, "resume")
	p.position = Vector3.ZERO
	check(p.apply_controller(Config.ORIGINAL, "CTRL_ORIGINAL"), "restore on floor")
	check(not p.apply_controller(Vector4(51,60,2,6)), "off step")
	for values in [Config.MINIMUM, Config.MAXIMUM]:
		check(p.apply_controller(values), "range endpoints")
		Input.action_press("move_forward")
		Input.action_press("sprint")
		await get_tree().physics_frame
		check(is_equal_approx(Vector2(p.velocity.x,p.velocity.z).length(), values.w), "run speed")
		Input.action_release("move_forward")
		Input.action_release("sprint")


func _toggle_crouch() -> void:
	Input.action_press("crouch")
	await get_tree().physics_frame
	Input.action_release("crouch")
	await get_tree().physics_frame


func _crouch() -> void:
	var start := Vector3(50, 0, 0)
	_box(start, Vector3(8, .2, 8))
	p.position = start
	p.capture_mouse()
	await get_tree().physics_frame
	await _toggle_crouch()
	check(p.head.position.y < Config.EYES and p.head.position.y > Config.CROUCH_EYES, "smooth crouch")
	for tick in 16:
		await get_tree().physics_frame
	check(is_equal_approx(p.head.position.y, Config.CROUCH_EYES), "crouch eyes")
	check(is_equal_approx(p.collision.shape.height, Config.CROUCH_HEIGHT) and absf(p.position.y) < .005, "crouch feet")
	_box(start + Vector3.UP * 1.5, Vector3(2,.2,2))
	await get_tree().physics_frame
	await _toggle_crouch()
	check(p.crouched, "low ceiling")
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await get_tree().physics_frame
	check(is_equal_approx(p.velocity.length(), p.speed * Config.CROUCH_SPEED_FACTOR), "crouch speed")
	Input.action_release("move_forward")
	Input.action_release("sprint")
	p.position = start + Vector3.RIGHT * 2
	await _toggle_crouch()
	for tick in 16:
		await get_tree().physics_frame
	check(not p.crouched and is_equal_approx(p.head.position.y, Config.EYES) and is_equal_approx(p.collision.shape.height, Config.HEIGHT), "stand up")


func _drawers() -> void:
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	p.restore_crouch()
	p.rotation = Vector3.ZERO
	var interactor: PlayerInteractor = station._interactor
	check(station.find_children("Slide", "Node3D", true, false).size() == 6, "only two desks interactive")
	for desk in ["AnnaDesk", "WellerDesk"]:
		for index in range(1, 4):
			var drawer: SlidingDrawer = station.get_node("%s/Frame/Drawer%d/Slide" % [desk, index])
			var start := drawer.global_position
			p.position = Vector3(start.x, .031, start.z + 1.05)
			var item := Interactable3D.new()
			item.interaction_size = Vector3(.08, .05, .08)
			item.position.y = .025
			drawer.contents.add_child(item)
			var initial := item.global_position
			p.head.look_at(start)
			await get_tree().physics_frame
			await get_tree().physics_frame
			check(interactor._focused == drawer and drawer.front.material_overlay != null, "front focus " + str(drawer.get_path()))
			check(not item.can_process(), "closed contents")
			interactor._unhandled_input(click)
			for tick in 24:
				await get_tree().physics_frame
			check(drawer.opened and item.global_position.is_equal_approx(initial + drawer.travel), "slide contents")
			p.position.z = start.z + .62
			p.head.look_at(item.global_position + Vector3(.13, 0, 0))
			check(interactor._resolve_target(true) == null, "tray does not toggle drawer")
			p.head.look_at(item.global_position)
			check(interactor._resolve_target(true) == item, "reach inside %s %d" % [desk, index])
			p.head.look_at(drawer.global_position)
			await get_tree().physics_frame
			await get_tree().physics_frame
			interactor._unhandled_input(click)
			for tick in 24:
				await get_tree().physics_frame
			check(not drawer.opened and item.global_position.is_equal_approx(initial), "return contents")
			p.position.z = start.z - 1.5
			p.head.look_at(start)
			check(interactor._resolve_target(true) == null, "no interaction through desk")
			item.queue_free()
	await _toggle_crouch()
	for tick in 16:
		await get_tree().physics_frame


func _camera() -> void:
	for angle in [75,70,65,60]:
		check(p.apply_controller(Vector4(60,angle,2.4,6)), "FOV")
		for id in ["office","int2_table","anna_computer"]:
			var target: Node3D = station.get_node_or_null("Interact_" + id)
			if id == "office":
				for door in station.get_children():
					if door is Door3D and door.interact_id == "door:office":
						target = door._trigger
			p.position = {"int2_table": Vector3(8.1,.001,3), "anna_computer": Vector3(-8.7,.031,7.9), "office": Vector3(-9,.001,.3)}[id]
			check(not p.test_move(p.global_transform, Vector3.ZERO, null, .0001, true), "clear viewpoint " + id)
			p.look_at(Vector3(target.global_position.x,p.position.y,target.global_position.z))
			p.head.look_at(target.global_position)
			check(station._interactor._resolve_target(true) == target, "aim " + id)
			station._interactor._set_focus(target)
			check(target.is_focused, "focus " + id)
		var pose := p.camera.global_transform
		station._interactor._focused.execute_interaction(p)
		await get_tree().create_timer(.5).timeout
		check(is_equal_approx(p.camera.fov, angle * .68), "zoom")
		station._computer.close()
		await get_tree().create_timer(.5).timeout
		await get_tree().physics_frame
		check(p.camera.fov == angle and p.camera.global_transform.is_equal_approx(pose), "restore camera")
		station.get_node("Interact_int2_table").execute_interaction(p)
		check(GameManager.current_state == GameManager.GameState.DIALOGUE_VN, "table dialogue")
		for line in 20:
			if not is_instance_valid(station._vnbox):
				break
			station._vnbox._advance()
			await get_tree().physics_frame
		check(p.is_physics_processing() and p.camera.fov == angle, "dialogue")
		GameManager.has_case_file = true
		MenuController.open_inventory()
		MenuController._inventory._open_reading()
		check(MenuController._inventory._case_viewer.visible, "case")
		MenuController._inventory._close_reading()
		MenuController.close_inventory()
		MenuController.pause_game()
		MenuController.resume_game()
		check(p.camera.fov == angle and p.can_process(), "menus")
		print("FOV ", angle, " aspect ", get_viewport().get_visible_rect().size)
	p.head.rotation = Vector3.ZERO


func _speeds() -> void:
	var energy := GameManager.player_energy
	p.rotation.y = -PI / 2
	for speed in [4,3,2.4,2,1.6]:
		p.position = Vector3(-14,.001,0)
		check(p.apply_controller(Vector4(80,75,speed,6)), "speed")
		await get_tree().physics_frame
		Input.action_press("move_forward")
		var frames := 0
		var steps := 0
		var last := p._last_step_index
		while p.position.x < 10.5 and frames < 1100:
			await get_tree().physics_frame
			frames += 1
			if last != p._last_step_index:
				steps += 1
				last = p._last_step_index
		var elapsed := frames / 60.0
		print("walk ", speed, " measured ", (p.position.x + 14) / elapsed, " time ", elapsed, " steps ", steps)
		check(absf(elapsed - 24.5 / speed) < .018 and steps == 16, "corridor")
		p.position = Vector3.ZERO
		Input.action_press("move_right")
		for sprint in [false,true,false]:
			if sprint:
				Input.action_press("sprint")
			else:
				Input.action_release("sprint")
			var start := p.position
			await get_tree().physics_frame
			var d := p.position - start
			check(absf(Vector2(d.x,d.z).length() * 60 - (6 if sprint else speed)) < .002, "diagonal/sprint")
		Input.action_release("move_forward")
		Input.action_release("move_right")
		for item in [false,true]:
			p.position = Vector3(8.4,0,3) if item else Vector3(-9,0,0)
			p.rotation.y = PI / 2 if item else PI
			Input.action_press("move_forward")
			var start := p.position
			for tick in ceili(.36 * 60 / speed):
				await get_tree().physics_frame
			Input.action_release("move_forward")
			var error := p.position.distance_to(start) - .36
			check(absf(error) <= speed / 60.0 + .001, "approach")
			if item:
				p.head.look_at(station.get_node("Interact_int2_table").position)
			var target: Interactable3D = station._interactor._resolve_target(true)
			check(target != null and target.prompt_key == ("PROMPT_INT2_TABLE" if item else "PROMPT_DOOR"), "approach focus %s" % target)
			p.head.rotation = Vector3.ZERO
			await get_tree().physics_frame
		p.rotation.y = -PI / 2
	check(energy == GameManager.player_energy, "movement energy")
	check(DiscoveryEventManager.trigger_event("scolfield_narcissism_from_weller"), "discovery")
	check(GameManager.player_energy == energy - 1 and GameManager.has_flag("weller_noticed_narcissism"), "energy and flag")
	check(not NotebookManager.snapshot().is_empty(), "notebook")


func _doors() -> void:
	var doors: Array[Door3D] = []
	for door in station.get_children():
		if door is Door3D and not door.double_leaf:
			doors.append(door)
			door.open()
	await get_tree().create_timer(.6).timeout
	await get_tree().physics_frame
	var previous := {}
	for diameter in [80,60,52]:
		p.position = Vector3.ZERO
		check(p.apply_controller(Vector4(diameter,75,4,6)), "diameter")
		var passed := 0
		var blocked := 0
		for door in doors:
			for side: float in [-1,1]:
				# The far side of the locked exterior door has no walkable landing.
				if door.locked and side < 0:
					continue
				for variant: Vector2 in [Vector2.ZERO,Vector2(5,0),Vector2(10,0),Vector2(0,.05),Vector2(0,-.05)]:
					var dir := door.basis * Vector3(tan(deg_to_rad(variant.x)),0,side)
					p.position = door.to_global(Vector3(variant.y,.001,0)) - dir * .75
					p.look_at(p.position + dir)
					Input.action_press("move_forward")
					for tick in 24:
						await get_tree().physics_frame
					Input.action_release("move_forward")
					var distance := door.to_local(p.position).z * side
					if door.locked:
						check(distance < 0, "locked %s %s %s" % [door.interact_id,side,p.position])
						blocked += int(distance < 0)
					else:
						check(distance > .45, "%s %s %s %s %s" % [diameter,door.interact_id,side,variant,distance])
						passed += int(distance > .45)
		print("doors ", diameter, " passed ", passed, " locked ", blocked)
		check(passed == 90 and blocked == 15, "door counts")
		previous = _grid(previous)
		await _aisles(diameter)


func _aisles(diameter: int) -> void:
	var routes := {
		"office": [Vector3(-9.6,.031,3), Vector3(-9.6,.031,6.4)],
		"lockers": [Vector3(4.3,.001,-2.85), Vector3(4.3,.001,-5.25)],
		"entrance": [Vector3(-19.15,.001,0), Vector3(-13.15,.001,0)],
		"reception": [Vector3(-16.5,.001,2.69), Vector3(-19.1,.001,2.69)],
		"room102": [Vector3(8.1,.001,4.5), Vector3(8.1,.001,2.5)],
	}
	for name_id in routes:
		var route: Array = routes[name_id]
		p.position = route[0]
		if p.test_move(p.global_transform,Vector3.ZERO,null,.0001,true):
			check(false, "aisle start " + name_id)
			continue
		p.look_at(route[1])
		Input.action_press("move_forward")
		var ticks := roundi(p.position.distance_to(route[1]) * 15)
		for tick in ticks:
			await get_tree().physics_frame
		Input.action_release("move_forward")
		print("aisle ", name_id, " ", diameter, " end ", p.position)
		if name_id != "reception" or diameter < 80:
			check(p.position.distance_to(route[1]) < .08, "aisle " + name_id)
		Input.action_press("move_back")
		for tick in ticks:
			await get_tree().physics_frame
			if p.position.distance_to(route[0]) < .05:
				break
		Input.action_release("move_back")
		check(p.position.distance_to(route[0]) < .08, "aisle return " + name_id)


# Flood-fill capsule centers at 10 cm intervals above the carpets. This is a
# lateral clearance diagnostic; thresholds are exercised by the door walks.
func _grid(previous: Dictionary) -> Dictionary:
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = p.collision.shape
	query.exclude = [p.get_rid()]
	query.collision_mask = p.collision_mask
	var space := p.get_world_3d().direct_space_state
	var seen := {Vector2i.ZERO: true}
	var queue: Array[Vector2i] = [Vector2i.ZERO]
	var reachable := {}
	var far := []
	var i := 0
	while i < queue.size():
		var cell := queue[i]
		i += 1
		var pos := Vector3(cell.x * .1, .94, cell.y * .1)
		if pos.x < -20.5 or pos.x > 14 or pos.z < -7 or pos.z > 9.6:
			check(false, "exterior " + str(pos))
			break
		query.transform = Transform3D(Basis.IDENTITY, pos)
		if not space.intersect_shape(query,1).is_empty():
			continue
		reachable[cell] = true
		if not previous.is_empty() and not previous.has(cell):
			var near := false
			for x in range(-4,5):
				for z in range(-4,5):
					if previous.has(cell + Vector2i(x,z)):
						near = true
						break
				if near:
					break
			if not near and far.all(func(other: Vector2i): return other.distance_to(cell) > 9):
				far.append(cell)
		for dir in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
			var next: Vector2i = cell + dir
			if not seen.has(next):
				seen[next] = true
				queue.append(next)
	for cell in [Vector2i(-135,25),Vector2i(-137,-25),Vector2i(145,0)]:
		check(not reachable.has(cell), "locked area")
	for cell in [Vector2i(-96,50),Vector2i(72,-40),Vector2i(-191,0),Vector2i(6,-40),Vector2i(-101,-27),Vector2i(72,50),Vector2i(125,0),Vector2i(-31,30),Vector2i(5,55)]:
		check(reachable.has(cell), "route " + str(cell))
	print("grid ", reachable.size(), " distant new centers (dm) ", far)
	return reachable


func _box(center: Vector3, size: Vector3, angle := 0.0) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	shape.position.y = -.1
	body.add_child(shape)
	body.position = center
	body.rotation.z = angle
	add_child(body)


func _ramps() -> void:
	print("floor ", rad_to_deg(p.floor_max_angle), " snap ", p.floor_snap_length, " margin ", p.safe_margin)
	for degrees in [30,35,40]:
		var a := deg_to_rad(degrees)
		var start := Vector3(40,0,degrees)
		var rise := Vector3(3,3*tan(a),0)
		_box(start - Vector3(1,0,0), Vector3(2,.2,3))
		_box(start + rise / 2, Vector3(rise.length(),.2,3), a)
		_box(start + rise + Vector3(1,0,0), Vector3(2,.2,3))
		await get_tree().physics_frame
		for diameter in [80,60,52]:
			p.position = start - Vector3(1,-.001,0)
			check(p.apply_controller(Vector4(diameter,75,2.4,6)), "ramp shape")
			for side: float in [1,-1]:
				p.rotation.y = -side * PI / 2
				Input.action_press("move_forward")
				var air := 0
				for tick in 200:
					await get_tree().physics_frame
					air += int(not p.is_on_floor())
					if (p.position.x - start.x - 1.5) * side >= 2.5:
						break
				Input.action_release("move_forward")
				print("ramp ", degrees, " ", diameter, " ", side, " air ", air, " end ", p.position - start)
				check(absf(p.position.y - (rise.y if side > 0 else 0.0)) < .01 and p.is_on_floor() and air == 0, "ramp")


func _save_load() -> void:
	p.position = Vector3(2.5,.001,-4)
	station._check_station_spawn(true)
	check(p.position == station.LOBBY_START, "old lobby save")
	p.position = Vector3(-19.15,.001,0)
	p.velocity = Vector3.ZERO
	p.restore_crouch()
	var slot := "controller_test_%s" % Time.get_ticks_usec()
	if SaveManager.slot_exists(slot) or not SaveManager.save_game(slot, "Controller test"):
		check(false, "save")
		return
	var saved := SaveManager._read_slot(slot)
	check(not saved.game_state.has("controller"), "save isolation")
	check(p.apply_controller(Config.PRESETS.CTRL_EXP_B,"CTRL_EXP_B"), "apply before load")
	var loaded := await SaveManager.load_game(slot)
	check(SaveManager.delete_slot(slot), "remove temporary slot")
	station = get_tree().current_scene
	p = station.player
	check(loaded and p.camera.fov == 65 and is_equal_approx(p.collision.shape.radius,.3), "load tuning")
	check(p.crouched and is_equal_approx(p.head.position.y, Config.CROUCH_EYES), "load crouch")
	check(p.position.distance_to(saved.player_position) < .01 and GameManager.has_case_file, "load state")
	check(ObjectiveManager.snapshot_statuses() == saved.objective_statuses, "load objectives")
	check(GameManager.has_flag("weller_noticed_narcissism") and GameManager.player_energy == saved.game_state.player_energy, "load flag and energy")
	check(NotebookManager.snapshot() == saved.game_state.notebook_entries, "load notebook")
	GameSettings.dev_tools_enabled = false
	await get_tree().physics_frame
	await get_tree().physics_frame
	check(GameSettings.controller.current == Config.ORIGINAL and p.camera.fov == 75, "DEV off")
