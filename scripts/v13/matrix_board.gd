extends Control
const Matrix=preload("res://scripts/v13/reaction_matrix.gd")
const COLORS={"C":Color("#667984"),"O":Color("#a74c54"),"N":Color("#4679b9"),"P":Color("#be8a52"),"S":Color("#b2a94f")}
signal cell_clicked(p:Vector2i)
var state:Dictionary={}
var selected=Vector2i(-1,-1)

func _ready():
	custom_minimum_size=Vector2(550,390)
	size_flags_horizontal=Control.SIZE_EXPAND_FILL;size_flags_vertical=Control.SIZE_EXPAND_FILL
	resized.connect(queue_redraw)
func unit()->float:return minf((size.x-28)/Matrix.WIDTH,(size.y-36)/Matrix.HEIGHT)
func origin()->Vector2:return (size-Vector2(Matrix.WIDTH,Matrix.HEIGHT)*unit())/2+Vector2(0,4)
func center(p:Vector2i)->Vector2:return origin()+(Vector2(p)+Vector2(0.5,0.5))*unit()
func show_state(s:Dictionary,p:Vector2i):
	state=s;selected=p;queue_redraw()
func _gui_input(event):
	if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		var p=Vector2i(((event.position-origin())/unit()).floor())
		if p.x>=0 and p.x<Matrix.WIDTH and p.y>=0 and p.y<Matrix.HEIGHT:cell_clicked.emit(p);accept_event()
func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("#101c27"))
	var f=get_theme_default_font();var u=unit();var o=origin()
	for y in range(Matrix.HEIGHT):
		for x in range(Matrix.WIDTH):
			var p=Vector2i(x,y);var rect=Rect2(o+Vector2(p)*u+Vector2.ONE*2,Vector2.ONE*(u-4))
			draw_rect(rect,Color("#244257") if x==0 else Color("#203c32") if x>=Matrix.EXPORT_X else Color("#1a2a35"))
			if p==selected:draw_rect(rect,Color("#f0c77e"),false,3)
			draw_circle(center(p),1.8,Color("#4e6774"))
	for x in range(Matrix.WIDTH):
		draw_string(f,Vector2(center(Vector2i(x,0)).x-4,o.y-5),str(x+1),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#93aab5"))
	for y in range(Matrix.HEIGHT):
		draw_string(f,Vector2(o.x-13,center(Vector2i(0,y)).y+4),str(y+1),HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#93aab5"))
	if state.is_empty():return
	for e in state.edges:
		var a=center(e[0]);var b=center(e[1]);var normal=(b-a).normalized().orthogonal()
		for j in range(int(e[2])):
			var shift=normal*(j-(int(e[2])-1)*0.5)*5
			draw_line(a+shift,b+shift,Color("#d0dfdf"),3,true)
	for p in state.atoms:
		var el=state.atoms[p];var pos=center(p);var radius=u*0.30
		draw_circle(pos,radius,COLORS.get(el,Color("#526f78")))
		draw_arc(pos,radius,0,TAU,32,Color("#d1e0df"),1.2,true)
		draw_string(f,pos+Vector2(-f.get_string_size(el,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x/2,6),el,HORIZONTAL_ALIGNMENT_LEFT,-1,19,Color.WHITE)
		if state.sealed:
			var h=int(Matrix.Chemistry.VALENCE[el])
			for e in state.edges:
				if p in [e[0],e[1]]:h-=int(e[2])
			if h>0:
				var badge_text="H"+str(h);var bp=pos+Vector2(radius*0.5,-radius*0.75)
				draw_rect(Rect2(bp-Vector2(2,10),Vector2(22,14)),Color("#244b45"))
				draw_string(f,bp,badge_text,HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("#a5efcf"))
