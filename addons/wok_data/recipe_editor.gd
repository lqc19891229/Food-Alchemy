@tool
extends MarginContainer
## Main-screen recipe workbench. Changes stay in memory until validated and saved.
const Workspace = preload("res://tools/recipe_workspace.gd")
const Store = preload("res://tools/resource_store.gd")
const Analysis = preload("res://tools/recipe_analysis.gd")
const Art = preload("res://scripts/art.gd")
signal data_saved
signal inspect_resource(path: String)
var workspace := Workspace.new()
var dirty := false
var loaded := false
var selected := -1
var search: LineEdit
var station_filter: OptionButton
var recipe_list: ItemList
var list_count: Label
var form_box: VBoxContainer
var preview_box: VBoxContainer
var status_label: Label
var save_button: Button
var add_button: Button
var duplicate_button: Button
var delete_button: Button
var confirm: ConfirmationDialog
var pending_action: Callable
var timer: Timer
var last_analysis: Dictionary = {}
var last_errors: Array = []
var fields: Dictionary = {}
var syncing := false
var overview_dialog: AcceptDialog
var overview_tree: Tree
var overview_order: OptionButton
var overview_summary: Label
var overview_records: Array = []

func _ready() -> void:
	if is_instance_valid(recipe_list): return
	for margin in ["margin_left","margin_right","margin_top","margin_bottom"]: add_theme_constant_override(margin,12)
	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation",10)
	add_child(root_box)
	var top := HBoxContainer.new()
	root_box.add_child(top)
	var heading := _label("菜谱编辑器",23)
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(heading)
	top.add_child(_button("平衡总览",_open_overview))
	top.add_child(_button("重新载入 CSV",_ask_reload))
	save_button = _button("保存全部并导入",_save)
	top.add_child(save_button)
	status_label = _label("",13)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root_box.add_child(status_label)

	var split := HSplitContainer.new()
	split.size_flags_vertical = SIZE_EXPAND_FILL
	root_box.add_child(split)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 220
	left.add_theme_constant_override("separation",6)
	split.add_child(left)
	left.add_child(_label("菜谱库",17))
	search = LineEdit.new()
	search.placeholder_text = "搜索菜名 / ID"
	search.text_changed.connect(func(_text): _refresh_list())
	left.add_child(search)
	station_filter = OptionButton.new()
	station_filter.add_item("全部工位")
	station_filter.add_item("炒锅")
	station_filter.add_item("炖锅")
	station_filter.item_selected.connect(func(_index): _refresh_list())
	left.add_child(station_filter)
	list_count = _label("")
	left.add_child(list_count)
	recipe_list = ItemList.new()
	recipe_list.size_flags_vertical = SIZE_EXPAND_FILL
	recipe_list.item_selected.connect(func(index): _select_row(int(recipe_list.get_item_metadata(index))))
	left.add_child(recipe_list)
	var actions := HBoxContainer.new()
	left.add_child(actions)
	add_button = _button("新建",_add)
	duplicate_button = _button("复制",_duplicate)
	delete_button = _button("删除",_ask_delete)
	for b in [add_button,duplicate_button,delete_button]:
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		actions.add_child(b)

	var right_split := HSplitContainer.new()
	right_split.size_flags_horizontal = SIZE_EXPAND_FILL
	split.add_child(right_split)
	var middle := _scroll_column(right_split,350)
	form_box = middle
	var right := _scroll_column(right_split,345)
	preview_box = right
	confirm = ConfirmationDialog.new()
	confirm.title = "确认操作"
	add_child(confirm)
	confirm.confirmed.connect(func(): 
		if pending_action.is_valid(): pending_action.call()
		pending_action = Callable())
	timer = Timer.new()
	timer.one_shot = true
	timer.wait_time = 0.18
	timer.timeout.connect(_refresh_preview)
	add_child(timer)
	_build_overview()
	_reload()

func _scroll_column(parent: Control, minimum: float) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = minimum
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	parent.add_child(panel)
	var margin := MarginContainer.new()
	for m in ["margin_left","margin_right","margin_top","margin_bottom"]: margin.add_theme_constant_override(m,12)
	panel.add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",8)
	scroll.add_child(content)
	return content

func _label(value: String, font_size: int = 14, color: Color = Color.WHITE) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",font_size)
	if color!=Color.WHITE: label.add_theme_color_override("font_color",color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _button(value: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = value
	button.pressed.connect(action)
	return button

func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

func _status(value: String, error: bool = false) -> void:
	status_label.text = value
	status_label.add_theme_color_override("font_color",Color("f4a29a") if error else Color("9dd8bf"))

func _ask(value: String, action: Callable) -> void:
	pending_action = action
	confirm.dialog_text = value
	confirm.popup_centered(Vector2i(440,160))

func _ask_reload() -> void:
	if dirty: _ask("重新载入会丢弃本次尚未保存的全部编辑，确定继续？",_reload)
	else: _reload()

func _reload() -> void:
	if not workspace.load_document(workspace.folder,workspace.output):
		loaded = false
		dirty = false
		selected = -1
		last_errors = workspace.load_errors.duplicate()
		_status("无法载入 CSV，请在外部表格修正后重新载入。",true)
		_refresh_list()
		_render_form()
		_refresh_preview()
		return
	loaded = true
	dirty = false
	selected = 0 if not workspace.rows.is_empty() else -1
	_status("已载入 CSV · 可新建或修改菜谱")
	_refresh_list()
	_render_form()
	_refresh_preview()

func _refresh_list() -> void:
	if not is_instance_valid(recipe_list): return
	recipe_list.clear()
	if loaded:
		var query := search.text.strip_edges().to_lower()
		for i in range(workspace.rows.size()):
			var row: Dictionary = workspace.rows[i]
			if query!="" and not (str(row.name)+" "+str(row.id)).to_lower().contains(query): continue
			if station_filter.selected>0 and row.station!=["","wok","pot"][station_filter.selected]: continue
			var index := recipe_list.add_item("%s  ·  %s" % [row.name if row.name!="" else "未命名",row.id])
			recipe_list.set_item_metadata(index,i)
			if i==selected: recipe_list.select(index)
	list_count.text = "%d / %d 道菜谱" % [recipe_list.item_count,workspace.rows.size() if loaded else 0]
	add_button.disabled = not loaded
	duplicate_button.disabled = not loaded or selected<0
	delete_button.disabled = not loaded or selected<0
	save_button.disabled = not loaded or not dirty

func _select_row(index: int) -> void:
	if not loaded or index<0 or index>=workspace.rows.size(): return
	selected = index
	_render_form()
	_refresh_preview()
	_refresh_list()

func _changed() -> void:
	dirty = true
	save_button.disabled = false
	_status("有尚未保存的更改 · 修改只存在于编辑器草稿")
	timer.start()

func _set_field(key: String, value: String, rebuild: bool = false) -> void:
	if syncing or selected<0: return
	var row: Dictionary = workspace.rows[selected]
	if row.get(key,"")==value: return
	row[key] = value
	_changed()
	if rebuild: _render_form()

func _add() -> void:
	if not loaded: return
	workspace.rows.append(workspace.blank_row(workspace.unique_id("new_recipe")))
	search.clear()
	station_filter.select(0)
	_select_row(workspace.rows.size()-1)
	_changed()

func _duplicate() -> void:
	if selected<0: return
	var row: Dictionary = workspace.rows[selected].duplicate(true)
	row.id = workspace.unique_id(str(row.id).strip_edges()+"_copy")
	row.name = str(row.name)+"（副本）"
	workspace.rows.append(row)
	search.clear()
	station_filter.select(0)
	_select_row(workspace.rows.size()-1)
	_changed()

func _ask_delete() -> void:
	if selected<0: return
	var target := selected
	_ask("从草稿中删除「%s」？引用该菜谱的复烹配方需要一并调整。" % workspace.rows[target].name,func():
		workspace.rows.remove_at(target)
		selected = mini(target,workspace.rows.size()-1)
		_render_form()
		_refresh_list()
		_changed()
		_refresh_preview())

func _save() -> void:
	if not loaded or not dirty: return
	timer.stop()
	var result := workspace.save()
	if not result.errors.is_empty():
		last_errors = result.errors.duplicate()
		_status("保存失败，请查看具体原因。",true)
		_render_errors(last_errors)
		return
	dirty = false
	_status("已保存 recipes.csv 并生成 game_data.tres；重新运行游戏即可使用。")
	_refresh_list()
	_refresh_preview()
	data_saved.emit()

func _section(parent: VBoxContainer, title: String) -> void:
	parent.add_child(HSeparator.new())
	parent.add_child(_label(title,17,Color("dfc18f")))

func _line(parent: VBoxContainer, title: String, key: String, value: String) -> void:
	parent.add_child(_label(title,13))
	var input := LineEdit.new()
	input.text = value
	input.text_changed.connect(func(text): _set_field(key,text))
	parent.add_child(input)
	fields[key] = input

func _option(parent: Control, key: String, chosen: String, options: Array, on_change: Callable) -> OptionButton:
	var control := OptionButton.new()
	control.size_flags_horizontal = SIZE_EXPAND_FILL
	var item_index := -1
	for option in options:
		var index := control.item_count
		control.add_item(option.label)
		control.set_item_metadata(index,option.id)
		if option.id==chosen: item_index = index
	if item_index<0:
		item_index = control.item_count
		control.add_item("⚠ "+chosen)
		control.set_item_metadata(item_index,chosen)
	control.select(item_index)
	control.item_selected.connect(func(index): on_change.call(str(control.get_item_metadata(index))))
	parent.add_child(control)
	fields[key] = control
	return control

func _render_form() -> void:
	_clear(form_box)
	fields.clear()
	form_box.add_child(_label("配方编辑",19))
	if not loaded or selected<0:
		form_box.add_child(_label("请选择或新建一道菜谱。"))
		return
	syncing = true
	var row: Dictionary = workspace.rows[selected]
	var path := Store.root_for(workspace.output).path_join("recipes/"+str(row.id).strip_edges()+".tres")
	var inspect := _button("在 Inspector 中打开菜谱 Resource",func(): _request_inspect(path))
	inspect.disabled = not FileAccess.file_exists(path)
	form_box.add_child(inspect)
	_line(form_box,"菜谱 ID（修改后需同步引用）","id",row.id)
	_line(form_box,"菜名","name",row.name)
	form_box.add_child(_label("所属菜系"))
	var cuisine_choices: Array = [{"id":"","label":"公共菜谱"}]
	for cuisine in workspace.db.cuisines: cuisine_choices.append({"id":cuisine.id,"label":cuisine.name})
	_option(form_box,"cuisine_id",row.get("cuisine_id",""),cuisine_choices,func(value): _set_field("cuisine_id",value,true))
	form_box.add_child(_label("最终烹饪工位"))
	_option(form_box,"station",row.station,[{"id":"wok","label":workspace.db.equipment.wok.name},{"id":"pot","label":workspace.db.equipment.pot.name}],func(value): _set_field("station",value,true))
	form_box.add_child(_label("前置成品（可选）"))
	var predecessors: Array = [{"id":"","label":"无 · 单阶段烹饪"}]
	for i in range(workspace.rows.size()):
		var prior: Dictionary = workspace.rows[i]
		if i!=selected and prior.station!=row.station and prior.prerequisite_recipe.strip_edges()=="" and prior.id.strip_edges()!="" and prior.get("cuisine_id","") in ["",row.get("cuisine_id","")]:
			predecessors.append({"id":prior.id.strip_edges(),"label":prior.name+" · "+prior.id})
	_option(form_box,"prerequisite_recipe",str(row.prerequisite_recipe).strip_edges(),predecessors,func(value): _set_field("prerequisite_recipe",value,true))
	_section(form_box,"新增食材 / 调料")
	var occupied := int(str(row.prerequisite_recipe).strip_edges()!="")
	for i in range(1,5):
		if str(row["ingredient_%d"%i]).strip_edges()!="": occupied += 1
	var capacity: int = workspace.db.equipment.get(row.station,{"capacity":4}).capacity
	form_box.add_child(_label("卡位 %d / %d · 前置成品占 1 格" % [occupied,capacity],13,Color("f4a29a") if occupied>capacity else Color("a8c5bd")))
	for i in range(1,5): _ingredient_slot(row,i)
	_section(form_box,"评分奖励")
	for info in [{"key":"bonus_base","label":"经典菜谱基础奖励"},{"key":"bonus_per_spice","label":"每种不同调料奖励"},{"key":"bonus_per_extra_heat","label":"每次额外热加工奖励"}]:
		var line := HBoxContainer.new()
		var label := _label(info.label,13)
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(label)
		var spin := SpinBox.new()
		spin.min_value = 0
		spin.max_value = 999
		spin.step = 1
		spin.value = float(row[info.key])
		var key: String = info.key
		spin.value_changed.connect(func(value): _set_field(key,str(int(value))))
		line.add_child(spin)
		form_box.add_child(line)
		fields[key] = spin
	form_box.add_child(_label("策划备注"))
	var notes := TextEdit.new()
	notes.custom_minimum_size.y = 76
	notes.text = row.notes
	notes.text_changed.connect(func(): _set_field("notes",notes.text))
	form_box.add_child(notes)
	fields["notes"] = notes
	syncing = false

func _ingredient_slot(row: Dictionary, index: int) -> void:
	var key := "ingredient_%d"%index
	var shape_key := "shape_%d"%index
	var ingredient: String = str(row[key]).strip_edges()
	var shape: String = str(row[shape_key]).strip_edges()
	var entry := VBoxContainer.new()
	form_box.add_child(entry)
	var line := HBoxContainer.new()
	entry.add_child(line)
	var icon := Art.new()
	icon.custom_minimum_size = Vector2(38,38)
	line.add_child(icon)
	if workspace.db.catalog.has(ingredient):
		icon.setup(ingredient,Color(workspace.db.catalog[ingredient].color),"food",0,shape)
	else: icon.modulate.a = 0.0
	var controls := VBoxContainer.new()
	controls.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(controls)
	var choices: Array = [{"id":"","label":"卡位 %d · 空"%index}]
	for group in ["main","side","spice"]:
		for id in workspace.db.catalog:
			var data: Dictionary = workspace.db.catalog[id]
			if data.kind==group and data.cuisine_id in ["",row.get("cuisine_id","")]: choices.append({"id":id,"label":data.name+" · "+{"main":"主料","side":"配菜","spice":"调料"}[group]})
	_option(controls,key,ingredient,choices,func(value):
		workspace.rows[selected][key] = value
		workspace.rows[selected][shape_key] = ""
		_changed()
		_render_form())
	var shapes: Array = [{"id":"","label":"不限制切法"}]
	if workspace.db.catalog.has(ingredient):
		var data: Dictionary = workspace.db.catalog[ingredient]
		if data.cuts.is_empty(): shapes[0].label = "无需切配"
		for cut in data.cut_order: shapes.append({"id":cut,"label":data.cuts[cut]+" · "+workspace.db.cut_forms[cut].label})
	var shape_control := _option(controls,shape_key,shape,shapes,func(value): _set_field(shape_key,value,true))
	shape_control.disabled = ingredient=="" or shapes.size()==1
	if workspace.db.catalog.has(ingredient):
		var ingredient_resource: Resource = workspace.db.ingredient_by_id(ingredient)
		var path := Store.resource_path(Store.root_for(workspace.output),ingredient_resource)
		var inspect := _button("打开食材 Resource",func(): _request_inspect(path))
		inspect.disabled = not FileAccess.file_exists(path)
		controls.add_child(inspect)

func _request_inspect(path: String) -> void:
	if dirty:
		_status("请先保存或重新载入草稿，再单独编辑 Resource。",true)
		return
	inspect_resource.emit(path)

func _render_errors(errors: Array) -> void:
	_clear(preview_box)
	preview_box.add_child(_label("数据校验",19))
	preview_box.add_child(_label("请先修正以下问题；不会覆盖已保存数据。",14,Color("f4a29a")))
	for problem in errors: preview_box.add_child(_label(str(problem),13))

func _refresh_preview() -> void:
	_refresh_list()
	last_analysis = {}
	last_errors = []
	if not loaded:
		last_errors = workspace.load_errors.duplicate()
		_render_errors(last_errors)
		return
	var external := workspace.external_changes()
	if not external.is_empty():
		last_errors = ["检测到外部 CSV 修改，请重新载入："+", ".join(external)]
		_render_errors(last_errors)
		return
	var result := workspace.validate()
	if not result.errors.is_empty():
		last_errors = result.errors.duplicate()
		_render_errors(last_errors)
		return
	if selected<0:
		_clear(preview_box)
		preview_box.add_child(_label("请选择一道菜谱进行预览。"))
		return
	last_analysis = Analysis.analyze(result.data,str(workspace.rows[selected].id).strip_edges())
	_render_analysis(last_analysis,result.data)

func _card(parent: VBoxContainer) -> VBoxContainer:
	var panel := PanelContainer.new()
	parent.add_child(panel)
	var margin := MarginContainer.new()
	for m in ["margin_left","margin_right","margin_top","margin_bottom"]: margin.add_theme_constant_override(m,8)
	panel.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",5)
	margin.add_child(content)
	return content

func _render_analysis(result: Dictionary, db: Resource) -> void:
	_clear(preview_box)
	preview_box.add_child(_label("烹饪与平衡预览",19))
	if not result.ok:
		preview_box.add_child(_label(result.error,14,Color("f4a29a")))
		if result.has("probability"):
			preview_box.add_child(_label("下方仅表示原料齐全概率，目标菜谱未必能命中。",13))
			_render_probability(result.probability)
		return
	var dish: Dictionary = result.dish
	var summary := _card(preview_box)
	summary.add_child(_label(dish.name,20))
	summary.add_child(_label("%d 分  ·  %d 星  ·  %d 次热加工" % [dish.points,dish.quality,dish.heat_steps],21,Color("9dd8bf")))
	summary.add_child(_label("标签："+ " / ".join(dish.tags),13))
	summary.add_child(_label("串行加工 %.1f 秒（基础设备，不含拖放与等待）" % result.seconds_serial,13))
	_section(preview_box,"料理工序")
	for i in range(result.stages.size()):
		var stage: Dictionary = result.stages[i]
		var block := _card(preview_box)
		block.add_child(_label("阶段 %d  ·  %s" % [i+1,db.equipment[stage.station].name],16))
		for prep in stage.prep:
			block.add_child(_label("菜板  %s  ·  %.1f秒%s" % [prep.name,prep.seconds,"（示例切法）" if prep.wildcard else ""],13))
		var ingredients := HBoxContainer.new()
		block.add_child(ingredients)
		for item in stage.items:
			var tile := VBoxContainer.new()
			tile.size_flags_horizontal = SIZE_EXPAND_FILL
			ingredients.add_child(tile)
			var icon := Art.new()
			icon.custom_minimum_size = Vector2(38,38)
			tile.add_child(icon)
			icon.setup(item.key,Color(item.color),"food",0,item.get("shape",""))
			var item_name := _label(item.name,12)
			item_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tile.add_child(item_name)
		block.add_child(_label("↓  %s  %.1f 秒 → %s" % [db.equipment[stage.station].name,stage.cook_seconds,stage.name],14,Color("dfc18f")))
	_render_probability(result.probability)
	_section(preview_box,"食客适配")
	for guest in result.guests:
		var guest_box := _card(preview_box)
		var line := HBoxContainer.new()
		guest_box.add_child(line)
		var icon := Art.new()
		icon.custom_minimum_size = Vector2(36,36)
		icon.setup("guest",Color(guest.color),"guest",guest.face)
		line.add_child(icon)
		var name := _label(guest.name,15)
		name.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(name)
		line.add_child(_label("%d%% · %d分" % [guest.rating,guest.earned],15,Color("9dd8bf") if guest.rating>=70 else Color("f4a29a")))
		var bar := ProgressBar.new()
		bar.max_value = 100
		bar.value = guest.rating
		bar.show_percentage = false
		bar.custom_minimum_size.y = 7
		guest_box.add_child(bar)
		guest_box.add_child(_label("满足："+(" / ".join(guest.matched) if not guest.matched.is_empty() else "无")+" · 缺少："+(" / ".join(guest.missed) if not guest.missed.is_empty() else "无"),12))
		if guest.avoid_hit: guest_box.add_child(_label("触发忌口："+guest.avoid,12,Color("f4a29a")))

func _render_probability(probability: Dictionary) -> void:
	_section(preview_box,"随机补给可制作概率")
	var block := _card(preview_box)
	if probability.has("by_cuisine"):
		block.add_child(_label("公共菜谱各菜系补给概率（初抽 / 锁列重抽）",13))
		for entry in probability.by_cuisine:
			block.add_child(_label("%s  %.2f%% / %.2f%%" % [entry.name,100.0*entry.value.first,100.0*entry.value.locked],13))
		block.add_child(_label("下方显示初次概率最低的菜系",12))
	block.add_child(_label("初次抽取  %.2f%%" % (100.0*probability.first),19,Color("9dd8bf")))
	block.add_child(_label("锁列 + %d 次重抽  %.2f%%" % [probability.rerolls,100.0*probability.locked],19,Color("dfc18f")))
	for i in range(3):
		var column: Dictionary = probability.columns[i]
		block.add_child(_label("%s列：%d 张需求 · 首抽 %.2f%%" % [["主料","配菜","调料"][i],column.required.size(),100.0*column.first],13))
	for reason in probability.blocked: block.add_child(_label(reason,13,Color("f4a29a")))
	block.add_child(_label("按单站、单菜、无升级计算；目标已知时锁定满足要求的整列。不计其他菜消耗、营业时限。",12))


func _build_overview() -> void:
	overview_dialog = AcceptDialog.new()
	overview_dialog.title = "菜谱平衡总览 · 当前草稿"
	overview_dialog.ok_button_text = "关闭"
	add_child(overview_dialog)
	var content := VBoxContainer.new()
	content.custom_minimum_size = Vector2(760,420)
	overview_dialog.add_child(content)
	overview_summary = _label("")
	content.add_child(overview_summary)
	overview_order = OptionButton.new()
	for text in ["首抽概率从低到高","锁列概率从低到高","料理分从高到低","满意食客从少到多","菜谱 ID 顺序"]:
		overview_order.add_item(text)
	overview_order.item_selected.connect(func(_index): _fill_overview())
	content.add_child(overview_order)
	overview_tree = Tree.new()
	overview_tree.columns = 6
	overview_tree.hide_root = true
	overview_tree.column_titles_visible = true
	var titles := ["菜谱 / ID","分数","首抽","锁列重抽","满意食客","检查结果"]
	for i in range(titles.size()): overview_tree.set_column_title(i,titles[i])
	for i in [1,2,3,4]:
		overview_tree.set_column_expand(i,false)
		overview_tree.set_column_custom_minimum_width(i,75)
	overview_tree.set_column_custom_minimum_width(0,165)
	overview_tree.set_column_custom_minimum_width(5,180)
	overview_tree.size_flags_vertical = SIZE_EXPAND_FILL
	overview_tree.item_activated.connect(_overview_select)
	content.add_child(overview_tree)
	content.add_child(_label("双击某道菜返回配方编辑。概率列用于比较单道目标菜的原料可得性。",12))

func _open_overview() -> void:
	_refresh_preview()
	if not loaded or not last_errors.is_empty():
		_status("请先修正当前 CSV 数据再查看平衡总览。",true)
		return
	var result := workspace.validate()
	if not result.errors.is_empty(): return
	overview_records = Analysis.audit(result.data)
	_fill_overview()
	overview_dialog.popup_centered_ratio(0.9)

func _fill_overview() -> void:
	overview_tree.clear()
	var order := overview_order.selected
	var records := overview_records.duplicate()
	records.sort_custom(func(a,b):
		match order:
			0: if not is_equal_approx(a.first,b.first): return a.first<b.first
			1: if not is_equal_approx(a.locked,b.locked): return a.locked<b.locked
			2: if a.points!=b.points: return a.points>b.points
			3: if a.happy!=b.happy: return a.happy<b.happy
		return a.id<b.id)
	var root_item := overview_tree.create_item()
	var blocked := 0
	for record in records:
		var item := overview_tree.create_item(root_item)
		item.set_text(0,record.name+" · "+record.id)
		item.set_metadata(0,record.id)
		item.set_text(1,str(record.points) if record.ok else "—")
		item.set_text(2,"%.2f%%" % (record.first*100))
		item.set_text(3,"%.2f%%" % (record.locked*100))
		item.set_text(4,"%d / %d" % [record.happy,record.guests])
		if record.warning!="":
			blocked += 1
			item.set_text(5,record.warning)
			item.set_tooltip_text(5,record.warning)
			item.set_custom_color(5,Color("f4a29a"))
		else:
			item.set_text(5,"可命中")
			item.set_custom_color(5,Color("9dd8bf"))
	overview_summary.text = "%d 道菜谱 · %d 道有可制作性警告（未保存修改也参与计算）" % [records.size(),blocked]

func _overview_select() -> void:
	var item := overview_tree.get_selected()
	if item==null: return
	var id: String = item.get_metadata(0)
	for i in range(workspace.rows.size()):
		if workspace.rows[i].id.strip_edges()==id:
			search.clear()
			station_filter.select(0)
			_select_row(i)
			overview_dialog.hide()
			return
