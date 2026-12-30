extends "res://scripts/world/block/BlockKit.gd"

const STOREYS := 3
const FLOOR := 3.12
const VEST := 3.4
const VEST_WIDTH := 2.6
const OPENING := 1.65
const HALL := 1.85
const HALL_AXIS := VEST + HALL*.5
# The apartment faces the yard. Its entrance is 3 m from the east wall.
const APARTMENT_X := 3.1
const NEIGHBOR_X := APARTMENT_X - 12.3
const WEST := NEIGHBOR_X - 1.6
const EAST := APARTMENT_X + 2.1
const HALL_WIDTH := EAST - WEST
const HALL_CENTER := (WEST + EAST) * .5
const FLIGHT := 1.65
const RUN := 2.8
const STEPS := 9
const LANDING := 2.15
const GAP := .16
const AXIS := (FLIGHT + GAP) / 2
const HALF_WIDTH := FLIGHT + GAP / 2
const HEAD := VEST + HALL
const TURN := HEAD + RUN
const BACK := TURN + LANDING
const APARTMENT := "block:anna_apartment"
signal apartment_requested(id: String)


func _ready() -> void:
	_finishes()
	_entrance()
	_shaft()
	for level in STOREYS:
		_hall(level)
		if level < STOREYS-1:
			_stairs(level)
	bake()


func _finishes() -> void:
	# World projection keeps the grout aligned through doorways and across slabs.
	var tile := material(P.FLOOR_TILE)
	tile.albedo_color = Color.WHITE
	tile.uv1_triplanar = true
	tile.uv1_world_triplanar = true
	tile.uv1_scale = Vector3.ONE / 2.4
	tile.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var diffuse := Image.create(384,384,false,Image.FORMAT_RGB8)
	var finish := Image.create(384,384,false,Image.FORMAT_L8)
	var wear := FastNoiseLite.new()
	wear.seed = 52
	wear.frequency = .021
	var stains := wear.get_seamless_image(384,384)
	var rng := RandomNumberGenerator.new()
	rng.seed = 104
	# Sixteen 15 cm tiles per repeat, with dulled edges and recessed dark grout.
	for row in 16:
		for col in 16:
			var clay := Color("775240").lerp(Color("906d54"),rng.randf())
			var gloss := rng.randf_range(.57,.76)
			for v in 24:
				for u in 24:
					var edge := mini(mini(u,v),mini(23-u,23-v))
					var patina := stains.get_pixel(col*24+u,row*24+v).r - .5
					var shade := rng.randf_range(.93,1.04) + patina*.29
					var color := clay * shade
					var rough := gloss - patina*.45
					if u == 0 or v == 0:
						color = Color("453b32") * shade
						rough = .98
					elif edge <= 1:
						color *= .92
						rough = .81
					diffuse.set_pixel(col*24+u,row*24+v,color)
					finish.set_pixel(col*24+u,row*24+v,Color(rough,rough,rough))
	diffuse.generate_mipmaps()
	finish.generate_mipmaps()
	tile.albedo_texture = ImageTexture.create_from_image(diffuse)
	tile.roughness = 1.0
	tile.roughness_texture = ImageTexture.create_from_image(finish)

	var texture := ImageTexture.create_from_image(surface_grain(21,.024,.035))
	for color: Color in [P.WALL_MAIN,P.WALL_LOWER,P.WALL_DARK,P.GRIME_GREEN,P.CONCRETE,P.DOOR_WOOD]:
		var paint := material(color)
		paint.albedo_color = color.lightened(.05)
		paint.albedo_texture = texture
		paint.uv1_triplanar = true
		paint.uv1_world_triplanar = true
		paint.uv1_scale = Vector3(.36,.22,.36)
		if color == P.DOOR_WOOD:
			paint.uv1_scale = Vector3(2.8,.31,2.8)
		paint.roughness = .72 if color == P.GRIME_GREEN else .95


func _tiled_floor(root: StaticBody3D, center: Vector3, width: float, depth: float) -> void:
	# Only the walking surface is tiled. The underside stays a concrete ceiling.
	solid(root,center,Vector3(width,.2,depth))
	box(root,center-Vector3.UP*.009,Vector3(width,.182,depth),P.CONCRETE)
	box(root,center+Vector3.UP*.091,Vector3(width,.018,depth),P.FLOOR_TILE)


func _entrance() -> void:
	var vestibule := zone("Vestibule")
	var span := (VEST_WIDTH-DOOR_W)*.5
	var jamb := (VEST_WIDTH-OPENING)*.5
	for side in [-1,1]:
		box(vestibule,Vector3(side*(DOOR_W+span)*.5,1.3,0),Vector3(span,2.6,.18),P.DARK_BRICK,true)
		box(vestibule,Vector3(side*(VEST_WIDTH+.16)*.5,1.3,-VEST*.5),Vector3(.16,2.6,VEST),P.WALL_LOWER,true)
		box(vestibule,Vector3(side*(OPENING+jamb)*.5,1.25,-VEST),Vector3(jamb,2.5,.17),P.WALL_DARK,true)
	box(vestibule,Vector3(0,2.36,0),Vector3(DOOR_W,.42,.18),P.DARK_BRICK,true)
	box(vestibule,Vector3(0,2.6,-VEST*.5),Vector3(VEST_WIDTH,.2,VEST),P.CONCRETE,true)
	_tiled_floor(vestibule,Vector3(0,-.1,-VEST*.5),VEST_WIDTH,VEST)
	box(vestibule,Vector3(0,2.34,-VEST),Vector3(OPENING,.35,.18),P.WALL_TRIM,true)
	box(vestibule,Vector3(0,(2.5+FLOOR)*.5,-VEST+.09),Vector3(VEST_WIDTH,FLOOR-2.5,.18),P.WALL_MAIN,true)
	var center := Vector3(0,2.44,-VEST*.5)
	box(vestibule,center,Vector3(.48,.07,.21),P.STAIR_BULB,false,Vector3.ZERO,true)
	lamp(vestibule,center-Vector3.UP*.18,P.STAIR_BULB,1.1,3.4)
	# Inset tile border, clear of the inward door swing.
	for side: float in [-1,1]:
		box(vestibule,Vector3(side*(VEST_WIDTH*.5-.16),.002,-VEST*.5),Vector3(.07,.004,VEST),P.COAL)
		box(vestibule,Vector3(side*(VEST_WIDTH*.5-.02),.075,-VEST*.5),Vector3(.04,.15,VEST),P.WALL_TRIM)
	for z: float in [-.16,-VEST+.16]:
		box(vestibule,Vector3(0,.002,z),Vector3(VEST_WIDTH-.39,.004,.07),P.COAL)
	# Ten mailboxes for two ground-floor units and four on each upper floor.
	var bank := Vector3(-VEST_WIDTH*.5+.08,1.3,-2.29)
	box(vestibule,bank,Vector3(.16,.65,1.76),P.STEEL,true)
	for i in 5:
		for j in 2:
			var pos := bank + Vector3(.09,(j-.5)*.31,(i-2)*.345)
			box(vestibule,pos,Vector3(.025,.29,.326),P.METAL_LIGHT)
			box(vestibule,pos+Vector3(.016,.06,0),Vector3(.012,.028,.24),P.COAL)
			box(vestibule,pos+Vector3(.016,-.045,0),Vector3(.012,.044,.115),P.PAPER_AGED)
	var entry := zone("Entry")
	box(entry,Vector3(0,2.74,.47),Vector3(2.98,.18,1.18),P.CONCRETE)
	box(entry,Vector3(0,2.58,.55),Vector3(.45,.13,.23),P.SODIUM,false,Vector3.ZERO,true)
	lamp(entry,Vector3(0,2.35,.68),P.SODIUM,2.45,5.8,true)
	doorway(entry,"block:entrance",Vector3.ZERO)


func _hall(level: int) -> void:
	var floor_root := zone("Floor%d" % (level+1), Vector3.UP*level*FLOOR)
	var z := -HALL_AXIS
	_tiled_floor(floor_root,Vector3(HALL_CENTER,-.1,z),HALL_WIDTH,HALL)
	for side: float in [-1,1]:
		var end_x := WEST if side < 0 else EAST
		box(floor_root,Vector3(end_x+side*.08,FLOOR*.5,z),Vector3(.16,FLOOR,HALL),P.WALL_MAIN,true)
		box(floor_root,Vector3(end_x-side*.015,.54,z),Vector3(.03,1.08,HALL),P.GRIME_GREEN)
		for y in [.065,1.08]:
			box(floor_root,Vector3(end_x-side*.035,y,z),Vector3(.04,.13 if y < 1 else .04,HALL),P.WALL_TRIM)
		var width := absf(end_x)-HALF_WIDTH
		var rear_x := side*(HALF_WIDTH+width*.5)
		box(floor_root,Vector3(rear_x,FLOOR*.5,-HEAD-.08),Vector3(width,FLOOR,.16),P.WALL_LOWER,true)
		closed_door(floor_root,Vector3(rear_x,0,-HEAD))
		if level == 0:
			var w := absf(end_x)-VEST_WIDTH*.5
			box(floor_root,Vector3(side*(VEST_WIDTH+w)*.5,FLOOR*.5,-VEST+.08),Vector3(w,FLOOR,.16),P.WALL_MAIN,true)
	if level > 0:
		box(floor_root,Vector3(HALL_CENTER,FLOOR*.5,-VEST+.14),Vector3(HALL_WIDTH+.32,FLOOR,.28),P.WALL_MAIN,true)
		closed_door(floor_root,Vector3(NEIGHBOR_X,0,-VEST),PI)
		if level == STOREYS-1:
			var apartment := zone("Apartment",Vector3(APARTMENT_X,0,-VEST-.055),PI,floor_root)
			var door := doorway(apartment,APARTMENT,Vector3.ZERO,apartment_requested.emit)
			door._trigger.prompt_key = "PROMPT_APARTMENT"
			_guard(floor_root,-AXIS,-HEAD,FLIGHT)
		else:
			closed_door(floor_root,Vector3(APARTMENT_X,0,-VEST),PI)
	if level == STOREYS-1:
		box(floor_root,Vector3(HALL_CENTER,FLOOR-.1,z),Vector3(HALL_WIDTH,.2,HALL),P.CONCRETE,true)
	# Keep the central landing open. Continue the dado along both corridor arms.
	for side: float in [-1,1]:
		var end := absf(WEST if side < 0 else EAST)
		for rear in [false,true]:
			var start := HALF_WIDTH if rear else (VEST_WIDTH*.5 if level == 0 else 0.0)
			var face := -HEAD if rear else -VEST
			var inset := 1.0 if rear else -1.0
			var length := end-start
			var x := side*(start+length*.5)
			box(floor_root,Vector3(x,.54,face+inset*.009),Vector3(length,1.08,.018),P.GRIME_GREEN)
			for y in [.065,1.08]:
				box(floor_root,Vector3(x,y,face+inset*.022),Vector3(length,.13 if y < 1 else .04,.04),P.WALL_TRIM)
	for x in [-8.8,-4.3,0.0,3.85]:
		var ceiling := Vector3(x,FLOOR-.28,z)
		box(floor_root,ceiling,Vector3(.32,.12,.32),P.STAIR_BULB,false,Vector3.ZERO,true)
		lamp(floor_root,ceiling-Vector3.UP*.2,P.STAIR_BULB,.84 if level!=1 else .7,4.15,x==0.0)
	sign_label(floor_root,Vector3(HALF_WIDTH+.4,1.62,-HEAD+.02),str(level+1),.34,P.FADED_BEIGE)



func _shaft() -> void:
	var shaft := zone("Stairwell")
	var h := STOREYS*FLOOR
	for side in [-1,1]:
		box(shaft,Vector3(side*(HALF_WIDTH+.09),h*.5,-(BACK+HEAD)*.5),Vector3(.18,h,BACK-HEAD),P.WALL_DARK,true)
	box(shaft,Vector3(0,h*.5,-BACK-.09),Vector3(HALF_WIDTH*2,h,.18),P.WALL_MAIN,true)
	box(shaft,Vector3(0,h-.1,-(BACK+HEAD)*.5),Vector3(HALF_WIDTH*2,.2,BACK-HEAD),P.CONCRETE,true)
	# A continuous guard between runs, with an open view through the balusters.
	solid(shaft,Vector3(0,h*.5,-HEAD-RUN*.5),Vector3(GAP,h,RUN))
	# Continue the hall floor beneath both runs up to the solid half-landing.
	_tiled_floor(shaft,Vector3(0,-.1,-HEAD-RUN*.5),HALF_WIDTH*2,RUN)
	var base_height := FLOOR*.5-.2
	box(shaft,Vector3(0,base_height*.5,-TURN-LANDING*.5),Vector3(HALF_WIDTH*2,base_height,LANDING),P.CONCRETE,true)


func _guard(root: StaticBody3D, x: float, z: float, span: float) -> void:
	box(root,Vector3(x,1,z),Vector3(span,.07,.075),P.WOOD_DARK)
	for i in 9:
		box(root,Vector3(x+span*(i/8.0-.5),.5,z),Vector3(.035,1,.035),P.METAL_DARK)
	solid(root,Vector3(x,.57,z),Vector3(span,1.14,.075))


func _stairs(level: int) -> void:
	var y := level*FLOOR
	var mid := zone("Landing%d" % (level+1),Vector3(0,y+FLOOR*.5,-TURN-LANDING*.5))
	_tiled_floor(mid,Vector3(0,-.1,0),HALF_WIDTH*2,LANDING)
	for side in [-1,1]:
		var x: float = side*(HALF_WIDTH-.01)
		box(mid,Vector3(x,.54,0),Vector3(.02,1.08,LANDING),P.GRIME_GREEN)
		box(mid,Vector3(x-side*.015,.065,0),Vector3(.03,.13,LANDING),P.WALL_TRIM)
	box(mid,Vector3(0,.54,-LANDING*.5+.01),Vector3(HALF_WIDTH*2,1.08,.02),P.GRIME_GREEN)
	box(mid,Vector3(0,.065,-LANDING*.5+.025),Vector3(HALF_WIDTH*2,.13,.03),P.WALL_TRIM)
	box(mid,Vector3(0,1.5,-LANDING*.5+.04),Vector3(1.2,1.5,.08),P.METAL_DARK)
	for side in [-1,1]:
		box(mid,Vector3(side*.274,1.5,-LANDING*.5+.09),Vector3(.49,1.34,.035),P.WINDOW_NIGHT)
	box(mid,Vector3(-HALF_WIDTH+.1,2.12,0),Vector3(.2,.27,.2),P.STAIR_BULB,false,Vector3.ZERO,true)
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
		box(root,pos-Vector3.UP*.112,Vector3(FLIGHT,.224,RUN/STEPS),P.CONCRETE)
		box(root,pos+Vector3(0,-.012,RUN/STEPS*.5),Vector3(FLIGHT,.025,.042),P.METAL_LIGHT)
		box(root,pos+Vector3(FLIGHT*.47,.48,0),Vector3(.036,.99,.036),P.METAL_DARK)
	box(root,center+Vector3(FLIGHT*.47,1.04,0),Vector3(.075,.08,length),P.WOOD_DARK,false,tilt)
