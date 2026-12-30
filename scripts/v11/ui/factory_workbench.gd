extends "res://scripts/v11/factory_editor.gd"
var side_tabs:TabContainer
var palette_buttons:Dictionary={}
var undo_history:Array=[]
var redo_history:Array=[]
var last_layout:Dictionary={}
var history_loading:bool=false
var undo_ui:Button
var redo_ui:Button

func setup(owner_lab):
	lab=owner_lab;model=lab.machine
	custom_minimum_size=Vector2(1180,660);add_theme_constant_override("separation",8)
	var top=lab.row(self,6)
	mode_select=OptionButton.new();mode_select.fit_to_longest_item=false;mode_select.size_flags_horizontal=Control.SIZE_EXPAND_FILL;top.add_child(mode_select)
	for id in model.lesson_ids():mode_select.add_item(model.lesson(id).title)
	mode_select.select(maxi(0,model.lesson_ids().find(lab.machine_lesson)))
	mode_select.item_selected.connect(func(i):load_lesson(model.lesson_ids()[i]))
	buttons.example=lab.compact_button(top,"载入示例",func():layout=model.example(lesson_id);selected=Vector2i(-1,-1);changed_layout())
	lab.compact_button(top,"恢复初始",func():layout=model.starter(lesson_id);selected=Vector2i(-1,-1);changed_layout())
	add_top_controls(top)
	undo_ui=lab.compact_button(top,"撤销",undo_layout,false);undo_ui.tooltip_text="Ctrl+Z"
	redo_ui=lab.compact_button(top,"重做",redo_layout,false);redo_ui.tooltip_text="Ctrl+Y"
	add_mode_banner()
	var middle=lab.row(self,8);middle.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var palette=lab.panel(middle);palette.get_parent().custom_minimum_size.x=174
	lab.label(palette,"设备",18,lab.ACCENT)
	var palette_scroll=lab.scroll_col(palette)
	for group in [["供料 / 运输",["input","belt","buffer","router"]],["加工",["bond","break","polymer","tissue"]],["控制 / 输出",["split","gate","recycle","output"]]]:
		lab.label(palette_scroll,group[0],12,lab.MUTED)
		var grid=GridContainer.new();grid.columns=2;grid.add_theme_constant_override("h_separation",4);grid.add_theme_constant_override("v_separation",4);palette_scroll.add_child(grid)
		for t in group[1]:
			var txt={"input":"供料","belt":"传输","buffer":"缓冲","router":"分流","bond":"成键","break":"解键","polymer":"组装","tissue":"组织","split":"分离","gate":"条件","recycle":"回收","output":"入库"}[t]
			var b=lab.compact_button(grid,txt,func():select_tool(t));b.toggle_mode=true;b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;b.custom_minimum_size.y=41;b.tooltip_text=model.device_names()[t];palette_buttons[t]=b
	lab.sep(palette);lab.wrap_label(palette,"R 旋转\nDel 删除\n右键拆除",12,lab.MUTED)
	var grid_panel=lab.panel(middle,true);grid_panel.get_parent().size_flags_stretch_ratio=1.0
	var board_head=lab.row(grid_panel,5);lab.label(board_head,"工厂布局",18,lab.INK);lab.space(board_head)
	status=lab.wrap_label(board_head,"",13,lab.GOLD);status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	board=Board.new();board.model=model;grid_panel.add_child(board);board.cell_clicked.connect(on_cell)
	lab.wrap_label(grid_panel,"白箭头：主输出 · 金箭头：侧输出    |    点击布置或选中，右键拆除",12,lab.MUTED)
	var side=lab.panel(middle);side.get_parent().custom_minimum_size.x=340
	side_tabs=TabContainer.new();side_tabs.size_flags_horizontal=Control.SIZE_EXPAND_FILL;side_tabs.size_flags_vertical=Control.SIZE_EXPAND_FILL;side.add_child(side_tabs)
	inspector=lab.tab_scroll(side_tabs,"设备")
	var runtime_panel=lab.tab_scroll(side_tabs,"运行")
	lab.label(runtime_panel,"物料流动",17,lab.ACCENT);info=lab.wrap_label(runtime_panel,"",14,lab.INK)
	lab.sep(runtime_panel);lab.label(runtime_panel,"效率统计",17,lab.ACCENT);metrics_info=lab.wrap_label(runtime_panel,"",13,lab.INK)
	var order_panel=lab.tab_scroll(side_tabs,"订单")
	lab.label(order_panel,"生产任务",17,lab.ACCENT);task_info=lab.wrap_label(order_panel,"",14,lab.INK)
	var actions=lab.row(self,6)
	buttons.step=lab.button(actions,"单步",func():side_tabs.current_tab=1;step_once())
	buttons.play=lab.button(actions,"自动运行",func():side_tabs.current_tab=1;toggle_run(),true,true)
	buttons.fast=lab.button(actions,"快速跑完",func():side_tabs.current_tab=1;fast_run())
	buttons.reset=lab.button(actions,"重置模拟",reset_sim)
	lab.space(actions)
	buttons.commit=lab.button(actions,"确认生产入库",commit,true,true)
	lab.button(actions,"返回打印",func():lab.popup.hide();timer.stop();lab.render())
	timer=Timer.new();timer.wait_time=0.18;add_child(timer);timer.timeout.connect(step_once)
	load_lesson(model.lesson_ids()[mode_select.selected])

func add_mode_banner():pass

func select_tool(t:String):
	tool=t;selected=Vector2i(-1,-1);side_tabs.current_tab=0;refresh_inspector();refresh()

func load_lesson(id:String):
	history_loading=true;super.load_lesson(id);last_layout=layout.duplicate(true);undo_history.clear();redo_history.clear();history_loading=false
	side_tabs.current_tab=2;refresh_history()

func refresh_inspector():
	super.refresh_inspector()
	for child in inspector.get_children():
		if child is OptionButton:child.fit_to_longest_item=false

func on_cell(p:Vector2i,remove:bool):
	super.on_cell(p,remove)
	side_tabs.current_tab=0

func changed_layout(rebuild:bool=true):
	if not history_loading and layout!=last_layout:
		undo_history.append(last_layout.duplicate(true))
		if undo_history.size()>50:undo_history.pop_front()
		redo_history.clear()
		last_layout=layout.duplicate(true)
	super.changed_layout(rebuild);refresh_history()

func undo_layout():
	if undo_history.is_empty():return
	redo_history.append(layout.duplicate(true));layout=undo_history.pop_back()
	apply_history()
func redo_layout():
	if redo_history.is_empty():return
	undo_history.append(layout.duplicate(true));layout=redo_history.pop_back()
	apply_history()
func apply_history():
	selected=Vector2i(-1,-1);last_layout=layout.duplicate(true);history_loading=true
	super.changed_layout();history_loading=false;refresh_history()

func refresh_history():
	if is_instance_valid(undo_ui):undo_ui.disabled=undo_history.is_empty();redo_ui.disabled=redo_history.is_empty()

func refresh_extra():
	super.refresh_extra()
	for t in palette_buttons:palette_buttons[t].set_pressed_no_signal(t==tool and selected==Vector2i(-1,-1))

func _unhandled_key_input(event):
	if not is_visible_in_tree() or not get_window().visible or not event is InputEventKey or not event.pressed or event.echo:return
	var focus=get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:return
	if event.ctrl_pressed and event.keycode==KEY_Z:
		if event.shift_pressed:redo_layout()
		else:undo_layout()
	elif event.ctrl_pressed and event.keycode==KEY_Y:redo_layout()
	elif event.keycode==KEY_R:
		var k=model.key(selected)
		if layout.has(k):layout[k].dir=posmod(int(layout[k].dir)+1,4);changed_layout()
		else:direction=posmod(direction+1,4);refresh_inspector();refresh()
	elif event.keycode==KEY_DELETE and model.inside(selected):on_cell(selected,true)
	else:return
	get_viewport().set_input_as_handled()
