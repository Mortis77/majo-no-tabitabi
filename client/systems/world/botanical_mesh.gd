extends RefCounted
## One immutable indexed mesh per botanical prototype. The imported positions,
## not its atlas, tell us where twigs end. UV.x selects a pigment, UV.y/UV2
## hold linear RGB (COLOR is reserved for the live MultiMesh tint). CUSTOM0
## is the local branch pivot and a deterministic bud phase for LOD / seasons.
const UP := Vector3.UP
const LEAF := 0
const BARK := 1
const PETAL := 2
const GREEN := 3
const POLLEN := 4
const GOLD := 2.39996323
var _p := PackedVector3Array()
var _n := PackedVector3Array()
var _uv := PackedVector2Array()
var _rg := PackedVector2Array()
var _bud := PackedFloat32Array()
var _vein := PackedFloat32Array()
var _ix := PackedInt32Array()
var _pivot := Vector3.ZERO
var _phase := 0.0
var _rng := RandomNumberGenerator.new()
var _name: String


# Worker: only immutable source arrays and this specimen's private buffers.
func grow(species: String, src: Array, crown: Dictionary, fruit: bool, branches: PackedVector3Array) -> void:
	_name = species
	_rng.seed = species.hash() + 847
	var c := Vector3(crown.cx, crown.cy, crown.cz)
	var r := Vector3(crown.rx, crown.ry, crown.rz)
	if species.begins_with("flower"):
		_bouquet(r.y * 2.0)
	elif species.begins_with("fern"):
		_bracken(maxf(r.x, r.z))
	elif species.begins_with("reed"):
		_reeds(r.y * 2.0)
	elif species.begins_with("pine"):
		_conifer(src, c, r)
	else:
		_sprays(src, c, r, fruit, branches)


# Main thread: publish the new surface to every instance sharing this mesh.
func publish(mesh: ArrayMesh) -> void:
	if _ix.is_empty():
		return
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _p
	arr[Mesh.ARRAY_NORMAL] = _n
	arr[Mesh.ARRAY_TEX_UV] = _uv
	arr[Mesh.ARRAY_TEX_UV2] = _rg
	arr[Mesh.ARRAY_CUSTOM0] = _bud
	arr[Mesh.ARRAY_CUSTOM1] = _vein
	arr[Mesh.ARRAY_INDEX] = _ix
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {}, (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RG_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))


func _v(p: Vector3, n: Vector3, k: int, col: Vector3, along := 0.0, across := 0.0) -> int:
	_vein.append(along)
	_vein.append(across)
	_p.append(p)
	_n.append(n.normalized())
	_uv.append(Vector2(k, col.z))
	_rg.append(Vector2(col.x, col.y))
	_bud.append(_pivot.x)
	_bud.append(_pivot.y)
	_bud.append(_pivot.z)
	_bud.append(_phase)
	return _p.size() - 1


func _tri(a: int, b: int, c: int) -> void:
	_ix.append(a)
	_ix.append(b)
	_ix.append(c)


func _strip(a: int, b: int, c: int, d: int) -> void:
	_tri(a, b, c)
	_tri(b, d, c)


func _rnd(lo: float, hi: float) -> float:
	return _rng.randf_range(lo, hi)


func _axis(t: float) -> Vector3:
	return Vector3(cos(t), 0.0, sin(t))


# Tapered triangular tubes. A pointed distant twig still has a side when
# viewed along its axis. Stems are rooted below grade, including on a slope.
func _stem(a: Vector3, b: Vector3, rad: float, k: int, col: Vector3, taper := 0.48) -> void:
	var d := (b - a).normalized()
	var x := d.cross(UP if absf(d.y) < 0.94 else Vector3.RIGHT).normalized()
	var y := d.cross(x)
	var s := _p.size()
	for j in 3:
		var u := j * TAU / 3.0
		var n := x * cos(u) + y * sin(u)
		_v(a + n * rad, n + UP * 0.34, k, col * 0.76)
		_v(b + n * rad * taper, n + UP * 0.34, k, col)
	for j in 3:
		var t := s + j * 2
		var e := s + ((j + 1) % 3) * 2
		_strip(t, e, t + 1, e + 1)


# A folded blade with an elevated midrib and independently lit margins.
# The palmate and fan outlines keep their characteristic clefts in silhouette.
func _blade(a: Vector3, d: Vector3, side: Vector3, n: Vector3, k: int, col: Vector3, form := 0) -> void:
	var w := side.normalized()
	var bend := UP * side.length()
	var start := _v(a, n, k, col * 0.63, 0.001)
	var ridge := _v(a + d * 0.46 + bend * 0.44, n + UP * 0.14, k, col * 1.06, 0.46)
	var tip := _v(a + d, n + d.normalized() * 0.22, k, col * Vector3(1.22, 1.13, 0.94), 1.0)
	for j in 2:
		var f := -1.0 if j == 0 else 1.0
		var edge := side * f
		var en := n + w * (0.36 * f)
		var tint := col * (1.03 if j == 0 else 0.86)
		var b := _v(a + d * 0.415 + edge + bend * 0.22, en, k, tint, 0.415, f)
		_tri(start, b, ridge)
		if form == 4:
			var scallop := _v(a + d * 0.16 + edge * 0.71 + bend * 0.1, en, k, tint * 0.86, 0.16, f * 0.86)
			var shoulder := _v(a + d * 0.66 + edge * 0.87 + bend * 0.18, en, k, tint * 1.06, 0.66, f)
			var point := _v(a + d * 0.85 + edge * 0.42 + bend * 0.12, n, k, tint * 1.14, 0.85, f * 0.86)
			_tri(start, scallop, b)
			_tri(ridge, b, shoulder)
			_tri(ridge, shoulder, point)
			_tri(ridge, point, tip)
		elif form == 0:
			_tri(ridge, b, tip)
		elif form == 1: # maple
			var lobe := _v(a + d * 0.77 + edge * 0.92, en, k, tint * 1.18, 0.77, f)
			var notch := _v(a + d * 0.57 + edge * 0.33 + bend * 0.24, n, k, tint, 0.57, f * 0.42)
			_tri(ridge, b, lobe)
			_tri(ridge, lobe, notch)
			_tri(ridge, notch, tip)
		elif form == 2: # ginkgo
			var rim := _v(a + d * 0.83 + edge * 1.33, en, k, tint * 1.21, 0.83, f)
			var peak := _v(a + d * 1.09 + edge * 0.57, en, k, tint * 1.32, 0.95, f * 0.49)
			_tri(ridge, b, rim)
			_tri(ridge, rim, peak)
			_tri(ridge, peak, tip)
		else: # wide basal leaf
			var shoulder := _v(a + d * 0.71 + edge * 0.72 + bend * 0.23, en, k, tint * 1.12, 0.71, f * 0.88)
			_tri(ridge, b, shoulder)
			_tri(ridge, shoulder, tip)


func _sprays(arr: Array, c: Vector3, r: Vector3, fruit: bool, branches: PackedVector3Array) -> void:
	var pts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	if arr[Mesh.ARRAY_TEX_UV2] == null:
		return
	var corners: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
	var used := {}
	var willow := _name.begins_with("willow")
	var form := 1 if _name.begins_with("maple") else 2 if _name.begins_with("ginkgo") else 0 if willow else 3
	var shrub := r.y < 1.0
	for i in pts.size():
		var o := corners[i]
		var at := pts[i] - Vector3(o.x, o.y, 0.0)
		var key := Vector3i((at * 80.0).round())
		if used.has(key):
			continue
		used[key] = true
		_pivot = at
		_phase = _rng.randf()
		var size := o.length() * 0.79
		var rel := (at - c) / r
		var outer := rel.normalized()
		var n := (outer * 0.81 + UP * 0.56).normalized()
		var light := clampf(rel.y * 0.48 + rel.length() * 0.24 + 0.39, 0.03, 1.0)
		var tone := Vector3(0.42, 0.58, 0.72).lerp(Vector3(1.26, 1.1, 0.95), light) * _rnd(0.85, 1.11)
		if fruit:
			_fruit(at, size)
			continue
		var spin := atan2(outer.z, outer.x) + _rnd(-0.7, 0.7)
		var axis := _axis(spin)
		var base := at - (axis + UP * 0.44) * size * 0.57
		if shrub:
			base = Vector3(at.x * 0.4, -0.08, at.z * 0.4)
		# Seat the lowest joint on a real branch of the imported trunk.
		# Its small collar overlaps the old wood through wind movement.
		var wood := Vector3(0.26, 0.22, 0.19) if _name == "birch" else Vector3(0.17, 0.09, 0.035)
		if not branches.is_empty():
			var joint := branches[0]
			var best := joint.distance_squared_to(base)
			for v in branches:
				var d2 := v.distance_squared_to(base)
				if d2 < best:
					best = d2
					joint = v
			base = joint.lerp(at, 0.47).lerp(base, 0.24)
			joint += (joint - base).normalized() * 0.038
			_stem(joint, base, size * 0.023, BARK, wood, 0.61)
		_stem(base, at, size * 0.014, BARK, wood)
		# Inner leaves weave together in three dimensions. Smaller, separated
		# pairs break the outer contour and leave skylights between sprays.
		if shrub:
			for j in 4:
				var s := _axis(spin + j * GOLD)
				var b := base.lerp(at, 0.22 + j * 0.15)
				var v := s * size * _rnd(0.61, 1.11) + UP * size * _rnd(0.35, 0.84)
				_blade(b, v, s.cross(UP) * size * 0.21, UP + s, LEAF, tone * 0.82, 4)
		for j in 10:
			var a := spin + j * GOLD
			var u := _axis(a)
			var v := _axis(a + PI * 0.5) + UP * _rnd(-0.58, 0.58)
			var d := u * _rnd(0.36, 0.59) + UP * _rnd(-0.37, 0.43)
			var hue := tone * _rnd(0.63, 0.94)
			_blade(at, d * size, v * (0.162 * size), n + u * 0.43, LEAF, hue, 0 if willow else 4)
		for j in 3:
			var angle := spin + (j - 1) * 1.93 + _rnd(-0.58, 0.58)
			var u := _axis(angle)
			var v := _axis(angle + PI * 0.5)
			var branch := u * _rnd(0.55, 0.79) + UP * _rnd(-0.38, 0.49)
			if willow:
				branch = u * 0.26 + Vector3.DOWN * _rnd(0.81, 1.63)
			branch *= size
			_stem(at, at + branch, size * 0.0058, BARK, Vector3(0.19, 0.16, 0.045), 0.2)
			var pairs := 7 if willow else 6
			for t in pairs:
				var f := (t + 1.0) / pairs
				var b := at + branch * f
				var side := v * (1.0 if t % 2 == 0 else -1.0)
				var dir := (branch.normalized() * 0.58 + side * (1.0 - 0.71 * f) + UP * _rnd(-0.53, 0.4)).normalized()
				var crosswise := dir.cross(UP).normalized() + UP * _rnd(-0.63, 0.63)
				var len := size * _rnd(0.193, 0.389)
				if willow:
					dir = (Vector3.DOWN + side * 0.41 + u * _rnd(0.12, 0.66)).normalized()
				var width := 0.115 if willow else 0.42 if form == 1 else 0.278
				_blade(b, dir * len, crosswise * len * width, n + dir * 0.48 + UP * 0.32, LEAF, tone * _rnd(0.81, 1.28), form)


func _conifer(src: Array, c: Vector3, r: Vector3) -> void:
	# Trace the ends of baked boughs, keeping their descending tiers.
	var pts: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var cells := {}
	for pt in pts:
		var rel := (pt - c) / r
		var h := clampf(rel.y * 0.5 + 0.5, 0.0, 1.0)
		var axis := Vector3(rel.x, 0, rel.z)
		if axis.length() < (1.0 - h) * 0.56:
			continue
		var cell := Vector3i((pt * 1.85).round())
		if cells.has(cell):
			continue
		cells[cell] = true
		_pivot = pt
		_phase = _rng.randf()
		var u := axis.normalized()
		var v := u.cross(UP)
		var size := minf(0.89, r.x * _rnd(0.15, 0.29)) * (1.0 - h * 0.4)
		var tone := Vector3(0.81, 0.97, 1.05) * (0.68 + h * 0.49)
		for j in 3:
			var b := pt - (u - UP * 0.22) * size * 0.58
			var d := (u * 0.89 + v * (j - 1) * 0.49 - UP * _rnd(0.07, 0.53)) * size
			_stem(b, b + d, size * 0.015, BARK, Vector3(0.15, 0.12, 0.058), 0.29)
			# Alternate the needles around the shoot. Each sprays out from
			# its own base with a fine lighter tip and a darker inner edge.
			for t in 9:
				var f := (t + 1) * 0.11
				var dir := v if t % 2 else -v
				var pivot := b + d * f
				var needle := d * 0.26 + size * (dir * (0.27 - 0.19 * f) + UP * _rnd(-0.11, 0.19))
				var side := (needle.cross(UP).normalized() + UP * _rnd(-0.57, 0.57)) * size * 0.035
				var n := UP + dir * 0.49 + u * 0.47
				var col := tone * _rnd(0.91, 1.32)
				var a := _v(pivot, n, LEAF, col * 0.69)
				var mid := pivot + needle * 0.32
				var x := _v(mid + side, n + dir * 0.17, LEAF, col)
				var y := _v(mid - side, n - dir * 0.17, LEAF, col * 0.87)
				var end := _v(pivot + needle, n, LEAF, col * Vector3(1.32, 1.18, 0.91))
				_strip(a, x, y, end)


func _fruit(at: Vector3, size: float) -> void:
	if _name == "gorse":
		_bloom(at, (_axis(_phase * TAU) + UP).normalized(), size * 0.55, 5, 0.58, POLLEN)
		return
	var apple := _name == "apple"
	var r := clampf(size * 0.51, 0.061, 0.13) if apple else size * 0.32
	for j in (1 if apple else 4):
		var p := at + (_axis(j * GOLD) - UP * (j * 0.41)) * r * 0.84
		_oval(p, UP, r, r * 1.07, Vector3(0.84, 0.065, 0.018) if apple else Vector3(0.69, 0.027, 0.071), POLLEN, 8 if apple else 5)
		_stem(p + UP * r, at + UP * size, r * 0.085, BARK, Vector3(0.12, 0.07, 0.03))


func _oval(p: Vector3, n: Vector3, r: float, h: float, col: Vector3, k: int, sides: int) -> void:
	var x := n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else UP).normalized()
	var y := n.cross(x)
	var bot := _v(p - n * h, -n, k, col * 0.51)
	var cap := _v(p + n * h, n, k, col * 1.31)
	var s := _p.size()
	for j in sides:
		var t := TAU * j / sides
		var v := x * cos(t) + y * sin(t)
		_v(p + v * r * 0.87 - n * h * 0.47, v - n * 0.36, k, col * 0.71)
		_v(p + v * r + n * h * 0.34, v + n * 0.32, k, col)
		var a := s + j * 2
		var b := s + ((j + 1) % sides) * 2
		_strip(a, b, a + 1, b + 1)
		_tri(bot, a, b)
		_tri(a + 1, b + 1, cap)


func _bouquet(h: float) -> void:
	var small := _name == "flower1"
	var bell := _name == "flower2"
	var count := 6 if small else 5 if bell else 4
	var green := Vector3(0.12, 0.35, 0.038)
	for j in count:
		_phase = _rng.randf()
		var u := _axis(j * GOLD + _rnd(-0.27, 0.27))
		var v := u.cross(UP)
		var radius := h * (0.04 if j == 0 else _rnd(0.18, 0.31))
		var a := u * radius * 0.37 - UP * 0.075
		var m := u * radius * 0.48 + UP * (h * _rnd(0.33, 0.49)) + v * h * 0.043
		var tip := u * radius + UP * h * (1.02 if j == 0 else _rnd(0.68, 0.97))
		_stem(a, m, h * 0.009, GREEN, green * 0.8, 0.73)
		_stem(m, tip, h * 0.0067, GREEN, green, 0.64)
		for i in 5:
			var b := a.lerp(m, 0.37 + 0.15 * i) if i < 4 else m.lerp(tip, 0.32)
			var side := v * (1.0 if i % 2 == 0 else -1.0)
			var len := h * (0.28 - i * 0.032)
			var d := (side * 0.7 + u * _rnd(0.17, 0.83) + UP * _rnd(0.24, 0.92)) * len
			_blade(b, d, d.cross(UP).normalized() * len * 0.21, UP + side * 0.62, GREEN, green * _rnd(0.72, 1.2), 3)
		var n := (UP + u * _rnd(0.37, 1.03) + v * _rnd(-0.48, 0.48)).normalized()
		var r := h * (0.116 if small else 0.083 if bell else 0.123) * _rnd(0.84, 1.12)
		_bloom(tip, n, r, 9 if small else 6 if bell else 7, 0.21 if small else 0.93 if bell else 0.47)
		var b := m.lerp(tip, 0.51)
		var bud := b + (UP + v * 0.65) * h * _rnd(0.15, 0.26)
		_stem(b, bud, h * 0.0044, GREEN, green)
		if bell:
			_bloom(bud, (v + UP * 0.69).normalized(), r * 0.81, 5, 0.83)
		else:
			_oval(bud, UP, r * 0.2, r * 0.34, Vector3(1.0, 0.82, 0.85), PETAL, 5)
			_oval(bud - UP * r * 0.18, UP, r * 0.22, r * 0.21, green, GREEN, 5)


func _bloom(p: Vector3, n: Vector3, r: float, count: int, cup: float, k := PETAL) -> void:
	var x := n.cross(Vector3.RIGHT if absf(n.x) < 0.9 else UP).normalized()
	var y := n.cross(x)
	var base := Vector3(1.0, 0.65, 0.035) if k == POLLEN else Vector3(1.08, 1.03, 1.06)
	var width := 3.99 / count
	for j in count:
		var t := j * TAU / count + _phase
		var u := x * cos(t) + y * sin(t)
		var v := y * cos(t) - x * sin(t)
		var size := r * _rnd(0.86, 1.1)
		var out := u * size
		var rise := n * size
		var side := v * size * width
		var lift := cup + _rnd(-0.12, 0.13) + (0.13 if j % 2 == 0 else 0.0)
		var hue := base * _rnd(0.88, 1.13)
		var mid := p + out * 0.52 + rise * lift * 0.27
		var end := p + out * 0.93 + rise * lift
		var face := n - u * lift
		var a := _v(p + out * 0.048, face, k, hue * Vector3(0.91, 0.46, 0.31), 0.048)
		var b := _v(mid, face, k, hue * Vector3(1.06, 0.9, 0.88), 0.52)
		var e := _v(end + out * 0.042, face + u * 0.34, k, hue * 1.24, 0.97)
		for f in [-1.0, 1.0]:
			var axis := side * float(f)
			var norm := face - v * (float(f) * 0.52)
			var q := _v(mid + axis * 0.81 + rise * 0.12, norm, k, hue * 0.9, 0.52, float(f))
			var z := _v(end + axis * 0.87 - out * 0.13 + rise * 0.073, norm, k, hue * 1.13, 0.8, float(f))
			var w := _v(end + axis * 0.49 + out * 0.091 + rise * 0.036, face + u * 0.14, k, hue * 1.33, 1.0, float(f) * 0.57)
			_tri(a, b, q)
			_tri(b, q, z)
			_tri(b, z, w)
			_tri(b, w, e)
		if j % 2 == 0:
			_blade(p - rise * 0.11, out * 0.42 + rise * 0.09, side * 0.34, u, GREEN, Vector3(0.19, 0.41, 0.051))
	var core := p + n * r * 0.08
	_oval(core, n, r * 0.29, r * 0.184, Vector3(1.0, 0.46, 0.031), POLLEN, 9)
	for i in 11:
		var d := x * cos(i * GOLD) + y * sin(i * GOLD)
		var b := core + d * r * sqrt(float(i) / 11.0) * 0.24
		var a := b + n * r * (0.179 + _rnd(-0.02, 0.07) + cup * 0.17)
		_stem(b, a, r * 0.019, POLLEN, Vector3(0.94, 0.38, 0.012))
		_oval(a, n, r * 0.042, r * 0.046, Vector3(1.48, 0.93, 0.17), POLLEN, 4)


# Bowed rachis with alternating, tapered pinnae and a tightly coiled
# unfurling crozier in the centre. Keep the root and original colony size.
func _bracken(r: float) -> void:
	for j in (11 if _name == "fern1" else 8):
		_phase = _rng.randf()
		var d := _axis(GOLD * j)
		var side := d.cross(UP)
		var size := r * _rnd(0.68, 1.05)
		var old := -UP * 0.062
		var lift := _rnd(0.81, 1.23)
		for k in range(1, 11):
			var t := k * 0.1
			var p := (d * t + UP * lift * (t * 1.24 - t * t * 1.13)) * size
			var col := Vector3(0.42, 0.61, 0.73).lerp(Vector3(1.51, 1.2, 0.74), t)
			_stem(old, p, size * (0.011 - t * 0.007), LEAF, col, 0.8)
			for f in 2:
				var u := side if f else -side
				var at := old.lerp(p, 0.33 if f else 0.79)
				var w := (0.024 + 0.17 * sin(PI * t)) * size
				var end := u * w + d * 0.087 * size + UP * _rnd(-0.021, 0.066)
				_blade(at, end, end.cross(UP).normalized() * w * 0.24, UP + u * 0.41, LEAF, col, 3)
			old = p
	for j in 2:
		var d := _axis(j * GOLD)
		var foot := d * r * 0.14
		var c := foot + UP * r * (0.57 + j * 0.12)
		var old := foot - UP * 0.055
		for k in 15:
			var a := k * 0.56
			var p := c + (UP * sin(a) - d * cos(a)) * r * (0.091 - k * 0.005)
			_stem(old, p, r * 0.014, LEAF, Vector3(1.52, 1.13, 0.56), 0.97)
			old = p


func _reeds(h: float) -> void:
	for j in 20:
		_phase = _rng.randf()
		var u := _axis(j * GOLD)
		var side := u.cross(UP)
		var root := u * h * _rnd(0.017, 0.225) - UP * 0.12
		var top := root + (UP + u * _rnd(0.09, 0.43)) * h * _rnd(0.62, 1.13)
		var stalk := Vector3(0.8, 0.92, 0.54) * _rnd(0.83, 1.13)
		_stem(root, top, h * 0.0072, LEAF, stalk)
		for i in 3:
			var d := UP * _rnd(0.14, 0.34) + u * _rnd(0.07, 0.24) + side * (0.19 if i % 2 else -0.19)
			_blade(root.lerp(top, 0.17 + i * 0.22), d * h, d.cross(UP).normalized() * 0.022 * h, UP + u, LEAF, stalk)
		if j % 3 == 0:
			_oval(top, (top - root).normalized(), h * 0.014, h * 0.095, Vector3(0.44, 0.21, 0.067), POLLEN, 6)
