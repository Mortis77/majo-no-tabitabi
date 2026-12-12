extends RefCounted
## Dress existing surfaces, never change the map, the far collision mesh
## or the RNG sequence used for trunks. Built on Landforms' worker.
const Batch := preload("res://systems/world/wonder_mesh.gd")
const U := Vector3.UP
const CHALK := Color("dedaca")
const SHALE := Color("76768c")
const SEAGRASS := Color("91b855")
const FERN := Color("468359")
const FLINT := Color("777b83")
const LILAC := Color("b595ef")
const AZURE := Color("699ff2")
var low := false
var groups := {}


func _batch(site: String, p: Vector3, close := false) -> Batch:
	var key := "%s_%d_%d_%s" % [site, floori(p.x / 185), floori(p.z / 185), "small" if close else "large"]
	if not groups.has(key):
		var g := Batch.new()
		g.rng.seed = hash(key)
		g.scatter.seed = hash(key) + 58037
		g.simple = low
		groups[key] = g
	return groups[key]


func far_range() -> float:
	return 630.0 if low else 930.0


func attach(root: Node3D, rock: Material, noise: Texture2D, stats: Dictionary) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://render/wonder.gdshader")
	mat.set_shader_parameter("look_noise", noise)
	var tris := {}
	for key: String in groups:
		var g: Batch = groups[key]
		if g._tri.is_empty() and g.bed._tri.is_empty():
			continue
		var m := MeshInstance3D.new()
		m.name = "wonder_" + key
		m.mesh = g.compose(mat,rock)
		var close := key.ends_with("_small")
		m.visibility_range_end = (152.0 if low else 242.0) if close else far_range()
		m.visibility_range_end_margin = 24.0 if close else 72.0
		m.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
		m.extra_cull_margin = 0.3
		if close:
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(m)
		var site := key.get_slice("_", 0)
		tris[site] = int(tris.get(site, 0)) + (g._tri.size() + g.bed._tri.size()) / 3
	stats["wonder_tris"] = tris
	print("[wonders] ", groups.size(), " batches ", tris)
	groups.clear()


## Work from the actual near rings, including the splits and projecting
## shelves. Bare rock on most of a face makes the isolated pines legible.
func tower(t: Dictionary, rings: Array, cap: Array) -> void:
	if t.has("spire") or t.has("partner") or float(t.r) < 3.2:
		return
	var marine: bool = t.kind == "stack"
	var center := Vector3(t.x, t.top, t.z)
	var g := _batch("chalk" if marine else "bay", center)
	var rim: PackedVector3Array = cap[0]
	var hot := bool(t.get("autumn",false)) or int(t.seed) % 7 == 0
	var s := clampf(float(t.r) * 0.28, 1.35, 4.2)
	var count := clampi(ceili(float(t.r) * 0.96), 5, 23)
	for j in count:
		var i := int(g.rng.randi() % rim.size())
		var p := rim[i]
		var out := (p - center).normalized()
		var tint := SEAGRASS if marine else (Batch.AMBER if hot and j % 3 else Batch.JADE)
		var r := s * g.jitter(0.39, 1.0)
		g.mass(p.lerp(cap[1][i], 0.48), r, r * (0.25 if marine else 0.49), tint.darkened(g.jitter(0.0,0.28)), true, out)
		if not marine and (j == 0 or (j % 7 == 0 and not low)):
			g.pine(p, out, r * 2.45 + 1.0, tint, low)
	if marine:
		_shingle(g, rings, center)
		return
	for j in (1 if low else clampi(count / 4, 1, 4)):
		var idx := int(g.jitter(0.32, 0.89) * (rings.size() - 1))
		var row: PackedVector3Array = rings[idx]
		var i := int(g.rng.randi() % row.size())
		var p := row[i]
		if p.y < 7.0:
			continue
		var out := ((p - center) * Vector3(1,0,1)).normalized()
		var r := g.jitter(0.47, 0.96) * s
		g.mass(p, r, r * 0.49, SHALE, false, out, 0.49)
		g.mass(p + U * r * 0.35, r * 0.91, r * 0.24, FERN, true, out)
		if j % 2 == 0:
			g.pine(p, out, r * g.jitter(1.7,2.4), Batch.AMBER if hot else Batch.PINE, low)
		if not low:
			_trail(g, p, out, r * 2.7, false)


## Narrow, tapering, jointed sprays. Each tuft is a small solid crown.
func _trail(g: Batch, p: Vector3, out: Vector3, length: float, flower: bool) -> void:
	var tip := p - U * length + out * 0.18 * length
	var bend := p.lerp(tip, 0.46) + out * 0.1 * length
	g.limb(p, bend, tip, length * 0.019, length * 0.004, 4)
	for k in (3 if low else 6):
		var u := (float(k) + 0.42) / (3.0 if low else 6.0)
		var b := p.lerp(bend, u / 0.46) if u < 0.46 else bend.lerp(tip, (u - 0.46) / 0.54)
		var r := length * g.jitter(0.082, 0.143) * (1.0 - 0.61 * u)
		var col := Batch.ROSE.lerp(Batch.MILK, u * 0.65) if flower else FERN.lerp(SEAGRASS, u * 0.57)
		var d := U.cross(out) * (1 if k % 2 else -1)
		if flower:
			# Racemes overlap the supporting twig at different angles.
			r *= 0.72
			g.mass(b + d*r*0.49, r, r * 1.34, col, true, out, 0.73, 5)
			if not low:
				for i in 3:
					var v := g.radial(2.4 * i + u * 8.6)
					g.leaf(b, (v - U * 1.42) * r * 1.55, r * 0.31, col.lightened(0.2), v)
		else:
			g.mass(b + d * r * 0.29, r, r * 2.22, col, true, out, 0.86, 5)


## Leave a clear runway along the stream. Cap coordinates come from the
## same triangulation as the depression round the spring, not the sea floor.
func island(data: Dictionary, cap: Array, shelves: Array, spring: Vector2) -> void:
	var p := Vector3(data.x, data.y, data.z)
	var g := _batch("isle", p)
	var fine := _batch("isle", p, true)
	var drop := Vector2.from_angle(float(data.fall))
	var rim: PackedVector3Array = cap[0]
	for k in rim.size():
		var a := rim[k]
		var out := (a - p).normalized()
		if Vector2(out.x,out.z).dot(drop) > 0.962:
			continue
		var s := g.jitter(1.13, 2.84)
		var amber := out.x > 0.42 or out.z < -0.61
		var tint := Batch.AMBER if amber else Batch.JADE
		g.mass(a - U * 0.34, s, s * 0.63, SHALE, false, out, 0.68)
		g.mass(a.lerp(cap[1][k], 0.34), s, s * 0.46, tint.darkened(g.jitter(0.07,0.32)), true, out)
		if k % 6 == 1:
			g.pine(a, out, s * 2.37, tint if amber else Batch.PINE, low)
		if k % (4 if low else 2) == 1:
			_trail(g, a, out, g.jitter(3.0,8.5), amber and k % 3 != 1)
		if low:
			continue
		for j in range(2,7):
			var c: Vector3 = cap[j][k]
			var f := Vector2(c.x, c.z) - spring
			if f.length() < 2.7 or (f.dot(drop) > 0.0 and absf(f.cross(drop)) < 1.9):
				continue
			if fine.rng.randf() < 0.61:
				fine.tuft(c - U * 0.04, fine.jitter(0.25, 0.82), LILAC if j % 2 else Batch.AMBER)
			else:
				fine.mass(c, fine.jitter(0.43, 0.93), fine.jitter(0.18,0.49), FERN, true, out)
	for row: PackedVector3Array in shelves:
		for k in range(0,row.size(), 8 if low else 4):
			var a := row[k]
			var out := ((a - p) * Vector3(1,0,1)).normalized()
			if Vector2(out.x,out.z).dot(drop) < 0.89:
				g.mass(a, g.jitter(1.4,2.6), g.jitter(0.84,2.51), SHALE.darkened(0.22), false, out, 0.57)


func _shingle(g: Batch, rows: Array, c: Vector3) -> void:
	var shore: PackedVector3Array = rows[0]
	for row: PackedVector3Array in rows:
		if absf(row[0].y) < absf(shore[0].y):
			shore = row
	for i in range(0,shore.size(), 4 if low else 2):
		var p := shore[i]
		var out := ((p - c) * Vector3(1,0,1)).normalized()
		p.y = -0.07
		g.mass(p, g.jitter(0.7,2.1), g.jitter(0.31,1.05), FLINT, false, out)
		if i % 4:
			g.mass(p + out * 0.94, g.jitter(0.35,0.97), 0.43, CHALK, false, out)


## Take the actual cross-sections of the arch, including its open throat.
## Moss follows the crest, discontinuous hard beds project from its sides.
func arch(rows: Array) -> void:
	var g := _batch("chalk", rows[0][0])
	var fine := _batch("chalk", rows[0][0], true)
	for i in range(1, rows.size()):
		var ring: PackedVector3Array = rows[i]
		var n := ring.size()
		var out := (ring[0] - ring[n/2]).normalized()
		for k in [n/4 - 1, n/4, n/4 + 1]:
			var p := ring[k]
			g.mass(p, g.jitter(1.09,2.51), g.jitter(0.34,0.97), SEAGRASS.darkened(g.jitter(0.0,0.22)), true, out, 1.22)
			if not low and (i + k) % 4 == 0:
				fine.tuft(p + U * 0.45, fine.jitter(0.48,1.07), Batch.ROSE)
		for side in 2:
			var dir := out if not side else -out
			var start: int = 0 if not side else n/2
			for j in [-1,0,1,2,3]:
				if sin(i * 0.49 + j * 7.7 + side) < -0.21:
					continue
				var p := ring[posmod(start + (j if not side else -j), n)]
				if p.y < 2:
					continue
				var r := g.jitter(1.08,2.22)
				g.mass(p, r, r * g.jitter(0.15,0.38), CHALK.darkened(0.09 if j % 3 else 0.2), false, dir, 0.34)
				if j == 3 and i % 3 == 0:
					_trail(g, p, dir, g.jitter(1.2,3.8), false)
				if j == 2 and (i+side) % 5 == 0:
					g.mass(p + U * 0.41, r * 0.82, r * 0.34, FERN, true, dir)
					if not low:
						fine.tuft(p + U * 0.68 + dir * 0.31, 0.8, Batch.ROSE)
			# Only the feet of the arch reach below sea level.
			if ring[n*3/4].y < 0 and i % 2:
				var p := ring[posmod(start + (-2 if not side else 2), n)]
				p.y = -0.21
				g.mass(p, g.jitter(1.0,2.4), g.jitter(0.5,1.7), FLINT, false, dir)


func _ground(w, point: Vector3) -> Vector3:
	return Vector3(point.x, w.height_at(point.x,point.z), point.z)


## Find one exposed point on a scarp. Each sample is tied to the gameplay
## heightfield, including where the rim bends back on itself.
func _edge(w, inside: Vector3, outside: Vector3, height: float) -> Vector3:
	if w.height_at(inside.x,inside.z) < height or w.height_at(outside.x,outside.z) >= height:
		return Vector3.INF
	for k in 10:
		var mid := inside.lerp(outside, 0.5)
		if w.height_at(mid.x,mid.z) >= height:
			inside = mid
		else:
			outside = mid
	return _ground(w, inside)


func _coast(w, path: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31827
	for k in range(1, path.size()):
		var pt: Array = path[k]
		var sea := Vector3(pt[0],0,pt[1])
		if absf(sea.x + 1046.0) < 5.0 or absf(sea.x + 852.0) < 7.0:
			continue
		var land := sea - Vector3.BACK * 31.0
		sea.z += 9.0
		var crest := _edge(w,land,sea,35.0)
		if not crest.is_finite():
			continue
		var out: Vector3 = w.ground_normal(crest.x, crest.z)
		out = Vector3(out.x,0,out.z).normalized()
		if out.z < 0.23:
			continue
		var g := _batch("chalk",crest)
		var s := rng.randf_range(1.4,4.2)
		var cap := _ground(w, crest - out * 3.2)
		if cap.y > 36.0:
			g.mass(cap, s, s * 0.36, SEAGRASS.darkened(rng.randf()*0.22), true, out)
			if k % 5 == 0:
				g.pine(cap, out, s * 1.6, FERN, low)
		for j in (2 if low else 5):
			var p := _edge(w, land, sea, 7.2 + j * 7.4 + sin(k * 0.34) * 2.0)
			if p.is_finite() and sin(k * 0.84 + j * 4.0) > -0.36:
				var normal: Vector3 = w.ground_normal(p.x,p.z)
				if normal.y < 0.37:
					var face := (normal * Vector3(1,0,1)).normalized()
					g.mass(p, s * 1.08, s * 0.31, CHALK, false, face, 0.27)
		var foot := _edge(w, land, sea, 0.2)
		if foot.is_finite():
			for j in (2 if low else 6):
				var r := g.jitter(0.49,1.34) * s
				var p := foot + out * g.jitter(0.0,6.1) + U.cross(out) * g.jitter(-4.2,4.2)
				p.y = clampf(w.height_at(p.x,p.z), -0.45, 0.4)
				g.mass(p, r, 0.43 * r, FLINT if j % 3 else CHALK, false, out, 0.93, 8)


## A wet, broken red escarpment beneath an unbroken green summit. The
## overhanging gardens are densest where the lip drains into the fall.
func _table(w) -> void:
	var center := Vector3(1296,0,-575)
	var rng := RandomNumberGenerator.new()
	rng.seed = 94451
	var n := 72 if low else 132
	for k in n:
		var d := Vector3(sin(k * TAU / n),0,cos(k * TAU / n))
		var a := center + d * 59.0
		var b := center + d * 184.0
		var p := _edge(w,a,b,108.0)
		if not p.is_finite() or (p.x > 1400 and absf(p.z + 554) < 17.0):
			continue
		var g := _batch("mesa", p)
		var rim := _ground(w, p - d * 3.1)
		var r := rng.randf_range(2.33,5.86)
		var col := FERN.lerp(SEAGRASS, rng.randf())
		g.mass(rim, r, 0.49 * r, col, true, d)
		if k % 5 == 1 and not (p.x > 1397 and p.z > -560):
			g.pine(rim, d, r * 1.59, Batch.AMBER if k % 4 == 0 else Batch.PINE, low)
		if k % 3:
			_trail(g, rim + d * 1.5, d, r * g.jitter(1.6,3.3), false)
		for j in (1 if low else 3):
			var q := _edge(w,a,b, 90.0 - j * 26 + 8.0 * sin(k * 0.4 + j))
			if not q.is_finite() or w.ground_normal(q.x,q.z).y > 0.26:
				continue
			var scale := r * g.jitter(0.45,0.78)
			g.mass(q, scale, scale * g.jitter(1.44,2.95), SHALE, false, d, 0.38)
			if (k + j) % 4 == 0:
				g.mass(q, scale * 1.41, scale * 0.57, FERN.darkened(0.19), true, d)
				if not low:
					_trail(g,q,d, r * 1.9,false)
	for k in (22 if low else 58):
		var x := rng.randf_range(1375.0,1448.0)
		var sign_x := -1.0 if k % 2 else 1.0
		var z := -561.6 + (x-1374.6) * 0.098 + (rng.randf_range(2.9,6.1) + 10.1 * smoothstep(1439.0,1449.0,x)) * sign_x
		var p := _ground(w,Vector3(x,0,z))
		if p.y < 111.0:
			continue
		var g := _batch("mesa",p,true)
		g.mass(p, g.jitter(0.41,1.41), g.jitter(0.24,0.88), FERN if k % 2 else Color("865549"), k % 2 == 1)
		if not low:
			g.tuft(_ground(w,p + Vector3.RIGHT),g.jitter(0.41,0.85), Batch.AMBER if k % 3 == 0 else Batch.ROSE)


## Snow lies on projecting shelves above the tree line. Dark cembra
## clumps give way to ochre larches and little blue flowers by the tarn.
func _frost(w, snow: Dictionary, lake: Dictionary) -> void:
	var center := Vector3(snow.x,0,snow.z)
	var pool := Vector3(lake.x,lake.level,lake.z)
	var rng := RandomNumberGenerator.new()
	rng.seed = 70293
	for j in (740 if low else 1830):
		var p := _ground(w, center + Vector3(rng.randf_range(-189,179),0,rng.randf_range(-114,157)))
		if p.y < 103.0 or (absf(p.x-81) < 11.0 and p.z > -732.0):
			continue
		var up: Vector3 = w.ground_normal(p.x,p.z)
		var d := Vector3(up.x,0,up.z).normalized()
		var s := rng.randf_range(1.33,4.52)
		if p.y > float(snow.line) - 13.0 and up.y > 0.19 and up.y < 0.73:
			var g := _batch("alpine",p)
			g.mass(p, s, s * 0.65, Color("7a889e"), false, d, 0.45)
			g.mass(p + U * s * 0.5, s * 1.04, s * 0.26, Color("dbf2ff"), false, d, 0.49)
		elif p.y < 155.0 and up.y > 0.53 and d.z > -0.5 and j % 3:
			var g := _batch("alpine",p)
			g.pine(p,d, s * 1.9, Batch.AMBER if sin(p.x*0.05 + p.z*0.08) > 0.15 else Batch.PINE,low)
	var g := _batch("alpine",pool)
	var fine := _batch("alpine",pool,true)
	for j in (32 if low else 75):
		var out := g.radial(j * 2.4)
		var p := _edge(w,pool + out * 30.0,pool, pool.y + 0.09)
		if not p.is_finite() or absf(out.x) < 0.16 or (out.z > 0.52 and out.x > 0.0):
			continue
		var r := g.jitter(0.33,1.72)
		g.mass(p, r, r*0.59, Color("7c8991") if j % 3 else SHALE, false, out)
		if j % 4 == 0:
			g.mass(_ground(w,p + out), 1.61, 0.8, Batch.AMBER if j % 8 else FERN, true, out)
		if low:
			continue
		for k in 3:
			var at := _ground(w,p + out * fine.jitter(0.67,4.2) + U.cross(out) * fine.jitter(-1.6,1.6))
			if at.y > pool.y:
				fine.tuft(at, fine.jitter(0.2,0.66), AZURE if j % 2 else LILAC)


## The old trunk still carries the canopy and its collider. A second tier
## of low flowering branches, forked roots and wind-bent racemes reaches
## out over the meadow. Keep the near-ground space clear around the bole.
func _waytree(w, data: Dictionary) -> void:
	var p := _ground(w, Vector3(data.x,0,data.z))
	var g := _batch("blossom",p)
	var fine := _batch("blossom",p,true)
	var sc := float(data.scale)
	for j in 15:
		var out := g.radial(j * 2.4)
		var x := U.cross(out)
		var reach := sc * g.jitter(3.12,5.25)
		var foot := p + U * sc * (2.43 + j * 0.105)
		var crook := foot + out * reach * 0.49 + U * sc * g.jitter(1.42,2.52)
		var tip := crook + out * reach * 0.5 + (U * g.jitter(-0.15,0.63) + x * 0.42) * sc
		g.limb(foot, crook, tip, 0.158 * sc, 0.045 * sc, 8)
		for k in (3 if low else 6):
			var q := crook.lerp(tip,g.jitter(0.23,1.0))
			var d := (out * 0.53 + x * (1 if k % 2 else -1)).normalized()
			var b := q + (d * g.jitter(0.61,1.29) + U * g.jitter(0.03,0.74)) * sc
			g.limb(q,q.lerp(b,0.47) + U * 0.31*sc,b,0.049*sc,0.016*sc)
			var r := sc * g.jitter(0.41,0.93)
			var col := Batch.ROSE.lerp(Batch.BLUSH,g.jitter(0.09,0.92))
			g.mass(b, r, r * 0.52, col, true, d, 0.88, 9)
			for i in (1 if low else 3):
				var ray := g.radial(g.jitter(0,TAU))
				var edge := b + ray * r * 0.73
				g.mass(edge, r * 0.58, r * 0.37, col.lightened(0.12),true,ray)
				_trail(g, edge, ray, g.jitter(0.41,1.66) * sc, true)
				if not low:
					for h in 5:
						var v := fine.radial(h * 2.4)
						fine.leaf(edge + v * r * 0.51, (v - U * 1.6) * 0.23, 0.124, Batch.MILK, v)
		var toe := _ground(w,p + out * g.jitter(1.21,2.4) * sc + x * g.jitter(-1,1))
		var mid := _ground(w,p.lerp(toe,0.39)) + U * g.jitter(0.07,0.46)
		g.limb(p + U * sc * 0.39,mid,toe - U * 0.14,0.78,0.061,7)
		if not low:
			g.limb(mid,_ground(w,mid + x),_ground(w,mid + x * 2.7 + out) - U * 0.1,0.19,0.04)
		for k in (4 if low else 21):
			var bud := _ground(w,toe + x * fine.jitter(-1.6,1.6) + out * fine.jitter(-1,3.8))
			if k % 4 == 0:
				fine.tuft(bud, fine.jitter(0.22,0.59), Batch.BLUSH if j % 2 else LILAC)
			else:
				fine.mass(bud,fine.jitter(0.076,0.29), 0.052,Batch.BLUSH,true,x,0.51,5)


func ground(w, data: Dictionary) -> void:
	for path: Dictionary in data.get("surf", []):
		if path.id == "cliff_surf":
			_coast(w,path.pts)
	for tr: Dictionary in data.get("trees", []):
		if tr.id == "waytree":
			_waytree(w,tr)
	for sn: Dictionary in data.get("snow", []):
		for lake: Dictionary in data.get("pools", []):
			if lake.id == "frost_tarn":
				_frost(w,sn,lake)
	for s: Dictionary in data.get("streams", []):
		if s.id == "tepui_brook":
			_table(w)
