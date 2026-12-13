extends Node
## A return bell lends the wind to someone who knows the walking route back.
## Trail flags live in the current journey, never in the installation's settings.
const Posts = preload("res://systems/windbells/posts.gd")
const ROUTES := [
	{"id": "post", "center": Vector2(910, -72), "radius": Vector2(305, 239), "rest": 6,
	 "path": [Vector2(1130, -164), Vector2(1106, -142), Vector2(1080, -108), Vector2(1054, -84),
		Vector2(1038, -76), Vector2(1024, -66), Vector2(1000, -64), Vector2(972, -52),
		Vector2(930, -50), Vector2(916, -46), Vector2(886, -32), Vector2(858, -4)]},
	{"id": "snow", "center": Vector2(227, -680), "radius": Vector2(333, 290), "rest": 3,
	 "path": [Vector2(214, -530), Vector2(230, -544), Vector2(246, -556), Vector2(278, -586),
		Vector2(294, -604), Vector2(308, -622), Vector2(332, -644), Vector2(352, -644),
		Vector2(366, -658)]},
	{"id": "pass", "center": Vector2(-812, -555), "radius": Vector2(253, 375), "rest": 4,
	 "path": [Vector2(-842, -538), Vector2(-842, -574), Vector2(-844, -590), Vector2(-846, -612),
		Vector2(-864, -632), Vector2(-866, -668), Vector2(-866, -700), Vector2(-848, -720),
		Vector2(-848, -754)]},
	{"id": "south", "center": Vector2(1510, 530), "radius": Vector2(283, 275), "rest": 4,
	 "path": [Vector2(1660, 422), Vector2(1642, 442), Vector2(1640, 460), Vector2(1610, 490),
		Vector2(1582, 518), Vector2(1538, 518), Vector2(1522, 520), Vector2(1504, 532),
		Vector2(1474, 532)]},
	{"id": "sea", "center": Vector2(51, 550), "radius": Vector2(264, 228), "rest": 3,
	 "path": [Vector2(210, 522), Vector2(166, 522), Vector2(124, 524), Vector2(104, 542),
		Vector2(60, 542), Vector2(44, 544), Vector2(36, 552)]},
]
const STOPS := ["foot", "rest", "bell", "awake"]
const STAMPS := ["taken", "passed", "awake"]
const REACH := 4.25
const PASS_RADIUS := 13.0
const EDGE := 66.0

var routes: Array = []
var _save
var _inside := -1
var _warning := -1
var _cooldown := 0.0
var _art := Posts.new()
var _wind := preload("res://systems/windbells/return_wind.gd").new()


func setup() -> void:
	_save = G.sys("save")
	G.world_root.add_child(_wind)
	var W = G.sys("world")
	var I = G.sys("interact")
	for def in ROUTES:
		var i := routes.size()
		var path := PackedVector3Array()
		for q: Vector2 in def.path:
			path.append(Vector3(q.x, W.height_at(q.x, q.y) if W else 0.0, q.y))
		var id: String = def.id
		var r := {"id": id, "center": def.center, "radius": def.radius, "path": path,
			"points": [path[0], path[def.rest], path[-1]], "rest": def.rest, "tags": []}
		for stamp in STAMPS:
			r.tags.append("wind_" + id + "_" + stamp)
		routes.append(r)
		_art.build(G.world_root, r)
		if I:
			for stop in [0, 2]:
				I.add({"pos": r.points[stop], "radius": REACH, "priority": 2,
					"enabled": _enabled.bind(i, stop), "prompt": G.t("wind.prompt." + STOPS[stop]),
					"on_interact": _visit.bind(i, stop)})
	G.on("game:start", _start)
	_start(null)


func _start(_event) -> void:
	_inside = -1
	_warning = -1
	_cooldown = 0.0
	for i in routes.size():
		_art.light(i, stage(i))


func stage(i: int) -> int:
	if _save:
		for n in range(2, -1, -1):
			if _save.flag(routes[i].tags[n]):
				return n + 1
	return 0


func region_at(p: Vector3, margin := 0.0) -> int:
	var point := Vector2(p.x, p.z)
	for i in routes.size():
		var r: Dictionary = routes[i]
		var d: Vector2 = (point - r.center) / (r.radius + Vector2.ONE * margin)
		if d.length_squared() <= 1.0:
			return i
	return -1


func locked_at(p: Vector3) -> int:
	var i := region_at(p)
	return i if i >= 0 and stage(i) < 3 else -1


func _name(i: int) -> String:
	return G.t("wind." + routes[i].id + ".name")


func _toast(message: String, dur := 4.5) -> void:
	var ui = G.sys("ui")
	if ui:
		ui.toast(message, {"icon": "journal", "dur": dur})


func allow_mount(p: Vector3) -> bool:
	var i := locked_at(p)
	if i < 0:
		return true
	if _cooldown <= 0.0:
		_toast(G.t("wind.block", {"place": _name(i), "goal": _goal(i, stage(i))}))
		_cooldown = 3.0
	return false


## Called before input dispatch as well as on the tick a flight crosses the boundary.
func catch_broom(P) -> void:
	if P.on_broom and locked_at(P.pos) >= 0:
		P.land_on_wind()
		_wind.catch_rider(P)


func _physics_process(dt: float) -> void:
	if G.mode != "play" or not _save:
		return
	var P = G.sys("player")
	if not P or P.dead or not P.body:
		return
	_cooldown = maxf(0.0, _cooldown - dt)
	var i := locked_at(P.pos)
	if i != _inside:
		_inside = i
		_refresh()
		if i >= 0:
			var first: bool = not _save.flag("wind_" + routes[i].id + "_seen")
			_save.set_flag("wind_" + routes[i].id + "_seen")
			if _cooldown <= 0.0 or first:
				_toast(G.t("wind.enter" if P.wind_landing else "wind.walk",
					{"place": _name(i), "goal": _goal(i, stage(i))}), 5.5)
				_cooldown = 3.0
	if i < 0:
		var near := region_at(P.pos, EDGE) if P.on_broom else -1
		if near != _warning:
			_warning = near
			if near >= 0 and stage(near) < 3 and _cooldown <= 0.0:
				_toast(G.t("wind.warning", {"place": _name(near)}), 2.8)
		return
	if P.grounded and stage(i) == 1 and _near(P.pos, routes[i].points[1], PASS_RADIUS, 9.0):
		_visit(i, 1)


static func _near(p: Vector3, q: Vector3, distance: float, dy: float) -> bool:
	return absf(p.y - q.y) <= dy and Vector2(p.x - q.x, p.z - q.z).length_squared() <= distance * distance


func _enabled(i: int, step: int) -> bool:
	var P = G.sys("player")
	var S = G.sys("story")
	if not P or P.dead or not P.grounded or G.mode != "play" or (S and (S.busy or S.dialogue.active)):
		return false
	if not _save or step != stage(i):
		return false
	return _near(P.pos, routes[i].points[step], PASS_RADIUS if step == 1 else REACH, 9.0 if step == 1 else 3.2)


func _visit(i: int, step: int) -> void:
	if not _enabled(i, step):
		return
	var r: Dictionary = routes[i]
	_save.set_flag(r.tags[step])
	_art.light(i, step + 1)
	_refresh()
	var P = G.sys("player")
	var final := step == 2 and complete()
	if step == 2:
		_art.ring(i)
		P.fx("feathers", r.points[2] + Vector3.UP * 2.5, {"scale": 1.6, "color": Color("ffdf86")})
		P.sfx("charge_done", 1.0, 0.86 + 0.075 * i)
		if r.id == "pass":
			# The child at West Pass asked for two strokes, distinct from the echo.
			create_tween().tween_callback(P.sfx.bind("charge_done", 0.83, 1.01)).set_delay(0.73)
	else:
		P.sfx("chime", 0.85)
	if _save.started and not _save.disabled:
		_save.write(true)
	if step == 1:
		_toast(G.t("wind." + r.id + ".rest") + "　" + G.t("wind.goal.bell"), 5.0)
		return
	var S = G.sys("story")
	if S and S.dialogue:
		var sid: String = "wind_" + r.id + "_" + STOPS[step]
		var script = S.dialogue.lines(sid)
		# Travellers who missed the camp (including older saves) hear the origin here.
		if step == 0 and not _save.flag("wind_law"):
			script = [{"who": "narrator", "text": G.t("wind.law"), "do": "flag:wind_law"}] + script
		var result: Dictionary = await S.dialogue.play(script, {"id": sid, "cam": false, "skippable": true})
		if result.get("aborted", false) or not is_inside_tree():
			return
		if final:
			await S.dialogue.play("wind_home", {"cam": false, "skippable": true})
	if step == 2 and is_inside_tree():
		var ui = G.sys("ui")
		if ui:
			ui.banner(G.t("wind.awake", {"place": _name(i)}), G.t("wind.returned"))
		G.emit("wind:awake", {"id": r.id, "all": final})


func complete() -> bool:
	for i in routes.size():
		if stage(i) != 3:
			return false
	return not routes.is_empty()


func _refresh() -> void:
	var Q = G.sys("quests")
	if Q:
		Q.refresh()


func _goal(i: int, step: int) -> String:
	return G.t("wind.goal." + STOPS[step], {"place": _name(i)})


## Temporarily lead the player to the next stop. Never write the tracked quest or its step.
func guidance() -> Dictionary:
	var P = G.sys("player")
	if not P:
		return {}
	var i := locked_at(P.pos)
	if i < 0:
		return {}
	var n := stage(i)
	var target: Vector3 = routes[i].points[n]
	var label := _goal(i, n)
	return {"card": {"title": G.t("wind.title", {"place": _name(i)}), "objective": label,
		"progress": G.t("wind.distance", {"n": n, "d": ceili(P.pos.distance_to(target))})},
		"pin": {"id": "wind_" + routes[i].id + STOPS[n], "pos": target + Vector3.UP * 2.25,
			"icon": "main", "kind": "quest", "label": label, "color": "#ffe294"}}


func markers() -> Array:
	var out: Array = []
	for i in routes.size():
		var n := stage(i)
		var p: Vector3 = routes[i].points[mini(n, 2)]
		var text := _name(i) + " · " + G.t("wind.map." + STOPS[n])
		out.append({"x": p.x, "z": p.z, "icon": "journal", "label": text, "kind": "windbell",
			"color": "#589d92" if n == 3 else "#cc693f"})
	return out


func journal() -> Array:
	var out: Array = []
	for i in routes.size():
		var id: String = routes[i].id
		var n := stage(i)
		if n == 0 and (not _save or not _save.flag("wind_" + id + "_seen")):
			continue
		var body := G.t("wind.law") if n == 0 else G.t("wind." + id + (".entry" if n == 3 else ".letter"))
		body += "\n\n" + _goal(i, n)
		out.append({"id": "wind_" + id, "title": G.t("wind.title", {"place": _name(i)}), "text": body})
	if complete():
		out.append({"id": "wind_home", "title": G.t("wind.home.title"), "text": G.t("wind.home.text")})
	return out
