extends RefCounted
## A faceted core and four swept ribbons, one surface per visible bolt.
## The existing soft halo stays as a fallback on saturated volleys.
var _mesh: ArrayMesh
var _pool: Array[MeshInstance3D] = []
var _made := 0


func attach(root: Node3D, p: Dictionary) -> void:
	if _mesh == null:
		_mesh = _make()
	var node: MeshInstance3D
	if _pool.is_empty():
		if _made >= (24 if float(G.quality.get("particles", 1.0)) < 0.7 else 48):
			return
		node = MeshInstance3D.new()
		node.name = "spellhead"
		node.mesh = _mesh
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.extra_cull_margin = 1.0
		root.add_child(node)
		_made += 1
	else:
		node = _pool.pop_back()
	p["tip"] = node
	node.visible = true
	MvDrawParam.put(node, "spear", 1.0 if p.el == "ice" else 0.0)
	MvDrawParam.put(node, "tint", Color("#3dc9ff") if p.el == "ice" else p.color)
	MvDrawParam.put(node, "turned", 0.0)
	move(p)


func move(p: Dictionary) -> void:
	var node: MeshInstance3D = p.get("tip")
	if node == null:
		return
	var dir: Vector3 = p.vel
	if dir.length_squared() < 0.0001:
		dir = Vector3.BACK
	dir = dir.normalized()
	var basis := Basis.looking_at(dir, Vector3.RIGHT if absf(dir.y) > 0.96 else Vector3.UP, true)
	node.global_transform = Transform3D(basis.scaled(Vector3.ONE * clampf(p.size, 0.15, 0.76)), p.pos)
	MvDrawParam.put(node, "flight", p.age)


func release(p: Dictionary) -> void:
	var node: MeshInstance3D = p.get("tip")
	if node:
		p.erase("tip")
		node.visible = false
		_pool.append(node)


func _make() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 6:
		var a := TAU * i / 6.0
		var b := TAU * (i + 1) / 6.0
		var pa := Vector3(cos(a), sin(a), 0) * 0.58
		var pb := Vector3(cos(b), sin(b), 0) * 0.58
		st.set_uv2(Vector2(0, float(i % 3) * 0.31))
		for z in [1.03, -1.42]:
			st.set_uv(Vector2(1, 0.5))
			st.add_vertex(Vector3(0, 0, z))
			st.set_uv(Vector2(0, 0))
			st.add_vertex(pa)
			st.set_uv(Vector2(0, 1))
			st.add_vertex(pb)
	for i in 4:
		st.set_uv2(Vector2(1, i * 0.25))
		for k in 20:
			for j in [0, 1, 2, 2, 1, 3]:
				var u := (float(k) + float(j >> 1)) / 20.0
				var a := TAU * i / 4.0 + u * 2.85
				var r := (0.46 + 0.49 * sin(PI * u) + 0.24 * float(j & 1)) * (1.0 - u)
				st.set_uv(Vector2(u, j & 1))
				st.add_vertex(Vector3(cos(a) * r, sin(a) * r, -u * (5.0 + (i % 2) * 2.1)))
	var m := st.commit()
	var material := ShaderMaterial.new()
	material.shader = preload("res://systems/combat/spellhead.gdshader")
	m.surface_set_material(0, material)
	return m
