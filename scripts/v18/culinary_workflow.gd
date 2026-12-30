extends "res://scripts/v17/culinary_archive.gd"
const Workflow=preload("res://scripts/v18/workflow_data.gd")
const WorkflowModel=preload("res://scripts/v18/workflow_model.gd")
const SAVE_V18="user://food_alchemy_culinary_v18.json"
var device:String=Workflow.PRINTER
var render_device:String=""

func _ready():
	archives=Workflow.archives()
	model=WorkflowModel.new()
	status="观察档案，在食品打印机选择原料；共享库存会在三台设备之间保留。"
	super._ready()

func load_state():
	var path:String=SAVE_V18 if FileAccess.file_exists(SAVE_V18) else SAVE_PATH
	if not FileAccess.file_exists(path):return
	var f=FileAccess.open(path,FileAccess.READ)
	if f==null:return
	var s=JSON.parse_string(f.get_as_text())
	if not s is Dictionary:return
	if int(s.get("version",0))!=(18 if path==SAVE_V18 else 17):return
	for a in archives:
		var id:String=a.id
		if s.get("completed",{}) is Dictionary and s.get("completed",{}).get(id)==true:completed[id]=true
		if s.get("best",{}) is Dictionary and s.get("best",{}).has(id):best[id]=clampi(int(s.best[id]),0,100)
		if s.get("attempts",{}) is Dictionary and s.get("attempts",{}).has(id):attempts[id]=maxi(0,int(s.attempts[id]))
		if s.get("recipes",{}) is Dictionary and s.get("recipes",{}).get(id) is Dictionary:
			var saved:Dictionary=s.recipes[id]
			if saved.get("materials") is Dictionary and saved.get("events") is Array:recipes[id]=saved
	index=clampi(int(s.get("index",0)),0,archives.size()-1)
	# V0.17 supplies completed archive progress, not an unfinished experiment.
	if path==SAVE_V18 and s.get("device") in Workflow.STATIONS:
		device=s.device
		model.select_station(device)

func save_state():
	var f=FileAccess.open(SAVE_V18,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify({"version":18,"completed":completed,"best":best,"attempts":attempts,"recipes":recipes,"index":index,"device":device}))

func switch_device(value:String):
	if not model.select_station(value):return
	device=value
	viewing_atlas=false
	status=Workflow.station_name(device)+"已就绪。共享库存与加工记录保留。"
	save_state()
	render()

func choose_archive(i:int):
	if i<0 or i>=archives.size():return
	if i!=index:
		clear_workspace()
		index=i
		device=Workflow.PRINTER
		model.select_station(device)
		status="已载入新的食品档案，请从打印材料开始。"
	viewing_atlas=false
	save_state()
	render()

func add_material(id:String):
	if model.print_material(id):
		selected=[model.groups.back().id]
		report.clear()
		hint_open=false
		status="已打印 "+Data.CATALOG[id][0]+"，存入共享库存。"
	else:status="无法打印：请在食品打印机操作，并检查库存容量。"
	render()

func perform(op:String):
	var r:Dictionary=model.apply_at(device,op,selected)
	status=r.reason
	if r.ok:
		selected=[r.id]
		report.clear()
		hint_open=false
	render()

func try_dish():
	if device!=Workflow.COOK:
		status="请前往料理机进行成品鉴定。"
		render()
		return
	super.try_dish()

func render():
	scroll_restore.clear()
	if render_device==device and not viewing_atlas:
		for sv in scroll_views:
			if is_instance_valid(sv):scroll_restore.append(sv.scroll_vertical)
	render_device=device
	scroll_views.clear()
	if is_instance_valid(root):
		remove_child(root)
		root.queue_free()
	root=VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left=14
	root.offset_top=10
	root.offset_right=-14
	root.offset_bottom=-10
	root.add_theme_constant_override("separation",10)
	add_child(root)
	var header=HBoxContainer.new()
	root.add_child(header)
	make_label(header,"食物炼金术  /  美食复原档案",23,GOLD).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	make_label(header,"V0.18  ·  %d/%d 已收录"%[completed.size(),archives.size()],15,MUTED)
	btn(header,"返回工作台" if viewing_atlas else "世界美食图鉴",show_atlas)
	btn(header,"旧版 V0.17",func():get_tree().change_scene_to_file("res://scenes/culinary_archive.tscn"))
	line(root)
	if viewing_atlas:
		render_atlas()
		return
	var nav=HBoxContainer.new()
	nav.add_theme_constant_override("separation",8)
	root.add_child(nav)
	for s in Workflow.STATIONS:
		var active:bool=s==device
		var b=btn(nav,("%s  ·  "%("当前" if active else str(Workflow.STATIONS.find(s)+1)))+Workflow.station_name(s),switch_device.bind(s),not active)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if active:b.add_theme_color_override("font_disabled_color",GOLD)
		if s!=Workflow.COOK:make_label(nav,"›",21,MUTED)
	var main=HBoxContainer.new()
	main.add_theme_constant_override("separation",10)
	main.size_flags_vertical=Control.SIZE_EXPAND_FILL
	root.add_child(main)
	var left=section(main,285)
	var center=section(main,440,true)
	var right=section(main,335)
	render_archive(left)
	render_device_panel(center)
	render_inventory(right)
	make_label(root,status,15,GOLD)
	call_deferred("restore_scroll")

func render_device_panel(parent:VBoxContainer):
	var header=HBoxContainer.new()
	parent.add_child(header)
	make_label(header,Workflow.station_name(device),21,GOLD).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	btn(header,"撤销",undo_action,not model.undo_stack.is_empty())
	btn(header,"清空",restart,not model.groups.is_empty())
	match device:
		Workflow.PRINTER:render_printer(parent)
		Workflow.PREP:
			make_label(parent,"勾选共享库存中的食材进行预处理。打印的原料、备料成品和料理中间品均可回到这里继续处理。",14,MUTED)
			render_controls(parent)
		Workflow.COOK:
			make_label(parent,"勾选原料或已备好的食材，完成烹饪、组合与装盘。无需备料的材料可直接加工。",14,MUTED)
			render_controls(parent)
			line(parent)
			btn(parent,"试吃 / 鉴定",try_dish,not model.groups.is_empty())
			render_report(parent)
	line(parent)
	make_label(parent,"三阶段操作记录",17,GOLD)
	if model.events.is_empty():make_label(parent,"尚未执行备料或料理加工。",13,MUTED)
	for i in range(model.events.size()):
		var e:Dictionary=model.events[i]
		make_label(parent,"%02d  [%s] %s · %s"%[i+1,Workflow.station_name(e.get("station","")),e.op,model.names(e.materials)],13,MUTED)

func render_controls(parent:VBoxContainer):
	make_label(parent,"可用工艺",17,GOLD)
	var ops=GridContainer.new()
	ops.columns=4
	parent.add_child(ops)
	for op in Workflow.ops(device):
		var b=btn(ops,op,perform.bind(op),not model.groups.is_empty())
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL

func render_report(parent:VBoxContainer):
	if report.is_empty():return
	make_label(parent,"复原度 %d%%"%report.score,24,GREEN if report.complete else GOLD)
	make_label(parent,"食材 %d/35  ·  调味 %d/25  ·  工艺 %d/40"%[report.food,report.season,report.process],14,MUTED)
	for s in report.feedback:make_label(parent,s,14)
	if not report.hint.is_empty():
		if hint_open:make_label(parent,report.hint,14,GOLD)
		else:btn(parent,"查看一条线索",reveal_hint)

func render_printer(parent:VBoxContainer):
	make_label(parent,"选择基础食材、调味料，每次打印一份至共享库存。无需等待或进行原料合成。",14,MUTED)
	var filters=HBoxContainer.new()
	parent.add_child(filters)
	var filter=OptionButton.new()
	for c in Data.CATEGORIES:filter.add_item(c)
	filter.select(Data.CATEGORIES.find(category))
	filter.item_selected.connect(func(i:int):category=Data.CATEGORIES[i];refresh_materials())
	filters.add_child(filter)
	var search=LineEdit.new()
	search.placeholder_text="搜索食材 / 调味料"
	search.text=query
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	search.text_changed.connect(func(s:String):query=s;refresh_materials())
	filters.add_child(search)
	materials_list=box(parent)
	refresh_materials()

func refresh_materials():
	if not is_instance_valid(materials_list):return
	for child in materials_list.get_children():
		materials_list.remove_child(child)
		child.queue_free()
	var grid=GridContainer.new()
	grid.columns=2
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",6)
	materials_list.add_child(grid)
	var n:int=0
	for id in Data.CATALOG:
		var m:Array=Data.CATALOG[id]
		if category!="全部" and m[1]!=category:continue
		if not query.is_empty() and not m[0].contains(query) and not id.contains(query.to_lower()):continue
		var b=btn(grid,"+  "+m[0]+"  ·  "+m[1],add_material.bind(id),model.total()<model.MAX_PORTIONS)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		n+=1
	if n==0:make_label(materials_list,"没有匹配的食材。",14,MUTED)

func render_inventory(parent:VBoxContainer):
	make_label(parent,"共享食材库存",21,GOLD)
	make_label(parent,"%d 份样品 / %d 原料份数"%[model.groups.size(),model.total()],14,MUTED)
	make_label(parent,"切换设备保留库存；更换档案或退出游戏不保存未完成实验。",12,MUTED)
	if device==Workflow.PRINTER:
		make_label(parent,"打印完成的材料会显示在这里。切换备料机或料理机后可勾选。",13,MUTED)
	else:
		make_label(parent,"勾选要加工的样品，成功后原份数会合并为新的中间食材。",13,MUTED)
	if model.groups.is_empty():make_label(parent,"库存为空，请先打印原料。",15,MUTED)
	for g in model.groups:
		line(parent)
		var row=CheckButton.new()
		row.text=g.get("name",model.names(g.materials))
		row.button_pressed=g.id in selected
		row.disabled=device==Workflow.PRINTER
		row.toggled.connect(func(c:bool):toggle_group(g.id,c))
		row.clip_text=true
		row.tooltip_text=row.text
		parent.add_child(row)
		make_label(parent,"%s · %s"%[Workflow.station_name(g.get("station",Workflow.PRINTER)),g.op],12,GOLD)
		make_label(parent,model.names(g.materials),12,MUTED)
		var history:Array[String]=[]
		for j in g.get("history",[]):
			if int(j)<model.events.size():history.append(model.events[int(j)].op)
		if not history.is_empty():make_label(parent,"加工链："+ " → ".join(history),12,MUTED)
