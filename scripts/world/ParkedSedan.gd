extends Node3D

# Local +Z points toward the grille. Combine details by finish, not by part.
const P := preload("res://scripts/world/WorldPalette.gd")
var _metal := SurfaceTool.new()
var _trim := SurfaceTool.new()
var _glass := SurfaceTool.new()
var _paint: Color
var _half: float
var _width: float
var _axle: float
var _radius: float
var _compact: bool


func build(color: Color, compact: bool) -> void:
	_compact = compact
	_paint = color.lerp(P.STEEL, 0.23)
	_half = 2.24 if compact else 2.42
	_width = 0.881 if compact else 0.923
	_axle = 1.36 if compact else 1.49
	_radius = 0.319 if compact else 0.345
	for surface in [_metal, _trim, _glass]:
		surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	_body()
	_cabin()
	_fascias()
	for side: float in [-1.0, 1.0]:
		for z: float in [-_axle, _axle]:
			_wheel(side, z)
	_finish(_metal, "Enamel", 0.37, 0.32)
	_finish(_trim, "Trim", 0.72, 0.12)
	_finish(_glass, "Glazing", 0.19, 0.22)


func _finish(surface: SurfaceTool, label: String, roughness: float, metallic: float) -> void:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	mat.roughness = roughness
	mat.metallic = metallic
	surface.set_material(mat)
	surface.index()
	var instance := MeshInstance3D.new()
	instance.name = label
	instance.mesh = surface.commit()
	surface.clear()
	add_child(instance)


func _quad(surface: SurfaceTool, color: Color, a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward: Vector3) -> void:
	var n := (b - a).cross(c - a).normalized()
	var flip := n.dot(outward) > 0.0
	surface.set_normal(n if flip else -n)
	surface.set_color(color)
	for point in ([a, c, b] if flip else [a, b, c]):
		surface.add_vertex(point)
	if c == d:
		return
	for point in ([a, d, c] if flip else [a, c, d]):
		surface.add_vertex(point)


func _part(surface: SurfaceTool, color: Color, pos: Vector3, size: Vector3, rotation := Vector3.ZERO) -> void:
	var box := BoxMesh.new()
	box.size = size
	var arrays := box.get_mesh_arrays()
	var basis := Basis.from_euler(rotation)
	surface.set_color(color)
	for index in arrays[Mesh.ARRAY_INDEX]:
		surface.set_normal(basis * arrays[Mesh.ARRAY_NORMAL][index])
		surface.add_vertex(pos + basis * arrays[Mesh.ARRAY_VERTEX][index])


# Cross-sections run from the wheel well up to the center of the hood.
func _section(z: float, side: float, bottom: float) -> PackedVector3Array:
	var end := clampf((absf(z) - _half + 0.33) / 0.33, 0, 1)
	var w := (_width - end * end * 0.098) * side
	var top := 0.923 - end * (0.072 if _compact else 0.041)
	var lip := 0.018 if bottom > 0.35 else 0.0
	return PackedVector3Array([
		Vector3(w * 0.77, bottom, z), Vector3(w * 0.975, bottom, z),
		Vector3(w + side * lip, bottom + 0.045, z), Vector3(w, 0.825 - end * 0.02, z),
		Vector3(w * 0.97, top - 0.035, z), Vector3(w * 0.88, top, z),
		Vector3(w * 0.72, top + 0.012, z), Vector3(0, top + 0.021, z)])


func _body() -> void:
	var stations: Array[Vector2] = [Vector2(-_half, 0.35), Vector2(-_half + 0.12, 0.29), Vector2(-_half + 0.33, 0.24)]
	for axle: float in [-_axle, _axle]:
		var r := _radius + 0.055
		stations.append(Vector2(axle - r - 0.02, 0.235))
		for i in 19:
			var angle := PI * i / 18.0
			stations.append(Vector2(axle - cos(angle) * r, _radius + sin(angle) * r))
		stations.append(Vector2(axle + r + 0.02, 0.235))
	stations.append_array([Vector2(_half - 0.33, 0.24), Vector2(_half - 0.12, 0.29), Vector2(_half, 0.35)])
	_part(_trim, P.BLACK, Vector3(0, 0.46, 0), Vector3(1.44, 0.49, _half * 2 - 0.12))
	for side: float in [-1.0, 1.0]:
		var prev := PackedVector3Array()
		for station in stations:
			var line := _section(station.x, side, station.y)
			if not prev.is_empty():
				for j in line.size() - 1:
					var normal := Vector3.RIGHT * side if j < 4 else Vector3.UP
					if j == 0:
						normal = Vector3.DOWN
					_quad(_metal, _paint.darkened(0.38) if j == 0 else _paint, prev[j], line[j], line[j+1], prev[j+1], normal)
			prev = line
		var x := side * _width
		_part(_trim, P.COAL, Vector3(x, 0.49, 0), Vector3(0.018, 0.052, 2 * (_axle - _radius - 0.125)))
		for z: float in [-0.88, -0.13, 0.88]:
			_part(_trim, P.COAL, Vector3(x, 0.573, z), Vector3(0.009, 0.51, 0.012))
		for z: float in [-0.76, 0.035]:
			_part(_metal, P.METAL_LIGHT, Vector3(x, 0.755, z), Vector3(0.035, 0.039, 0.168))
		# Panel gaps along the hood and trunk.
		for end: float in [-1.0, 1.0]:
			var length := 0.46 if end < 0 else 0.81
			_part(_trim, P.COAL, Vector3(side * _width * 0.72, 0.936, end * (_half - 0.34 - length * 0.5)), Vector3(0.013, 0.005, length))


# Insets mark the rear pillars, B pillars and windshield surround.
func _outline(width: float, y: float, rear: float, front: float, side: float) -> PackedVector3Array:
	var x := width * side
	var pillar := -0.12 if _compact else -0.18
	return PackedVector3Array([
		Vector3(0,y,rear), Vector3(x*0.89,y,rear+0.028), Vector3(x,y,rear+0.13),
		Vector3(x,y,rear+(0.32 if _compact else 0.38)), Vector3(x,y,pillar-0.045),
		Vector3(x,y,pillar+0.045), Vector3(x,y,front-0.15), Vector3(x*0.91,y,front-0.032),
		Vector3(0,y,front)])


func _cabin() -> void:
	var front := 1.16 if _compact else 1.08
	var rear := -1.68 if _compact else -1.57
	var roof_front := 0.42 if _compact else 0.54
	var roof_rear := -0.97 if _compact else -1.12
	var h := 1.43 if _compact else 1.385
	var w := _width * 0.91
	for side: float in [-1.0, 1.0]:
		var rings := [
			_outline(w, 0.911, rear, front, side),
			_outline(w-0.012, 0.968, rear+0.065, front-0.065, side),
			_outline(w-0.132, h-0.065, roof_rear-0.06, roof_front+0.06, side),
			_outline(w-0.154, h-0.022, roof_rear, roof_front, side),
			_outline(w-0.23, h+0.008, roof_rear+0.105, roof_front-0.105, side)]
		for i in rings.size() - 1:
			var a: PackedVector3Array = rings[i]
			var b: PackedVector3Array = rings[i+1]
			for j in a.size() - 1:
				var pane := i == 1 and j in [0, 3, 5, 7]
				var color := _paint
				if pane:
					color = P.WINDOW_NIGHT.lerp(P.OVERCAST_SKY, 0.34 if j in [0, 7] else 0.15)
				elif j == 4 or i == 0:
					color = P.COAL
				var out := Vector3(side, 1, signf(a[j].z))
				_quad(_glass if pane else _metal, color, a[j], a[j+1], b[j+1], b[j], out)
		var rim: PackedVector3Array = rings.back()
		for j in range(1, 7):
			var a := rim[j]
			var b := rim[j+1]
			_quad(_metal, _paint, a, b, Vector3(0,h+0.036,b.z), Vector3(0,h+0.036,a.z), Vector3.UP)
		for j in [0, 7]:
			var p := rim[1 if j == 0 else 7]
			var end := rim[0 if j == 0 else 8]

			_quad(_metal, _paint, p, Vector3(0,h+0.036,p.z), end, end, Vector3.UP)
		_part(_trim, P.COAL, Vector3(side*(w+0.015), 1.005, front-0.32), Vector3(0.16,0.055,0.085))
		_part(_metal, _paint, Vector3(side*(w+0.135), 1.036, front-0.32), Vector3(0.165,0.11,0.121), Vector3(0, side*0.22, 0))
		_part(_glass, P.METAL_LIGHT, Vector3(side*(w+0.122), 1.036, front-0.382), Vector3(0.137,0.08,0.012), Vector3(0, side*0.22, 0))
		_part(_trim, P.BLACK, Vector3(side*0.34, 0.984, front-0.072), Vector3(0.56,0.019,0.025), Vector3(0, 0, 0.024))


func _fascias() -> void:
	for end: float in [-1.0, 1.0]:
		var z := _half * end
		var w := _width - 0.098
		for side: float in [-1.0, 1.0]:
			var edge := _section(z, side, 0.35)
			var pivot := Vector3(0, 0.35, z)
			for j in range(1, edge.size() - 1):
				_quad(_metal, _paint, pivot, edge[j], edge[j+1], edge[j+1], Vector3.BACK * end)
		_part(_trim, P.COAL, Vector3(0,0.487,z), Vector3(w*2.09,0.155,0.14))
		_part(_metal, _paint if _compact else P.METAL_LIGHT, Vector3(0,0.545,z+end*0.047), Vector3(w*2.1,0.051,0.074))
		_part(_trim, P.PAPER_AGED, Vector3(0,0.48,z+end*0.079), Vector3(0.33,0.155,0.023))
		for side: float in [-1.0, 1.0]:
			var lens := P.COLD_WHITE if end > 0 else P.ACCENT_RED_BRIGHT
			_part(_trim, P.COAL, Vector3(side*0.575,0.733,z), Vector3(0.45,0.189,0.038))
			_part(_glass, lens, Vector3(side*0.547,0.733,z+end*0.022), Vector3(0.355,0.143,0.023))
			_part(_glass, P.SODIUM, Vector3(side*0.762,0.733,z+end*0.022), Vector3(0.058,0.143,0.024))
			if not _compact:
				_part(_trim, P.METAL, Vector3(side*0.547,0.733,z+end*0.036), Vector3(0.023,0.149,0.012))
	_part(_trim, P.BLACK, Vector3(0,0.731,_half+0.012), Vector3(0.69,0.185,0.035))
	for i in 4:
		_part(_metal, P.METAL_LIGHT, Vector3(0,0.665+i*0.044,_half+0.034), Vector3(0.65,0.014,0.014))


func _wheel(side: float, z: float) -> void:
	var center := Vector3(side*(_width-0.117), _radius, z)
	var profile := [Vector2(-0.108,0.82), Vector2(-0.097,0.96), Vector2(-0.073,1),
		Vector2(0.073,1), Vector2(0.1,0.96), Vector2(0.116,0.8), Vector2(0.106,0.62),
		Vector2(0.12,0.59), Vector2(0.105,0.5), Vector2(0.116,0.23), Vector2(0.127,0.2)]
	for i in 32:
		var a := TAU*i/32.0
		var b := TAU*(i+1)/32.0
		var u := Vector3(0,cos(a),sin(a))
		var v := Vector3(0,cos(b),sin(b))
		var axis := Vector3.RIGHT*side
		for j in profile.size()-1:
			var p: Vector2 = profile[j]
			var q: Vector2 = profile[j+1]
			var s := center+axis*p.x
			var t := center+axis*q.x
			var color := P.BLACK if j < 6 else P.METAL_LIGHT
			if j == 8 and i % (4 if _compact else 2) == 0:
				color = P.METAL_DARK
			_quad(_trim, color, s+u*p.y*_radius, s+v*p.y*_radius, t+v*q.y*_radius, t+u*q.y*_radius, axis*(p.y-q.y)+u*(q.x-p.x))
		var hub := center+axis*0.127
		_quad(_metal, P.METAL, hub+u*_radius*0.2, hub+v*_radius*0.2, hub, hub, axis)
