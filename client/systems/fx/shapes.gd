extends RefCounted
## fx shapes: soft additive fresnel meshes (web src/fx/shapes.js) — shock domes, fireballs, the moon bubble shell,
## tornado funnels, light pillars, flat rings and discs. One shared material (fx_shape.gdshader); colour, alpha and
## look per instance. Each shape grows (from grow0 .35 to grow) and fades over its life (life 0 = it stays until
## removed). o.up turns the shape's axis (a ring facing the line of a cast: web kit.shock); a ring's band is o.width of
## its radius wide (.32).

const FX_LAYER := 1 << 19      # render layer 20: every fx mesh (decals skip it)

const SHADER := preload("res://systems/fx/fx_shape.gdshader")
const KINDS := {"sphere": 0, "dome": 1, "cone": 2, "column": 3, "ring": 4, "disc": 5, "fireball": 0, "vapour": 7}
const FRESNEL := {"sphere": 2.2, "dome": 2.6, "cone": 1.4, "column": 1.6, "ring": 1.0, "disc": 1.0, "fireball": -1.6}
const SPIN := {"sphere": 1.5, "dome": 1.2, "cone": 6.0, "column": 3.0, "ring": 2.0, "disc": 1.0, "fireball": 3.0}
const CAP := 48
# Strip count, sweep (rad), half-width. The full mesh pool remains capped.
const MOTIFS := {"tide": [4, 2.66, 0.158], "petals": [9, 0, 0.143], "crescent": [3, 1.84, 0.162],
	"gale": [5, 2.42, 0.084], "arcs": [4, 1.29, 0.065], "shards": [6, 0, 0.096],
	"facet": [4, 0, 0.17], "licks": [7, 0.81, 0.103]}


class Shape:
	extends RefCounted
	var _pool_ref: WeakRef
	var node: MeshInstance3D
	var kind := "sphere"
	var birth := 0.0
	var life := 0.0
	var grow := 1.0
	var grow0 := 0.35
	var spin := 0.0
	var out_at := INF
	var out_dur := 0.3
	var removed := false
	var _k := 1.0             # current life envelope
	var pos: Vector3:
		set(v):
			pos = v
			if node:
				node.global_position = v
	var radius: float = 1.0:
		set(v):
			radius = v
			_scale()
	var height: float = 1.0:
		set(v):
			height = v
			_scale()
	var alpha: float = 1.0:
		set(v):
			alpha = v
			_look()
	var color: Color = Color.WHITE:
		set(v):
			color = v
			_look()

	func remove(fade := 0.3) -> void:
		if removed:
			return
		var pool = _pool_ref.get_ref() if _pool_ref else null
		if pool == null:
			return
		if fade <= 0.0:
			pool._free(self)
		else:
			out_at = pool.now
			out_dur = fade

	func _scale(g := 1.0) -> void:
		if node == null:
			return
		var r := maxf(radius * g, 0.001)
		var h := r
		if kind == "cone" or kind == "column" or kind == "vapour":
			h = maxf(height, 0.001)
		node.scale = Vector3(r, h, r)

	func _look(k := -1.0) -> void:
		if node == null:
			return
		if k >= 0.0:
			_k = k
		var c := color.srgb_to_linear()
		MvDrawParam.put(node, "color", Vector4(c.r * 1.6, c.g * 1.6, c.b * 1.6, alpha * _k))


var root: Node3D
var now := 0.0
var _mat: ShaderMaterial
var _meshes := {}
var _pool := {}               # kind -> Array[MeshInstance3D]
var _live: Array = []
var _self_ref: WeakRef  # shared by all handles, including active shapes at shutdown


func setup(parent: Node3D) -> void:
	root = parent
	_self_ref = weakref(self)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER


## One cached strip mesh for each element. All the blades of a release use
## a single draw. Local Y follows the wand, UV.x runs root to tip, UV.y
## separates the hot rim from the wash. Geometry survives side-on views.
static func _motif(kind: String) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	var count := int(MOTIFS[kind][0])
	var arc := float(MOTIFS[kind][1])
	var band := float(MOTIFS[kind][2])
	var steps := 16
	for j in count:
		var phase := TAU * j / count
		var seed := sin(j * 7.9 + 1.7)
		for i in range(steps + 1):
			var t := float(i) / steps
			var w := sin(t * PI)
			var theta := phase + arc * t
			var radial := lerpf(0.37, 1.06, t)
			var height := 0.06 + t * 0.5
			var width := band * (0.012 + w)
			var sweep := true
			match kind:
				"crescent":
					radial = 0.81 + w * 0.31
					height = 0.15 + 0.35 * sin(theta)
					width *= w
				"petals":
					theta = phase + w * 0.13
					height = 0.04 + 0.43 * w + seed * 0.13 * t
					sweep = false
				"tide", "gale":
					radial = 0.54 + 0.5 * t + 0.08 * sin(theta * 2.0)
					height = 0.24 * seed + 0.76 * t
				"facet", "shards":
					theta = phase
					height = 0.48 * t + 0.25 * seed
					width = band * (0.02 + 1.0 - absf(2.0 * t - 1.0))
					sweep = false
				"arcs":
					radial = 0.79 + 0.15 * sin(float(i) * 2.27 + phase)
					height = 0.39 * t + 0.12 * seed
				"licks":
					height = 0.28 * seed + 0.95 * t
					theta += 0.2 * sin(t * 7.0)
					sweep = false
			var u := Vector3(cos(theta), 0.0, sin(theta))
			var v := Vector3(-u.z, 0.0, u.x)
			var side := (u * 0.83 - Vector3.UP * 0.56) if sweep else v
			var p := u * radial + Vector3.UP * height
			var first := verts.size()
			for k in 3:
				verts.append(p + side * (k - 1) * width + Vector3.UP * (0.045 * w if k == 1 else 0.0))
				uv.append(Vector2(t, 0.5 * k))
			if i > 0:
				for k in 2:
					var b := first + k
					idx.append_array(PackedInt32Array([b - 3, b, b + 1, b - 3, b + 1, b - 2]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_INDEX] = idx
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _mesh(kind: String) -> Mesh:
	if _meshes.has(kind):
		return _meshes[kind]
	if MOTIFS.has(kind):
		_meshes[kind] = _motif(kind)
		return _meshes[kind]
	var m: Mesh
	match kind:
		"dome", "vapour":
			var s := SphereMesh.new()
			s.radius = 1.0
			s.height = 1.0
			s.is_hemisphere = true
			s.radial_segments = 40
			s.rings = 12
			m = s
		"cone":
			var c := CylinderMesh.new()   # a funnel: narrow foot, wide top, base at y 0
			c.top_radius = 1.0
			c.bottom_radius = 0.25
			c.height = 1.0
			c.cap_top = false
			c.cap_bottom = false
			c.radial_segments = 32
			c.rings = 6
			m = c
		"column":
			var c := CylinderMesh.new()
			c.top_radius = 1.0
			c.bottom_radius = 1.0
			c.height = 1.0
			c.cap_top = false
			c.cap_bottom = false
			c.radial_segments = 32
			c.rings = 4
			m = c
		"ring", "disc":
			var q := QuadMesh.new()
			q.size = Vector2(2.0, 2.0)
			q.orientation = PlaneMesh.FACE_Y
			m = q
		_:
			var s := SphereMesh.new()
			s.radius = 1.0
			s.height = 2.0
			s.radial_segments = 40
			s.rings = 20
			m = s
	if kind == "cone" or kind == "column":   # foot at y 0 (pos = the base of the funnel / pillar)
		var arr: Array = m.get_mesh_arrays()
		var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in v.size():
			v[i].y += 0.5
		arr[Mesh.ARRAY_VERTEX] = v
		var am := ArrayMesh.new()
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m = am
	_meshes[kind] = m
	return m


func add(o: Dictionary, col: Color) -> Shape:
	var h := Shape.new()
	h._pool_ref = _self_ref
	var kind := str(o.get("kind", "sphere"))
	if not KINDS.has(kind) and not MOTIFS.has(kind):
		kind = "sphere"
	h.kind = kind
	if _live.size() >= CAP:
		h.removed = true
		return h
	var pool: Array = _pool.get(kind, [])
	var mi: MeshInstance3D
	if pool.size() > 0:
		mi = pool.pop_back()
	else:
		mi = MeshInstance3D.new()
		mi.layers = FX_LAYER
		mi.mesh = _mesh(kind)
		mi.material_override = _mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
	mi.visible = true
	mi.basis = Basis()
	var up = o.get("up")
	if up is Vector3 and (up as Vector3).length_squared() > 1e-8:
		var y: Vector3 = (up as Vector3).normalized()
		if y.dot(Vector3.UP) < 0.9999:
			mi.basis = Basis(Quaternion(Vector3.UP, y)) if y.dot(Vector3.UP) > -0.9999 else Basis(Vector3.RIGHT, PI)
	MvDrawParam.put(mi, "age", 0.0)
	h.node = mi
	h.birth = now
	h.life = maxf(0.0, float(o.get("life", 0.0)))
	h.grow = float(o.get("grow", 1.0))
	h.grow0 = float(o.get("grow0", 0.35))
	h.spin = float(o.get("spin", 0.0))
	var fr: float = float(o.get("width", 0.32)) if kind == "ring" else FRESNEL.get(kind, 1.0)
	MvDrawParam.put(mi, "prm", Vector4(fr, KINDS.get(kind, 6), SPIN.get(kind, 1.0) * (1.0 + absf(h.spin)), randf()))
	h.pos = o.get("pos", Vector3.ZERO)
	h.height = float(o.get("height", 1.0))
	h.radius = float(o.get("radius", 1.0))
	h.alpha = float(o.get("alpha", 1.0))
	h.color = col
	_live.append(h)
	_animate(h, 0.0)
	return h


func _free(h: Shape) -> void:
	if h.removed:
		return
	h.removed = true
	if h.node:
		h.node.visible = false
		if not _pool.has(h.kind):
			_pool[h.kind] = []
		_pool[h.kind].append(h.node)
		h.node = null


## life envelope: grows from .35 (fast, eased) to `grow`, fades in at once and out over the second half
func _animate(h: Shape, dt: float) -> bool:
	var k := 1.0
	var g := 1.0
	if h.life > 0.0:
		var t := (now - h.birth) / h.life
		if t >= 1.0:
			_free(h)
			return false
		if h.node:
			MvDrawParam.put(h.node, "age", t)
		g = lerpf(h.grow0, h.grow, 1.0 - pow(1.0 - t, 3.0))
		k = smoothstep(0.0, 0.06, t) * (1.0 - smoothstep(0.35, 1.0, t))
	if now >= h.out_at:
		var ok := 1.0 - (now - h.out_at) / maxf(h.out_dur, 1e-3)
		if ok <= 0.0:
			_free(h)
			return false
		k *= ok
	if h.spin != 0.0 and h.node:
		h.node.rotate_object_local(Vector3.UP, h.spin * dt)
	h._scale(g)
	h._look(k)
	return true


func update(t: float, dt: float) -> void:
	now = t
	_mat.set_shader_parameter("now", now)
	var i := _live.size() - 1
	while i >= 0:
		var h: Shape = _live[i]
		if h.removed or not _animate(h, dt):
			_live[i] = _live[_live.size() - 1]
			_live.pop_back()
		i -= 1


func counts() -> int:
	return _live.size()


func clear() -> void:
	for h in _live:
		_free(h)
	_live.clear()
