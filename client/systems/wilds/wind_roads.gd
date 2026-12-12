extends RefCounted
## Forks off the old crossing. Points are silhouettes in the world and the
## ink trails on the chart. Only the fork knows its destination at first.
const Builder := preload("res://systems/wilds/wind_silk.gd")
const SHADER := preload("res://systems/wilds/wind_silk.gdshader")
# Trailhead, target, fabric family, optional bends, distant sail height.
# Survey positions are on the shoulder, outside the central carriageway.
const TRAILS := [
	[2181, -10, "cape_lighthouse", 0, [[2194,-46],[2280,-55]], 35],
	[1977, -166, "old_quarry", 2, [[1962,-247],[1915,-347]], 0],
	[1910, -458, "windmill_hill", 1, [[2020,-402],[2140,-418]], 66],
	[1503, -149, "moor_circle", 1, [], 24],
	[1246, -133, "moor_snags", 1, [[1178,-226]], 0],
	[1000, -158, "swing_oak", 3, [], 0],
	[898, -46, "farm_south", 3, [[983,48],[1101,113]], 27],
	[486, -143, "ancient_tree", 3, [[440,-44],[480,90]], 65],
	[478, -175, "fallen_giant", 4, [[393,-237]], 0],
	[305, -348, "north_watchtower", 4, [[361,-460],[426,-552]], 41],
	[-341, -228, "flower_valley", 3, [[-281,-112],[-287,37],[-344,178]], 28],
	[-566, -310, "chapel_ruin", 4, [[-628,-371]], 0],
	[-605, -460, "crag_falls", 4, [[-535,-552],[-429,-712]], 50],
	[-800, -248, "hermit_cottage", 2, [[-728,-380],[-752,-470]], 0],
	[-1051, -209, "tor_west", 5, [], 0],
	[-1091, -108, "south_aqueduct", 5, [[-1166,15],[-1138,154]], 31],
	[-1154, 270, "reed_tarn", 5, [], 0],
	[-1086, 333, "stone_crown", 5, [[-1010,353]], 28],
	[-1508, -385, "shepherd_hut", 2, [[-1463,-477]], 0],
	[-1722, -309, "bee_garden", 1, [], 0],
	[-1691,-167, "west_dolmen", 1, [], 24],
	[-1924,-335, "cairn_westcoast", 0, [[-1978,-252],[-2031,-138]], 0],
	[-1992,-712, "beacon_keep", 2, [[-2062,-821],[-2110,-926]], 36],
	[2082,187, "farm_well", 0, [], 0],
	[2112,308, "sea_pier", 0, [[2240,310]], 19],
	[448,248, "cairn_southhill", 3, [], 0],
	[985,-193, "charcoal_camp", 2, [], 0],
	[884,-235, "farm_north", 1, [[949,-327]], 0],
	[-1638,-14, "farm_west", 1, [[-1710,98],[-1630,210]], 0],
	[-1109,336, "south_cove", 0, [[-1177,466]], 0],
]
const COLORS := ["47cbcf", "ffad36", "ff6950", "f37fbb", "9383fb", "6bc38a"]
const NEXT := {"old_quarry":"windmill_hill", "swing_oak":"farm_south", "fallen_giant":"north_watchtower",
	"chapel_ruin":"crag_falls", "tor_west":"south_aqueduct", "south_aqueduct":"reed_tarn",
	"reed_tarn":"stone_crown", "bee_garden":"west_dolmen", "west_dolmen":"farm_west",
	"farm_well":"sea_pier", "ancient_tree":"cairn_southhill", "charcoal_camp":"farm_north"}
var legs: Array[Dictionary] = []
var target := Vector2.INF
var _mat: ShaderMaterial
var _air: ShaderMaterial
var _meshes := {}
var _last := Vector3.INF
var last_family := 0


func setup(root: Node3D, lm: Dictionary, world, tier: String) -> void:
	if not world or not world.has_method("height_at"):
		return
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_air = _mat.duplicate()
	_air.set_shader_parameter("sail",true)
	var low := tier == "low"
	for row in TRAILS:
		var site: Dictionary = lm.get(row[2], {})
		if site.is_empty():
			continue
		var path := PackedVector2Array([Vector2(row[0],row[1])])
		for bend in row[4]:
			path.append(Vector2(bend[0],bend[1]))
		path.append(Vector2(site.x, site.z))
		var entry := _ground(world, path[0])
		var goal := _ground(world, path[-1])
		var family: int = row[3]
		var leg := {"path":path, "entry":entry, "id":row[2], "family":family, "sail":Vector3.INF, "flock":Vector3.INF}
		legs.append(leg)
		var color := Color(COLORS[family])
		var first := path[1] - path[0]
		var bearing := atan2(first.x, first.y)
		_put(root, "post%d" % family, entry, bearing, 184.0, family, color, low)
		_post_body(root, entry)
		# A few bent flowers and windblown pages at a time. The reader can
		# lose and pick up a trail again. No collision or terrain edits.
		var line := Builder.new()
		if not low:
			for i in range(1, path.size()):
				var a := path[i - 1]
				var b := path[i]
				var tangent := (b - a).normalized()
				var count := ceili(a.distance_to(b) / 54.0)
				for j in count:
					var xz := a.lerp(b, (j + 0.26) / count)
					var p := _ground(world, xz)
					if p.y < 1.1:
						continue
					var rise := _ground(world, xz + tangent * 2.6).y - p.y
					line.way(p - entry, Vector3(tangent.x,0,tangent.y), color, i*7+j, rise)
			var trail := line.build()
			if trail:
				_display(root, trail, entry, 0.0, 210.0, "Hedge_" + str(row[2]))
		if row[5] <= 0:
			continue
		# A survey along the approach lifts the silhouette over a local
		# ridge. Keep the kite close enough to actually visit the site.
		var alt := goal.y + float(row[5])
		for j in range(2,16):
			var t := j / 16.0
			var h := _ground(world, path[0].lerp(path[-1], t)).y + 4.0
			alt = maxf(alt, entry.y + 2.0 + (h - entry.y - 2.0) / t)
		goal.y = minf(goal.y + 92.0, alt)
		leg.sail = goal
		var d := path[-1] - path[0]
		_put(root, "sky%d" % family, goal, atan2(d.x, d.y)+0.45, 970 if low else 1450, family, color, low)

		# Across long gaps, show a smaller flight above the actual first
		# bend. A pilot can catch it from the side, without visiting a sign.
		if d.length() >= 180:
			var mid := path[0].lerp(path[-1],0.42)
			if path.size() > 2:
				mid = mid.lerp(path[1],0.51)
			var p := _ground(world, mid)
			p.y = maxf(p.y + 22.0, lerpf(entry.y + 26.0,goal.y,0.4))
			leg.flock = p
			var forward := path[-1]-mid
			_put(root, "flock%d" % family,p,atan2(forward.x,forward.y),380.0,family,color,low)


# Only the solid shaft collides. Ribbons and wings never snag a rider.
func _post_body(root: Node3D, p: Vector3) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 1
	body.collision_mask = 0
	var hit := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.height = 4.16
	shape.radius = 0.144
	hit.shape = shape
	body.position = p + Vector3.UP * 1.96
	body.add_child(hit)
	root.add_child(body)


static func _ground(w, at: Vector2) -> Vector3:
	return Vector3(at.x,w.height_at(at.x,at.y),at.y)


func _put(parent, key: String, base: Vector3, yaw: float, far: float, family: int, c: Color, low: bool) -> void:
	if not _meshes.has(key):
		var art := Builder.new()
		if key.begins_with("sky"):
			art.sky(family, c, low)
		elif key.begins_with("flock"):
			art.flock(c,low)
		else:
			art.post(c, low)
		_meshes[key] = art.build()
	_display(parent, _meshes[key],base,yaw,far,key)


func _display(parent, mesh: Mesh, pos: Vector3, yaw: float, far: float, name: String) -> void:
	var n := MeshInstance3D.new()
	n.name = name
	n.mesh = mesh
	n.material_override = _air if name.begins_with("sky") or name.begins_with("flock") else _mat
	n.transform = Transform3D(Basis(Vector3.UP,yaw),pos)
	n.visibility_range_end = far
	n.visibility_range_end_margin = far * 0.13
	n.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	n.extra_cull_margin = 14.0 if name.begins_with("sky") else 6.0
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(n)


func start(state: Dictionary) -> void:
	_last = Vector3.INF
	var found: Dictionary = state.get("lm",{})
	if state.get("seen") is Dictionary:
		for key in NEXT:
			if found.has(key) and not found.has(NEXT[key]):
				state.seen["wind_" + str(NEXT[key])] = 1
	var to = state.get("bearing")
	if to is Array and to.size() == 2 and (to[0] is float or to[0] is int) and (to[1] is float or to[1] is int) and absf(to[0]) <= 2450 and absf(to[1]) <= 2450:
		set_target(Vector2(to[0],to[1]),state)
	elif target.is_finite() or state.has("bearing"):
		set_target(Vector2.INF,state)


func set_target(to: Vector2, state: Dictionary) -> void:
	target = to
	var layer := []
	if to.is_finite():
		state.bearing = [to.x,to.y]
		var world = G.sys("world")
		var y := maxf(0.0, world.height_at(to.x,to.y)) if world else 0.0
		layer.append({"id":"wind_bearing","kind":"place","pos":Vector3(to.x,y+2.0,to.y),
			"label":G.t("chart.pin"),"color":"#9cfff0","icon":"pin","track":true})
	else:
		state.erase("bearing")
	var ui = G.sys("ui")
	if ui and ui.has_method("set_markers"):
		ui.set_markers(layer,"wind_bearing")


func scan(p: Vector3, state: Dictionary) -> bool:
	if target.is_finite() and Vector2(p.x,p.z).distance_squared_to(target) < 81.0:
		var w = G.sys("world")
		if w == null or absf(p.y - maxf(0.0,w.height_at(target.x,target.y))) < 16.0:
			set_target(Vector2.INF, state)
	if p.distance_squared_to(_last) < 4.0:
		return false
	_last = p
	var changed := false
	for leg in legs:
		var a: Vector3 = leg.entry
		var delta := p - a
		var r := 17.0 if delta.y < 9.0 else 34.0
		var post := delta.y > -9.0 and delta.y < 95.0 and delta.x*delta.x + delta.z*delta.z < r*r
		var flock: Vector3 = leg.flock
		var flight := flock.is_finite() and p.distance_squared_to(flock) < 21.0*21.0
		if (post or flight) and not state.lm.has(leg.id):
			var k := "wind_" + str(leg.id)
			if not state.seen.has(k):
				last_family = leg.family
				state.seen[k] = 1
				changed = true
	return changed


static func ink(state: Dictionary, id: String) -> bool:
	return state.get("lm",{}).has(id) or state.get("seen",{}).has("wind_" + id)
