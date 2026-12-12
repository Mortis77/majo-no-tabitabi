class_name CombatFalls
extends RefCounted
## How a defeated foe goes down, by its kind (look and physics only: the kill, its drops, events and counts are
## combat.kill's, unchanged). Nothing gory: bodies tumble and fade into light, the rest come apart into what they are.
##   beasts (wolves, stags, moths, snakes): the body becomes a Jolt rigid body (a box of its size, kept upright: the
##     death clip lays it down), thrown by the killing blow (mass-scaled like knockback), spinning; it lands, bounces,
##     slides, stops against walls and props, knocks the loose debris about, settles, then shrinks away into motes
##   the golem: breaks into its stones (debris-pool bodies from its own body volume) that tumble, bounce and rest
##   paper sprites: a flurry of fluttering pages · mud: clods thrown out (debris-pool bodies) · wisps: embers and smoke
## combat.kill hands a taken foe over (it is not in C.dying); its node goes back to the pool within 3 s (dispose).
## Capped per quality tier (data/quality.json foe_falls: low 0 = the old shrink, med 3, high 6, ultra 8 bodies).
##
## API: take(e, by) -> bool · step(dt) · clear() · stats() · free_all()

const LAYER := 4                # the debris layer: never blocks her, never caught by her rays (physics/debris.gd)
const MASK := 1 | 4 | 16        # the land and solid world, debris, craft parts
const LIFE := 2.9               # s: a body is gone (back in the pool) by then
const REST_V := 0.35            # m/s: slower than this counts as settled
const FADE := 0.55              # s the shrink into motes takes
const STONE := [Color(0.55, 0.53, 0.5), Color(0.47, 0.44, 0.4), Color(0.62, 0.6, 0.56)]
const MUD := [Color(0.42, 0.31, 0.21), Color(0.36, 0.26, 0.18), Color(0.5, 0.38, 0.26)]

var C
var cap := 6
var live: Array = []            # {e, rid, t, hh, rest_t, fade_t, ns}
var _free: Array[RID] = []      # bodies made and idle
var _all: Array[RID] = []
var _shapes: Dictionary = {}    # foe key -> box shape RID
var stats_d := {"bodies": 0, "stones": 0, "clods": 0, "pages": 0, "fallback": 0}


func _init(c) -> void:
	C = c
	var qd: Dictionary = G.quality if G.quality is Dictionary else {}
	cap = int(qd.get("foe_falls", 6))
	if G.params.has("foe-falls"):
		cap = int(G.params["foe-falls"])


func _space() -> RID:
	var ph = G.sys("physics")
	if ph == null or ph.get("debris") == null:
		return RID()
	return ph.debris.space


## Take a foe combat.kill has just killed: true = it goes down here (do not add it to C.dying).
func take(e: Foe, by: String) -> bool:
	if e == null or e.node == null or e.data.get("_external", false) or e.actor != null:
		return false
	if by == "self" or by == "split" or by == "caught" or by == "water":
		return false
	if cap <= 0:
		stats_d.fallback += 1
		return false
	var at := e.center()
	match e.material:
		"stone":
			return _stones(e, at)
		"paper":
			return _pages(e, at)
		"flame":
			return _embers(e, at)
	if e.def.get("body") == "mud":
		return _clods(e, at)
	if e.material == "flesh" and e.anim_player != null:
		return _corpse(e)
	return false


# ---- beasts: a body that tumbles and settles ------------------------------------------------------------------------

func _corpse(e: Foe) -> bool:
	var sp := _space()
	if not sp.is_valid():
		return false
	var n := e.node
	if _free.is_empty() and _all.size() >= cap:
		# every body is down already: hurry the oldest along; this one goes the old way
		for f in live:
			if f.rid.is_valid() and float(f.fade_t) < 0.0:
				f.fade_t = 0.0
				break
		stats_d.fallback += 1
		return false
	var rid := _body()
	if not rid.is_valid():
		return false
	var key := FoeBody.key_of(e)
	var k := float(e.data.get("scale_k", 1.0))
	var r := maxf(0.2, e.radius) * k
	var h := maxf(0.3, e.height) * k
	var hh := h * 0.32
	if not _shapes.has(key):
		var sh := PhysicsServer3D.box_shape_create()
		# long along the body (its local z), a little narrower than its reach, half its height
		PhysicsServer3D.shape_set_data(sh, Vector3(r * 0.62, hh, r * 1.05))
		_shapes[key] = sh
	PhysicsServer3D.body_clear_shapes(rid)
	PhysicsServer3D.body_add_shape(rid, _shapes[key])
	var ph = G.sys("physics")
	var mass: float = ph.foe_mass(e.radius, e.height) if ph else 60.0
	PhysicsServer3D.body_set_param(rid, PhysicsServer3D.BODY_PARAM_MASS, mass)
	PhysicsServer3D.body_set_param(rid, PhysicsServer3D.BODY_PARAM_FRICTION, 0.85)
	PhysicsServer3D.body_set_param(rid, PhysicsServer3D.BODY_PARAM_BOUNCE, 0.28)
	PhysicsServer3D.body_set_param(rid, PhysicsServer3D.BODY_PARAM_LINEAR_DAMP, 0.08)
	PhysicsServer3D.body_set_param(rid, PhysicsServer3D.BODY_PARAM_ANGULAR_DAMP, 1.6)
	# the throw: the killing blow's push (or away from her), as much speed as knockback gives this mass, and up
	var blow = e.data.get("_blow")
	var dir := Vector3.ZERO
	var dmg := 20.0
	if blow is Array and blow.size() == 2:
		dir = blow[0]
		dmg = float(blow[1])
	if dir.length_squared() < 1e-4:
		var pp: Vector3 = C.player_pos()
		dir = Vector3(e.pos.x - pp.x, 0.0, e.pos.z - pp.z)
		dir = dir.normalized() if dir.length_squared() > 1e-4 else -Vector3(sin(e.yaw), 0.0, cos(e.yaw))
	var kb := clampf(4.5 + dmg * 0.05, 4.5, 9.5)
	if ph and ph.has_method("knock_dv"):
		kb = ph.knock_dv(kb, e.radius, e.height)
	var v := dir * kb + Vector3(e.vel.x, 0.0, e.vel.z) * 0.5
	v.y = (0.0 if e.fly else 3.4 + minf(2.0, dmg * 0.02)) + maxf(0.0, e.vel.y * 0.5)
	var spin := (4.0 + float(e.id % 5)) * (1.0 if e.id % 2 == 0 else -1.0)
	var b := Basis(Vector3.UP, e.yaw)
	var c := Vector3(e.pos.x, e.pos.y + hh + 0.02, e.pos.z)
	PhysicsServer3D.body_set_space(rid, sp)
	PhysicsServer3D.body_set_state(rid, PhysicsServer3D.BODY_STATE_TRANSFORM, Transform3D(b, c))
	PhysicsServer3D.body_set_state(rid, PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY, v)
	PhysicsServer3D.body_set_state(rid, PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY, Vector3(0.0, spin, 0.0))
	PhysicsServer3D.body_set_state(rid, PhysicsServer3D.BODY_STATE_SLEEPING, false)
	n.rotation = Vector3(0.0, e.yaw, 0.0)
	live.append({"e": e, "rid": rid, "t": 0.0, "hh": hh, "rest_t": 0.0, "fade_t": -1.0, "ns": n.scale.x, "lean": Vector2.ZERO,
		"landed": false})
	stats_d.bodies += 1
	return true


func _body() -> RID:
	if not _free.is_empty():
		return _free.pop_back()
	if _all.size() >= cap:
		return RID()
	var rid := PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(rid, PhysicsServer3D.BODY_MODE_RIGID)
	PhysicsServer3D.body_set_collision_layer(rid, LAYER)
	PhysicsServer3D.body_set_collision_mask(rid, MASK)
	PhysicsServer3D.body_set_enable_continuous_collision_detection(rid, true)
	PhysicsServer3D.body_set_axis_lock(rid, PhysicsServer3D.BODY_AXIS_ANGULAR_X, true)
	PhysicsServer3D.body_set_axis_lock(rid, PhysicsServer3D.BODY_AXIS_ANGULAR_Z, true)
	PhysicsServer3D.body_set_param(rid, PhysicsServer3D.BODY_PARAM_GRAVITY_SCALE, 22.0 / 9.8)    # the game's gravity
	_all.append(rid)
	return rid


func _park(rid: RID) -> void:
	if not rid.is_valid():
		return
	PhysicsServer3D.body_set_space(rid, RID())
	_free.append(rid)


# ---- the golem: its stones ------------------------------------------------------------------------------------------

func _stones(e: Foe, at: Vector3) -> bool:
	var ph = G.sys("physics")
	var D = ph.debris if ph else null
	var big := clampf(e.height / 2.6, 0.5, 1.6) * float(e.data.get("scale_k", 1.0))
	C.fx.burst("shatter_rock", at, {"scale": 1.3 * big})
	C.fx.burst("dust_ring", Vector3(e.pos.x, e.pos.y + 0.1, e.pos.z), {"scale": 1.4 * big})
	var made := 0
	if D and D.space.is_valid():
		var rng: RandomNumberGenerator = D.rng()
		var blow = e.data.get("_blow")
		var push: Vector3 = blow[0] if blow is Array and blow.size() == 2 else Vector3.ZERO
		var n := clampi(cap * 2, 4, 14)
		for i in n:
			# from the body's volume: a column of stones, the big ones low
			var hk := (float(i) + rng.randf()) / float(n)
			var a := rng.randf() * TAU
			var rr := e.radius * 0.6 * sqrt(rng.randf())
			var p := Vector3(e.pos.x + cos(a) * rr, e.pos.y + 0.25 + hk * e.height * 0.9, e.pos.z + sin(a) * rr)
			var r := lerpf(0.36, 0.17, hk) * big * rng.randf_range(0.8, 1.2)
			var out := Vector3(cos(a), 0.0, sin(a))
			var v := out * rng.randf_range(1.0, 3.2) + push * 1.6 + Vector3(0.0, rng.randf_range(0.5, 3.0) * hk, 0.0)
			var w := Vector3(rng.randf() - 0.5, rng.randf() - 0.5, rng.randf() - 0.5) * rng.randf_range(4.0, 10.0)
			var col: Color = STONE[i % STONE.size()].lerp(Color.BLACK, rng.randf() * 0.15)
			if D.spawn(p, v, w, r, "slate" if i % 4 == 1 else "stone", col.srgb_to_linear()):
				made += 1
	stats_d.stones += made
	# the body is gone at once: what lies there now is its stones
	e.dissolve_t = 0.0
	e.dissolve_dur = 0.06
	_hold(e, 0.06)
	return true


# ---- paper: pages ---------------------------------------------------------------------------------------------------

func _pages(e: Foe, at: Vector3) -> bool:
	C.fx.burst("pages", at, {"scale": 1.3})
	stats_d.pages += 1
	_hold(e, 0.22)
	return true


# ---- mud: clods -----------------------------------------------------------------------------------------------------

func _clods(e: Foe, at: Vector3) -> bool:
	var ph = G.sys("physics")
	var k := clampf(e.radius / 0.62, 0.5, 1.6)
	C.fx.burst("dust", Vector3(e.pos.x, e.pos.y + 0.1, e.pos.z), {"scale": 1.2 * k})
	var made := 0
	if ph and ph.has_method("throw_earth"):
		made = ph.throw_earth(Vector3(e.pos.x, e.pos.y + e.height * 0.45, e.pos.z), clampi(cap + 2, 4, 10),
			{"speed": 3.6 * k, "up": 4.2, "stones": 0.0, "sods": 0.0, "size": 1.35 * k, "spread": e.radius * 0.6, "soil": MUD})
	stats_d.clods += made
	# the mud slumps: flattened in a quarter second
	_hold(e, 0.28)
	e.data["_slump"] = true
	return true


# ---- wisps: embers --------------------------------------------------------------------------------------------------

func _embers(e: Foe, at: Vector3) -> bool:
	C.fx.burst("embers", at, {"scale": 1.4})
	C.fx.burst("smoke", at, {"scale": 0.7})
	_hold(e, 0.2)
	return true


## A quick fade for the kinds that come apart (stones, pages, clods, embers): the node shrinks away in `dur` s.
func _hold(e: Foe, dur: float) -> void:
	e.dissolve_t = 0.0
	e.dissolve_dur = dur
	live.append({"e": e, "rid": RID(), "t": 0.0, "hh": 0.0, "rest_t": 0.0, "fade_t": -1.0, "ns": 1.0, "lean": Vector2.ZERO,
		"landed": true, "quick": dur})


# ---- per frame ------------------------------------------------------------------------------------------------------

func step(dt: float) -> void:
	for i in range(live.size() - 1, -1, -1):
		var f: Dictionary = live[i]
		var e: Foe = f.e
		f.t = float(f.t) + dt
		if f.has("quick"):
			FoeBody.update(e, dt, C.time)
			if e.data.get("_slump", false) and e.body and e.node:
				# mud slumps flat and spreads instead of shrinking
				var kk := clampf(e.dissolve_t / maxf(0.01, e.dissolve_dur), 0.0, 1.0)
				var bs := float(e.node.get_meta("base_scale", 1.0)) * float(e.data.get("scale_k", 1.0))
				e.body.scale = Vector3(1.0 + kk * 0.6, maxf(0.001, 1.0 - kk), 1.0 + kk * 0.6) * bs
			if e.dissolve_t >= e.dissolve_dur:
				_end(i)
			continue
		_follow(f, e, dt)
		if float(f.fade_t) >= 0.0:
			f.fade_t = float(f.fade_t) + dt
			var k := clampf(float(f.fade_t) / FADE, 0.0, 1.0)
			if e.body:
				var base := float(e.node.get_meta("base_scale", 1.0)) * float(e.data.get("scale_k", 1.0))
				e.body.scale = Vector3.ONE * maxf(0.001, base * (1.0 - k * k))
			if k >= 1.0:
				_end(i)
			continue
		var v: Vector3 = PhysicsServer3D.body_get_state(f.rid, PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY)
		var resting := v.length() < REST_V or bool(PhysicsServer3D.body_get_state(f.rid, PhysicsServer3D.BODY_STATE_SLEEPING))
		f.rest_t = float(f.rest_t) + dt if resting and float(f.t) > 0.3 else 0.0
		if float(f.rest_t) > 0.3 or float(f.t) > LIFE - FADE:
			f.fade_t = 0.0
			C.fx.burst("purify", e.center(), {"scale": clampf(0.5 + e.radius * 0.6, 0.5, 1.6), "color": e.def.get("dissolve", "purify")})


## The node rides its body: feet under the box, the yaw from the body, a lean with the flight.
func _follow(f: Dictionary, e: Foe, dt: float) -> void:
	var n := e.node
	if n == null or not f.rid.is_valid():
		return
	var xf: Transform3D = PhysicsServer3D.body_get_state(f.rid, PhysicsServer3D.BODY_STATE_TRANSFORM)
	var v: Vector3 = PhysicsServer3D.body_get_state(f.rid, PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY)
	var b := xf.basis.orthonormalized()
	var feet := xf.origin - b.y * float(f.hh)
	# lean into the flight, ease back upright as it slows
	var lt := Vector2(v.x, v.z) * 0.06
	if lt.length() > 0.5:
		lt = lt.normalized() * 0.5
	var l: Vector2 = f.lean
	l = l.lerp(lt, 1.0 - exp(-10.0 * dt))
	f.lean = l
	var tilt := Basis.IDENTITY
	if l.length_squared() > 1e-6:
		tilt = Basis(Vector3(l.y, 0.0, -l.x).normalized(), l.length())
	n.global_transform = Transform3D((tilt * b).scaled(Vector3.ONE * float(f.ns)), feet)
	# the clip bookkeeping the dying loop did (the death clip runs out on its own)
	if e.anim_player:
		e.anim_player.speed_scale = 1.0
	# a landing kicks dust
	if not f.landed and float(f.t) > 0.12 and v.y > -0.5 and absf(v.y) < 2.0:
		f.landed = true
		FoeBody.dust_at(e, feet, 0.6)
	elif f.landed and Vector2(v.x, v.z).length() > 2.5 and int(float(f.t) * 30.0) % 3 == 0:
		FoeBody.dust_at(e, feet, 0.4)
	if e.flash_t > 0.0:
		e.flash_t -= dt
		if e.flash_t <= 0.0:
			FoeBody.overlay_off(e)


func _end(i: int) -> void:
	var f: Dictionary = live[i]
	live.remove_at(i)
	_park(f.rid)
	var e: Foe = f.e
	e.dispose()


# ---- humanoids (combat's dying loop) ---------------------------------------------------------------------------------

## A defeated rogue is carried on by the killing blow while the death clip plays: it slides back over the ground and
## slows (or drops from its broom height), instead of freezing where it stood.
static func slide(C, e: Foe, dt: float) -> void:
	if e.data.get("_external", false):
		return
	var v = e.data.get("_sv")
	if v == null:
		v = Vector3.ZERO
		var b = e.data.get("_slide")
		if b is Array and b.size() == 2:
			var d: Vector3 = b[0]
			v = d * clampf(3.0 + float(b[1]) * 0.04, 3.0, 6.0)
		v += Vector3(e.vel.x, 0.0, e.vel.z) * 0.5
	var gy: float = C.ground_at(e.pos.x, e.pos.z, e.pos.y + 0.6)
	var air: bool = e.pos.y > gy + 0.05
	var vv: Vector3 = v
	if air:
		vv.y -= 22.0 * dt
	vv.x *= exp(-(0.8 if air else 4.5) * dt)
	vv.z *= exp(-(0.8 if air else 4.5) * dt)
	var nx: float = e.pos.x + vv.x * dt
	var nz: float = e.pos.z + vv.z * dt
	if C.has_method("wall_hit") and Vector2(vv.x, vv.z).length() > 0.5:
		var sv := Vector3(vv.x, 0.0, vv.z) * dt
		if C.wall_hit(Vector3(e.pos.x, e.pos.y + 0.8, e.pos.z), sv + sv.normalized() * e.radius) != Vector3.ZERO:
			nx = e.pos.x
			nz = e.pos.z
			vv.x = 0.0
			vv.z = 0.0
	e.pos.x = nx
	e.pos.z = nz
	var ny: float = e.pos.y + vv.y * dt
	var g2: float = C.ground_at(nx, nz, ny + 0.6)
	if ny <= g2:
		ny = g2
		if vv.y < -4.0:
			FoeBody.dust_at(e, Vector3(nx, g2 + 0.05, nz), 0.8)
		vv.y = 0.0
	e.pos.y = ny
	e.data["_sv"] = vv
	if not air and Vector2(vv.x, vv.z).length() > 2.0 and int(C.frame) % 5 == 0:
		FoeBody.dust_at(e, Vector3(nx, g2 + 0.05, nz), 0.35)


## Its last 0.55 s: it shrinks to the ground in a rise of motes (was: gone at once in a burst).
static func fade_actor(C, e: Foe) -> void:
	var n := e.node
	if n == null or e.data.get("_external", false) or e._die_t >= 0.55:
		return
	if not e.data.get("_soft", false):
		e.data["_soft"] = true
		e.data["_ns"] = n.scale.x
		C.fx.burst("purify", e.center(), {"scale": 1.0})
	var k := clampf(1.0 - e._die_t / 0.55, 0.0, 1.0)
	n.scale = Vector3.ONE * maxf(0.001, float(e.data.get("_ns", 1.0)) * (1.0 - k * k))
	if k >= 1.0:
		n.visible = false


## Everything down now (scene changes, tests): bodies parked, nodes back in the pool.
func clear() -> void:
	for i in range(live.size() - 1, -1, -1):
		_end(i)


func stats() -> Dictionary:
	var d := stats_d.duplicate()
	d["live"] = live.size()
	d["made"] = _all.size()
	d["cap"] = cap
	return d


func free_all() -> void:
	clear()
	for rid in _all:
		PhysicsServer3D.free_rid(rid)
	_all.clear()
	_free.clear()
	for k in _shapes:
		PhysicsServer3D.free_rid(_shapes[k])
	_shapes.clear()
