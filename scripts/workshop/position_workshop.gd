extends "res://scripts/workshop/navigation_workshop.gd"
const Position=preload("res://scripts/research/position_data.gd")
const V27Model=preload("res://scripts/research/position_model.gd")
const V27Board=preload("res://scripts/research/position_board.gd")
const SAVE_V27="user://food_alchemy_workshop_v27.json"
const SAVE_STAGE1="user://food_alchemy_workshop_v27_stage1.json"
var clue_id:String="water"
var position_feedback:String=""
var lab_grid:Control

func new_workshop_model():return V27Model.new()
func workshop_version_label()->String:return "V0.28 · 单格设计版"
func workshop_save_path()->String:return SAVE_STAGE1
func workshop_save_version()->int:return 27
func workshop_migration_path()->String:return ""
func workshop_migration_version()->int:return 27
func workshop_archives()->Array:
	Position.activate_catalog()
	return Position.archives()
func load_workshop_extra(s:Dictionary):
	super.load_workshop_extra(s)
	if int(s.get("version",0))!=27:model.migrate_progress(str(s.get("active_order","")))

func load_state():
	# The redesign uses a fresh save without importing or overwriting old progress.
	if not FileAccess.file_exists(workshop_save_path()):
		archives=workshop_archives()
		model=new_workshop_model()
		device=Workflow.PRINTER
		model.select_station(device)
		status="单格研发工坊已就绪。先发现基础食材，再完成训练委托。"
		return
	super.load_state()
	for record in [recipes,model.groups,model.events,model.undo_stack]:
		Position.migrate_materials(record)
	for g in model.groups:
		if g.op=="未加工":g.name=model.names(g.materials)

func open_lab():
	commission_open=false
	sample_page=""
	notebook_id=""
	research_open=true
	render()

func close_lab():
	research_open=false
	render()

func lab_printer_label()->String:return "食材开发 · 位置合成 Lv.%d"%model.printer_level
func render_home():
	super.render_home()
	var nav:Node=root.find_child("WorkshopNavigation",true,false)
	if is_instance_valid(nav):
		var label=make_label(nav,"打印机 Lv.%d / %d\n%s"%[model.printer_level,Position.ACTIVE_MAX_LEVEL,Position.STAGES[model.printer_level-1]],16,GOLD)
		nav.move_child(label,1)

func edit_slot(slot:int,erase:bool=false):
	var token:String="" if erase or model.position_board[slot]==chosen_tile else chosen_tile
	if model.edit_position(slot,token):
		position_feedback=""
		render()

func pick_module(token:String):
	chosen_tile=token
	render()

func run_synthesis():
	var r:Dictionary=model.synthesize()
	position_feedback=r.reason
	status=r.reason
	render()

func upgrade_printer():
	if model.upgrade():
		status="打印机升级至 Lv.%d，开放新格位。"%model.printer_level
		position_feedback=status
	render()

func set_clue(id:String):
	clue_id=id
	render()

func obtain_clue():
	model.position_clues[clue_id]=true
	render()

func render_lab():
	scroll_views.clear()
	scroll_restore.clear()
	render_device=""
	controls.clear()
	inventory_checks.clear()
	print_button=null
	print_summary=null
	print_strip=null
	input_strip=null
	if is_instance_valid(root):
		remove_child(root)
		root.queue_free()
	root=VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left=14
	root.offset_top=10
	root.offset_right=-14
	root.offset_bottom=-10
	add_child(root)
	var header=HBoxContainer.new()
	root.add_child(header)
	make_label(header,"食物炼金术 / 食材开发",23,GOLD).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	make_label(header,"打印机 Lv.%d / %d · 发现 %d / %d"%[model.printer_level,Position.ACTIVE_MAX_LEVEL,model.discoveries.size(),model.catalog().size()],16,GREEN)
	btn(header,"返回",close_lab)
	line(root)
	var body=HBoxContainer.new()
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	root.add_child(body)
	var left=section(body,280)
	var center=section(body,460,true)
	var right=section(body,300)
	make_label(left,"文献残页与食材图鉴",20,GOLD)
	make_label(left,"残页提供物质组成；位置需要自行探索。",13,MUTED)
	var list=OptionButton.new()
	list.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var ids:Array=[]
	for row in Position.RECIPES:
		var id:String=row[0]
		if id in ids or Position.level_for(id)>model.printer_level:continue
		ids.append(id)
		list.add_item(Refinement.label(id)+(" · 已发现" if model.discoveries.has(id) else ""))
	if ids.is_empty():
		list.free()
		make_label(left,"本级暂无可研发的食材配方。",15,MUTED)
	else:
		if clue_id not in ids:clue_id=ids[0]
		list.select(ids.find(clue_id))
		list.item_selected.connect(func(i:int):set_clue(ids[i]))
		left.add_child(list)
		var r:Array=Position.recipe(clue_id)
		make_label(left,Refinement.label(clue_id)+" · Lv.%d"%Position.level_for(clue_id),18,GOLD)
		if model.discoveries.has(clue_id):
			for recipe in Position.recipes_for(clue_id):
				if str(recipe[1]).rstrip("-").length()>model.printer_level:continue
				var lines:Array[String]=[]
				var tokens:Array=Position.pattern_board(recipe[1])
				for i in range(7):
					var token:String=tokens[i]
					if token!="":lines.append("%d号位：%s"%[i+1,Position.label(token)])
				make_label(left,"已知配方\n"+"\n".join(lines),15,GREEN)
		elif model.position_clues.has(clue_id):
			var tokens:Array=Position.board_for(clue_id).filter(func(t):return t!="")
			tokens.sort()
			var labels:Array[String]=[]
			for t in tokens:labels.append(Position.label(t))
			make_label(left,"残页记载："+ "、".join(labels)+"\n最高格位：%d"%Position.level_for(clue_id),15,INK)
		else:
			btn(left,"领取文献残页",obtain_clue)
			make_label(left,"临时文献交接入口（遗迹玩法待定）。",12,MUTED)
		make_label(left,"料理用途："+str(r[2]),14,MUTED)
	line(left)
	make_label(left,"成长阶段 · "+Position.STAGES[model.printer_level-1],19,GOLD)
	if model.printer_level<Position.ACTIVE_MAX_LEVEL:
		make_label(left,"本级发现 %d / %d\n%s：%s"%[model.discovery_count(),Position.TARGETS[model.printer_level-1],"训练委托" if model.printer_level<=3 else "正式委托","已完成" if model.stage_delivery() else "待完成"],15,INK)
		btn(left,"升级打印机",upgrade_printer,model.can_upgrade()).name="UpgradePrinter"
	else:
		var target:int=0
		for id in model.catalog():
			if Position.level_for(id)==model.printer_level:target+=1
		make_label(left,"单格研发 %d / %d"%[model.discovery_count(),target],15,GREEN)
		make_label(left,"后续格位暂未开放，将随食材设计扩展。",14,MUTED)
	make_label(center,"位置合成矩阵",22,GOLD)
	make_label(center,"点击槽位放置 · 再次点击同种物质移除 · 右键清除",13,MUTED)
	lab_grid=V27Board.new()
	lab_grid.name="PositionBoard"
	center.add_child(lab_grid)
	lab_grid.configure(model.position_board,model.printer_level)
	lab_grid.slot_pressed.connect(edit_slot)
	var actions=HBoxContainer.new()
	center.add_child(actions)
	btn(actions,"清空",func():model.clear_positions();position_feedback="";render())
	btn(actions,"撤销",func():model.undo_position();position_feedback="";render(),not model.position_history.is_empty())
	btn(actions,"开始合成",run_synthesis).name="SynthesizePosition"
	make_label(center,position_feedback if position_feedback!="" else "等待合成 · 研发不消耗打印原料",16,GOLD)
	make_label(right,"基础物质",20,GOLD)
	var grid=GridContainer.new()
	grid.columns=2
	right.add_child(grid)
	for t in Materials.MODULES:
		var b=btn(grid,Position.label(t),pick_module.bind(t))
		b.custom_minimum_size=Vector2(110,46)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.add_theme_color_override("font_color",Materials.family(t).lightened(0.35))
		if t==chosen_tile:b.add_theme_stylebox_override("normal",panel_style(PIX_TEAL,GOLD,7))
	btn(right,"擦除工具",pick_module.bind(""))
	make_label(right,"当前："+(Position.label(chosen_tile) if chosen_tile!="" else "擦除"),15,GREEN)
	line(right)
	make_label(right,"当前只开放中心 1 号位。九种基础物质分别可合成一种初级食材，后续格位待设计。",14,MUTED)
	make_label(root,status,14,GOLD)

func order_lock_reason(id:String)->String:
	return "打印机 Lv.%d 后开放。"%Position.order_level(id)

func render_archive(parent:VBoxContainer):
	if not current().get("training",false):
		super.render_archive(parent)
		return
	make_label(parent,"工坊训练委托",16,GOLD)
	make_label(parent,current().name,21)
	make_label(parent,current().clue,15,INK)
	make_label(parent,"完成制作后在料理机交付。",14,MUTED)

func render_collection(parent:VBoxContainer,intake:bool):
	if intake:
		make_label(parent,"遗迹探索尚未开放",19,GOLD)
		make_label(parent,"请通过食材开发发现新蓝图。已有样本仍可扫描。",15,MUTED)
		btn(parent,"前往食材开发",open_lab)
		return
	super.render_collection(parent,false)


func render_atlas():
	if atlas_archives().is_empty():
		make_label(root,"正式美食档案将在下一阶段重新设计。当前可完成单格基础食材研发与训练委托。",19,MUTED)
		return
	super.render_atlas()
