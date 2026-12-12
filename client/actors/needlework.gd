extends "res://actors/costume_detail.gd"
## Raised binding stitched to the imported fabric. Work from the player's
## re-skinned mesh, after the coat has been hung on its spring chains.
const PEARL := Color("fff3db")
const PLUM := Color("944863")
const INDIGO := Color("473763")
const PETAL := Color("ff9ba5")
const TIDE := Color("50c3c0")
const IRIS := Color("aa98e3")
static var _patterns := {}
var _sk: Skeleton3D
var _source_keys: Array = []
var _shifts: Array[PackedVector3Array] = []
var _seams := 0


static func sew(sk: Skeleton3D, id: String) -> MeshInstance3D:
	if not sk or G.quality.get("name") == "low" or id not in ["char_elaina",
			"char_elaina_apprentice", "char_elaina_swim_a", "char_elaina_swim_b"]:
		return null
	var source := sk.get_node_or_null("akari_hair") as MeshInstance3D
	if not source or not source.skin:
		return null
	if not _patterns.has(id):
		var work = new()
		work._sk = sk
		work._skin = source.skin
		_patterns[id] = work._cut(id)
	if not _patterns[id]:
		return null
	var part := MeshInstance3D.new()
	part.name = "GarmentRelief"
	part.mesh = _patterns[id]
	part.skin = source.skin
	part.skeleton = source.skeleton
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.visibility_range_end = 10.0 if G.quality.get("name") == "med" else 18.0
	part.visibility_range_end_margin = 1.0
	sk.add_child(part)
	return part


func _cut(id: String) -> ArrayMesh:
	if id == "char_elaina" or id == "char_elaina_apprentice":
		for side in [-1, 1]:
			_binding("elaina_ankle", 0, 1.0, 0.003, GOLD, DARK, 0, side)
		_binding("traveller_skirt", 1, 0.679, 0.006, PEARL, PLUM, 16)
		_binding("traveller_skirt", 1, 0.640, 0.002, GOLD, IRIS, 0)
		_binding("traveller_blouse", 0, 0.2397, 0.0045, GOLD, DARK, 12)
		if id == "char_elaina":
			_binding("traveller_satchel", 5, 0.4246, 0.0026, GOLD, PLUM, 8)
			_binding("traveller_satchel", 5, 0.5133, 0.0021, LIGHT, DARK, 0)
			for sleeve in [1, 5]:
				_binding("traveller_sleeves", sleeve, 0.865, 0.0045, LIGHT, PLUM, 8)
				_binding("traveller_sleeves", sleeve, 0.815, 0.0016, GOLD, DARK, 0)
			_binding("elaina_overcoat", 0, 0.0, 0.0105, GOLD, PLUM, 10)
			_binding("elaina_overcoat", 0, 0.143, 0.0038, Color("f5c99f"), INDIGO, 10)
		else:
			for side in [-1, 1]:
				_binding("apprentice_blouse", 0, 0.3333, 0.0028, GOLD, INDIGO, 6, side)
				_binding("apprentice_blouse", 0, 0.6667, 0.004, PLUM, GOLD, 0, side)
			_pin(PLUM, PETAL, ENAMEL, 0.74)
	elif id == "char_elaina_swim_a":
		_pin(Color("c33650"), Color("ffabb0"), TIDE, 1.04)
		_binding("akari_skirt", 0, 0.675, 0.005, PETAL, PLUM, 12)
		_binding("akari_skirt", 0, 0.547, 0.002, GOLD, PLUM, 0)
		for surface in [0, 2, 4]:
			if _fabric("akari_beach_shirt", surface):
				var hem := _edge(surface == 4)
				if surface == 4 and hem.size() > 59:
					for ix in [17, 26, 38, 50, 59]:
						var i: int = hem[ix]
						var c: Vector3 = _hair[Mesh.ARRAY_VERTEX][i] + _hair[Mesh.ARRAY_NORMAL][i] * 0.004
						_floret(i, c + Vector3.UP * 0.056, 0.028 if ix != 38 else 0.037, PETAL, PLUM)
				_sew(hem, 0.008 if surface == 4 else 0.0045, PLUM, PETAL, 10 if surface == 4 else 6)
	else:
		_pin(INDIGO, IRIS, TIDE, 1.0)
		_binding("akari_swim_waist", 0, 0.746, 0.003, PEARL, INDIGO, 14)
		_binding("akari_swim_waist", 1, 0.996, 0.0026, GOLD, IRIS, 0)
		if _fabric("akari_swim_waist", 1):
			_bow(_fastening(), INDIGO, IRIS, 0.057)
		if _use(_sk, "J_Bip_L_LowerArm"):
			var n := Vector3(0, 0.38, 0.93).normalized()
			_badge(Vector3(0.488, 1.232, 0.058), n, 0.025, TIDE)
	if _tri.is_empty():
		return null
	var mesh := ArrayMesh.new()
	var keys := []
	if _shifts.size():
		mesh.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
		for k in _shifts.size():
			mesh.add_blend_shape("sideSaddleFold" if k == 0 else "wallFold")
			var shape := []
			shape.resize(Mesh.ARRAY_MAX)
			var pos := _pos.duplicate()
			for i in _shifts[k].size():
				pos[i] += _shifts[k][i]
			shape[Mesh.ARRAY_VERTEX] = pos
			shape[Mesh.ARRAY_NORMAL] = _normal
			keys.append(shape)
	_flush(mesh, "cloth_detail_silk", false, keys)
	mesh.set_meta("seams", _seams)
	return mesh


## A folded double bow with a narrow underside and curved tails. Each point
## inherits the weight set at the fastening, including the bag's sway.
func _bow(i: int, tint: Color, lining: Color, size: float) -> void:
	var n: Vector3 = _hair[Mesh.ARRAY_NORMAL][i]
	n = Vector3(n.x, 0.15, n.z).normalized()
	var r := Vector3.UP.cross(n).normalized()
	var u := n.cross(r)
	var p: Vector3 = _hair[Mesh.ARRAY_VERTEX][i] + n * (size * 0.30)
	for s: int in [-1, 1]:
		var edge := r * size * s
		for band in 2:
			var start := _pos.size()
			for j in 17:
				var t := j / 16.0
				var a := t * TAU
				var c := p + edge * (0.50 - 0.5 * cos(a)) + u * (0.20 + 0.25 * sin(a)) * size
				var w := size * (0.11 + 0.18 * sin(PI * t))
				var v := (n + u * sin(a) - r * cos(a) * s * 0.6).normalized()
				var col := tint if cos(a) > -0.7 else lining
				if band:
					c = p + edge * (0.52 * t + sin(3.9 * t) * 0.18) - u * (0.93 + 0.29 * s) * t * size
					w = size * (0.089 + 0.095 * t)
					v = n
					col = lining if j in [13, 14] else tint
				c += n * size * (0.26 * sin(a) if not band else 0.34 * t)
				var lateral := r if band else u
				_stitch(i, c - lateral * w, v - lateral * 0.36, col.darkened(0.23))
				_stitch(i, c + n * w * 0.29, v, col)
				_stitch(i, c + lateral * w * 0.84, v + lateral * 0.22, col.lightened(0.15))
				_stitch(i, c + lateral * w, v + lateral * 0.45, GOLD)
				if j:
					for k in 3:
						var b := start + (j - 1) * 4 + k
						_triangle(b, b + 1, b + 4)
						_triangle(b + 4, b + 1, b + 5)
	_floret(i, p + n * size * 0.25, size * 0.38, lining, GOLD)


func _floret(i: int, c: Vector3, size: float, col: Color, edge: Color) -> void:
	var n: Vector3 = _hair[Mesh.ARRAY_NORMAL][i]
	var right := Vector3.UP.cross(n).normalized()
	var up := n.cross(right)
	for petal in 5:
		var a := TAU * petal / 5 + 0.31
		var d := right * sin(a) + up * cos(a)
		var side := n.cross(d)
		var start := _pos.size()
		_stitch(i, c + n * size * 0.27, n, LIGHT)
		for j in 9:
			var t := j / 8.0
			var w := size * (0.012 + sin(PI * t)) * (0.32 + t * 0.31)
			var p := c + size * (d * t + n * (0.12 + 0.32 * t * t))
			_stitch(i, p - w * side, n - side, col)
			_stitch(i, p + w * n * 0.36, n, col.lightened(0.34))
			_stitch(i, p + w * side, n + side, edge)
			if j:
				for k in 2:
					var v := start + 1 + (j - 1) * 3 + k
					_triangle(v, v + 1, v + 3)
					_triangle(v + 1, v + 4, v + 3)
		_triangle(start, start + 4, start + 6)


func _fastening() -> int:
	# Place the bow on the front-left edge of the peplum in bind space.
	var p: PackedVector3Array = _hair[Mesh.ARRAY_VERTEX]
	var best := -INF
	var idx := 0
	for i in p.size():
		var dot := p[i].dot(Vector3(-0.88, 0.0, 0.48))
		if dot > best:
			best = dot
			idx = i
	return idx


## The same five-petal hair clasp appears in three colourways. Convex petals
## and two free ends give a silhouette even edge-on.
func _pin(base: Color, tip: Color, stone: Color, s: float) -> void:
	if not _use(_sk, "J_Bip_C_Head"):
		return
	var c := Vector3(-0.066, 1.449, 0.071)
	var n := Vector3(-0.76, 0.12, 0.66).normalized()
	var r := -Vector3.UP.cross(n).normalized()
	var u := r.cross(n)
	for j in 5:
		var a := TAU * j / 5 + 0.23
		var d := (u * cos(a) + r * sin(a)) * s
		var v := d.cross(n)
		var b := c + n * 0.006
		_lock(c, b + d * 0.013, b + d * 0.027 + v * 0.008, b + d * 0.039, 0.012, n, base, false)
		_lock(b, b + d * 0.014 + n * 0.004, b + d * 0.021 + v * 0.004, b + d * 0.033, 0.006, n, tip, false)
	for j in 2:
		var end := c + r * (0.025 + 0.021 * j) - u * (0.092 - j * 0.032)
		_lock(c, c + r * 0.035 - u * 0.024, end - r * 0.008, end, 0.0055, n, base, false)
		_jewel(end, n, 0.004, 0.008, LIGHT)
	_badge(c + n * 0.010, n, 0.014, stone)


func _fabric(label: String, surface: int) -> bool:
	var mi := _sk.get_node_or_null(label) as MeshInstance3D
	if not mi or not mi.mesh or mi.mesh.get_surface_count() <= surface:
		return false
	_hair = mi.mesh.surface_get_arrays(surface)
	_source_keys = mi.mesh.surface_get_blend_shape_arrays(surface)
	while _shifts.size() < _source_keys.size():
		_shifts.append(PackedVector3Array())
	return _hair[Mesh.ARRAY_BONES] != null and _hair[Mesh.ARRAY_BONES].size() == 4 * _hair[Mesh.ARRAY_VERTEX].size()


func _binding(label: String, surface: int, v: float, width: float, edge: Color, shade: Color, repeats: int, side := 0) -> void:
	if not _fabric(label, surface):
		return
	var uv: PackedVector2Array = _hair[Mesh.ARRAY_TEX_UV]
	var p: PackedVector3Array = _hair[Mesh.ARRAY_VERTEX]
	var row := []
	for i in uv.size():
		if absf(uv[i].y - v) < 0.0015 and (side == 0 or p[i].x * side > 0):
			row.append(i)
	row.sort_custom(func(a, b): return uv[a].x < uv[b].x)
	_sew(row, width, edge, shade, repeats)


## The loose overshirt has no UV chart. Find its four corners and walk the
## outer half-edges between them. The importer may reorder any vertices.
func _edge(back: bool) -> Array:
	var tri: PackedInt32Array = _hair[Mesh.ARRAY_INDEX]
	var p: PackedVector3Array = _hair[Mesh.ARRAY_VERTEX]
	var count := {}
	var visits := PackedInt32Array()
	visits.resize(p.size())
	for i in tri.size():
		var a := tri[i]
		var b := tri[i - 2 if i % 3 == 2 else i + 1]
		var key := Vector2i(mini(a, b), maxi(a, b))
		count[key] = count.get(key, 0) + 1
		visits[a] += 1
	var boundary := {}
	for pair in count:
		if count[pair] == 1:
			for a in [pair.x, pair.y]:
				if not boundary.has(a):
					boundary[a] = []
				boundary[a].append(pair.y if a == pair.x else pair.x)
	var best := []
	var score := -INF
	for a in boundary:
		if visits[a] > 2:
			continue
		for b in boundary[a]:
			var row := [a, b]
			var total := p[a] + p[b]
			while visits[row[-1]] > 2 and row.size() <= boundary.size():
				var adj: Array = boundary[row[-1]]
				if adj.size() != 2:
					return []
				var i: int = adj[1] if adj[0] == row[-2] else adj[0]
				row.append(i)
				total += p[i]
			var merit := (-total.y if back else absf(total.x)) / row.size()
			if merit > score:
				score = merit
				best = row
	return best


## Every vertex in a cross-section copies four real skin influences. The
## rider and wall shape deltas are also sampled before the strip is joined.
func _stitch(i: int, p: Vector3, n: Vector3, tint: Color) -> void:
	var j := _pos.size()
	_point(p, n, tint, Vector2.ZERO, i)
	for k in _source_keys.size():
		var shift: Vector3 = _source_keys[k][Mesh.ARRAY_VERTEX][i] - _hair[Mesh.ARRAY_VERTEX][i]
		_shifts[k].resize(j + 1)
		_shifts[k][j] = shift


func _sew(row: Array, width: float, edge: Color, shade: Color, repeats: int) -> void:
	if row.size() < maxi(5, 2 * repeats + 1):
		return
	_seams += 1
	var pos: PackedVector3Array = _hair[Mesh.ARRAY_VERTEX]
	var normal: PackedVector3Array = _hair[Mesh.ARRAY_NORMAL]
	var last := row.size() - 1
	var start := _pos.size()
	for j in row.size():
		var i: int = row[j]
		var tangent := (pos[row[mini(last, j + 1)]] - pos[row[maxi(0, j - 1)]]).normalized()
		var n := normal[i].slide(tangent).normalized()
		var side := n.cross(tangent)
		if side.y < 0.0 and absf(tangent.x) + absf(tangent.z) > 0.7 and absf(pos[i].x) < 0.37:
			side = -side
		var t := float(j) / last
		var wave := 0.5 - 0.5 * cos(TAU * repeats * t)
		var p := pos[i] + n * (0.002 + 0.17 * width)
		_stitch(i, p - side * width * 0.66, n - side, shade.darkened(0.28))
		_stitch(i, p + n * width * 0.43, n, edge)
		_stitch(i, p + side * width * 0.47 + n * width * 0.42, n, edge.lightened(0.32))
		_stitch(i, p + side * width * (1.0 + wave * 1.6), n, shade)
		_stitch(i, p + side * width * (1.42 + wave * 1.6), n + side, edge)
		if j > 0:
			for h in 4:
				var a := start + (j - 1) * 5 + h
				_triangle(a, a + 1, a + 5)
				_triangle(a + 5, a + 1, a + 6)
	for j in repeats:
		var ix := roundi((j + 0.5) * last / repeats)
		var i: int = row[ix]
		var tangent := (pos[row[ix + 1]] - pos[row[ix - 1]]).normalized()
		var n := normal[i].slide(tangent).normalized()
		var up := n.cross(tangent)
		if up.y < 0.0:
			up = -up
		var c := pos[i] + n * (0.003 + width * 0.36) + up * width * 3.27
		var knot := _pos.size()
		_stitch(i, c + n * width * 0.93, n, PEARL)
		for h in 8:
			var a := TAU * h / 8.0
			var d := up * cos(a) * 2.45 + tangent * sin(a) * 1.59
			_stitch(i, c + d * width * (1.0 if h % 2 == 0 else 0.29), n + d * 0.48, edge if h % 2 == 0 else GOLD)
		for h in 8:
			_triangle(knot, knot + 1 + h, knot + 1 + (h + 1) % 8)
