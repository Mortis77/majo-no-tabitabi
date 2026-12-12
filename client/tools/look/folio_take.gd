extends "res://tools/trailer/shot.gd"
## Five real-time scenes, each starts with a clean field. Set --folio=0..4.
const Book := preload("res://systems/spells/book.gd")
const MUSIC := [
	[[0.05,"charm"],[0.48,"charm"],[0.93,"charm"],[1.65,"fire"],[2.75,"water"],[3.73,"ice"],[4.9,"wind"],[5.93,"thunder"]],
	[[0.05,"earth"],[1.36,"ice","big"],[2.9,"fire","big"],[4.32,"earth","big"]],
	[[0.04,"wind","big"],[1.42,"water","big"],[2.97,"thunder","big"],[5.6,"moon","big"]],
	[[0.05,"guard"],[1.04,"shikigami"],[2.22,"sun"],[3.44,"sun","big"],[5.08,"kinkan"]],
	[[0.1,"moon"],[1.45,"moon"]]
]
var page := 0
var i := 0
var due := INF
var src := Vector3.ZERO
var at := Vector3.ZERO
var S
var hold := {}
var off := INF
var crate: RigidBody3D
var second: RigidBody3D
var broken := Vector3.INF
var restored := false
var foe

func _init() -> void:
	page = clampi(int(G.params.get("folio","0")),0,4)
	seconds = [7.35,7.35,7.6,8.55,5.65][page]
	handles = 0.0
	preroll = 0.6
	hud = false
	dialogue = false
	args = {"quality":"high","hour":"16","god":"1"}

func setup(R) -> void:
	await R.story("apprentice", "invitation")
	G.mode = "play"
	await R.place(Vector3(-455.0, 0, 150.0), PI / 2.0)
	R.weather({"cover":0.2,"rain":0.0})
	R.sky._hold_h = [16.7,14.5,17.7,18.0,17.4][page]
	R.sky.set_hour(R.sky._hold_h)
	src = R.P.pos
	S = G.sys("spells")
	if page == 0:
		var combat = G.sys("combat")
		combat.camps_enabled = false
		combat.story_calm = false
		var q := src + Vector3(7.36,0,0.05)
		q.y = R.ground(q.x,q.z)
		foe = combat.spawn("wolf",q,{"aggro":true,"persistent":true,"hp":170.0})
		foe.ignore_calm = true
		foe.held = true
		foe.yaw = -PI/2
	if page == 4:
		var q := src + Vector3(4.1,0,0)
		q.y = R.ground(q.x,q.z) + 0.68
		crate = G.sys("craft").spawn("crate",q)
		q.z += 1.42
		q.y = R.ground(q.x,q.z) + 0.64
		second = G.sys("craft").spawn("crate",q)
	await R.frames(14)

func drive(R, t: float) -> void:
	R.steer(PI / 2.0)
	if t >= off:
		hold.stop.call()
		hold = {}
		off = INF
	if page == 4 and t > 2.32:
		# A nearby broken crate is the real rewind target, unaffected by
		# the physics trajectory of the first one.
		if t >= 2.68 and not broken.is_finite() and is_instance_valid(second):
			broken = second.global_position
			second.break_apart({"by":"folio"})
		if t >= 3.28 and not restored and broken.is_finite():
			R.P.mana = R.P.max_mana
			restored = true
			R.note("rewind accepted %s" % G.sys("craft").rewind.restore_at(broken))
	if i == MUSIC[page].size():
		return
	var cue: Array = MUSIC[page][i]
	if t < cue[0]:
		return
	var id: String = cue[1]
	var form := "big" if cue.size() > 2 else "small"
	if due == INF:
		at = src + Vector3(11.0,0,0)
		if page == 1:
			at.z = src.z + [-5.5,-1.0,1.9,4.0][i]
		at.y = R.ground(at.x,at.z) + (0.04 if page == 0 else 0.62)
		if page == 4 and i == 0:
			at = crate.global_position
		if page == 0 and foe != null and not foe.dead:
			at = foe.head_pos(0.57)
			R.note("target hp %.1f" % foe.hp)
		var spec: Dictionary = Book.BOOK[id]
		var plan: Dictionary = S._plan(id,form,spec,spec[form])
		var opt := {"face":at}
		if plan.has("from"):
			opt["from"] = plan.from
		R.P.play_action(plan.anim,opt)
		due = t + plan.delay
	if t >= due:
		var target: Variant = crate if page == 4 and i == 0 else null
		if page == 0 and foe != null and not foe.dead:
			target = foe
			if id == "fire":
				foe.held = false
				foe.cd = 4.6
		var h: Dictionary = S.cast(id,form,{"caster":"player","team":"player","target":target,
				"point":at,"dir":(at-S.hand_pos()).normalized()})
		if id == "guard" or id == "sun" and form == "big":
			hold = h
			off = t + (0.72 if id == "guard" else 1.04)
		R.note("release %s / %s at %.3f failed %s" % [id,form,t,h.get("failed",false)])
		i += 1
		due = INF

func camera(_rig,t:float):
	if page == 4:
		var a := smoothstep(1.5,4.6,t)
		return view(src+Vector3(-0.4+a*3.45,1.73+a,4.42-a*0.54),src+Vector3(2.12+a*1.82,0.9,1.41*a),49)
	if page == 0:
		var a := smoothstep(0.35, 3.2, t)
		return view(src+Vector3(-1.5-1.57*a,1.93+0.74*a,4.65+1.08*a), src+Vector3(2.83+0.76*a,1.04,0), 45.0+7.5*a)
	if page == 3:
		var a := smoothstep(1.3,6.2,t)
		return view(src+Vector3(2.2-a*7.3,1.45+a*3.1,3.05+a*6.71),src+Vector3(0.4+6.5*a,1.15+2.3*a,0),48+14*a)
	return view(src+Vector3(-3.4-1.5*t/7,3.04+t*0.44,6.5+2.0*sin(t*0.45)),src+Vector3(5.7,2.1+t*0.25,0),59.0)
