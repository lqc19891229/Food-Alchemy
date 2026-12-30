extends "res://scripts/v06/bond_canvas.gd"
var undo_stack:Array=[]
var redo_stack:Array=[]
var restoring=false
var notice:String=""

func snapshot()->Dictionary:
	return {"graph":graph(),"positions":positions.duplicate()}

func remember_edit(before:Dictionary):
	if before.graph==graph():return
	undo_stack.append(before)
	if undo_stack.size()>60:undo_stack.pop_front()
	redo_stack.clear()

func set_graph(g:Dictionary):
	var before=snapshot()
	super.set_graph(g)
	if not restoring:remember_edit(before)
	changed.emit()

func set_tool(t:String):
	notice="";super.set_tool(t)

func free_valence(i:int)->int:
	var used=0
	for e in edges:
		if i in [e[0],e[1]]:used+=int(e[2])
	return int(Model.VALENCE[atoms[i]])-used

func _gui_input(event):
	if tool=="auto_bond" and event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT and event.pressed:
		var before=snapshot();var i=nearest(event.position);notice=""
		if i>=0:
			if selected<0:selected=i
			elif selected!=i:
				var index=-1
				for j in range(edges.size()):
					if selected in [edges[j][0],edges[j][1]] and i in [edges[j][0],edges[j][1]]:index=j;break
				if free_valence(selected)>0 and free_valence(i)>0 and (index<0 or edges[index][2]<3):
					if index<0:edges.append([selected,i,1])
					else:edges[index][2]+=1
				else:notice="连接被拒绝：没有空余键位或已达到三键"
				selected=-1
		remember_edit(before);queue_redraw();changed.emit();accept_event();return
	var before=snapshot() if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT else {}
	super._gui_input(event)
	if not before.is_empty():remember_edit(before);changed.emit()

func restore_snapshot(v:Dictionary):
	restoring=true;notice="";super.set_graph(v.graph)
	positions=v.positions.duplicate()
	restoring=false;queue_redraw();changed.emit()

func undo():
	if undo_stack.is_empty():return
	redo_stack.append(snapshot());restore_snapshot(undo_stack.pop_back())

func redo():
	if redo_stack.is_empty():return
	undo_stack.append(snapshot());restore_snapshot(redo_stack.pop_back())

func selected_valence()->String:
	if notice!="":return notice
	if selected<0 or selected>=atoms.size():return "选择原子查看连接容量"
	var count=0
	for e in edges:
		if selected in [e[0],e[1]]:count+=int(e[2])
	var max_v=int(Model.VALENCE[atoms[selected]])
	return "%s #%d · 已占键位 %d/%d · %s"%[atoms[selected],selected+1,count,max_v,"超价" if count>max_v else ("可用 / 自动补氢 "+str(max_v-count))]

func _draw():
	super._draw()
	var font=ThemeDB.fallback_font
	for i in range(atoms.size()):
		var used=0
		for e in edges:
			if i in [e[0],e[1]]:used+=int(e[2])
		var capacity=int(Model.VALENCE[atoms[i]])
		var p:Vector2=positions[i]
		var width=float(capacity)*5.0
		for j in range(capacity):
			draw_rect(Rect2(p+Vector2(-width/2+j*5,-26),Vector2(4,3)),Color("#9fdbcd") if j<used else Color("#4e6475"))
		if used>capacity:draw_rect(Rect2(p+Vector2(-width/2,-26),Vector2(width,3)),Color("#ff7777"))
