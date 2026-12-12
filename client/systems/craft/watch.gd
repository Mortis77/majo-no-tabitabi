extends MeshInstance3D
## An open pocket watch behind the restored object. The dial, both hands,
## hoops, comets and returning stars share a surface and a simulation clock.
const FACE := 0.0
const MINUTE := 1.0
const HOUR := 2.0
const HOOP := 3.0
const TAIL := 4.0
const STAR := 5.0
var _ink := ShaderMaterial.new()
var _v := PackedVector3Array()
var _uv := PackedVector2Array()
var _tag := PackedVector2Array()
var _ids := PackedInt32Array()


func _init() -> void:
	name = "rewind_watch"
	visible = false
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ink.shader = preload("res://systems/craft/watch.gdshader")
	material_override = _ink
	custom_aabb = AABB(Vector3(-2, -1, -2), Vector3(4, 4, 4))


func begin(at: Vector3, radius: float, height: float, viewer: Vector3) -> void:
	if mesh == null:
		_make(float(G.quality.get("particles", 1.0)) >= 0.7)
	var facing := viewer - at
	facing.y = 0.0
	if facing.length_squared() < 0.001:
		facing = Vector3.BACK
	facing = facing.normalized()
	var size := clampf(0.40 * radius + 0.085 * height + 0.56, 1.12, 2.55)
	var back := minf(size * 0.64, radius)
	global_transform = Transform3D(Basis(Vector3.UP, atan2(facing.x, facing.z)).scaled(Vector3.ONE * size),
		at - facing * back * 0.72 + Vector3.UP * minf(height * 0.15, 0.48))
	show_at(0.0)


func show_at(k: float) -> void:
	visible = k >= 0.0 and k < 1.30
	if visible:
		_ink.set_shader_parameter("phase", k)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, layer: float, seed_value: float, u: float = 0.0, v: float = 1.0) -> void:
	var i := _v.size()
	_v.append_array(PackedVector3Array([a, b, c, d]))
	_uv.append_array(PackedVector2Array([Vector2(u, 0), Vector2(u, 1), Vector2(v, 1), Vector2(v, 0)]))
	for j in 4:
		_tag.append(Vector2(layer, seed_value))
	_ids.append_array(PackedInt32Array([i, i+1, i+2, i, i+2, i+3]))


func _dir(a: float) -> Vector3:
	return Vector3(cos(a), sin(a), 0)


func _arc(layer: float, seed_value: float, r: float, w: float, start: float, span: float, n: int) -> void:
	for i in n:
		var u := float(i) / n
		var v := float(i + 1) / n
		var a := _dir(start + span * u)
		var b := _dir(start + span * v)
		_quad(a * (r - w), a * (r + w), b * (r + w), b * (r - w), layer, seed_value, u, v)


func _kite(layer: float, ink: float, a: float, r: float, length: float, w: float) -> void:
	var dir := _dir(a)
	var side := Vector3(-dir.y, dir.x, 0) * w
	var p := dir * r
	_quad(p - dir * length, p + side, p + dir * length, p - side, layer, ink)


func _make(fine: bool) -> void:
	var n := 144 if fine else 84
	_arc(FACE, 0.0, 0.95, 0.013, 0, TAU, n)
	_arc(FACE, 0.0, 0.79, 0.007, 0, TAU, n)
	_arc(FACE, 1.0, 0.085, 0.017, 0, TAU, 24)
	for i in 60:
		var a := TAU * i / 60.0
		if i % 5 == 0:
			_kite(FACE, 1.0, a, 0.87, 0.146 if i % 15 == 0 else 0.098, 0.041)
			_kite(FACE, 0.0, a, 1.055, 0.04, 0.022)
			_arc(FACE, 1.0, 1.0, 0.006, a + 0.065, PI / 6.0 - 0.13, 9)
			if fine:
				_arc(FACE, 0.0, 0.695, 0.005, a + 0.16, PI / 6.0 - 0.32, 6)
		else:
			_kite(FACE, 0.0, a, 0.88, 0.046, 0.012)
	for hand in [MINUTE, HOUR]:
		var tip := 0.81 if hand == MINUTE else 0.53
		_kite(hand, 1.0, 0, tip * 0.45, tip * 0.55, 0.027 if hand == MINUTE else 0.042)
		_kite(hand, 1.0, 0, tip * 0.83, 0.108, 0.055)
		_kite(hand, 0.0, PI, 0.13, 0.12, 0.032)
		_arc(hand, 1.0, tip, 0.015, -1.5, 1.48, 35)
	for j in (2 if fine else 1):
		_arc(HOOP, j, 1.16, 0.011, 0, TAU, n)
		for i in 8:
			_kite(HOOP, j, TAU * i / 8, 1.16, 0.052, 0.032)
	for i in (9 if fine else 5):
		_arc(TAIL, i * 0.618, 1.0, 0.017, 0, 1.75, 30)
	for i in (66 if fine else 28):
		_kite(STAR, i * 0.618, 0.0, 0.0, 0.039, 0.008)
		_kite(STAR, i * 0.618, PI / 2.0, 0.0, 0.063, 0.009)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = _v
	arr[Mesh.ARRAY_TEX_UV] = _uv
	arr[Mesh.ARRAY_TEX_UV2] = _tag
	arr[Mesh.ARRAY_INDEX] = _ids
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mesh = surface
	_v.clear()
	_uv.clear()
	_tag.clear()
	_ids.clear()
