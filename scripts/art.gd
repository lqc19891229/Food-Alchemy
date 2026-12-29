@tool
extends Control
## Small original vector-style icons drawn with Godot primitives; no external assets.
var key := "tofu"
var tint := Color("e8d6aa")
var mode := "food"
var face := 0
var shape := ""

func setup(p_key: String, p_tint: Color, p_mode: String = "food", p_face: int = 0, p_shape: String = "") -> void:
	key = p_key
	tint = p_tint
	mode = p_mode
	face = p_face
	shape = p_shape
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	queue_redraw()

func _draw() -> void:
	var s := minf(size.x, size.y) / 80.0
	if s <= 0.0: return
	draw_set_transform(size / 2.0, 0.0, Vector2(s,s))
	var dark := Color("17242f")
	var shine := tint.lightened(0.27)
	if mode == "guest":
		draw_circle(Vector2(0,2),36,Color("263d4a"))
		draw_circle(Vector2(0,2),34,Color("344e58"),false,2.0,true)
		draw_rect(Rect2(-24,18,48,22),tint.darkened(0.48))
		if face == 1:
			draw_rect(Rect2(-22,-25,44,42),tint)
			draw_rect(Rect2(-17,-16,34,15),dark)
			draw_rect(Rect2(-13,-12,9,7),Color("83e5e0"))
			draw_rect(Rect2(4,-12,9,7),Color("83e5e0"))
			draw_line(Vector2(0,-25),Vector2(0,-34),tint,3.0,true)
			draw_circle(Vector2(0,-34),4,Color("f4c478"))
		else:
			draw_circle(Vector2(0,-6),24,tint)
			if face == 0 or face == 4:
				draw_colored_polygon(PackedVector2Array([Vector2(-22,-16),Vector2(-26,-33),Vector2(-9,-24)]),tint)
				draw_colored_polygon(PackedVector2Array([Vector2(22,-16),Vector2(26,-33),Vector2(9,-24)]),tint)
			elif face == 2:
				draw_line(Vector2(-12,-24),Vector2(-18,-34),tint,3.0,true)
				draw_line(Vector2(12,-24),Vector2(18,-34),tint,3.0,true)
				draw_circle(Vector2(-18,-34),4,shine)
				draw_circle(Vector2(18,-34),4,shine)
			for x in [-9,9]:
				draw_circle(Vector2(x,-9),6,dark)
				draw_circle(Vector2(x+1,-11),2,Color.WHITE)
			draw_arc(Vector2(0,1),8,0.2,PI-0.2,12,dark,2.0,true)
		return
	if mode == "station":
		if key == "board":
			draw_rect(Rect2(-32,-14,64,37),Color("a37349"))
			draw_rect(Rect2(-30,-12,60,32),Color("cd9c63"))
			for y in [-5,8,15]: draw_line(Vector2(-27,y),Vector2(26,y),Color("ad7d4c"),1.4,true)
			draw_colored_polygon(PackedVector2Array([Vector2(-21,-18),Vector2(18,-2),Vector2(9,7),Vector2(-25,-10)]),Color("d9e5ec"))
			draw_line(Vector2(16,0),Vector2(29,7),Color("314453"),6.0,true)
		elif key == "wok":
			draw_line(Vector2(21,-3),Vector2(37,-19),Color("a8c0cc"),6.0,true)
			draw_circle(Vector2(0,1),29,Color("526777"))
			draw_circle(Vector2(0,0),25,Color("17242f"))
			draw_arc(Vector2(0,0),22,0.2,PI-0.2,20,Color("78949f"),2.8,true)
			for x in [-12,0,12]: draw_colored_polygon(PackedVector2Array([Vector2(x-5,36),Vector2(x,22),Vector2(x+5,36)]),Color("e8a45b"))
		else:
			draw_rect(Rect2(-27,-8,54,35),Color("90a9ad"))
			draw_rect(Rect2(-23,-6,46,30),Color("bcd1d0"))
			draw_line(Vector2(-34,-4),Vector2(-26,-4),tint,5.0,true)
			draw_line(Vector2(26,-4),Vector2(34,-4),tint,5.0,true)
			draw_line(Vector2(-30,-9),Vector2(30,-9),Color("d6e4e3"),5.0,true)
			draw_line(Vector2(-10,-12),Vector2(-4,-18),Color("d6e4e3"),3.0,true)
			draw_line(Vector2(-4,-18),Vector2(5,-18),Color("d6e4e3"),3.0,true)
			draw_line(Vector2(5,-18),Vector2(10,-12),Color("d6e4e3"),3.0,true)
		return
	if shape != "":
		if shape in ["block","dice"]:
			var piece_size := 15.0 if shape == "dice" else 23.0
			var positions := [Vector2(-15,-10),Vector2(12,-12),Vector2(-13,13),Vector2(14,12)]
			for pos in positions:
				draw_rect(Rect2(pos-Vector2.ONE*piece_size/2.0,Vector2.ONE*piece_size),tint.darkened(0.22))
				draw_rect(Rect2(pos-Vector2.ONE*piece_size/2.0,Vector2(piece_size,piece_size*0.68)),shine)
		elif shape == "slice":
			for i in range(4):
				var pos := Vector2(-17+i*11,-11+i*7)
				draw_colored_polygon(PackedVector2Array([pos+Vector2(-12,-6),pos+Vector2(13,-9),pos+Vector2(22,6),pos+Vector2(-4,11)]),tint.darkened(0.10+float(i)*0.035))
				draw_line(pos+Vector2(-10,-5),pos+Vector2(12,-8),shine,2.0,true)
		elif shape in ["strip","segment"]:
			var width := 5.0 if shape == "strip" else 12.0
			for i in range(5):
				var pos := Vector2(-22+i*11,-17+int(i%2)*7)
				draw_line(pos,pos+Vector2(13,36),tint.darkened(0.18),width+2.0,true)
				draw_line(pos,pos+Vector2(13,36),shine,width,true)
		elif shape == "ring":
			for pos in [Vector2(-12,-9),Vector2(14,1),Vector2(-9,15)]:
				draw_arc(pos,12,0,TAU,32,tint,6.0,true)
				draw_arc(pos,12,PI,TAU,16,shine,2.0,true)
		else:
			for i in range(20):
				var pos := Vector2(float((i*19)%47)-23.0,float((i*13)%39)-19.0)
				draw_circle(pos,4.0,tint.darkened(float(i%3)*0.12))
		return
	if key == "dish":
		draw_circle(Vector2.ZERO,33,Color("a8c3cb"))
		draw_circle(Vector2.ZERO,29,Color("e9e7d9"))
		draw_circle(Vector2.ZERO,22,Color("ad693f"))
		for i in range(7):
			var a := float(i)*TAU/7.0
			var p := Vector2(cos(a),sin(a))*13.0
			draw_rect(Rect2(p-Vector2(5,4),Vector2(10,8)),Color("f1cb8a"))
			draw_circle(p+Vector2(3,1),2,Color("78ad78"))
	elif key in ["salt","beanpaste","garlic","stock","pepper","chili","sugar","vinegar","soy","pickled_pepper","oyster_sauce","black_bean_sauce","dried_scallop","sweet_bean_paste","scallion_oil","yellow_bean_paste"]:
		if key in ["chili","pickled_pepper"]:
			draw_colored_polygon(PackedVector2Array([Vector2(-30,10),Vector2(-11,8),Vector2(0,-10),Vector2(23,-13),Vector2(26,0),Vector2(13,14),Vector2(-8,19)]),tint)
			draw_line(Vector2(21,-12),Vector2(29,-21),Color("7daa6e"),4.0,true)
		else:
			draw_rect(Rect2(-21,-17,42,45),tint.darkened(0.18))
			draw_rect(Rect2(-17,-13,34,35),tint)
			draw_rect(Rect2(-23,-25,46,10),Color("a9bbc0"))
			draw_rect(Rect2(-12,0,24,13),shine)
	elif key == "tofu":
		for pos in [Vector2(-13,8),Vector2(8,11),Vector2(2,-11)]:
			draw_rect(Rect2(pos-Vector2(12,9),Vector2(24,20)),tint.darkened(0.20))
			draw_rect(Rect2(pos-Vector2(12,12),Vector2(24,15)),shine)
	elif key in ["beef","pork","chicken"]:
		draw_circle(Vector2(-8,2),25,tint)
		draw_circle(Vector2(11,4),20,tint)
		draw_arc(Vector2(-8,2),17,0.2,PI*1.5,22,shine,3.0,true)
		draw_line(Vector2(3,-12),Vector2(11,16),shine,3.0,true)
	elif key == "egg":
		draw_set_transform(size/2.0,0,Vector2(s*0.76,s))
		draw_circle(Vector2.ZERO,27,tint)
		draw_circle(Vector2(-4,-5),17,shine)
	elif key == "mushroom":
		for x in [-14,12]:
			draw_rect(Rect2(x-5,2,10,21),shine)
			draw_circle(Vector2(x,-3),16,tint)
			draw_rect(Rect2(x-16,-2,32,8),tint)
	elif key == "shrimp":
		draw_arc(Vector2(0,-3),20,-0.75,PI*1.35,30,tint,19.0,true)
		for a in [0.0,0.65,1.3,1.95,2.6]:
			var dir := Vector2(cos(a),sin(a))
			draw_line(Vector2(0,-3)+dir*12.0,Vector2(0,-3)+dir*28.0,shine,2.0,true)
		draw_colored_polygon(PackedVector2Array([Vector2(-19,-18),Vector2(-35,-25),Vector2(-34,-4)]),tint)
	elif key in ["green_bean","scallion"]:
		for i in range(4):
			var start := Vector2(-24+i*13,25)
			draw_line(start,start+Vector2(14,-46),tint.darkened(0.12),8.0,true)
			draw_line(start,start+Vector2(14,-46),shine,4.0,true)
			if key=="scallion": draw_line(start,start+Vector2(4,-14),Color("e4e6ca"),7.0,true)
	else:
		draw_circle(Vector2(-6,3),25,tint)
		draw_circle(Vector2(7,4),18,tint)
		draw_circle(Vector2(-12,-6),8,shine)
		draw_line(Vector2(0,-19),Vector2(0,-29),Color("7dba78"),5.0,true)
