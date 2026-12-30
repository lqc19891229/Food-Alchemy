extends Control
# Schematic, not chemical geometry: role colors persist across forming methods.
const COLORS=[Color("#68c9a9"),Color("#e1a46d"),Color("#82aed2"),Color("#c7a5e8")]
var foods:Array=[]
var op=""
func _ready():
	custom_minimum_size=Vector2(240,104);size_flags_horizontal=Control.SIZE_EXPAND_FILL
	mouse_filter=Control.MOUSE_FILTER_IGNORE;resized.connect(queue_redraw)
func show_formation(items:Array,method:String):
	foods=items.duplicate();op=method;queue_redraw()
func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("#12232a"))
	var center=size/2;var n=foods.size()
	if n==0:return
	var w=minf(size.x-28,220.0);var h=minf(size.y-24,76.0)
	match op:
		"混合":
			for i in range(n):
				if foods[i]=="":continue
				for j in range(5):
					var x=fmod(float(i*31+j*43),w-15)-w/2+7
					var y=fmod(float(i*21+j*17),h-12)-h/2+6
					draw_circle(center+Vector2(x,y),7,COLORS[i%COLORS.size()],true,-1,true)
		"包裹":
			if foods[0]!="":
				draw_arc(center,h/2,0,TAU,48,COLORS[0],9,true)
			for i in range(1,n):
				if foods[i]!="":draw_circle(center+Vector2((i-1.5)*16,0),10,COLORS[i%COLORS.size()],true,-1,true)
		"分层":
			for i in range(n):
				if foods[i]!="":
					var rh=h/n;draw_rect(Rect2(Vector2(center.x-w/2,center.y-h/2+rh*i+1),Vector2(w,rh-2)),COLORS[i%COLORS.size()])
		_:
			for i in range(n):
				if foods[i]!="":draw_circle(Vector2(center.x-w/2+w*(i+0.5)/n,center.y),13,COLORS[i%COLORS.size()],true,-1,true)
