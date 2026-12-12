extends "res://tools/trailer/shot.gd"
## Short continuous camera moves for fabric, fire and water. The scene
## systems supply all motion. --detail-view=harbour|fire|market|coat
var where := "harbour"
var _origin := Vector3.ZERO
var _turn := 0.0


func _init() -> void:
	seconds = 4.0
	handles = 0.0
	preroll = 1.42
	dialogue = false
	args = {"quality": "high", "god": "1"}


func setup(R) -> void:
	where = G.params.get("detail-view", "harbour")
	var h := 10.2
	if where == "market":
		await R.story("mages", "residents")
	else:
		await R.story("apprentice", "invitation")
	G.mode = "play"
	match where:
		"fire":
			h = 20.25
			_origin = Vector3(2055, 24.83, -41.72)
			R.P.teleport(Vector3(2053.49, 24.12, -36.96), true)
			R.settle(R.P.pos)
		"market":
			h = 17.22
			_origin = Vector3(-2165, 30.05, -516)
			await R.place(_origin + Vector3(6, 0, 9), -2.57)
		"coat":
			h = 10.4
			await R.place(Vector3(-455, 0, 150), 0.68)
			await R.P.set_outfit("elaina", true)
			_origin = R.P.pos
			_turn = R.P.yaw
		_:
			_origin = Vector3(2360, 0, 350)
			await R.place(_origin + Vector3(2.99, 1.73, 2.0), 5.0 * PI / 16.0)
	R.weather({"cover": 0.23, "rain": 0.0, "wind": 0.86})
	R.sky._hold_h = h
	R.sky.set_hour(h)
	await R.frames(14)


func camera(_R, t: float):
	var f := clampf(t / seconds, 0.0, 1.0)
	match where:
		"fire":
			var a := lerpf(-0.54, 0.54, f)
			return view(_origin + Vector3(3.1 * sin(a), 0.41 - 0.18 * f, 3.1 * cos(a)), _origin, 43)
		"market":
			var a := 1.23 - 0.91 * f
			return view(_origin + Vector3(6.19 * sin(a), 2.43 + 2.5 * f, 6.19 * cos(a)), _origin + Vector3(0, 2.39, 0), 57)
		"coat":
			var a := _turn + f * TAU - 0.48
			return view(_origin + Vector3(sin(a) * 3.27, 1.21 + 0.12 * cos(a), cos(a) * 3.27), _origin + Vector3.UP * 0.94, 36)
	var b := Basis(Vector3.UP, 5.0 * PI / 16.0)
	var pos := _origin + b * Vector3(-7.3 + 1.34 * f, 2.48 + 3.36 * f, 6.8 + 9 * f)
	var at := _origin + b * Vector3(0.94, 1.97 + 0.54 * f, 15.72 + 6.6 * f)
	return view(pos, at, 51)
