extends RefCounted
## The rooms' hearth fire (web world/builders/journey-rooms.js buildJourneyRooms): one shared warm point light that
## sits in the hearth of whichever room the player stands in (her home, Fran's house, the two inns) and flickers.
## Port of the web's numbers: colour ffb373, 17.5 + 1.1 sin(3.77 t) cd, range 12 m, decay 1.55, at the hearth
## (x, floor + 1.65, z - d + 2) while the player is within the room's half extent + 1 m and below floor + 4 m.
## Energy = cd / PI, as every light ported from the web (the look shaders light with LIGHT_COLOR x ATTENUATION / PI,
## and Godot's LIGHT_COLOR carries x PI; systems/sky/sky.gd does the same for the sun).

## web rooms: [x, z, floor y, half width, half depth]
const ROOMS := [
	[2220.0, 48.0, 19.0, 8.1, 8.1],      # elainaHome
	[2055.0, -35.0, 24.0, 8.1, 8.1],     # franHouse
	[-2119.0, -515.0, 30.0, 8.0, 10.5],  # sayaInn
	[-1266.0, 459.0, 50.0, 8.0, 10.5],   # crownInn
]
const COLOR := Color("ffb373")
const CANDELA := 17.5
const FLICKER := 1.1
const RANGE := 12.0
const DECAY := 1.55

var light: OmniLight3D
var room := -1
var _fire: Object
var _coals: MeshInstance3D


## The two parlours have real grates. The inns only share the light.
## Keep the flame centre between the fireback and the irons. In the
## exported rooms the old cones sit behind the stone.
func _grate(i: int) -> void:
	if _fire and _fire.removed:
		_fire = null
	if _fire:
		_fire.count = 0
	_coals.visible = i in [0, 1]
	if i < 0 or i > 1:
		return
	if not _fire:
		var fx = G.sys("fx")
		if fx:
			_fire = fx.flames(17)
	if not _fire:
		return
	var r: Array = ROOMS[i]
	# Both interiors are 16 m deep. ROOMS includes a trigger margin.
	# The back plate in Fran's parlour ends at local z = -6.69 and
	# the grille starts at -6.6175. At home the gap is much wider.
	var p := Vector3(r[0], r[2] + 0.21, r[1] - 8.0 + 0.6 + 0.744)
	_coals.position = p
	p.y += 0.054
	for j in 7:
		var x := float(j - 3) * 0.204
		var h := (1.32 if i == 1 else 1.06) - x * x * 1.24
		_fire.set_cell(j, p + Vector3(x, 0, (j % 2) * 0.004), 0.47, 0.95, j % 3, -h / 0.47)
	for j in 10:
		_fire.set_loop(j + 7, preload("res://systems/fx/flames.gd").EMBER, p, (j + 0.5) * 0.098,
			0.73, Vector3(0.42, 1.37, 0.02), Vector3(0, 0, 0.48 + 0.025 * j), -1.0)
	_fire.count = 17


func setup(parent: Node3D, material: Material = null) -> void:
	light = OmniLight3D.new()
	light.name = "HearthFire"
	light.light_color = COLOR
	light.omni_range = RANGE
	light.omni_attenuation = DECAY
	light.shadow_enabled = false
	light.light_specular = 0.2
	light.visible = false
	parent.add_child(light)
	var kit = preload("res://systems/world/atelier_mesh.gd").new()
	for j in 17:
		var q := Vector3((j - 8) * 0.098, 0.039 + 0.02 * sin(j * 4.57), -0.02)
		kit.bead(q, 0.096, 0.063, Color("392332"))
		kit.bead(q + Vector3(0.03, 0.029, 0.028), 0.054, 0.026, Color("ff6115"), kit.LAMP)
	for i in 4:
		var p := Vector3(i * 0.38 - 0.58, 0.031, -0.027)
		kit.beam(p - Vector3(0.235, 0.04, -0.01), p + Vector3(0.235, 0.04, -0.01), 0.068, kit.DARK)
	_coals = MeshInstance3D.new()
	_coals.name = "EmberBed"
	_coals.mesh = kit.build()
	_coals.material_override = material
	_coals.visible = false
	_coals.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(_coals)


## The room a point stands in (index into ROOMS), or -1.
static func room_at(p: Vector3) -> int:
	for i in ROOMS.size():
		var r: Array = ROOMS[i]
		if absf(p.x - r[0]) < r[3] + 1.0 and absf(p.z - r[1]) < r[4] + 1.0 and p.y < r[2] + 4.0:
			return i
	return -1


## Each frame: p = the player's position, t = seconds.
func update(p: Vector3, t: float) -> void:
	if light == null:
		return
	var i := room_at(p) if p.is_finite() else -1
	if i != room or (i >= 0 and i <= 1 and (not _fire or _fire.removed)):
		room = i
		_grate(i)
		light.visible = i >= 0
		if i >= 0:
			var r: Array = ROOMS[i]
			light.position = Vector3(r[0], r[2] + 1.65, r[1] - r[4] + 2.0)
	if i >= 0:
		light.light_energy = (CANDELA + FLICKER * sin(t * 3.77)) / PI
