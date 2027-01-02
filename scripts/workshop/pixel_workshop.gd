extends "res://scripts/workshop/refined_workshop.gd"
const Art=preload("res://scripts/ui/pixel_assets.gd")
const SAVE_V21="user://food_alchemy_workshop_v21.json"
const PIX_BG=Color("#101b24")
const PIX_PANEL=Color("#1a2932")
const PIX_BORDER=Color("#465b5d")
const PIX_TEAL=Color("#35645d")
var input_strip:HBoxContainer
var print_strip:HBoxContainer
var last_action:Dictionary={}
var confirmed_sample:int=-1
var result_panel:VBoxContainer
var report_panel:PanelContainer
var pulse_result:bool=false

func workshop_save_path()->String:return SAVE_V21
func workshop_save_version()->int:return 21
func workshop_version_label()->String:return "V0.21"
func workshop_migration_path()->String:
	return SAVE_V20 if FileAccess.file_exists(SAVE_V20) else SAVE_V19
func workshop_migration_version()->int:
	return 20 if FileAccess.file_exists(SAVE_V20) else 19
func workshop_room_path()->String:return Art.ROOM if ResourceLoader.exists(Art.ROOM) else ROOM

func _ready():
	texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	var bg=ColorRect.new()
	bg.color=PIX_BG
	bg.mouse_filter=Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	super._ready()
	pixel_theme()
	render()

func panel_style(color:Color,border:Color,margin:int=8,width:int=2)->StyleBoxFlat:
	var sb=StyleBoxFlat.new()
	sb.bg_color=color
	sb.border_color=border
	sb.set_border_width_all(width)
	sb.set_corner_radius_all(0)
	sb.content_margin_left=margin
	sb.content_margin_right=margin
	sb.content_margin_top=margin
	sb.content_margin_bottom=margin
	return sb

func pixel_theme():
	# Keep the existing CJK font legible; all illustrated assets use nearest sampling.
	for state in ["normal","hover","pressed","disabled","focus"]:
		var c:Color=Color("#263b45")
		var border:Color=PIX_BORDER
		match state:
			"hover":c=Color("#344d54");border=GOLD
			"pressed":c=PIX_TEAL;border=GREEN
			"disabled":c=Color("#17262f");border=Color("#31424a")
			"focus":c=Color("#263b45");border=GOLD
		theme.set_stylebox(state,"Button",panel_style(c,border,7))
		theme.set_stylebox(state,"OptionButton",panel_style(c,border,7))
	theme.set_stylebox("normal","LineEdit",panel_style(PIX_BG,PIX_BORDER,7))
	theme.set_stylebox("focus","LineEdit",panel_style(PIX_BG,GOLD,7))
	theme.set_stylebox("panel","PanelContainer",panel_style(PIX_PANEL,PIX_BORDER,10))
	for state in ["normal","hover","pressed","disabled"]:
		var c:Color=PIX_BG if state!="pressed" else PIX_TEAL
		theme.set_stylebox(state,"CheckBox",panel_style(c,PIX_BORDER,4,1))
	theme.set_color("font_pressed_color","Button",GOLD)

func section(parent:Node,min_width:int,expand:bool=false)->VBoxContainer:
	var p=PanelContainer.new()
	p.add_theme_stylebox_override("panel",panel_style(PIX_PANEL,PIX_BORDER,10))
	p.custom_minimum_size.x=min_width
	p.size_flags_vertical=Control.SIZE_EXPAND_FILL
	if expand:p.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	var scroll=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	p.add_child(scroll)
	scroll_views.append(scroll)
	var vb=box(scroll)
	vb.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return vb

func art_rect(parent:Node,tex:Texture2D,w:int,h:int)->TextureRect:
	var r=TextureRect.new()
	r.texture=tex
	r.texture_filter=CanvasItem.TEXTURE_FILTER_NEAREST
	r.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size=Vector2(w,h)
	r.mouse_filter=Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r

func picture(parent:Node,i:int,height:int):
	if i>=0 and i<archives.size() and archives[i].get("training",false):return
	var tex:Texture2D=Art.dish(i)
	if tex==null:
		if i>=10 and i<archives.size():
			make_label(parent,archives[i].name,19,GOLD)
			return
		super.picture(parent,i,height)
		return
	var r=art_rect(parent,tex,0,height)
	r.size_flags_horizontal=Control.SIZE_EXPAND_FILL

func clear_children(node:Node):
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

func ready_card(parent:Node,g:Dictionary,extent:int=64,confirmed:bool=false,show_label:bool=true)->VBoxContainer:
	var vb=VBoxContainer.new()
	vb.custom_minimum_size.x=extent
	vb.size_flags_horizontal=Control.SIZE_SHRINK_CENTER
	vb.add_theme_constant_override("separation",3)
	parent.add_child(vb)
	var state_tex:Texture2D=Art.state(g)
	if confirmed and not current().get("training",false):state_tex=Art.dish(index)
	if state_tex!=null:
		art_rect(vb,state_tex,extent,extent)
	else:
		var ids:Array=g.get("materials",{}).keys()
		if ids.size()==1:
			art_rect(vb,Art.ingredient(str(ids[0])),extent,extent)
		elif not ids.is_empty():
			var grid=GridContainer.new()
			grid.columns=2
			grid.add_theme_constant_override("h_separation",1)
			grid.add_theme_constant_override("v_separation",1)
			vb.add_child(grid)
			for id in ids.slice(0,4):art_rect(grid,Art.ingredient(str(id)),extent/2,extent/2)
			if ids.size()>4:
				# More materials are listed in the actual sample name/tooltip.
				grid.tooltip_text=model.names(g.materials)
		else:art_rect(vb,null,extent,extent)
	if not show_label:return vb
	var label=make_label(vb,g.get("name",model.names(g.get("materials",{}))),12,INK)
	label.custom_minimum_size.x=extent
	label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode=TextServer.AUTOWRAP_OFF
	label.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text=true
	label.tooltip_text=str(g.get("name",""))+"\n"+model.names(g.get("materials",{}))
	if g.get("op","未加工")!="未加工":
		var st=make_label(vb,str(g.op),11,GOLD)
		st.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	return vb

func compact_samples(parent:HBoxContainer,samples:Array,empty_text:String,extent:int=60,verified:bool=false):
	if samples.is_empty():
		make_label(parent,empty_text,13,MUTED)
		return
	for g in samples.slice(0,3):
		ready_card(parent,g,extent,verified and int(g.get("id",-1))==confirmed_sample and report.get("complete",false))
	if samples.size()>3:
		var rest=make_label(parent,"+%d"%(samples.size()-3),14,GOLD)
		rest.tooltip_text=model.names(merge_materials(samples.slice(3)))

func merge_materials(samples:Array)->Dictionary:
	var combined:Dictionary={}
	for g in samples:
		for id in g.get("materials",{}):
			combined[id]=int(combined.get(id,0))+int(g.materials[id])
	return combined

func selected_samples()->Array:
	var result:Array=[]
	for id in selected:
		var g:Dictionary=model.get_group(int(id))
		if not g.is_empty():result.append(g)
	return result

func live_selected():
	if not is_instance_valid(input_strip):return
	clear_children(input_strip)
	compact_samples(input_strip,selected_samples(),"从右侧勾选样品",60,true)

func live_print():
	if not is_instance_valid(print_strip):return
	clear_children(print_strip)
	var samples:Array=[]
	for id in print_selection:
		samples.append({"materials":{id:1},"name":Refinement.label(id),"op":"未加工"})
	compact_samples(print_strip,samples,"从下方选择要打印的食材",60)

func update_print_controls():
	super.update_print_controls()
	live_print()

func update_selection_controls():
	super.update_selection_controls()
	live_selected()

func switch_device(value:String):
	if value!=device:last_action.clear()
	super.switch_device(value)

func accept_order(id:String):
	last_action.clear()
	confirmed_sample=-1
	super.accept_order(id)

func clear_workspace():
	last_action.clear()
	confirmed_sample=-1
	super.clear_workspace()

func undo_action():
	last_action.clear()
	confirmed_sample=-1
	super.undo_action()

func remove_sample(id:int):
	last_action.clear()
	if confirmed_sample==id:confirmed_sample=-1
	super.remove_sample(id)

func deliver_selected():
	super.deliver_selected()
	last_action.clear()
	confirmed_sample=-1

func commit_print(ids:Array):
	var r:Dictionary=model.print_batch(ids)
	status=r.reason
	if r.ok:
		var outputs:Array=[]
		for group_id in r.ids:
			if group_id not in selected:selected.append(group_id)
			outputs.append(model.get_group(int(group_id)).duplicate(true))
		for id in ids:print_selection.erase(id)
		report.clear()
		hint_open=false
		confirmed_sample=-1
		last_action={"op":"打印完成","before":[],"after":outputs,"device":device}
		pulse_result=true
	render()
	if r.ok:call_deferred("reveal_result")

func perform(op:String):
	var before:Array=selected_samples().duplicate(true)
	var r:Dictionary=model.apply_at(device,op,selected)
	status=r.reason
	if r.ok:
		selected=[r.id]
		report.clear()
		hint_open=false
		confirmed_sample=-1
		last_action={"op":op,"before":before,"after":[model.get_group(int(r.id)).duplicate(true)],"device":device}
		pulse_result=true
	render()
	if r.ok:call_deferred("reveal_result")

func reveal_result():
	if scroll_views.size()>1 and is_instance_valid(scroll_views[1]):
		scroll_views[1].scroll_vertical=0

func render_atlas():
	super.render_atlas()
	for panel in root.find_children("*","PanelContainer",true,false):
		panel.add_theme_stylebox_override("panel",panel_style(PIX_PANEL,PIX_BORDER,10))

func try_dish():
	confirmed_sample=int(selected[0]) if device==Workflow.COOK and selected.size()==1 else -1
	super.try_dish()
	if not report.is_empty():call_deferred("reveal_report")

func reveal_report():
	if scroll_views.size()>1 and is_instance_valid(report_panel) and is_instance_valid(scroll_views[1]):
		scroll_views[1].ensure_control_visible(report_panel)

func render_report(parent:VBoxContainer):
	if report.is_empty():return
	report_panel=PanelContainer.new()
	report_panel.add_theme_stylebox_override("panel",panel_style(PIX_BG,PIX_TEAL if report.get("complete",false) else PIX_BORDER,8))
	parent.add_child(report_panel)
	var body=box(report_panel)
	if report.get("complete",false) and confirmed_sample>=0 and not current().get("training",false):
		var art=art_rect(body,Art.dish(index),0,120)
		art.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	super.render_report(body)

func render_device_panel(parent:VBoxContainer):
	input_strip=null
	print_strip=null
	result_panel=null
	report_panel=null
	action_help=null
	var heading=HBoxContainer.new()
	parent.add_child(heading)
	make_label(heading,Workflow.station_name(device),22,GOLD).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	btn(heading,"撤销",undo_action,not model.undo_stack.is_empty())
	btn(heading,"清空",restart,not model.groups.is_empty())
	var machine_panel=PanelContainer.new()
	machine_panel.add_theme_stylebox_override("panel",panel_style(PIX_BG,PIX_BORDER,8))
	parent.add_child(machine_panel)
	var row=HBoxContainer.new()
	row.add_theme_constant_override("separation",12)
	machine_panel.add_child(row)
	art_rect(row,Art.machine(device),108,116)
	var detail=box(row)
	detail.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if device==Workflow.PRINTER:
		make_label(detail,"打印队列 · 批量输出",16,GOLD)
		print_strip=HBoxContainer.new()
		detail.add_child(print_strip)
		live_print()
	else:
		make_label(detail,"待加工样品",16,GOLD)
		input_strip=HBoxContainer.new()
		detail.add_child(input_strip)
		live_selected()
	if device==Workflow.PRINTER:
		render_printer(parent)
	else:
		render_controls(parent)
		if device==Workflow.COOK:
			render_report(parent)
	# The visual output reflects only actual committed actions and is not a simulated reward.
	if last_action.get("device")==device:
		var valid:Array=[]
		for g in last_action.get("after",[]):
			if not model.get_group(int(g.id)).is_empty():valid.append(model.get_group(int(g.id)))
		if not valid.is_empty():
			var frame=PanelContainer.new()
			frame.add_theme_stylebox_override("panel",panel_style(PIX_BG,PIX_TEAL,8))
			# Place result just after machine strip so it never disappears below catalog scrolling.
			parent.add_child(frame)
			parent.move_child(frame,2)
			result_panel=box(frame)
			make_label(result_panel,"上次加工 · "+str(last_action.op),15,GREEN)
			var result=HBoxContainer.new()
			result.add_theme_constant_override("separation",10)
			result_panel.add_child(result)
			if not last_action.before.is_empty():
				var before=HBoxContainer.new()
				result.add_child(before)
				compact_samples(before,last_action.before,"",48)
				make_label(result,"→",22,GOLD)
			var after=HBoxContainer.new()
			result.add_child(after)
			compact_samples(after,valid,"",60,true)
			if pulse_result:
				pulse_result=false
				frame.modulate=Color(1.25,1.3,1.1,1)
				var tween=create_tween()
				tween.tween_property(frame,"modulate",Color.WHITE,0.38)
	line(parent)
	make_label(parent,"实际加工链",16,GOLD)
	if model.events.is_empty():make_label(parent,"尚未加工。",13,MUTED)
	for i in range(model.events.size()):
		var e:Dictionary=model.events[i]
		var step_row=HBoxContainer.new()
		parent.add_child(step_row)
		var state:Texture2D=Art.state({"materials":e.materials,"op":e.op})
		if state==null and not e.materials.is_empty():state=Art.ingredient(str(e.materials.keys()[0]))
		art_rect(step_row,state,34,34)
		make_label(step_row,"%02d · %s  |  %s"%[i+1,e.op,model.names(e.materials)],13,MUTED).size_flags_horizontal=Control.SIZE_EXPAND_FILL

func refresh_materials():
	if not is_instance_valid(materials_list):return
	clear_children(materials_list)
	var grid=GridContainer.new()
	grid.columns=3
	grid.add_theme_constant_override("h_separation",6)
	grid.add_theme_constant_override("v_separation",6)
	materials_list.add_child(grid)
	var n:int=0
	for id in model.catalog():
		var cat:String=Refinement.category(id)
		if category!="全部" and cat!=category:continue
		if not Refinement.matches_search(id,query):continue
		var card=Button.new()
		card.name="Ingredient_"+id
		card.text=Refinement.label(id)
		card.icon=Art.ingredient(id)
		card.icon_alignment=HORIZONTAL_ALIGNMENT_CENTER
		card.vertical_icon_alignment=VERTICAL_ALIGNMENT_TOP
		card.add_theme_constant_override("icon_max_width",72)
		card.expand_icon=true
		card.custom_minimum_size=Vector2(92,104)
		card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		card.toggle_mode=true
		card.button_pressed=print_selection.has(id)
		card.toggled.connect(func(c:bool):toggle_print(id,c))
		card.tooltip_text=Refinement.label(id)+" · "+cat
		grid.add_child(card)
		n+=1
	if n==0:make_label(materials_list,"没有匹配的食材。",14,MUTED)

func render_inventory(parent:VBoxContainer):
	make_label(parent,"共享食材库存",21,GOLD)
	if device==Workflow.PRINTER:
		inventory_summary=make_label(parent,"",14,MUTED)
		btn(parent,"取消库存勾选",clear_selected)
	if model.groups.is_empty():make_label(parent,"库存为空，请先使用打印机。",14,MUTED)
	for g in model.groups:
		var id:int=g.id
		var panel=PanelContainer.new()
		panel.add_theme_stylebox_override("panel",panel_style(PIX_BG,PIX_BORDER,5,1))
		parent.add_child(panel)
		var row=HBoxContainer.new()
		panel.add_child(row)
		ready_card(row,g,58,id==confirmed_sample and report.get("complete",false),false)
		var content=box(row)
		content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var check=CheckBox.new()
		check.text=g.get("name",model.names(g.materials))
		check.button_pressed=id in selected
		check.toggled.connect(func(c:bool):toggle_group(id,c))
		check.clip_text=true
		check.tooltip_text=check.text
		check.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		content.add_child(check)
		inventory_checks[id]=check
		var materials=make_label(content,model.names(g.materials),12,MUTED)
		materials.max_lines_visible=2
		materials.tooltip_text=materials.text
		var history:Array[String]=[]
		for j in g.get("history",[]):
			if int(j)<model.events.size():history.append(model.events[int(j)].op)
		if not history.is_empty():
			var chain=make_label(content," → ".join(history),11,GOLD)
			chain.max_lines_visible=2
			chain.tooltip_text=chain.text
		var remove=btn(content,"移除",remove_sample.bind(id))
		remove.tooltip_text="仅移除这份样品，可撤销。"
