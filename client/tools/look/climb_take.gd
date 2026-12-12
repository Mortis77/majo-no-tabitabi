extends "res://tools/trailer/shot.gd"
## Repeatable 6 m test wall or a city facade. The test wall includes a mantle at the top.

var origin := Vector3.ZERO
var _last := ""
var _city := false


func _init() -> void:
	seconds = 6.1
	handles = 0.0
	preroll = 0.35
	hud = false
	dialogue = false
	args = {"quality": "high", "hour": "11", "god": "1"}


func setup(R) -> void:
	await R.story("apprentice", "invitation")
	_city = G.params.get("climb-site") == "city"
	G.mode = "play"
	if _city:
		origin = Vector3(-2155.202, 30.0, -540.0)
		await R.place(origin, PI / 2)
		R.weather({"cover": 0.18, "rain": 0.0})
		R.sky._hold_h = 14.2
		R.sky.set_hour(14.2)
	else:
		origin = R.P.use_arena()
		R.P.teleport(origin + Vector3(23.2, 2.0, 0.0))
		_grid(R.P._arena)
	R.P.yaw = PI / 2
	R.cam.set_behind(R.P.yaw)
	R.cam.snap()
	R.P.actor.blink_enabled = false
	R.P.actor.fidgets = false
	if G.params.get("climb-coat") == "1":
		await R.P.set_outfit("elaina", true)
	await R.frames(20)
	var a: Actor = R.P.actor
	a.pose.modification_processed.connect(_sample.bind(a))


func _grid(arena: Node) -> void:
	# A fixed measuring grid on the real test collider makes slip visible even on its unlit side.
	for mi in arena.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh is BoxMesh and mi.mesh.size == Vector3(6, 6, 8):
			var grid := ShaderMaterial.new()
			grid.shader = Shader.new()
			grid.shader.code = """
shader_type spatial;
varying vec3 p;
void vertex() { p = VERTEX; }
void fragment() {
	vec2 cell = (abs(p.x) > 2.999 ? p.zy : p.zx) * 3.0;
	cell.x = cell.x * 0.5 + mod(floor(cell.y), 2.0) * 0.5;
	vec2 seam = abs(fract(cell + 0.5) - 0.5) / max(fwidth(cell), vec2(0.0001));
	float joint = smoothstep(0.0, 1.35, min(seam.x, seam.y));
	float variation = fract(sin(dot(floor(cell), vec2(117.1, 31.4))) * 43.837);
	ALBEDO = vec3(0.28, 0.33, 0.35) * (0.7 + joint * 0.3);
	EMISSION = vec3(0.14, 0.17, 0.23) * (0.6 + variation * 0.15 + joint * 0.32);
}
"""
			mi.material_override = grid


func drive(R, t: float) -> void:
	R.steer(PI / 2)
	if t < 0.0 or t > 5.35 or (t > 1.35 and t < 1.85):
		R.move(0, 0)
	elif t >= 1.85 and t < 2.4:
		R.move(1, 0)
	else:
		R.move(0, 1)


func camera(R, t: float):
	var p: Vector3 = R.P.visual_pos + Vector3.UP * 0.89
	if _city:
		var orbit := 0.42 + 0.95 * smoothstep(0.0, 2.75, t) - 1.12 * smoothstep(2.85, 5.80, t)
		var arm := 3.15 + 0.75 * smoothstep(3.7, 5.9, t)
		var height := 0.1 + 0.36 * smoothstep(1.2, 5.8, t)
		return view(p + Vector3(-sin(orbit) * arm, height, cos(orbit) * arm), p + Vector3.RIGHT * 0.135, 42.0)
	var az := 0.16 + 0.93 * smoothstep(1.40, 2.9, t) - 0.95 * smoothstep(3.1, 4.45, t)
	var lift := 0.09 + 0.74 * smoothstep(3.6, 4.7, t)
	return view(p + Vector3(-sin(az) * 2.85, lift, 2.85 * cos(az)), p + Vector3.RIGHT * 0.12, 43.0)


var _sampled := ""


func _sample(a: Actor) -> void:
	var sk := a.skeleton
	_sampled = ""
	for key in ["hips", "head", "armL", "handL", "handR", "kneeL", "footL", "footR"]:
		var pt := sk.get_bone_global_pose(a.pose._b[key]).origin
		_sampled += " %s %s" % [key, pt.snapped(Vector3.ONE * 0.001)]


func frame(R, t: float) -> void:
	var state: String = R.P.state
	if state == "climb":
		state = R.P.climb.kind
	if state != _last or roundi(t * 60) % 12 == 0:
		_last = state
		R.note("%s %s local %s%s" % [state, R.P.actor.current, R.P.pos - origin, _sampled])
