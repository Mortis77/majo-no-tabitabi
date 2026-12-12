extends "res://tools/trailer/shot.gd"
## Repeatable combat views. Drive the real AI, break the actual ward and
## restore real damage. Only the starting distance, aim and cues are staged.
var origin := Vector3.ZERO
var point := Vector3.ZERO
var mode := ""
var C
var enemy
var craft
var cue := 0
var projectile := {}


func _init() -> void:
	seconds = 3.0
	handles = 0.0
	preroll = 1.0
	dialogue = false
	mode = str(G.params.get("battle-view", "time"))
	args = {"quality": "high", "hour": "15.8"}
	if mode in ["play", "chain"]:
		seconds = 7.0
		hud = true
	else:
		args["god"] = "1"


func setup(R) -> void:
	await R.story("apprentice", "invitation")
	G.mode = "play"
	await R.place(Vector3(-455.0, 0, 150.0), PI / 2.0)
	if mode == "chain":
		var book = G.sys("spells")
		for id in ["water", "ice", "thunder"]:
			book.learn(id, 2, true)
		book.select("water")
	if mode == "play":
		var book = G.sys("spells")
		book.learn("guard", 1, true)
		book.learn("fire", 2, true)
		book.select("fire")
	R.weather({"cover": 0.21, "rain": 0.0})
	R.sky._hold_h = 18.8 if mode in ["frost", "crate"] else (17.65 if mode == "chain" else 15.8)
	R.sky.set_hour(R.sky._hold_h)
	origin = R.P.pos
	C = G.sys("combat")
	C.camps_enabled = false
	C.story_calm = false
	point = origin + Vector3.RIGHT * float({"time": 6.5, "crate": 4.2, "wolf": 5.6, "chain": 5.8,
		"reflect": 9.2, "snake": 3.65, "moth": 7.2, "break": 5.2, "charge": 10.0}.get(mode, 4.4))
	point.y = R.ground(point.x, point.z)
	if mode in ["time", "crate"]:
		craft = G.sys("craft")
		craft.learn("rewind", true)
		if mode == "time":
			var ground = craft.rewind._src()
			var elements = G.sys("elements")
			if ground != craft.stand_in and elements:
				elements.destruction.carve(point.x, point.z, 3.2, -1.45)
				elements.destruction.scorch_star(point.x, point.z, 2.6, 3.4, 9, 1.0)
				elements.destruction.throw_earth(point.x, point.y, point.z, 14, {"speed": 4.0, "up": 7.0, "spread": 1.45})
			else:
				ground.crater(point, 3.2, 1.45)
		else:
			enemy = craft.spawn("crate", point + Vector3.UP * 0.62)
	else:
		var kind := "golem" if mode == "stone" else ("wolf" if mode in ["wolf", "chain"] else "froststag")
		if mode == "snake" or mode == "moth":
			kind = "embersnake" if mode == "snake" else "moth"
		var opts := {"aggro": true, "persistent": true}
		if mode == "chain":
			opts.hp = 125.0
		enemy = C.spawn(kind, point, opts)
		enemy.ignore_calm = true
		enemy.held = true
		enemy.yaw = -PI / 2.0
	await R.frames(14)


## Live controls after the start cue. No camera override, forced damage,
## god mode, scripted attack selection or mana refill in this take.
func _play(R, t: float) -> void:
	if cue == 0 and t >= 0.15:
		enemy.held = false
		enemy.cd = 0.0
		R.note("start hp %s ward %s god %s" % [R.P.hp, enemy.ward.hp, G.params.has("god")])
		cue = 1
	if cue == 1 and enemy.atk != null:
		R.note("AI " + str(enemy.atk.name))
		cue = 2
	if cue == 2 and t >= 1.35:
		R.note("post guard hp %s exposed %s" % [R.P.hp, enemy.exposed_t])
		cue = 3
	if cue == 3 and t >= 6.93:
		R.note("end hp %s mana %s ward %s foe %s" % [R.P.hp, R.P.mana, enemy.ward.hp, enemy.hp])
		cue = 4
	var delta: Vector3 = enemy.pos - R.P.pos
	R.steer(atan2(delta.x, delta.z), -0.13)
	R.hold("guard", t >= 0.96 and t < 1.38)
	R.hold("cast", (t >= 1.53 and t < 1.65) or (t >= 2.25 and t < 2.36)
		or (t >= 3.15 and t < 4.26) or (t >= 5.82 and t < 5.94))
	R.hold("attack", t >= 4.83 and t < 5.66)
	R.move(0.62 if t >= 2.46 and t < 3.54 else 0.0, -0.51 if t >= 1.26 and t < 2.14 else 0.0)


## A second control take. Let the wolf attack first, then weave three
## elements. Use a longer health bar so there is time for the last cast.
func _chain(R, t: float) -> void:
	if cue == 0 and t >= 0.15:
		enemy.held = false
		enemy.cd = 0.0
		cue = 1
	if cue == 1 and enemy.atk != null:
		R.note("AI " + str(enemy.atk.name))
		cue = 2
	if cue < 3 and t >= 2.60:
		R.note("first exchange hp %s foe %s" % [R.P.hp, enemy.hp])
		cue = 3
	if cue == 3 and t >= 6.93:
		R.note("end hp %s mana %s foe %s" % [R.P.hp, R.P.mana, enemy.hp])
		cue = 4
	var delta: Vector3 = enemy.pos - R.P.pos
	R.steer(atan2(delta.x, delta.z), -0.20)
	R.move(0.0, -0.64 if t >= 2.50 and t < 4.42 else 0.0)
	R.hold("cast", (t >= 2.83 and t < 2.95) or (t >= 3.59 and t < 3.72)
		or (t >= 4.38 and t < 5.49))
	R.hold("el3", t >= 3.32 and t < 3.40)
	R.hold("el5", t >= 4.10 and t < 4.18)
	R.hold("attack", t >= 6.12 and t < 6.75 and not enemy.dead)


func drive(R, t: float) -> void:
	if mode == "chain":
		_chain(R, t)
		return
	if mode == "play":
		_play(R, t)
		return
	if mode in ["time", "crate"]:
		if mode == "crate" and cue == 0 and t >= -0.19:
			point = enemy.global_position
			enemy.break_apart({"by": "test"})
			cue = 1
		if cue < 2 and t >= 0.24:
			R.P.mana = R.P.max_mana
			R.note("restore %s %s" % [mode, craft.rewind.restore_at(point)])
			R.note("physical paths " + str(craft.rewind.run.get("returning", 0)))
			cue = 2
		return
	if mode == "reflect":
		if t >= 0.12 and cue == 0:
			enemy.play("attack", {"once": true})
			C.fx.burst("charge_done", enemy.head_pos(), {"color": Color("#5df6ff")})
			cue = 1
		if t >= 0.38 and cue == 1:
			var from: Vector3 = enemy.head_pos(0.85)
			projectile = C._shots.shoot({"el": "ice", "origin": from, "dir": origin + Vector3.UP - from,
				"owner": enemy, "speed": 11.5, "size": 0.52, "damage": 16.0})
			cue = 2
		if t >= 0.79 and cue == 2:
			R.P.play_action("guard", {"face": point, "layer": "upper"})
			cue = 3
		if t >= 1.29 and cue == 3:
			R.P.play_action("guard_end")
			R.note("reflected " + str(projectile.reflected))
			cue = 4
		return
	if mode == "break":
		if cue == 0 and t >= 0.1:
			R.P.play_action("cast_raise", {"face": point})
			enemy.held = false
			enemy.cd = 4.0
			cue = 1
		if cue == 1 and t >= 0.39:
			var spells = G.sys("spells")
			spells.cast("fire", "small", {"caster": "player", "team": "player",
				"target": enemy, "point": enemy.head_pos(0.54),
				"dir": (enemy.head_pos(0.54) - spells.hand_pos()).normalized()})
			cue = 2
		if cue == 2 and t >= 1.36:
			R.P.play_action("cast_raise", {"face": point})
			cue = 3
		if cue == 3 and t >= 1.68:
			C.damage(enemy, 180.0, {"source": R.P, "element": "fire",
				"heavy": true, "dir": Vector3.RIGHT})
			R.note("ward after fire " + str(enemy.ward.hp))
			cue = 4
		return
	if cue == 0 and t >= 0.18:
		enemy.held = false
		enemy.aggro = true
		enemy.cd = 0.0
		enemy.data["ready"] = 2.0
		if mode == "charge":
			CombatBeasts.stag_charge(enemy)
		cue = 1
	if cue == 1 and enemy.atk != null:
		R.note(mode + " " + str(enemy.atk.name))
		cue = 2


func camera(_R, t: float):
	if mode in ["play", "chain"]:
		return null
	var k := smoothstep(0.0, seconds, t)
	if mode == "time":
		return view(origin + Vector3(-2.4 + k * 1.2, 3.55, 5.2 + k), origin + Vector3(4.5, 1.85, 0), 54.0)
	if mode == "moth":
		var swoop := smoothstep(0.70, 1.54, t)
		var mid := Vector3(3.35 - swoop * 5.4, 2.74 - swoop * 0.76, 0)
		return view(origin + Vector3(-1.52, 3.14, 7.36), origin + mid, 54.0)
	if mode == "break" and enemy and is_instance_valid(enemy):
		var focus_at: Vector3 = enemy.center()
		return view(origin + Vector3(-1.9 + 3.5 * k, 2.35 + 0.65 * k, 5.7 + k),
			(origin + Vector3(0, 1.12, 0)).lerp(focus_at, 0.54 + 0.43 * k), 52.0)
	if mode == "reflect":
		return view(origin + Vector3(1.1 + k * 1.8, 2.1, 6.4), origin + Vector3(4.2, 1.98, 0), 51.0)
	if mode == "charge":
		return view(origin + Vector3(-1.85, 2.62, 6.87 - k * 1.56), origin + Vector3(4.25 - k * 3.48, 1.39, 0), 49.0)
	var focus := origin + Vector3(2.6, 1.46 if mode in ["crate", "frost"] else 1.15, 0)
	return view(origin + Vector3(-1.55 + 1.4 * k, 2.35 + 0.6 * k, 5.65 + k), focus, 49.0)
