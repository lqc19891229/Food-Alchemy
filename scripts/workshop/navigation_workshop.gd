extends "res://scripts/workshop/material_workshop.gd"
## The workshop lobby owns the navigation and commission window only.
## V25's research, printing, cooking, economy and save data are unchanged.
var commission_open:bool=false
var commission_window:Window
var commission_list:VBoxContainer
var commission_detail:VBoxContainer
var order_buttons:Dictionary={}
var commission_entry:Button

func workshop_version_label()->String:return "V0.26"
# UI-only release: keep the exact V25 save and serialization contract.

func open_workshop():
	commission_open=false
	super.open_workshop()

func open_commissions():
	if model.order_info(inspected).is_empty():
		inspected=default_order()
	commission_open=true
	in_workshop=true
	viewing_atlas=false
	render()

func default_order()->String:
	if not model.active_order.is_empty():return model.active_order
	for o in model.orders():
		if model.available(o.id):return o.id
	return model.orders()[0].id if not model.orders().is_empty() else ""

func close_commissions():
	commission_open=false
	destroy_commission_window()
	if is_instance_valid(commission_entry):commission_entry.grab_focus()

func destroy_commission_window():
	if is_instance_valid(commission_window):
		commission_window.hide()
		remove_child(commission_window)
		commission_window.queue_free()
	commission_window=null
	commission_detail=null
	commission_list=null
	order_buttons.clear()

func inspect_order(id:String):
	if model.order_info(id).is_empty():return
	inspected=id
	if is_instance_valid(commission_window) and commission_window.visible:
		refresh_commission_detail()
		save_state()
	else:open_commissions()

func accept_order(id:String):
	if not model.active_order.is_empty() or not model.available(id):return
	commission_open=false
	super.accept_order(id)

func switch_device(value:String):
	if value not in Workflow.STATIONS:return
	if model.active_order.is_empty():
		status="请先接取一份委托，才能开启设备。"
		open_commissions()
		return
	commission_open=false
	super.switch_device(value)

func show_atlas():
	commission_open=false
	super.show_atlas()

func choose_archive(i:int):
	if i<0 or i>=archives.size():return
	inspected=archives[i].id
	open_commissions()

func render():
	destroy_commission_window()
	if in_workshop and not viewing_atlas and not research_open and sample_page.is_empty() and notebook_id.is_empty():
		render_home()
		if commission_open:render_commission_window()
		save_state()
		return
	super.render()

func nav_item(parent:VBoxContainer,title:String,action:Callable,description:String,enabled:bool=true)->Button:
	var b=btn(parent,title,action,enabled)
	b.custom_minimum_size.y=62
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.add_theme_font_size_override("font_size",18)
	b.tooltip_text=description
	return b

func render_home():
	scroll_views.clear()
	scroll_restore.clear()
	render_device=""
	controls.clear()
	inventory_checks.clear()
	delivery_button=null
	print_button=null
	print_summary=null
	inventory_summary=null
	tasting_button=null
	print_strip=null
	input_strip=null
	if is_instance_valid(root):
		remove_child(root)
		root.queue_free()
	root=VBoxContainer.new()
	root.name="WorkshopHome"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left=14
	root.offset_top=10
	root.offset_right=-14
	root.offset_bottom=-10
	root.add_theme_constant_override("separation",10)
	add_child(root)
	header_bar=HBoxContainer.new()
	root.add_child(header_bar)
	var title=make_label(header_bar,"食物炼金术 / 深空定制工坊",24,GOLD)
	title.autowrap_mode=TextServer.AUTOWRAP_OFF
	title.clip_text=true
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	make_label(header_bar,"%s  信用点 %d  ·  打印原料 %d  ·  声望 %d"%[workshop_version_label(),model.credits,model.feedstock,model.reputation],15,MUTED).autowrap_mode=TextServer.AUTOWRAP_OFF
	btn(header_bar,"世界美食图鉴",show_atlas)
	btn(header_bar,"食材图鉴 %d/%d"%[model.blueprints.size(),model.catalog().size()],open_samples.bind("catalog"))
	btn(header_bar,"样本终端 (%d)"%model.pending_samples.size(),open_samples.bind("scan"))
	line(root)
	var body=HBoxContainer.new()
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",12)
	root.add_child(body)
	var nav=section(body,216)
	nav.name="WorkshopNavigation"
	make_label(nav,"工坊设备",20,GOLD)
	nav_item(nav,"食材开发",open_lab,"研发食材蓝图与文献资料").name="NavResearch"
	nav_item(nav,"食品打印机",switch_device.bind(Workflow.PRINTER),"打印已解锁食材和调料").name="NavPrinter"
	nav_item(nav,"备料台",switch_device.bind(Workflow.PREP),"切配与预处理").name="NavPrep"
	nav_item(nav,"料理机",switch_device.bind(Workflow.COOK),"烹饪、鉴定和交付").name="NavCook"
	line(nav)
	commission_entry=nav_item(nav,"委托",open_commissions,"浏览、接取与查看委托")
	commission_entry.name="NavCommissions"
	if not model.active_order.is_empty():commission_entry.add_theme_color_override("font_color",GOLD)
	var center=section(body,0,true)
	center.name="WorkshopScene"
	var heading=HBoxContainer.new()
	center.add_child(heading)
	make_label(heading,"工坊",22,GOLD).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	make_label(heading,"2367 年 · 深空定制工坊",14,MUTED).autowrap_mode=TextServer.AUTOWRAP_OFF
	var room_path:String=workshop_room_path()
	if ResourceLoader.exists(room_path):
		var room_texture:Texture2D=load(room_path)
		var frame=AspectRatioContainer.new()
		frame.ratio=float(room_texture.get_width())/float(room_texture.get_height())
		frame.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		# Cap the picture height so the supply and active-order controls remain visible.
		frame.custom_minimum_size.y=clampf(get_viewport_rect().size.y-305.0,280.0,480.0)
		frame.stretch_mode=AspectRatioContainer.STRETCH_HEIGHT_CONTROLS_WIDTH
		frame.alignment_horizontal=AspectRatioContainer.ALIGNMENT_CENTER
		center.add_child(frame)
		var room=TextureRect.new()
		room.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		room.stretch_mode=TextureRect.STRETCH_SCALE
		room.texture=room_texture
		frame.add_child(room)
		room_hotspot(room,Rect2(0.03,0.34,0.18,0.47),"委托终端",open_commissions,true)
		room_hotspot(room,Rect2(0.225,0.36,0.18,0.43),"食品打印机",switch_device.bind(Workflow.PRINTER),true)
		room_hotspot(room,Rect2(0.415,0.36,0.215,0.43),"备料台",switch_device.bind(Workflow.PREP),true)
		room_hotspot(room,Rect2(0.65,0.29,0.20,0.50),"料理机",switch_device.bind(Workflow.COOK),true)
	line(center)
	var task=HBoxContainer.new()
	center.add_child(task)
	var active=make_label(task,"等待接取委托" if model.active_order.is_empty() else "进行中： "+model.order_info(model.active_order).title,18,MUTED if model.active_order.is_empty() else GREEN)
	active.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	btn(task,"查看委托",open_commissions)
	if not model.active_order.is_empty():btn(task,"继续制作",switch_device.bind(device))
	var supply=HBoxContainer.new()
	center.add_child(supply)
	var supply_text=make_label(supply,"原料补给  ·  库存 %d 份"%model.feedstock,16,GOLD)
	supply_text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	btn(supply,"补给 +%d / %d 信用点"%[model.PACK_SIZE,model.PACK_PRICE],buy_supplies,model.credits>=model.PACK_PRICE)
	if model.credits<model.PACK_PRICE and model.feedstock<model.PACK_SIZE:btn(supply,"申请互助补给",emergency_supplies)
	if model.loan>0:make_label(center,"待偿还互助补给：%d 信用点"%model.loan,14,GOLD)
	make_label(center,"已交付 %d / %d 份委托 · 收录 %d / %d 道美食"%[model.delivered.size(),model.orders().size(),atlas_completed_count(),atlas_archives().size()],14,MUTED)
	var footer=make_label(root,status,14,GOLD)
	footer.autowrap_mode=TextServer.AUTOWRAP_OFF
	footer.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.tooltip_text=status

func render_commission_window():
	commission_window=Window.new()
	commission_window.name="CommissionWindow"
	commission_window.title="委托终端"
	commission_window.transient=true
	commission_window.exclusive=true
	commission_window.unresizable=true
	commission_window.visible=false
	commission_window.theme=theme
	commission_window.close_requested.connect(close_commissions)
	commission_window.window_input.connect(func(event:InputEvent):
		if event.is_action_pressed("ui_cancel"):close_commissions())
	add_child(commission_window)
	var shell=PanelContainer.new()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shell.add_theme_stylebox_override("panel",panel_style(PIX_BG,PIX_BORDER,14))
	commission_window.add_child(shell)
	var content=box(shell)
	var heading=HBoxContainer.new()
	content.add_child(heading)
	make_label(heading,"委托终端",22,GOLD).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	btn(heading,"关闭",close_commissions).name="CloseCommissions"
	make_label(content,"每次仅接取一份委托 · 已交付 %d / %d"%[model.delivered.size(),model.orders().size()],14,MUTED)
	line(content)
	var body=HBoxContainer.new()
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",12)
	content.add_child(body)
	commission_list=section(body,280)
	commission_detail=section(body,350,true)
	# Modal scrolling is separate from the cooking station's saved scroll positions.
	scroll_views.pop_back()
	scroll_views.pop_back()
	for o in model.orders():
		var done:bool=model.delivered.has(o.id)
		var active:bool=model.active_order==o.id
		var available:bool=model.available(o.id)
		var marker:String="已交付" if done else ("进行中" if active else ("可接取" if available else order_lock_reason(o.id)))
		var b=btn(commission_list,o.title+"\n"+marker+" · "+o.type,inspect_order.bind(o.id))
		b.name="Order_"+o.id
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		if active:b.add_theme_color_override("font_color",GOLD)
		elif done:b.add_theme_color_override("font_color",GREEN)
		order_buttons[o.id]=b
	if model.order_info(inspected).is_empty():inspected=default_order()
	refresh_commission_detail()
	var viewport_size:Vector2i=Vector2i(get_viewport_rect().size)
	var desired_size=Vector2i(mini(1010,viewport_size.x-48),mini(640,viewport_size.y-80))
	commission_window.popup_centered(desired_size)
	# The embedded game window should use the actual workshop viewport, not the OS screen.
	commission_window.size=desired_size
	commission_window.position=(viewport_size-desired_size)/2

func order_lock_reason(id:String)->String:return "工坊声望达到 %d 后开放。"%int(model.order_info(id).get("unlock",0))

func refresh_commission_detail():
	if not is_instance_valid(commission_detail):return
	clear_children(commission_detail)
	for id in order_buttons:
		var b:Button=order_buttons[id]
		if id==inspected:b.add_theme_stylebox_override("normal",panel_style(PIX_TEAL,GOLD,7))
		else:b.remove_theme_stylebox_override("normal")
	var o:Dictionary=model.order_info(inspected)
	if o.is_empty():
		make_label(commission_detail,"暂无委托",20,MUTED)
		return
	make_label(commission_detail,o.type,14,GOLD)
	make_label(commission_detail,o.title,24)
	make_label(commission_detail,o.customer,15,GREEN)
	if case_access(o.id):btn(commission_detail,"打开调查档案 / 实验笔记",open_notebook.bind(o.id)).name="CommissionNotebook"
	picture(commission_detail,archive_index(o.id),190)
	make_label(commission_detail,o.dialogue,16)
	line(commission_detail)
	make_label(commission_detail,"报酬 %d 信用点 · 声望 +%d"%[o.reward,o.rep],15,GOLD)
	if model.delivered.has(o.id):make_label(commission_detail,"已完成交付。",16,GREEN)
	elif model.active_order==o.id:
		btn(commission_detail,"继续复原",switch_device.bind(device)).name="ContinueCommission"
		make_label(commission_detail,"复原成品须在料理机交付，剩余实验样品会清空。",13,MUTED)
		btn(commission_detail,"放弃当前委托",abandon_order).name="AbandonCommission"
	elif not model.available(o.id):make_label(commission_detail,order_lock_reason(o.id),15,MUTED)
	else:
		btn(commission_detail,"接取委托",accept_order.bind(o.id),model.active_order.is_empty()).name="AcceptCommission"
		if not model.active_order.is_empty():make_label(commission_detail,"已有进行中的委托。",13,MUTED)

# The V19 confirmation is normally parented to the workshop. Keep it within the
# exclusive commission window so it can receive input while that window is open.
func abandon_order():
	if not is_instance_valid(commission_window):
		super.abandon_order()
		return
	var dialog=ConfirmationDialog.new()
	dialog.title="放弃当前委托？"
	dialog.dialog_text="委托可重新接取，但已有样品将清空，消耗的打印原料不会返还。"
	dialog.confirmed.connect(func():
		model.abandon()
		clear_workspace()
		device=Workflow.PRINTER
		status="已放弃委托。原委托仍可重新接取。"
		commission_open=false
		open_workshop())
	dialog.canceled.connect(dialog.queue_free)
	commission_window.add_child(dialog)
	dialog.popup_centered()
