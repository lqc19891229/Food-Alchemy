extends "res://scripts/v18/culinary_workflow.gd"
const WorkshopModel=preload("res://scripts/v19/workshop_model.gd")
const Missions=preload("res://scripts/v19/workshop_data.gd")
const SAVE_V19="user://food_alchemy_workshop_v19.json"
const ROOM="res://assets/workshop/workshop.jpg"
var in_workshop:bool=true
var inspected:String=""
var delivery_button:Button

func archive_index(id:String)->int:
	for i in range(archives.size()):
		if archives[i].id==id:return i
	return -1

# Virtual entry points let later versions reuse the workshop without changing V19 saves.
func new_workshop_model():
	return WorkshopModel.new()

func workshop_save_path()->String:
	return SAVE_V19

func workshop_save_version()->int:
	return 19

func workshop_version_label()->String:
	return "V0.19"

func workshop_migration_path()->String:
	return ""

func workshop_migration_version()->int:
	return 19

func workshop_room_path()->String:
	return ROOM

func workshop_extra_state()->Dictionary:
	return {}

func load_workshop_extra(_state:Dictionary):
	pass

func load_state():
	model=new_workshop_model()
	var path:String=workshop_save_path()
	var version:int=workshop_save_version()
	if not FileAccess.file_exists(path) and not workshop_migration_path().is_empty() and FileAccess.file_exists(workshop_migration_path()):
		path=workshop_migration_path()
		version=workshop_migration_version()
	if not FileAccess.file_exists(path):
		super.load_state()
		device=Workflow.PRINTER
		model.select_station(device)
		status="欢迎来到深空定制工坊。请选择一份私人委托。"
		return
	var s=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not s is Dictionary or int(s.get("version",0))!=version:return
	for a in archives:
		var id:String=a.id
		if s.get("completed",{}).get(id,false)==true:completed[id]=true
		if s.get("best",{}).has(id):best[id]=clampi(int(s.best[id]),0,100)
		if s.get("attempts",{}).has(id):attempts[id]=maxi(0,int(s.attempts[id]))
		if s.get("recipes",{}).get(id) is Dictionary:recipes[id]=s.recipes[id]
	model.credits=maxi(0,int(s.get("credits",120)))
	model.feedstock=maxi(0,int(s.get("feedstock",24)))
	model.loan=maxi(0,int(s.get("loan",0)))
	model.delivered=s.get("delivered",{})
	model.reputation=0
	for id in model.delivered:model.reputation+=int(model.order_info(id).get("rep",0))
	load_workshop_extra(s)
	var order_id:String=str(s.get("active_order",""))
	var i:int=archive_index(order_id)
	inspected=str(s.get("inspected",""))
	if i>=0 and model.available(order_id):
		model.active_order=order_id
		index=i
		model.groups=s.get("groups",[])
		model.events=s.get("events",[])
		model.undo_stack=s.get("undo_stack",[])
		model.next_id=maxi(1,int(s.get("next_id",1)))
		selected=s.get("selected",[]).map(func(id):return int(id))
		device=s.get("device",Workflow.PRINTER) if s.get("device") in Workflow.STATIONS else Workflow.PRINTER
		model.select_station(device)
		status="已恢复当前委托与实验库存。"
	else:status="工坊已就绪，请选择委托。"

func save_state():
	var f=FileAccess.open(workshop_save_path(),FileAccess.WRITE)
	if f:
		var state:Dictionary={"version":workshop_save_version(),"completed":completed,"best":best,"attempts":attempts,"recipes":recipes,"credits":model.credits,"feedstock":model.feedstock,"loan":model.loan,"delivered":model.delivered,"active_order":model.active_order,"inspected":inspected,"groups":model.groups,"events":model.events,"undo_stack":model.undo_stack,"next_id":model.next_id,"selected":selected,"device":device}
		state.merge(workshop_extra_state(),true)
		f.store_string(JSON.stringify(state))

func open_workshop():
	in_workshop=true
	viewing_atlas=false
	render()

func inspect_order(id:String):
	inspected=id
	render()

func accept_order(id:String):
	if not model.accept(id):return
	index=archive_index(id)
	inspected=id
	print_selection.clear()
	selected.clear()
	report.clear()
	hint_open=false
	device=Workflow.PRINTER
	status="已接取委托。先观察影像和顾客线索，再开始实验。"
	in_workshop=false
	viewing_atlas=false
	render()

func abandon_order():
	var dialog=ConfirmationDialog.new()
	dialog.title="放弃当前委托？"
	dialog.dialog_text="委托可重新接取，但已有样品将清空，消耗的打印原料不会返还。"
	dialog.confirmed.connect(func():
		model.abandon()
		clear_workspace()
		device=Workflow.PRINTER
		status="已放弃委托。原委托仍可重新接取。"
		open_workshop())
	dialog.confirmed.connect(dialog.queue_free)
	dialog.canceled.connect(dialog.queue_free)
	add_child(dialog)
	dialog.popup_centered()

func switch_device(value:String):
	if model.active_order.is_empty():
		status="请先接取一份委托，才能开启设备。"
		open_workshop()
		return
	in_workshop=false
	super.switch_device(value)

func show_atlas():
	viewing_atlas=not viewing_atlas
	if not viewing_atlas:in_workshop=true
	render()

func choose_archive(i:int):
	# Atlas is a collection, not a route to bypass commissioned orders.
	if i<0 or i>=archives.size():return
	inspected=archives[i].id
	open_workshop()

func update_print_controls():
	super.update_print_controls()
	if is_instance_valid(print_summary):
		print_summary.text="已选 %d 种 · 打印原料 %d · 库存容量 %d"%[print_selection.size(),model.feedstock,model.MAX_PORTIONS-model.total()]
	if is_instance_valid(print_button):
		print_button.disabled=print_button.disabled or print_selection.size()>model.feedstock

func toggle_group(id:int, checked:bool):
	super.toggle_group(id,checked)
	save_state()

func clear_selected():
	super.clear_selected()
	save_state()

func update_selection_controls():
	super.update_selection_controls()
	if is_instance_valid(delivery_button):
		delivery_button.disabled=device!=Workflow.COOK or selected.size()!=1 or model.active_order.is_empty()

func buy_supplies():
	if model.buy_pack():status="购入 %d 份打印原料，支出 %d 信用点。"%[model.PACK_SIZE,model.PACK_PRICE]
	else:status="信用点不足。"
	render()

func emergency_supplies():
	if model.emergency_pack():status="互助站借出打印原料，欠款将在委托收入中偿还。"
	render()

func deliver_selected():
	if device!=Workflow.COOK or selected.size()!=1:return
	var id:String=model.active_order
	var result:Dictionary=model.delivery(current(),int(selected[0]))
	status=result.reason
	if result.ok:
		completed[id]=true
		best[id]=maxi(int(best.get(id,0)),int(result.score))
		recipes[id]=result.recipe
		selected.clear()
		print_selection.clear()
		report.clear()
		hint_open=false
		device=Workflow.PRINTER
		in_workshop=true
		viewing_atlas=false
	render()

func render_archive(parent:VBoxContainer):
	var o:Dictionary=model.order_info(model.active_order)
	make_label(parent,"当前私人委托",16,GOLD)
	make_label(parent,o.get("title",""),21)
	picture(parent,index,174)
	make_label(parent,o.get("customer",""),14,GREEN)
	make_label(parent,o.get("dialogue",""),14)
	line(parent)
	make_label(parent,"档案感官记录",16,GOLD)
	make_label(parent,current().clue,14,MUTED)
	if completed.has(current().id):
		make_label(parent,current().name+" · "+current().region,17,GREEN)
		make_label(parent,current().memory,14)
	make_label(parent,"报酬 %d 信用点 · 声望 +%d"%[int(o.get("reward",0)),int(o.get("rep",0))],14,GOLD)
	make_label(parent,"实验 %d 次 · 最高复原度 %d%%"%[int(attempts.get(current().id,0)),int(best.get(current().id,0))],13,MUTED)
	make_label(parent,"鉴定成功后，在料理机交付所选成品。",13,MUTED)

func render():
	delivery_button=null
	if not in_workshop and not viewing_atlas and not model.active_order.is_empty():
		super.render()
		var header:HBoxContainer=header_bar
		header.get_child(0).text="深空定制工坊 / "+Workflow.station_name(device)
		header.get_child(1).text="%s · 原料 %d · 信用点 %d"%[workshop_version_label(),model.feedstock,model.credits]
		var old:Button=header.get_child(3)
		header.remove_child(old)
		old.queue_free()
		btn(header,"返回工坊",open_workshop)
		if device==Workflow.COOK:
			var toolbar=root.get_child(3)
			delivery_button=btn(toolbar,"交付所选成品",deliver_selected,selected.size()==1)
		update_print_controls()
		update_selection_controls()
		save_state()
		return
	render_shop()
	save_state()

func render_shop():
	scroll_views.clear()
	scroll_restore.clear()
	render_device=""
	controls.clear()
	inventory_checks.clear()
	print_button=null
	print_summary=null
	inventory_summary=null
	tasting_button=null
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
	header_bar=header
	var title=make_label(header,"食物炼金术 / 深空定制工坊",24,GOLD)
	title.autowrap_mode=TextServer.AUTOWRAP_OFF
	title.clip_text=true
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var balance=make_label(header,"%s   信用点 %d   ·   打印原料 %d   ·   声望 %d"%[workshop_version_label(),model.credits,model.feedstock,model.reputation],15,MUTED)
	balance.autowrap_mode=TextServer.AUTOWRAP_OFF
	btn(header,"返回工坊" if viewing_atlas else "世界美食图鉴",show_atlas)
	line(root)
	if viewing_atlas:
		render_atlas()
		return
	var body=HBoxContainer.new()
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",12)
	root.add_child(body)
	var left=section(body,275)
	make_label(left,"委托终端",22,GOLD)
	make_label(left,"非量产 · 每次仅接取一份定制委托",13,MUTED)
	for o in model.orders():
		var done:bool=model.delivered.has(o.id)
		var active:bool=model.active_order==o.id
		var available:bool=model.available(o.id)
		var marker:String="已交付" if done else ("进行中" if active else ("可接取" if available else "声望 %d"%o.unlock))
		var b=btn(left,o.title+"\n"+marker+" · "+o.type,inspect_order.bind(o.id))
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		if active:b.add_theme_color_override("font_color",GOLD)
		elif done:b.add_theme_color_override("font_color",GREEN)
	var center=section(body,550,true)
	make_label(center,"工坊",22,GOLD)
	make_label(center,"2367 年 · 标准营养食品普及，古地球料理成为稀缺的定制品。",13,MUTED)
	var room_path:String=workshop_room_path()
	if ResourceLoader.exists(room_path):
		var room_texture:Texture2D=load(room_path)
		var frame=AspectRatioContainer.new()
		frame.ratio=float(room_texture.get_width())/float(room_texture.get_height())
		frame.custom_minimum_size.y=290
		frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		center.add_child(frame)
		var room=TextureRect.new()
		room.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		room.stretch_mode=TextureRect.STRETCH_SCALE
		room.texture=room_texture
		frame.add_child(room)
		# Image-aligned interactive regions, with direct labelled buttons below as a fallback.
		room_hotspot(room,Rect2(0.03,0.34,0.18,0.47),"委托终端",func():inspect_order(model.active_order if not model.active_order.is_empty() else inspected),true)
		room_hotspot(room,Rect2(0.225,0.36,0.18,0.43),"食品打印机",switch_device.bind(Workflow.PRINTER),not model.active_order.is_empty())
		room_hotspot(room,Rect2(0.415,0.36,0.215,0.43),"备料机",switch_device.bind(Workflow.PREP),not model.active_order.is_empty())
		room_hotspot(room,Rect2(0.65,0.29,0.20,0.50),"料理机",switch_device.bind(Workflow.COOK),not model.active_order.is_empty())
	if model.active_order.is_empty():make_label(center,"等待委托 · 接取后可开启三台设备。",16,MUTED)
	else:make_label(center,"进行中："+model.order_info(model.active_order).title,18,GREEN)
	var machines=HBoxContainer.new()
	center.add_child(machines)
	for s in Workflow.STATIONS:
		var b=btn(machines,Workflow.station_name(s),switch_device.bind(s),not model.active_order.is_empty())
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y=46
	line(center)
	make_label(center,"原料补给",18,GOLD)
	make_label(center,"每打印一份食材或调味料消耗 1 份原料。撤销打印返还原料；移除和清空不返还。",14,MUTED)
	var supply=HBoxContainer.new()
	center.add_child(supply)
	btn(supply,"补给 +%d / %d 信用点"%[model.PACK_SIZE,model.PACK_PRICE],buy_supplies,model.credits>=model.PACK_PRICE)
	if model.credits<model.PACK_PRICE and model.feedstock<model.PACK_SIZE:btn(supply,"申请互助补给（赊账）",emergency_supplies)
	if model.loan>0:make_label(center,"待偿还互助补给：%d 信用点"%model.loan,14,GOLD)
	make_label(center,"已交付 %d / %d 份委托 · 收录 %d / %d 道美食"%[model.delivered.size(),model.orders().size(),completed.size(),archives.size()],14,MUTED)
	if not model.active_order.is_empty():btn(center,"放弃当前委托",abandon_order)
	var right=section(body,320)
	var o:Dictionary=model.order_info(inspected)
	if o.is_empty():
		o=model.order_info(model.active_order)
	if o.is_empty():
		for candidate in model.orders():
			if model.available(candidate.id):
				o=candidate
				break
	if o.is_empty():
		make_label(right,"所有委托均已交付",22,GREEN)
		make_label(right,"世界美食图鉴已记录你的复原成果。",15,MUTED)
	else:
		make_label(right,o.type,14,GOLD)
		make_label(right,o.title,23)
		make_label(right,o.customer,15,GREEN)
		picture(right,archive_index(o.id),180)
		make_label(right,o.dialogue,16)
		line(right)
		make_label(right,"报酬 %d 信用点 · 声望 +%d"%[o.reward,o.rep],15,GOLD)
		if model.delivered.has(o.id):make_label(right,"已完成交付。",16,GREEN)
		elif model.active_order==o.id:
			btn(right,"继续复原",switch_device.bind(device))
			make_label(right,"复原成品须在料理机交付，剩余实验样品会清空。",13,MUTED)
		elif model.reputation<int(o.unlock):make_label(right,"工坊声望达到 %d 后开放。"%o.unlock,15,MUTED)
		else:
			btn(right,"接取委托",accept_order.bind(o.id),model.active_order.is_empty())
			if not model.active_order.is_empty():make_label(right,"已有进行中的委托。",13,MUTED)
	var footer=make_label(root,status,14,GOLD)
	footer.autowrap_mode=TextServer.AUTOWRAP_OFF
	footer.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.tooltip_text=status

func room_hotspot(parent:Control, rect:Rect2, label:String, action:Callable, enabled:bool):
	var b=Button.new()
	b.name=label
	b.tooltip_text=label
	b.disabled=not enabled
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.pressed.connect(action)
	var normal=StyleBoxFlat.new()
	normal.bg_color=Color(0,0,0,0)
	var highlight=StyleBoxFlat.new()
	highlight.bg_color=Color(1.0,0.78,0.40,0.12)
	highlight.set_corner_radius_all(8)
	highlight.set_border_width_all(2)
	highlight.border_color=GOLD
	for style in ["normal","disabled"]:b.add_theme_stylebox_override(style,normal)
	for style in ["hover","pressed","focus"]:b.add_theme_stylebox_override(style,highlight)
	parent.add_child(b)
	b.anchor_left=rect.position.x
	b.anchor_top=rect.position.y
	b.anchor_right=rect.end.x
	b.anchor_bottom=rect.end.y
	b.offset_left=0
	b.offset_top=0
	b.offset_right=0
	b.offset_bottom=0

func atlas_archives()->Array:return archives.filter(func(a):return not a.get("training",false))
func atlas_completed_count()->int:
	return atlas_archives().filter(func(a):return completed.has(a.id)).size()

func render_atlas():
	var scroll=ScrollContainer.new()
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var grid=GridContainer.new()
	grid.columns=3
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",12)
	grid.add_theme_constant_override("v_separation",12)
	scroll.add_child(grid)
	for a in atlas_archives():
		var i:int=archive_index(a.id)
		var panel=PanelContainer.new()
		panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		panel.custom_minimum_size.x=250
		var style=StyleBoxFlat.new()
		style.bg_color=PANEL
		style.set_corner_radius_all(8)
		style.content_margin_left=12
		style.content_margin_right=12
		style.content_margin_top=10
		style.content_margin_bottom=10
		panel.add_theme_stylebox_override("panel",style)
		grid.add_child(panel)
		var vb=box(panel)
		picture(vb,i,165)
		make_label(vb,a.name if completed.has(a.id) else "F-%03d · 未知料理"%(i+1),18,GOLD)
		if completed.has(a.id):
			make_label(vb,a.region+" · "+a.memory,13,MUTED)
			if recipes.has(a.id):
				var saved:Dictionary=recipes[a.id]
				make_label(vb,model.names(saved.materials),13)
				for e in saved.events:
					make_label(vb,e.get("op","")+" · "+model.names(e.materials),12,MUTED)
		else:make_label(vb,"等待复原 · 最高 %d%%"%int(best.get(a.id,0)),13,MUTED)
		btn(vb,"查看相关委托",choose_archive.bind(i))
