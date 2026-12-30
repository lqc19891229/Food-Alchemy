extends "res://scripts/v10/program_editor.gd"
var tool_buttons:Dictionary={}
var side_tabs:TabContainer
var source_select:OptionButton
var reference_select:OptionButton
var available_sources:Array=[]
var known_steps:Array=[]
const RefCanvas=preload("res://scripts/v11/ui/reference_canvas.gd")
const WorkbenchCanvas=preload("res://scripts/v11/ui/molecule_canvas.gd")
var starting:bool=true

func setup(owner_lab):
	lab=owner_lab;custom_minimum_size=Vector2(1180,660);add_theme_constant_override("separation",8)
	var bar=lab.row(self,8)
	lab.label(bar,"构建起点",14,lab.MUTED)
	available_sources=[""]
	for id in lab.researched_targets():
		if lab.bonds.catalog.has(id):available_sources.append(id)
	source_select=OptionButton.new();source_select.fit_to_longest_item=false;source_select.size_flags_horizontal=Control.SIZE_EXPAND_FILL;bar.add_child(source_select)
	source_select.add_item("元素直构（空白）")
	for id in available_sources.slice(1):source_select.add_item(lab.bonds.catalog[id].name+" 前体")
	source_select.item_selected.connect(func(i):change_source(available_sources[i]))
	undo_button=lab.compact_button(bar,"撤销",func():canvas.undo());redo_button=lab.compact_button(bar,"重做",func():canvas.redo())
	lab.compact_button(bar,"重置骨架",func():change_source(canvas.source))
	var center=lab.row(self,8);center.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var tools=lab.panel(center);tools.get_parent().custom_minimum_size.x=174
	lab.label(tools,"编辑工具",18,lab.ACCENT)
	var tool_scroll=lab.scroll_col(tools)
	lab.label(tool_scroll,"原子",12,lab.MUTED)
	var grid=GridContainer.new();grid.columns=3;tool_scroll.add_child(grid)
	for el in lab.bonds.ATOMS:
		var b=lab.compact_button(grid,el,func():canvas.set_atom(el));b.toggle_mode=true;b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;b.custom_minimum_size.y=39;tool_buttons["atom:"+el]=b
	lab.label(tool_scroll,"化学键",12,lab.MUTED)
	for n in range(1,4):add_tool(tool_scroll,["单键","双键","三键"][n-1],"bond:"+str(n),func():canvas.set_bond(n))
	add_tool(tool_scroll,"自动成键","auto_bond",func():canvas.set_tool("auto_bond"))
	add_tool(tool_scroll,"断键","erase_bond",func():canvas.set_tool("erase_bond"))
	lab.label(tool_scroll,"编辑",12,lab.MUTED)
	add_tool(tool_scroll,"移动原子","move",func():canvas.set_tool("move"))
	add_tool(tool_scroll,"删除原子","delete",func():canvas.set_tool("delete"))
	lab.wrap_label(tools,"Ctrl+Z 撤销\nCtrl+Y 重做",12,lab.MUTED)
	var work=lab.panel(center,true)
	var h=lab.row(work,5);lab.label(h,"分子画布",18,lab.INK);lab.space(h);tool_label=lab.label(h,"",13,lab.GOLD);tool_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;tool_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;tool_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	canvas=WorkbenchCanvas.new();canvas.size_flags_horizontal=Control.SIZE_EXPAND_FILL;canvas.size_flags_vertical=Control.SIZE_EXPAND_FILL;work.add_child(canvas)
	valence_info=lab.wrap_label(work,"",13,lab.MUTED)
	result=lab.wrap_label(work,"",15,lab.ACCENT)
	var right=lab.panel(center);right.get_parent().custom_minimum_size.x=330
	side_tabs=TabContainer.new();side_tabs.size_flags_vertical=Control.SIZE_EXPAND_FILL;side_tabs.size_flags_horizontal=Control.SIZE_EXPAND_FILL;right.add_child(side_tabs)
	var p=lab.tab_scroll(side_tabs,"程序")
	program_info=lab.wrap_label(p,"",14,lab.GOLD)
	instructions=ItemList.new();instructions.custom_minimum_size.y=340;instructions.size_flags_vertical=Control.SIZE_EXPAND_FILL;instructions.size_flags_horizontal=Control.SIZE_EXPAND_FILL;p.add_child(instructions)
	var ref=lab.tab_scroll(side_tabs,"参考")
	var refs=OptionButton.new();reference_select=refs;refs.fit_to_longest_item=false;ref.add_child(refs);refs.add_item("选择目标参考…")
	var ids=lab.bonds.catalog.keys()
	for id in ids:refs.add_item(lab.bonds.catalog[id].name)
	var preview=RefCanvas.new();ref.add_child(preview)
	reference_info=lab.wrap_label(ref,"选择参考分子查看编号与键级，不会自动生成程序。",13,lab.MUTED)
	refs.item_selected.connect(func(i):
		if i==0:preview.set_reference({});reference_info.text="选择参考分子查看编号与键级，不会自动生成程序。";return
		var g=lab.bonds.catalog[ids[i-1]].graph;preview.set_reference(g);var atoms_text=[];var edges_text=[]
		for j in range(g.atoms.size()):atoms_text.append(str(j+1)+":"+g.atoms[j])
		for e in g.edges:edges_text.append("%d–%d（%d）"%[e[0]+1,e[1]+1,e[2]])
		reference_info.text=lab.bonds.formula(lab.bonds.molecule_cost(ids[i-1]))+"\n\n原子编号\n"+"  ".join(atoms_text)+"\n\n化学键\n"+"  ".join(edges_text)
	)
	var props=lab.tab_scroll(side_tabs,"属性")
	group_info=lab.wrap_label(props,"",14,lab.INK);property_info=lab.wrap_label(props,"",13,lab.MUTED)
	for k in lab.bonds.PROPERTY_NAMES:
		var rr=lab.row(props,4);lab.label(rr,lab.bonds.PROPERTY_NAMES[k],13).custom_minimum_size.x=100
		var b=ProgressBar.new();b.min_value=0;b.max_value=100;b.show_percentage=false;b.custom_minimum_size=Vector2(64,12);b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;rr.add_child(b)
		var v=lab.label(rr,"—",13,lab.GOLD);v.custom_minimum_size.x=28;property_bars[k]=[b,v]
	stock_label=lab.wrap_label(self,"",13,lab.MUTED)
	var actions=lab.row(self,6);lab.label(actions,"试制数量",14)
	amount=SpinBox.new();amount.min_value=1;amount.max_value=100;amount.value=1;actions.add_child(amount)
	construct=lab.button(actions,"试制并入库",synthesize);lab.space(actions)
	blueprint_button=lab.button(actions,"保存生产蓝图",func():lab.open_program_dialog(canvas.source,canvas.operations.duplicate(true)),true,true)
	lab.button(actions,"返回打印",func():lab.popup.hide();lab.render())
	canvas.changed.connect(refresh);amount.value_changed.connect(func(_v):refresh())
	canvas.size=Vector2(600,430)
	var draft=lab.molecule_draft.duplicate(true)
	if not draft.is_empty() and available_sources.has(draft.get("source","")):
		canvas.start_source(draft.source);canvas.restore_snapshot(draft.snapshot);canvas.undo_stack=draft.get("undo",[]).duplicate(true);canvas.redo_stack=draft.get("redo",[]).duplicate(true)
	else:canvas.start_source("")
	source_select.select(available_sources.find(canvas.source));starting=false;refresh()

func show_reference(id:String):
	var i=lab.bonds.catalog.keys().find(id)+1
	if i>0:
		reference_select.select(i);reference_select.item_selected.emit(i);side_tabs.current_tab=1

func add_tool(parent:Node,title:String,id:String,action:Callable):
	var b=lab.compact_button(parent,title,action);b.toggle_mode=true;tool_buttons[id]=b

func change_source(id:String):
	if canvas.operations.is_empty():
		canvas.start_source(id);source_select.select(available_sources.find(id));return
	source_select.select(available_sources.find(canvas.source))
	var dialog=ConfirmationDialog.new();dialog.title="重建分子草稿";dialog.dialog_text="更改起点或重置骨架将清除当前未保存的操作记录。继续？";add_child(dialog)
	dialog.confirmed.connect(func():canvas.start_source(id);source_select.select(available_sources.find(id));dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free);dialog.popup_centered()

func refresh_instruction_list():
	if known_steps==canvas.operations:return
	known_steps=canvas.operations.duplicate(true);super.refresh_instruction_list()

func refresh():
	super.refresh()
	if not is_instance_valid(canvas):return
	var active=canvas.tool
	if active=="atom":active+=":"+canvas.atom_type
	elif active=="bond":active+=":"+str(canvas.bond_order)
	for k in tool_buttons:tool_buttons[k].set_pressed_no_signal(k==active)
	if not starting:
		lab.molecule_draft={"source":canvas.source,"snapshot":canvas.snapshot(),"undo":canvas.undo_stack.duplicate(true),"redo":canvas.redo_stack.duplicate(true)}

func _unhandled_key_input(event):
	if not is_visible_in_tree() or not get_window().visible or not event is InputEventKey or not event.pressed or event.echo or not event.ctrl_pressed:return
	var focus=get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:return
	if event.keycode==KEY_Z:
		if event.shift_pressed:canvas.redo()
		else:canvas.undo()
	elif event.keycode==KEY_Y:canvas.redo()
	else:return
	get_viewport().set_input_as_handled()
