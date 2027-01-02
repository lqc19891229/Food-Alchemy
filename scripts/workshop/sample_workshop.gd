extends "res://scripts/workshop/investigation_workshop.gd"
const SampleModel=preload("res://scripts/research/sample_model.gd")
const SampleData=preload("res://scripts/research/sample_data.gd")
const SAVE_V23="user://food_alchemy_workshop_v23.json"
var sample_page:String=""
var catalog_filter:String="全部"
var last_scan:String=""

func new_workshop_model():return SampleModel.new()
func workshop_save_path()->String:return SAVE_V23
func workshop_save_version()->int:return 23
func workshop_version_label()->String:return "V0.23"
func workshop_migration_path()->String:
	return SAVE_V22 if FileAccess.file_exists(SAVE_V22) else super.workshop_migration_path()
func workshop_migration_version()->int:
	return 22 if FileAccess.file_exists(SAVE_V22) else super.workshop_migration_version()

func workshop_extra_state()->Dictionary:
	var state:Dictionary=super.workshop_extra_state()
	state["sample_collection"]=model.sample_state()
	return state

func load_workshop_extra(s:Dictionary):
	super.load_workshop_extra(s)
	if s.get("sample_collection") is Dictionary:
		model.load_sample_state(s.sample_collection)
	else:model.preserve_legacy_materials(s)

func load_state():
	super.load_state()
	# V17/18 legacy archive migration bypasses load_workshop_extra.
	model.preserve_legacy_materials(recipes)

func open_samples(page:String="scan"):
	if page not in ["scan","catalog","intake"]:return
	sample_page=page
	render()

func close_samples():
	sample_page=""
	render()

# Integration point for future exploration/merchant/commission rewards. No pathfinding
# or acquisition gameplay is embedded in the printing or culinary logic.
func receive_exploration_sample(material:String,source:String,form:String,reference:String="")->bool:
	var r:Dictionary=model.receive_sample(material,source,form,reference)
	status=r.reason
	save_state()
	render()
	return r.ok

func temporary_intake(id:String):
	var hint:Dictionary=SampleData.suggested(id)
	receive_exploration_sample(id,hint.source,hint.form,"临时样本交接 · 非正式探索")

func scan_material(id:String):
	var r:Dictionary=model.scan_sample(id)
	status=r.reason
	if r.ok:last_scan=r.material
	save_state()
	render()

func render():
	if not sample_page.is_empty():
		render_sample_page()
		save_state()
		return
	super.render()
	if not notebook_id.is_empty():return
	if not is_instance_valid(header_bar):return
	btn(header_bar,"食材图鉴 %d/%d"%[model.blueprints.size(),model.catalog().size()],open_samples.bind("catalog"))
	if in_workshop and not viewing_atlas:
		btn(header_bar,"样本终端 (%d)"%model.pending_samples.size(),open_samples.bind("scan"))

func render_printer(parent:VBoxContainer):
	btn(parent,"切换至样本扫描（%d 待扫描）"%model.pending_samples.size(),open_samples.bind("scan"))
	make_label(parent,"仅可打印已解锁蓝图；锁定食材需扫描样本或完成研发。",13,GOLD)
	super.render_printer(parent)

func refresh_materials():
	super.refresh_materials()
	if not is_instance_valid(materials_list):return
	for card in materials_list.find_children("Ingredient_*","Button",true,false):
		var id:String=str(card.name).trim_prefix("Ingredient_")
		if not model.unlocked(id):
			card.disabled=true
			card.text+="\n"+("待扫描" if model.sample_pending(id) else "未解锁")
			card.tooltip_text=Refinement.label(id)+" · "+("已有待扫描样本" if model.sample_pending(id) else "需要扫描样本或完成研发")
			card.icon=null

func toggle_print(id:String,checked:bool):
	if checked and not model.unlocked(id):return
	super.toggle_print(id,checked)

func render_sample_page():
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
	root.add_theme_constant_override("separation",10)
	add_child(root)
	var header=HBoxContainer.new()
	root.add_child(header)
	var title=make_label(header,"食品打印机 / 样本与蓝图库",23,GOLD)
	title.autowrap_mode=TextServer.AUTOWRAP_OFF
	title.clip_text=true
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	make_label(header,"%s · 已解锁 %d / %d"%[workshop_version_label(),model.blueprints.size(),model.catalog().size()],15,MUTED).autowrap_mode=TextServer.AUTOWRAP_OFF
	btn(header,"返回",close_samples)
	var nav=HBoxContainer.new()
	root.add_child(nav)
	for page in ["scan","catalog","intake"]:
		var label:String={"scan":"样本扫描","catalog":"食材图鉴","intake":"临时样本交接"}[page]
		var b=btn(nav,label,open_samples.bind(page),sample_page!=page)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y=44
	line(root)
	var body=HBoxContainer.new()
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",10)
	root.add_child(body)
	var left=section(body,285)
	art_rect(left,Art.machine(Workflow.PRINTER),220,180)
	make_label(left,"食品打印机",21,GOLD)
	make_label(left,"样本 → 扫描 → 永久蓝图 → 打印",15,INK)
	make_label(left,"待扫描 %d 份"%model.pending_samples.size(),16,GREEN)
	make_label(left,"扫描不消耗打印原料；样本不进入料理库存。",13,MUTED)
	if not last_scan.is_empty() and model.unlocked(last_scan):
		line(left)
		make_label(left,"最近扫描",15,GOLD)
		art_rect(left,Art.ingredient(last_scan),120,120)
		make_label(left,Refinement.label(last_scan)+" · 已解锁",17,GREEN)
	var content=section(body,300,true)
	match sample_page:
		"scan":render_scan_list(content)
		"catalog":render_collection(content,false)
		"intake":render_collection(content,true)
	var footer=make_label(root,status,14,GOLD)
	footer.autowrap_mode=TextServer.AUTOWRAP_OFF
	footer.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.tooltip_text=status

func render_scan_list(parent:VBoxContainer):
	make_label(parent,"待扫描样本",21,GOLD)
	if model.pending_samples.is_empty():
		make_label(parent,"尚未收到新的样本。",15,MUTED)
		btn(parent,"前往临时样本交接",open_samples.bind("intake"))
		return
	for id in model.pending_samples:
		var item:Dictionary=model.pending_samples[id]
		var frame=PanelContainer.new()
		parent.add_child(frame)
		var row=HBoxContainer.new()
		frame.add_child(row)
		var icon=make_label(row,"[ "+str(item.code)+" ]",19,GOLD)
		icon.custom_minimum_size.x=110
		var detail=box(row)
		detail.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		make_label(detail,item.form+" · 未鉴定",17,INK)
		make_label(detail,"来源：%s"%item.source,13,MUTED)
		btn(row,"扫描样本",scan_material.bind(id)).name="Scan_"+id

func set_collection_filter(i:int):
	catalog_filter=Refinement.CATEGORIES[i]
	render()

func render_collection(parent:VBoxContainer,intake:bool):
	make_label(parent,"临时样本交接" if intake else "食材收集图鉴",21,GOLD)
	if intake:
		make_label(parent,"框架测试入口：免费领取指定未解锁样本。正式遗迹探索、商人、委托奖励尚未设计；此入口将被后续玩法替换。",14,GOLD)
	else:
		make_label(parent,"已解锁 %d · 待扫描 %d · 待发现 %d"%[model.blueprints.size(),model.pending_samples.size(),model.catalog().size()-model.blueprints.size()-model.pending_samples.size()],14,MUTED)
	var filter=OptionButton.new()
	for c in Refinement.CATEGORIES:filter.add_item(c)
	filter.select(maxi(0,Refinement.CATEGORIES.find(catalog_filter)))
	filter.item_selected.connect(set_collection_filter)
	parent.add_child(filter)
	var grid=GridContainer.new()
	grid.columns=3
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	parent.add_child(grid)
	var count:int=0
	for id in model.catalog():
		if catalog_filter!="全部" and Refinement.category(id)!=catalog_filter:continue
		var available:bool=model.unlocked(id)
		var pending:bool=model.sample_pending(id)
		if intake and (available or pending):continue
		count+=1
		var panel=PanelContainer.new()
		panel.custom_minimum_size.x=185
		panel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		panel.add_theme_stylebox_override("panel",panel_style(PIX_BG,PIX_TEAL if available else PIX_BORDER,8,1))
		grid.add_child(panel)
		var vb=box(panel)
		if available:art_rect(vb,Art.ingredient(id),0,68)
		else:
			var mark=make_label(vb,SampleData.code(id),20,MUTED)
			mark.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		make_label(vb,Refinement.label(id),17,INK)
		make_label(vb,Refinement.category(id),12,MUTED)
		if available:
			var info:Dictionary=model.blueprints[id]
			make_label(vb,"已解锁 · "+str(info.get("origin","")),13,GREEN)
		elif pending:
			make_label(vb,"待扫描",13,GOLD)
			btn(vb,"前往扫描",open_samples.bind("scan"))
		else:
			var hint:Dictionary=SampleData.suggested(id)
			make_label(vb,"待发现",13,MUTED)
			if intake:
				make_label(vb,hint.source+" · "+hint.form,12,MUTED)
				btn(vb,"领取测试样本",temporary_intake.bind(id)).name="Intake_"+id
	if count==0:make_label(parent,"该分类没有待领取的样本。" if intake else "该分类暂无食材。",14,MUTED)
