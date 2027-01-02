extends "res://scripts/workshop/custom_workshop.gd"
const Refinement=preload("res://scripts/cooking/refinement_data.gd")
const RefinedModel=preload("res://scripts/cooking/refinement_model.gd")
const SAVE_V20="user://food_alchemy_workshop_v20.json"
var action_help:Label

func new_workshop_model():
	return RefinedModel.new()

func workshop_save_path()->String:
	return SAVE_V20

func workshop_save_version()->int:
	return 20

func workshop_version_label()->String:
	return "V0.20"

func workshop_migration_path()->String:
	return SAVE_V19

func workshop_archives()->Array:return Refinement.archives()

func load_state():
	archives=workshop_archives()
	super.load_state()

func render_printer(parent:VBoxContainer):
	make_label(parent,"食材按用途分类。普通油脂、盐、糖等同类材料合并；特色调料保持独立。",14,MUTED)
	make_label(parent,"便捷半成品可直接打印，也可用原料自行备料。支持搜索常见别名（如花生油）。",13,MUTED)
	var filters=HBoxContainer.new()
	parent.add_child(filters)
	var filter=OptionButton.new()
	for c in Refinement.CATEGORIES:filter.add_item(c)
	if category not in Refinement.CATEGORIES:category="全部"
	filter.select(Refinement.CATEGORIES.find(category))
	filter.item_selected.connect(func(i:int):category=Refinement.CATEGORIES[i];refresh_materials())
	filters.add_child(filter)
	var search=LineEdit.new()
	search.placeholder_text="搜索食材、调料或别名"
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
		var cat:String=Refinement.category(id)
		if category!="全部" and cat!=category:continue
		if not Refinement.matches_search(id,query):continue
		var b=CheckBox.new()
		b.text=Refinement.label(id)+" · "+cat
		b.button_pressed=print_selection.has(id)
		b.toggled.connect(func(c:bool):toggle_print(id,c))
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.clip_text=true
		b.tooltip_text=b.text
		if id=="oil":b.tooltip_text+="\n通用油脂：花生油、豆油、菜籽油等统一为此项。"
		if id=="olive":b.tooltip_text+="\n独立特色油脂；仅在合适的食谱中可替代普通食用油。"
		grid.add_child(b)
		n+=1
	if n==0:make_label(materials_list,"没有匹配的食材；可切换至全部分类。",14,MUTED)

func render_controls(parent:VBoxContainer):
	super.render_controls(parent)
	action_help=make_label(parent,"",13,MUTED)

func update_selection_controls():
	super.update_selection_controls()
	var enabled_count:int=0
	for op in controls:
		var b:Button=controls[op]
		if not is_instance_valid(b):continue
		var reason:String=model.preflight(device,op,selected)
		b.disabled=not reason.is_empty()
		b.tooltip_text=reason if not reason.is_empty() else "可执行："+op
		if not b.disabled:enabled_count+=1
	if is_instance_valid(action_help) and device!=Workflow.PRINTER:
		action_help.text="已选 %d 份样品 · %d 项工艺可执行。悬停禁用工艺可查看原因。"%[selected.size(),enabled_count] if not selected.is_empty() else "请先勾选共享库存中的样品。"

func render_report(parent:VBoxContainer):
	if report.is_empty():return
	make_label(parent,"鉴定结果 · "+str(report.get("sample_name","所选成品")),14,MUTED)
	make_label(parent,"复原度 %d%% · %s"%[report.score,"复原成功" if report.complete else "继续研究"],23,GREEN if report.complete else GOLD)
	make_label(parent,"食材 %d/35 · 调味 %d/25 · 工艺 %d/40"%[report.food,report.season,report.process],14,MUTED)
	make_label(parent,"工艺条件：%d/%d · 额外加工：%d"%[int(report.get("matched",0)),int(report.get("checkpoints",0)),int(report.get("extra_steps",0))],14,MUTED)
	for f in report.feedback:make_label(parent,f,14,GREEN if report.complete else INK)
	if not report.hint.is_empty():
		if hint_open:make_label(parent,report.hint,14,GOLD)
		else:btn(parent,"查看一条线索",reveal_hint)
