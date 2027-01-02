extends Control
const Research=preload("res://scripts/research/research_data.gd")
signal tile_action(slot:int,token:String,remove:bool)
var coordinates:Array=[]
var tokens:Array=[]
var radius:int=1
var selected_token:String=""
var hover:int=-1
var tile_names:Dictionary={}

func configure(r:int,b:Array):
	radius=r
	coordinates=Research.coords(r)
	tokens=b
	queue_redraw()

func _ready():
	custom_minimum_size=Vector2(400,315)
	mouse_filter=Control.MOUSE_FILTER_STOP
	mouse_exited.connect(func():hover=-1;queue_redraw())
	resized.connect(queue_redraw)

func hex_size()->float:
	return minf((size.x-16)/(sqrt(3.0)*(2*radius+1)),(size.y-20)/(3*radius+2))*0.94

func center_at(i:int)->Vector2:
	var c:Vector2i=coordinates[i]
	var s:float=hex_size()
	return size/2.0+Vector2(s*sqrt(3.0)*(c.x+c.y/2.0),s*1.5*c.y)

func points(i:int,scale_factor:float=0.93)->PackedVector2Array:
	var out=PackedVector2Array()
	for j in range(6):
		var angle:float=deg_to_rad(60.0*j+30.0)
		out.append(center_at(i)+Vector2(cos(angle),sin(angle))*hex_size()*scale_factor)
	return out

func hit(pos:Vector2)->int:
	for i in range(coordinates.size()):
		if Geometry2D.is_point_in_polygon(pos,points(i,1.0)):return i
	return -1

func token_name(token:String)->String:
	if not tile_names.has(token):tile_names[token]=Research.label(token)
	return tile_names[token]

func token_color(token:String)->Color:return Research.family(token)

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("#0e1a22"))
	for x in range(0,int(size.x),18):draw_line(Vector2(x,0),Vector2(x,size.y),Color("#1c2c35"))
	for y in range(0,int(size.y),18):draw_line(Vector2(0,y),Vector2(size.x,y),Color("#1c2c35"))
	var font:Font=get_theme_default_font()
	for i in range(coordinates.size()):
		var poly:PackedVector2Array=points(i)
		var token:String=str(tokens[i])
		var fill:Color=Color("#243944") if token.is_empty() else token_color(token)
		if i==hover:fill=fill.lightened(0.17)
		draw_colored_polygon(poly,fill)
		var border:Color=Color("#e5bf83") if i==0 or i==hover else Color("#70918e")
		poly.append(poly[0])
		draw_polyline(poly,border,2.0 if i==0 else 1.0,true)
		var label:String="核心" if i==0 else str(i)
		if not token.is_empty():
			label=token.trim_prefix("e:") if token.begins_with("e:") else token_name(token)
		var font_size:int=14 if radius==1 else 12
		var limit:float=hex_size()*1.62
		if font.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size).x>limit:
			label=label.left(3) if radius==2 else label.left(5)
		var center:Vector2=center_at(i)
		var color:Color=Color("#c4d3d4") if token.is_empty() else Color("#102129")
		draw_string(font,center+Vector2(-limit/2,5),label,HORIZONTAL_ALIGNMENT_CENTER,limit,font_size,color)

func _gui_input(event:InputEvent):
	if event is InputEventMouseMotion:
		hover=hit(event.position)
		tooltip_text=token_name(tokens[hover]) if hover>=0 and tokens[hover]!="" else ("核心格" if hover==0 else "空白格")
		queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		var slot:int=hit(event.position)
		if slot<0:return
		if event.button_index==MOUSE_BUTTON_LEFT:
			tile_action.emit(slot,selected_token,false)
			accept_event()
		elif event.button_index==MOUSE_BUTTON_RIGHT:
			tile_action.emit(slot,"",true)
			accept_event()

func _can_drop_data(at_position:Vector2,data:Variant)->bool:
	return hit(at_position)>=0 and data is Dictionary and data.get("research_tile") is String

func _drop_data(at_position:Vector2,data:Variant):
	var slot:int=hit(at_position)
	if slot>=0:tile_action.emit(slot,data.research_tile,false)
