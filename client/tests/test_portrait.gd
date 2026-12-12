extends RefCounted
## All expressions must retain their original skin, UV seams and surface indexing.
const Portrait := preload("res://actors/portrait_mesh.gd")


func run(t) -> void:
	await t.boot()
	for id in ["elaina_apprentice", "elaina", "fran"]:
		var path := "res://assets/web/models/journey/%s.glb" % id
		var root := (load(path) as PackedScene).instantiate()
		var mi := root.find_child("akari_face", true, false) as MeshInstance3D
		var source := mi.mesh as ArrayMesh
		var skin := mi.skin
		Portrait.fit(root, "char_" + id)
		var fitted := mi.mesh as ArrayMesh
		t.ok(source != fitted and mi.skin == skin, id + " keeps the rig and source mesh")
		t.ok(fitted.get_surface_count() == 6 and fitted.get_blend_shape_count() == 13, id + " six surfaces, 13 shapes")
		var topology := true
		var finite := true
		var expressions := true
		var changed := 0
		for k in source.get_blend_shape_count():
			expressions = expressions and source.get_blend_shape_name(k) == fitted.get_blend_shape_name(k)
		for s in source.get_surface_count():
			var before := source.surface_get_arrays(s)
			var after := fitted.surface_get_arrays(s)
			topology = topology and source.surface_get_material(s) == fitted.surface_get_material(s)
			for field in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_INDEX]:
				topology = topology and before[field] == after[field]
			var old := source.surface_get_blend_shape_arrays(s)
			var shapes := fitted.surface_get_blend_shape_arrays(s)
			for k in range(-1, shapes.size()):
				var data: Array = after if k < 0 else shapes[k]
				var points: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
				var normals: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
				var prev: PackedVector3Array = before[Mesh.ARRAY_VERTEX] if k < 0 else old[k][Mesh.ARRAY_VERTEX]
				topology = topology and points.size() == prev.size()
				for i in points.size():
					finite = finite and points[i].is_finite() and normals[i].is_normalized()
					if points[i] != prev[i]:
						changed += 1
						expressions = expressions and points[i].distance_to(Portrait._face(prev[i])) < 0.00001
		t.ok(topology, id + " material, UVs, indices and weights unchanged")
		t.ok(finite, id + " all normals and positions finite")
		t.ok(expressions and changed > 5000, id + " expressions use the same continuous field as the base face")
		var copy := (load(path) as PackedScene).instantiate()
		Portrait.fit(copy, "char_" + id)
		t.eq(copy.find_child("akari_face", true, false).mesh, fitted, id + " wardrobes reuse the derived face")
		copy.free()
		root.free()
