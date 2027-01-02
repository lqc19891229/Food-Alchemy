extends Control
signal slot_pressed(slot:int,erase:bool)
const Position=preload("res://scripts/research/position_data.gd")
var tokens:Array=[]
var level:int=1
func _ready():
	custom_minimum_size=Vector2(330,315)
	mouse_filter=Control.MOUSE_FILTER_STOP
func configure(values:Array,unlocked:int):
	tokens=values
	level=unlocked
	queue_redraw()
func radius()->float:return minf(size.x/7.0,size.y/5.7)
func center(i:int)->Vector2:
	var r:float=radius()
	return size/2.0 if i==0 else size/2.0+Vector2.from_angle(-PI/2+(i-1)*PI/3)*sqrt(3.0)*r
func hexagon(i:int)->PackedVector2Array:
	var p=PackedVector2Array()
	for j in range(6):p.append(center(i)+Vector2.from_angle(j*PI/3)*(radius()-2))
	return p
func _draw():
	if tokens.size()!=7:return
	for i in range(7):
		var p:PackedVector2Array=hexagon(i)
		var token:String=tokens[i]
		var unlocked:bool=i<level
		var fill:Color=Color("#263b45") if unlocked else Color("#192832")
		if unlocked and not token.is_empty():fill=Position.Modules.family(token).darkened(0.15)
		draw_colored_polygon(p,fill)
		p.append(p[0])
		draw_polyline(p,Color("#d5aa66") if unlocked else Color("#38505b"),2,true)
		var color:Color=Color("#f4e5cc") if unlocked else Color("#71828b")
		var f:Font=get_theme_default_font()
		var n:String=str(i+1)+"号位"
		var label:String=("空" if token.is_empty() else Position.label(token)) if unlocked else "锁定"
		draw_string(f,center(i)+Vector2(-f.get_string_size(n,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x/2,-5),n,HORIZONTAL_ALIGNMENT_LEFT,-1,14,color)
		draw_string(f,center(i)+Vector2(-f.get_string_size(label,HORIZONTAL_ALIGNMENT_LEFT,-1,14).x/2,15),label,HORIZONTAL_ALIGNMENT_LEFT,-1,14,color)
func _gui_input(event:InputEvent):
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		for i in range(level):
			if Geometry2D.is_point_in_polygon(event.position,hexagon(i)):
				slot_pressed.emit(i,event.button_index==MOUSE_BUTTON_RIGHT)
				accept_event()
				return
