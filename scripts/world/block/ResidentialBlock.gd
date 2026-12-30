extends "res://scripts/world/block/ResidentialScene.gd"

const Store := preload("res://scripts/world/block/CornerStore.gd")
const House := preload("res://scripts/world/block/Walkup.gd")
const STOREY := 3.15
const PARAPET := .66
enum Cornice { PLAIN, METAL, STEPPED }
const STREET := 40.0
const WALK := 2.5
const ROAD := 7.0
const FAR := WALK*2+ROAD
const STOP := 0.0
const PASSAGE := 3.0
const SHOP := -(PASSAGE + Store.WIDTH)*.5
const END := 8.0
const COURT := Vector2(12,10)
const HOUSE := Vector3(-3.25,0,-END-COURT.y)
const CROSSING := -6.9
const STREET_LAMPS := [-17,-9,4,16]
const DEAD_LAMPS := [-9,16]
const SODIUM_LIGHT := Color("ff9c46")
const BACKDROP := STREET*.5 + 44.0
const SPAWNS := {
	"bus_stop": Vector3(STOP,.035,FAR-1.7),
	"storefront": Vector3(SHOP+Store.ENTRY,.035,1.6),
	"apartment": HOUSE+Vector3(House.APARTMENT_X,(House.STOREYS-1)*House.FLOOR+.035,-House.HALL_AXIS),
}


# Layouts 1 and 2 shared the street, but only 2 had the full-size stairwell.
# Street furniture moved across the road. Use the shelter for old street saves.
func migrate_position(saved: Vector3, version: int) -> Vector3:
	const OLD_HOUSE := Vector3(8,0,-30)
	if version >= 3:
		if saved.z <= HOUSE.z:
			var local := saved - Vector3(0,0,HOUSE.z)
			return HOUSE + (_resize_hall(local) if version == 3 else local)
		# Old shelf positions can now be occupied by the crosswise gondolas.
		if saved.z < 0 and saved.z >= -6.4 and saved.x < -PASSAGE*.5:
			return Vector3(SHOP+Store.ENTRY,.035,-1.15)
		return saved
	if saved.z <= OLD_HOUSE.z:
		var local := saved - OLD_HOUSE
		return HOUSE + (_legacy_stairs(local) if version < 2 else _resize_hall(local))
	if saved.z <= -20:
		return saved + Vector3(-6,0,12)
	if saved.z < 0 and absf(saved.x - 31) < 3.8:
		return Vector3(SHOP+Store.ENTRY,.035,-1.15)
	if saved.z < 0:
		return Vector3(0,saved.y,saved.z * END / 20.0)
	return SPAWNS.bus_stop


# Versions 2 and 3 used the same entrance. Keep ramp heights and lateral
# offsets on the stairs, but keep corridor spawns clear of doors and end walls.
func _resize_hall(local: Vector3) -> Vector3:
	const OLD_VEST := 7.8
	const OLD_HALL := 3.6
	var depth := -local.z
	if depth < OLD_VEST:
		local.x = clampf(local.x,-.68,.68)
		local.z = -depth * House.VEST / OLD_VEST
	elif depth < OLD_VEST + OLD_HALL:
		local.x = clampf(local.x,House.WEST+.55,House.EAST-.55)
		local.z = -House.HALL_AXIS
	else:
		local.z += OLD_VEST + OLD_HALL - House.HEAD
	return local


func _legacy_stairs(local: Vector3) -> Vector3:
	var depth := -local.z
	if depth <= 0 or depth > 10.4 or absf(local.x) > 3.4:
		return local
	if depth < 3.0:
		local.x = clampf(local.x,-.68,.68)
		local.z = -depth * House.VEST / 3.0
	elif depth < 5.75:
		local.z = -House.HALL_AXIS
	else:
		local.z = -House.HEAD - (depth - 5.75)
		local.x *= House.HALF_WIDTH / 1.53
	return local


# Group glass across facades by lamp colour. The station shader reads blind
# position and lighting state from each MultiMesh instance.
var _windows := {}
const WINDOW_LAMPS := [Color("c68a51"),Color("b09272"),Color("617783")]


func _ready() -> void:
	if GameManager.arrival == "bus_stop":
		GameManager.time_of_day = GameManager.TimeOfDay.NIGHT
	if GameManager.arrival.is_empty():
		GameManager.set_state(GameManager.GameState.EXPLORATION_3D)
	_night()
	_exterior_finishes()
	_street()
	_frontages()
	_shelter()
	_alley()
	_yard()
	_street_details()
	_bake_windows()
	var store := Store.new()
	store.name = "CornerStore"
	store.position.x = SHOP
	add_child(store)
	var home := House.new()
	home.name = "Walkup"
	home.position = HOUSE
	home.apartment_requested.connect(_apartment)
	add_child(home)
	_isolate_lighting(store,"Storefront",2)
	_isolate_lighting(home,"Entry",4)
	bake()
	for id in SPAWNS:
		var marker := Marker3D.new()
		marker.name = id
		marker.position = SPAWNS[id]
		add_child(marker)
	player.position = SPAWNS.get(GameManager.arrival,SPAWNS.bus_stop)
	player.rotation.y = 0.0
	_hud()
	SaveManager.load_completed.connect(_check_spawn)


func _isolate_lighting(interior: Node3D, exterior: String, layer: int) -> void:
	# Unshadowed indoor lights must not reach the alley through solid walls.
	var entrance := interior.get_node(exterior)
	for mesh: GeometryInstance3D in interior.find_children("*","GeometryInstance3D",true,false):
		if not entrance.is_ancestor_of(mesh):
			mesh.layers = layer
	for light: Light3D in interior.find_children("*","Light3D",true,false):
		if not entrance.is_ancestor_of(light):
			light.light_cull_mask = layer


func _process(_delta: float) -> void:
	# Both interiors share the street scene. Keep outdoor SSAO and avoid a
	# full-screen pass indoors, including when loading directly onto a landing.
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	var local := to_local(camera.global_position)
	var inside := House.contains_view(local-HOUSE) or Store.contains_view(local-Vector3.RIGHT*SHOP)
	var env: Environment = $WorldEnvironment.environment
	if env.ssao_enabled == inside:
		env.ssao_enabled = not inside


func _check_spawn(success: bool) -> void:
	if not success:
		return
	var probe := player.global_transform
	probe.origin.y += .06
	if player.position.y < -.5 or player.test_move(probe,Vector3.ZERO,null,.001,true):
		player.position = SPAWNS.bus_stop
		player.rotation.y = 0.0


func _apartment(id: String) -> void:
	if GameManager.EXITS.has(id):
		GameManager.travel(id)


func _exterior_finishes() -> void:
	var env: Environment = $WorldEnvironment.environment
	# Keep the apartment scene's own night exposure and sky independent.
	env.ambient_light_color = Color("607599")
	env.ambient_light_energy = .115
	env.tonemap_exposure = .94
	env.fog_light_color = Color("354b65")
	env.fog_light_energy = .18
	env.fog_density = .012
	env.fog_sky_affect = .05
	var clouds := ShaderMaterial.new()
	clouds.shader = preload("res://shaders/yard_sky.gdshader")
	clouds.set_shader_parameter("horizon",Color("202937"))
	clouds.set_shader_parameter("zenith",Color("060b13"))
	clouds.set_shader_parameter("cloud_light",Color("1a293e"))
	env.sky = Sky.new()
	env.sky.sky_material = clouds
	env.background_mode = Environment.BG_SKY
	# World coordinates keep mortar courses continuous across the batched boxes.
	var bricks := Image.create(512,512,false,Image.FORMAT_L8)
	var joints := Image.create(512,512,false,Image.FORMAT_RGB8)
	bricks.fill(Color("aaa49c"))
	var rng := RandomNumberGenerator.new()
	rng.seed = 1016
	for row in 32:
		for column in 16:
			var x := column*32 + (row%2)*16
			var tint := Color("c7bdb4").lerp(Color.WHITE,rng.randf())
			bricks.fill_rect(Rect2i(x,row*16,31,15),tint)
			if x>480:
				bricks.fill_rect(Rect2i(0,row*16,15,15),tint)
	var pores := surface_grain(116,.062,.055)
	for y in 512:
		for x in 512:
			var shade := pores.get_pixel(x%256,y%256).r
			bricks.set_pixel(x,y,bricks.get_pixel(x,y)*shade)
			var u := (x+16*((y>>4)%2))%32
			var v := y%16
			var nx := -.36 if u==0 else (.36 if u==30 else 0.0)
			var ny := .36 if v==0 else (-.36 if v==14 else 0.0)
			joints.set_pixel(x,y,Color(.5+nx,.5+ny,1))
	bricks.generate_mipmaps()
	joints.generate_mipmaps()
	var pointing := ImageTexture.create_from_image(joints)
	var masonry := ImageTexture.create_from_image(bricks)
	for color: Color in [P.OLD_BRICK,P.DARK_BRICK,P.DARK_BROWN]:
		var facade := material(color)
		facade.albedo_texture = masonry
		facade.normal_enabled = true
		facade.normal_texture = pointing
		facade.normal_scale = .42
		facade.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		facade.uv1_triplanar = true
		facade.uv1_world_triplanar = true
		facade.uv1_scale = Vector3(.265,.345,.265)
	var rain := FastNoiseLite.new()
	rain.seed = 16
	rain.frequency = .034
	var patches := rain.get_seamless_image(256,256)
	patches.adjust_bcs(1.0,.58,1.0)
	patches.generate_mipmaps()
	var damp := ImageTexture.create_from_image(patches)
	var grit := ImageTexture.create_from_image(surface_grain(73,.048,.085))
	for color: Color in [P.ASPHALT,P.CONCRETE,P.COLD_GREY]:
		var finish := material(color)
		finish.albedo_texture = grit
		finish.albedo_color = color.lightened(.035)
		finish.roughness_texture = damp
		finish.roughness = .53 if color == P.ASPHALT else .91
		finish.uv1_triplanar = true
		finish.uv1_world_triplanar = true
		finish.uv1_scale = Vector3.ONE*.32
		finish.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	for color: Color in [P.STEEL,P.METAL,P.METAL_LIGHT,P.METAL_DARK]:
		var metal := material(color)
		metal.metallic = .38
		metal.roughness = .65
		metal.roughness_texture = grit
		metal.uv1_triplanar = true
		metal.uv1_world_triplanar = true
		metal.uv1_scale = Vector3.ONE*1.4


func _street() -> void:
	var asphalt := zone("Road")
	var span := BACKDROP*2
	box(asphalt,Vector3(0,-.24,FAR*.5),Vector3(span,.24,ROAD),P.ASPHALT,true)
	_road_fittings(asphalt)
	for stripe in 9:
		box(asphalt,Vector3(CROSSING,-.117,WALK + (stripe+.5)*ROAD/9),Vector3(2.65,.006,.39),P.COLD_WHITE)
	for i in range(-10,11):
		if absf(i*6 - CROSSING) < 2.7:
			continue
		box(asphalt,Vector3(i*6,-.118,FAR*.5),Vector3(2.55,.004,.105),P.PAPER_SHADE)
	for side in [0,1]:
		var pavement := zone("Sidewalk%d" % side, Vector3(0,0,FAR*side),side*PI)
		box(pavement,Vector3(0,-.13,WALK*.5),Vector3(span,.26,WALK),P.CONCRETE)
		# Sloped collision at the curb lets the capsule cross either way.
		solid(pavement,Vector3(0,-.15,(WALK-.18)*.5),Vector3(span,.3,WALK-.18))
		solid(pavement,Vector3(0,-.124,WALK+.024),Vector3(span,.16,.41),Vector3(atan(.12/.36),0,0))
		box(pavement,Vector3(0,-.06,WALK-.09),Vector3(span,.124,.19),P.METAL_LIGHT)
		for i in range(-31,32):
			box(pavement,Vector3(i*2,.001,(WALK-.2)*.5),Vector3(.018,.002,WALK-.2),P.METAL)
	var lights := zone("StreetLights")
	for i in STREET_LAMPS.size():
		var near_side := i % 2 == 0
		var z := WALK-.3 if near_side else FAR-WALK+.3
		var direction := 1 if near_side else -1
		var foot := Vector3(STREET_LAMPS[i],0,z)
		solid(lights,foot+Vector3.UP*2.68,Vector3(.115,5.36,.115))
		solid(lights,foot+Vector3.UP*.26,Vector3(.27,.52,.27))
		_rod(lights,foot,foot+Vector3.UP*5.36,.126,P.METAL_DARK)
		_rod(lights,foot,foot+Vector3.UP*.5,.25,P.COAL)
		for y: float in [0,.47,4.68,5.25]:
			_rod(lights,foot+Vector3.UP*y,foot+Vector3.UP*(y+.07),.294 if y<1 else .175,P.METAL)
		var arm := foot+Vector3.UP*5.3
		_rod(lights,arm,arm+Vector3.BACK*direction*1.4,.092,P.METAL)
		_rod(lights,foot+Vector3.UP*4.71,arm+Vector3.BACK*direction*.87,.048,P.STEEL)
		box(lights,foot+Vector3(0,.92,-direction*.063),Vector3(.085,.245,.022),P.METAL)
		for y: float in [.83,1.01]:
			_batch(lights,_round,material(P.METAL_LIGHT),foot+Vector3(0,y,-direction*.076),Vector3.ONE*.016,Vector3.ZERO)
		var source := foot+Vector3(0,5.17,direction*1.38)
		_batch(lights,_round,material(P.METAL_DARK),source,Vector3(.48,.285,.88),Vector3.ZERO)
		var working: bool = STREET_LAMPS[i] not in DEAD_LAMPS
		var lens := material(SODIUM_LIGHT,true) if working else material(P.STEEL)
		_batch(lights,_round,lens,source-Vector3.UP*.105,Vector3(.39,.154,.68),Vector3.ZERO)
		if working:
			var pool := spot(lights,source-Vector3.UP*.21,foot+Vector3.BACK*direction*.61,SODIUM_LIGHT,7.8,7.95,43)
			pool.shadow_enabled = true
			pool.distance_fade_shadow = 18
			pool.light_size = .09
			pool.light_cull_mask = 1
	for side in [-1,1]:
		var end := zone("WestWorks" if side<0 else "EastWorks",Vector3(side*STREET*.5,0,0))
		solid(end,Vector3(0,1.9,FAR*.5),Vector3(.65,4.2,FAR+.4))
		box(end,Vector3(18*side,4,FAR*.5),Vector3(6,1.25,FAR),P.STEEL)
		for z in [WALK,FAR-WALK]:
			box(end,Vector3(18*side,1.8,z),Vector3(3,3.8,1.3),P.CONCRETE)
		box(end,Vector3(42*side,6,FAR*.5),Vector3(4,12,FAR+4),P.DARK_BRICK)


func _road_fittings(root: StaticBody3D) -> void:
	for x: float in [-16.5,-4.4,7.2,17.5]:
		for z: float in [WALK+.21,FAR-WALK-.21]:
			var drain := Vector3(x,-.117,z)
			box(root,drain,Vector3(.79,.01,.38),P.STEEL)
			box(root,drain+Vector3.UP*.006,Vector3(.73,.005,.32),P.BLACK)
			for i in 13:
				box(root,drain+Vector3((i-6)*.055,.011,0),Vector3(.023,.016,.34),P.METAL)
	for x: float in [-10.2,1.7,13.8]:
		var cover := Vector3(x,-.12,FAR*.5+.82)
		_rod(root,cover-Vector3.UP*.02,cover+Vector3.UP*.006,.79,P.COAL)
		_rod(root,cover,cover+Vector3.UP*.012,.69,P.METAL)
		for i in range(-5,6):
			var chord := 2*sqrt(.31*.31-i*i*.003025)
			box(root,cover+Vector3(0,.013,i*.055),Vector3(chord,.005,.012),P.STEEL)
		for side: float in [-1,1]:
			box(root,cover+Vector3(side*.22,.017,0),Vector3(.048,.006,.071),P.COAL)


func _frontages() -> void:
	var half := PASSAGE*.5
	var left := SHOP-Store.WIDTH*.5
	_strip(-BACKDROP,left,0)
	_strip(half,BACKDROP,0)
	_strip(-BACKDROP,BACKDROP,FAR)
	var roof := zone("StoreRoof", Vector3(SHOP,Store.HEIGHT,0))
	box(roof,Vector3(0,.14,-END*.5),Vector3(Store.WIDTH,.26,END),P.STEEL)
	box(roof,Vector3(0,.76,-5.2),Vector3(2.8,1.1,1.8),P.METAL_DARK)


func _strip(start: float, end: float, z: float) -> void:
	var count := maxi(1,roundi((end-start)/14))
	var w := (end-start)/count
	for i in count:
		var x := start+(i+.5)*w
		var brick: Color = [P.OLD_BRICK,P.DARK_BRICK,P.DARK_BROWN][i%3]
		var root := _facade("Facade%d_%d" % [x,z],Vector3(x,0,z),PI if z else 0.0,w,3+i%3,brick)
		# Close exposed party walls above the lower adjoining roofs.
		var h := (3+i%3)*STOREY
		# Leave room for the recessed windows facing the courtyard.
		var back := END-.26 if start == PASSAGE*.5 and i == 0 else 7.95
		box(root,Vector3(0,h*.5,-(back+.25)*.5),Vector3(w-.04,h,back-.25),brick)
		box(root,Vector3(0,h,-4.04),Vector3(w-.14,.18,7.9),P.STEEL)
		var variant := posmod(i+roundi(start)+roundi(z*.5),3)
		_roofline(root,w,h,brick,variant,7.95)
		if absf(x)<32:
			_roof_details(root,w,h,brick,variant)
		closed_door(root,Vector3.ZERO,0,P.GRIME_GREEN)
		box(root,Vector3(0,2.34,.32),Vector3(2.3,.19,.8),P.WALL_TRIM)
		if absf(x)<STREET*.5:
			for side: float in [-1,1]:
				box(root,Vector3(side*.59,1.1,.096),Vector3(.098,2.2,.134),P.METAL)
				_rod(root,Vector3(side*.88,1.89,.04),Vector3(side*.88,2.25,.63),.043,P.STEEL)
			box(root,Vector3(0,.18,.105),Vector3(.92,.21,.019),P.METAL)
			box(root,Vector3(0,1.48,.102),Vector3(.55,.54,.014),P.WINDOW_NIGHT)
			for bar in range(-2,3):
				box(root,Vector3(bar*.108,1.48,.122),Vector3(.018,.58,.024),P.STEEL)
			box(root,Vector3(-.8,1.34,.055),Vector3(.192,.32,.11),P.METAL)
			for button in 4:
				box(root,Vector3(-.8,1.246+button*.06,.119),Vector3(.13,.029,.018),P.PLASTIC_BEIGE)
		if i%2 and absf(x)>10:
			_fire_escape(root,w*.22)


func _roofline(root: StaticBody3D, w: float, h: float, brick: Color, style: int, depth := 0.0) -> void:
	var top := h+PARAPET
	box(root,Vector3(0,h+PARAPET*.5,-.13),Vector3(w,PARAPET,.26),brick)
	# Projecting brick courses cast a narrow shadow above the window heads.
	box(root,Vector3(0,h+.21,.025),Vector3(w,.09,.09),brick)
	if style == Cornice.METAL:
		box(root,Vector3(0,top-.19,.07),Vector3(w,.19,.21),P.METAL_DARK)
		box(root,Vector3(0,top-.08,.115),Vector3(w,.06,.31),P.METAL)
	elif style == Cornice.STEPPED:
		box(root,Vector3(0,top-.17,.04),Vector3(w,.12,.14),brick)
		box(root,Vector3(0,top-.055,.07),Vector3(w,.11,.22),brick)
	var cap := P.METAL if style == Cornice.METAL else P.CONCRETE
	box(root,Vector3(0,top+.055,-.075),Vector3(w,.11,.55),cap)
	if depth <= 0:
		return
	# The side walls are visible above the store and between unequal roof heights.
	for side: float in [-1,1]:
		var x := side*(w*.5-.13)
		var z := -(depth+.26)*.5
		box(root,Vector3(x,h+PARAPET*.5,z),Vector3(.26,PARAPET,depth-.26),brick)
		box(root,Vector3(x,top+.055,z-.045),Vector3(.36,.11,depth-.17),cap)


func _roof_details(root: StaticBody3D, w: float, h: float, brick: Color, style: int) -> void:
	if style == Cornice.METAL:
		var mast := Vector3(-w*.25,h,-1.1)
		var height := 3.55
		box(root,mast+Vector3.UP*height*.5,Vector3(.05,height,.05),P.STEEL)
		box(root,mast+Vector3.UP*(height-.12),Vector3(2.1,.04,.04),P.METAL_DARK)
		for i in 5:
			box(root,mast+Vector3((i-2)*.46,height-.12,0),Vector3(.038,.04,1.25-i*.19),P.METAL_DARK)
	else:
		var stack := Vector3(w*.31,h,-1.1)
		box(root,stack+Vector3.UP*.94,Vector3(.82,1.88,.66),brick)
		box(root,stack+Vector3.UP*1.9,Vector3(.96,.14,.8),P.CONCRETE)
		for side: float in [-1,1]:
			box(root,stack+Vector3(side*.19,2.07,0),Vector3(.25,.23,.25),P.DARK_BROWN)
	if style != Cornice.PLAIN:
		var vent := Vector3(w*.09,h,-.85)
		box(root,vent+Vector3.UP*.75,Vector3(.26,1.5,.26),P.STEEL)
		box(root,vent+Vector3.UP*1.54,Vector3(.42,.1,.42),P.METAL)


func _facade(id: String, pos: Vector3, yaw: float, w: float, floors: int, brick: Color, ground := true) -> StaticBody3D:
	var root := zone(id,pos,yaw)
	var h := floors*STOREY
	if ground:
		solid(root,Vector3(0,h*.5,-.13),Vector3(w,h,.26))
		box(root,Vector3(0,.26,-.08),Vector3(w,.52,.23),P.CONCRETE)
		box(root,Vector3(0,3.03,-.07),Vector3(w,.16,.32),P.METAL)
	var columns := maxi(1,floori(w/2.38))
	var bay := w/columns
	for j in floors:
		var y := j*STOREY
		# Full-width courses above and below the recessed openings.
		box(root,Vector3(0,y+.455,-.13),Vector3(w,.91,.26),brick)
		box(root,Vector3(0,y+2.87,-.13),Vector3(w,.56,.26),brick)
		for i in columns:
			var x := (i+.5)*bay-w*.5
			var center := Vector3(x,y+1.75,-.13)
			if ground and j==0 and absf(x)<1.28:
				box(root,center,Vector3(bay,1.68,.26),brick)
				continue
			var jamb := (bay-1.25)*.5
			for side: float in [-1,1]:
				box(root,center+Vector3(side*(bay-jamb)*.5,0,0),Vector3(jamb,1.68,.26),brick)
			var key := hash(Vector3i(roundi(pos.x*10),roundi(pos.z*10),j*columns+i))
			_window(root,center,key,brick)
	return root


func _window(root: StaticBody3D, center: Vector3, key: int, brick: Color) -> void:
	var trim := P.WALL_TRIM if brick == P.OLD_BRICK else P.METAL_DARK
	box(root,center,Vector3(1.25,1.68,.07),trim)
	box(root,center+Vector3(0,.09,.062),Vector3(1.11,.058,.04),trim)
	if brick == P.DARK_BRICK:
		box(root,center+Vector3(0,0,.059),Vector3(.041,1.51,.034),trim)
	box(root,center+Vector3(0,-.85,.105),Vector3(1.41,.11,.32),P.CONCRETE)
	var lintel := P.CONCRETE if brick == P.DARK_BRICK else brick
	box(root,center+Vector3(0,.91,.115),Vector3(1.43,.14,.115),lintel)

	var lit := posmod(key,100)<7
	var tone := posmod(key>>10,5)
	var tint: Color = WINDOW_LAMPS[tone if lit and tone<WINDOW_LAMPS.size() else 0]
	var style := posmod(key>>16,5)
	var pane := root.transform * Transform3D(Basis.IDENTITY,center+Vector3(0,0,.038))
	if not _windows.has(tint):
		_windows[tint] = []
	_windows[tint].append([pane,Color(1,style,1 if lit else 0,1)])


func _bake_windows() -> void:
	var glass := QuadMesh.new()
	glass.size = Vector2(1.09,1.5)
	for tint in _windows:
		var panes: Array = _windows[tint]
		var batch := MultiMesh.new()
		batch.transform_format = MultiMesh.TRANSFORM_3D
		batch.use_custom_data = true
		batch.mesh = glass
		batch.instance_count = panes.size()
		for i in panes.size():
			batch.set_instance_transform(i,panes[i][0])
			batch.set_instance_custom_data(i,panes[i][1])
		var mat := ShaderMaterial.new()
		mat.shader = preload("res://shaders/yard_window.gdshader")
		mat.set_shader_parameter("glass",P.WINDOW_NIGHT)
		mat.set_shader_parameter("fabric",P.METAL_LIGHT)
		mat.set_shader_parameter("lamp",tint)
		mat.set_shader_parameter("evening",true)
		var group := MultiMeshInstance3D.new()
		group.multimesh = batch
		group.material_override = mat
		group.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(group)
	_windows.clear()


func _fire_escape(root: StaticBody3D, x: float, top_level := 2) -> void:
	# Continuous window-side walkways connect successive flights in the outer bay.
	var rise := STOREY
	var slope := Vector3(0,0,atan2(rise,3.0))
	for level in range(1,top_level+1):
		var base := Vector3(x,level*rise+.46,0)
		box(root,base+Vector3(0,0,.44),Vector3(4.6,.12,.88),P.METAL_DARK)
		box(root,base+Vector3(0,-.09,.85),Vector3(4.6,.13,.07),P.STEEL)
		for side: float in [-1,1]:
			var landing := base+Vector3(side*1.9,0,1.3)
			box(root,landing,Vector3(.8,.12,.84),P.METAL_DARK)
			box(root,landing+Vector3(0,1,.4),Vector3(.8,.06,.06),P.METAL_DARK)
			for i in 4:
				box(root,landing+Vector3((i-1.5)*.23,.5,.4),Vector3(.04,1,.04),P.METAL_DARK)
			var end := base+Vector3(side*2.27,0,.86)
			box(root,end+Vector3.UP,Vector3(.06,.06,1.72),P.METAL_DARK)
			for i in 7:
				box(root,end+Vector3(0,.5,(i-3)*.27),Vector3(.04,1,.04),P.METAL_DARK)
			box(root,landing+Vector3(0,-.52,-.46),Vector3(.075,.08,1.91),P.STEEL,false,Vector3(-.48,0,0))
		if level == 1:
			box(root,base+Vector3(0,0,1.3),Vector3(3,.12,.84),P.METAL_DARK)
		# Guard the open edge at the foot and the stairwell on higher floors.
		var rail_z := 1.7 if level == 1 else .85
		box(root,base+Vector3(0,1,rail_z),Vector3(3,.06,.06),P.METAL_DARK)
		for i in 13:
			box(root,base+Vector3((i-6)*.245,.5,rail_z),Vector3(.04,1,.04),P.METAL_DARK)
		if level == top_level:
			continue
		for i in 15:
			var step := base+Vector3((i-7)*.2,(i+.5)*rise/15,1.3)
			box(root,step,Vector3(.21,.055,.8),P.STEEL)
			box(root,step+Vector3(0,.5,.4),Vector3(.035,1,.035),P.METAL_DARK)
		var mid := base+Vector3(0,rise*.5,1.3)
		for z: float in [-.39,.39]:
			box(root,mid+Vector3(0,-.08,z),Vector3(4.35,.13,.055),P.METAL_DARK,false,slope)
		box(root,mid+Vector3(0,1,.4),Vector3(4.43,.06,.06),P.METAL_DARK,false,slope)


func _shelter() -> void:
	var root := zone("BusShelter",Vector3(STOP,0,FAR-.16),PI)
	var strip := Vector3(-.75,2.26,.81)
	box(root,strip,Vector3(1.28,.065,.103),P.METAL_DARK)
	box(root,strip-Vector3.UP*.038,Vector3(1.16,.021,.072),Color("657877"),false,Vector3.ZERO,true)
	spot(root,strip-Vector3.UP*.07,Vector3(-.7,0,1.35),Color("97adb7"),.66,3.55,55)
	for side in [-1,1]:
		for z in [0,1.12]:
			box(root,Vector3(1.93*side,1.19,z),Vector3(.075,2.38,.075),P.METAL,true)
			box(root,Vector3(1.93*side,.061,z),Vector3(.143,.122,.143),P.STEEL)
		for y: float in [.17,1.04,2.26]:
			box(root,Vector3(1.93*side,y,.56),Vector3(.064,.048,1.12),P.METAL)
		box(root,Vector3(1.93*side,1.23,.56),Vector3(.04,2.12,1.12),P.GLASS_TINT,true)
		box(root,Vector3(1.08*side,.23,.43),Vector3(.09,.46,.37),P.METAL_DARK)
		box(root,Vector3(1.08*side,.035,.43),Vector3(.21,.07,.48),P.STEEL)
		_rod(root,Vector3(1.08*side,.33,.17),Vector3(1.08*side,1.01,.17),.064,P.METAL_DARK)
		_rod(root,Vector3(1.08*side,.49,.59),Vector3(1.08*side,.71,.59),.043,P.STEEL)
		_rod(root,Vector3(1.08*side,.71,.59),Vector3(1.08*side,.71,.23),.046,P.STEEL)
		box(root,Vector3(1.59*side,2.29,.61),Vector3(.066,.085,1.43),P.STEEL)
	box(root,Vector3(0,1.22,0),Vector3(3.86,2.14,.045),P.GLASS_TINT,true)
	box(root,Vector3(0,2.39,.61),Vector3(4.1,.18,1.57),P.GRIME_GREEN,true)
	box(root,Vector3(0,2.37,1.397),Vector3(4.12,.094,.05),P.METAL_LIGHT)
	solid(root,Vector3(0,.48,.45),Vector3(2.92,.1,.45))
	for i in 5:
		var z := .27+i*.09
		var wood := P.WOOD_LIGHT if i%3==0 else P.WOOD
		box(root,Vector3(0,.48,z),Vector3(2.92,.1,.082),wood)
		for x: float in [-1.08,1.08]:
			_rod(root,Vector3(x,.528,z),Vector3(x,.534,z),.021,P.STEEL)
	for i in 3:
		box(root,Vector3(0,.71+i*.114,.22),Vector3(2.92,.103,.06),P.WOOD)
	for x: float in [-1.62,0,1.62]:
		box(root,Vector3(x,1.21,.025),Vector3(.042,2.22,.052),P.METAL)
	for y: float in [.16,1.04,2.26]:
		box(root,Vector3(0,y,.019),Vector3(3.86,.048,.06),P.METAL)
	box(root,Vector3(.97,1.58,.073),Vector3(.93,.98,.07),P.METAL_DARK)
	box(root,Vector3(.97,1.58,.116),Vector3(.79,.86,.02),P.PAPER_AGED)
	for i in 7:
		box(root,Vector3(.97,1.32+i*.086,.134),Vector3(.64,.021,.01),P.METAL)
	solid(root,Vector3(-2.4,1.24,2.1),Vector3(.063,2.48,.063))
	_rod(root,Vector3(-2.4,0,2.1),Vector3(-2.4,2.48,2.1),.071,P.METAL_LIGHT)
	_rod(root,Vector3(-2.4,0,2.1),Vector3(-2.4,.125,2.1),.154,P.STEEL)
	box(root,Vector3(-2.4,2.3,2.1),Vector3(.066,.72,.72),P.FLAG_NAVY)
	sign_label(root,Vector3(-2.45,2.3,2.1),"BUS\nSTOP",.184,P.COLD_WHITE,-HALF)


func _alley() -> void:
	var half := PASSAGE*.5
	var paving := zone("Alley",Vector3(0,0,-END*.5))
	box(paving,Vector3.DOWN*.1,Vector3(PASSAGE,.2,END),P.CONCRETE,true)
	for i in range(1,int(END)):
		box(paving,Vector3(0,.001,i-END*.5),Vector3(PASSAGE,.002,.015),P.STEEL)
	for side: float in [-1,1]:
		var wall := zone("PassageWall",Vector3(side*half,0,-END*.5),-side*HALF)
		var h := Store.HEIGHT if side < 0 else 3*STOREY
		var depth := Store.OUTER_WALL if side < 0 else .16
		box(wall,Vector3(0,h*.5,-depth*.5),Vector3(END,h,depth),P.DARK_BRICK,true)
		box(wall,Vector3(0,.23,.025),Vector3(END,.46,.05),P.CONCRETE)
		box(wall,Vector3(0,h,.02),Vector3(END,.15,.23),P.WALL_TRIM)
		_service_wall(wall,h)
	# Close the back of the shop facing the courtyard.
	box(paving,Vector3(-half-Store.WIDTH*.5,1.55,-END*.5+.1),Vector3(Store.WIDTH,3.1,.2),P.DARK_BRICK,true)


func _service_wall(root: StaticBody3D, height: float) -> void:
	var base := Vector3(-2.95,.28,.108)
	_rod(root,base,Vector3(base.x,height,base.z),.111,P.METAL)
	_rod(root,base,base+Vector3(0,-.16,.14),.111,P.METAL)
	for i in ceili(height/2):
		var clamp_pos := base+Vector3.UP*(i*2+.42)
		_rod(root,clamp_pos,clamp_pos+Vector3.UP*.054,.136,P.STEEL)
		box(root,clamp_pos+Vector3(0,.027,-.068),Vector3(.19,.048,.091),P.STEEL)
	var meter := Vector3(1.78,1.39,.087)
	box(root,meter,Vector3(.38,.53,.174),P.METAL)
	box(root,meter+Vector3.BACK*.091,Vector3(.344,.49,.016),P.STEEL)
	_rod(root,meter+Vector3.BACK*.1,meter+Vector3.BACK*.158,.203,P.METAL_LIGHT)
	_rod(root,meter+Vector3.BACK*.159,meter+Vector3.BACK*.167,.164,P.PLASTIC_BEIGE)
	box(root,meter+Vector3(0,.017,.17),Vector3(.106,.034,.009),P.COAL)
	for dx: float in [-.11,.11]:
		_rod(root,Vector3(meter.x+dx,.05,.093),Vector3(meter.x+dx,2.68,.093),.032,P.STEEL)
		_rod(root,Vector3(meter.x+dx,2.68,.093),Vector3(meter.x+dx,2.68,0),.032,P.STEEL)


func _utilities(root: StaticBody3D, x: float) -> void:
	for i in 2:
		var foot := Vector3(x+i*.29,0,.19)
		solid(root,foot+Vector3.UP*5.2,Vector3(.13,10.4,.14))
		_rod(root,foot,foot+Vector3.UP*10.4,.14,P.METAL_DARK)
		for j in 4:
			var clip := foot+Vector3.UP*(.46+j*2.74)
			_rod(root,clip,clip+Vector3.UP*.085,.166,P.METAL)
			box(root,clip+Vector3(0,.04,-.11),Vector3(.065,.062,.17),P.METAL)
	box(root,Vector3(x-1.1,2.4,.23),Vector3(1.55,.72,.45),P.METAL)
	for i in 5:
		box(root,Vector3(x-1.1,2.16+.115*i,.46),Vector3(1.32,.065,.025),P.COAL)


func _court_wing(id: String, side: float, z: float, brick: Color) -> StaticBody3D:
	var root := _facade(id,Vector3(side*COURT.x*.5,0,z),-side*HALF,COURT.y,4,brick)
	# Return walls are visible over the low store roof from the bus stop.
	var h := 4*STOREY
	box(root,Vector3(0,h*.5,-4.13),Vector3(COURT.y-.02,h,7.76),brick)
	box(root,Vector3(0,h,-4.15),Vector3(COURT.y-.14,.2,7.9),P.WALL_TRIM)
	_roofline(root,COURT.y,h,brick,Cornice.PLAIN,8.0)
	return root


func _neighbor_entry(root: StaticBody3D) -> void:
	# Closed residential entrance. Only Anna's vestibule has a playable interior.
	box(root,Vector3(0,.06,.55),Vector3(2.28,.12,1.1),P.CONCRETE,true)
	for side: float in [-1,1]:
		box(root,Vector3(side*.91,1.33,.16),Vector3(.24,2.48,.42),P.CONCRETE,true)
	box(root,Vector3(0,2.62,.49),Vector3(2.4,.19,1.12),P.WALL_TRIM)
	box(root,Vector3(0,2.51,.53),Vector3(.55,.05,.2),P.FADED_BEIGE,false,Vector3.ZERO,true)
	closed_door(root,Vector3(0,.12,.04),0,P.GRIME_GREEN)
	box(root,Vector3(0,1.58,.15),Vector3(.77,.98,.03),P.COAL)
	box(root,Vector3(0,1.58,.17),Vector3(.68,.89,.02),P.WINDOW_NIGHT)
	box(root,Vector3(0,.32,.15),Vector3(.94,.32,.02),P.METAL)
	box(root,Vector3(.91,1.42,.39),Vector3(.18,.39,.05),P.STEEL)
	for i in 4:
		box(root,Vector3(.91,1.31+i*.06,.42),Vector3(.11,.025,.02),P.METAL_LIGHT)


func _yard() -> void:
	var ground := zone("Courtyard",Vector3(0,0,-END-COURT.y*.5))
	box(ground,Vector3.DOWN*.12,Vector3(COURT.x,.24,COURT.y),P.CONCRETE,true)
	var west := _court_wing("CourtWest",-1,ground.position.z,P.OLD_BRICK)
	_fire_escape(west,1.3,3)
	closed_door(west,Vector3.ZERO,0,P.STEEL)
	box(west,Vector3(0,.045,.31),Vector3(1.36,.09,.62),P.CONCRETE,true)
	var east := _court_wing("CourtEast",1,ground.position.z,P.DARK_BRICK)
	_neighbor_entry(east)
	_utilities(east,2.96)
	var wing := (COURT.x-PASSAGE)*.5
	var rear := _facade("CourtRear",Vector3((COURT.x-wing)*.5,0,-END),PI,wing,3,P.DARK_BRICK)
	_roofline(rear,wing,3*STOREY,P.DARK_BRICK,Cornice.PLAIN)
	_court_path(ground)
	for side: float in [-1,1]:
		var edge := HOUSE.x + side*House.VEST_WIDTH*.5
		var frontage := COURT.x*.5 - side*edge
		var jamb := Vector3(edge-side*.135,1.36,-COURT.y*.5+.09)
		box(ground,jamb,Vector3(.21,2.72,.22),P.FADED_BEIGE)
		box(ground,jamb+Vector3.DOWN*1.13,Vector3(.34,.46,.33),P.CONCRETE)
		box(ground,jamb+Vector3.UP*1.22,Vector3(.31,.12,.32),P.CONCRETE)
		var brace := jamb+Vector3(0,.57,.105)
		_rod(ground,brace,brace+Vector3(0,.72,.72),.044,P.STEEL)
		box(ground,brace,Vector3(.098,.24,.037),P.METAL_DARK)
		_facade("HouseWing",Vector3(edge+side*frontage*.5,0,HOUSE.z),0,frontage,3,P.OLD_BRICK)
	var threshold := Vector3(HOUSE.x,.018,-COURT.y*.5+.54)
	box(ground,threshold,Vector3(1.43,.012,.73),P.COAL)
	for i in range(-12,13):
		box(ground,threshold+Vector3(.054*i,.008,0),Vector3(.03,.007,.65),P.METAL_DARK)
	box(ground,Vector3(HOUSE.x,2.74,-COURT.y*.5+1.065),Vector3(3.01,.14,.04),P.METAL)
	# Align the windows with their neighbours independently of the vestibule ceiling.
	var upper := _facade("HouseUpper",HOUSE+Vector3.UP*STOREY,0,House.VEST_WIDTH,2,P.OLD_BRICK,false)
	var gap := STOREY-2.6
	box(upper,Vector3(0,-gap*.5,-.13),Vector3(House.VEST_WIDTH,gap,.26),P.OLD_BRICK)
	box(upper,Vector3(0,-.12,-.07),Vector3(House.VEST_WIDTH,.16,.32),P.METAL)
	var roof := zone("HouseRoof",Vector3(0,0,HOUSE.z))
	_roofline(roof,COURT.x,3*STOREY,P.OLD_BRICK,Cornice.STEPPED)
	box(roof,Vector3(0,3*STOREY,-2.7),Vector3(COURT.x,.12,5.0),P.STEEL)
	var bins := zone("Dumpsters",Vector3(1.26-COURT.x*.5,0,-END-1.3))
	for i in 2:
		var base := Vector3(0,0,-i*1.31)
		solid(bins,base+Vector3.UP*.59,Vector3(1.64,1.18,1.06))
		box(bins,base+Vector3.UP*.65,Vector3(1.64,1,1.06),P.GRIME_GREEN)
		box(bins,base+Vector3.UP*1.14,Vector3(1.7,.07,1.11),P.METAL)
		_rod(bins,base+Vector3(-.84,1.21,-.54),base+Vector3(.84,1.21,-.54),.055,P.STEEL)
		for side: float in [-1,1]:
			var lid := base+Vector3(side*.43,1.21,0)
			box(bins,lid,Vector3(.85,.088,1.15),P.COAL)
			for rib in range(-2,3):
				box(bins,lid+Vector3(.15*rib,.05,0),Vector3(.068,.036,.98),P.METAL_DARK)
			box(bins,base+Vector3(side*.85,.76,0),Vector3(.1,.16,.8),P.METAL)
			box(bins,base+Vector3(side*.851,.76,.403),Vector3(.067,.11,.012),P.BLACK)
			for dz: float in [-.38,.38]:
				var wheel := base+Vector3(side*.68,.085,dz)
				_rod(bins,wheel-Vector3.RIGHT*.05,wheel+Vector3.RIGHT*.05,.17,P.COAL)
				box(bins,wheel+Vector3.UP*.055,Vector3(.13,.104,.057),P.STEEL)
		for x: float in [-.68,-.24,.24,.68]:
			box(bins,base+Vector3(x,.66,.54),Vector3(.064,.88,.044),P.WALL_TRIM)


func _court_path(ground: StaticBody3D) -> void:
	# Square landing at each turn. Coordinates are relative to the yard centre.
	var width := 1.8
	var stretch := (COURT.y-width)*.5
	for x: float in [0,HOUSE.x]:
		var side := 1.0 if x == 0 else -1.0
		box(ground,Vector3(x,.006,side*(stretch+width)*.5),Vector3(width,.012,stretch),P.COLD_GREY)
		for i in range(1,4):
			box(ground,Vector3(x,.013,side*(width*.5+i*stretch/4)),Vector3(width,.002,.018),P.STEEL)
	box(ground,Vector3(HOUSE.x*.5,.006,0),Vector3(width-HOUSE.x,.012,width),P.COLD_GREY)
	for x: float in [HOUSE.x+width*.5,-width*.5]:
		box(ground,Vector3(x,.013,0),Vector3(.018,.002,width),P.STEEL)
	var branch := (COURT.x-width)*.5
	box(ground,Vector3((COURT.x+width)*.25,.006,0),Vector3(branch,.012,1.36),P.CONCRETE)
	for i in 4:
		box(ground,Vector3(width*.5+i*branch/4,.013,0),Vector3(.018,.002,1.36),P.STEEL)
	# A planted strip around the maple and a smaller bed against the rear facade.
	for bed: Rect2 in [Rect2(1.35,-3.95,3.65,3.15),Rect2(1.35,.8,3.65,3.1),Rect2(-1.95,-4.85,3.1,2.9)]:
		var center := bed.get_center()
		box(ground,Vector3(center.x,.012,center.y),Vector3(bed.size.x,.024,bed.size.y),P.PLANT_LEAF)
		for side: float in [-1,1]:
			box(ground,Vector3(center.x+side*bed.size.x*.5,.03,center.y),Vector3(.08,.06,bed.size.y),P.WALL_TRIM)
			box(ground,Vector3(center.x,.03,center.y+side*bed.size.y*.5),Vector3(bed.size.x,.06,.08),P.WALL_TRIM)


func _car_shadow() -> StandardMaterial3D:
	# Keep ground contact visible beyond the dynamic shadow range.
	var mask := Image.create(64,128,false,Image.FORMAT_RGBA8)
	for y in 128:
		for x in 64:
			var dx := maxf(absf(x-31.5)-17,0)/14
			var dz := maxf(absf(y-63.5)-45,0)/18
			mask.set_pixel(x,y,Color(0,0,0,.76*(1-smoothstep(.05,1,dx*dx+dz*dz))))
	mask.generate_mipmaps()
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ImageTexture.create_from_image(mask)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return mat


func _parked_car(street: StaticBody3D, side: float, shadow: Material) -> void:
	var car := preload("res://assets/models/block/street_sedan.glb").instantiate() as Node3D
	car.position = Vector3(side*13.6,-.12,WALK+1.18)
	car.rotation.y = -side*HALF
	street.add_child(car)
	var body := car.get_node("StreetSedan") as MeshInstance3D
	for i in body.mesh.get_surface_count():
		var original := body.mesh.surface_get_material(i) as StandardMaterial3D
		if original.resource_name == "paint":
			var enamel := original.duplicate() as StandardMaterial3D
			enamel.albedo_color = P.BURGUNDY if side<0 else P.FLAG_NAVY
			enamel.clearcoat_enabled = true
			enamel.clearcoat = .46
			enamel.clearcoat_roughness = .23
			body.set_surface_override_material(i,enamel)
		elif original.resource_name == "glass":
			var glass := original.duplicate() as StandardMaterial3D
			glass.rim_enabled = true
			glass.rim = .23
			glass.rim_tint = .65
			body.set_surface_override_material(i,glass)
	var plate := "JKP 728" if side<0 else "GRD 513"
	sign_label(car,Vector3(0,.425,2.311),plate,.071,P.COAL)
	sign_label(car,Vector3(0,.663,-2.264),plate,.071,P.COAL,PI)
	var patch := MeshInstance3D.new()
	patch.mesh = PlaneMesh.new()
	patch.scale = Vector3(1.13,1,2.62)
	patch.position.y = .004
	patch.material_override = shadow
	patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car.add_child(patch)
	solid(street,car.position+Vector3.UP*.64,Vector3(4.58,1.28,1.77))


func _street_details() -> void:
	var street := zone("StreetDetails")
	var shadow := _car_shadow()
	for side: float in [-1,1]:
		_parked_car(street,side,shadow)
	var trees := preload("res://scripts/world/YardDetails.gd").new()
	add_child(trees)
	var sites: Array[Vector3] = [
		Vector3(-10.3,0,1.85), Vector3(9,0,1.85),
		Vector3(-12,0,FAR-1.9), Vector3(5.6,0,FAR-1.9),
		Vector3(3.55,.024,-END-2.75),
	]
	for i in sites.size():
		var base := sites[i]
		box(street,base+Vector3.UP*.01,Vector3(1.05,.02,1.05),P.WOOD_DARK)
		if base.z>0:
			for side: float in [-1,1]:
				box(street,base+Vector3(side*.51,.022,0),Vector3(.04,.024,1.06),P.STEEL)
				box(street,base+Vector3(0,.022,side*.51),Vector3(.98,.024,.04),P.STEEL)
				for slot in range(-7,8):
					var gap := .22 if absi(slot)<4 else .0
					box(street,base+Vector3(slot*.065,.024,side*(.5+gap)*.5),Vector3(.028,.014,.5-gap),P.METAL)
		solid(street,base+Vector3.UP*1.25,Vector3(.34,2.5,.34))
		trees.add_autumn_tree(base,6.6 + .35*(i%3),107+i)
	var pendant := Vector3(2.6,3.46,-END-3.2)
	for side: float in [-1,1]:
		var anchor := Vector3(side*COURT.x*.5,4.48,pendant.z)
		var last := pendant+Vector3.UP*.28
		for j in range(1,9):
			var t := j/8.0
			var point := (pendant+Vector3.UP*.28).lerp(anchor,t)-Vector3.UP*.65*t*(1-t)
			_rod(street,last,point,.018,P.COAL)
			last = point
	_rod(street,pendant,pendant+Vector3.UP*.29,.043,P.STEEL)
	_batch(street,_round,material(P.METAL_DARK),pendant,Vector3(.51,.22,.51),Vector3.ZERO)
	_batch(street,_round,material(P.STAIR_BULB,true),pendant-Vector3.UP*.1,Vector3(.31,.21,.31),Vector3.ZERO)
	var yard := spot(street,pendant-Vector3.UP*.26,Vector3(.23,0,-END-3.8),Color("e7ac6a"),2.35,6.15,41)
	yard.light_cull_mask = 1
