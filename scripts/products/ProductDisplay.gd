extends "res://scripts/world/block/BlockKit.gd"

const Product := preload("res://scripts/products/ProductData.gd")
const Catalog := preload("res://scripts/products/ProductCatalog.gd")
const SILVER := Color("c2c4bd")
var _root: StaticBody3D
var _labels := {}
var _faces := {}
var _origin: Vector3
var _rotation: Vector3


func _init() -> void:
	super()
	_root = zone("Packages")
	# Only the bottle shoulders need a sphere at shelf scale.
	_round.rings = 4
	_round.radial_segments = 12
	material(SILVER).metallic = .65
	material(SILVER).roughness = .32


func begin_shelf(id: String) -> void:
	# Independent MultiMesh bounds let the renderer cull whole shelves.
	_root = zone(id)


# Origin is the bottom of the package. Printed faces point along local +Z.
func stock(item: Product, base: Vector3, yaw := 0.0) -> void:
	_origin = base
	_rotation = Vector3.UP*yaw
	var color := item.body_color()
	match item.package:
		"can":
			_part(_tube,.08,Vector3(.068,.15,.068),color)
			for y: float in [.005,.155]:
				_part(_tube,y,Vector3(.065,.01,.065),SILVER)
			_part(_cube,.161,Vector3(.012,.002,.024),P.STEEL,.006)
			_print(item,.08,Vector3(.069,.139,.069),true)
		"bottle":
			var width := item.bottle_diameter
			_part(_tube,.089,Vector3(width,.178,width),color)
			_part(_round,.178,Vector3(width,.087,width),color)
			_part(_tube,.239,Vector3(.034,.089,.034),color)
			_part(_tube,.281,Vector3(.041,.019,.041),item.brand.accent)
			_part(_tube,.244,Vector3(.035,.024,.035),item.brand.accent)
			_print(item,.093,Vector3(width+.001,.132,width+.001),true)
		"bag":
			for y: float in [.009,.187]:
				_part(_cube,y,Vector3(.122,.018,.022),item.brand.accent)
			_print(item,.098,Vector3(.119,.162,.054))
		"box":
			_carton(item,Vector3(.116,.174,.054))
		"pack":
			_carton(item,Vector3(.071,.114,.032))
		"gum":
			_carton(item,Vector3(.145,.059,.015))


func _carton(item: Product, size: Vector3) -> void:
	_part(_cube,size.y*.5,size,item.body_color())
	_print(item,size.y*.5,size+Vector3.BACK*.001)


func _part(mesh: Mesh, y: float, size: Vector3, color: Color, z := 0.0) -> void:
	var pos := _origin+Vector3(0,y,z).rotated(Vector3.UP,_rotation.y)
	_batch(_root,mesh,material(color),pos,size,_rotation)


func _print(item: Product, y: float, size: Vector3, curved := false) -> void:
	if not _labels.has(item):
		var ink := StandardMaterial3D.new()
		ink.albedo_texture = item.print_texture
		ink.texture_repeat = false
		ink.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		ink.roughness = .44 if curved else .7
		_labels[item] = ink
		_faces[item] = _pouch() if item.package=="bag" else _print_mesh(item.print_uv,curved)
	_batch(_root,_faces[item],_labels[item],_origin+Vector3.UP*y,size,_rotation)


func _pouch() -> ArrayMesh:
	# The wrapper bulges at the centre and pinches into the two sealed seams.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1,1]:
		for row in 4:
			for col in 6:
				for corner: Vector2 in [Vector2.ZERO,Vector2.DOWN,Vector2.ONE,Vector2.ONE,Vector2.RIGHT,Vector2.ZERO]:
					var u := (col+corner.x)/6.0
					var v := (row+corner.y)/4.0
					var z := sin(u*PI)*(.12+.38*sin(v*PI))
					st.set_uv(Vector2(u,1-v))
					st.add_vertex(Vector3((u-.5)*side,v-.5,z*side))
	st.generate_normals()
	return st.commit()


func _print_mesh(uv: PackedVector2Array, curved: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segments := 12 if curved else 1
	for i in segments:
		for corner: int in [0,1,2,2,3,0]:
			var t := float(i+(1 if corner>=2 else 0))/segments
			var top := corner==1 or corner==2
			var angle := (t-.5)*2.65
			var normal := Vector3(sin(angle),0,cos(angle)) if curved else Vector3.BACK
			var p := normal*.5 if curved else Vector3(t-.5,0,.5)
			p.y = .5 if top else -.5
			st.set_normal(normal)
			st.set_uv(uv[0].lerp(uv[1],t) if top else uv[3].lerp(uv[2],t))
			st.add_vertex(p)
	return st.commit()


func stock_vending() -> void:
	for row in Catalog.RPD_ROWS.size():
		for column in Catalog.RPD_ROWS[row].size():
			var product: Product = Catalog.RPD_ROWS[row][column]
			if not product.allowed_in_vending():
				push_error("Invalid vending product: %s" % product.id)
				continue
			var base := Vector3(-.151+column*.162,.552+row*.316,.275)
			stock(product,base)
			box(_root,base+Vector3(0,-.017,.072),Vector3(.05,.012,.004),P.PAPER_AGED)
	bake()
