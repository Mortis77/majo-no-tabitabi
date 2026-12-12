extends "res://tools/trailer/shot.gd"
## Reproducible views of the three settlements. All camera positions
## are relative to the existing story anchors.
const CAPITAL := Vector3(-2160, 0, -520)
const HOME := Vector3(2220, 0, 50)
const CROWN := Vector3(-1250, 0, 420)
const VIEWS := {
	"sky": [CAPITAL, Vector3(-131, 281, 570), Vector3(-42, 259, 534), Vector3(95, 55, -98), 42.0, 15.3],
	"plan": [CAPITAL, Vector3(122, 781, -70), Vector3(122, 753, -69), Vector3(122, 25, -110), 43.0, 11.2],
	"east": [CAPITAL, Vector3(490, 101, 54), Vector3(461, 92, 41), Vector3(329, 39, -108), 54.0, 15.45],
	"north": [CAPITAL, Vector3(-163, 134, -203), Vector3(-146, 123, -217), Vector3(2, 53, -287), 52.0, 16.2],
	"gate": [CAPITAL, Vector3(1, 35, 57), Vector3(0, 32.2, 38), Vector3(-2, 38, -4), 54.0, 12.6],
	"market": [CAPITAL, Vector3(-3, 31.8, 16), Vector3(-2, 32.2, 8), Vector3(-5, 34.5, -2), 56.0, 14.2],
	"walk": [CAPITAL, Vector3(365.67, 32.19, -20), Vector3(366.2, 32.26, -33), Vector3(366, 35, -70), 58.0, 15.1],
	"court": [CAPITAL, Vector3(373, 32.78, -74), Vector3(367.4, 33.28, -78), Vector3(362, 32.95, -94), 59.0, 13.35],
	"dusk": [CAPITAL, Vector3(364.6, 32.47, -10), Vector3(366.5, 32.46, -21), Vector3(368, 34, -42), 62.0, 19.34],
	"bridge": [CAPITAL, Vector3(97, 55, 151), Vector3(125, 47, 136), Vector3(195, 34, 44), 54.0, 15.12],
	"shop": [CAPITAL, Vector3(370.2, 31.74, -39), Vector3(368.2, 31.83, -31), Vector3(359, 32.1, -28), 59.0, 16.65],
	"clock": [HOME, Vector3(-18, 49.5, 72), Vector3(-10, 46, 66), Vector3(19, 35, -71), 52.0, 14.2],
	"port": [CROWN, Vector3(5, 82, -128), Vector3(1, 75, -110), Vector3(1, 48, 3), 57.0, 11.25],
	"lantern": [CAPITAL, Vector3(365, 32.35, -42), Vector3(366, 32.6, -56), Vector3(365, 34, -88), 58.0, 17.63],
	"home": [HOME, Vector3(-81, 117, 153), Vector3(-62, 100, 141), Vector3(26, 24, 12), 48.0, 15.5],
	"crown": [CROWN, Vector3(92, 137, -108), Vector3(85, 128, -95), Vector3(0, 56, 42), 51.0, 14.35],
}
var row: Array
var shot_name: String


func _init() -> void:
	shot_name = str(G.params.get("city-view", "sky"))
	row = VIEWS.get(shot_name, VIEWS.sky)
	seconds = float(G.params.get("city-seconds", "3"))
	handles = 0.0
	preroll = 0.8
	dialogue = false
	args = {"quality": str(G.params.get("quality", "high")), "god": "1"}


func setup(R) -> void:
	var start: Vector3 = row[0] + row[1]
	var dir: Vector3 = (row[3] - row[1]).normalized()
	var p := start - dir * 18.0
	if row[1].y > 95.0:
		p = row[0] + row[3]
		p.y = 0.0
	await R.place(p, atan2(dir.x, dir.z))
	R.weather({"cover": 0.18, "rain": 0.0, "wind": 0.38})
	R.sky._hold_h = float(G.params.get("city-hour", row[5]))
	R.sky.set_hour(R.sky._hold_h)
	var life = G.sys("life")
	if life and life.modules.has("city") and row[0] == CAPITAL:
		await life.modules.city.load_now()
	if life and life.modules.has("folk") and row[0] == HOME:
		await life.modules.folk.load_now()
	R.settle(start)
	await R.frames(16)


func camera(_R, t: float):
	var u := clampf(t / 3.0, 0, 1)
	return view(row[0] + row[1].lerp(row[2], u), row[0] + row[3], row[4])
