extends "res://tools/trailer/shot.gd"
## Follow the actual controller up the city steps (or --traverse=arena
## to isolate the two low ledges, vaults and the climbing wall).
var _arena := false
var _heading := PI
var _last := ""
var _next := 0.0


func _init() -> void:
	seconds = 8.0
	handles = 0.0
	preroll = 0.3
	hud = false
	dialogue = false
	args = {"quality": "high", "hour": "12.5", "god": "1"}


func setup(R) -> void:
	_arena = G.params.get("traverse") == "arena"
	await R.story("apprentice", "invitation")
	G.mode = "play"
	if _arena:
		_heading = PI / 2.0
		var o: Vector3 = R.P.use_arena()
		R.P.teleport(o + Vector3(3.0, 4.0, 0.0))
		R.P.yaw = _heading
		R.cam.set_behind(_heading)
		R.cam.snap()
	else:
		await R.place(Vector3(-2161.16, 30.0, -543.0), _heading)
	R.weather({"cover": 0.18, "rain": 0.0})
	R.sky._hold_h = 12.5
	R.sky.set_hour(12.5)
	await R.frames(14)


func drive(R, t: float) -> void:
	R.steer(_heading)
	var moving := t > 0.14 and t < (7.42 if _arena else 6.65)
	R.move(0.0, 1.0 if moving else 0.0)
	R.hold("sprint", moving and t > 0.55 and t < (4.4 if _arena else 5.8))
	if _arena:
		R.hold("jump", t > 1.22 and t < 1.57)
	if _last != R.P.state or t >= _next:
		_last = R.P.state
		_next = t + 0.45
		R.note("%s %s speed %.2f support %.2f" % [R.P.state, R.P.pos, R.P.speed, R.P.actor.pose.support])


func camera(R, t: float):
	var p: Vector3 = R.P.visual_pos
	var f := Vector3(sin(_heading), 0.0, cos(_heading))
	var side := Vector3(f.z, 0, -f.x)
	var turn := 0.58 + 0.54 * sin(t * 0.92)
	if _arena:
		turn = 1.22 - 0.41 * smoothstep(2.4, 4.0, t)
	var eye := p - f * (3.4 * cos(turn)) + side * (3.4 * sin(turn)) + Vector3.UP * 1.32
	return view(eye, p + Vector3.UP * 1.02 + f * 0.32, 43.0)
