extends RefCounted
## Coverage for the presentation layer, independent of damage and hit stop.
const Ink := preload("res://systems/fx/spellwork.gd")
const Lines := preload("res://systems/fx/spell_lines.gd")
const Book := preload("res://systems/spells/book.gd")


func run(t) -> void:
	await t.boot()
	var g = t.root.get_node("G")
	var fx = g.sys("fx")
	var s = g.sys("spells")
	var ink = fx.work
	var p: Vector3 = g.camera.global_position - g.camera.global_basis.z * 5.0
	fx.clear()
	var sw := Lines.new().swallow()
	t.ok(sw.get_aabb().get_volume() > 0.01, "the paper projectile has a keel and folded wings")
	t.eq(ink.meshes.size(), Ink.DESIGN.size(), "the stroke library is complete")
	for k in Ink.DESIGN:
		var mesh: ArrayMesh = ink.meshes[k]
		t.ok(mesh != null and mesh.get_surface_count() == 1, k + " is one draw")
		var a := mesh.surface_get_arrays(0)
		var valid: bool = a[Mesh.ARRAY_INDEX].size() % 3 == 0
		for v in a[Mesh.ARRAY_VERTEX]:
			valid = valid and v.is_finite()
		for i in a[Mesh.ARRAY_INDEX]:
			valid = valid and i >= 0 and i < a[Mesh.ARRAY_VERTEX].size()
		t.ok(valid, k + " has finite vertices and valid triangles")
		ink.play(k, p, Vector3.ZERO, 1.0, 0.5)
		ink.update(0.1, 0.1, null)
		t.ok(ink._live[0].node.transform.is_finite(), k + " tolerates a zero normal")
		ink.clear()
	var forms := 0
	for id in s.LIST_IDS:
		for f in ["small","big"]:
			if not Book.BOOK[id].has(f):
				continue
			forms += 1
			t.ok(Ink.PALETTE.has(id), "palette for %s/%s" % [id,f])
			var e := {"spell":id,"form":f,"pos":p,"dir":Vector3.UP,"team":"player"}
			ink.cast(e)
			if id not in ["guard","shikigami"]:
				t.eq(ink.count(), 1, "%s/%s draws at release" % [id,f])
			ink.clear()
	t.eq(forms, 20, "all types in the spell book")
	var c := {"spell":"charm","form":"small","pos":p,"dir":Vector3.RIGHT,"team":"player"}
	for i in 3:
		g.emit("spell:cast", c)
		t.eq(ink._live[i].kind, Ink.BEATS[i], "ordinary shot %d" % i)
	fx.step(1.2)
	t.eq(ink.count(), 0, "strokes expire in game time")
	g.emit("spell:cast", c)
	t.eq(ink._live[0].kind, "flick", "pause resets rhythm")
	ink.clear()
	g.emit("spell:cast", {"spell":"moon","pos":p,"failed":true})
	t.eq(ink.count(), 0, "a missed grasp has no release flourish")
	s.arts.start_guard({"caster":"player"})
	fx.step(0.05)
	t.ok(ink._guard.visible and ink._guard.position.is_equal_approx(s.arts._guard_center()), "shield follows gameplay")
	s.arts.stop_guard()
	fx.step(0.02)
	t.ok(not ink._guard.visible, "no shield after release")
	g.emit("spell:clash", {"a":"guard","b":"fire","pos":p,"result":"reflect"})
	t.eq(ink.count(), 1, "one clash draws both pigments")
	g.emit("element:combo", {"els":["fire","water"],"pos":p,"quiet":true})
	t.eq(ink.count(), 1, "quiet ticks suppressed")
	for i in 2:
		g.emit("element:combo", {"els":["fire","water"],"pos":p})
	t.eq(ink.count(), 2, "one flourish per reaction beat")
	fx.flourish("water",p + Vector3.UP*2000,Vector3.UP,2.0,0.5)
	t.eq(ink.count(), 2, "distant impacts culled")
	var piece := RigidBody3D.new()
	g.world_root.add_child(piece)
	piece.global_position = p
	fx._thread({"body":piece})
	fx._tied({"body":piece})
	fx._snip({"body":piece})
	t.eq(ink.count(), 5, "grab, tie and cut use separate strokes")
	piece.queue_free()
	fx.burst("broom_call",p)
	t.eq(ink.count(), 6, "summoning the broom")
	for i in 100:
		ink.play("cross",p,Vector3.UP,1.0,0.5)
	t.eq(ink.count(), ink.cap, "the budget is hard")
	fx.clear()
	t.eq(ink.count(), 0, "clear drops all effects")
	t.eq(ink._pool.size(), ink.cap, "all the nodes can be reused")
