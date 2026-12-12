extends "res://tools/trailer/shot.gd"
## Approach the same wind road on foot or by broom. Scripted inputs,
## terrain and flight controls, including the normal boost and climb.
## --fork=3 --leg=post|crossing|sail
var leg: Dictionary
var stage := ""
var heading := 0.0
var high := 0.0
var delta := Vector3.ZERO
var dest := Vector3.ZERO
var logged := false


func _init() -> void:
	stage = str(G.params.get("leg","post"))
	seconds = 4.35 if stage == "post" else 5.2
	handles = 0
	preroll = 0.5
	dialogue = false
	hud = false
	args = {"quality":"high", "god":"1", "broom":"1", "hour":"15.5"}


func setup(R) -> void:
	await R.story("apprentice","invitation")
	G.mode = "play"
	R.weather({"cover":0.17,"rain":0.0,"wind":0.45})
	var world = G.sys("wilds")
	leg = world.roads.legs[int(G.params.get("fork","3"))]
	var path: PackedVector2Array = leg.path
	var d := (path[1] - path[0]).normalized()
	delta = Vector3(d.x,0,d.y)
	var start: Vector3 = leg.entry
	if stage == "post":
		start += delta.cross(Vector3.UP) * 2.2 - delta * 11.5
		start.y = 0.0
	else:
		dest = leg.sail
		if stage == "crossing":
			dest = leg.flock
		delta = (dest - start).slide(Vector3.UP).normalized()
		start = dest - delta * 146.0 + delta.cross(Vector3.UP) * 1.1
		high = maxf(R.ground(start.x,start.z)+15.0,dest.y+5.6)
		start.y = high
	heading = atan2(delta.x,delta.z)
	await R.place(start,heading)
	if stage != "post":
		await R.mount(20.0)
		R.P.mana = R.P.max_mana
	R.note("start %s sight %s" % [R.P.pos,leg.id])


func drive(R,t: float) -> void:
	if stage == "post":
		R.steer(heading)
		R.move(0,1 if t < 2.05 else 0)
	else:
		R.P.mana = R.P.max_mana
		R.move(0,1)
		R.hold("sprint", t >= 0.31 and t < 3.87)
		var goal := lerpf(high, dest.y+1.75, smoothstep(0,4.8,t))
		R.steer(heading,-0.2 + clampf((goal - R.P.pos.y)*0.073,-0.27,0.24))
	if not logged and t > seconds - 0.15:
		logged = true
		R.note("finish %s mounted %s" % [R.P.pos,R.P.on_broom])


func camera(R,t: float):
	var p: Vector3 = R.P.pos
	var side := delta.cross(Vector3.UP)
	var a := smoothstep(0.0, seconds, t)
	if stage == "post":
		return view(p - delta*4.4 + side*(1.59-a*1.8) + Vector3.UP*1.56,
			p.lerp(leg.entry,0.66) + delta * 2.6 + Vector3.UP*(1.65+1.01*a), 54)
	return view(p - delta*(5.9-1.2*a) + side*(1.85 + 0.7*a) + Vector3.UP*(1.26+0.62*a),
		p + delta * 17.0 + Vector3.DOWN*(1.1+1.5*a) - side*1.3, 57+3*a)
