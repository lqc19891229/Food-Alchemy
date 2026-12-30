extends "res://scripts/v17/culinary_archive.gd"
const Workflow=preload("res://scripts/v18/workflow_data.gd")
const WorkflowModel=preload("res://scripts/v18/workflow_model.gd")
const SAVE_V18="user://food_alchemy_culinary_v18.json"
var device:String=Workflow.PRINTER
var render_device:String=""
var print_selection:Dictionary={}
var print_button:Button
var print_summary:Label
var inventory_summary:Label
var tasting_button:Button
var controls:Dictionary={}
var inventory_checks:Dictionary={}
var header_bar:HBoxContainer
var nav_bar:HBoxContainer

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

func clear_workspace():
	super.clear_workspace()
	print_selection.clear()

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
	# A one-click print remains available for callers; the catalog UI uses a batch checklist.
	commit_print([id])

func commit_print(ids:Array):
	var result:Dictionary=model.print_batch(ids)
	status=result.reason
	if result.ok:
		for group_id in result.ids:
			if group_id not in selected:selected.append(group_id)
		for id in ids:print_selection.erase(id)
		report.clear()
		hint_open=false
	render()

func toggle_print(id:String,checked:bool):
	if checked:print_selection[id]=true
	else:print_selection.erase(id)
	update_print_controls()

func print_checked():
	commit_print(print_selection.keys())

func clear_print_selection():
	print_selection.clear()
	refresh_materials()
	update_print_controls()

func update_print_controls():
	if is_instance_valid(print_summary):print_summary.text="已勾选 %d 种 · 剩余容量 %d 份"%[print_selection.size(),model.MAX_PORTIONS-model.total()]
	if is_instance_valid(print_button):
		print_button.disabled=print_selection.is_empty() or model.total()+print_selection.size()>model.MAX_PORTIONS
		print_button.text="打印所选（%d 份）"%print_selection.size()

func toggle_group(id:int,checked:bool):
	if checked and not model.get_group(id).is_empty() and id not in selected:selected.append(id)
	elif not checked:selected.erase(id)
	update_selection_controls()

func clear_selected():
	selected.clear()
	for check in inventory_checks.values():
		if is_instance_valid(check):check.set_pressed_no_signal(false)
	update_selection_controls()

func update_selection_controls():
	if is_instance_valid(inventory_summary):inventory_summary.text="库存 %d 个样品 / %d 份材料 · 已选 %d 个"%[model.groups.size(),model.total(),selected.size()]
	for op in controls:
		var b:Button=controls[op]
		if is_instance_valid(b):b.disabled=selected.is_empty() or (op in Workflow.SINGLE and selected.size()!=1) or (op in Workflow.MULTI and selected.size()<2)
	if is_instance_valid(tasting_button):tasting_button.disabled=device!=Workflow.COOK or selected.size()!=1

func remove_sample(id:int):
	var g:Dictionary=model.get_group(id)
	if g.is_empty():return
	var n:String=g.get("name",model.names(g.materials))
	if model.remove_group(id):
		selected.erase(id)
		report.clear()
		hint_open=false
		status="已移除 "+n+"。可撤销本次移除。"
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
	if device!=Workflow.COOK or selected.size()!=1:
		status="请在料理机勾选一份要鉴定的成品。其他库存不参与。"
		render()
		return
	var sample_id:int=int(selected[0])
	report=model.evaluate_sample(current(),sample_id)
	if report.is_empty():return
	report["sample_name"]=model.get_group(sample_id).get("name","所选成品")
	var id:String=current().id
	attempts[id]=int(attempts.get(id,0))+1
	best[id]=maxi(int(best.get(id,0)),report.score)
	if report.complete:
		completed[id]=true
		recipes[id]=model.sample_recipe(sample_id)
		status="复原成功："+current().name+"！已收录所选成品菜谱。"
	else:status="所选成品鉴定完成。未选库存不计入结果。"
	hint_open=false
	save_state()
	render()

func render():
	scroll_restore.clear()
	controls.clear()
	inventory_checks.clear()
	tasting_button=null
	print_button=null
	print_summary=null
	inventory_summary=null
	selected=selected.filter(func(id):return not model.get_group(int(id)).is_empty())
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
	header_bar=header
	header.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	header.add_theme_constant_override("separation",12)
	root.add_child(header)
	var title_label=make_label(header,"食物炼金术  /  美食复原档案",23,GOLD)
	title_label.autowrap_mode=TextServer.AUTOWRAP_OFF
	title_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	title_label.clip_text=true
	title_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var version_label=make_label(header,"V0.18.1  ·  %d/%d 已收录"%[completed.size(),archives.size()],15,MUTED)
	version_label.autowrap_mode=TextServer.AUTOWRAP_OFF
	version_label.size_flags_horizontal=Control.SIZE_SHRINK_END
	btn(header,"返回工作台" if viewing_atlas else "世界美食图鉴",show_atlas)
	btn(header,"旧版 V0.17",func():get_tree().change_scene_to_file("res://scenes/culinary_archive.tscn"))
	line(root)
	if viewing_atlas:
		render_atlas()
		return
	var nav=HBoxContainer.new()
	nav_bar=nav
	nav.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	nav.add_theme_constant_override("separation",8)
	root.add_child(nav)
	for s in Workflow.STATIONS:
		var active:bool=s==device
		var b=btn(nav,("%s  ·  "%("当前" if active else str(Workflow.STATIONS.find(s)+1)))+Workflow.station_name(s),switch_device.bind(s),not active)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y=40
		if active:b.add_theme_color_override("font_disabled_color",GOLD)
		if s!=Workflow.COOK:make_label(nav,"›",21,MUTED).autowrap_mode=TextServer.AUTOWRAP_OFF
	# Keep primary actions outside the scroll panels, even when browsing long catalogs.
	var toolbar=HBoxContainer.new()
	toolbar.size_flags_vertical=Control.SIZE_SHRINK_BEGIN
	root.add_child(toolbar)
	if device==Workflow.PRINTER:
		print_summary=make_label(toolbar,"",13,GOLD)
		print_summary.autowrap_mode=TextServer.AUTOWRAP_OFF
		print_summary.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		btn(toolbar,"取消打印勾选",clear_print_selection)
		print_button=btn(toolbar,"打印所选",print_checked,false)
	else:
		inventory_summary=make_label(toolbar,"",14,MUTED)
		inventory_summary.autowrap_mode=TextServer.AUTOWRAP_OFF
		inventory_summary.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		btn(toolbar,"取消库存勾选",clear_selected)
		if device==Workflow.COOK:tasting_button=btn(toolbar,"鉴定所选成品",try_dish,selected.size()==1)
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
	var status_label=make_label(root,status,15,GOLD)
	status_label.autowrap_mode=TextServer.AUTOWRAP_OFF
	status_label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	status_label.tooltip_text=status
	update_selection_controls()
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
			make_label(parent,"在上方鉴定所选的一份成品，不计入其余库存。",12,MUTED)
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
		var b=btn(ops,op,perform.bind(op),not selected.is_empty())
		controls[op]=b
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL

func render_report(parent:VBoxContainer):
	if report.is_empty():return
	make_label(parent,"上次鉴定：" + str(report.get("sample_name","所选成品")),13,MUTED)
	make_label(parent,"复原度 %d%%"%report.score,24,GREEN if report.complete else GOLD)
	make_label(parent,"食材 %d/35  ·  调味 %d/25  ·  工艺 %d/40"%[report.food,report.season,report.process],14,MUTED)
	for s in report.feedback:make_label(parent,s,14)
	if not report.hint.is_empty():
		if hint_open:make_label(parent,report.hint,14,GOLD)
		else:btn(parent,"查看一条线索",reveal_hint)

func render_printer(parent:VBoxContainer):
	make_label(parent,"勾选所需食材及调味料，跨分类和搜索保留选择，再一次打印。每种打印一份；再次勾选可补充。",14,MUTED)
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
	update_print_controls()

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
		var b=CheckBox.new()
		b.text=m[0]+"  ·  "+m[1]
		b.button_pressed=print_selection.has(id)
		b.toggled.connect(func(c:bool):toggle_print(id,c))
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		grid.add_child(b)
		n+=1
	if n==0:make_label(materials_list,"没有匹配的食材。",14,MUTED)

func render_inventory(parent:VBoxContainer):
	make_label(parent,"共享食材库存",21,GOLD)
	if device==Workflow.PRINTER:
		inventory_summary=make_label(parent,"",14,MUTED)
		btn(parent,"取消库存勾选",clear_selected)
	make_label(parent,"食材、调料和中间产物可同时勾选。单独移除可撤销；成品鉴定只看所选样品。",12,MUTED)
	if model.groups.is_empty():make_label(parent,"库存为空，请先打印原料。",15,MUTED)
	for g in model.groups:
		var group_id:int=g.id
		line(parent)
		var row=HBoxContainer.new()
		parent.add_child(row)
		var check=CheckBox.new()
		check.text=g.get("name",model.names(g.materials))
		check.button_pressed=group_id in selected
		check.toggled.connect(func(c:bool):toggle_group(group_id,c))
		check.clip_text=true
		check.tooltip_text=check.text
		check.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		check.custom_minimum_size.x=80
		row.add_child(check)
		inventory_checks[group_id]=check
		var remove=btn(row,"移除",remove_sample.bind(group_id))
		remove.tooltip_text="仅移除这份样品，可撤销"
		make_label(parent,"%s · %s"%[Workflow.station_name(g.get("station",Workflow.PRINTER)),g.op],12,GOLD)
		make_label(parent,model.names(g.materials),12,MUTED)
		var history:Array[String]=[]
		for j in g.get("history",[]):
			if int(j)<model.events.size():history.append(model.events[int(j)].op)
		if not history.is_empty():make_label(parent,"加工链："+ " → ".join(history),12,MUTED)
