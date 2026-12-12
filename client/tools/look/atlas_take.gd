extends "res://tools/trailer/shot.gd"
## Short travelling shots through the same regions as tools/look/atlas.json.
## Entries are eye in, eye out, target in, target out, field of view and hour.
const SHOTS := {
	"lane": [Vector3(2206.8,20.35,37.6), Vector3(2212,20.45,34.9), Vector3(2224,23.6,26), Vector3(2225,23.4,25.2), 54.0, 15.0],
	"road": [Vector3(1180,21.06,-138), Vector3(1171.2,22.1,-139), Vector3(1124,27.13,-148), Vector3(1124,27.54,-147), 52.0, 11.35],
	"farm": [Vector3(1004,19.31,-464), Vector3(998,19.6,-466), Vector3(996,20.88,-480), Vector3(996,21.13,-480), 54.0, 15.4],
	"fly": [Vector3(-1300,126.28,336), Vector3(-1370,89,234), Vector3(-1440,37.9,214), Vector3(-1504,40.0,190), 52.0, 11.35],
	"crag": [Vector3(-275,90.74,-727), Vector3(-294,96,-721), Vector3(-300,100,-760), Vector3(-300,101,-760), 55.0, 11.35],
	"pond": [Vector3(-1106,37.14,325), Vector3(-1101,37.48,330), Vector3(-1100,36.52,320), Vector3(-1100,36.85,320), 58.0, 11.35],
	"arch": [Vector3(-795,13,669), Vector3(-808,22,650), Vector3(-862,19,639), Vector3(-860,21,638), 47.0, 14.45],
}
var path: Array


func _init() -> void:
	seconds = 3.5
	handles = 0.0
	preroll = 1.65
	dialogue = false
	args = {"quality": "high", "god": "1"}


func setup(R) -> void:
	path = SHOTS.get(str(G.params.get("atlas-view", "lane")), SHOTS.lane)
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
