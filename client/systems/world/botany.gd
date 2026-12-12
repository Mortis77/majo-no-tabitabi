extends RefCounted
## Spatially restricted, opaque relief over the streamed flora. One draw per
## nearby species, irrespective of how many 256 m chunks meet at the camera.
## Keep the source MultiMesh as the authority for felling and char / rewind.
const Shape := preload("res://systems/world/botanical_mesh.gd")
const Surface := preload("res://render/botany.gdshader")
const CELL := 24.0
const PAD := 1.5
var _root: Node3D
var _look: Script
var _prototype: Callable
var _tier := 0
var _meadow: RefCounted
var _cells := {}   # Vector2i -> Array[Group]
var _chunks := {}  # stream key -> Array[Group]
var _batches := {}
var _materials := {}   # source material -> shared near variant
var _at := Vector3.INF
var _planes := Projection.IDENTITY
var _max_range := 0.0
var _templates := {}
var _waiting: Array[Template] = []


class Template:
	var mesh := ArrayMesh.new()
	var shape := Shape.new()
	var task := -1
	var variants: Array[ShaderMaterial] = []
	var reach: float
	var bounds: AABB


class Batch:
	var mm: MultiMesh
	var view: MultiMeshInstance3D
	var reach: float
	var used := 0
	var template: Template

	static func _outside(box: AABB, plane: Vector4) -> bool:
		var dir := Vector3(plane.x, plane.y, plane.z)
		return box.get_support(dir).dot(dir) + plane.w < 0.0

	func put(src: MultiMesh, i: int, planes: Projection, cull: bool) -> void:
		var xf := src.get_instance_transform(i)
		if xf.basis.x.length_squared() < 0.00001:
			return
		if cull:
			# Pad for a small camera translation and rotation between uploads.
			var box := (xf * template.bounds).grow(PAD + 0.52 + 0.064 * reach)
			if _outside(box, planes.x) or _outside(box, planes.y) or _outside(box, planes.z) or _outside(box, planes.w):
				return
		if used == mm.instance_count:
			# Doubling is rare. Spare slots stay invisible.
			var buf := mm.buffer
			mm.instance_count *= 2
			buf.resize(mm.instance_count * 20)
			mm.buffer = buf
		mm.set_instance_transform(used, xf)
		mm.set_instance_color(used, src.get_instance_color(i))
		mm.set_instance_custom_data(used, src.get_instance_custom_data(i))
		used += 1


class Group:
	var cell: Vector2i
	var source: MultiMesh
	var batch: Batch
	var ids := PackedInt32Array()
	var xyz := PackedVector3Array()


func setup(parent: Node3D, look: Script, quality: String, meadow: RefCounted, prototype: Callable) -> void:
	if not look or quality == "low":
		return
	_root = parent
	_look = look
	_meadow = meadow
	_prototype = prototype
	_tier = 1 if quality == "med" else 2


func _new_batch(id: String, species: String, part: Array, crown: Dictionary, site: bool, fruit: bool, reach: float) -> Batch:
	var key := species + ("_fruit" if fruit else "")
	if not _templates.has(key):
		var job := Template.new()
		var source: Array = part[0].surface_get_arrays(0)
		var branches := PackedVector3Array()
		if part[4] == "broadleaf" and not fruit:
			for p in _prototype.call("flora_" + species):
				if p[4] == "trunk":
					branches = p[0].surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
					break
		job.task = WorkerThreadPool.add_task(job.shape.grow.bind(species, source, crown, fruit, branches))
		job.reach = reach
		_templates[key] = job
		_waiting.append(job)
	var batch := Batch.new()
	batch.template = _templates[key]
	var mat := ShaderMaterial.new()
	mat.shader = Surface
	if part[4] in ["plant", "fern", "bush"]:
		_meadow.bind(mat)
	mat.set_shader_parameter("look_noise", _look.noise())
	mat.set_shader_parameter("reach", reach)
	mat.set_shader_parameter("site", site)
	mat.set_shader_parameter("season_kind", int({"conifer": 1, "broadleaf": 2, "bush": 3, "fern": 5, "plant": 6}.get(part[4], 0)))
	mat.set_shader_parameter("season_hue", float(part[5]))
	mat.set_shader_parameter("height", maxf(crown.cy + crown.ry, 0.35 if part[4] == "fern" else 0.1))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = batch.template.mesh
	mm.instance_count = 16
	mm.visible_instance_count = 0
	var view := MultiMeshInstance3D.new()
	view.name = "Sprays_" + id
	view.layers = 1 << 17   # leave fine geometry out of water mirror passes
	view.multimesh = mm
	view.material_override = mat
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	view.extra_cull_margin = 0.9
	_root.add_child(view)
	batch.reach = reach
	batch.mm = mm
	batch.view = view
	_max_range = maxf(_max_range, reach)
	return batch


# Bake masks stay untouched until the worker finishes. Settle and shutdown
# wait for the same jobs, including ones whose source chunk has unloaded.
func prepare(wait_all := false) -> void:
	for i in range(_waiting.size() - 1, -1, -1):
		var job := _waiting[i]
		if not wait_all and not WorkerThreadPool.is_task_completed(job.task):
			continue
		WorkerThreadPool.wait_for_task_completion(job.task)
		job.shape.publish(job.mesh)
		job.shape = null
		job.task = -1
		if job.mesh.get_surface_count():
			job.bounds = job.mesh.get_aabb()
			for mat in job.variants:
				mat.set_shader_parameter("botanical_reach", job.reach)
			invalidate()
		job.variants.clear()
		_waiting.remove_at(i)


func _cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x / CELL), floori(p.z / CELL))


func undercoat(m: Material, reach: float) -> Material:
	if not m is ShaderMaterial or reach <= 0.0:
		return m
	if not _materials.has(m):
		var variant: ShaderMaterial = m.duplicate()
		variant.set_shader_parameter("botanical_reach", reach)
		_materials[m] = variant
	return _materials[m]


func _thin(src: MultiMeshInstance3D, reach: float, template: Template) -> void:
	src.set_meta("botanical_reach", reach)
	src.material_override = undercoat(src.material_override, reach)
	if template and template.task >= 0 and not template.variants.has(src.material_override):
		src.material_override.set_shader_parameter("botanical_reach", 0.0)
		template.variants.append(src.material_override)


func index_block(key: String, id: String, part: Array, src: MultiMeshInstance3D, buf: PackedFloat32Array, protos: Dictionary) -> void:
	if not _tier or int(part[3]) != 5 or not (src.material_override is ShaderMaterial):
		return
	var site := id.begins_with("im_siteTree_")
	var species := id.get_slice("_", 2) if site else id.trim_prefix("flora_").trim_suffix("_detail")
	var card := bool(part[2])
	var herb := species.begins_with("flower") or species.begins_with("reed") or species.begins_with("fern")
	var pine := species.begins_with("pine")
	if not (card or herb or pine):
		return
	var row: Dictionary = protos.get("flora_" + species, {})
	var crown: Dictionary = row.get("crown", {})
	if crown.is_empty() or (site and not card):
		return
	var reach := 27.0
	if herb:
		reach = 11.0
	elif part[4] == "bush":
		reach = 16.0
	elif pine:
		reach = 22.0
	elif species == "ancient":
		reach = 63.0
	if _tier == 1:
		reach *= 0.68
	if id.ends_with("_detail"):
		# This second, finer bake sits on the very same branch tips.
		if card:
			_thin(src, reach, _templates.get(species))
		return
	var fruit := false
	for pr in row.parts:
		if int(pr.wm) == int(part[1]) and pr.get("rule") is Dictionary:
			fruit = pr.rule.get("mode") == "mul"
	var kind := ("site_" if site else "") + species + ("_fruit" if fruit else "")
	if not _batches.has(kind):
		_batches[kind] = _new_batch(kind, species, part, crown, site, fruit, reach)
	var batch: Batch = _batches[kind]
	if not batch:
		return
	src.set_meta("spray_batch", kind)
	if not pine:
		_thin(src, reach, batch.template)
	if not _chunks.has(key):
		_chunks[key] = []
	var by_cell := {}
	for i in src.multimesh.instance_count:
		var a := i * 20
		var p := Vector3(buf[a + 3], buf[a + 7], buf[a + 11])
		var cell := _cell(p)
		var group: Group = by_cell.get(cell)
		if not group:
			group = Group.new()
			group.batch = batch
			group.cell = cell
			group.source = src.multimesh
			by_cell[cell] = group
			_chunks[key].append(group)
			if not _cells.has(cell):
				_cells[cell] = []
			_cells[cell].append(group)
		group.ids.append(i)
		group.xyz.append(p)
		if p.distance_squared_to(_at) < (reach + PAD) * (reach + PAD):
			invalidate()


# The one tree leaving its batch keeps the same foliage through the entire
# fall and reversal. Craft recolours both copies from the original pigments.
func on_pivot(pivot: Node3D, src: MultiMeshInstance3D, copy: MultiMeshInstance3D) -> void:
	var batch: Batch = _batches.get(src.get_meta("spray_batch", ""))
	if not batch:
		return
	var twig := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = batch.mm.mesh
	mm.instance_count = 1
	mm.set_instance_transform(0, copy.multimesh.get_instance_transform(0))
	twig.multimesh = mm
	twig.material_override = batch.view.material_override
	twig.layers = batch.view.layers
	twig.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	twig.extra_cull_margin = copy.extra_cull_margin
	twig.set_meta("cu", copy.get_meta("cu"))
	pivot.add_child(twig)


func drop(key: String) -> void:
	if not _chunks.has(key):
		return
	for g: Group in _chunks[key]:
		var groups: Array = _cells[g.cell]
		groups.erase(g)
		if groups.is_empty():
			_cells.erase(g.cell)
	_chunks.erase(key)
	invalidate()


func invalidate() -> void:
	_at = Vector3.INF


static func _turned(a: Vector4, b: Vector4) -> bool:
	return Vector3(a.x, a.y, a.z).distance_squared_to(Vector3(b.x, b.y, b.z)) > 0.0036


func follow(p: Vector3, planes := Projection.IDENTITY) -> void:
	if not _tier:
		return
	if p.distance_squared_to(_at) < PAD * PAD and not (_turned(planes.x, _planes.x) or _turned(planes.y, _planes.y) or _turned(planes.z, _planes.z) or _turned(planes.w, _planes.w)):
		return
	_at = p
	_planes = planes
	var cull := planes != Projection.IDENTITY
	for id in _batches:
		var batch: Batch = _batches[id]
		if batch:
			batch.used = 0
	var c := _cell(p)
	var radius := ceili((_max_range + PAD) / CELL)
	for z in range(c.y - radius, c.y + radius + 1):
		for x in range(c.x - radius, c.x + radius + 1):
			var cell := Vector2i(x, z)
			if not _cells.has(cell):
				continue
			for g: Group in _cells[cell]:
				if g.batch.template.task >= 0:
					continue
				var reach := g.batch.reach + PAD
				for j in g.ids.size():
					if p.distance_squared_to(g.xyz[j]) < reach * reach:
						g.batch.put(g.source, g.ids[j], planes, cull)
	for id in _batches:
		var batch: Batch = _batches[id]
		if batch:
			batch.mm.visible_instance_count = batch.used
