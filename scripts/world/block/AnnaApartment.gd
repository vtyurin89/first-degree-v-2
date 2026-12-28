extends "res://scripts/world/block/ResidentialScene.gd"

# Metres. Threshold at the origin, courtyard to -Z, private rooms to +X.
# 12 x 7.5 m inside the perimeter. Keep furniture at its original scale.
const H := 2.7
const LIVING_OFFSET := Vector3(0,0,-1.7)
const ENTRY := Vector3(0, .035, -1.05)
const SOFA_VIEW := Vector3(0, .87, -5.16) + LIVING_OFFSET


func _ready() -> void:
	if GameManager.arrival.is_empty():
		GameManager.set_state(GameManager.GameState.EXPLORATION_3D)
	_night()
	$WorldEnvironment.environment.fog_enabled = false
	_shell()
	_living()
	_kitchen()
	_bedroom()
	_bath()
	bake()
	player.position = ENTRY
	player.rotation.y = 0
	_hud()
	var view := Marker3D.new()
	view.name = "SofaView"
	view.position = SOFA_VIEW
	view.rotation.y = PI
	add_child(view)
	SaveManager.load_completed.connect(_check_spawn)


func _check_spawn(success: bool) -> void:
	if not success:
		return
	var probe := player.global_transform
	probe.origin.y += .06
	if player.position.y < -.5 or player.test_move(probe, Vector3.ZERO, null, .001, true):
		player.position = ENTRY


func _shell() -> void:
	var room := zone("Shell")
	box(room, Vector3(3,-.1,-3.75), Vector3(12,.2,7.5), P.WOOD, true)
	for i in range(1, 48):
		box(room, Vector3(-3+i*.25,.001,-3.75), Vector3(.005,.002,7.5), P.WOOD_DARK)
	box(room, Vector3(3,H+.08,-3.75), Vector3(12.24,.16,7.74), P.CEILING_TILE, true)
	for x in [-3.06, 9.06]:
		box(room, Vector3(x,H/2,-3.75), Vector3(.12,H,7.74), P.FADED_BEIGE, true)
	box(room, Vector3(3,H/2,-7.56), Vector3(12,H,.12), P.WALL_LOWER, true)
	box(room, Vector3(7,H/2,.06), Vector3(4,H,.12), P.WALL_MAIN, true)
	box(room, Vector3(7,H/2,-2.5), Vector3(4,H,.12), P.WALL_MAIN, true)
	_opening(room, -3, 5, 0)
	var exit := doorway(room, "apartment:exit", Vector3.ZERO, GameManager.travel)
	exit.rotation.y = PI
	exit._trigger.prompt_key = "PROMPT_EXIT_APARTMENT"
	var bath := zone("BathDoor", Vector3(5,0,-1.35), -HALF)
	_opening(bath, -1.15, 1.35, 0)
	doorway(bath, "apartment:BathDoor", Vector3.ZERO)
	# Swing towards the living room, clear of the foot of the bed.
	var bedroom := zone("BedroomDoor", Vector3(5,0,-4.75), HALF)
	_opening(bedroom, -2.25, 2.75, 0)
	doorway(bedroom, "apartment:BedroomDoor", Vector3.ZERO)
	for x in [0, 7]:
		var window := zone("Window", Vector3(x,0,-7.48))
		box(window, Vector3(0,1.62,0), Vector3(2.35,1.45,.04), P.WINDOW_NIGHT)
		for i in 12:
			box(window, Vector3(0,2.32-i*.118,.05), Vector3(2.4,.042,.05), P.CURTAIN_BLIND)
		for dx in [-1.2,0,1.2]:
			box(window, Vector3(dx,1.62,.04), Vector3(.055,1.5,.09), P.WOOD_DARK)
		box(window, Vector3(0,.88,.08), Vector3(2.54,.06,.17), P.WOOD_LIGHT)
		lamp(window, Vector3(0,1.9,.42), P.LIGHT_DAYLIGHT, .85, 3.8, true)


func _opening(root: StaticBody3D, left: float, right: float, center: float) -> void:
	for span in [Vector2(left,center-DOOR_W/2), Vector2(center+DOOR_W/2,right)]:
		box(root, Vector3((span.x+span.y)/2,H/2,0), Vector3(span.y-span.x,H,.12), P.WALL_MAIN, true)
	box(root, Vector3(center,(H+DOOR_H)/2,0), Vector3(DOOR_W,H-DOOR_H,.12), P.WALL_MAIN, true)


func _living() -> void:
	var room := zone("Living", LIVING_OFFSET)
	box(room, Vector3(0,.005,-4), Vector3(2.7,.01,2.8), P.BURGUNDY)
	box(room, Vector3(0,.23,-5.19), Vector3(2.18,.46,.94), P.FABRIC_SOFA, true)
	box(room, Vector3(0,.66,-5.56), Vector3(2.18,.48,.2), P.FABRIC_SOFA, true)
	for side in [-1,1]:
		box(room, Vector3(side,.56,-5.15), Vector3(.18,.24,.85), P.FABRIC_SOFA, true)
	box(room, Vector3(-.42,.5,-5.1), Vector3(.86,.08,.75), P.GRIME_GREEN)
	box(room, Vector3(.56,.55,-5.19), Vector3(.52,.17,.39), P.PAPER_SHADE)
	box(room, Vector3(0,.215,-3.72), Vector3(1.26,.43,.62), P.WOOD_DARK, true)
	box(room, Vector3(-.48,.57,-3.75), Vector3(.09,.27,.09), P.BRANDY)
	box(room, Vector3(.35,.46,-3.68), Vector3(.18,.06,.18), P.METAL)
	box(room, Vector3(1.36,.72,-5.28), Vector3(.045,1.44,.045), P.METAL_DARK, true)
	box(room, Vector3(1.36,1.5,-5.28), Vector3(.38,.31,.38), P.EMISSION_WARM, false, Vector3.ZERO, true)
	lamp(room, Vector3(1.36,1.29,-5.18), P.LIGHT_WARM, 1.3, 4.6, true)
	box(room, Vector3(-2.67,.27,-3.95), Vector3(.62,.54,1.07), P.WOOD_DARK, true)
	box(room, Vector3(-2.67,.84,-3.95), Vector3(.55,.6,.84), P.PLASTIC_DARK, true)
	box(room, Vector3(-2.39,.85,-3.95), Vector3(.02,.45,.67), P.SCREEN_OFF)
	var desk := zone("Investigation", Vector3(-1,0,-.65))
	box(desk, Vector3(-1.65,.37,-1.84), Vector3(.67,.74,1.56), P.WOOD_DARK, true)
	box(desk, Vector3(-1.17,.24,-1.84), Vector3(.44,.48,.46), P.WOOD_LIGHT, true)
	for i in 32:
		var pos := Vector3(-1.98,1.04+(i%4)*.33+.07*sin(i),-.66-floori(i/4.0)*.39+.06*cos(i))
		box(desk, pos, Vector3(.012,.29,.24), P.PAPER_AGED if i%3 else P.COLD_GREY, false, Vector3(.17*sin(i),0,0))
	box(desk, Vector3(-1.95,1.64,-2), Vector3(.02,.68,.86), P.CASE_FILE_TAN)
	lamp(desk, Vector3(-1.54,1.26,-1.35), P.LIGHT_DESK, 1.1, 3.4, true)


func _kitchen() -> void:
	var room := zone("Kitchen", Vector3(1.5,0,0))
	box(room, Vector3(1.55,.005,-1.78), Vector3(3.76,.01,3.44), P.FLOOR_TILE)
	box(room, Vector3(1.28,.93,-.47), Vector3(.72,1.86,.75), P.CERAMIC, true)
	box(room, Vector3(1.28,1.32,-.85), Vector3(.72,.025,.02), P.METAL)
	box(room, Vector3(2.51,.45,-.4), Vector3(1.71,.9,.65), P.PLASTIC_BEIGE, true)
	box(room, Vector3(2.51,.92,-.4), Vector3(1.74,.05,.69), P.METAL_LIGHT)
	box(room, Vector3(2.14,.95,-.41), Vector3(.54,.02,.39), P.STEEL)
	for i in 3:
		box(room, Vector3(1.96+i*.56,1.97,-.26), Vector3(.54,.7,.4), P.PLASTIC_BEIGE_DARK, true)
	box(room, Vector3(1,.37,-2.65), Vector3(.87,.74,.66), P.WOOD_LIGHT, true)
	for x in [.36,1.64]:
		box(room, Vector3(x,.23,-2.65), Vector3(.36,.46,.4), P.WOOD_DARK, true)
	lamp(room, Vector3(1.5,2.31,-1.75), P.STAIR_BULB, 1.15, 4, true)


func _bedroom() -> void:
	var room := zone("Bedroom")
	box(room, Vector3(7,.27,-6.46), Vector3(1.53,.54,2), P.PAPER_SHADE, true)
	for x in [6.62,7.37]:
		box(room, Vector3(x,.62,-7.06), Vector3(.62,.16,.38), P.CERAMIC)
	box(room, Vector3(7.35,1.15,-2.8), Vector3(2.16,2.3,.46), P.WOOD_DARK, true)
	for i in 2:
		box(room, Vector3(6.81+i*1.08,1.15,-3.05), Vector3(1.06,2.26,.04), P.DOOR_WOOD)
	lamp(room, Vector3(8.15,1.1,-6.84), P.LIGHT_WARM, .83, 3.6, true)


func _bath() -> void:
	var room := zone("Bathroom")
	box(room, Vector3(7,.005,-1.25), Vector3(3.88,.01,2.36), P.FLOOR_TILE_ALT)
	box(room, Vector3(8.48,.28,-1.25), Vector3(.78,.56,1.85), P.CERAMIC, true)
	box(room, Vector3(8.48,.565,-1.25), Vector3(.63,.01,1.65), P.METAL_LIGHT)
	box(room, Vector3(7,.43,-.33), Vector3(.78,.86,.52), P.CERAMIC, true)
	box(room, Vector3(7,1.55,-.09), Vector3(.76,.82,.04), P.STEEL)
	box(room, Vector3(7.2,.23,-2.08), Vector3(.48,.46,.64), P.CERAMIC, true)
	lamp(room, Vector3(6.87,2.23,-.61), P.LIGHT_FLUORESCENT, 1.1, 3.8, true)
