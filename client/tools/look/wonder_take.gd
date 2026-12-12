extends "res://tools/trailer/shot.gd"
## Short travelling shots through the same regions as tools/look/wonders.json.
## Entries are eye in, eye out, target in, target out, field of view and hour.
const SHOTS := {
	"ridge": [Vector3(-81,132,-381), Vector3(29,162,-437), Vector3(32,163,-791), Vector3(75,176,-795), 45.0, 10.4],
	"bay": [Vector3(1281,158,-1205), Vector3(1180,147,-1217), Vector3(927,91,-1000), Vector3(944,93,-997), 50.0, 10.6],
	"isle": [Vector3(1117,168,-996), Vector3(1144,183,-986), Vector3(1109,158,-924), Vector3(1110,163,-925), 47.0, 14.95],
	"table": [Vector3(1702,127,-676), Vector3(1651,111,-592), Vector3(1322,67,-576), Vector3(1356,71,-571), 42.0, 9.83],
	"arch": [Vector3(-795,13,669), Vector3(-808,22,650), Vector3(-862,19,639), Vector3(-860,21,638), 47.0, 14.45],
	"tree": [Vector3(1699,42,-265), Vector3(1662,41,-247), Vector3(1640,47,-318), Vector3(1640,48,-318), 39.0, 10.55],
}
var path: Array


func _init() -> void:
	seconds = 3.5
	handles = 0.0
	preroll = 1.65
	dialogue = false
	args = {"quality": "high", "god": "1"}


func setup(R) -> void:
	path = SHOTS.get(str(G.params.get("wonder-view", "ridge")), SHOTS.ridge)
	var start: Vector3 = path[0]
	var aim: Vector3 = (path[2] - start).normalized()
	await R.place(Vector3(start.x - aim.x * 17, 0, start.z - aim.z * 17), atan2(aim.x, aim.z))
	R.weather({"cover": 0.21, "rain": 0.0, "wind": 0.48})
	R.sky._hold_h = float(path[5])
	R.sky.set_hour(R.sky._hold_h)
	R.settle(start)
	await R.frames(14)


func camera(_R, t: float):
	if path.is_empty():
		return null
	var f := clampf(t / seconds, 0.0, 1.0)
	var u := lerpf(f, smoothstep(0.0,1.0,f), 0.4)
	return view(path[0].lerp(path[1],u),path[2].lerp(path[3],u),path[4])
