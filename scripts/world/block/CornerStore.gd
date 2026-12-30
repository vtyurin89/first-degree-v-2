extends "res://scripts/world/block/BlockKit.gd"

const TITLE := "MILLER'S"
const WIDTH := 9.2
const DEPTH := 7.3
const HEIGHT := 3.15
const OUTER_WALL := .08
const ENTRY := WIDTH*.5 - 1.35
const Catalog := preload("res://scripts/products/ProductCatalog.gd")
const Display := preload("res://scripts/products/ProductDisplay.gd")
const TUBE := Color("a4c3af")
const SIGN_LIGHT := Color("ffbf75")
const SHEET_METAL := Color("998e70")
const TRIM := Color("733b32")
const CARPET := Color("413938")
const LAMINATE := Color("9d8a69")
const RUST := Color("795035")
var _sheet := QuadMesh.new()


static func contains_view(pos: Vector3) -> bool:
	return pos.y>0 and pos.y<HEIGHT and absf(pos.x)<WIDTH*.5-.16 and pos.z<-.15 and pos.z> -DEPTH+.1


func _ready() -> void:
	_finishes()
	_front()
	_sales_floor()
	_fittings()
	bake()


func _finishes() -> void:
	var grain := ImageTexture.create_from_image(surface_grain(117,.092,.064))
	for color: Color in [P.WOOD,P.WOOD_LIGHT,P.WOOD_DARK,P.CARDBOARD,P.METAL,P.METAL_DARK,P.METAL_LIGHT,P.PLASTIC_BEIGE,SHEET_METAL,TRIM,CARPET,LAMINATE,RUST]:
		var mat := material(color)
		mat.albedo_texture = grain
		mat.roughness_texture = grain
		if color in [P.WOOD,P.WOOD_LIGHT,P.WOOD_DARK]:
			mat.uv1_triplanar = true
			mat.uv1_world_triplanar = true
			mat.uv1_scale = Vector3(3.2,.25,3.2)
			mat.roughness = .63
		elif color in [P.METAL,P.METAL_DARK,P.METAL_LIGHT,SHEET_METAL]:
			mat.metallic = .23
			mat.roughness = .59
	material(LAMINATE).roughness = .49
	material(P.CHROME).metallic = .55
	material(P.CHROME).roughness = .38
	material(TUBE,true).emission_energy_multiplier = .66
	material(P.STORE_LIGHT,true).emission_energy_multiplier = .72
	material(SIGN_LIGHT,true).emission_energy_multiplier = .85


func _surface(texture: Texture2D) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = texture
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.texture_repeat = false
	mat.roughness = .93
	return mat


func _interior_surfaces(hall: StaticBody3D, service: StaticBody3D) -> void:
	# One UV layout for the whole floor keeps wear aligned to the fixtures.
	var vinyl := _surface(preload("res://assets/materials/millers/vinyl.png"))
	vinyl.roughness_texture = preload("res://assets/materials/millers/vinyl_roughness.png")
	vinyl.normal_enabled = true
	vinyl.normal_texture = preload("res://assets/materials/millers/vinyl_normal.png")
	vinyl.normal_scale = .62
	_batch(hall,_sheet,vinyl,Vector3(0,.002,-DEPTH*.5),Vector3(WIDTH,DEPTH,1),Vector3.LEFT*HALF)
	var ceiling := _surface(preload("res://assets/materials/millers/acoustic.png"))
	_batch(hall,_sheet,ceiling,Vector3(0,HEIGHT-.004,-DEPTH*.5),Vector3(WIDTH,DEPTH,1),Vector3.RIGHT*HALF)
	var paint := _surface(preload("res://assets/materials/millers/paint.png"))
	for side: float in [-1,1]:
		var x := side*(WIDTH*.5-.165)
		_batch(hall,_sheet,paint,Vector3(x,HEIGHT*.5,-DEPTH*.5),Vector3(DEPTH,HEIGHT,1),Vector3.UP*(-side*HALF))
		box(hall,Vector3(x-side*.014,.072,-DEPTH*.5),Vector3(.032,.144,DEPTH),P.METAL_DARK)
		box(hall,Vector3(x-side*.021,HEIGHT-.046,-DEPTH*.5),Vector3(.052,.087,DEPTH),P.METAL)
	_batch(hall,_sheet,paint,Vector3(0,HEIGHT*.5,-DEPTH+.105),Vector3(WIDTH-.32,HEIGHT,1),Vector3.ZERO)
	box(hall,Vector3(0,.07,-DEPTH+.121),Vector3(WIDTH-.32,.14,.037),P.METAL_DARK)
	# Continue the painted bands above the stockroom door.
	_batch(service,_sheet,paint,Vector3(1,HEIGHT*.5,1.579),Vector3(2,HEIGHT,1),Vector3.ZERO)
	_batch(service,_sheet,paint,Vector3(2.079,HEIGHT*.5,.787),Vector3(1.574,HEIGHT,1),Vector3.UP*HALF)
	box(service,Vector3(2.042,HEIGHT*.5,1.538),Vector3(.085,HEIGHT,.09),P.METAL)
	box(service,Vector3(1,.18,1.687),Vector3(.91,.225,.012),P.METAL_LIGHT)
	for i in 6:
		box(service,Vector3(1,.43+i*.033,1.69),Vector3(.56,.019,.027),P.STEEL)
	for x: float in [-.31,3.985]:
		var vent := Vector3(x,HEIGHT-.023,-3.35)
		box(hall,vent,Vector3(.58,.035,.56),P.METAL_LIGHT)
		for i in range(-6,7):
			box(hall,vent+Vector3(0,-.02,i*.037),Vector3(.49,.008,.022),P.WALL_TRIM)
	# Rubber runner just inside the door.
	var mat := Vector3(ENTRY,.009,-.78)
	box(hall,mat,Vector3(1.42,.012,1.06),P.COAL)
	for i in range(-15,16):
		box(hall,mat+Vector3(i*.043,.008,0),Vector3(.034,.008,.98),CARPET)


func _fluorescent(root: StaticBody3D, x: float, z: float, worn: bool) -> void:
	var base := Vector3(x,HEIGHT-.065,z)
	box(root,base,Vector3(2.31,.113,.38),P.METAL)
	box(root,base-Vector3.UP*.056,Vector3(2.26,.018,.343),SHEET_METAL)
	for side: float in [-1,1]:
		box(root,base+Vector3(side*1.108,-.086,0),Vector3(.064,.106,.326),P.PLASTIC_BEIGE)
		var tube := base+Vector3(0,-.096,side*.084)
		var dead := worn and side<0
		var glass := material(P.COLD_GREY) if dead else material(TUBE,true)
		_batch(root,_tube,glass,tube,Vector3(.048,2.17,.048),Vector3.BACK*HALF)
		for end: float in [-1,1]:
			_rod(root,tube+Vector3.RIGHT*end*1.044,tube+Vector3.RIGHT*end*1.082,.052,P.STEEL)
	var light := lamp(root,base-Vector3.UP*.33,TUBE,.73 if worn else 1.42,4.56)
	light.light_size = .21


func _front() -> void:
	var front := zone("Storefront")
	for side: float in [-1, 1]:
		var edge := WIDTH * .5 * side
		var jamb := ENTRY + side * DOOR_W * .5
		var w := absf(edge - jamb)
		var x := (edge + jamb) * .5
		box(front, Vector3(x,.26,0), Vector3(w,.52,.18), P.GRIME_GREEN, true)
		_occluder(front, Vector3(x,.26,0), Vector3(w,.52,.18))
		box(front, Vector3(x,1.48,0), Vector3(w,1.92,.035), Color(P.GLASS_TINT,.115), true)
		for i in ceili(w / .4):
			box(front, Vector3(jamb + side*i*.4,1.48,.04), Vector3(.022,1.92,.03), P.METAL_DARK)
		box(front, Vector3(x,1.1,.05), Vector3(w,.04,.04), P.METAL_DARK)
		box(front, Vector3(edge-side*.08,1.24,0), Vector3(.18,2.48,.24), P.METAL_DARK)
	box(front, Vector3(ENTRY,2.3,0), Vector3(DOOR_W,.3,.12), P.METAL_DARK,true)
	box(front, Vector3(0,(HEIGHT+2.44)*.5,0), Vector3(WIDTH+.02,HEIGHT-2.44,.34), P.PAPER_AGED,true)
	_occluder(front, Vector3(0,(HEIGHT+2.44)*.5,0), Vector3(WIDTH+.02,HEIGHT-2.44,.34))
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
		var working: bool = x<3.0
		box(front,Vector3(x,3.05,.79),Vector3(.25,.04,.16),SIGN_LIGHT if working else P.METAL, false,Vector3.ZERO,working)
		if working:
			spot(front,Vector3(x,3.01,.79),Vector3(x,2.79,.17),SIGN_LIGHT,.92 if x==0 else .36,1.85,68)
	box(front, Vector3(-1.4,2,.09), Vector3(1.92,.39,.08), P.COAL)
	sign_label(front,Vector3(-1.4,2,.14),"OPEN 24 HOURS",.2,P.SODIUM)
	for i in 2:
		var poster := Vector3(-3.25+i*.73,1.31,.08)
		box(front,poster,Vector3(.6,.86,.02), P.PAPER_AGED if i==0 else P.GRIME_GREEN)
		var print_mat := StandardMaterial3D.new()
		print_mat.albedo_texture = Catalog.SOFT_DRINKS[i].print_texture
		_batch(front,QuadMesh.new(),print_mat,poster+Vector3.BACK*.013,Vector3(.55,.77,1),Vector3.ZERO)
	# Stacked cartons on the inside sill, visible from the street.
	box(front,Vector3(-.58,.51,-.18),Vector3(5.7,.04,.33),P.WOOD_LIGHT)
	for row in 3:
		for col in 5-row*2:
			var base := Vector3(.84+col*.37+row*.37,.53+row*.18,-.19)
			box(front,base+Vector3.UP*.09,Vector3(.36,.18,.24),P.CARDBOARD)
			box(front,base+Vector3(0,.09,0),Vector3(.363,.075,.246),P.BURGUNDY)
			box(front,base+Vector3(0,.09,0),Vector3(.12,.11,.251),P.PAPER)
			box(front,base+Vector3(0,.09,0),Vector3(.053,.182,.253),P.PAPER_SHADE)
			for line in range(-3,4):
				box(front,base+Vector3(line*.008,.083,-.128),Vector3(.004,.036,.003),P.COAL)
	box(front,Vector3(0,2.4,.72),Vector3(WIDTH-.9,.072,.11),TUBE,false,Vector3.ZERO,true)
	# A short, cool wash from the display stops before the alley mouth.
	for x: float in [-2.18,1.36]:
		var spill := spot(front,Vector3(x,2.17,.16),Vector3(x,0,1.66),TUBE,1.21,4.68,52)
		spill.light_cull_mask = 1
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
	_occluder(hall,Vector3(0,-.12,-DEPTH*.5),Vector3(WIDTH,.24,DEPTH))
	box(hall,Vector3(0,HEIGHT+.08,-DEPTH*.5),Vector3(WIDTH,.16,DEPTH),P.WALL_MAIN,true)
	_occluder(hall,Vector3(0,HEIGHT+.08,-DEPTH*.5),Vector3(WIDTH,.16,DEPTH))
	for side in [-1,1]:
		# The alley supplies the brick outer half of the right wall.
		var depth := .16 - OUTER_WALL if side > 0 else .16
		var x: float = side*(WIDTH*.5-.16+depth*.5)
		box(hall,Vector3(x,HEIGHT*.5,-DEPTH*.5),Vector3(depth,HEIGHT,DEPTH),P.WALL_LOWER,true)
		_occluder(hall,Vector3(x,HEIGHT*.5,-DEPTH*.5),Vector3(depth,HEIGHT,DEPTH))
	box(hall,Vector3(-OUTER_WALL*.5,HEIGHT*.5,-DEPTH),Vector3(WIDTH-OUTER_WALL,HEIGHT,.2),P.WALL_MAIN,true)
	_occluder(hall,Vector3(-OUTER_WALL*.5,HEIGHT*.5,-DEPTH),Vector3(WIDTH-OUTER_WALL,HEIGHT,.2))
	var service := zone("Stockroom",Vector3(-WIDTH*.5,0,-DEPTH))
	box(service,Vector3(1,1.5,1.5),Vector3(2,3,.15),P.WALL_DARK,true)
	box(service,Vector3(2,1.5,.75),Vector3(.15,3,1.5),P.WALL_DARK,true)
	closed_door(service,Vector3(1,0,1.58),0,P.METAL)
	_interior_surfaces(hall,service)
	for x in [-2.3,2.3]:
		for z in [-1.65,-5.25]:
			_fluorescent(hall,x,z,x<0 and z< -4)


func _counter_details(root: StaticBody3D) -> void:
	var front := Vector3(-2.12,.5,-2.35)
	for i in range(-5,6):
		box(root,front+Vector3(.006,0,i*.207),Vector3(.019,.95,.198),P.WOOD if i%3 else P.WOOD_LIGHT)
	for y: float in [.085,.938]:
		box(root,Vector3(-2.42,y,-2.35),Vector3(.646,.128,2.43),P.WOOD_DARK)
	for z: float in [-3.53,-1.17]:
		box(root,Vector3(-2.42,.5,z),Vector3(.65,1,.062),P.METAL)
	box(root,Vector3(-2.42,1.022,-2.35),Vector3(.691,.027,2.49),P.CHROME)
	# Worn edge, receipt sticking out of the printer and a drawer pull.
	for i in 12:
		box(root,Vector3(-2.078,1.053,-1.51-i*.129),Vector3(.005,.006,.035+(i%3)*.026),P.WOOD_LIGHT)
	box(root,Vector3(-2.46,1.336,-1.518),Vector3(.201,.015,.033),P.STEEL)
	box(root,Vector3(-2.46,1.385,-1.53),Vector3(.152,.11,.003),P.PAPER,false,Vector3(-.23,0,0))
	box(root,Vector3(-2.632,1.115,-1.7),Vector3(.032,.023,.19),P.CHROME)
	# The cashier's end of the counter: a paper cup, invoices and a pen.
	var cup := Vector3(-2.56,1.07,-3.37)
	_rod(root,cup,cup+Vector3.UP*.12,.084,P.PAPER_AGED)
	_rod(root,cup+Vector3.UP*.028,cup+Vector3.UP*.086,.086,TRIM)
	_rod(root,cup+Vector3.UP*.12,cup+Vector3.UP*.131,.094,P.PLASTIC_DARK)
	var pad := Vector3(-2.535,1.077,-2.83)
	box(root,pad,Vector3(.184,.014,.278),P.CARDBOARD)
	for i in 4:
		box(root,pad+Vector3.UP*(.008+i*.002),Vector3(.168,.002,.257),P.PAPER,false,Vector3.UP*(.04*i-.09))
	for i in 9:
		box(root,pad+Vector3(0,.016,.093-i*.021),Vector3(.133,.001,.003),P.PAPER_SHADE)
	_rod(root,pad+Vector3(-.06,.023,.01),pad+Vector3(.061,.023,-.073),.012,P.FLAG_NAVY)
	# Adhesive remnants beneath the tobacco rack.
	for i in 5:
		box(root,Vector3(-4.423,.69,-1.74-i*.29),Vector3(.009,.044+i*.014,.118),P.PAPER_SHADE,false,Vector3(.16*i,0,0))
	for z: float in [-3.44,-2.37,-1.30]:
		box(root,Vector3(-4.204,1.6,z),Vector3(.14,1.373,.031),P.STEEL)
	box(root,Vector3(-4.236,2.293,-2.37),Vector3(.298,.079,2.23),TRIM)
	# A few taped-up supplier prints on the otherwise bare wall behind the till.
	for i in 2:
		var poster := Vector3(-4.417,1.69,-3.99-i*.72)
		box(root,poster,Vector3(.009,.786,.595),P.PAPER_SHADE)
		var advert := _surface(Catalog.BOTTLES[i].print_texture)
		advert.albedo_color = Color("c2bcaa")
		_batch(root,_sheet,advert,poster+Vector3.RIGHT*.008,Vector3(.559,.746,1),Vector3.UP*HALF)
		for side: float in [-1,1]:
			box(root,poster+Vector3(.012,.374,side*.251),Vector3(.004,.094,.032),P.FADED_BEIGE,false,Vector3(side*.51,0,0))


func _shelf_details(root: StaticBody3D, z: float) -> void:
	box(root,Vector3(.65,.05,z),Vector3(3.15,.1,.59),P.METAL_DARK)
	for x: float in [-.929,.65,2.229]:
		box(root,Vector3(x,.65,z),Vector3(.055,1.3,.174),P.METAL)
		for side: float in [-1,1]:
			for i in 15:
				box(root,Vector3(x,.18+i*.075,z+side*.088),Vector3(.014,.032,.004),P.COAL)
	for side: float in [-1,1]:
		for i in 4:
			var edge := Vector3(.65,.13+i*.36,z+side*.322)
			box(root,edge,Vector3(3.205,.071,.014),TRIM)
			box(root,edge+Vector3(0,.028,side*.008),Vector3(3.205,.008,.01),P.CHROME)
			for j in 9:
				var tag := edge+Vector3((j-4)*.349,0,side*.009)
				if (i+j)%4==0:
					box(root,tag,Vector3(.091,.012,.006),RUST)
					continue
				box(root,tag,Vector3(.127,.047,.006),P.PAPER_AGED if j%3 else P.PAPER)
				box(root,tag+Vector3(-.02,.004,side*.004),Vector3(.053,.011,.004),P.METAL)


func _cooler_details(root: StaticBody3D, back: float) -> void:
	# Spare cartons, still sealed with yellowing tape.
	for i in 3:
		var carton := Vector3(-1.06+i*.51,2.14,back+.03)
		var h := .273 if i==1 else .32
		box(root,carton+Vector3.UP*h*.5,Vector3(.477,h,.38),P.CARDBOARD)
		box(root,carton+Vector3.UP*h*.5,Vector3(.056,h+.003,.384),P.PAPER_SHADE)
		var label := carton+Vector3(.127,h*.47,.193)
		box(root,label,Vector3(.137,.079,.004),P.PAPER_AGED)
		for j in range(-5,6):
			box(root,label+Vector3(j*.009,0,.003),Vector3(.003 if j%3 else .007,.042,.002),P.INK)
	for i in 4:
		var x := -.9+i*1.2
		for y: float in [.1,2.057]:
			box(root,Vector3(x,y,back+.292),Vector3(1.134,.138,.018),P.METAL)
			for slat in range(-2,3):
				box(root,Vector3(x,y+slat*.022,back+.303),Vector3(1.06,.011,.009),P.COAL)
		for y: float in [.59,1.42,1.76]:
			box(root,Vector3(x+.537,y,back+.321),Vector3(.046,.11,.035),P.STEEL)
		for y: float in [.72,1.28]:
			_rod(root,Vector3(x-.45,y,back+.305),Vector3(x-.45,y,back+.389),.036,P.STEEL)
		_rod(root,Vector3(x-.45,.69,back+.389),Vector3(x-.45,1.31,back+.389),.038,P.PLASTIC_DARK)
		box(root,Vector3(x+.421,2.058,back+.312),Vector3(.156,.082,.021),P.METAL_DARK)
		box(root,Vector3(x+.46,2.058,back+.324),Vector3(.022,.018,.005),P.BURGUNDY if i==2 else P.GRIME_GREEN)
	# Exposed conduit, junction box and wall extractor above the compressors.
	_rod(root,Vector3(-2.4,2.82,back-.217),Vector3(4.41,2.82,back-.217),.036,P.METAL)
	_rod(root,Vector3(-2.4,2.82,back-.217),Vector3(-2.4,1.34,back-.217),.036,P.METAL)
	for i in 6:
		box(root,Vector3(-2.28+i*1.29,2.82,back-.247),Vector3(.029,.059,.108),P.STEEL)
	box(root,Vector3(-2.4,1.39,back-.197),Vector3(.24,.33,.176),P.METAL)
	var vent := Vector3(3.84,2.43,back-.194)
	box(root,vent,Vector3(.78,.64,.194),P.METAL_DARK)
	for i in range(-4,5):
		box(root,vent+Vector3(0,.061*i,.106),Vector3(.71,.037,.07),P.METAL_LIGHT,false,Vector3(-.39,0,0))
	lamp(root,Vector3(.87,1.67,back+.59),P.STORE_LIGHT,.51,2.68)


func _fittings() -> void:
	var fixtures := zone("Merchandise")
	var products := Display.new()
	products.name = "Products"
	add_child(products)
	# Checkout, tobacco cabinet and security camera.
	box(fixtures,Vector3(-2.42,.5,-2.35),Vector3(.6,1,2.4),P.WOOD,true)
	box(fixtures,Vector3(-2.42,1.03,-2.35),Vector3(.68,.08,2.48),LAMINATE)
	_counter_details(fixtures)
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
		box(fixtures,origin+Vector3.UP*.026,Vector3(.29,.052,.25),P.WOOD_DARK)
		for slot in 8:
			products.stock(Catalog.COUNTER[tray%Catalog.COUNTER.size()],origin+Vector3(.118-slot*.031,.052,0),HALF)
	box(fixtures,Vector3(-4.35,1.6,-2.37),Vector3(.17,1.35,2.12),P.METAL,true)
	for i in 6:
		box(fixtures,Vector3(-4.21,.98+i*.21,-2.37),Vector3(.14,.025,2),P.METAL_DARK)
		for j in 24:
			var pack := Vector3(-4.176,.9925+i*.21,-3.29+j*.08)
			products.stock(Catalog.TOBACCO[(i+floori(j/6.0))%Catalog.TOBACCO.size()],pack,HALF)
	box(fixtures,Vector3(WIDTH*.5-.44,2.86,-.42),Vector3(.21,.17,.41),P.COAL,false,Vector3(-.42,.8,0))
	# Crosswise gondolas leave continuous aisles to the checkout and coolers.
	for z: float in [-1.95,-3.75]:
		products.begin_shelf("FrontAisle" if z> -3 else "RearAisle")
		_shelf_details(fixtures,z)
		box(fixtures,Vector3(.65,.63,z),Vector3(3.2,1.26,.14),P.METAL_LIGHT)
		solid(fixtures,Vector3(.65,.63,z),Vector3(3.2,1.26,.64))
		for i in 4:
			box(fixtures,Vector3(.65,.13+i*.36,z),Vector3(3.2,.085,.64),P.PLASTIC_BEIGE)
			for side: float in [-1,1]:
				for j in 22:
					var variant := i*5+j+int(side)+roundi(-z)
					if variant%13 == 0:
						continue
					var base := Vector3(-.82+j*.14,.1725+i*.36,z+side*.255)
					var shelf := Catalog.SOFT_DRINKS if i==1 else Catalog.SNACKS
					products.stock(shelf[floori(variant/3.0)%shelf.size()],base,0.0 if side>0 else PI)
	var back := -DEPTH+.39
	products.begin_shelf("Cooler")
	_cooler_details(fixtures,back)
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
					products.stock(Catalog.COOLER[(i+row)%Catalog.COOLER.size()],shelf+Vector3((j-3)*.136,.015,.09))
		box(fixtures,Vector3(x,1.95,back+.335),Vector3(1,.055,.025),P.STORE_LIGHT,false,Vector3.ZERO,true)
	var shelf_x := WIDTH/2-.38
	products.begin_shelf("BottleRack")
	solid(fixtures,Vector3(shelf_x,1,-3.15),Vector3(.45,2,3.35))
	for z: float in [-4.79,-3.15,-1.51]:
		box(fixtures,Vector3(shelf_x,1,z),Vector3(.45,2,.06),P.WOOD_DARK)
	for i in 6:
		box(fixtures,Vector3(shelf_x,.16+i*.36,-3.15),Vector3(.45,.085,3.35),P.WOOD)
		for j in 23:
			if j == 11 or (i*7+j)%19 == 0:
				continue
			var style := (i+floori(j/4.0))%Catalog.BOTTLES.size()
			products.stock(Catalog.BOTTLES[style],Vector3(shelf_x-.11,.2025+i*.36,-4.69+j*.14),-HALF)
	products.bake()

	_npc_position("Cashier",Vector3(-3.5,0,-1.8),-HALF)
	_npc_position("CoolerCustomer",Vector3(1.5,0,back+1),0)


func _npc_position(id: String, pos: Vector3, yaw: float) -> void:
	var marker := Marker3D.new()
	marker.name = id
	marker.position = pos
	marker.rotation.y = yaw
	add_child(marker)
