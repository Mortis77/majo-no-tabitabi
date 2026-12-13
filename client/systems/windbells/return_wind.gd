extends MeshInstance3D
## A temporary updraft belonging to the pass. It never uses the player's wing prop.
## One additive mesh, built once. The silhouette stays open around the face.
var _rider
var _amount := 0.0
var _phase := 0.0
var _mat := StandardMaterial3D.new()


func _ready() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in 3:
		var angle := TAU * j / 3.0
		_stroke(st, angle, 0.0, 0.066, Color(0.52, 0.91, 1.0, 0.54))
		_stroke(st, angle - 0.09, 0.08, 0.016, Color(1.0, 0.89, 0.56, 0.9))
	for j in 15:
		var a := j * 2.4
		var r := 0.84 + 0.25 * sin(a * 3.0)
		var center := Vector3(r * cos(a), 0.08 + 1.48 * j / 15.0, r * sin(a))
		var side := Vector3(-sin(a), 0, cos(a)) * 0.025
		var up := Vector3.UP * (0.055 + 0.027 * cos(a))
		st.set_color(Color(1.0, 0.83, 0.45, 0.85))
		for p in [up, side, -up, up, -up, -side]:
			st.add_vertex(center + p)
	mesh = st.commit()
	_mat.vertex_color_use_as_albedo = true
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	hide()
	set_process(false)


static func _stroke(st: SurfaceTool, angle: float, base: float, width: float, color: Color) -> void:
	var left := Vector3.ZERO
	var right := Vector3.ZERO
	for j in 41:
		var u := j / 40.0
		var a := angle + u * 4.65
		var taper := pow(maxf(0.0, sin(u * PI)), 1.25)
		var radius := 0.57 + 0.61 * u
		var p := Vector3(cos(a) * radius, base + 0.04 + 1.55 * u * u, sin(a) * radius)
		var d := Vector3(0.35 * cos(a), 1.0, 0.35 * sin(a)) * width * taper
		if j > 0:
			st.set_color(Color(color, color.a * taper))
			st.add_vertex(left)
			st.add_vertex(right)
			st.add_vertex(p - d)
			st.add_vertex(right)
			st.add_vertex(p + d)
			st.add_vertex(p - d)
		left = p - d
		right = p + d


func catch_rider(rider) -> void:
	_rider = rider
	_amount = 0.0
	_phase = 0.0
	set_process(true)


func _process(dt: float) -> void:
	var on: bool = is_instance_valid(_rider) and _rider.wind_landing
	_amount = move_toward(_amount, 1.0 if on else 0.0, dt * (5.0 if on else 3.5))
	if _amount <= 0.0:
		hide()
		set_process(false)
		_rider = null
		return
	if on:
		global_position = _rider.visual_pos
	_phase += dt * 3.15
	rotation.y = _phase
	scale = Vector3(1.0, 0.25 + 0.75 * _amount, 1.0) * (1.0 + 0.3 * (1.0 - _amount))
	_mat.albedo_color = Color(1, 1, 1, _amount)
	show()
