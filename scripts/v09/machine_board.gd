extends Control
signal cell_clicked(position:Vector2i,remove:bool)
const Model=preload("res://scripts/v09/machine_model.gd")
const COLORS={"input":Color("#457b8e"),"belt":Color("#516478"),"bond":Color("#a48645"),"break":Color("#a15c65"),"polymer":Color("#795e9b"),"split":Color("#5074a6"),"tissue":Color("#478b86"),"output":Color("#3e8963"),"buffer":Color("#617b9a"),"router":Color("#3b8d96"),"gate":Color("#ac7458"),"recycle":Color("#568762")}
var model=Model.new()
var layout:Dictionary={}
var runtime:Dictionary={}
var selection=Vector2i(-1,-1)

func _ready():
	custom_minimum_size=Vector2(430,430)
	size_flags_horizontal=Control.SIZE_EXPAND_FILL
	size_flags_vertical=Control.SIZE_EXPAND_FILL
	mouse_filter=Control.MOUSE_FILTER_STOP
	resized.connect(queue_redraw)

func bounds()->Rect2:
	var edge=minf(size.x,size.y)-8
	return Rect2(Vector2((size.x-edge)/2,(size.y-edge)/2),Vector2(edge,edge))

func update_board(tiles:Dictionary,selected:Vector2i,state:Dictionary):
	layout=tiles;selection=selected;runtime=state;queue_redraw()

func _gui_input(event):
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		var r=bounds()
		if not r.has_point(event.position):return
		var p=Vector2i(floor((event.position.x-r.position.x)/r.size.x*10),floor((event.position.y-r.position.y)/r.size.y*10))
		if model.inside(p):cell_clicked.emit(p,event.button_index==MOUSE_BUTTON_RIGHT)
		accept_event()

func _draw():
	var r=bounds();var step=r.size.x/10.0
	if step<2:return
	var font=get_theme_default_font()
	draw_rect(r,Color("#0d1b23"))
	for y in range(10):
		for x in range(10):
			var p=Vector2i(x,y);var k=model.key(p)
			var cell=Rect2(r.position+Vector2(x,y)*step+Vector2(1,1),Vector2(step-2,step-2))
			var center=cell.get_center()
			draw_rect(cell,Color("#1b303b"))
			if layout.has(k):
				var d=layout[k];var color=COLORS.get(d.type,Color("#596575"))
				draw_rect(cell.grow(-2),color)
				var txt=model.device_short(d.type)
				var fs=clampi(int(step*0.36),10,20)
				draw_string(font,center+Vector2(-font.get_string_size(txt,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x/2,4),txt,HORIZONTAL_ALIGNMENT_LEFT,-1,fs,Color.WHITE)
				if not model.sink_device(d.type):
					var direction=Vector2(Model.DIRS[d.dir]);var tip=center+direction*step*0.40
					draw_colored_polygon(PackedVector2Array([tip,tip-direction*7+direction.orthogonal()*4,tip-direction*7-direction.orthogonal()*4]),Color("#e2eee9"))
				if model.side_port(d.type):
					var direction=Vector2(Model.DIRS[posmod(d.dir+1,4)]);var tip=center+direction*step*0.40
					draw_colored_polygon(PackedVector2Array([tip,tip-direction*7+direction.orthogonal()*4,tip-direction*7-direction.orthogonal()*4]),Color("#e4bd69"))
				if not runtime.is_empty() and runtime.boxes.has(k):
					var b=runtime.boxes[k]
					var n=model.total(b.in)+model.total(b.out)+model.total(b.side)
					if n>0:
						var t=str(n);var ts=10
						draw_rect(Rect2(cell.position+Vector2(2,2),Vector2(font.get_string_size(t,HORIZONTAL_ALIGNMENT_LEFT,-1,ts).x+4,13)),Color("#0b212b"))
						draw_string(font,cell.position+Vector2(4,12),t,HORIZONTAL_ALIGNMENT_LEFT,-1,ts,Color.WHITE)
					if b.status=="出口阻塞":draw_rect(cell.grow(-1),Color("#ffae61"),false,2)
			if selection==p:draw_rect(cell.grow(-1),Color("#e7f4d7"),false,2.5)
