extends RefCounted
## Coloured plan drawn between the map tiles and the exploration veil.
## Record geometry at placement, then discard the CPU arrays after upload.
const WALL := Color("e7d1a7")
const SHADOW := Color("795a4b")
const PAVING := Color("e2cda2")
const GREEN := Color("799158")
const OFFSET := Vector2(1.3, 1.8)
var mesh: ArrayMesh
var _v := PackedVector2Array()
var _c := PackedColorArray()
var _i := PackedInt32Array()


func polygon(points: PackedVector2Array, paint: Color) -> void:
	var base := _v.size()
	for j in points.size():
		_v.append(points[j])
		_c.append(paint)
		if j >= 2:
			_i.append(base)
			_i.append(base + j - 1)
			_i.append(base + j)


func terrace(origin: Vector2, outline: Array) -> void:
	var contour := PackedVector2Array()
	for point: Vector2 in outline:
		var p := point
		# The new district meets the old curtain on the baked plan.
		if origin.x == -2160 and p.x > 175:
			p.x = maxf(p.x, 233.0)
		contour.append(origin + p)
	polygon(contour, Color("c9bd90"))


func _map(p: Vector3) -> Vector2:
	return Vector2(p.x, p.z)


func _rect(p: Vector2, a: Vector2, b: Vector2, paint: Color) -> void:
	polygon(PackedVector2Array([p - a - b, p - a + b, p + a + b, p + a - b]), paint)


func strip(a: Vector3, b: Vector3, width: float, wall := false) -> void:
	var centre := _map((a + b) * 0.5)
	var side := _map(b - a) * 0.5
	var n := side.normalized().orthogonal()
	_rect(centre, side, n * (width * 0.5 + 0.85), SHADOW if wall else Color("b2936b"))
	_rect(centre, side, n * (width * 0.5), WALL if wall else PAVING)


func disc(p: Vector3, radius: float, paint: Color) -> void:
	var outline := PackedVector2Array()
	for j in 12:
		outline.append(_map(p) + Vector2.from_angle(j * TAU / 12) * radius)
	polygon(outline, paint)


func roof(centre: Vector3, frame: Basis, tile: Color) -> void:
	var p := _map(centre)
	var r := _map(frame.x) * 5.2
	var f := _map(frame.z) * 4.6
	_rect(p + OFFSET, r, f, SHADOW)
	_rect(p - f * 0.5, r, f * 0.5, tile.lightened(0.26))
	_rect(p + f * 0.5, r, f * 0.5, tile.darkened(0.08))


func build() -> void:
	var data := []
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX] = _v
	data[Mesh.ARRAY_COLOR] = _c
	data[Mesh.ARRAY_INDEX] = _i
	mesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
	_v.clear()
	_c.clear()
	_i.clear()
