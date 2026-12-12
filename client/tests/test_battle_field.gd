extends RefCounted
## Regression cases for contact, interrupted windups and the rewind clock.
var t
var g
var C
var P


func run(runner) -> void:
	t = runner
	await t.boot()
	g = t.root.get_node("G")
	g.mode = "play"
	C = g.sys("combat")
	P = g.sys("player")
	g.params["god"] = true
	C.camps_enabled = false
	C.story_calm = false
	await _ticks(4)
	C.clear()
	await _wall()
	_crowd()
	_windows()
	await _debris()
	await _paths()
	await _clock()
	C.clear()


func _ticks(n: int) -> void:
	for i in n:
		await t.physics_frame


func _wall() -> void:
	var spot: Vector3 = P.pos
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	wall.collision_mask = 0
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.12, 5, 9)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	wall.add_child(cs)
	g.world_root.add_child(wall)
	wall.global_position = spot + Vector3(2, 1.5, 0)
	await _ticks(3)
	var bolt = C._shots.shoot({"el": "ice", "origin": spot + Vector3(3.4, 1.0, 0),
		"dir": Vector3.LEFT, "speed": 62.0, "splash": 3.0, "turn": 0.0})
	t.ok(bolt.has("tip"), "bolt acquired a 3D head")
	P.guarding = true
	P.yaw = PI * 0.5
	C._shots._step(bolt, 0.075)
	t.ok(not bolt.alive and not bolt.reflected, "a wall precedes her guard even at 62 m/s")
	t.ok(bolt.pos.x > spot.x + 2.0 and not bolt.has("tip"), "impact stops on the near face and recycles")
	P.guarding = false
	var e: Foe = C.spawn("froststag", spot + Vector3.RIGHT * 4.0)
	e.yaw = -PI / 2.0
	e.move = Vector3.LEFT * 4.0
	CombatBeasts.stag_charge(e)
	t.eq(e.move, Vector3.ZERO, "the tell locks the stag before it commits")
	var length: float = C.fx.accents.tells.route(C, e, Vector3.LEFT, 11.0, 1.84, Color.CYAN)
	t.ok(length > 0.85 and length < 1.2, "route ends one body radius before the thin wall (%.2f)" % length)
	e.step_attack(0.86)
	CombatBeasts.stag_think(e, 0.016)
	t.ok(e.move.x < -16.0, "the live attack releases after the tell")
	e.step(0.19, C)
	t.ok(e.pos.x - spot.x > 2.84 and e.pos.x < spot.x + 3.14, "fast charge respects its full width")
	t.ok(e.stun_t > 0.0 and e.exposed_t > 1.0 and e.atk == null, "crash creates a punish window")
	t.eq(e.data.charge, 0.0, "a crashing stag cannot resume a charge")
	var w: Foe = C.spawn("wolf", spot)
	w.move = Vector3(8, 0, 6)
	w.step(0.24, C)
	t.ok(w.pos.x - spot.x < 1.41 and w.pos.z - spot.z > 1.23, "oblique step keeps the tangent")
	w.pos = spot + Vector3(2.85, 0, 0)
	w.yaw = -PI / 2.0
	t.ok(not CombatAttacks.in_arc(C, w, 4.0, 1.0), "a wall stops a bite as well as the body")
	w.pos = spot
	w.vel = Vector3(22.0, 0, 0)
	w.move = Vector3.ZERO
	w.step(0.11, C)
	t.ok(w.vel.x < 0.0 and w.pos.x < spot.x + 1.45, "knockback rebounds without tunnelling")
	C.clear()
	var jammed: Foe = C.spawn("froststag", spot + Vector3.RIGHT * 2.94)
	CombatBeasts.stag_charge(jammed)
	t.eq(C.fx.accents.tells._live.size(), 1, "a charge against the back of a wall still announces its start")
	C.clear()
	wall.queue_free()
	await _ticks(3)


func _crowd() -> void:
	var p: Vector3 = P.pos + Vector3.BACK * 4.0
	var wolf: Foe = C.spawn("wolf", p)
	var rock: Foe = C.spawn("golem", p)
	t.ok(rock.parts.has("crest") and wolf.parts.has("crest"), "pooled rigs have their mantle sockets")
	var at := rock.pos
	C.contacts.separate(rock, wolf)
	t.ok(rock.pos.distance_to(wolf.pos) > 0.31, "coincident centres separate")
	t.ok(rock.pos.distance_to(at) < wolf.pos.distance_to(at) * 0.3, "the heavier body moves less")
	rock.boss = true
	at = rock.pos
	C.contacts.separate(rock, wolf)
	t.eq(rock.pos, at, "a boss is not pushed by a pack mate")
	rock.boss = false
	rock.k = 0.0
	C.contacts.separate(rock, wolf)
	t.eq(rock.pos, at, "no separation displacement through stopped time")
	t.ok(C.mine("player") and C.mine({"caster": "player"}) and C.mine({"owner": P}), "attribution accepts both supported source formats")
	t.ok(not C.mine("enemy") and not C.mine(rock), "attribution rejects non-player origins")
	var damage: float = C.damage(wolf, 12.0, {"source": "player", "element": "earth"})
	t.ok(damage > 0.0 and C.mine(wolf.hit_by), "string spell source survives the entire damage pipeline")
	C.damage(rock, 500.0, {"element": "earth", "heavy": true, "source": P})
	t.ok(rock.armor <= 0 and not rock.parts.crest.visible, "breaking the stone shell removes its mantle")
	C.clear()
	var pooled: Foe = C.spawn("golem", p)
	FoeBody.update(pooled, 0.016, C.time)
	t.ok(pooled.armor > 0 and pooled.parts.crest.visible, "a reused stone guard carries fresh armor")
	C.clear()


func _windows() -> void:
	var fx = C.fx.accents
	var e: Foe = C.spawn("golem", P.pos + Vector3.RIGHT * 4.2)
	e.aggro = true
	e.cd = 0.0
	e.ignore_calm = true
	CombatBeasts.golem_think(e, 0.016)
	t.ok(e.atk != null and e.atk.name == "slam", "the stone guard winds up")
	t.eq(fx.tells._live.size(), 1, "one telegraph per swing")
	for i in 64:
		fx.hit(e.pos, Vector3.RIGHT, 1.2, Color.CORAL)
	t.eq(fx.live, fx._pool.size(), "cosmetic pool stays bounded")
	fx.step(0.65)
	t.eq(fx.live, 0, "all sparks return")
	t.eq(fx.tells._live.size(), 1, "time held on the attack holds its telegraph")
	e.stun(0.65)
	fx.step(0.0)
	t.eq(fx.tells._live.size(), 0, "interrupt immediately clears the warning")
	e.attack("old", 1.0, 1.0, Callable())
	fx.tells.disc(C, e, e.pos, 2.1, Color.WHITE)
	e.attack("new", 1.0, 1.0, Callable())
	fx.step(0.0)
	t.eq(fx.tells._live.size(), 0, "replacement cannot inherit a stale ring")
	var stag: Foe = C.spawn("froststag", P.pos + Vector3.RIGHT * 4.2)
	CombatBeasts.stag_charge(stag)
	t.eq(fx.tells._live.size(), 1, "one continuous charge path")
	stag.step_attack(0.86)
	fx.step(0.0)
	t.eq(fx.tells._live.size(), 0, "charge launch retires the path")
	t.ok(stag.data.charge > 0.0 and stag.data.charge_v.x < -16.0, "charge uses the locked aim")
	C.damage(stag, 105.0, {"element": "fire", "source": P})
	t.ok(stag.ward.hp <= 0 and stag.data.charge == 0.0 and stag.exposed_t > 0, "ward break cancels the active charge")
	t.ok(not stag.ward.shell.mi.visible, "the old shell is hidden in the very same frame")
	var shells := 0
	for mi in fx._pool:
		if mi.visible and mi.mesh == fx._fracture:
			shells += 1
	t.eq(shells, 1, "the whole shattering shell shares one accent slot")
	C.clear()
	t.eq(fx.live, 0, "clearing a fight drains its accent pool")
	var snake: Foe = C.spawn("embersnake", P.pos + Vector3.RIGHT * 3.6)
	snake.ignore_calm = true
	snake.aggro = true
	snake.cd = 0.0
	CombatBeasts.snake_think(snake, 0.016)
	snake.step_attack(0.68)
	t.ok(snake.atk != null and not snake.atk.fired, "last part of the bite is interruptible")
	t.eq(fx.tells._live.size(), 1, "bite sector remains during the snap")
	snake.stun(0.5)
	fx.step(0.0)
	t.eq(fx.tells._live.size(), 0, "cancelled snap has no remaining tell")
	t.eq(C.timer_count(), 0, "a cancelled bite cannot fire on a delayed timer")
	C.clear()
	var beam_foe: Foe = C.spawn("golem", P.pos + Vector3.RIGHT * 3.6)
	var beam = C.beams.start({"caster": beam_foe, "origin": beam_foe.center(), "dir": Vector3.LEFT})
	beam_foe.data["beam"] = beam
	C.beams.stop(beam)
	t.ok(beam_foe.data.get("beam") == null, "ended beam releases the link back to its caster")
	C.clear()


func _debris() -> void:
	var ph = g.sys("physics")
	ph.clear()
	var at: Vector3 = P.pos + Vector3.RIGHT * 7.0
	at.y = C.ground_at(at.x, at.z, at.y + 3.0)
	var D = ph.debris
	D.spawn(at + Vector3(0.86, 0.4, 0), Vector3.ZERO, Vector3.ZERO, 0.11, "stone", Color.GRAY)
	await _ticks(3)
	var chip
	for piece in D.pieces:
		if piece.live:
			chip = piece
			break
	t.ok(chip != null, "a live Jolt chip")
	if chip:
		var x: float = chip.cur.origin.x
		CombatAttacks.shockwave(C, null, at, 4.0, 2.0, {"knock": 8.0})
		await _ticks(6)
		t.ok(chip.cur.origin.x > x + 0.11, "ground shock displaces nearby debris")
	ph.clear()


func _paths() -> void:
	var ph = g.sys("physics")
	ph.clear()
	var at: Vector3 = P.pos + Vector3.UP * 1.55
	var d = ph.debris
	d.spawn(at, Vector3(4, 3, 0), Vector3(1, 2, 0), 0.11, "wood", Color.WHITE, -1, at, &"prop")
	d.spawn(at + Vector3.BACK, Vector3.ZERO, Vector3.ZERO, 0.12, "stone", Color.GRAY)
	await _ticks(18)
	var p
	for piece in d.pieces:
		if piece.live and piece.source == &"prop":
			p = piece
			break
	t.ok(p != null and p.used >= 5, "a moving chip has sampled transforms")
	t.eq(ph.recall(&"crater", at, 0.8), 0, "earth cannot claim wood")
	t.eq(ph.recall(&"prop", at + Vector3.LEFT * 2, 0.8), 0, "restore matches origin, not neighbours")
	t.eq(ph.recall(&"prop", at, 0.8), 1, "only the matching emitter rewinds")
	if p:
		var dist: float = p.cur.origin.distance_to(at)
		t.eq(ph.blast(p.cur.origin, 0.12, 6.0), 0, "Jolt cannot knock a rewinding chip")
		await _ticks(24)
		t.ok(p.live and p.cur.origin.distance_to(at) < 0.84 * dist, "reverse playback approaches the source")
		await _ticks(30)
		t.ok(not p.live, "replay retires on time")
	ph.clear()


func _clock() -> void:
	var craft = g.sys("craft")
	craft.learn("rewind", true)
	var rw = craft.rewind
	var at: Vector3 = P.pos + Vector3.RIGHT * 4.0
	var rec: Dictionary = rw.offer("echo", at, 1.25, 1.7)
	P.mana = P.max_mana
	t.ok(rw.restore_at(at), "a story target starts the watch")
	await _ticks(30)
	t.ok(rw._watch.visible and rw._watch.mesh.get_surface_count() == 1, "watch visible in one surface")
	t.ok(not rw.restore_at(at), "no double rewind")
	await _ticks(132)
	t.ok(not rw.running and not rw._watch.visible and not rw._warp.visible, "afterglow and distortion retire")
	rw.withdraw(rec)
