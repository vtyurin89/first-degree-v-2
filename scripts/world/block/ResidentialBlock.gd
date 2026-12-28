extends "res://scripts/world/block/ResidentialScene.gd"

const Store := preload("res://scripts/world/block/CornerStore.gd")
const House := preload("res://scripts/world/block/Walkup.gd")
const STREET := 92.0
const WALK := 3.0
const ROAD := 9.0
const FAR := WALK*2+ROAD
const STOP := -29.0
const SHOP := 31.0
const PASSAGE := 3.6
const BEND := 9.0
const SHIFT := 5.0
const END := 20.0
const COURT := Vector2(12,10)
const HOUSE := Vector3(8,0,-END-COURT.y)
const STREET_LAMPS := [-42,-24,-9,6,22,40]
const SPAWNS := {
	"bus_stop": Vector3(STOP-3.3,.035,1.98),
	"storefront": Vector3(SHOP+Store.ENTRY,.035,1.6),
	"apartment": HOUSE+Vector3(House.APARTMENT_X,(House.STOREYS-1)*House.FLOOR+.035,-House.VEST-1.3),
}


# Move pre-expansion saves with their floor, keeping the old ramp height.
func legacy_walkup_position(saved: Vector3) -> Vector3:
	var local := saved - HOUSE
	var depth := -local.z
	if depth <= 0 or depth > 10.4 or absf(local.x) > 3.4:
		return saved
	if depth < 3.0:
		local.z = -depth * House.VEST / 3.0
	elif depth < 5.75:
		local.z = -House.VEST - (depth - 3.0) * House.HALL / 2.75
	else:
		local.z = -House.HEAD - (depth - 5.75)
		local.x *= House.HALF_WIDTH / 1.53
	return HOUSE + local


func _ready() -> void:
	if GameManager.arrival == "bus_stop":
		GameManager.time_of_day = GameManager.TimeOfDay.NIGHT
	if GameManager.arrival.is_empty():
		GameManager.set_state(GameManager.GameState.EXPLORATION_3D)
	_night()
	_street()
	_frontages()
	_shelter()
	_alley()
	_yard()
	var store := Store.new()
	store.name = "CornerStore"
	store.position.x = SHOP
	add_child(store)
	var home := House.new()
	home.name = "Walkup"
	home.position = HOUSE
	home.apartment_requested.connect(_apartment)
	add_child(home)
	bake()
	for id in SPAWNS:
		var marker := Marker3D.new()
		marker.name = id
		marker.position = SPAWNS[id]
		add_child(marker)
	player.position = SPAWNS.get(GameManager.arrival,SPAWNS.bus_stop)
	match GameManager.arrival:
		"apartment": player.rotation.y = 0.0
		"storefront": player.rotation.y = 0.0
		_: player.rotation.y = -HALF+.055
	_hud()
	SaveManager.load_completed.connect(_check_spawn)


func _check_spawn(success: bool) -> void:
	if not success:
		return
	var probe := player.global_transform
	probe.origin.y += .06
	if player.position.y < -.5 or player.test_move(probe,Vector3.ZERO,null,.001,true):
		player.position = SPAWNS.bus_stop


func _apartment(id: String) -> void:
	if GameManager.EXITS.has(id):
		GameManager.travel(id)


func _street() -> void:
	var asphalt := zone("Road")
	var span := STREET+92
	box(asphalt,Vector3(0,-.24,FAR*.5),Vector3(span,.24,ROAD),P.ASPHALT,true)
	for i in range(-15,16):
		box(asphalt,Vector3(i*6,-.118,FAR*.5),Vector3(2.55,.004,.105),P.PAPER_SHADE)
	for side in [0,1]:
		var pavement := zone("Sidewalk%d" % side, Vector3(0,0,FAR*side),side*PI)
		box(pavement,Vector3(0,-.13,WALK*.5),Vector3(span,.26,WALK),P.CONCRETE)
		# Sloped collision at the curb lets the capsule cross either way.
		solid(pavement,Vector3(0,-.15,(WALK-.18)*.5),Vector3(span,.3,WALK-.18))
		solid(pavement,Vector3(0,-.124,WALK+.024),Vector3(span,.16,.41),Vector3(atan(.12/.36),0,0))
		box(pavement,Vector3(0,-.06,WALK-.09),Vector3(span,.124,.19),P.METAL_LIGHT)
		for i in range(-30,31):
			box(pavement,Vector3(i*2,.001,(WALK-.2)*.5),Vector3(.018,.002,WALK-.2),P.METAL)
	var lights := zone("StreetLights")
	for i in STREET_LAMPS.size():
		var near_side := i not in [0,2,4]
		var z := WALK-.3 if near_side else FAR-WALK+.3
		var direction := 1 if near_side else -1
		var foot := Vector3(STREET_LAMPS[i],0,z)
		box(lights,foot+Vector3.UP*2.68,Vector3(.115,5.36,.115),P.METAL_DARK,true)
		box(lights,foot+Vector3.UP*.26,Vector3(.27,.52,.27),P.COAL,true)
		box(lights,foot+Vector3(0,5.3,direction*.68),Vector3(.12,.12,1.46),P.METAL)
		var source := foot+Vector3(0,5.17,direction*1.38)
		box(lights,source,Vector3(.44,.15,.77),P.METAL_DARK)
		box(lights,source-Vector3.UP*.09,Vector3(.39,.045,.63),P.SODIUM,false,Vector3.ZERO,true)
		lamp(lights,source-Vector3.UP*.2,P.SODIUM,5.6,10.6)
	for side in [-1,1]:
		var end := zone("WestWorks" if side<0 else "EastWorks",Vector3(side*STREET*.5,0,0))
		for i in 6:
			var pos := Vector3(0,.45,(i+.5)*FAR/6)
			box(end,pos,Vector3(.65,.92,FAR/6-.04),P.CONCRETE,true)
			box(end,pos+Vector3.UP*.48,Vector3(.4,.13,FAR/6-.06),P.CARDBOARD)
			if i%2==0:
				box(end,pos+Vector3.UP*.65,Vector3(.13,.21,.13),P.SODIUM,false,Vector3.ZERO,true)
		box(end,Vector3(18*side,4,FAR*.5),Vector3(6,1.25,FAR),P.STEEL)
		for z in [WALK,FAR-WALK]:
			box(end,Vector3(18*side,1.8,z),Vector3(3,3.8,1.3),P.CONCRETE)
		box(end,Vector3(89*side,6,FAR*.5),Vector3(4,12,FAR+4),P.DARK_BRICK)


func _frontages() -> void:
	var half := PASSAGE*.5
	var left := SHOP-Store.WIDTH*.5
	var right := SHOP+Store.WIDTH*.5
	_strip(-92,-half,0)
	_strip(half,left,0)
	_strip(right,92,0)
	_strip(-92,92,FAR)
	var upper := _facade("AboveStore",Vector3(SHOP,Store.HEIGHT+.13,0),0,Store.WIDTH,3,P.DARK_BRICK,false)
	box(upper,Vector3(0,4.69,-Store.DEPTH*.5-.2),Vector3(Store.WIDTH,9.38,Store.DEPTH),P.DARK_BRICK)


func _strip(start: float, end: float, z: float) -> void:
	var count := maxi(1,roundi((end-start)/14))
	var w := (end-start)/count
	for i in count:
		var x := start+(i+.5)*w
		var brick: Color = [P.OLD_BRICK,P.DARK_BRICK,P.DARK_BROWN][i%3]
		var root := _facade("Facade%d_%d" % [x,z],Vector3(x,0,z),PI if z else 0.0,w,3+i%3,brick,true)
		# Close exposed party walls above the lower adjoining roofs.
		var h := (3+i%3)*3.15
		box(root,Vector3(0,h*.5,-4.22),Vector3(w-.04,h,8),brick)
		box(root,Vector3(0,h,-4.18),Vector3(w,.18,8),P.STEEL)
		closed_door(root,Vector3.ZERO,0,P.GRIME_GREEN)
		box(root,Vector3(0,2.34,.32),Vector3(2.3,.19,.8),P.WALL_TRIM)
		if i%2:
			_fire_escape(root,w*.22)


func _facade(id: String, pos: Vector3, yaw: float, w: float, floors: int, brick: Color, ground := true) -> StaticBody3D:
	var root := zone(id,pos,yaw)
	var h := floors*3.15
	box(root,Vector3(0,h*.5,-.13),Vector3(w,h,.26),brick,ground)
	box(root,Vector3(0,h,-.1),Vector3(w,.31,.54),P.WALL_TRIM)
	box(root,Vector3(0,.26,-.08),Vector3(w,.52,.23),P.CONCRETE)
	box(root,Vector3(0,3.03,-.07),Vector3(w,.16,.32),P.METAL)
	var columns := maxi(1,floori(w/2.38))
	for i in columns:
		var x := w*((i+.5)/columns-.5)
		for j in floors:
			if ground and j==0 and absf(x)<1.28:
				continue
			var center := Vector3(x,1.75+j*3.15,.04)
			var on := posmod(i*13+j*7+roundi(pos.x*3+pos.z),17)<3
			box(root,center,Vector3(1.25,1.68,.11),P.COAL)
			box(root,center+Vector3(0,0,.062),Vector3(1.05,1.49,.02),P.FADED_BEIGE if on else P.WINDOW_NIGHT,false,Vector3.ZERO,on)
			box(root,center+Vector3(0,.14,.086),Vector3(1.12,.063,.04),P.WALL_TRIM)
			box(root,center+Vector3(0,-.83,.04),Vector3(1.39,.11,.22),P.CONCRETE)
	return root


func _fire_escape(root: StaticBody3D, x: float) -> void:
	for level in [1,2]:
		var base := Vector3(x,level*3.15+.46,.65)
		box(root,base,Vector3(3.55,.11,1.32),P.METAL_DARK)
		box(root,base+Vector3(0,1,.64),Vector3(3.55,.07,.07),P.METAL_DARK)
		for i in 13:
			box(root,base+Vector3((i-6)*.29,.5,.64),Vector3(.035,1,.035),P.METAL_DARK)
	for i in 15:
		box(root,Vector3(x-1.48+i*.2,3.7+i*.21,.69),Vector3(.24,.07,.86),P.STEEL)
	box(root,Vector3(x,5.96,1.11),Vector3(4.35,.06,.06),P.METAL_DARK,false,Vector3(0,0,.81))


func _shelter() -> void:
	var root := zone("BusShelter",Vector3(STOP,0,.28))
	for side in [-1,1]:
		for z in [0,1.12]:
			box(root,Vector3(1.93*side,1.19,z),Vector3(.075,2.38,.075),P.METAL,true)
		box(root,Vector3(1.93*side,1.23,.56),Vector3(.04,2.12,1.12),P.GLASS_TINT,true)
		box(root,Vector3(1.08*side,.23,.43),Vector3(.09,.46,.37),P.METAL_DARK)
	box(root,Vector3(0,1.22,0),Vector3(3.86,2.14,.045),P.GLASS_TINT,true)
	box(root,Vector3(0,2.39,.61),Vector3(4.1,.18,1.57),P.GRIME_GREEN,true)
	box(root,Vector3(0,.48,.45),Vector3(2.92,.1,.45),P.WOOD,true)
	box(root,Vector3(0,.82,.22),Vector3(2.92,.34,.06),P.WOOD)
	box(root,Vector3(.97,1.58,.073),Vector3(.93,.98,.07),P.METAL_DARK)
	box(root,Vector3(.97,1.58,.116),Vector3(.79,.86,.02),P.PAPER_AGED)
	for i in 7:
		box(root,Vector3(.97,1.32+i*.086,.134),Vector3(.64,.021,.01),P.METAL)
	box(root,Vector3(2.4,1.24,2.4),Vector3(.063,2.48,.063),P.METAL_LIGHT,true)
	box(root,Vector3(2.4,2.3,2.4),Vector3(.066,.72,.72),P.FLAG_NAVY)
	sign_label(root,Vector3(2.35,2.3,2.4),"BUS\nSTOP",.184,P.COLD_WHITE,-HALF)


func _alley() -> void:
	var half := PASSAGE*.5
	var far_turn := BEND+PASSAGE
	var paving := zone("Alley")
	box(paving,Vector3(0,-.1,-BEND*.5),Vector3(PASSAGE,.2,BEND),P.FLOOR_TILE_ALT,true)
	box(paving,Vector3(SHIFT*.5,-.1,-BEND-half),Vector3(SHIFT+PASSAGE,.2,PASSAGE),P.FLOOR_TILE_ALT,true)
	box(paving,Vector3(SHIFT,-.1,-(END+far_turn)*.5),Vector3(PASSAGE,.2,END-far_turn),P.FLOOR_TILE_ALT,true)
	var west := _facade("AlleyWest",Vector3(-half,0,-far_turn*.5),HALF,far_turn,4,P.DARK_BRICK)
	var east := _facade("AlleyEast",Vector3(half,0,-BEND*.5),-HALF,BEND,4,P.OLD_BRICK)
	_fire_escape(west,-.9)
	_utilities(east,1.4)
	var recess := _facade("ServiceBay",Vector3(SHIFT*.5-half,0,-far_turn),0,SHIFT,4,P.DARK_BRICK)
	closed_door(recess,Vector3.ZERO,0,P.METAL)
	for side in [-1,1]:
		box(recess,Vector3(side*.9,1.4,.36),Vector3(.34,2.8,.72),P.DARK_BRICK,true)
	box(recess,Vector3(0,2.78,.37),Vector3(2.2,.19,.81),P.CONCRETE)
	_facade("Dogleg",Vector3(SHIFT*.5+half,0,-BEND),PI,SHIFT,4,P.OLD_BRICK)
	_facade("BackWest",Vector3(SHIFT-half,0,-(END+far_turn)*.5),HALF,END-far_turn,4,P.DARK_BRICK)
	var back := _facade("BackEast",Vector3(SHIFT+half,0,-(END+BEND)*.5),-HALF,END-BEND,4,P.DARK_BRICK)
	_utilities(back,-2.1)
	box(back,Vector3(2.8,3,.24),Vector3(.36,.23,.49),P.STAIR_BULB,false,Vector3.ZERO,true)
	lamp(back,Vector3(2.8,2.78,.55),P.STAIR_BULB,1.32,5.9,true)


func _utilities(root: StaticBody3D, x: float) -> void:
	for i in 2:
		box(root,Vector3(x+i*.29,5.2,.19),Vector3(.13,10.4,.14),P.METAL_DARK,true)
	box(root,Vector3(x-1.1,2.4,.23),Vector3(1.55,.72,.45),P.METAL)
	for i in 5:
		box(root,Vector3(x-1.1,2.16+.115*i,.46),Vector3(1.32,.065,.025),P.COAL)


func _yard() -> void:
	var ground := zone("Courtyard",Vector3(COURT.x*.5,0,-END-COURT.y*.5))
	box(ground,Vector3.DOWN*.12,Vector3(COURT.x,.24,COURT.y),P.CONCRETE,true)
	var west := _facade("CourtWest",Vector3(0,0,ground.position.z),HALF,COURT.y,4,P.OLD_BRICK)
	_fire_escape(west,1.3)
	closed_door(west,Vector3.ZERO,0,P.STEEL)
	var east := _facade("CourtEast",Vector3(COURT.x,0,ground.position.z),-HALF,COURT.y,4,P.DARK_BRICK)
	_utilities(east,1.5)
	var opening := SHIFT-PASSAGE*.5
	_facade("CourtLeft",Vector3(opening*.5,0,-END),PI,opening,4,P.DARK_BRICK)
	var right := COURT.x-SHIFT-PASSAGE*.5
	_facade("CourtRight",Vector3(COURT.x-right*.5,0,-END),PI,right,4,P.OLD_BRICK)
	var start := HOUSE.x-House.VEST_WIDTH*.5
	var finish := COURT.x-HOUSE.x-House.VEST_WIDTH*.5
	_facade("HouseWest",Vector3(start*.5,0,HOUSE.z),0,start,3,P.OLD_BRICK)
	_facade("HouseEast",Vector3(COURT.x-finish*.5,0,HOUSE.z),0,finish,3,P.OLD_BRICK)
	var upper := _facade("HouseUpper",HOUSE+Vector3.UP*2.6,0,House.VEST_WIDTH,2,P.OLD_BRICK,false)
	box(upper,Vector3(0,6.57,-.16),Vector3(House.VEST_WIDTH,.59,.3),P.OLD_BRICK)
	var bins := zone("Dumpsters",Vector3(1.26,0,-END-1.3))
	for i in 2:
		box(bins,Vector3(0,.59,-i*1.31),Vector3(1.64,1.18,1.06),P.GRIME_GREEN,true)
		box(bins,Vector3(0,1.21,-i*1.31),Vector3(1.72,.12,1.15),P.COAL)
