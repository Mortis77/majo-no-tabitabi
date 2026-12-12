extends "res://tools/trailer/shot.gd"
## Play the spell gestures at their release offsets. Only the aim and timing
## are directed. Projectiles, wind, fields, particles and fusions run live.
const Book := preload("res://systems/spells/book.gd")
const CUES := [[0.08, "wind", "big"], [1.32, "fire", "small"], [2.67, "water", "small"],
	[4.18, "ice", "small"], [5.47, "thunder", "small"], [6.82, "moon", "big"]]
var origin := Vector3.ZERO
var point := Vector3.ZERO
var _cue := 0
var _due := INF
var _cast := {}
var _spells
var _rig


func _init() -> void:
	seconds = 8.0
	handles = 0.0
	preroll = 0.45
	hud = false
	dialogue = false
	args = {"quality": "high", "hour": "15.8", "god": "1"}


func setup(R) -> void:
	await R.story("apprentice", "invitation")
	G.mode = "play"
	await R.place(Vector3(-455.0, 0, 150.0), PI / 2.0)
	R.weather({"cover": 0.21, "rain": 0.0})
	R.sky._hold_h = 15.8
	R.sky.set_hour(15.8)
	origin = R.P.pos
	point = origin + Vector3.RIGHT * 12.0
	point.y = R.ground(point.x, point.z) + 1.65
	_spells = G.sys("spells")
	_rig = R
	G.on("element:combo", _combo)
	await R.frames(14)


func _combo(ev) -> void:
	_rig.note("combo " + str(ev.id))


func drive(R, t: float) -> void:
	if _cue < CUES.size() and t >= CUES[_cue][0]:
		var beat: Array = CUES[_cue]
		_cue += 1
		var element: String = beat[1]
		var form: String = beat[2]
		var spec: Dictionary = Book.BOOK[element]
		var plan: Dictionary = _spells._plan(element, form, spec, spec[form])
		var options := {"face": point}
		if plan.has("from"):
			options["from"] = plan.from
		R.P.play_action(plan.anim, options)
		_cast = {"el": element, "form": form}
		_due = t + plan.delay
	if t >= _due:
		var hand: Vector3 = _spells.hand_pos()
		_spells.cast(_cast.el, _cast.form, {"caster": "player", "team": "player", "target": null,
			"point": point, "dir": (point - hand).normalized()})
		R.note("cast %s / %s" % [_cast.el, _cast.form])
		_due = INF
	if t > 7.96 and _rig:
		G.off("element:combo", _combo)
		_rig = null


func camera(_R, t: float):
	var out := smoothstep(0.05, 2.0, t)
	var side := 3.18 + out * 1.4 - smoothstep(4.0, 7.5, t) * 2.1
	var look := origin + Vector3(0.98 + 2.55 * out, 1.18 + 1.01 * out, 0)
	return view(origin + Vector3(-1.72 - 1.46 * out, 1.87 + 0.48 * out, side), look, 42.0 + 12.0 * out)
