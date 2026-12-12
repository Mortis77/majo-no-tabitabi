extends "res://systems/world/atelier_mesh.gd"
## Sculpted paper and hammered metal. +Z is the direction of the fork.
const WING := 7
const FEATHER := 8
const ENAMEL := 9
const GOLD := Color("ffd471")
const PAPER := Color("fff8d3")
const NIGHT := Color("1e3049")


func post(dye: Color, low: bool) -> void:
	var pole := PackedVector2Array([Vector2(0.22,-0.6), Vector2(0.19,0.48),
		Vector2(0.11,0.66), Vector2(0.075,3.98), Vector2(0.012,4.39)])
	lathe(Vector3.ZERO,pole,OAK,8)
	for h in [0.55,2.37,3.11,3.91]:
		hoop(U*h,0.178-h*0.021,0.041,GOLD,Basis.IDENTITY,10)
	beam(Vector3(0,3.53,-0.72),Vector3(0,3.53,1.63),0.115,NIGHT)
	beam(U*2.62,Vector3(0,3.53,0.91),0.074,OAK)
	bead(Vector3(0,3.53,1.66),0.12,0.148,GOLD,BRASS)
	# Point the cut end along the first bend.
	for side in [-1,1]:
		var o := Vector3(side*0.065,3.53,0.0)
		var tip := o+F*2.01
		face(o+U*0.21-F*0.5,o-U*0.21-F*0.5,o-U*0.21+F*1.4,o+U*0.21+F*1.4,dye)
		face(o+F*1.38+U*0.36,o+F*1.26,o+F*1.38-U*0.36,tip,GOLD,BRASS)
		for k in 3:
			var p: Vector3 = o+R*side*0.011+F*(0.36+k*0.29)
			face(p-U*0.1,p-F*0.083,p+U*0.1,p+F*0.083,PAPER,ENAMEL)
	beam(Vector3(0,3.5,-0.45),Vector3(0,2.71,-0.45),0.022,GOLD)
	lamp(Vector3(0,2.53,-0.45),1.36)
	hoop(U*4.06,0.39,0.048,GOLD,Basis(R,F,-U),20)
	bead(U*4.06,0.16,0.28,dye,ENAMEL)
	_flight(U*4.66+F*0.26,1.15,dye,0)
	_ribbon(Vector3(0,3.43,-0.29),2.7,0.21,dye,0.16,0.84)
	_ribbon(Vector3(0,3.42,-0.21),2.1,0.115,PAPER,-0.37,0.96)
	if not low:
		flowers(Vector3(-0.31,0.04,0.17),1.65,3,dye)
		flowers(Vector3(0.34,0.0,-0.33),1.94,7,GOLD)


func flock(dye: Color, low: bool) -> void:
	for i in (3 if low else 5):
		var rank := ceilf(i * 0.5)
		var off := Vector3(rank * (4 if i%2 else -4), 0.63*i, -rank*3.7)
		_flight(off, 2.2 - i*0.16, dye if i < 3 else PAPER, 0)


func way(p: Vector3, d: Vector3, dye: Color, seed: int, rise: float) -> void:
	var side := U.cross(d)
	for k in 3:
		var o := p + (d * 1.3 + side * 0.44) * k
		var y := 1.06 + k * (0.39 + rise * 0.5) + 0.21 * sin(seed*7.11)
		# A pair of leaves folded into migrating letters.
		var c := o + U * y
		for s in [-1,1]:
			var a: Vector3 = c + side*(0.54*s) + U*(0.19+0.12*k)
			face(c+d*0.24, c-d*0.19, a-d*0.16, a+d*0.08, PAPER if k==1 else dye,FEATHER,0,0.23)
		bead(c,0.072,0.1,GOLD,ENAMEL)
	flowers(p-U*0.064,1.8,seed,dye)


# Pleated, swept wings with an ivory leading edge, gold lap seams and
# two notched tails. The lifted shoulders leave the chest visible from below.
func _flight(o: Vector3, s: float, tint: Color, form: int) -> void:
	var butterfly := form == 3 or form == 5
	for side in [-1,1]:
		var h: Vector3 = R * side
		for j in 9:
			var a := j / 9.0
			var b := (j+1) / 9.0
			var p := _fan(a,h,butterfly,form)
			var q := _fan(b,h,butterfly,form)
			# Bank the main sail towards a rider approaching head-on.
			if s > 8.0:
				p.y += p.z * 0.48 + 0.21 * side * p.x
				q.y += q.z * 0.48 + 0.21 * side * q.x
			var rib := U * (0.031 if j%2 == 0 else -0.031)
			var c := o + F * (0.16 - 0.43*a)*s
			var d := o + F * (0.16 - 0.43*b)*s
			var paint := tint if j%3 else tint.lightened(0.29)
			var m := c.lerp(o+p*s,0.68) + rib*s
			var n := d.lerp(o+q*s,0.68) - rib*s
			face(c,m,n,d,paint.darkened(0.24),WING)
			face(m,m.lerp(o+p*s,0.79),n.lerp(o+q*s,0.79),n,PAPER if j == 0 or j==6 else paint,WING)
			face(m.lerp(o+p*s,0.79),o+p*s,o+q*s,n.lerp(o+q*s,0.79),GOLD if j!=5 else NIGHT,WING)
			if j%2==0:
				var edge := (d-c)*0.077
				face(c,m,o+p*s+edge,m+edge+h*0.009*s,GOLD,WING)
		var tip := o + (h*0.39 - F*0.86 + U*0.17)*s
		face(o, o - F*s*0.37, tip, tip+F*0.26*s, tint, WING)
		_ribbon(tip, s*(1.55 if side < 0 else 2.2),s*(0.087 if s>8 else 0.051),tint if side<0 else GOLD,side*0.29,0.41)
	lathe(o,PackedVector2Array([Vector2(0.002,-0.55)*s,Vector2(0.112,0.03)*s,
		Vector2(0.069,0.19)*s,Vector2(0.002,0.44)*s]),PAPER,7,ENAMEL,Basis(R,F,-U))
	bead(o-U*0.057*s,s*0.079,s*0.113,GOLD,BRASS)


func _fan(t: float, h: Vector3, lobes: bool, form: int) -> Vector3:
	var v := 1.0 - pow(t,1.6)*0.82
	var l := 0.95 - 0.81*t
	if lobes:
		v = 0.69+0.27*sin(t*PI*2.25)+t*0.11
		l = 0.71-1.4*t
	elif form==2 or form==4:
		v = 0.3+sin(t*PI)*0.74
		l = 0.36-t*0.96
	return h*v + U*(0.1+0.24*v-0.16*t) + F*(l-0.46)


func _ribbon(p: Vector3, length: float, w: float, dye: Color, side: float, drop: float) -> void:
	var old := p
	var edge := R*w*0.6
	for j in range(1,17):
		var u := j/16.0
		var v := (j-1)/16.0
		var end := p + Vector3(side*u + sin(u*7.1)*0.09,-drop*u+sin(u*6.3)*0.073,-u) * length
		var e := (R*(0.7+0.28*cos(u*7.0)) + U*0.72*sin(u*8.0)) * w * (1.0-u*0.93)
		face(old-edge,old+edge,end+e,end-e,GOLD if j==5 or j==13 else dye,SILK,v,u)
		old=end
		edge=e


func sky(family: int, tint: Color, low: bool) -> void:
	if family == 2 or family == 4:
		# A broken sun clock hanging above the northern ruins.
		for j in 3:
			var b := Basis(U, j*1.144)*Basis(R, 1.21-0.25*j)
			hoop(Vector3.ZERO,10.8-j*1.8,0.42 if j==0 else 0.28,GOLD if j!=1 else tint,b,42,ENAMEL)
			for k in 4:
				var d := b*radial(k*PI*0.5)
				bead(d*(10.8-j*1.8),0.59,1.3,tint if j!=1 else PAPER,ENAMEL)
		bead(Vector3.ZERO,2.1,5.6,tint,ENAMEL)
		_ribbon(-U*4.8,13.0,0.96,tint,0.55,0.76)
	else:
		_flight(Vector3.ZERO,12.8 if family!=0 else 10.4,tint,family)
	for i in (2 if low else 5):
		var d := radial(i*1.73+0.3)
		_flight(d*(13.8+i*2.0)+U*(-7+2.4*i),1.48+i*0.26,PAPER if i%2 else tint,0)
