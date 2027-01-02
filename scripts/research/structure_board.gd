extends "res://scripts/research/research_hex_board.gd"
signal focus_changed(slot:int)
signal tile_move(from:int,to:int)
signal rotate_requested(delta:int)
signal copy_requested
signal undo_requested
signal redo_requested
var inspection:int=-1
var pressed_slot:int=-1
var angle_data:Array=[]
var diagnostics:Dictionary={}

func _ready():
	super._ready()
	focus_mode=Control.FOCUS_ALL

func set_diagnostics(result:Dictionary,angles:Array):
	diagnostics=result
	angle_data=angles
	queue_redraw()

func direction_at(direction:int)->Vector2:
	var v:Vector2i=Research.NEIGHBORS[posmod(direction,6)]
	return Vector2(sqrt(3.0)*(v.x+v.y/2.0),1.5*v.y).normalized()

func _draw():
	super._draw()
	var issues:Dictionary=diagnostics.get("issues",{})
	var linked:Array=diagnostics.get("linked",[])
	var ports:Dictionary=diagnostics.get("structure",{}).get("ports",{})
	var good:Color=Color("#8dc8a2")
	var warn:Color=Color("#e6b76a")
	var bad:Color=Color("#ef8278")
	# Short edge segments show actual adjacency without crossing the text labels.
	for i in range(coordinates.size()):
		if tokens[i]=="":continue
		for j in range(i+1,coordinates.size()):
			if tokens[j]=="" or coordinates[j]-coordinates[i] not in Research.NEIGHBORS:continue
			var d:Vector2=(center_at(j)-center_at(i)).normalized()
			var ink:Color=bad if i not in linked or j not in linked else (warn if issues.has(i) or issues.has(j) else good)
			draw_line(center_at(i)+d*hex_size()*0.79,center_at(j)-d*hex_size()*0.79,ink,3.0,true)
	for i in range(coordinates.size()):
		if tokens[i]=="" and not issues.has(i) and i!=inspection:continue
		var outline:Color=bad if issues.has(i) and issues[i].level==2 else (warn if issues.has(i) else good)
		if tokens[i]=="" and not issues.has(i):outline=Color("#e5bf83")
		var poly:PackedVector2Array=points(i,0.92)
		poly.append(poly[0])
		draw_polyline(poly,outline,2.5,true)
		if i==inspection:
			var select_poly:PackedVector2Array=points(i,0.78)
			select_poly.append(select_poly[0])
			draw_polyline(select_poly,Color("#fff1c2"),1.5,true)
		if ports.has(i):
			var port:Dictionary=ports[i]
			var d:Vector2=direction_at(port.direction)
			var tip:Vector2=center_at(i)+d*hex_size()*0.87
			var base:Vector2=tip-d*hex_size()*0.29
			var side:Vector2=d.orthogonal()*hex_size()*0.13
			draw_colored_polygon(PackedVector2Array([tip,base+side,base-side]),good if port.ok else bad)

func _gui_input(event:InputEvent):
	if event is InputEventMouseMotion:
		hover=hit(event.position)
		var issues:Dictionary=diagnostics.get("issues",{})
		tooltip_text=token_name(tokens[hover]) if hover>=0 and tokens[hover]!="" else ("核心格" if hover==0 else "空白格")
		if issues.has(hover):tooltip_text+="\n"+"\n".join(issues[hover].messages)
		queue_redraw()
	elif event is InputEventMouseButton:
		var slot:int=hit(event.position)
		if event.button_index==MOUSE_BUTTON_LEFT:
			if event.pressed:
				pressed_slot=slot
				if slot>=0:
					grab_focus()
					inspection=slot
					focus_changed.emit(slot)
					queue_redraw()
					accept_event()
			elif slot>=0 and pressed_slot==slot:
				pressed_slot=-1
				tile_action.emit(slot,selected_token,false)
				accept_event()
			else:pressed_slot=-1
		elif event.pressed and event.button_index==MOUSE_BUTTON_RIGHT and slot>=0:
			inspection=slot
			focus_changed.emit(slot)
			tile_action.emit(slot,"",true)
			accept_event()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_R:rotate_requested.emit(-1 if event.shift_pressed else 1);accept_event()
		elif event.keycode==KEY_C:copy_requested.emit();accept_event()
		elif event.ctrl_pressed and event.keycode==KEY_Z:undo_requested.emit();accept_event()
		elif event.ctrl_pressed and event.keycode==KEY_Y:redo_requested.emit();accept_event()
		elif event.keycode in [KEY_DELETE,KEY_BACKSPACE] and inspection>=0:tile_action.emit(inspection,"",true);accept_event()

func _get_drag_data(at_position:Vector2)->Variant:
	var slot:int=hit(at_position)
	if slot<0 or tokens[slot]=="":return null
	pressed_slot=-1
	var preview=Label.new()
	preview.text=token_name(tokens[slot])
	preview.add_theme_color_override("font_color",Color("#e5bf83"))
	set_drag_preview(preview)
	return {"research_move":slot}

func _can_drop_data(at_position:Vector2,data:Variant)->bool:
	return hit(at_position)>=0 and data is Dictionary and (data.get("research_tile") is String or data.get("research_move") is int)

func _drop_data(at_position:Vector2,data:Variant):
	var slot:int=hit(at_position)
	pressed_slot=-1
	if slot<0:return
	inspection=slot
	focus_changed.emit(slot)
	if data.has("research_move"):tile_move.emit(int(data.research_move),slot)
	else:tile_action.emit(slot,data.research_tile,false)
