extends RefCounted
## Gameplay coverage on the real terrain. No filesystem saves, even when run on a developer machine.
var t
var g
var B
var P
var sv
var inp
var story
var seen: Array = []


func run(tt) -> void:
	t = tt
	await t.boot()
	g = t.root.get_node("G")
	B = g.sys("windbells")
	P = g.sys("player")
	sv = g.sys("save")
	story = g.sys("story")
	inp = g.sys("input")
	t.ok(B != null and B.routes.size() == 5, "five postal routes")
	if not B:
		return
	var before: Dictionary = sv.state.duplicate(true)
	var start: Vector3 = P.pos
	var old_mode: String = g.mode
	var was_started: bool = sv.started
	var disabled: bool = sv.disabled
	sv.disabled = true
	sv.started = true
	sv.state = sv.default_state()
	sv.state.abilities.broom = true
	sv.state.abilities.wings = false
	sv.state.flags["majo_brooch"] = true
	sv.state.flags["unrelated_old_flag"] = true
	B._start(null)
	g.mode = "play"
	g.on("dialogue:start", _heard)
	t.eq(B.journal().size(), 0, "an older save does not invent letters")
	t.eq(B.markers().size(), B.routes.size(), "one map destination per pass")
	_terrain()
	await _flight()
	for i in [3, 0, 4, 2, 1]:
		await _walk(i)
	t.ok(B.complete() and B.journal().size() == 6, "five accounts and the letter home")
	t.eq(seen.count("wind_home"), 1, "the last bell closes the story once, in any order")
	t.ok(sv.flag("unrelated_old_flag") and sv.flag("majo_brooch"), "unrelated progress preserved")
	t.ok(B.guidance().is_empty(), "quest HUD returned after the last ascent")
	_reload()
	t.ok(B.complete(), "all five permissions survive a save round-trip")
	sv.state = sv.default_state()
	B._start(null)
	t.ok(B.stage(0) == 0 and not B.complete() and B.journal().is_empty(), "a new game starts without postal stamps")
	g.off("dialogue:start", _heard)
	sv.state = before
	sv.started = was_started
	sv.disabled = disabled
	B._start(null)
	g.mode = old_mode
	P.teleport(start)
	inp.sim_release_all()


func _heard(ev) -> void:
	seen.append(str(ev.id))


func _reload() -> void:
	sv.state = sv.sanitize_merge(sv.default_state(), JSON.parse_string(JSON.stringify(sv.state)))
	B._start(null)


func _terrain() -> void:
	var W = g.sys("world")
	for i in B.routes.size():
		var r: Dictionary = B.routes[i]
		var ok := true
		var slope := 0.0
		for j in range(1, r.path.size()):
			var a: Vector3 = r.path[j - 1]
			var b: Vector3 = r.path[j]
			var d := Vector2(a.x - b.x, a.z - b.z).length()
			var steps := ceili(d)
			var last := a.y
			for n in range(1, steps + 1):
				var p := a.lerp(b, float(n) / steps)
				var y: float = W.height_at(p.x, p.z)
				slope = maxf(slope, absf(y - last) * steps / d)
				last = y
				ok = ok and B.locked_at(p) == i and not P.world_is_water(p.x, p.z)
		print("  [wind] %s: %s to %s, max grade %.2f" % [r.id, r.path[0], r.path[-1], slope])
		t.ok(ok and slope < tan(P.SLIDE_SLOPE) and r.path[-1].y - r.path[0].y > 20.0, r.id + " dry ascent below slide angle")
		t.eq(B.locked_at(r.points[2] + Vector3.UP * 300.0), i, "no high altitude bypass")
	for row in g.data("wilds").RINGS:
		var last: Vector3 = Vector3(row.rings[0][0], 0, row.rings[0][1])
		var clear := true
		for point in row.rings:
			var p := Vector3(point[0], 0, point[1])
			for j in 30:
				clear = clear and B.locked_at(last.lerp(p, j / 30.0)) < 0
			last = p
		t.ok(clear, row.id + " racing line is open")
	for key in ["lakeCrossing", "wilds", "gate"]:
		t.eq(B.locked_at(story.anchor(key)), -1, "required flight over " + key)


func _ticks(n: int) -> void:
	for j in n:
		await t.physics_frame


func _flight() -> void:
	var p: Vector3 = B.routes[0].points[0]
	P.teleport(Vector3(1230, 76, -130), false)
	t.ok(P.mount_broom(), "free flight outside the boundary")
	var hp: float = P.hp
	var notes = g.sys("onboarding")
	for beat in notes.beats:
		if beat.id == "dive":
			notes.s.cur = beat
			break
	t.eq(notes.state.cur, "dive", "dive card is open on approach")
	P.teleport(p + Vector3.UP * 41.0, false)
	await _ticks(3)
	t.ok(P.wind_landing and P.gliding and not P.on_broom and not P.broom.active, "the return wind catches a rider without wings")
	t.ok(not P.mount_broom() and not B._enabled(0, 0), "cannot remount or take a letter in midair")
	await t.frames(3)
	t.ok(B._wind.visible and not P._wings.visible and not P.ability("wings"), "the ward lifts her without opening personal wings")
	t.ok(notes.state.cur == null and not sv.flag("tip_dive"), "catching the rider postpones the dive card without completing it")
	t.ok(notes._flight_paused("broom_call") and not notes._flight_paused("map"), "only flight lessons are suspended")
	var ui = g.sys("ui")
	var vitals: Dictionary = ui.model.vitals()
	t.ok(vitals.wind_landing and vitals.broom_locked, "HUD distinguishes the return wind from a player glide")
	var snapshot := {}
	sv._collect_player(snapshot)
	t.ok(absf(snapshot.player.y - p.y) < 1.0, "saving during the descent puts her safely on the ground")
	for j in 420:
		if P.grounded:
			break
		await _ticks(1)
	t.ok(P.grounded and P.hp == hp and not P.wind_landing, "hands-off landing with no fall damage")
	await _ticks(22)
	t.ok(not B._wind.visible and not B._wind.is_processing(), "the wind fades and stops ticking on land")
	inp.sim_tap("broom")
	await _ticks(3)
	t.ok(not P.on_broom and not B.guidance().is_empty(), "broom key stays blocked with an on-foot destination")
	P.teleport(Vector3(1250, 50, -120))
	t.ok(B.guidance().is_empty() and P.mount_broom(), "leaving without ringing restores flight outside only")
	t.ok(not notes._flight_paused("dive"), "flight lessons resume outside")
	P.dismount_broom()


func _interact(id: String) -> void:
	var D = story.dialogue
	inp.sim_tap("interact")
	await _ticks(3)
	t.ok(seen.has(id), "interaction plays " + id)
	for n in 6:
		if not D.active:
			break
		D.skip()
		g.sys("ui").cancel_dialogue()
		await t.frames(2)
	t.ok(not D.active, "dialogue released the player")


func _walk(i: int) -> void:
	var r: Dictionary = B.routes[i]
	t.eq(B.stage(i), 0, r.id + " independent and still asleep")
	P.teleport(r.points[2])
	await _ticks(4)
	t.ok(not B._enabled(i, 2) and not P.mount_broom(), "cannot start at the summit")
	P.teleport(r.points[0])
	await _ticks(12)
	t.ok(B._enabled(i, 0), "postal box is reachable on foot at " + r.id)
	await _interact("wind_" + r.id + "_foot")
	t.eq(B.stage(i), 1, r.id + " collected")
	t.ok(sv.flag("wind_law"), "a traveller who missed the camp knows the law")
	_reload()
	t.ok(B.stage(i) == 1 and not B._enabled(i, 0), "reloading preserves a unique letter")
	if "--walk_bells" in OS.get_cmdline_user_args():
		await _follow(r)
	else:
		P.teleport(r.points[2])
		await _ticks(3)
		t.ok(not B._enabled(i, 2), "can't skip the hillside")
		P.teleport(r.points[1])
		await _ticks(12)
		P.teleport(r.points[2])
		await _ticks(12)
	t.eq(B.stage(i), 2, r.id + " stamped by walking past")
	t.ok(B._enabled(i, 2), r.id + " ready to ring")
	await _interact("wind_" + r.id + "_bell")
	t.ok(B.stage(i) == 3 and not B._enabled(i, 2), "the bell grants passage once")
	t.ok(not g.sys("ui").model.vitals().broom_locked, "mount hint returns in the open region")
	t.ok(P.mount_broom(), r.id + " can fly immediately")
	P.dismount_broom()


## Optional slow pass (--walk_bells). Steer with the same camera and input axes
## as a player. Once the letter is taken there are no position or state writes.
func _follow(r: Dictionary) -> void:
	var cam = g.sys("camera")
	inp.sim_down("forward")
	inp.sim_down("sprint")
	for j in range(1, r.path.size()):
		var target: Vector3 = r.path[j]
		var best := INF
		var stalled := 0
		for k in 1200:
			var d: Vector3 = target - P.pos
			var distance := Vector2(d.x, d.z).length()
			if distance < 1.8:
				break
			if distance < best - 0.1:
				best = distance
				stalled = 0
			stalled += 1
			if stalled == 40:
				inp.sim_tap("jump")
			if stalled > 150 or k == 1199:
				t.fail("stalled on %s at %s heading for %s (%s)" % [r.id, P.pos, target, P.state])
				inp.sim_release_all()
				return
			cam.set_behind(atan2(d.x, d.z))
			await t.physics_frame
	inp.sim_release_all()
	await _ticks(20)
	print("  [wind] walked from %s to %s on %s" % [r.path[0], P.pos, r.id])
