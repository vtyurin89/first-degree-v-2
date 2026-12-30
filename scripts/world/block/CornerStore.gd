extends "res://scripts/world/block/BlockKit.gd"

const TITLE := "MILLER'S"
const WIDTH := 9.2
const DEPTH := 7.3
const HEIGHT := 3.15
const OUTER_WALL := .08
const ENTRY := WIDTH*.5 - 1.35
const PACKS := [P.BURGUNDY, P.CASE_FILE_TAN, P.FLAG_NAVY, P.BRANDY, P.GRIME_GREEN, P.COLD_WHITE]


func _ready() -> void:
	_front()
	_sales_floor()
	_fittings()
	bake()


func _front() -> void:
	var front := zone("Storefront")
	for side: float in [-1, 1]:
		var edge := WIDTH * .5 * side
		var jamb := ENTRY + side * DOOR_W * .5
		var w := absf(edge - jamb)
		var x := (edge + jamb) * .5
		box(front, Vector3(x,.26,0), Vector3(w,.52,.18), P.GRIME_GREEN, true)
		box(front, Vector3(x,1.48,0), Vector3(w,1.92,.035), Color(P.GLASS_TINT,.115), true)
		for i in ceili(w / .4):
			box(front, Vector3(jamb + side*i*.4,1.48,.04), Vector3(.022,1.92,.03), P.METAL_DARK)
		box(front, Vector3(x,1.1,.05), Vector3(w,.04,.04), P.METAL_DARK)
		box(front, Vector3(edge-side*.08,1.24,0), Vector3(.18,2.48,.24), P.METAL_DARK)
	box(front, Vector3(ENTRY,2.3,0), Vector3(DOOR_W,.3,.12), P.METAL_DARK,true)
	box(front, Vector3(0,(HEIGHT+2.44)*.5,0), Vector3(WIDTH+.02,HEIGHT-2.44,.34), P.PAPER_AGED,true)
	box(front, Vector3(0,HEIGHT,.14), Vector3(WIDTH+.14,.09,.5), P.METAL_DARK)
	sign_label(front, Vector3(0,2.81,.181), TITLE, .58, P.COAL)
	for i in 31:
		var width := WIDTH/31
		var x := (i-15)*width
		var cloth := P.GRIME_GREEN if i%2==0 else P.FADED_BEIGE
		box(front,Vector3(x,2.37,.57),Vector3(width,.045,1.05),cloth,false,Vector3(.21,0,0))
		box(front,Vector3(x,2.205,1.08),Vector3(width,.12,.045),cloth)
	for x: float in [-3.1,0,3.1]:
		box(front,Vector3(x,3.23,.42),Vector3(.07,.07,.83),P.STEEL)
		box(front,Vector3(x,3.13,.79),Vector3(.32,.12,.23),P.STEEL)
		box(front,Vector3(x,3.05,.79),Vector3(.25,.04,.16),P.SODIUM,false,Vector3.ZERO,true)
		lamp(front,Vector3(x,2.98,.86),P.SODIUM,1.7,2.6)
	box(front, Vector3(-1.4,2,.09), Vector3(1.92,.39,.08), P.COAL)
	sign_label(front,Vector3(-1.4,2,.14),"OPEN 24 HOURS",.2,P.SODIUM)
	for i in 2:
		var poster := Vector3(-3.25+i*.73,1.31,.08)
		box(front,poster,Vector3(.6,.86,.02), P.PAPER_AGED if i==0 else P.GRIME_GREEN)
		box(front,poster+Vector3(0,.31,.013),Vector3(.54,.13,.005),PACKS[i])
		for j in 3:
			_bottle(front,poster+Vector3((j-1)*.15,-.23,.018),PACKS[i+j],1.35,.01)
		box(front,poster+Vector3(0,-.31,.013),Vector3(.46,.035,.005),P.PAPER)
	# Stacked cartons on the inside sill, visible from the street.
	box(front,Vector3(-.58,.51,-.18),Vector3(5.7,.04,.33),P.WOOD_LIGHT)
	for row in 3:
		for col in 5-row*2:
			var base := Vector3(.84+col*.37+row*.37,.53+row*.18,-.19)
			box(front,base+Vector3.UP*.09,Vector3(.36,.18,.24),P.CARDBOARD)
			box(front,base+Vector3(0,.09,.122),Vector3(.36,.075,.006),P.BURGUNDY)
			box(front,base+Vector3(0,.09,.127),Vector3(.12,.11,.006),P.PAPER)
	box(front,Vector3(0,2.4,.72),Vector3(WIDTH-.9,.072,.11),P.STORE_LIGHT,false,Vector3.ZERO,true)
	lamp(front,Vector3(.4,2.23,.84),P.SODIUM,2.15,5.3)
	# Swing out to the pavement to leave the cross-aisle clear at the checkout.
	var door := doorway(front,"block:shop",Vector3(ENTRY,0,0),Callable(),_store_leaf())
	door.rotation.y = 0


func _store_leaf() -> Node3D:
	# Door3D scales the unit-width leaf from its hinge. Positive Z faces the street.
	var leaf := Node3D.new()
	for x: float in [.04,.96]:
		leaf_part(leaf,Vector3(x,1.075,0),Vector3(.08,2.15,.06),P.METAL_DARK)
	leaf_part(leaf,Vector3(.5,2.1,0),Vector3(.84,.1,.06),P.METAL_DARK)
	leaf_part(leaf,Vector3(.5,.14,0),Vector3(.84,.28,.06),P.METAL_DARK)
	leaf_part(leaf,Vector3(.5,.14,0),Vector3(.83,.21,.066),P.METAL)
	leaf_part(leaf,Vector3(.5,1.165,0),Vector3(.84,1.77,.014),Color(P.GLASS_TINT,.15))
	leaf_part(leaf,Vector3(.5,1.04,0),Vector3(.84,.064,.056),P.METAL_DARK)
	# Outside pull, inside push bar and closer.
	for y: float in [.89,1.29]:
		leaf_part(leaf,Vector3(.96,y,.065),Vector3(.03,.03,.08),P.CHROME)
	leaf_part(leaf,Vector3(.96,1.09,.105),Vector3(.03,.44,.032),P.CHROME)
	leaf_part(leaf,Vector3(.5,1.04,-.049),Vector3(.92,.04,.048),P.CHROME)
	leaf_part(leaf,Vector3(.19,2.09,-.065),Vector3(.24,.08,.07),P.METAL)
	# Faded decals on the glass near the latch.
	leaf_part(leaf,Vector3(.81,1.47,.01),Vector3(.14,.09,.004),P.PAPER_AGED)
	leaf_part(leaf,Vector3(.81,1.49,.013),Vector3(.14,.026,.004),P.OLD_BRICK)
	leaf_part(leaf,Vector3(.83,1.38,.01),Vector3(.1,.055,.004),P.GRIME_GREEN)
	return leaf


func _sales_floor() -> void:
	var hall := zone("SalesFloor")
	box(hall,Vector3(0,-.12,-DEPTH*.5),Vector3(WIDTH,.24,DEPTH),P.COLD_GREY,true)
	box(hall,Vector3(0,HEIGHT+.08,-DEPTH*.5),Vector3(WIDTH,.16,DEPTH),P.WALL_MAIN,true)
	for side in [-1,1]:
		# The alley supplies the brick outer half of the right wall.
		var depth := .16 - OUTER_WALL if side > 0 else .16
		var x: float = side*(WIDTH*.5-.16+depth*.5)
		box(hall,Vector3(x,HEIGHT*.5,-DEPTH*.5),Vector3(depth,HEIGHT,DEPTH),P.WALL_LOWER,true)
	box(hall,Vector3(-OUTER_WALL*.5,HEIGHT*.5,-DEPTH),Vector3(WIDTH-OUTER_WALL,HEIGHT,.2),P.WALL_MAIN,true)
	var service := zone("Stockroom",Vector3(-WIDTH*.5,0,-DEPTH))
	box(service,Vector3(1,1.5,1.5),Vector3(2,3,.15),P.WALL_DARK,true)
	box(service,Vector3(2,1.5,.75),Vector3(.15,3,1.5),P.WALL_DARK,true)
	closed_door(service,Vector3(1,0,1.58),0,P.METAL)
	for x in [-2.3,2.3]:
		for z in [-1.65,-5.25]:
			box(hall, Vector3(x,HEIGHT-.09,z),Vector3(2.3,.1,.37),P.STORE_LIGHT,false,Vector3.ZERO,true)
			lamp(hall,Vector3(x,HEIGHT-.34,z),P.STORE_LIGHT.lerp(P.SODIUM,.46),2.35,5.2)


func _fittings() -> void:
	var fixtures := zone("Merchandise")
	# Checkout, tobacco cabinet and security camera.
	box(fixtures,Vector3(-2.42,.5,-2.35),Vector3(.6,1,2.4),P.WOOD,true)
	box(fixtures,Vector3(-2.42,1.03,-2.35),Vector3(.68,.08,2.48),P.PAPER_AGED)
	box(fixtures,Vector3(-2.4,1.2,-1.7),Vector3(.43,.26,.45),P.PLASTIC_BEIGE)
	box(fixtures,Vector3(-2.4,1.115,-1.7),Vector3(.45,.075,.47),P.METAL_DARK)
	box(fixtures,Vector3(-2.28,1.4,-1.7),Vector3(.14,.15,.42),P.PLASTIC_BEIGE)
	box(fixtures,Vector3(-2.207,1.41,-1.7),Vector3(.01,.08,.33),P.WINDOW_NIGHT)
	for row in 4:
		for key in 6:
			box(fixtures,Vector3(-2.57+row*.056,1.34,-1.85+key*.06),Vector3(.045,.025,.05),P.COAL if key<5 else P.BURGUNDY)
	# Counter display trays.
	for tray in 3:
		var origin := Vector3(-2.25,1.07,-2.82+tray*.28)
		box(fixtures,origin+Vector3.UP*.035,Vector3(.29,.07,.25),P.WOOD_DARK)
		for slot in 5:
			box(fixtures,origin+Vector3(-.1+slot*.05,.093,0),Vector3(.043,.06,.21),PACKS[tray+1])
	box(fixtures,Vector3(-4.35,1.6,-2.37),Vector3(.17,1.35,2.12),P.METAL,true)
	for i in 6:
		box(fixtures,Vector3(-4.21,.98+i*.21,-2.37),Vector3(.14,.025,2),P.METAL_DARK)
		for j in 18:
			var pack := Vector3(-4.21,1.07+i*.21,-3.305+j*.11)
			box(fixtures,pack,Vector3(.095,.15,.1),P.PAPER)
			box(fixtures,pack+Vector3(.049,.025,0),Vector3(.006,.06,.1),PACKS[(i+floori(j/3.0))%6])
	box(fixtures,Vector3(WIDTH*.5-.44,2.86,-.42),Vector3(.21,.17,.41),P.COAL,false,Vector3(-.42,.8,0))
	# Crosswise gondolas leave continuous aisles to the checkout and coolers.
	for z: float in [-1.95,-3.75]:
		box(fixtures,Vector3(.65,.63,z),Vector3(3.2,1.26,.14),P.METAL_LIGHT)
		solid(fixtures,Vector3(.65,.63,z),Vector3(3.2,1.26,.64))
		for i in 4:
			box(fixtures,Vector3(.65,.13+i*.36,z),Vector3(3.2,.085,.64),P.PLASTIC_BEIGE)
			for side: float in [-1,1]:
				for j in 16:
					var variant := i*5+j+int(side)+roundi(-z)
					if variant%13 == 0:
						continue
					var base := Vector3(-.85+j*.2,.1725+i*.36,z+side*.205)
					var style := floori(variant/3.0)%PACKS.size()
					if i == 1 or (i == 3 and j<8):
						_bottle(fixtures,base,PACKS[style])
					else:
						var h := .19+.032*(style%4)
						box(fixtures,base+Vector3.UP*h*.5,Vector3(.173,h,.16),PACKS[style])
						box(fixtures,base+Vector3(0,h*.64,side*.082),Vector3(.14,.054,.006),P.PAPER_AGED)
	var back := -DEPTH+.39
	solid(fixtures,Vector3(.9,1.07,back),Vector3(4.8,2.14,.57))
	box(fixtures,Vector3(.9,1.07,back-.24),Vector3(4.8,2.14,.09),P.WALL_DARK)
	for y: float in [.1,2.04]:
		box(fixtures,Vector3(.9,y,back),Vector3(4.8,.2,.57),P.METAL_DARK)
	for i in 5:
		box(fixtures,Vector3(-1.5+i*1.2,1.07,back),Vector3(.09,1.74,.57),P.METAL)
	for i in 4:
		var x := -.9+i*1.2
		box(fixtures,Vector3(x,1.07,back+.3),Vector3(1.1,1.74,.018),Color(P.GLASS_TINT,.19))
		box(fixtures,Vector3(x+.49,1.07,back-.1),Vector3(.03,1.7,.03),P.STORE_LIGHT,false,Vector3.ZERO,true)
		for row in 5:
			var shelf := Vector3(x,.23+row*.34,back+.05)
			box(fixtures,shelf,Vector3(1.1,.03,.44),P.CHROME)
			for j in 7:
				if (j+row*3+i)%17 != 0:
					_bottle(fixtures,shelf+Vector3((j-3)*.136,.015,.09),PACKS[(i+row)%6])
		box(fixtures,Vector3(x,1.95,back+.335),Vector3(1,.055,.025),P.STORE_LIGHT,false,Vector3.ZERO,true)
		box(fixtures,Vector3(x-.45,1,back+.37),Vector3(.035,.64,.08),P.BLACK)
	var shelf_x := WIDTH/2-.38
	solid(fixtures,Vector3(shelf_x,1,-3.15),Vector3(.45,2,3.35))
	for z: float in [-4.79,-3.15,-1.51]:
		box(fixtures,Vector3(shelf_x,1,z),Vector3(.45,2,.06),P.WOOD_DARK)
	for i in 6:
		box(fixtures,Vector3(shelf_x,.16+i*.36,-3.15),Vector3(.45,.085,3.35),P.WOOD)
		for j in 23:
			if j == 11 or (i*7+j)%19 == 0:
				continue
			var style := (i+floori(j/4.0))%6
			_bottle(fixtures,Vector3(shelf_x-.11,.2025+i*.36,-4.69+j*.14),PACKS[style],.88+.08*(style%3))

	_npc_position("Cashier",Vector3(-3.5,0,-1.8),-HALF)
	_npc_position("CoolerCustomer",Vector3(1.5,0,back+1),0)


func _bottle(root: StaticBody3D, base: Vector3, label: Color, scale_factor := 1.0, depth := .1) -> void:
	var body := P.DARK_BROWN if label == P.CASE_FILE_TAN or label == P.BURGUNDY else P.GRIME_GREEN
	var up := Vector3.UP*scale_factor
	box(root,base+up*.1,Vector3(.1,.2,depth)*scale_factor,body)
	box(root,base+up*.235,Vector3(.046,.07,depth*.46)*scale_factor,body)
	box(root,base+up*.28,Vector3(.05,.02,depth*.5)*scale_factor,P.CHROME)
	box(root,base+up*.1,Vector3(.104,.094,depth*1.05)*scale_factor,label)


func _npc_position(id: String, pos: Vector3, yaw: float) -> void:
	var marker := Marker3D.new()
	marker.name = id
	marker.position = pos
	marker.rotation.y = yaw
	add_child(marker)
