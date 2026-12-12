extends RefCounted
## Unit geometry, built once. UV is longitudinal distance and edge.
## UV2 selects the vertex motion and the per-piece phase. No texture cards.
var _st := SurfaceTool.new()


func _begin() -> void:
	_st.clear()
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)


func _v(p: Vector3, u: float, v: float, tag: Vector2) -> void:
	_st.set_uv(Vector2(u, v))
	_st.set_uv2(tag)
	_st.add_vertex(p)


func _band(a: Vector3, b: Vector3, c: Vector3, d: Vector3, u: float, v: float, tag: Vector2) -> void:
	_v(a, u, 0, tag)
	_v(b, u, 1, tag)
	_v(c, v, 1, tag)
	_v(a, u, 0, tag)
	_v(c, v, 1, tag)
	_v(d, v, 0, tag)


func _out(a: float) -> Vector3:
	return Vector3(sin(a), 0, cos(a))


func _ribbon(start: float, span: float, radius: float, width: float, tilt: float, tag: Vector2, count: int) -> void:
	var axis := Basis(Vector3.BACK, tilt)
	for j in count:
		var u := float(j) / count
		var v := float(j + 1) / count
		var a := axis * _out(start + span * u)
		var b := axis * _out(start + span * v)
		var wa := width * pow(maxf(0.0, sin(PI * u)), 0.7)
		var wb := width * pow(maxf(0.0, sin(PI * v)), 0.7)
		_band(a * (radius - wa), a * (radius + wa), b * (radius + wb), b * (radius - wb), u, v, tag)


## A vertical foliate guard around the point of reflection.
func guard(fine: bool) -> ArrayMesh:
	_begin()
	for i in 12:
		var a := TAU * i / 12.0
		_ribbon(a, 0.54, 1.0, 0.029, 0.0, Vector2(7, 0), 9)
		_ribbon(a - 0.16, 0.31, 0.852, 0.012, 0.0, Vector2(7, 1), 8)
		var side := _out(a + PI / 2.0)
		var d := _out(a)
		var tip := 1.32 if i % 3 == 0 else 1.11
		_band(d * 0.78, d + side * 0.056, d * tip, d - side * 0.056, 0, 1, Vector2(7, 0))
		if fine and i % 2 == 0:
			_band(d * 0.12, d * 0.54 + side * 0.08, d * 0.76, d * 0.54 - side * 0.08, 0, 1, Vector2(7, 1))
	return _st.commit()


func wake(fine: bool) -> ArrayMesh:
	_begin()
	for i in (6 if fine else 4):
		var side := 1.0 if i % 2 == 0 else -1.0
		var j := floorf(i * 0.5)
		for k in 14:
			var u := float(k) / 14.0
			var v := float(k + 1) / 14.0
			var a := Vector3(side * (0.21 + 0.52 * u), j * 0.18 + 0.22 * u * u, -u * 1.66)
			var b := Vector3(side * (0.21 + 0.52 * v), j * 0.18 + 0.22 * v * v, -v * 1.66)
			_band(a, a + Vector3.UP * 0.066 * (1.0 - u), b + Vector3.UP * 0.066 * (1.0 - v),
				b, u, v, Vector2(8, side * j))
	return _st.commit()


## Two claws sweep in opposite directions.
func slash(fine: bool) -> ArrayMesh:
	_begin()
	_ribbon(-1.38, 2.65, 0.87, 0.105, 0.46, Vector2(0, 0), 49)
	_ribbon(-1.01, 2.36, 1.0, 0.036, 0.36, Vector2(0, 0.13), 36)
	if fine:
		_ribbon(1.25, -2.46, 0.91, 0.065, -0.36, Vector2(0, 0.24), 44)
		_ribbon(-1.36, 2.34, 0.69, 0.019, 0.57, Vector2(0, 0.05), 36)
	return _st.commit()


## Split facets, pointed and slightly asymmetric. The shader keeps each
## blade rigid as the scattering impulse carries it away from the core.
func _chip(dir: Vector3, w: float, h: float, tag: Vector2) -> void:
	var right := dir.cross(Vector3.UP).normalized() * w
	var up := dir.cross(right) * 0.62
	var tip := dir * h
	var heel := -dir * h * 0.32
	for i in 4:
		var a := TAU * i / 4.0
		var b := TAU * (i + 1) / 4.0
		var p := right * cos(a) + up * sin(a)
		var q := right * cos(b) + up * sin(b)
		# NORMAL holds the launch axis.
		_st.set_normal(dir)
		_v(heel, 0, 0.2, tag)
		_v(p, 0.34, i * 0.25, tag)
		_v(q, 0.34, i * 0.25, tag)
		_v(tip, 1, 1, tag)
		_v(q, 0.34, i * 0.25, tag)
		_v(p, 0.34, i * 0.25, tag)


func impact(fine: bool) -> ArrayMesh:
	_begin()
	for i in (39 if fine else 19):
		var a := i * 2.39996
		var t := fmod(i * 0.75488, 1.0)
		var dir := (_out(a) + Vector3.UP * (t * 2.7 - 1.04)).normalized()
		var shard := i % 3 == 0
		_chip(dir, 0.047 if shard else 0.012, 0.14 + 0.18 * t, Vector2(1 if shard else 2, fmod(i * 0.61803, 1.0)))
	for i in 3:
		_ribbon(TAU * i / 3, 1.98, 0.85, 0.028, 0.0, Vector2(3, i * 0.1), 27)
	return _st.commit()


## Interlocking latitude bands. Each face carries its own pivot, relative
## vertices and barycentric coordinates so the rim stays sharp as it turns.
func _pane(a: Vector3, b: Vector3, c: Vector3, seed_value: float) -> void:
	var pivot := (a + b + c).normalized()
	var tag := Vector2(9, fmod(seed_value * 0.618034, 1.0))
	_st.set_normal(pivot)
	_v(a - pivot, 0, 0, tag)
	_v(b - pivot, 1, 0, tag)
	_v(c - pivot, 0, 1, tag)


func _shell_point(i: int, j: int, rows: int, n: int) -> Vector3:
	var lat := PI * (float(j) / rows - 0.5)
	return _out(TAU * (float(i) + 0.43 * j) / n) * cos(lat) + Vector3.UP * sin(lat)


func fracture(fine: bool) -> ArrayMesh:
	_begin()
	var n := 11 if fine else 8
	var rows := 6 if fine else 4
	for j in rows:
		for i in n:
			var a := _shell_point(i, j, rows, n)
			var b := _shell_point(i + 1, j, rows, n)
			var c := _shell_point(i, j + 1, rows, n)
			var d := _shell_point(i + 1, j + 1, rows, n)
			var index := float((i + j * n) * 2)
			if j > 0:
				_pane(a, b, c, index)
			if j + 1 < rows:
				_pane(d, c, b, index + 1.0)
	return _st.commit()


func wave(fine: bool) -> ArrayMesh:
	_begin()
	var n := 24 if fine else 13
	for i in n:
		var seed_value := fmod(i * 0.75488, 1.0)
		var a := TAU * (i + 0.24 * seed_value) / n
		var dir := (_out(a) * (0.45 + seed_value) + Vector3.UP).normalized()
		_chip(dir, 0.034 + seed_value * 0.025, 0.15 + seed_value * 0.24, Vector2(4, seed_value))
		if fine:
			_chip((_out(a + 0.09) + Vector3.UP * 0.42).normalized(), 0.014, 0.16, Vector2(5, seed_value))
	for i in 8:
		_ribbon(TAU * i / 8, 0.93, 0.98, 0.042, 0.0, Vector2(6, 0), 16)
		_ribbon(TAU * (i + 0.45) / 8, 0.71, 0.90, 0.016, 0.0, Vector2(6, 1), 14)
	return _st.commit()
