extends RefCounted
## Rest-space ornaments for the existing creature kit. One shared faceted
## mesh per species, one bone attachment per pooled body, no pose polling.
const KIT := {"sculpt_froststag": "froststag", "mon_golem_big": "golem", "ani_wolf": "wolf",
	"sculpt_embersnake": "embersnake", "mon_bat": "moth"}
const BONES := {"froststag": "Head", "golem": "Body", "wolf": "Neck1", "embersnake": "Head", "moth": "Head"}
static var _cache := {}
var st := SurfaceTool.new()


static func clear() -> void:
	_cache.clear()


static func fit(body: Node3D, asset: String, parts: Dictionary) -> void:
	# Site guardians reuse the same rigs under different enemy ids.
	var kind: String = KIT.get(asset, "")
	if not BONES.has(kind):
		return
	var rigs := body.find_children("*", "Skeleton3D", true, false)
	if rigs.is_empty():
		return
	var sk: Skeleton3D = rigs[0]
	var bone := sk.find_bone(BONES[kind])
	if bone < 0:
		return
	var pose := sk.get_bone_global_rest(bone)
	var node: Node3D = sk
	while node and node != body:
		pose = node.transform * pose
		node = node.get_parent_node_3d()
	var socket := BoneAttachment3D.new()
	socket.name = "regalia"
	sk.add_child(socket)
	socket.bone_idx = bone
	if not _cache.has(kind):
		_cache[kind] = new()._make(kind)
	var jewel := MeshInstance3D.new()
	jewel.mesh = _cache[kind]
	jewel.transform = pose.affine_inverse()
	jewel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	socket.add_child(jewel)
	parts["crest"] = jewel
	if kind == "golem":
		parts["shards"] = jewel


static func animate(e: Foe) -> void:
	var mi: MeshInstance3D = e.parts.get("crest")
	if mi == null:
		return
	mi.visible = not e.parts.has("shards") or e.armor > 0.0
	var power := e.tell
	if float(e.data.get("charge", 0.0)) > 0.0 or float(e.data.get("bite", 0.0)) > 0.0:
		power = 1.0
	if e.ward != null and e.ward.hp <= 0.0:
		power = -0.86
	if not is_equal_approx(power, float(e.data.get("_crest_power", -2.0))):
		e.data["_crest_power"] = power
		MvDrawParam.put(mi, "power", power)


func _tri(a: Vector3, b: Vector3, c: Vector3, color: Color, glow: float) -> void:
	var n := (b - a).cross(c - a).normalized()
	st.set_normal(n)
	st.set_color(color.srgb_to_linear())
	st.set_uv(Vector2(glow, 0))
	st.add_vertex(a)
	st.add_vertex(b)
	st.add_vertex(c)


## A cut rod with a dark foot, contrasting bevels and a brighter tip.
func _branch(a: Vector3, b: Vector3, ra: float, rb: float, color: Color, glow := 0.0) -> void:
	var axis := (b - a).normalized()
	var x := axis.cross(Vector3.BACK if absf(axis.z) < 0.85 else Vector3.UP).normalized()
	var y := axis.cross(x)
	for i in 6:
		var t := float(i) * TAU / 6.0
		var u := t + TAU / 6.0
		var p := x * cos(t) + y * sin(t)
		var q := x * cos(u) + y * sin(u)
		var ink := color.darkened(0.28 if i % 3 == 2 else 0.0)
		_tri(a + p * ra, a + q * ra, b + q * rb, ink, glow)
		if rb > 0:
			_tri(a + p * ra, b + q * rb, b + p * rb, ink, glow + 0.1)
			_tri(b, b + p * rb, b + q * rb, ink, glow)


func _gem(p: Vector3, r: float, c: Color) -> void:
	_branch(p, p + Vector3.UP * r * 1.8, r, 0, c, 0.75)
	_branch(p, p - Vector3.UP * r * 1.55, r, 0, c, 0.52)


func _antler(s: float) -> void:
	var foot := Vector3(s * 0.086, 1.74, 0.645)
	var fork := Vector3(s * 0.233, 1.97, 0.545)
	var elbow := Vector3(s * 0.398, 2.086, 0.325)
	var azure := Color("#267fa8")
	var sky := Color("#64dfff")
	_branch(foot, fork, 0.061, 0.043, azure, 0.13)
	_branch(fork, elbow, 0.049, 0.032, sky, 0.23)
	_branch(elbow, Vector3(0.46 * s, 2.31, 0.21), 0.039, 0.0, Color("#b9faff"), 0.59)
	_branch(fork, Vector3(0.19 * s, 2.26, 0.49), 0.036, 0.0, sky, 0.41)
	_branch(foot.lerp(fork, 0.52), Vector3(0.27 * s, 2.03, 0.79), 0.027, 0.0, sky, 0.27)
	_branch(elbow, Vector3(0.65 * s, 2.19, 0.29), 0.029, 0.0, sky, 0.41)
	_branch(fork.lerp(elbow, 0.43), Vector3(0.34 * s, 2.37, 0.43), 0.027, 0.0, sky, 0.33)
	_branch(foot, foot.lerp(fork, 0.28), 0.075, 0.065, Color("#ebbf73"), 0.10)
	_gem(elbow + Vector3.DOWN * 0.1, 0.04, Color("#4dc8ff"))
	_branch(elbow, elbow + Vector3.DOWN * 0.06, 0.008, 0.008, Color("#e7bc76"))


func _armor(s: float) -> void:
	var center := Vector3(0, 2.12, 0.81)
	var point := center + Vector3(s * 0.69, 0.30, -0.17)
	var brass := Color("#e09a47")
	var dark := Color("#423c53")
	_branch(center, point, 0.125, 0.098, dark)
	_branch(center + Vector3.BACK * 0.11, point + Vector3.BACK * 0.09, 0.04, 0.027, brass, 0.23)
	for i in 3:
		var p := point + Vector3(s * (0.06 + i * 0.22), 0.40 + i * 0.01, -0.62 - i * 0.11)
		var tip := p + Vector3(s * (0.29 + 0.15 * i), 1.11 - 0.19 * i, -0.24)
		_branch(p, tip, 0.29 - i * 0.035, 0.0, dark)
		_branch(p.lerp(tip, 0.19), p.lerp(tip, 0.30), 0.25 - 0.03 * i, 0.22 - 0.03 * i, brass, 0.12)
		_branch(p.lerp(tip, 0.28), tip + Vector3.UP * 0.08, 0.18 - i * 0.02, 0, Color("#f69035"), 0.48)
	_gem(point, 0.125, Color("#ffbc4c"))


func _mane(s: float) -> void:
	for i in 5:
		var a := Vector3(s * (0.084 + 0.012 * sin(i)), 0.42 + i * 0.041, 0.39)
		var b := a + Vector3(s * 0.088, 0.01 + i * 0.021, -0.213 + 0.021 * i)
		_branch(a, b, 0.049, 0.0, Color("#423b50"))
		_branch(a.lerp(b, 0.44) + Vector3(s * 0.02, 0, 0), b + Vector3(s * 0.012, 0, -0.015),
			0.021, 0.0, Color("#ef7543"), 0.27)
	_branch(Vector3(s * 0.065, 0.61, 0.36), Vector3(s * 0.078, 0.738, 0.18), 0.05, 0.0, Color("#603e48"))


func _make(kind: String) -> ArrayMesh:
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in [-1.0, 1.0]:
		match kind:
			"froststag":
				_antler(s)
			"golem":
				_armor(s)
			"wolf":
				_mane(s)
			"embersnake":
				for i in 5:
					var p: Vector3 = Vector3(-0.04 + 0.28 * s, 1.88 + i * 0.128, 0.13)
					var q := p + Vector3(s * (0.38 + 0.06 * i), 0.012 + 0.079 * i, -0.18)
					_branch(p, q, 0.15, 0, Color("#752637"))
					_branch(p.lerp(q, 0.45), q + Vector3.UP * 0.05, 0.078, 0, Color("#ff7932"), 0.59)
			"moth":
				_branch(Vector3(-0.02 + s * 0.08,0.84,0.25), Vector3(s * 0.19,1.13,0.1), 0.061, 0.0, Color("#af77e1"), 0.42)
				_gem(Vector3(s * 0.16,0.80,0.29), 0.036, Color("#ffe6a7"))
	match kind:
		"golem": _gem(Vector3(0,2.12,0.99), 0.21, Color("#ffae3d"))
		"froststag": _gem(Vector3(0,1.78,0.811), 0.047, Color("#5bcfff"))
	var mesh := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://systems/combat/regalia.gdshader")
	mesh.surface_set_material(0, mat)
	return mesh
