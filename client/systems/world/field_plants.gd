extends "res://systems/world/atelier_mesh.gd"
## A small number of reusable silhouettes. Vertex pigment, bent ribs and
## folded petals. No cutout cards. The field shader bends the whole tuft.
const JADE := Color("2d8165")
const SEDGE := Color("7baf4b")
const SHADE := Color("205258")
const TIP := Color("c4d956")
const BELL := Color("bd85f5")
const ROSE := Color("ff7c9f")


func make(which: int) -> ArrayMesh:
	match which:
		0: umbel()
		1: fern()
		2: reeds()
		3: thrift()
		4: shingle()
		5: spikes()
	return build()


# A double bend keeps the blade's basal half in shadow and the tip light.
func blade(p: Vector3, dir: Vector3, h: float, r: float, w: float, tint: Color) -> void:
	var edge := U.cross(dir) * w
	var b := p + dir * r * 0.34 + U * h * 0.69
	var end := p + dir * r + U * h
	var rib := b + U * w * 0.56
	var base := tint.lerp(SHADE, 0.46)
	face(p - edge * 0.12, p, rib, b - edge, base)
	face(p, p + edge * 0.12, b + edge, rib, base.lightened(0.071))
	face(b - edge, rib, end, b.lerp(end, 0.58) - edge * 0.59, tint)
	face(rib, b + edge, b.lerp(end, 0.58) + edge * 0.59, end, tint.lightened(0.13))


func stalk(p: Vector3, end: Vector3, width: float, tint: Color) -> void:
	face(p - R * width, p + R * width, end + R * width * 0.69, end - R * width * 0.69, tint)
	face(p + F * width, p - F * width, end - F * width * 0.69, end + F * width * 0.69, tint)


func rosette(s: float, count: int) -> void:
	for k in count:
		var d := radial(k * 2.4)
		blade(Vector3.ZERO, d, s * (0.35 + 0.12 * sin(k * 4.7)), s * (0.24 + 0.11 * cos(k * 2.3)), s * 0.06, SEDGE if k % 3 else TIP)


func umbel() -> void:
	rosette(0.94, 15)
	for j in 6:
		var d := radial(j * 2.4)
		var base := d * 0.079 - U * 0.04
		var p := base + d * (0.18 + 0.13 * sin(j * 4.8)) + U * (0.59 + 0.14 * sin(j * 2.2))
		var neck := base.lerp(p, 0.61) + U.cross(d) * 0.038
		stalk(base, neck, 0.012, LEAF)
		stalk(neck, p, 0.009, LEAF)
		leaf(neck, d * 0.137 + U * 0.11, 0.054, SEDGE, U)
		for k in 5:
			var dir := radial(k * TAU / 5 + j)
			var side := U.cross(dir) * 0.042
			var b := p + dir * 0.091 + U * 0.047
			var hue := CREAM if (k + j) % 4 else Color("ffca48")
			var lip := b + dir * 0.031 + U * 0.018
			var fold := b - dir * 0.044 - U * 0.034
			face(p, b - side, lip - side * 0.55, fold, hue.darkened(0.08))
			face(p, fold, lip + side * 0.55, b + side, hue)
			face(fold, lip - side * 0.55, lip + U * 0.003, lip + side * 0.55, hue.lightened(0.17))
		lathe(p, PackedVector2Array([Vector2(0.033, 0.0), Vector2(0.028, 0.028), Vector2(0.001, 0.038)]), GILT, 6)


func fern() -> void:
	# Opposite pinnae taper down the bowed rachis.
	for i in 9:
		var d := radial(i * 2.4)
		var side := U.cross(d)
		var scale := 0.83 + 0.21 * sin(i * 4.5)
		var old := -U * 0.09
		for j in range(1, 9):
			var t := float(j) / 8.0
			var p := (d * (0.85 * t) + U * (1.49 * t - 1.04 * t * t)) * scale
			var c := JADE.lerp(TIP if i % 3 == 0 else SEDGE, t)
			face(old - side * 0.014, old + side * 0.014, p + side * 0.013, p - side * 0.013, c)
			if j >= 2:
				var w := (0.065 + sin(t * PI) * 0.116) * scale
				for sign_x in [-1, 1]:
					var mid: Vector3 = (p + old) * 0.5 + side * sign_x * w * 0.72 + d * 0.056
					var tip: Vector3 = p + side * sign_x * w + d * 0.078 + U * w * 0.31
					var ridge := (tip + old) * 0.5 + U * 0.031
					face(old, mid, tip, ridge, c)
					face(old, ridge, tip, p, c.lightened(0.13))
			old = p


func reeds() -> void:
	for i in 19:
		var d := radial(i * 2.4)
		blade(d * 0.082 - U * 0.07, d, 0.78 + 0.41 * sin(i * 2.83), 0.38 + 0.16 * cos(i * 4.83),
			0.042, JADE if i % 2 else SEDGE)
	for i in 4:
		var d := radial(i * 2.4)
		var end := U * (1.08 + 0.19 * sin(i * 4.8)) + d * 0.28
		stalk(d * 0.13 - U * 0.07, end + U * 0.21, 0.014, LEAF)
		lathe(end, PackedVector2Array([Vector2(0.014, -0.02), Vector2(0.04, 0.02),
			Vector2(0.038, 0.16), Vector2(0.011, 0.19)]), Color("b86132"), 8)


func thrift() -> void:
	rosette(0.68, 18)
	for j in 8:
		var d := radial(j * 2.4)
		var p := d * (0.19 + 0.14 * cos(j * 2.8)) + U * (0.29 + 0.15 * cos(j * 1.9))
		stalk(d * 0.063 - U * 0.04, p, 0.009, JADE)
		var tint := ROSE if j % 3 else Color("ffd3ca")
		lathe(p, PackedVector2Array([Vector2(0.008, -0.022), Vector2(0.069, 0.024),
			Vector2(0.057, 0.057), Vector2(0.002, 0.072)]), tint, 6)
		for k in 7:
			var dir := radial(k * 2.4 + j)
			var b := p + dir * 0.065 + U * 0.047
			var a := U.cross(dir) * 0.03
			var lip := b + dir * 0.017 + U * 0.029
			var ridge := b - dir * 0.019 + U * 0.007
			face(p, b - a, lip, ridge, tint.lightened(0.24))
			face(p, ridge, lip, b + a, tint.lightened(0.43))


func shingle() -> void:
	for i in 9:
		var d := radial(i * 2.4)
		var r := 0.11 + 0.073 * sin(i * 4.37) + (0.12 if i == 0 else 0.0)
		var p := d * sqrt(float(i)) * 0.241 - U * r * 0.21
		var b := Basis(U, i * 1.81).scaled_local(Vector3(1.0, 0.71, 0.73))
		var tint := Color("7e8183").lerp(Color("ebcd9f"), 0.5 + 0.5 * sin(3.8 * i))
		lathe(p, PackedVector2Array([Vector2(r, -r * 0.6), Vector2(r, r * 0.37), Vector2(r * 0.76, r * 0.78),
			Vector2(0.001, r)]), tint, 6, BRASS, b)


func spikes() -> void:
	rosette(1.19, 14)
	for i in 4:
		var d := radial(i * 2.4)
		var peak := d * (0.27 + 0.18 * sin(i * 3.64)) + U * (1.04 + 0.26 * cos(i * 4.3))
		stalk(-U * 0.08, peak, 0.014, LEAF)
		var c := BELL if i != 2 else Color("f898ac")
		for j in 9:
			var p := peak * (0.55 + j * 0.055)
			var f := radial(2.4 * j)
			var axis := (f - U * (0.61 - 0.123 * j)).normalized()
			var w := 0.065 - j * 0.0037
			var base := axis_basis(axis)
			var tint := c.lightened(j * 0.051)
			lathe(p, PackedVector2Array([Vector2(0.012, 0.0), Vector2(w * 0.77, w),
				Vector2(w, w * 1.73)]), tint, 7, BASE, base)
			lathe(p, PackedVector2Array([Vector2(w, w * 1.73), Vector2(w * 0.69, w * 1.52)]),
				tint.lightened(0.42), 7, BASE, base)
			var lip := p + axis * w * 1.73
			for q in 3:
				var v := base * radial(q * TAU / 3.0)
				leaf(lip + v * w * 0.78, (v * 0.53 + axis * 0.36) * w, w * 0.48, tint.lightened(0.19), axis)
