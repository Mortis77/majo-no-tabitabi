extends RefCounted
## The physics tick selects contacts in world space. The modifier can be evaluated repeatedly
## between ticks (spring substeps, interpolation). It never advances the gait or queries Jolt.
## Index order is right hand, left hand, right boot, left boot. Local +Z faces the wall.
const STRIDE := 0.67
const TRAVERSE := 0.56
const WRIST := 0.028
const SOLE := 0.167

var target := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var planted := PackedByteArray([0, 0, 0, 0])
var _anchor := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var _face := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var _takeoff := PackedVector3Array([Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO])
var _lift := PackedFloat32Array([0, 0, 0, 0])
var _last := Vector3.ZERO
var _normal := Vector3.ZERO
var _along := Vector3.UP
var _cycle := 0.0
var _grip := 0.0
var _sway := 0.0
var _hop := 0.0
var _mantle := -1.0
var _edge := Vector3.ZERO
var _rise := 0.0
var _wand: Node3D
var _pose: ActorPose


func release() -> void:
	if is_instance_valid(_pose) and _pose.climbing == self:
		_pose.climbing = null
	if is_instance_valid(_wand):
		_wand.show()
	_pose = null
	_wand = null
	_grip = 0.0
	_mantle = -1.0
	_normal = Vector3.ZERO
	planted.fill(0)
	_face.fill(Vector3.ZERO)


func sample(P, pose: ActorPose, dt: float) -> void:
	if _pose != pose:
		release()
		_pose = pose
		pose.climbing = self
	var prop: Node3D = pose._held[0]
	if is_instance_valid(prop) and prop.visible and prop.name == "wand":
		if pose.motion:
			pose.motion.focus.stow()
		else:
			_wand = prop
			prop.hide()
	var c: Dictionary = P.climb
	if c.kind == "mantle":
		_over(P)
		return
	var p: Vector3 = P.pos
	var n := Vector3(c.nx, 0, c.nz)
	var across := Vector3(-n.z, 0, n.x)
	var d := (p - _last).slide(n)
	var first: bool = _normal.dot(n) < 0.78 or d.length_squared() > 0.25 or c.t <= 0.0
	_last = p
	_normal = n
	_grip = minf(1.0, _grip + dt / 0.125)
	if first:
		_cycle = 0.0
		_along = Vector3.UP
		_sway = 0.0
		d = Vector3.ZERO
	var moving := d.length_squared() > 0.000001
	if moving:
		_along = _along.lerp(d.normalized(), 1.0 - exp(-32.0 * dt))
	var step := lerpf(TRAVERSE, STRIDE, absf(_along.y))
	var airborne := float(c.jump_t) > 0.0
	var landing := _hop > 0.0 and not airborne
	_hop = sin(PI * clampf(float(c.jump_t) / Climb.JUMP_T, 0.0, 1.0))
	if not airborne:
		_cycle = fposmod(_cycle + d.length() / step, 1.0)
	_sway = lerpf(_sway, sin(_cycle * TAU) * 0.032, 1.0 - exp(-24.0 * dt))
	for i in 4:
		var arm := i < 2
		var side := -1.0 if i % 2 == 0 else 1.0
		var u := fposmod(_cycle + (0.5 if i == 1 or i == 2 else 0.0), 1.0)
		var center := p + across * side * (0.194 if arm else 0.163) + Vector3.UP * (1.285 if arm else 0.361)
		var offset := WRIST if arm else SOLE
		if airborne:
			# One launch and catch. Do not cycle four strides through a wall jump.
			var reach := (0.105 if arm else -0.06) * _hop
			target[i] = center + _along * reach - n * (Climb.GAP - offset - 0.094 * _hop)
			planted[i] = 0
			continue
		if first or landing:
			var stagger := _along * step * (0.25 - u + smoothstep(0.5, 1.0, u))
			_anchor[i] = _surface(P, center + stagger, offset, i)
			_lift[i] = 0.0
			planted[i] = 1
		if u < 0.5:
			# A planted limb stays on the exact point until the other diagonal pair takes over.
			if not planted[i]:
				_anchor[i] = _surface(P, center + _along * (step * (0.25 - u)), offset, i)
			planted[i] = 1
			_lift[i] = 0.0
		else:
			var swing := (u - 0.5) * 2.0
			if planted[i]:
				_takeoff[i] = _anchor[i]
			planted[i] = 0
			if moving:
				var next := _surface(P, center + _along * (step * (1.25 - u)), offset, i)
				_anchor[i] = _takeoff[i].lerp(next, smoothstep(0.0, 1.0, swing))
				_lift[i] = sin(swing * PI)
			else:
				_lift[i] = move_toward(_lift[i], 0.0, dt * 8.0)
		target[i] = _anchor[i] + _lift[i] * (n * (0.072 if arm else 0.096) + Vector3.UP * 0.039)


## A window reveal or a protruding stone can leave the nominal point
## unsupported. Search a palm's breadth either side before using the plane.
func _surface(P, center: Vector3, offset: float, limb: int) -> Vector3:
	var n := _normal
	var across := Vector3(-n.z, 0.0, n.x) * (0.105 if limb % 2 == 0 else -0.105)
	for i in 4:
		var q := center
		if i == 1:
			q += across
		elif i == 2:
			q -= across
		elif i == 3:
			q.y -= 0.11
		var hit: Dictionary = P.ray(q + n * 0.06, q - n * 0.76, false)
		if hit.is_empty():
			continue
		var face: Vector3 = hit.normal
		var depth := (center - (hit.position as Vector3)).dot(n)
		if face.dot(n) < 0.59 or absf(depth - Climb.GAP) > 0.215:
			continue
		_face[limb] = face
		return (hit.position as Vector3) + face * offset
	_face[limb] = n
	return center - n * (Climb.GAP - offset)


func _grip_basis(inv: Basis, limb: int) -> Basis:
	if _face[limb] == Vector3.ZERO or _mantle >= 0.0 or _hop > 0.0:
		return Basis.IDENTITY
	var a := (inv * _normal).normalized()
	var b := (inv * _face[limb]).normalized()
	if a.dot(b) < 0.48:
		return Basis.IDENTITY
	return Basis(Quaternion.IDENTITY.slerp(Quaternion(a, b), 0.84 * (1.0 - _lift[limb])))


func _over(P) -> void:
	var m: Dictionary = P.mantle
	if _mantle < 0.0:
		_normal = (m.a as Vector3) - (m.b as Vector3)
		_normal.y = 0.0
		_normal = _normal.normalized()
		_edge = m.edge
		_rise = (m.b as Vector3).y - (m.a as Vector3).y
		_hop = 0.0
		for i in 4:
			_takeoff[i] = target[i]
	_mantle = clampf(m.t / m.dur, 0.0, 1.0)
	var k := _mantle
	var across := Vector3(-_normal.z, 0, _normal.x)
	for i in 4:
		var side := -1.0 if i % 2 == 0 else 1.0
		var pt := _edge + across * side * (0.21 if i < 2 else 0.155)
		if i < 2:
			pt += Vector3.UP * 0.028 - _normal * 0.046
			planted[i] = int(k >= 0.15 and k < 0.4)
		else:
			# The leading knee clears the lip before the foot crosses it. The other boot
			# pushes from the wall, then the authored step takes over on the platform.
			var lead := i == 3
			var up := smoothstep(0.15, 0.57, k) if lead else smoothstep(0.36, 0.85, k)
			var over := smoothstep(0.51, 0.74, k) if lead else smoothstep(0.78, 1.0, k)
			pt += _normal * lerpf(SOLE, -0.25, over)
			pt.y += lerpf(-maxf(0.32, _rise - (0.48 if lead else 0.29)), 0.135, up)
			pt.y += 0.08 * sin(PI * over)
			planted[i] = int(k < 0.15)
		target[i] = _takeoff[i].lerp(pt, smoothstep(0.0, 0.15, k)) if _grip > 0.0 else pt


func apply(sk: Skeleton3D, b: Dictionary) -> void:
	var k := maxf(_mantle, 0.0)
	var vault := _mantle >= 0.0
	var pull := smoothstep(0.045, 0.42, k)
	var load := sin(PI * smoothstep(0.0, 0.87, k))
	var weight := smoothstep(0.0, 1.0, _grip)
	if vault:
		weight = lerpf(weight, 1.0, smoothstep(0.0, 0.16, k)) * (1.0 - smoothstep(0.56, 0.92, k))
	if weight < 0.001:
		return
	var inv := sk.global_transform.affine_inverse()
	var shift := lerpf(_sway, -0.032 * load, pull)
	var pelvis := Vector3(shift, 0.872 + 0.011 * cos(_cycle * TAU * 2.0), 0.106 - _hop * 0.043)
	if vault:
		# Keep the waist below the edge while the arms carry her weight.
		var edge: Vector3 = inv * _edge
		var height := lerpf(0.872 - _rise, 0.835, smoothstep(0.0, 0.94, k))
		pelvis.y = clampf(edge.y + height, 0.47, 0.935)
		pelvis.z = 0.106 - 0.165 * load
	var h := sk.get_bone_global_pose(b.hips)
	h.origin = h.origin.lerp(pelvis, weight)
	h.basis = h.basis.slerp(Basis.from_euler(Vector3(0.07, -shift * 2.1, shift * 1.6)), weight)
	sk.set_bone_global_pose(b.hips, h)
	var lean := 0.24 + 0.72 * load
	_orient(sk, b.spine, Vector3(lean * 0.77, shift, -shift * 2.2), weight)
	_orient(sk, b.chest, Vector3(lean, shift * 2.0, -shift * 2.0), weight)
	_orient(sk, b.upperChest, Vector3(lean, shift * 2.5, -shift * 2.0), weight)
	_orient(sk, b.neck, Vector3(-0.10 + load * 0.78, 0, 0), weight)
	_orient(sk, b.head, Vector3(-0.23 + load * 0.87, -shift * 1.6, shift), weight)
	for i in 4:
		var arm := i < 2
		var left := i % 2 == 1
		var side := 1.0 if left else -1.0
		var w := weight
		if vault:
			if arm:
				w *= 1.0 - smoothstep(0.35, 0.60, k)
			elif not left:
				w *= 1.0 - smoothstep(0.52, 0.76, k)
		if w < 0.001:
			continue
		var goal: Vector3 = inv * target[i]
		if arm:
			var up := clampf((goal.y - 1.205) * 1.8, -0.28, 0.48)
			_orient(sk, b.shoulderL if left else b.shoulderR, Vector3(lean, -side * 0.24, side * up), w)
			var hand: int = b.handL if left else b.handR
			_solve(sk, b.armL if left else b.armR, b.foreL if left else b.foreR, hand, goal,
					Vector3(side * 0.88, -0.74, -0.87), w)
			var brace := smoothstep(0.015, 0.21, k)
			var palm := Basis(Vector3.BACK, -side * 0.13) * Basis(Vector3.RIGHT, -PI / 2.0 + 0.12 + 1.45 * brace)
			palm *= Basis(Vector3.UP, -side * PI / 2.0)
			_basis(sk, hand, _grip_basis(inv.basis, i) * palm, w)
			var fingers := _pose._hbL if left else _pose._hbR
			for j in range(4, fingers.size()):
				var finger := fingers[j]
				if finger >= 0:
					var rest := sk.get_bone_rest(finger).basis.get_rotation_quaternion()
					var curl := 0.0 if j < 7 else -side * (0.053 + 0.08 * _lift[i] * (1.0 - brace))
					var relaxed := rest * Quaternion(Vector3.BACK, curl)
					sk.set_bone_pose_rotation(finger, sk.get_bone_pose_rotation(finger).slerp(relaxed, w))
		else:
			var foot: int = b.footL if left else b.footR
			_solve(sk, b.thighL if left else b.thighR, b.kneeL if left else b.kneeR, foot, goal,
					Vector3(side * (0.84 - 0.39 * load), -0.15, 0.76), w)
			var roll := Basis.from_euler(Vector3(0.09 + 0.14 * _lift[i], side * 0.17, 0) * (1.0 - pull))
			_basis(sk, foot, _grip_basis(inv.basis, i) * roll * sk.get_bone_global_rest(foot).basis, w)


func _orient(sk: Skeleton3D, bone: int, angles: Vector3, w: float) -> void:
	if bone >= 0:
		_basis(sk, bone, Basis.from_euler(angles) * sk.get_bone_global_rest(bone).basis, w)


func _basis(sk: Skeleton3D, bone: int, basis: Basis, w: float) -> void:
	var t := sk.get_bone_global_pose(bone)
	t.basis = t.basis.slerp(basis, w)
	sk.set_bone_global_pose(bone, t)


## Law of cosines with an explicit pole. At the reach limit leave a slight bend and never
## stretch a bone. Rebuild the orientation from rest so Jump_Loop cannot flip the elbows.
func _solve(sk: Skeleton3D, a: int, b: int, c: int, goal: Vector3, pole: Vector3, w: float) -> void:
	var root := sk.get_bone_global_pose(a).origin
	var ab := sk.get_bone_global_rest(b).origin - sk.get_bone_global_rest(a).origin
	var bc := sk.get_bone_global_rest(c).origin - sk.get_bone_global_rest(b).origin
	var dir := root.direction_to(goal)
	if dir.is_zero_approx():
		return
	var dist := clampf(root.distance_to(goal), absf(ab.length() - bc.length()) + 0.002, ab.length() + bc.length() - 0.002)
	var projection := (dist * dist + ab.length_squared() - bc.length_squared()) / (2.0 * dist)
	var bend := pole.slide(dir).normalized()
	if bend.is_zero_approx():
		bend = dir.cross(Vector3.RIGHT if absf(dir.x) < 0.9 else Vector3.UP).normalized()
	var elbow := dir * projection + bend * sqrt(maxf(0.0, ab.length_squared() - projection * projection))
	_basis(sk, a, Basis(ActorPose._from_to(ab, elbow)) * sk.get_bone_global_rest(a).basis, w)
	_basis(sk, b, Basis(ActorPose._from_to(bc, dir * dist - elbow)) * sk.get_bone_global_rest(b).basis, w)
