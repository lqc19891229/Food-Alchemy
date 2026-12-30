extends "res://scripts/v07/engineering_canvas.gd"
const Program=preload("res://scripts/v10/program_model.gd")
var program=Program.new()
var source:String=""
var operations:Array=[]
var pending:Array=[]

func snapshot()->Dictionary:
	var s=super.snapshot();s.ops=operations.duplicate(true);return s

func start_source(id:String):
	source=id;operations.clear();undo_stack.clear();redo_stack.clear()
	restoring=true;super.set_graph(program.initial(id));restoring=false
	notice="";changed.emit()

func restore_snapshot(v:Dictionary):
	operations=v.get("ops",[]).duplicate(true)
	super.restore_snapshot(v)

func remember_edit(before:Dictionary):
	if before.graph==graph() or restoring:return
	if pending.is_empty() or operations.size()>=Program.MAX_STEPS or program.apply(before.graph,pending)!=graph():
		restore_snapshot(before);notice="操作未记录：超价、重复或达到步骤上限。";changed.emit();return
	super.remember_edit(before)
	operations.append(pending.duplicate())

func _gui_input(event):
	pending=[]
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var i=nearest(event.position)
		match tool:
			"atom":
				if i<0:pending=["add",atom_type]
				elif atoms[i]!=atom_type:pending=["replace",i,atom_type]
			"delete":
				if i>=0:pending=["delete",i]
			"bond","auto_bond","erase_bond":
				if i>=0 and selected>=0 and i!=selected:
					var n=0
					for e in edges:
						if i in [e[0],e[1]] and selected in [e[0],e[1]]:n=e[2];break
					pending=["bond",selected,i,0 if tool=="erase_bond" else n+1 if tool=="auto_bond" else bond_order]
	super._gui_input(event)
	pending=[]
	changed.emit()

func _draw():
	super._draw()
	for i in range(positions.size()):
		var p:Vector2=positions[i]
		draw_string(ThemeDB.fallback_font,p+Vector2(-16,32),"#"+str(i+1),HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("#b2cad7"))
