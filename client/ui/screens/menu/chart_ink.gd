extends RefCounted
## Ink, enamel and gold drawings in the coordinate system of the open book.
const Fonts := preload("res://ui/theme/mv_fonts.gd")
const DARK := Color("1b3446")
const GOLD := Color("f9d48b")
const BONE := Color("fff4d7")
const MINT := Color("9cfff0")
const Symbols := {
	"ancientTree":"grove", "swingTree":"grove","fallenGiant":"grove","snags":"grove","apiary":"grove","flowerValley":"flower",
	"pier":"wave","tarn":"wave","cragFalls":"wave","boathouse":"wave","well":"wave",
	"bridgeRuin":"arch","aqueduct":"arch","trilithons":"arch","stoneCircle":"arch","dolmen":"arch",
	"watchtower":"spire","lighthouse":"spire","beaconKeep":"spire","windmills":"mill",
	"farmstead":"roof","chapelRuin":"roof","shepherdHut":"roof","hermitCottage":"roof","wayShrine":"roof"
}


static func text(ci: CanvasItem, p: Vector2, s: String, size: int, col: Color, width := 86.0) -> void:
	var f := Fonts.face("display",600,0.035,size)
	ci.draw_string(f,p-Vector2(width*0.5,0),s,HORIZONTAL_ALIGNMENT_CENTER,width,size,col)


static func line(ci: CanvasItem, pts: Array, col: Color, w := 1.34) -> void:
	var path := PackedVector2Array()
	for point in pts:
		path.append(Vector2(point[0],point[1]))
	ci.draw_polyline(path,col,w,true)


static func enamel(ci: CanvasItem, key: String, r: float, hover: bool, rumour: bool) -> void:
	var ink := DARK
	var kind: String = Symbols.get(key,"hill")
	var paper := GOLD if hover else BONE
	if rumour:
		paper = Color("b5efee")
	if hover or r > 10:
		ci.draw_circle(Vector2.ZERO,r+3.8,Color(DARK,0.28),true,-1,true)
	ci.draw_circle(Vector2(0,1.5),r+1.5,Color(DARK,0.48),true,-1,true)
	ci.draw_circle(Vector2.ZERO,r+0.9,ink,true,-1,true)
	ci.draw_circle(Vector2.ZERO,r,paper,true,-1,true)
	ci.draw_circle(Vector2.ZERO,r-1.4,Color("186064") if not rumour else DARK,true,-1,true)
	if r>10:
		for i in 4:
			var d := Vector2.UP.rotated(i*PI*0.5)
			ci.draw_circle(d*r,1.42,GOLD,true,-1,true)
	ci.draw_set_transform(Vector2.ZERO,0,Vector2.ONE*(r/10.0))
	if rumour:
		line(ci,[[-6,-3],[0,-1],[6,-3],[0,4],[-6,-3]],paper)
		line(ci,[[0,-1],[0,4]],paper)
	else:
		match kind:
			"grove":
				ci.draw_line(Vector2(0,-2),Vector2(0,6),paper,1.7,true)
				for p in [Vector2(-3,-1),Vector2(3,-1),Vector2(0,-3.4)]:
					ci.draw_circle(p,2.99,paper,true,-1,true)
				line(ci,[[-4,5],[4,5]],paper)
			"flower","mill":
				for j in (5 if kind=="flower" else 4):
					var v := Vector2.UP.rotated(j*TAU/(5 if kind=="flower" else 4)+0.36)
					if kind=="flower":
						ci.draw_circle(v*4.24,2.23,paper,true,-1,true)
					else:
						ci.draw_colored_polygon(PackedVector2Array([v*1.05,v*6.5,v*5.56+v.orthogonal()*3.16]),paper)
				ci.draw_circle(Vector2.ZERO,1.23,GOLD,true,-1,true)
			"wave":
				for h in [-3,1,5]:
					line(ci,[[-6,h],[-3,h-2],[0,h],[3,h-2],[6,h]],paper,1.53)
			"arch":
				line(ci,[[-5,5],[-5,-3],[5,-3],[5,5]],paper,2.33)
				line(ci,[[-6,-5],[6,-5]],paper)
				ci.draw_arc(Vector2(0,4),3,PI,TAU,12,paper,1.46,true)
			"spire":
				line(ci,[[-4,6],[-2,0],[-2,-4],[0,-6],[2,-4],[2,0],[4,6],[-4,6]],paper)
				line(ci,[[-6,-1],[6,-1]],GOLD,1.74)
			"roof":
				line(ci,[[-6,1],[0,-5],[6,1]],paper,2.3)
				line(ci,[[-4,0],[-4,5],[4,5],[4,0]],paper)
			_:
				line(ci,[[-6,4],[-1,-5],[2,1],[4,-2],[6,4],[-6,4]],paper,1.7)
	ci.draw_set_transform(Vector2.ZERO)


static func compass(ci: CanvasItem, c: Vector2) -> void:
	ci.draw_circle(c,26,Color(DARK,0.82),true,-1,true)
	for r in [21,25]:
		ci.draw_arc(c,r,0,TAU,64,Color(GOLD,0.8),0.94,true)
	for i in 32:
		var d := Vector2.UP.rotated(i*TAU/32)
		ci.draw_line(c+d*21,c+d*(24 if i%4==0 else 22),BONE,0.8,true)
	for i in 8:
		var d := Vector2.UP.rotated(i*PI*0.25)
		var edge := d.orthogonal()*4.12
		var k := 11 if i%2 else 21
		var tip := c+d*k
		ci.draw_colored_polygon(PackedVector2Array([c,tip,c+edge]),GOLD if i==0 else BONE)
		ci.draw_colored_polygon(PackedVector2Array([c,tip,c-edge]),Color("e07952") if i==0 else Color("61948f"))
	ci.draw_circle(c,3,DARK,true,-1,true)
	ci.draw_circle(c,1.9,GOLD,true,-1,true)
	ci.draw_circle(c+Vector2.UP*28,8, DARK, true,-1,true)
	text(ci,c+Vector2.UP*24,G.t("chart.north"),11,BONE,25)


static func cartouche(ci: CanvasItem, rect: Rect2) -> void:
	var c := rect.get_center()
	var a := rect.size.x*0.5
	var b := rect.size.y*0.5
	var pts := PackedVector2Array([Vector2(-a,0),Vector2(-a+b,-b),Vector2(a-b,-b),
		Vector2(a,0),Vector2(a-b,b),Vector2(-a+b,b),Vector2(-a,0)])
	for i in pts.size():
		pts[i]+=c
	ci.draw_colored_polygon(pts, Color(DARK,0.9))
	ci.draw_polyline(pts,Color(GOLD,0.88),1.1,true)


static func ruler(ci: CanvasItem, scale: float, h: float) -> void:
	var metre := 50
	for n in [1000,500,250,100]:
		if n*scale < 113:
			metre=n
			break
	var p := Vector2(23,h-19)
	var w := metre*scale
	cartouche(ci, Rect2(p.x-14,p.y-16,w+75,24))
	ci.draw_rect(Rect2(p.x,p.y-3,w,3),BONE)
	ci.draw_rect(Rect2(p.x+0.5,p.y-2.5,w*0.5,2),DARK)
	for i in 3:
		var x := p + Vector2.RIGHT*i*w*0.5
		ci.draw_line(x,x-Vector2.DOWN*6,BONE,1.1,true)
	text(ci,p+Vector2(w+25,0),G.t("chart.m",{"n":metre}),11,BONE,50)


static func dashed(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, spacing := 9.0) -> void:
	var len := a.distance_to(b)
	if len < 2:
		return
	var d := (b-a)/len
	for i in ceili(len/spacing):
		var p := a+d*i*spacing
		var q := a+d*minf(len,(i+0.57)*spacing)
		ci.draw_line(p,q,Color(DARK,0.66),3.0,true)
		ci.draw_line(p,q,col,1.68,true)
