extends "res://scripts/world/block/BlockKit.gd"

const STOREYS := 3
const FLOOR := 3.12
const VEST := 3.0
const VEST_WIDTH := 2.6
const HALL := 2.75
const HALL_WIDTH := 6.8
const FLIGHT := 1.45
const RUN := 2.8
const STEPS := 9
const LANDING := 1.85
const GAP := .16
const AXIS := (FLIGHT + GAP) / 2
const HALF_WIDTH := FLIGHT + GAP / 2
const HEAD := VEST + HALL
const TURN := HEAD + RUN
const BACK := TURN + LANDING
const APARTMENT := "block:anna_apartment"
const APARTMENT_X := 1.55
signal apartment_requested(id: String)


func _ready() -> void:
	_entrance()
	_shaft()
	for level in STOREYS:
		_hall(level)
		if level < STOREYS-1:
			_stairs(level)
	bake()


func _entrance() -> void:
	var vestibule := zone("Vestibule")
	var span := (VEST_WIDTH-DOOR_W)*.5
	for side in [-1,1]:
		box(vestibule,Vector3(side*(DOOR_W+span)*.5,1.3,0),Vector3(span,2.6,.18),P.DARK_BRICK,true)
		box(vestibule,Vector3(side*(VEST_WIDTH+.16)*.5,1.3,-VEST*.5),Vector3(.16,2.6,VEST),P.WALL_LOWER,true)
		box(vestibule,Vector3(side*1.1,1.27,-VEST),Vector3(.4,2.54,.17),P.WALL_DARK,true)
	box(vestibule,Vector3(0,2.36,0),Vector3(DOOR_W,.42,.18),P.DARK_BRICK,true)
	box(vestibule,Vector3(0,2.6,-VEST*.5),Vector3(VEST_WIDTH,.2,VEST),P.CONCRETE,true)
	box(vestibule,Vector3(0,-.1,-VEST*.5),Vector3(VEST_WIDTH,.2,VEST),P.FLOOR_TILE,true)
	box(vestibule,Vector3(0,2.34,-VEST),Vector3(1.8,.35,.18),P.WALL_TRIM,true)
	box(vestibule,Vector3(0,2.44,-1.7),Vector3(.48,.07,.21),P.STAIR_BULB,false,Vector3.ZERO,true)
	lamp(vestibule,Vector3(0,2.26,-1.7),P.STAIR_BULB,.57,2.8)
	var entry := zone("Entry")
	box(entry,Vector3(0,2.74,.47),Vector3(2.98,.18,1.18),P.CONCRETE)
	box(entry,Vector3(0,2.58,.55),Vector3(.45,.13,.23),P.SODIUM,false,Vector3.ZERO,true)
	lamp(entry,Vector3(0,2.35,.68),P.SODIUM,2.45,5.8,true)
	doorway(entry,"block:entrance",Vector3.ZERO)


func _hall(level: int) -> void:
	var floor_root := zone("Floor%d" % (level+1), Vector3.UP*level*FLOOR)
	var z := -VEST-HALL*.5
	box(floor_root,Vector3(0,-.1,z),Vector3(HALL_WIDTH,.2,HALL),P.FLOOR_TILE,true)
	var side_width := HALL_WIDTH*.5-HALF_WIDTH
	for side in [-1,1]:
		box(floor_root,Vector3(side*(HALL_WIDTH+.16)*.5,FLOOR*.5,z),Vector3(.16,FLOOR,HALL),P.WALL_MAIN,true)
		box(floor_root,Vector3(side*(HALL_WIDTH-.015)*.5,.54,z),Vector3(.03,1.08,HALL),P.GRIME_GREEN)
		box(floor_root,Vector3(side*(HALF_WIDTH+side_width*.5),FLOOR*.5,-HEAD-.08),Vector3(side_width,FLOOR,.16),P.WALL_LOWER,true)
		closed_door(floor_root,Vector3(side*(HALF_WIDTH+side_width*.5),0,-HEAD))
		if level == 0:
			var w := (HALL_WIDTH-VEST_WIDTH)*.5
			box(floor_root,Vector3(side*(VEST_WIDTH+w)*.5,FLOOR*.5,-VEST+.08),Vector3(w,FLOOR,.16),P.WALL_MAIN,true)
	if level == 0:
		for i in 5:
			for j in 3:
				var pos := Vector3(-HALL_WIDTH*.5+.09,1+j*.28,z-.8+i*.4)
				box(floor_root,pos,Vector3(.18,.26,.38),P.METAL_LIGHT)
				box(floor_root,pos+Vector3(.095,.04,0),Vector3(.02,.036,.27),P.METAL_DARK)
		solid(floor_root,Vector3(-HALL_WIDTH*.5+.09,1.25,z),Vector3(.18,1,2))
	else:
		box(floor_root,Vector3(0,FLOOR*.5,-VEST+.14),Vector3(HALL_WIDTH+.32,FLOOR,.28),P.WALL_MAIN,true)
		closed_door(floor_root,Vector3(-1.5,0,-VEST+.06),PI)
		if level == STOREYS-1:
			var apartment := zone("Apartment",Vector3(APARTMENT_X,0,-VEST),PI,floor_root)
			var door := doorway(apartment,APARTMENT,Vector3.ZERO,apartment_requested.emit)
			door._trigger.prompt_key = "PROMPT_APARTMENT"
			_guard(floor_root,-AXIS,-HEAD,FLIGHT)
		else:
			closed_door(floor_root,Vector3(APARTMENT_X,0,-VEST+.06),PI)
	if level == STOREYS-1:
		box(floor_root,Vector3(0,FLOOR-.1,z),Vector3(HALL_WIDTH,.2,HALL),P.CONCRETE,true)
	var ceiling := Vector3(.4,FLOOR-.28,z)
	box(floor_root,ceiling,Vector3(.32,.12,.32),P.STAIR_BULB,false,Vector3.ZERO,true)
	lamp(floor_root,ceiling-Vector3.UP*.2,P.STAIR_BULB,1.05 if level!=1 else .72,4.25,true)
	sign_label(floor_root,Vector3(1.73,1.62,-HEAD+.02),str(level+1),.34,P.FADED_BEIGE)


func _shaft() -> void:
	var shaft := zone("Stairwell")
	var h := STOREYS*FLOOR
	for side in [-1,1]:
		box(shaft,Vector3(side*(HALF_WIDTH+.09),h*.5,-(BACK+HEAD)*.5),Vector3(.18,h,BACK-HEAD),P.WALL_DARK,true)
	box(shaft,Vector3(0,h*.5,-BACK-.09),Vector3(HALF_WIDTH*2,h,.18),P.WALL_MAIN,true)
	box(shaft,Vector3(0,h-.1,-(BACK+HEAD)*.5),Vector3(HALF_WIDTH*2,.2,BACK-HEAD),P.CONCRETE,true)
	# A continuous guard between runs, with an open view through the balusters.
	solid(shaft,Vector3(0,h*.5,-HEAD-RUN*.5),Vector3(GAP,h,RUN))
	box(shaft,Vector3(AXIS,1.32,-HEAD-.1),Vector3(FLIGHT,2.64,.2),P.WALL_LOWER,true)
	closed_door(shaft, Vector3(AXIS,0,-HEAD),0,P.GRIME_GREEN)


func _guard(root: StaticBody3D, x: float, z: float, span: float) -> void:
	box(root,Vector3(x,1,z),Vector3(span,.07,.075),P.WOOD_DARK)
	for i in 9:
		box(root,Vector3(x+span*(i/8.0-.5),.5,z),Vector3(.035,1,.035),P.METAL_DARK)
	solid(root,Vector3(x,.57,z),Vector3(span,1.14,.075))


func _stairs(level: int) -> void:
	var y := level*FLOOR
	var mid := zone("Landing%d" % (level+1),Vector3(0,y+FLOOR*.5,-TURN-LANDING*.5))
	box(mid,Vector3(0,-.1,0),Vector3(HALF_WIDTH*2,.2,LANDING),P.CONCRETE,true)
	box(mid,Vector3(0,1.5,-LANDING*.5+.04),Vector3(1.2,1.5,.08),P.METAL_DARK)
	for side in [-1,1]:
		box(mid,Vector3(side*.274,1.5,-LANDING*.5+.09),Vector3(.49,1.34,.035),P.WINDOW_NIGHT)
	box(mid,Vector3(-1.43,2.12,0),Vector3(.2,.27,.2),P.STAIR_BULB,false,Vector3.ZERO,true)
	lamp(mid,Vector3(-1.1,2.07,0),P.STAIR_BULB,.94,3.9,true)
	_flight(zone("Up%d" % level,Vector3(-AXIS,y,-HEAD)))
	_flight(zone("Return%d" % level,Vector3(AXIS,y+FLOOR*.5,-TURN),PI))


func _flight(root: StaticBody3D) -> void:
	var rise := FLOOR*.5
	var slope := atan2(rise,RUN)
	var length := Vector2(rise,RUN).length()
	var center := Vector3(0,rise*.5,-RUN*.5)
	var tilt := Vector3.RIGHT*slope
	var normal := Vector3.UP.rotated(Vector3.RIGHT,slope)
	# Top face joins both flat landings exactly; treads carry no collision.
	solid(root,center-normal*.09,Vector3(FLIGHT,.18,length),tilt)
	box(root,center-normal*.17,Vector3(FLIGHT,.14,length),P.CONCRETE,false,tilt)
	for i in STEPS:
		var pos := Vector3(0,rise*(i+1)/STEPS,-RUN*(i+.5)/STEPS)
		box(root,pos-Vector3.UP*.112,Vector3(FLIGHT,.224,RUN/STEPS),P.FLOOR_TILE)
		box(root,pos+Vector3(0,-.012,RUN/STEPS*.5),Vector3(FLIGHT,.025,.042),P.METAL_LIGHT)
		box(root,pos+Vector3(FLIGHT*.47,.48,0),Vector3(.036,.99,.036),P.METAL_DARK)
	box(root,center+Vector3(FLIGHT*.47,1.04,0),Vector3(.075,.08,length),P.WOOD_DARK,false,tilt)
