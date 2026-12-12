extends RefCounted
## A sparse spring field in world space, sampled by all close vegetation.
## 64 x 64 cells at 16 cm, wrapping in XZ. Only live springs are integrated.
## RGB stores horizontal displacement and compression, A the weighted ground
## height. No scene queries or material rebinding as the camera moves.
const N := 64
const CELL := 0.16
const STEP := 1.0 / 60.0
const RADIUS := 4.65
var _image: Image
var _texture: ImageTexture
var _materials: Array[ShaderMaterial] = []
var _pos := PackedVector3Array()
var _velocity := PackedVector3Array()
var _origin := PackedVector3Array()
var _live := PackedInt32Array()
var _active := PackedByteArray()
var _count := 0
var _acc := 0.0
var _idle := 0.0
var _last := Vector3.INF
var _ground := false
var _stride := 0.0
var _fall := 0.0
var _box := Vector3.ZERO


func setup(grass: Node3D, herbs: ShaderMaterial) -> void:
	if not grass:
		return
	_image = Image.create_empty(N, N, false, Image.FORMAT_RGBAH)
	_image.fill(Color(0, 0, 0, 0))
	_texture = ImageTexture.create_from_image(_image)
	_pos.resize(N * N)
	_velocity.resize(N * N)
	_origin.resize(N * N)
	_live.resize(N * N)
	_active.resize(N * N)
	bind(herbs)
	for c in grass.get_children():
		if c is MultiMeshInstance3D:
			var m: ShaderMaterial = c.material_override
			var ring: Vector4 = m.get_shader_parameter("flower_ring" if m.get_shader_parameter("flowers") else "ring")
			if ring.x - ring.z < 18.0:
				bind(m)


func bind(m: ShaderMaterial) -> void:
	if m and _texture and not _materials.has(m):
		m.set_shader_parameter("meadow_field", _texture)
		m.set_shader_parameter("meadow_box", _box)
		_materials.append(m)


func _reset() -> void:
	for j in _count:
		_active[_live[j]] = 0
	_count = 0
	_image.fill(Color(0, 0, 0, 0))
	_stride = 0.0
	_fall = 0.0
	_ground = false


func _step(foot: Vector3) -> void:
	var j := 0
	while j < _count:
		var i := _live[j]
		# Underdamped spring. A 60 Hz semi-implicit step is shared by all
		# frame rates. The first return carries a small reverse flick.
		var v := _velocity[i] + (-84.0 * _pos[i] - 11.0 * _velocity[i]) * STEP
		var p := _pos[i] + v * STEP
		var delta := _origin[i] - foot
		if (p.length_squared() < 0.000035 and v.length_squared() < 0.0015) or delta.length_squared() > RADIUS * RADIUS:
			_active[i] = 0
			_image.set_pixel(i % N, i / N, Color(0, 0, 0, 0))
			_count -= 1
			_live[j] = _live[_count]
			continue
		_velocity[i] = v
		_pos[i] = p
		j += 1


# Sweep the sole from the previous grounded sample. Its leading edge pushes
# forward, the flanks part, and a landing adds a wider radial pulse.
func _press(a: Vector3, b: Vector3, landing: float) -> void:
	var start := Vector2(a.x, a.z)
	var end := Vector2(b.x, b.z)
	var path := end - start
	var travel := path.length()
	var speed := minf(travel / (STEP * 8.5), 1.0)
	var fwd := path / maxf(travel, 0.001)
	_stride += travel * 4.7
	var shift := Vector2(-fwd.y, fwd.x) * sin(_stride) * 0.085 * speed
	start += shift
	end += shift
	var radius := 0.49 + 0.29 * speed + 0.56 * landing
	var lo := ((start.min(end) - Vector2.ONE * radius) / CELL).floor()
	var hi := ((start.max(end) + Vector2.ONE * radius) / CELL).floor()
	for z in range(int(lo.y), int(hi.y) + 1):
		for x in range(int(lo.x), int(hi.x) + 1):
			var pt := Vector2(x + 0.5, z + 0.5) * CELL
			var t := clampf((pt - start).dot(path) / maxf(0.00001, path.length_squared()), 0.0, 1.0)
			var diff := pt - (start + t * path)
			var d := diff.length()
			if d >= radius:
				continue
			var i := (x & (N - 1)) + (z & (N - 1)) * N
			var weight := 1.0 - smoothstep(radius * 0.21, radius, d)
			var strength := weight * minf(1.0, 0.79 + speed * 0.21 + landing * 0.31)
			if _active[i]:
				if strength <= _pos[i].y:
					continue
			else:
				_active[i] = 1
				_live[_count] = i
				_count += 1
			var dir := (diff / maxf(d, 0.035) + fwd * speed * 0.54).normalized()
			_origin[i] = Vector3(pt.x, lerpf(a.y, b.y, t), pt.y)
			_pos[i] = Vector3(dir.x, 1.0, dir.y) * strength
			_velocity[i] = Vector3.ZERO


func advance(dt: float, foot: Vector3, grounded: bool, vertical: float) -> void:
	if not _texture or dt <= 0.0 or not foot.is_finite():
		return
	# A stationary stance stops uploading once the old trail has settled.
	if grounded and _ground and foot.distance_squared_to(_last) < 0.0000001:
		_idle += minf(dt, 0.1)
		if _idle > 1.6:
			return
	else:
		_idle = 0.0
	_acc += minf(dt, 0.1)
	var ticks := floori((_acc + 0.000001) / STEP)
	if ticks == 0:
		return
	_acc -= ticks * STEP
	var was_live := _count > 0
	if _last.distance_squared_to(foot) > 9.0:
		_reset()
		_last = foot
	var start := _last
	for j in ticks:
		var next := start.lerp(foot, (j + 1.0) / ticks)
		_step(next)
		if grounded:
			var land := smoothstep(2.6, 10.0, _fall) if not _ground else 0.0
			_press(_last if _ground else next, next, land)
			_fall = 0.0
		else:
			_fall = maxf(_fall, -vertical)
		_last = next
		_ground = grounded
	if not was_live and not _count:
		return
	for j in _count:
		var i := _live[j]
		var p := _pos[i]
		_image.set_pixel(i % N, i / N, Color(p.x, p.z, absf(p.y), _origin[i].y * absf(p.y)))
	_texture.update(_image)
	var box := Vector3(foot.x, foot.z, RADIUS if _count else 0.0)
	if box != _box:
		_box = box
		for m in _materials:
			m.set_shader_parameter("meadow_box", box)
