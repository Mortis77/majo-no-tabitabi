extends RefCounted
## Finite-depth cells. A cylinder tilted into the water sweeps a circular segment down its axis.
## Integrate the segment area analytically, including the two end caps. p is centre depth (positive down).

static func _disc_area(t: float) -> float:
	var s := clampf(t, -1.0, 1.0)
	return 0.5 + (asin(s) + s * sqrt(maxf(0.0, 1.0 - s * s))) / PI


# Primitive of the fraction of a unit disc below t, measured from its bottom.
static func _disc_integral(t: float) -> float:
	if t <= -1.0:
		return 0.0
	if t >= 1.0:
		return t
	var h := sqrt(maxf(0.0, 1.0 - t * t))
	return t * _disc_area(t) + (2.0 / (3.0 * PI)) * h * h * h


static func cylinder(depth: float, radius_y: float, axis_y: float) -> float:
	if depth >= radius_y + axis_y:
		return 1.0
	if depth <= -radius_y - axis_y:
		return 0.0
	if radius_y < 0.00001:
		return clampf(0.5 + depth / (2.0 * maxf(0.00001, axis_y)), 0.0, 1.0)
	if axis_y < 0.001 * radius_y:
		return _disc_area(depth / radius_y)
	var a := (depth - axis_y) / radius_y
	var b := (depth + axis_y) / radius_y
	return clampf((_disc_integral(b) - _disc_integral(a)) / (b - a), 0.0, 1.0)


## Cut a rotated box with a horizontal plane. Its three projected half axes give the distribution
## of vertex heights inside the volume (sum of three uniform variables). Reflect at halfway
## and drop negligible axes to avoid cancellation on flat or upright boards.
static func box(depth: float, ex: float, ey: float, ez: float) -> float:
	var a := maxf(ex, maxf(ey, ez))
	var c := minf(ex, minf(ey, ez))
	var b := ex + ey + ez - a - c
	var x := a + b + c - absf(depth)
	if x <= 0.0:
		return 1.0 if depth >= 0.0 else 0.0
	var u: float
	if b < 0.001 * a or x >= 2.0 * (b + c):
		u = maxf(0.0, (a - absf(depth)) / (2.0 * a))
	elif c < 0.001 * b:
		var d := maxf(0.0, x - c)
		u = d * d / (8.0 * a * b)
	else:
		u = (_cube(x) - _cube(x - 2.0 * a) - _cube(x - 2.0 * b) - _cube(x - 2.0 * c)
			+ _cube(x - 2.0 * (b + c))) / (48.0 * a * b * c)
	u = clampf(u, 0.0, 0.5)
	return 1.0 - u if depth > 0.0 else u


static func _cube(t: float) -> float:
	return t * t * t if t > 0.0 else 0.0


## The render system owns live pools, including temporary ones outside the baked pool list.
## A body on dry ground must still see -INF, since craft uses that as the dry-land sentinel.
static func level(x: float, z: float) -> float:
	var water = G.sys("water")
	var world = G.sys("world")
	if water and water.has_method("level_at"):
		var y: float = water.level_at(x, z)
		if world and world.has_method("height_at") and float(world.height_at(x, z)) >= y:
			return -INF
		return y
	if world and world.has_method("water_level_at"):
		return world.water_level_at(x, z)
	return -INF


## The renderer stores horizontal velocity in RG and coverage in B. A dry bank must not pull
## a floating body, and an elevated rock pool must not inherit the river below it.
static func current(water, p: Vector3, level: float) -> Vector3:
	if water == null or not water.has_method("flow_at") or absf(level) > 0.01:
		return Vector3.ZERO
	var flow: Vector3 = water.flow_at(p.x, p.z)
	return Vector3(flow.x, 0.0, flow.y) * clampf(flow.z, 0.0, 1.0)
