extends "res://tools/trailer/shot.gd"
## Orbit the actual grove and walk the player across the same stand of flowers.
## No wind, bloom, motion or contact values are overridden by the camera.
const HEADING := PI / 2.0
var _sample := 0.0


func _init() -> void:
	seconds = 10.6
	handles = 0.0
	preroll = 0.7
	hud = false
	dialogue = false
	args = {"quality": "high", "hour": "12.2", "god": "1"}


func setup(R) -> void:
	await R.story("apprentice", "invitation")
	G.mode = "play"
	await R.place(Vector3(-457.4, 0.0, 148.62), HEADING)
	R.weather({"cover": 0.25, "rain": 0.0})
	R.sky._hold_h = 12.2
	R.sky.set_hour(12.2)
	await R.frames(18)


func drive(R, t: float) -> void:
	R.steer(HEADING - 0.34 * smoothstep(6.0, 6.65, t))
	var move := t > 5.1 and t < 9.09
	R.move(0.0, 1.0 if move else 0.0)
	R.hold("sprint", move and t > 7.38 and t < 8.64)
	R.hold("jump", t > 7.59 and t < 7.76)
	if t >= _sample:
		R.note("botany %.2f %s %s live %d" % [t, R.P.pos, R.P.state, R.world.meadow._count])
		_sample = t + 0.24


func camera(R, t: float):
	if t < 2.9:
		var u := ease01(t / 2.9, "smooth")
		var c := Vector3(-439.0, 25.72, 144.6)
		return view(c + Vector3(6.9 - u * 7.3, -1.39 + u * 1.96, 7.5 - u * 0.97), c, 52.0)
	if t < 5.1:
		var u := ease01((t - 2.9) / 2.2, "smooth")
		var c := Vector3(-452.98, 15.78, 148.59)
		return view(c + Vector3(-0.85 + 1.24 * u, 0.38 - u * 0.22, 1.31 - u * 0.29), c, 46.0)
	var p: Vector3 = R.P.visual_pos
	var a := ease01((t - 5.3) / 2.6, "smooth")
	var h: float = R.ground(p.x, p.z)
	p.y = lerpf(h, p.y, 0.55)
	var eye := p + Vector3(-0.36 - a * 2.49, 1.59 + a * 0.51, 2.63 - a * 1.65)
	return view(eye, p + Vector3(-0.21, 0.63 + 0.16 * a, 0.0), 48.0)
