extends "res://tools/trailer/shot.gd"
## Landing page. Follow the actual broom off the east coast at first light.
## Shoot at 60 Hz. The extra 36 frames overlap the opening for a forward-only loop.

const START := Vector3(2480.0, 0.53, -304.0)
const HEADING := 1.77
const PERIOD := 10.0


func _init() -> void:
	seconds = PERIOD + 0.6
	handles = 0.0
	preroll = 2.4
	dialogue = false
	args = {"quality": "ultra", "hour": "6.48", "god": "1", "outfit": "elaina", "broom": "1", "season": "off"}


func setup(r) -> void:
	r.weather({"cover": 0.30, "rain": 0.0, "wind": 0.37})
	await r.place(START, HEADING)
	await r.mount(15.0)


func drive(r, t: float) -> void:
	var phase := TAU * t / PERIOD
	r.P.mana = r.P.max_mana
	r.move(0.0, 1.0)
	var height := 0.53 - 0.065 * cos(2.0 * phase) + 0.06 * sin(phase)
	r.steer(HEADING + 0.13 * sin(phase), r.broom_pitch(height, 0.42))


func camera(r, t: float):
	# A shallow arc keeps the sun ahead of her and both silhouettes inside the
	# mobile cut. Track the waterline so the camera never bobs with her clothes.
	var phase := TAU * t / PERIOD
	var yaw := 2.56 + 0.056 * sin(phase)
	var along_sea := Vector3(sin(yaw), 0.0, cos(yaw))
	var across := Vector3(along_sea.z, 0.0, -along_sea.x)
	var p: Vector3 = r.P.visual_pos
	p.y = 0.0
	var distance := 8.46 + 0.36 * cos(phase)
	var eye := p + across * distance + Vector3.UP * (0.77 + 0.12 * sin(phase))
	var aim := p + along_sea * distance * 0.256 + Vector3.UP * 0.014
	return view(eye, aim, 38.0)
