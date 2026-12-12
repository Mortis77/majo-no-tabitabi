extends "res://tools/trailer/shot.gd"
## Fixed cameras and inputs for side-by-side motion checks. The spell view
## leaves the effects off so both arms and both feet stay readable.
const Book := preload("res://systems/spells/book.gd")
const CUES := [[0.56, "wind", "big"], [2.26, "ice", "small"], [3.39, "moon", "big"]]
const GREETING := [[0.38, "wave"], [1.73, "shy"], [2.96, "listen"], [4.1, "stop"]]
var mode := ""
var heading := 0.68
var _cue := 0
var _actor: Actor
var _time := 0.0


func _init() -> void:
	seconds = 5.0
	handles = 0.0
	preroll = 1.15
	dialogue = false
	args = {"quality": "high", "god": "1"}


func setup(R) -> void:
	mode = G.params.get("acting-view", "poise")
	var street := mode in ["pace", "hop"]
	if street:
		await R.story("mages", "residents")
		heading = PI
	else:
		await R.story("apprentice", "invitation")
	G.mode = "play"
	var meadow := Vector3(-455, 34 if mode in ["flight", "airmagic"] else 0, 150)
	await R.place(Vector3(-2161.1, 30, -467) if street else meadow, heading)
	await R.P.set_outfit("apprentice" if mode in ["grip", "hop", "gesture"] else "elaina", true)
	if mode in ["flight", "summon", "airmagic"]:
		G.params["broom"] = true
	if mode in ["flight", "airmagic"]:
		await R.mount(4.0)
	if mode in ["airmagic", "release"]:
		var spells = G.sys("spells")
		spells.learn_all()
		spells.select("wind")
	_actor = R.P.actor
	_actor.fidgets = false
	_actor._blink_t = 3.14
	R.weather({"cover": 0.2, "rain": 0.0, "wind": 0.36})
	R.sky._hold_h = 14.1 if street else 10.4
	R.sky.set_hour(R.sky._hold_h)
	if G.params.has("acting-trace"):
		_actor.pose.modification_processed.connect(_sample)
	await R.frames(14)


func drive(R, t: float) -> void:
	_time = t
	if mode == "gesture" and _cue < GREETING.size() and t >= GREETING[_cue][0]:
		var gesture: String = GREETING[_cue][1]
		_cue += 1
		R.P.play_action(gesture, {"layer": "upper"})
		R.note(gesture)
	elif mode == "flight":
		R.steer(heading + 0.44 * sin(t * 1.37), -0.20)
		R.move(0, 1)
		R.hold("sprint", t > 1.64 and t < 3.62)
	elif mode == "pace":
		R.steer(heading + 0.47 * (smoothstep(1.48, 2.15, t) - 1.77 * smoothstep(2.21, 2.99, t) + 0.77 * smoothstep(3.21, 3.88, t)))
		var strength := 0.27 if t < 1.75 else 1.0
		R.move(0, strength if t > 0.53 and t < 3.98 else 0.0)
		R.hold("sprint", t > 2.76 and t < 3.66)
	elif mode == "hop":
		R.steer(heading)
		R.move(0, 0.71 if t > 0.43 and t < 3.66 else 0.0)
		R.hold("jump", t > 1.25 and t < 1.52)
	elif mode in ["airmagic", "release"]:
		R.steer(heading, -0.19)
		if mode == "airmagic":
			R.move(0, 0.46)
		R.hold("cast", t >= 0.57 and t < 1.68)
	elif mode == "duel":
		R.steer(heading, -0.2)
		if _cue == 0 and t >= 0.52:
			_cue += 1
			_bout(R.P.pos)
			R.note("spar")
		if _cue == 1 and t >= 2.9:
			_cue += 1
			G.sys("combat").stop_spar()
			# This single-take process has no next encounter to reuse the detached rig.
			FoeBody.clear_pool()
			R.note("rest")
		R.hold("attack", t >= 1.68 and t < 2.38)
	elif mode == "summon":
		R.steer(heading, -0.2)
		if (_cue == 0 and t >= 0.74) or (_cue == 1 and t >= 2.85):
			_cue += 1
			R.tap("broom")
			R.note("call" if _cue == 1 else "release")
	elif mode == "channel" or mode == "weave":
		if _cue == 0 and t >= 0.62:
			_actor.play("cast_channel", {"layer": "upper"})
			_cue = 1
		elif _cue == 1 and t >= 3.35:
			_actor.stop("upper", 0.22)
			_cue = 2
	elif mode == "magic" and _cue < CUES.size() and t >= CUES[_cue][0]:
		var cue: Array = CUES[_cue]
		_cue += 1
		var spec: Dictionary = Book.BOOK[cue[1]]
		var plan: Dictionary = G.sys("spells")._plan(cue[1], cue[2], spec, spec[cue[2]])
		var options := {"face_aim": false}
		if plan.has("from"):
			options["from"] = plan.from
		R.P.play_action(plan.anim, options)
		R.note("%s at %.3f, scheduled release %.3f" % [plan.anim, t, t + plan.delay])


## A spar that waits for the player, like a held lesson. Combat itself
## supplies the ready flag. The input path still fires the charm attacks.
func _bout(origin: Vector3) -> void:
	await G.sys("combat").start_spar({"mode": "story", "pos": origin, "hold": func(): return true})


func camera(R, t: float):
	var p: Vector3 = R.P.visual_pos
	var f := smoothstep(0.0, seconds, t)
	var a := heading - 0.34 + 0.62 * f
	var d := 3.16 - 0.66 * f
	var eye := 1.29
	var at := 0.98 + f * 0.12
	var field := 37.0
	match mode:
		"gesture":
			a = heading - 0.41 + 0.73 * f
			d = 1.94
			eye = 1.18
			at = 1.04
			field = 35.5
		"orbit":
			a = heading - 1.42 + 2.7 * f
			d = 1.91
			eye = 1.14
			at = 1.07
			field = 39.0
		"grip":
			a = heading - 0.84 + 1.15 * f
			d = 1.18
			eye = 1.14
			at = 1.04
			field = 33.0
		"flight":
			a = R.P.yaw - 1.33 + f * 0.62
			d = 2.71
			eye = 0.94
			at = 0.57
			field = 37
		"pace":
			a = heading - 0.26 - 0.5 * f
			d = 3.21
			eye = 1.05
			at = 0.94
			field = 38.0
		"hop":
			a = heading - 1.24
			d = 3.44
			p.y = 30.0 + (p.y - 30.0) * 0.38
			at = 1.13
			field = 42.0
		"airmagic":
			a = R.P.yaw - 0.44 + f * 0.83
			d = 3.13
			at = 0.73
			eye = 1.15
			field = 38.0
		"duel", "release":
			a = heading - 0.62 - smoothstep(0.94, 2.62, t) * 0.5 if mode == "duel" else heading - 1.35 - 0.45 * f
			d = 2.65 + smoothstep(1.3, 2.4, t) * 0.66
			at = 0.97
			field = 40.5
		"summon":
			a = heading - 0.88 + f * 0.94
			d = 3.21
			at = 0.86
			eye = 1.0
			field = 41.0
		"weave":
			a = heading - 0.96 + 0.66 * f
			d = 1.67
			eye = 1.24
			at = 1.15
			field = 38.0
		"channel":
			a = heading - 0.68 + 1.05 * f
			d = 2.45
			at = 1.01
			field = 39.0
		"magic":
			a = heading - 1.14 + 0.76 * f
			d = 3.17
			at = 0.96
			field = 39.0
	return view(p + Vector3(d * sin(a), eye, d * cos(a)), p + Vector3.UP * at, field)


func _sample() -> void:
	if _time < 0:
		return
	var sk := _actor.skeleton
	var m := _actor.pose
	var hand := sk.get_bone_global_pose(m._b.handR)
	var a := hand * m._held_a[0]
	var b := hand * m._held_b[0]
	var l := sk.get_bone_global_pose(m._b.footL)
	var r := sk.get_bone_global_pose(m._b.footR)
	var toe := Vector3(0, -0.084, 0.133)
	var lhand := sk.get_bone_global_pose(m._b.handL)
	var gap := INF
	if m._holding(0):
		for idx in m._hbL:
			if idx >= 0:
				var q := sk.get_bone_global_pose(idx).origin
				gap = minf(gap, q.distance_to(Geometry3D.get_closest_point_to_segment(q, a, b)))
	print("[focus] ", _time, " ", _actor.current, " ", _actor.progress, " ", int(m._holding(0)), " ", m.motion.grip,
		" ", m.motion.ride.weight, " ", m.motion.focus.amount, " ", gap, " ", hand.origin.x, " ", hand.origin.y, " ", hand.origin.z,
		" ", lhand.origin.x, " ", lhand.origin.y, " ", lhand.origin.z)
	print("[sample] ", _time, " ", _actor._move_v, " ", _actor.current, " ", _actor.upper_state, " ", a, " ", b,
		" ", sk.global_transform * (l * toe), " ", sk.global_transform * (r * toe), " ", l.origin, " ", r.origin)
