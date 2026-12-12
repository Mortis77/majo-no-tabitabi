extends RefCounted
## Round 20's landforms (docs/systems/map-design.md): the height patch (systems/world/map_patch.gd) and the landform
## layer (systems/world/landforms.gd) from data/map (tools/map/gen-map.mjs). The patch is laid on, every gameplay point
## keeps its baked ground, the new rock stands and is solid, the water bodies hold, the data texture follows.


func run(t) -> void:
	await t.boot()
	var g = t.root.get_node("G")
	var w = g.sys("world")
	if w == null or not w.ready_ok:
		t.fail("world not ready")
		return
	var mp = w._mp
	t.ok(mp != null, "the round-20 height patch loaded")
	if mp == null:
		return
	var L: Dictionary = mp.L
	t.eq(mp.regions.size(), 5, "five patch regions (Frostwatch, Pillar Bay, tepui, South Cliffs, waytree knoll)")

	# the landforms' heights
	var s: Dictionary = L.summit
	t.ok(w.height_at(float(s.x), float(s.z)) > 270.0, "the Frostwatch's summit stands over 270 m (%.1f)" % w.height_at(float(s.x), float(s.z)))
	t.ok(w.height_at(960.0, -1000.0) < 0.0 or w.height_at(940.0, -980.0) < 0.0, "the Pillar Bay is sea")
	t.ok(absf(w.height_at(1296.0, -575.0) - 114.6) < 2.5, "the tepui's table top at ~114.6 m (%.1f)" % w.height_at(1296.0, -575.0))
	t.ok(w.height_at(1640.0, -318.0) - w.base_height_at(1640.0, -318.0) < 0.01, "base_height_at sees the patched ground")

	# every gameplay point keeps its baked ground: anchors, wilds sites
	var moved := []
	var an: Dictionary = w._anchors
	for k in an:
		var a: Dictionary = an[k]
		if a.has("x") and absf(mp.delta_at(float(a.x), float(a.z))) > 0.05:
			moved.append(k)
	var ws = g.data("wilds_sites", {})
	for kind in ["stars", "cairns", "puzzles"]:
		for site: Dictionary in ws.get(kind, []):
			var p = site.get("pos", site.get("p"))
			if p is Array and absf(mp.delta_at(float(p[0]), float(p[2]))) > 0.05:
				moved.append(str(site.id))
	t.eq(moved.size(), 0, "no anchor or wilds site moved (%s)" % str(moved))

	# the data texture's height channel follows the grid (the grass, the water's depth, the terrain shader read it)
	var img: Image = w._data_tex.get_image()
	var x := 960.0
	var z := -1000.0
	var tx := int((x + 2560.0) / 2.0)
	var tz := int((z + 2560.0) / 2.0)
	var th := img.get_pixel(tx, tz).r
	t.ok(absf(th - w.height_at(-2560.0 + (tx + 0.5) * 2.0, -2560.0 + (tz + 0.5) * 2.0)) < 0.3, "the data texture carries the new heights (%.2f)" % th)

	# terrain tiles under the landforms keep LOD 2 from afar
	t.ok(mp.lod_tiles.size() > 0, "landform tiles keep their silhouettes (%d tiles)" % mp.lod_tiles.size())

	# the landform layer: built, solid, watered
	var lf = w.landforms
	t.ok(lf != null, "the landform layer exists")
	if lf == null:
		return
	lf.settle()
	t.ok(lf.ready_ok, "landforms built (%s)" % str(lf.stats))
	t.ok(int(lf.stats.get("groups", 0)) > 5 and int(lf.stats.get("instances", 0)) > 200, "rock groups and trees placed")
	var hero: Dictionary = {}
	for tw: Dictionary in L.towers:
		if hero.is_empty() or float(tw.top) > float(hero.top):
			hero = tw
	await t.frames(3)
	var space: PhysicsDirectSpaceState3D = w.root.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(Vector3(float(hero.x), 400.0, float(hero.z)), Vector3(float(hero.x), -20.0, float(hero.z)))
	var hit := space.intersect_ray(q)
	t.ok(not hit.is_empty() and absf(hit.position.y - float(hero.top)) < 6.0, "the tallest tower is solid, its top at %.0f m (%s)" % [float(hero.top), str(hit.get("position"))])
	var water = g.sys("water")
	for p: Dictionary in L.pools:
		t.ok(absf(water.level_at(float(p.x), float(p.z)) - float(p.level)) < 0.1, "pool %s holds water at %.1f m" % [p.id, float(p.level)])
	t.eq(L.falls.size(), 5, "five falls (Frostwatch, two isles, tepui, South Cliffs)")
