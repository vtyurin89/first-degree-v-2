extends "res://scripts/world/block/BlockKit.gd"

const PLASTER := Color("a69a80")
const OAK := Color("4e3024")
const BRASS := Color("a47c4b")
const IRON := Color("66584b")
const RUST := Color("79462f")
const BULB := Color("ffcd8e")
const FROSTED_GLASS := Color("536477")
const GLASS := Color("efd5a2")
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
var _shade := SphereMesh.new()
var _mount := CylinderMesh.new()
var _section := CapsuleMesh.new()
var _wheel := TorusMesh.new()
var _leaf_materials := {}
static var _timber_maps: Array[Texture2D] = []


static func contains_view(pos: Vector3) -> bool:
	if pos.y < 0 or pos.y >= STOREYS*FLOOR:
		return false
	var depth := -pos.z
	if depth < VEST:
		return depth > .3 and absf(pos.x) < VEST_WIDTH*.5 and pos.y < FLOOR
	if depth <= HEAD:
		return pos.x >= WEST and pos.x <= EAST
	return depth <= BACK and absf(pos.x) <= HALF_WIDTH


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
	_section.height = 1
	_section.radius = .08
	_section.radial_segments = 12
	_section.rings = 4
	_wheel.inner_radius = .36
	_wheel.outer_radius = .5
	_wheel.rings = 20
	_wheel.ring_segments = 8
	material(BRASS).metallic = .64
	material(BRASS).roughness = .35
	material(P.CHROME).metallic = .52
	material(P.CHROME).roughness = .32
	_shade.radius = .17
	_shade.height = .23
	_shade.radial_segments = 20
	_shade.rings = 8
	_shade.material = material(GLASS,true)
	material(GLASS,true).emission_energy_multiplier = .78
	_mount.top_radius = .2
	_mount.bottom_radius = .18
	_mount.height = .055
	_mount.radial_segments = 20
	_mount.material = material(P.DARK_BROWN)
	# World projection keeps the grout aligned through doorways and across slabs.
	var tile := material(P.FLOOR_TILE)
	tile.albedo_color = Color.WHITE
	tile.uv1_triplanar = true
	tile.uv1_world_triplanar = true
	tile.uv1_scale = Vector3.ONE / 2.4
	tile.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var diffuse := Image.create(384,384,false,Image.FORMAT_RGB8)
	var finish := Image.create(384,384,false,Image.FORMAT_L8)
	var grout := Image.create(384,384,false,Image.FORMAT_RGB8)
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
			var gloss := rng.randf_range(.43,.67)
			var chip := rng.randf() < .12
			for v in 24:
				for u in 24:
					var edge := mini(mini(u,v),mini(24-u,24-v))
					var patina := stains.get_pixel(col*24+u,row*24+v).r - .5
					var shade := rng.randf_range(.93,1.04) + patina*.29
					var color := clay * shade
					var rough := gloss - patina*.45
					var slope := Vector3(0,0,1)
					if edge == 0 or (chip and u+v < 4):
						color = Color("453b32") * shade
						rough = .98
					elif edge <= 1:
						color *= .92
						rough = .81
						slope.x = -.52 if u==1 else (.52 if u==23 else 0.0)
						slope.y = .52 if v==1 else (-.52 if v==23 else 0.0)
					var n := slope.normalized()*.5+Vector3.ONE*.5
					grout.set_pixel(col*24+u,row*24+v,Color(n.x,n.y,n.z))
					diffuse.set_pixel(col*24+u,row*24+v,color)
					finish.set_pixel(col*24+u,row*24+v,Color(rough,rough,rough))
	diffuse.generate_mipmaps()
	finish.generate_mipmaps()
	grout.generate_mipmaps()
	tile.normal_enabled = true
	tile.normal_texture = ImageTexture.create_from_image(grout)
	tile.normal_scale = .68
	tile.albedo_texture = ImageTexture.create_from_image(diffuse)
	tile.roughness = 1.0
	tile.roughness_texture = ImageTexture.create_from_image(finish)

	var grain := surface_grain(21,.024,.035)
	var texture := ImageTexture.create_from_image(grain)
	material(GLASS,true).albedo_texture = texture
	material(GLASS,true).emission_texture = texture
	for color: Color in [P.CONCRETE,IRON,P.METAL_LIGHT]:
		var paint := material(color)
		paint.albedo_color = color
		paint.albedo_texture = texture
		paint.uv1_triplanar = true
		paint.uv1_world_triplanar = true
		paint.uv1_scale = Vector3(.36,.22,.36)
		paint.roughness = .95
		paint.roughness_texture = texture
	material(IRON).metallic = .28
	material(IRON).roughness = .72
	material(P.METAL_LIGHT).roughness = .58
	material(P.METAL_LIGHT).metallic = .38
	var plate := material(P.METAL_LIGHT).duplicate() as StandardMaterial3D
	plate.uv1_world_triplanar = false
	plate.uv1_scale = Vector3(1.3,14,1.3)
	_leaf_materials[P.METAL_LIGHT] = plate
	_plaster_finish()
	_wood_finish()
	var size := grain.get_width()
	var relief := Image.create(size,size,false,Image.FORMAT_RGB8)
	for y in size:
		for x in size:
			var dx := grain.get_pixel((x+1)%size,y).r-grain.get_pixel(posmod(x-1,size),y).r
			var dy := grain.get_pixel(x,(y+1)%size).r-grain.get_pixel(x,posmod(y-1,size)).r
			var n := Vector3(-dx,dy,.42).normalized()*.5+Vector3.ONE*.5
			relief.set_pixel(x,y,Color(n.x,n.y,n.z))
	relief.generate_mipmaps()
	var normal_map := ImageTexture.create_from_image(relief)

	var frosted := material(FROSTED_GLASS)
	frosted.roughness = .58
	frosted.normal_enabled = true
	frosted.normal_texture = normal_map
	frosted.normal_scale = .27
	frosted.albedo_texture = texture
	frosted.emission_enabled = true
	frosted.emission = FROSTED_GLASS
	frosted.emission_energy_multiplier = .18
	for color: Color in [PLASTER,P.CONCRETE,IRON]:
		var finish_mat := material(color)
		finish_mat.normal_enabled = true
		finish_mat.normal_texture = normal_map
		finish_mat.normal_scale = .22 if color == PLASTER else .18


func _plaster_finish() -> void:
	# Keep the paint uniform at corridor distance. Only grazing light reveals the grain.
	var plaster := material(PLASTER)
	plaster.albedo_color = PLASTER.darkened(.12)
	plaster.roughness = .92
	plaster.uv1_triplanar = true
	plaster.uv1_world_triplanar = true
	plaster.uv1_scale = Vector3.ONE*1.8


func _wood_finish() -> void:
	if _timber_maps.is_empty():
		_build_timber_maps()
	for color: Color in [OAK,P.WOOD]:
		var wood := material(color)
		wood.uv1_triplanar = true
		wood.uv1_world_triplanar = true
		wood.uv1_scale = Vector3(.88,.42,.88)
		wood.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		wood.albedo_texture = _timber_maps[0]
		wood.roughness_texture = _timber_maps[1]
		wood.roughness = 1
		wood.normal_enabled = true
		wood.normal_texture = _timber_maps[2]
		wood.normal_scale = .4
		var local := wood.duplicate() as StandardMaterial3D
		local.uv1_world_triplanar = false
		_leaf_materials[color] = local


func _build_timber_maps() -> void:
	# Periodic grain lines bend around knots, with a finer layer of open pores.
	const SIZE := 512
	var tint := Image.create(SIZE,SIZE,false,Image.FORMAT_RGB8)
	var rough := Image.create(SIZE,SIZE,false,Image.FORMAT_L8)
	var relief := Image.create(SIZE,SIZE,false,Image.FORMAT_RGB8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 712
	for y in SIZE:
		var v := TAU*y/SIZE
		var bend := .52*sin(v)+.16*sin(3*v)
		var knot := exp(-32*(1-cos(v-2.3)))
		for x in SIZE:
			var u := TAU*x/SIZE
			var warp := bend*sin(3*u+v)+knot*sin(5*u)*1.7
			var phase := 39*u+warp+sin(7*u+v)*.6
			var pore := pow(.5+.5*sin(phase*3),5)
			var fibre := .5+.5*sin(phase)
			var wear := rng.randf_range(-.05,.05)
			var tone := .92+.07*sin(6*u)+.09*fibre-.21*pore+wear
			tint.set_pixel(x,y,Color(tone,tone-.04*pore,tone-.07*pore))
			var gloss := .39+.19*pore+.13*fibre+wear
			rough.set_pixel(x,y,Color(gloss,gloss,gloss))
			relief.set_pixel(x,y,Color(.5+.12*cos(phase*3)+wear,.5+wear,1))
	for map: Image in [tint,rough,relief]:
		map.generate_mipmaps()
		_timber_maps.append(ImageTexture.create_from_image(map))


func _rail(root: StaticBody3D, a: Vector3, b: Vector3) -> void:
	_rod(root,a,b,.078,OAK)
	for tip: Vector3 in [a,b]:
		_batch(root,_round,material(OAK),tip,Vector3.ONE*.078,Vector3.ZERO)


func _baluster(root: StaticBody3D, foot: Vector3, height: float) -> void:
	_rod(root,foot,foot+Vector3.UP*height,.031,P.METAL_DARK)
	_rod(root,foot,foot+Vector3.UP*.028,.074,P.STEEL)
	_rod(root,foot+Vector3.UP*.024,foot+Vector3.UP*.083,.045,P.METAL_DARK)
	_rod(root,foot+Vector3.UP*(height-.084),foot+Vector3.UP*(height-.024),.044,P.STEEL)


func _fixture(root: StaticBody3D, ceiling: Vector3, energy: float, shadows := false) -> void:
	for mesh: Mesh in [_mount,_shade]:
		var part := MeshInstance3D.new()
		part.mesh = mesh
		part.position = ceiling-Vector3.UP*(.0275 if mesh==_mount else .045)
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(part)
	_batch(root,_round,material(BRASS),ceiling-Vector3.UP*.162,Vector3(.04,.026,.04),Vector3.ZERO)
	var light := lamp(root,ceiling-Vector3.UP*.34,BULB,energy,3.85,shadows)
	light.light_size = .09
	light.omni_attenuation = 1.42


func _conduit(root: StaticBody3D, base: Vector3) -> void:
	_rod(root,base+Vector3(0,1.28,.022),base+Vector3(0,2.92,.022),.025,P.PLASTIC_BEIGE)
	for y: float in [1.49,2.56]:
		box(root,base+Vector3(0,y,.025),Vector3(.057,.024,.05),P.METAL)
	box(root,base+Vector3(0,1.28,.042),Vector3(.115,.16,.084),P.PLASTIC_BEIGE)
	for dy: float in [-.055,.055]:
		box(root,base+Vector3(0,1.28+dy,.086),Vector3(.012,.012,.006),P.STEEL)


func _casing(root: StaticBody3D, origin: Vector3, depth: float, offset := .55) -> void:
	for side: float in [-1,1]:
		var jamb := origin+Vector3(side*offset,1.09,depth)
		box(root,jamb,Vector3(.1,2.18,.04),OAK)
		box(root,jamb+Vector3(side*.03,0,0),Vector3(.022,2.18,.061),P.WOOD)
	box(root,origin+Vector3(0,2.2,depth),Vector3(offset*2+.13,.095,.064),OAK)


func _hardware_part(root: Node3D, mesh: Mesh, pos: Vector3, size: Vector3, color: Color, rotation := Vector3.ZERO) -> void:
	if root is StaticBody3D:
		_batch(root,mesh,material(color),pos,size,rotation)
		return
	# Interactive door parts must follow the hinge and receive its highlight.
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.material_override = material(color)
	part.transform = Transform3D(Basis.from_euler(rotation)*Basis.from_scale(size),pos)
	root.add_child(part)


func _hardware(root: Node3D, center: Vector3, side: float, offset: float) -> void:
	var outward := Vector3.BACK*side
	var plate := center+Vector3(side*offset,1,0)+outward*.009
	var across := Vector3.RIGHT*HALF
	_hardware_part(root,_cube,plate,Vector3(.07,.216,.019),BRASS)
	_hardware_part(root,_tube,plate+outward*.024,Vector3(.052,.038,.052),BRASS,across)
	_hardware_part(root,_round,plate+outward*.058,Vector3(.073,.073,.065),BRASS)
	var lock := plate-Vector3.UP*.066
	_hardware_part(root,_tube,lock+outward*.013,Vector3(.032,.012,.032),P.DARK_BROWN,across)
	_hardware_part(root,_cube,lock+outward*.02,Vector3(.005,.021,.003),P.BLACK)
	for y: float in [-.094,.094]:
		_hardware_part(root,_round,plate+Vector3.UP*y+outward*.01,Vector3(.009,.009,.005),P.STEEL)
	var eye := center+Vector3.UP*1.54
	_hardware_part(root,_tube,eye+outward*.01,Vector3(.043,.024,.043),BRASS,across)
	_hardware_part(root,_tube,eye+outward*.023,Vector3(.024,.005,.024),P.BLACK,across)
	for y: float in [.24,1.06,1.89]:
		var hinge := center+Vector3(-side*.495,y,0)
		_hardware_part(root,_tube,hinge,Vector3(.024,.115,.024),BRASS)
		_hardware_part(root,_tube,hinge,Vector3(.027,.036,.027),P.DARK_BROWN)


func _leaf_panel(leaf: Node3D, pos: Vector3, size: Vector3, color := OAK) -> void:
	# Local triplanar coordinates need actual dimensions, not a scaled unit cube.
	var panel := BoxMesh.new()
	panel.size = size
	var piece := MeshInstance3D.new()
	piece.mesh = panel
	piece.position = pos
	piece.material_override = _leaf_materials[color]
	leaf.add_child(piece)


func _apartment_leaf() -> Node3D:
	var leaf := Node3D.new()
	_leaf_panel(leaf,Vector3(.5,1.075,0),Vector3(1,2.15,.06))
	_leaf_panel(leaf,Vector3(.5,1.075,.033),Vector3(.71,1.81,.01),P.WOOD)
	for x: float in [.15,.85]:
		_leaf_panel(leaf,Vector3(x,1.075,.045),Vector3(.025,1.83,.022))
	for y: float in [.175,1.975]:
		_leaf_panel(leaf,Vector3(.5,y,.045),Vector3(.69,.025,.022))
	_hardware(leaf,Vector3(.5,0,.03),1,.41)
	return leaf


func _entrance_leaf() -> Node3D:
	var leaf := Node3D.new()
	# The entrance faces PI, so local -Z is the courtyard side.
	for x: float in [.085,.915]:
		_leaf_panel(leaf,Vector3(x,1.075,0),Vector3(.17,2.15,.06))
	_leaf_panel(leaf,Vector3(.5,2.055,0),Vector3(.66,.19,.06))
	_leaf_panel(leaf,Vector3(.5,.55,0),Vector3(.66,1.1,.06))
	leaf_part(leaf,Vector3(.5,1.53,0),Vector3(.66,.86,.022),FROSTED_GLASS)
	_leaf_panel(leaf,Vector3(.5,1.53,0),Vector3(.034,.86,.049))
	_leaf_panel(leaf,Vector3(.5,1.53,0),Vector3(.66,.034,.051))
	for side: float in [-1,1]:
		for x: float in [.17,.83]:
			_leaf_panel(leaf,Vector3(x,1.53,.029*side),Vector3(.04,.9,.032))
		for y: float in [1.1,1.96]:
			_leaf_panel(leaf,Vector3(.5,y,.029*side),Vector3(.62,.04,.032))
		for x: float in [.337,.663]:
			_leaf_panel(leaf,Vector3(x,.64,.034*side),Vector3(.29,.61,.016),P.WOOD)
			_leaf_panel(leaf,Vector3(x,.64,.044*side),Vector3(.245,.56,.014))
		_leaf_panel(leaf,Vector3(.5,.14,.034*side),Vector3(.94,.18,.009),P.METAL_LIGHT)
		for x: float in [.06,.5,.94]:
			for y: float in [.08,.2]:
				_hardware_part(leaf,_round,Vector3(x,y,.039*side),Vector3(.012,.014,.005),P.STEEL)
		var plate := Vector3(.91,1.01,.038*side)
		leaf_part(leaf,plate,Vector3(.084,.41,.016),BRASS)
		_hardware_part(leaf,_tube,plate+Vector3(0,-.148,.017*side),Vector3(.044,.021,.05),P.STEEL,Vector3.RIGHT*HALF)
		leaf_part(leaf,plate+Vector3(0,-.148,.029*side),Vector3(.006,.026,.004),P.BLACK)
		for dy: float in [-.066,.142]:
			_hardware_part(leaf,_tube,plate+Vector3(0,dy,.043*side),Vector3(.026,.08,.03),BRASS,Vector3.RIGHT*HALF)
		_hardware_part(leaf,_tube,plate+Vector3(0,.038,.082*side),Vector3(.029,.238,.034),BRASS)
	for y: float in [.2,1.04,1.93]:
		_hardware_part(leaf,_tube,Vector3(.007,y,.033),Vector3(.024,.135,.028),P.STEEL)
	return leaf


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
		box(vestibule,Vector3(side*(VEST_WIDTH+.16)*.5,1.3,-VEST*.5),Vector3(.16,2.6,VEST),PLASTER,true)
		box(vestibule,Vector3(side*(OPENING+jamb)*.5,1.25,-VEST),Vector3(jamb,2.5,.17),PLASTER,true)
	box(vestibule,Vector3(0,2.36,0),Vector3(DOOR_W,.42,.18),P.DARK_BRICK,true)
	box(vestibule,Vector3(0,2.6,-VEST*.5),Vector3(VEST_WIDTH,.2,VEST),P.CONCRETE,true)
	_tiled_floor(vestibule,Vector3(0,-.1,-VEST*.5),VEST_WIDTH,VEST)
	box(vestibule,Vector3(0,2.34,-VEST),Vector3(OPENING,.35,.18),OAK,true)
	box(vestibule,Vector3(0,(2.5+FLOOR)*.5,-VEST+.09),Vector3(VEST_WIDTH,FLOOR-2.5,.18),PLASTER,true)
	_fixture(vestibule,Vector3(0,2.5,-VEST*.5),.62)
	# Inset tile border, clear of the inward door swing.
	for side: float in [-1,1]:
		box(vestibule,Vector3(side*(VEST_WIDTH*.5-.16),.002,-VEST*.5),Vector3(.07,.004,VEST),P.COAL)
		box(vestibule,Vector3(side*(VEST_WIDTH*.5-.02),.075,-VEST*.5),Vector3(.04,.15,VEST),OAK)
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
			var lock := pos+Vector3(.013,-.045,.115)
			_rod(vestibule,lock,lock+Vector3.RIGHT*.019,.039,P.CHROME)
			box(vestibule,lock+Vector3.RIGHT*.02,Vector3(.003,.022,.005),P.COAL)
			for y: float in [-.083,.083]:
				var pin := pos+Vector3(.012,y,-.158)
				_rod(vestibule,pin-Vector3.UP*.029,pin+Vector3.UP*.029,.014,P.STEEL)
			if (i+j)%3 == 0:
				box(vestibule,pos+Vector3(.015,-.096,-.07),Vector3(.004,.04,.083),P.FADED_BEIGE,false,Vector3(.13,0,0))
			if i == 1+j*2:
				box(vestibule,pos+Vector3(.053,.028,0),Vector3(.105,.005,.19),P.PAPER,false,Vector3(0,.08,-.65))
	_notice_board(vestibule)
	var entry := zone("Entry")
	box(entry,Vector3(0,2.74,.47),Vector3(2.98,.18,1.18),P.CONCRETE)
	box(entry,Vector3(0,2.58,.55),Vector3(.45,.13,.23),P.SODIUM,false,Vector3.ZERO,true)
	lamp(entry,Vector3(0,2.35,.68),P.SODIUM,1.35,4.6,true)
	doorway(entry,"block:entrance",Vector3.ZERO,Callable(),_entrance_leaf())
	for side: float in [-1,1]:
		_casing(entry,Vector3.ZERO,.14*side,DOOR_W*.5+.05)


func _notice_board(root: StaticBody3D) -> void:
	var center := Vector3(VEST_WIDTH*.5-.035,1.46,-2.25)
	box(root,center,Vector3(.07,.93,1.54),OAK)
	box(root,center+Vector3.LEFT*.038,Vector3(.012,.85,1.46),P.CORK)
	for i in 7:
		var pos := center+Vector3(-.048,(.18 if i<4 else -.18),-.54+(i%4)*.35)
		var tilt := Vector3(sin(i*4.0)*.11,0,0)
		var frame := Basis.from_euler(tilt)
		box(root,pos,Vector3(.006,.31,.23),P.PAPER if i%3 else P.PAPER_AGED,false,tilt)
		box(root,pos+frame*Vector3(-.008,.132,0),Vector3(.014,.018,.018),P.BURGUNDY)
		for line in 6:
			var offset := Vector3(-.005,.085-line*.033,.01 if line%3 else 0.0)
			box(root,pos+frame*offset,Vector3(.003,.019 if line==0 else .006,.17 if line%3 else .124),P.METAL,false,tilt)
	# Torn remnants and exposed pins on the empty corner.
	for side: float in [-1,1]:
		var pin := center+Vector3(-.048,-.05,.51+side*.09)
		box(root,pin,Vector3(.006,.067,.045),P.PAPER_SHADE,false,Vector3(side*.28,0,0))
		box(root,pin+Vector3.LEFT*.007,Vector3(.014,.018,.018),P.COAL)


func _neighbor_door(root: StaticBody3D, x: float, rear: bool, mat: Color) -> void:
	var face := -HEAD if rear else -VEST
	var side := 1.0 if rear else -1.0
	var inset := face-side*.12
	closed_door(root,Vector3(x,0,inset),0.0 if rear else PI,OAK,false)
	_casing(root,Vector3(x,0,face),0)
	for dx: float in [-.22,.22]:
		for y: float in [.51,1.54]:
			var panel := Vector3(x+dx,y,inset+side*.105)
			box(root,panel,Vector3(.38,.8,.012),OAK)
			box(root,panel+Vector3.BACK*side*.008,Vector3(.33,.74,.01),P.WOOD)
	_hardware(root,Vector3(x,0,inset+side*.1),side,.37)
	box(root,Vector3(x+.64*side,1.28,face+side*.025),Vector3(.075,.13,.05),P.PLASTIC_BEIGE)
	box(root,Vector3(x+.64*side,1.28,face+side*.056),Vector3(.04,.04,.015),P.COAL)
	var rug := Vector3(x,.006,face+side*.4)
	box(root,rug,Vector3(.87,.012,.47),P.COAL)
	box(root,rug+Vector3.UP*.007,Vector3(.8,.004,.4),mat)


func _unit_number(root: StaticBody3D, x: float, rear: bool, number: int) -> void:
	var side := 1.0 if rear else -1.0
	var wall := -HEAD if rear else -VEST
	var center := Vector3(x+.84*side,1.56,wall+.016*side)
	box(root,center,Vector3(.254,.125,.032),BRASS)
	box(root,center+Vector3.BACK*.018*side,Vector3(.24,.112,.006),P.COAL)
	for dx: float in [-.107,.107]:
		_batch(root,_round,material(BRASS),center+Vector3(dx,0,.022*side),Vector3(.011,.011,.007),Vector3.ZERO)
	sign_label(root,center+Vector3.BACK*.024*side,str(number),.085,P.PAPER,0.0 if rear else PI)


func _occluder(root: Node3D, center: Vector3, size: Vector3) -> void:
	var shape := BoxOccluder3D.new()
	shape.size = size-Vector3.ONE*.01
	var blocker := OccluderInstance3D.new()
	blocker.occluder = shape
	blocker.position = center
	root.add_child(blocker)


func _hall_wall(root: StaticBody3D, left: float, right: float, rear: bool, door_x: float, anna := false) -> void:
	var face := -HEAD if rear else -VEST
	var side := 1.0 if rear else -1.0
	var depth := .16 if rear else .28
	var z := face-side*depth*.5
	var half := DOOR_W*.5+.04 if anna else .55
	# A thin continuous backing seals the recess without blocking the door trigger.
	var back := Vector3((left+right)*.5,FLOOR*.5,face-side*(depth-.012))
	var size := Vector3(right-left,FLOOR,.024)
	solid(root,back,size)
	box(root,Vector3(door_x,1.08,back.z),Vector3(half*2,2.16,.023),P.COAL)
	_occluder(root,back,size)
	var lintel := FLOOR-2.16
	box(root,Vector3(door_x,FLOOR-lintel*.5,z),Vector3(half*2,lintel,depth),PLASTER,true)
	for span: Vector2 in [Vector2(left,door_x-half),Vector2(door_x+half,right)]:
		var width := span.y-span.x
		var x := (span.x+span.y)*.5
		box(root,Vector3(x,FLOOR*.5,z),Vector3(width,FLOOR,depth),PLASTER,true)
		_baseboard(root,x,width,face,side)


func _baseboard(root: StaticBody3D, x: float, width: float, face: float, side: float) -> void:
	for y in [.07,.148]:
		box(root,Vector3(x,y,face+side*(.012 if y < .1 else .008)),Vector3(width,.14 if y < .1 else .024,.024),OAK)


func _hall(level: int) -> void:
	var floor_root := zone("Floor%d" % (level+1), Vector3.UP*level*FLOOR)
	var first := (level+1)*100+1
	var z := -HALL_AXIS
	_tiled_floor(floor_root,Vector3(HALL_CENTER,-.1,z),HALL_WIDTH,HALL)
	_occluder(floor_root,Vector3(HALL_CENTER,-.1,z),Vector3(HALL_WIDTH,.2,HALL))
	for side: float in [-1,1]:
		var end_x := WEST if side < 0 else EAST
		box(floor_root,Vector3(end_x+side*.08,FLOOR*.5,z),Vector3(.16,FLOOR,HALL),PLASTER,true)
		_occluder(floor_root,Vector3(end_x+side*.08,FLOOR*.5,z),Vector3(.16,FLOOR,HALL))
		for y in [.07,.148]:
			box(floor_root,Vector3(end_x-side*(.022 if y < .1 else .016),y,z),Vector3(.04,.14 if y < .1 else .024,HALL),OAK)
		var width := absf(end_x)-HALF_WIDTH
		var rear_x := side*(HALF_WIDTH+width*.5)
		_hall_wall(floor_root,rear_x-width*.5,rear_x+width*.5,true,rear_x)
		_neighbor_door(floor_root,rear_x,true,P.CARPET_OFFICE if level==1 else P.WOOD_LIGHT)
		_unit_number(floor_root,rear_x,true,first if side<0 else first+1)
		if level == 0:
			var w := absf(end_x)-VEST_WIDTH*.5
			box(floor_root,Vector3(side*(VEST_WIDTH+w)*.5,FLOOR*.5,-VEST+.08),Vector3(w,FLOOR,.16),PLASTER,true)
			_baseboard(floor_root,side*(VEST_WIDTH+w)*.5,w,-VEST,-1)
	if level > 0:
		_hall_wall(floor_root,WEST-.16,0,false,NEIGHBOR_X)
		_hall_wall(floor_root,0,EAST+.16,false,APARTMENT_X,level==STOREYS-1)
		_neighbor_door(floor_root,NEIGHBOR_X,false,P.FLAG_NAVY)
		_unit_number(floor_root,NEIGHBOR_X,false,first+2)
		_unit_number(floor_root,APARTMENT_X,false,first+3)
		if level == STOREYS-1:
			var apartment := zone("Apartment",Vector3(APARTMENT_X,0,-VEST+.055),PI,floor_root)
			var door := doorway(apartment,APARTMENT,Vector3.ZERO,apartment_requested.emit,_apartment_leaf(),.11)
			_casing(apartment,Vector3.ZERO,.055,DOOR_W*.5+.04)
			door._trigger.prompt_key = "PROMPT_APARTMENT"
			_guard(floor_root,-AXIS,-HEAD,FLIGHT)
		else:
			_neighbor_door(floor_root,APARTMENT_X,false,P.DARK_BROWN)
	if level == STOREYS-1:
		box(floor_root,Vector3(HALL_CENTER,FLOOR-.1,z),Vector3(HALL_WIDTH,.2,HALL),P.CONCRETE,true)
		_occluder(floor_root,Vector3(HALL_CENTER,FLOOR-.1,z),Vector3(HALL_WIDTH,.2,HALL))
	for x in [-8.8,-4.3,0.0,3.85]:
		_fixture(floor_root,Vector3(x,FLOOR-.2,z),.45 if level==1 else .54,x==0.0)
	_conduit(floor_root,Vector3(-3.6-level*.42,0,-HEAD))
	if level == 1:
		var mark := Vector3(-2.83,1.56,-HEAD+.003)
		box(floor_root,mark,Vector3(.54,.69,.005),material(PLASTER).albedo_color.lightened(.035))
		for dx: float in [-.2,.2]:
			box(floor_root,mark+Vector3(dx,.29,.006),Vector3(.014,.014,.012),P.WOOD_DARK)
	var plaque := Vector3(HALF_WIDTH+.4,1.62,-HEAD+.026)
	box(floor_root,plaque,Vector3(.36,.46,.05),P.STEEL)
	sign_label(floor_root,plaque+Vector3.BACK*.028,str(level+1),.34,P.PAPER)
	for dy: float in [-.2,.2]:
		box(floor_root,plaque+Vector3(0,dy,.027),Vector3(.017,.017,.008),P.CHROME)



func _shaft() -> void:
	var shaft := zone("Stairwell")
	var h := STOREYS*FLOOR
	for side in [-1,1]:
		box(shaft,Vector3(side*(HALF_WIDTH+.09),h*.5,-(BACK+HEAD)*.5),Vector3(.18,h,BACK-HEAD),PLASTER,true)
		_occluder(shaft,Vector3(side*(HALF_WIDTH+.09),h*.5,-(BACK+HEAD)*.5),Vector3(.18,h,BACK-HEAD))
	box(shaft,Vector3(0,h*.5,-BACK-.09),Vector3(HALF_WIDTH*2,h,.18),PLASTER,true)
	_occluder(shaft,Vector3(0,h*.5,-BACK-.09),Vector3(HALF_WIDTH*2,h,.18))
	# Heating risers along the rear wall.
	for x: float in [.93,1.08]:
		var foot := Vector3(x,0,-BACK+.11)
		_rod(shaft,foot,foot+Vector3.UP*h,.056,IRON)
		for level in STOREYS:
			var clamp_pos := foot+Vector3.UP*(level*FLOOR+1.28)
			_rod(shaft,clamp_pos,clamp_pos+Vector3.UP*.065,.078,P.STEEL)
			_rod(shaft,clamp_pos-Vector3.UP*.014,clamp_pos,.062,RUST)
			box(shaft,clamp_pos+Vector3(0,.03,-.063),Vector3(.054,.042,.1),P.STEEL)
	box(shaft,Vector3(0,h-.1,-(BACK+HEAD)*.5),Vector3(HALF_WIDTH*2,.2,BACK-HEAD),P.CONCRETE,true)
	# A continuous guard between runs, with an open view through the balusters.
	solid(shaft,Vector3(0,h*.5,-HEAD-RUN*.5),Vector3(GAP,h,RUN))
	# Continue the hall floor beneath both runs up to the solid half-landing.
	_tiled_floor(shaft,Vector3(0,-.1,-HEAD-RUN*.5),HALF_WIDTH*2,RUN)
	var base_height := FLOOR*.5-.2
	box(shaft,Vector3(0,base_height*.5,-TURN-LANDING*.5),Vector3(HALF_WIDTH*2,base_height,LANDING),P.CONCRETE,true)


func _guard(root: StaticBody3D, x: float, z: float, span: float) -> void:
	_rail(root,Vector3(x-span*.5,1,z),Vector3(x+span*.5,1,z))
	for i in 9:
		_baluster(root,Vector3(x+span*(i/8.0-.5),0,z),1)
	solid(root,Vector3(x,.57,z),Vector3(span,1.14,.075))


func _stairs(level: int) -> void:
	var y := level*FLOOR
	var mid := zone("Landing%d" % (level+1),Vector3(0,y+FLOOR*.5,-TURN-LANDING*.5))
	_tiled_floor(mid,Vector3(0,-.1,0),HALF_WIDTH*2,LANDING)
	_occluder(mid,Vector3(0,-.1,0),Vector3(HALF_WIDTH*2,.2,LANDING))
	for side in [-1,1]:
		var x: float = side*(HALF_WIDTH-.01)
		box(mid,Vector3(x-side*.005,.065,0),Vector3(.03,.13,LANDING),OAK)
	box(mid,Vector3(0,.065,-LANDING*.5+.015),Vector3(HALF_WIDTH*2,.13,.03),OAK)
	box(mid,Vector3(0,1.5,-LANDING*.5+.04),Vector3(1.2,1.5,.08),P.METAL_DARK)
	for side in [-1,1]:
		box(mid,Vector3(side*.56,1.5,-LANDING*.5+.092),Vector3(.08,1.5,.055),OAK)
	_window(mid)
	_patch_plaster(mid,level)
	_landing_radiator(mid)
	# Top landing has a higher ceiling than the one below.
	var ceiling_y := FLOOR-.2 if level==0 else FLOOR*1.5-.2
	_fixture(mid,Vector3(-.74,ceiling_y,0),.48,true)
	_flight(zone("Up%d" % level,Vector3(-AXIS,y,-HEAD)))
	_flight(zone("Return%d" % level,Vector3(AXIS,y+FLOOR*.5,-TURN),PI))


func _patch_plaster(root: StaticBody3D, level: int) -> void:
	# Small repairs near the floor and water marks immediately beneath the sill.
	var rng := RandomNumberGenerator.new()
	rng.seed = 831+level
	var stain := material(PLASTER).albedo_color.darkened(.09)
	for i in 14:
		var h := rng.randf_range(.035,.24)
		var x := rng.randf_range(-.57,.57)
		box(root,Vector3(x,.715-h*.5,-LANDING*.5+.002),Vector3(.009,h,.004),stain)
	for side: float in [-1,1]:
		var center := Vector3(side*(HALF_WIDTH-.002),rng.randf_range(.29,.62),rng.randf_range(-.65,.65))
		var patch := material(PLASTER).albedo_color.lightened(.045)
		for j in 13:
			var width := rng.randf_range(.09,.18)*(1.0-absf(j-6)*.09)
			box(root,center+Vector3(0,(j-6)*.009,rng.randf_range(-.014,.014)),Vector3(.004,.009,width),patch)


func _window(root: StaticBody3D) -> void:
	var center := Vector3(0,1.5,-LANDING*.5+.096)
	const EDGES: Array[float] = [.82,1.29,1.78,2.18]
	for side: float in [-1,1]:
		for row in EDGES.size()-1:
			var bottom := EDGES[row]
			var top := EDGES[row+1]
			if row > 0:
				box(root,Vector3(side*.274,bottom,center.z+.024),Vector3(.54,.035,.04),OAK)
			box(root,Vector3(side*.27,(bottom+top)*.5,center.z),Vector3(.51,top-bottom,.02),FROSTED_GLASS)
	box(root,center+Vector3.BACK*.023,Vector3(.045,1.39,.045),OAK)
	for dy: float in [-.71,.71]:
		box(root,center+Vector3.UP*dy,Vector3(1.2,.08,.062),OAK)
	for side: float in [-1,1]:
		var jamb := center+Vector3(side*.531,0,.033)
		box(root,jamb,Vector3(.022,1.38,.032),P.WOOD)
		var catch := jamb+Vector3(-side*.053,-.21,.029)
		box(root,catch,Vector3(.1,.048,.028),BRASS)
		_rod(root,catch-Vector3.RIGHT*.084,catch+Vector3.RIGHT*.084,.017,P.STEEL)
		_rod(root,catch,catch+Vector3(0,.044,.044),.014,BRASS)
	lamp(root,center+Vector3.BACK*.46,Color("779cda"),.39,2.95,true)


func _landing_radiator(root: StaticBody3D) -> void:
	var wall := -LANDING*.5
	box(root,Vector3(0,.75,wall+.145),Vector3(1.38,.065,.29),P.CONCRETE)
	for y: float in [.16,.57]:
		var joint := Vector3(.61,y,wall+.11)
		_rod(root,Vector3(-.52,y,wall+.11),Vector3(1.08 if y<.2 else .93,y,wall+.11),.047,IRON)
		_rod(root,joint-Vector3.RIGHT*.05,joint+Vector3.RIGHT*.05,.084,P.STEEL)
		_rod(root,joint-Vector3.RIGHT*.064,joint-Vector3.RIGHT*.05,.069,RUST)
	for i in 13:
		var rib := Vector3((i-6)*.08,.365,wall+.126)
		for side: float in [-1,1]:
			_batch(root,_section,material(IRON),rib+Vector3.BACK*side*.045,Vector3(.36,.51,.38),Vector3.ZERO)
		for dy: float in [-.205,.205]:
			var hub := rib+Vector3.UP*dy
			_rod(root,hub-Vector3.BACK*.045,hub+Vector3.BACK*.045,.056,IRON)
			_rod(root,hub-Vector3.RIGHT*.041,hub+Vector3.RIGHT*.041,.068,IRON)
		if i==1 or i==11:
			_rod(root,rib-Vector3.UP*.365,rib-Vector3.UP*.21,.052,IRON)
			_rod(root,rib-Vector3.UP*.365,rib-Vector3.UP*.345,.081,RUST)
	var valve := Vector3(.61,.675,wall+.11)
	_rod(root,valve-Vector3.UP*.08,valve+Vector3.UP*.012,.023,P.CHROME)
	_batch(root,_wheel,material(P.BURGUNDY),valve,Vector3.ONE*.11,Vector3.ZERO)
	for axis: Vector3 in [Vector3.RIGHT,Vector3.BACK]:
		_rod(root,valve-axis*.045,valve+axis*.045,.01,P.BURGUNDY)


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
		var lip := pos+Vector3(0,-.012,RUN/STEPS*.5)
		_rod(root,lip-Vector3.RIGHT*FLIGHT*.5,lip+Vector3.RIGHT*FLIGHT*.5,.029,P.METAL_LIGHT)
		box(root,lip+Vector3(0,.01,-.033),Vector3(FLIGHT,.009,.066),P.METAL_LIGHT)
		for groove in 3:
			box(root,lip+Vector3(0,.015,-.018-groove*.016),Vector3(FLIGHT-.04,.002,.005),P.STEEL)
		_baluster(root,pos+Vector3.RIGHT*FLIGHT*.47,1.04-rise/(2*STEPS))
	box(root,center+Vector3(-FLIGHT*.5+.019,.12,0),Vector3(.038,.23,length),OAK,false,tilt)
	var along := Vector3(0,rise,-RUN)*.5
	var inner := center+Vector3(FLIGHT*.47,1.04,0)
	_rail(root,inner-along,inner+along)
	var rail := center+Vector3(-FLIGHT*.5+.104,1.04,0)
	_rail(root,rail-along,rail+along)
	for t: float in [-.42,0,.42]:
		var bracket := rail+Vector3(0,rise*t,-RUN*t)
		var elbow := bracket-Vector3.UP*.095
		_rod(root,elbow-Vector3.RIGHT*.104,elbow,.03,P.STEEL)
		_rod(root,elbow,bracket,.03,P.STEEL)
		_rod(root,elbow-Vector3.RIGHT*.104,elbow-Vector3.RIGHT*.09,.082,P.STEEL)
