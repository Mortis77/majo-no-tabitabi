extends "res://tools/trailer/shot.gd"
## Close-up regression reel. Keep the original blink, emotion and dialogue tracks legible.

var face: Actor
var p := Vector3.ZERO
var step := -1
const TRACKS := ["", "blink", "surprised", "o", "a", "i", "u", "e", "sorrow", "angry", "fun", "joy", "blink_l", "blink_r", ""]


func _init() -> void:
	seconds = 6.0
	handles = 0.0
	preroll = 0.35
	hud = false
	dialogue = false
	args = {"quality": "high", "hour": "10.5", "god": "1"}


func setup(R) -> void:
	await R.story("apprentice", "invitation")
	await R.P.set_outfit("apprentice", true)
	await R.place(Vector3(-455, 0, 150), 0.25)
	face = R.P.actor
	face.fidgets = false
	face.blink_enabled = false
	await R.frames(36)
	p = R.P.pos


func drive(_R, t: float) -> void:
	var k := clampi(floori(t / 0.4), 0, TRACKS.size() - 1)
	if k == step:
		return
	step = k
	for key in Actor.FACE:
		face.set_expression(key, 1.0 if TRACKS[k] == key else 0.0, 19.0)


func camera(_R, t: float):
	var a := 0.25 - 0.32 * cos(t * PI / 3.0)
	return view(p + Vector3(sin(a) * 0.81, 1.391, cos(a) * 0.81), p + Vector3.UP * 1.352, 32.0)
