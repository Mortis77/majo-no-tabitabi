extends RefCounted
## Travel clues are rumours, not discoveries. Test on a scratch save state.
const Roads := preload("res://systems/wilds/wind_roads.gd")


func run(t) -> void:
	await t.boot()
	var g = t.root.get_node("G")
	var wild = g.sys("wilds")
	var roads = wild.roads
	var world = g.sys("world")
	var ui = g.sys("ui")
	g.sys("save").started = false
	var state := {"seen":{}, "lm":{}}
	t.eq(roads.legs.size(), Roads.TRAILS.size(), "all trailheads matched a real place")
	var ids := {}
	var sails := 0
	for leg in roads.legs:
		t.ok(not ids.has(leg.id), "one fork per site " + leg.id)
		ids[leg.id] = 1
		var target: Dictionary = wild.LM[leg.id]
		t.ok(leg.path[-1].is_equal_approx(Vector2(target.x,target.z)), "chart and landscape agree " + leg.id)
		if leg.sail.is_finite():
			sails += 1
			t.ok(leg.sail.y >= world.height_at(target.x,target.z) + 17, "can see the sail above " + leg.id)
	t.eq(sails,13,"thirteen aerial destinations")
	for key in Roads.NEXT:
		t.ok(ids.has(key) and ids.has(Roads.NEXT[key]), "the onward trail is real " + key)
	var foot: Dictionary = roads.legs[0]
	var sky: Dictionary = roads.legs[2]
	t.ok(not Roads.ink(state,foot.id), "no spoilers")
	t.ok(roads.scan(foot.entry, state), "a pedestrian reads a trailhead")
	t.ok(not roads.scan(foot.entry, state), "no repeated discoveries")
	t.ok(not roads.scan(sky.entry + Vector3.UP*139, state), "too high to see the post")
	t.ok(roads.scan(sky.entry + Vector3(20,65,0), state), "broom reads the post")
	t.ok(Roads.ink(state,foot.id) and Roads.ink(state,sky.id) and state.lm.is_empty(), "no false rewards")
	var old := {"lm":{"old_quarry":1},"seen":{}}
	roads.start(old)
	t.ok(Roads.ink(old,"windmill_hill"), "existing travellers inherit a continuation")
	var flank := {"lm":{},"seen":{}}
	t.ok(sky.flock.is_finite() and roads.scan(sky.flock,flank) and Roads.ink(flank,sky.id), "a pilot crossing the flock from the side")
	var poi: Vector2 = sky.path[-1]
	roads.set_target(poi, state)
	var loaded: Dictionary = JSON.parse_string(JSON.stringify(state))
	roads.start({})
	t.ok(not roads.target.is_finite(), "new journey clears bearings")
	roads.start(loaded)
	t.ok(roads.target.is_equal_approx(poi), "load restores the bearing")
	roads.scan(sky.sail, loaded)
	t.ok(roads.target.is_finite(), "a high flyover does not clear a pin")
	roads.scan(Vector3(poi.x,world.height_at(poi.x,poi.y),poi.y), loaded)
	t.ok(not roads.target.is_finite() and not loaded.has("bearing"), "arrival clears the bearing")
	g.mode = "play"
	wild.wstate().seen["wind_" + sky.id] = 1
	ui.open_menu("map")
	await t.frames(16)
	var map = ui.screens.menu.panes.map
	map._build()
	map.view.cx = poi.x - 120
	map.view.cz = poi.y
	map.view.zoom = 3.0
	map._dirty = true
	map._redraw()
	var cursor: Vector2 = map.to_screen(poi.x,poi.y)
	map._wheel(cursor,1.2)
	map._redraw()
	t.ok(map.to_screen(poi.x,poi.y).distance_to(cursor)<0.05,"zoom stays under the pointer")
	var clue = map._pick(cursor)
	t.ok(clue != null and clue.kind == "clue", "discovered trail is selectable")
	map._click(cursor)
	t.ok(roads.target.is_equal_approx(poi), "click pins a clue")
	map._click(cursor)
	t.ok(not roads.target.is_finite(), "second click clears it")
	var count := 0
	for m in map.marks:
		if m.site == sky.id:
			count += 1
	t.eq(count,1,"one emblem per site")
	ui.close_menu()
	await t.frames(2)
