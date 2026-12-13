extends RefCounted
## The painted map base (docs/systems/ui.md "Map"), baked by tools/map/bake.sh into assets/map/: map.json + levels of
## BC1 images over the baked square (level 0 one 2048² image; levels 1 and 2 in 1024² tiles, 4096 and 8192 px).
## Level 0 loads on a worker thread at the first idle frame of play, so the map opens on a finished painting; the finer
## levels load tile by tile, threaded, for the part in view, and draw over level 0 where they have arrived (a few dozen
## kept). Without a bake, ok() is false and the map page paints its old relief map instead.

const DIR := "res://assets/map/"
const KEEP_PHONE := 12               # BC1 expands to 4–5.3 MiB per tile on many phones
const KEEP := 36                     # finer tiles kept in memory (~0.7 MB each)

static var man: Dictionary = {}
static var _read := false
static var half := 2560.0
static var levels: Array = []        # [{px, n, tile}]
static var base: Texture2D           # level 0
static var sea := Color("#256f93")
static var _tiles: Dictionary = {}   # Vector3i(level, i, j) -> Texture2D
static var _wait: Dictionary = {}    # resource path -> Vector3i
static var _lru: Array[Vector3i] = []
static var version := 0              # bumps when a tile arrives (the page redraws)


static func ok() -> bool:
	if not _read:
		_read = true
		if FileAccess.file_exists(DIR + "map.json"):
			var m = JSON.parse_string(FileAccess.get_file_as_string(DIR + "map.json"))
			if m is Dictionary and m.get("levels") is Array and not (m.levels as Array).is_empty() \
					and ResourceLoader.exists(DIR + "L0_0_0.res"):
				man = m
				half = float(m.get("half", 2560.0))
				levels = m.levels
				if m.get("sea") is String:
					sea = Color(str(m.sea))
	return not man.is_empty()


static func ready_now() -> bool:
	return base != null


static func _path(l: int, i: int, j: int) -> String:
	return DIR + "L%d_%d_%d.res" % [l, i, j]


## Background work, a little per frame: start level 0, collect finished loads.
static func poll() -> void:
	if not ok():
		return
	if base == null and _wait.is_empty():
		_request(Vector3i(0, 0, 0))
	if _wait.is_empty():
		return
	for path in _wait.keys():
		var st := ResourceLoader.load_threaded_get_status(path)
		if st == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		var k: Vector3i = _wait[path]
		_wait.erase(path)
		if st != ResourceLoader.THREAD_LOAD_LOADED:
			push_warning("[map] tile %s did not load" % path)
			continue
		var img = ResourceLoader.load_threaded_get(path)
		if not (img is Image):
			continue
		var tex := _upload(img)
		if k == Vector3i.ZERO:
			base = tex
		else:
			_tiles[k] = tex
			_lru.append(k)
			while _lru.size() > (KEEP_PHONE if G.quality.get("mobile", false) else KEEP):
				_tiles.erase(_lru.pop_front())
		version += 1
		break                                # one upload a frame


static func _upload(img: Image) -> ImageTexture:
	# The same bake ships everywhere. Decode desktop BC1 once on GLES phones.
	if OS.has_feature("android") and img.get_format() == Image.FORMAT_DXT1:
		img.decompress()
	return ImageTexture.create_from_image(img)


static func _request(k: Vector3i) -> void:
	var path := _path(k.x, k.y, k.z)
	if _wait.has(path):
		return
	if ResourceLoader.load_threaded_request(path, "Image", false, ResourceLoader.CACHE_MODE_IGNORE) == OK:
		_wait[path] = k


## Level 0 now (the gallery, a menu opened before the idle load finished).
static func load_now() -> void:
	if not ok() or base != null:
		return
	var path := _path(0, 0, 0)
	var img = ResourceLoader.load_threaded_get(path) if _wait.has(path) else ResourceLoader.load(path, "Image", ResourceLoader.CACHE_MODE_IGNORE)
	_wait.erase(path)
	if img is Image:
		base = _upload(img)
		version += 1


## The coarsest level that is not stretched more than 1.25× at this scale (screen px per metre), else the finest.
static func level_for(scale: float) -> int:
	for l in levels.size():
		if float(levels[l].px) / (2.0 * half) * 1.25 >= scale:
			return l
	return levels.size() - 1


## Draw the base under the view: level 0, then the finer tiles in view that have arrived (asking for the missing).
## o = screen position of the square's corner (-half, -half), s = px per metre, view = the visible screen rect.
static func draw(ci: CanvasItem, o: Vector2, s: float, view: Rect2) -> void:
	if base == null:
		return
	var side := 2.0 * half * s
	ci.draw_texture_rect(base, Rect2(o, Vector2(side, side)), false)
	var want := level_for(s)
	for l in range(1, want + 1):
		var n := int(levels[l].n)
		var ts := side / n
		var i0 := clampi(int(floor((view.position.x - o.x) / ts)), 0, n - 1)
		var i1 := clampi(int(floor((view.end.x - o.x) / ts)), 0, n - 1)
		var j0 := clampi(int(floor((view.position.y - o.y) / ts)), 0, n - 1)
		var j1 := clampi(int(floor((view.end.y - o.y) / ts)), 0, n - 1)
		for j in range(j0, j1 + 1):
			for i in range(i0, i1 + 1):
				var k := Vector3i(l, i, j)
				var t = _tiles.get(k)
				if t:
					ci.draw_texture_rect(t, Rect2(o + Vector2(i, j) * ts, Vector2(ts, ts)), false)
					if l == want:
						_lru.erase(k)
						_lru.append(k)
				elif l == want:
					_request(k)


## Drop the finer tiles (the menu closed): level 0 stays.
static func trim() -> void:
	_tiles.clear()
	_lru.clear()
