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
var cuisine_filter: OptionButton
var ui_scale := 1.0
var form_panel: PanelContainer
var preview_panel: PanelContainer
var form_scroll: ScrollContainer
var preview_scroll: ScrollContainer
var view_button: Button
var compact := false
var show_details := false
var prefer_preview := true
var compact_preview := false
var slot_controls: Dictionary = {}
var slot_count: Label
var picker: AcceptDialog
var picker_search: LineEdit
var picker_list: ItemList
var picker_slot := 0
var picker_row := -1
var preview_tabs: TabBar
var preview_heading: Label
var preview_db: Resource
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
	size_flags_horizontal = SIZE_EXPAND_FILL
	size_flags_vertical = SIZE_EXPAND_FILL
	for margin in ["margin_left","margin_right","margin_top","margin_bottom"]: add_theme_constant_override(margin,_dp(10))
	var root_box := VBoxContainer.new()
	root_box.add_theme_constant_override("separation",_dp(7))
	add_child(root_box)
	var top := HBoxContainer.new()
	root_box.add_child(top)
	var heading := _label("菜谱工作台",20)
	heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	heading.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(heading)
	view_button = _button("收起预览",_toggle_preview)
	top.add_child(view_button)
	top.add_child(_button("平衡总览",_open_overview))
	top.add_child(_button("重新载入 CSV",_ask_reload))
	save_button = _button("保存全部并导入",_save)
	save_button.add_theme_color_override("font_color",Color("9dd8bf"))
	save_button.tooltip_text = "校验草稿并同步 CSV 与独立 Resource"
	top.add_child(save_button)
	status_label = _label("",13)
	status_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	root_box.add_child(status_label)

	var split := HSplitContainer.new()
	split.size_flags_vertical = SIZE_EXPAND_FILL
	root_box.add_child(split)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = _dp(196)
	left.size_flags_vertical = SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation",_dp(5))
	split.add_child(left)
	left.add_child(_label("菜谱库",17))
	search = LineEdit.new()
	search.placeholder_text = "菜名 / 食材 / ID"
	search.clear_button_enabled = true
	search.text_changed.connect(func(_text): _refresh_list())
	left.add_child(search)
	cuisine_filter = OptionButton.new()
	cuisine_filter.fit_to_longest_item = false
	cuisine_filter.add_item("全部菜系")
	cuisine_filter.set_item_metadata(0,"all")
	cuisine_filter.item_selected.connect(func(_index): _refresh_list())
	left.add_child(cuisine_filter)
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
	recipe_list.size_flags_horizontal = SIZE_EXPAND_FILL
	recipe_list.add_theme_constant_override("v_separation",_dp(8))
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
	right_split.size_flags_vertical = SIZE_EXPAND_FILL
	split.add_child(right_split)
	form_panel = _pane(right_split,390)
	form_panel.size_flags_stretch_ratio = 1.6
	var form_shell := _pane_body(form_panel)
	form_scroll = _scroll_column(form_shell)
	form_box = form_scroll.get_child(0)
	preview_panel = _pane(right_split,260)
	var preview_shell := _pane_body(preview_panel)
	preview_heading = _label("烹饪与平衡预览",17,Color("dfc18f"))
	preview_shell.add_child(preview_heading)
	preview_tabs = TabBar.new()
	for tab_name in ["工序","补给","食客"]: preview_tabs.add_tab(tab_name)
	preview_tabs.tab_changed.connect(_preview_tab_changed)
	preview_shell.add_child(preview_tabs)
	preview_scroll = _scroll_column(preview_shell)
	preview_box = preview_scroll.get_child(0)
	resized.connect(_update_layout)
	_build_picker()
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
	_update_layout.call_deferred()

func _dp(value: float) -> int:
	return roundi(value*ui_scale)

func _pane(parent: Control, minimum: float) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = _dp(minimum)
	panel.size_flags_horizontal = SIZE_EXPAND_FILL
	panel.size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(panel)
	return panel

func _pane_body(panel: PanelContainer) -> VBoxContainer:
	var margin := MarginContainer.new()
	for m in ["margin_left","margin_right","margin_top","margin_bottom"]: margin.add_theme_constant_override(m,_dp(10))
	panel.add_child(margin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation",_dp(6))
	margin.add_child(body)
	return body

func _scroll_column(parent: Control) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	parent.add_child(scroll)
	var content := VBoxContainer.new()
	content.size_flags_horizontal = SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation",_dp(7))
	scroll.add_child(content)
	return scroll

func _update_layout() -> void:
	if not is_instance_valid(preview_panel): return
	compact = size.x < _dp(960)
	form_panel.visible = not compact or not compact_preview
	preview_panel.visible = compact_preview if compact else prefer_preview
	view_button.text = ("返回配方" if compact_preview else "查看预览") if compact else ("收起预览" if prefer_preview else "展开预览")
	if not last_errors.is_empty(): view_button.text += " (%d)"%last_errors.size()

func _toggle_preview() -> void:
	if compact: compact_preview = not compact_preview
	else: prefer_preview = not prefer_preview
	_update_layout()

func _preview_tab_changed(_tab: int) -> void:
	if last_errors.is_empty() and not last_analysis.is_empty() and preview_db!=null:
		_render_analysis(last_analysis,preview_db)
		preview_scroll.scroll_vertical = 0

func _label(value: String, font_size: int = 14, color: Color = Color.WHITE) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",_dp(maxi(13,font_size)))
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
	status_label.tooltip_text = value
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
	var prior_filter: String = str(cuisine_filter.get_selected_metadata()) if cuisine_filter.selected>=0 else "all"
	cuisine_filter.clear()
	for choice in [{"id":"all","label":"全部菜系"},{"id":"","label":"公共菜谱"}]+workspace.db.cuisines:
		var idx := cuisine_filter.item_count
		cuisine_filter.add_item(choice.get("label",choice.get("name","")))
		cuisine_filter.set_item_metadata(idx,choice.id)
		if choice.id==prior_filter: cuisine_filter.select(idx)
	if cuisine_filter.selected<0: cuisine_filter.select(0)
	dirty = false
	selected = 0 if not workspace.rows.is_empty() else -1
	_status("已载入 CSV · 可新建或修改菜谱")
	_refresh_list()
	_render_form()
	_refresh_preview()

func _refresh_list() -> void:
	if not is_instance_valid(recipe_list): return
	var scroll_position := recipe_list.get_v_scroll_bar().value
	recipe_list.clear()
	if loaded:
		var query := search.text.strip_edges().to_lower()
		var scope: String = str(cuisine_filter.get_selected_metadata())
		for i in range(workspace.rows.size()):
			var row: Dictionary = workspace.rows[i]
			if scope!="all" and row.get("cuisine_id","")!=scope: continue
			if station_filter.selected>0 and row.station!=["","wok","pot"][station_filter.selected]: continue
			var ingredients: Array[String] = []
			for slot in range(1,5):
				var key: String = str(row.get("ingredient_%d"%slot,"")).strip_edges()
				if key!="": ingredients.append(str(workspace.db.catalog.get(key,{}).get("name",key))+" "+key)
			var haystack := (str(row.name)+" "+str(row.id)+" "+" ".join(ingredients)).to_lower()
			if query!="" and not haystack.contains(query): continue
			var cuisine_name := "公共"
			for cuisine in workspace.db.cuisines:
				if cuisine.id==row.get("cuisine_id",""): cuisine_name = cuisine.name
			var index := recipe_list.add_item("%s  ·  %s" % [row.name if row.name!="" else "未命名",cuisine_name])
			recipe_list.set_item_metadata(index,i)
			recipe_list.set_item_tooltip(index,str(row.name)+" · "+str(row.id)+"\n"+", ".join(ingredients))
			if i==selected: recipe_list.select(index)
	recipe_list.get_v_scroll_bar().set_deferred("value",scroll_position)
	list_count.text = "%d / %d 道菜谱" % [recipe_list.item_count,workspace.rows.size() if loaded else 0]
	add_button.disabled = not loaded
	duplicate_button.disabled = not loaded or selected<0
	delete_button.disabled = not loaded or selected<0
	save_button.disabled = not loaded or not dirty

func _select_row(index: int) -> void:
	if not loaded or index<0 or index>=workspace.rows.size(): return
	selected = index
	compact_preview = false
	_update_layout()
	_render_form()
	_refresh_preview()
	form_scroll.set_deferred("scroll_vertical",0)
	preview_scroll.set_deferred("scroll_vertical",0)
	recipe_list.ensure_current_is_visible.call_deferred()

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
	if rebuild:
		var scroll_y := form_scroll.scroll_vertical
		_render_form()
		form_scroll.set_deferred("scroll_vertical",scroll_y)

func _add() -> void:
	if not loaded: return
	workspace.rows.append(workspace.blank_row(workspace.unique_id("new_recipe")))
	search.clear()
	station_filter.select(0)
	cuisine_filter.select(0)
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
	cuisine_filter.select(0)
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
	var line := _field_row(parent,title)
	var input := LineEdit.new()
	input.size_flags_horizontal = SIZE_EXPAND_FILL
	input.text = value
	input.text_changed.connect(func(text): _set_field(key,text))
	line.add_child(input)
	fields[key] = input

func _field_row(parent: VBoxContainer, title: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation",_dp(8))
	var label := _label(title,14)
	label.custom_minimum_size.x = _dp(84)
	line.add_child(label)
	parent.add_child(line)
	return line

func _fill_option(control: OptionButton, chosen: String, options: Array) -> void:
	control.clear()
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

func _option(parent: Control, key: String, chosen: String, options: Array, on_change: Callable) -> OptionButton:
	var control := OptionButton.new()
	control.size_flags_horizontal = SIZE_EXPAND_FILL
	control.fit_to_longest_item = false
	control.clip_text = true
	_fill_option(control,chosen,options)
	control.item_selected.connect(func(index): on_change.call(str(control.get_item_metadata(index))))
	parent.add_child(control)
	fields[key] = control
	return control

func _render_form() -> void:
	_clear(form_box)
	fields.clear()
	slot_controls.clear()
	if not loaded or selected<0:
		form_box.add_child(_label("请选择或新建一道菜谱。"))
		return
	syncing = true
	var row: Dictionary = workspace.rows[selected]
	var header := HBoxContainer.new()
	form_box.add_child(header)
	var heading := _label("配方编辑",18,Color("dfc18f"))
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(heading)
	var path := Store.root_for(workspace.output).path_join("recipes/"+str(row.id).strip_edges()+".tres")
	var inspect := _button("Resource",func(): _request_inspect(path))
	inspect.tooltip_text = "在 Inspector 中打开菜谱 Resource"
	inspect.disabled = not FileAccess.file_exists(path)
	header.add_child(inspect)
	_line(form_box,"菜名","name",row.name)
	_line(form_box,"菜谱 ID","id",row.id)
	fields["id"].tooltip_text = "修改 ID 后需同步所有引用"
	var cuisine_choices: Array = [{"id":"","label":"公共菜谱"}]
	for cuisine in workspace.db.cuisines: cuisine_choices.append({"id":cuisine.id,"label":cuisine.name})
	_option(_field_row(form_box,"所属菜系"),"cuisine_id",row.get("cuisine_id",""),cuisine_choices,func(value): _set_field("cuisine_id",value,true))
	_option(_field_row(form_box,"烹饪工位"),"station",row.station,[{"id":"wok","label":workspace.db.equipment.wok.name},{"id":"pot","label":workspace.db.equipment.pot.name}],func(value): _set_field("station",value,true))
	var predecessors: Array = [{"id":"","label":"无 · 单阶段烹饪"}]
	for i in range(workspace.rows.size()):
		var prior: Dictionary = workspace.rows[i]
		if i!=selected and prior.station!=row.station and prior.prerequisite_recipe.strip_edges()=="" and prior.id.strip_edges()!="" and prior.get("cuisine_id","") in ["",row.get("cuisine_id","")]:
			predecessors.append({"id":prior.id.strip_edges(),"label":prior.name+" · "+prior.id})
	_option(_field_row(form_box,"前置成品"),"prerequisite_recipe",str(row.prerequisite_recipe).strip_edges(),predecessors,func(value): _set_field("prerequisite_recipe",value,true))
	_section(form_box,"配料与切法")
	slot_count = _label("",13)
	form_box.add_child(slot_count)
	for i in range(1,5): _ingredient_slot(row,i)
	_update_slot_count()
	var detail_toggle := Button.new()
	detail_toggle.toggle_mode = true
	detail_toggle.button_pressed = show_details
	detail_toggle.text = "积分与策划备注  "+("▾" if show_details else "▸")
	form_box.add_child(detail_toggle)
	var detail_box := VBoxContainer.new()
	form_box.add_child(detail_box)
	detail_box.visible = show_details
	detail_toggle.toggled.connect(func(open):
		show_details = open
		detail_box.visible = open
		detail_toggle.text = "积分与策划备注  "+("▾" if open else "▸"))
	for info in [{"key":"bonus_base","label":"经典菜谱基础奖励"},{"key":"bonus_per_spice","label":"每种不同调料奖励"},{"key":"bonus_per_extra_heat","label":"每次额外热加工奖励"}]:
		var line := HBoxContainer.new()
		var label := _label(info.label,14)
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
		detail_box.add_child(line)
		fields[key] = spin
	detail_box.add_child(_label("策划备注"))
	var notes := TextEdit.new()
	notes.custom_minimum_size.y = _dp(76)
	notes.text = row.notes
	notes.text_changed.connect(func(): _set_field("notes",notes.text))
	detail_box.add_child(notes)
	fields["notes"] = notes
	syncing = false

func _ingredient_choices(row: Dictionary) -> Array:
	var choices: Array = [{"id":"","label":"空卡位"}]
	for group in ["main","side","spice"]:
		for id in workspace.db.catalog:
			var data: Dictionary = workspace.db.catalog[id]
			if data.kind==group and data.cuisine_id in ["",row.get("cuisine_id","")]:
				choices.append({"id":id,"label":data.name+" · "+{"main":"主料","side":"配菜","spice":"调料"}[group]})
	return choices

func _shape_choices(ingredient: String) -> Array:
	var shapes: Array = [{"id":"","label":"不限制切法"}]
	if workspace.db.catalog.has(ingredient):
		var data: Dictionary = workspace.db.catalog[ingredient]
		if data.cuts.is_empty(): shapes[0].label = "无需切配"
		for cut in data.cut_order: shapes.append({"id":cut,"label":workspace.db.cut_forms[cut].label})
	return shapes

func _ingredient_slot(row: Dictionary, index: int) -> void:
	var key := "ingredient_%d"%index
	var shape_key := "shape_%d"%index
	var ingredient: String = str(row[key]).strip_edges()
	var shape: String = str(row[shape_key]).strip_edges()
	var line := HBoxContainer.new()
	line.name = "IngredientSlot%d"%index
	line.add_theme_constant_override("separation",_dp(4))
	form_box.add_child(line)
	line.add_child(_label("%d"%index,13))
	var icon := Art.new()
	icon.custom_minimum_size = Vector2(_dp(30),_dp(30))
	line.add_child(icon)
	var ingredient_control := _option(line,key,ingredient,_ingredient_choices(row),func(value): _set_slot_ingredient(index,value))
	ingredient_control.size_flags_stretch_ratio = 1.4
	ingredient_control.custom_minimum_size.x = _dp(92)
	var shape_control := _option(line,shape_key,shape,_shape_choices(ingredient),func(value): _set_field(shape_key,value); _update_slot(index))
	shape_control.custom_minimum_size.x = _dp(76)
	var find_button := _button("查找",_open_picker.bind(index))
	find_button.tooltip_text = "按名称 / ID / 类型搜索可用食材"
	line.add_child(find_button)
	var inspect := _button("R",_inspect_ingredient.bind(index))
	inspect.tooltip_text = "打开此配料 Resource"
	line.add_child(inspect)
	var clear := _button("×",_set_slot_ingredient.bind(index,""))
	clear.tooltip_text = "清空卡位"
	line.add_child(clear)
	slot_controls[index] = {"icon":icon,"ingredient":ingredient_control,"shape":shape_control,"clear":clear,"inspect":inspect}
	_update_slot(index)

func _update_slot(index: int) -> void:
	if selected<0 or not slot_controls.has(index): return
	var row: Dictionary = workspace.rows[selected]
	var ingredient: String = str(row["ingredient_%d"%index]).strip_edges()
	var shape: String = str(row["shape_%d"%index]).strip_edges()
	var controls: Dictionary = slot_controls[index]
	var shapes := _shape_choices(ingredient)
	_fill_option(controls.shape,shape,shapes)
	controls.shape.disabled = ingredient=="" or (shapes.size()==1 and shape=="")
	controls.shape.tooltip_text = controls.shape.get_item_text(controls.shape.selected)
	controls.ingredient.tooltip_text = controls.ingredient.get_item_text(controls.ingredient.selected)
	controls.clear.disabled = ingredient=="" and shape==""
	var known: bool = workspace.db.catalog.has(ingredient)
	controls.inspect.disabled = not known
	controls.icon.modulate.a = 1.0 if known else 0.0
	if known: controls.icon.setup(ingredient,Color(workspace.db.catalog[ingredient].color),"food",0,shape)

func _update_slot_count() -> void:
	var row: Dictionary = workspace.rows[selected]
	var occupied := int(str(row.prerequisite_recipe).strip_edges()!="")
	for i in range(1,5):
		if str(row["ingredient_%d"%i]).strip_edges()!="": occupied += 1
	var capacity: int = workspace.db.equipment.get(row.station,{"capacity":4}).capacity
	slot_count.text = "卡位 %d / %d · 前置成品占 1 格" % [occupied,capacity]
	slot_count.add_theme_color_override("font_color",Color("f4a29a") if occupied>capacity else Color("a8c5bd"))

func _set_slot_ingredient(index: int, value: String) -> void:
	if syncing or selected<0 or not slot_controls.has(index): return
	var row: Dictionary = workspace.rows[selected]
	var key := "ingredient_%d"%index
	if row[key]==value and (value!="" or row["shape_%d"%index]==""): return
	row[key] = value
	row["shape_%d"%index] = ""
	_fill_option(slot_controls[index].ingredient,value,_ingredient_choices(row))
	_update_slot(index)
	_update_slot_count()
	_changed()

func _inspect_ingredient(index: int) -> void:
	if selected<0: return
	var id: String = workspace.rows[selected]["ingredient_%d"%index]
	if not workspace.db.catalog.has(id): return
	var resource: Resource = workspace.db.ingredient_by_id(id)
	var path := Store.resource_path(Store.root_for(workspace.output),resource)
	if FileAccess.file_exists(path): _request_inspect(path)

func _build_picker() -> void:
	picker = AcceptDialog.new()
	picker.ok_button_text = "选用"
	add_child(picker)
	var body := VBoxContainer.new()
	body.custom_minimum_size = Vector2(_dp(390),_dp(330))
	picker.add_child(body)
	picker_search = LineEdit.new()
	picker_search.placeholder_text = "搜索食材名、ID、主料 / 配菜 / 调料"
	picker_search.clear_button_enabled = true
	picker_search.text_changed.connect(func(_value): _fill_picker())
	picker_search.text_submitted.connect(func(_value):
		if not picker_list.get_selected_items().is_empty(): _accept_picker(); picker.hide())
	body.add_child(picker_search)
	picker_list = ItemList.new()
	picker_list.size_flags_vertical = SIZE_EXPAND_FILL
	picker_list.item_activated.connect(func(_index): _accept_picker(); picker.hide())
	body.add_child(picker_list)
	picker.confirmed.connect(_accept_picker)

func _open_picker(index: int) -> void:
	if selected<0: return
	picker_slot = index
	picker_row = selected
	picker.title = "选择配料 · 卡位 %d"%index
	picker_search.text = ""
	_fill_picker()
	picker.popup_centered()
	picker_search.grab_focus()

func _fill_picker() -> void:
	picker_list.clear()
	if _picked_row_invalid(): return
	var query := picker_search.text.strip_edges().to_lower()
	for choice in _ingredient_choices(workspace.rows[selected]):
		if not (choice.label+" "+choice.id).to_lower().contains(query): continue
		var index := picker_list.add_item(choice.label)
		picker_list.set_item_metadata(index,choice.id)
	if picker_list.item_count>0: picker_list.select(0)

func _picked_row_invalid() -> bool:
	return selected<0 or picker_row!=selected

func _accept_picker() -> void:
	if _picked_row_invalid() or picker_list.get_selected_items().is_empty(): return
	_set_slot_ingredient(picker_slot,str(picker_list.get_item_metadata(picker_list.get_selected_items()[0])))

func _request_inspect(path: String) -> void:
	if dirty:
		_status("请先保存或重新载入草稿，再单独编辑 Resource。",true)
		return
	inspect_resource.emit(path)

func _render_errors(errors: Array) -> void:
	preview_tabs.hide()
	preview_heading.text = "数据校验 · %d 项"%errors.size()
	view_button.tooltip_text = "当前草稿存在校验问题，请查看预览"
	view_button.modulate = Color("f4a29a")
	_update_layout()
	_clear(preview_box)
	preview_box.add_child(_label("数据校验",19))
	preview_box.add_child(_label("请先修正以下问题；不会覆盖已保存数据。",14,Color("f4a29a")))
	for problem in errors: preview_box.add_child(_label(str(problem),13))

func _refresh_preview() -> void:
	_refresh_list()
	last_analysis = {}
	preview_db = null
	last_errors = []
	view_button.tooltip_text = "切换预览面板"
	view_button.modulate = Color.WHITE
	_update_layout()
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
		preview_heading.text = "烹饪与平衡预览"
		preview_tabs.hide()
		_clear(preview_box)
		preview_box.add_child(_label("请选择一道菜谱进行预览。"))
		return
	preview_db = result.data
	last_analysis = Analysis.analyze(result.data,str(workspace.rows[selected].id).strip_edges())
	_render_analysis(last_analysis,result.data)

func _card(parent: VBoxContainer) -> VBoxContainer:
	var panel := PanelContainer.new()
	parent.add_child(panel)
	var margin := MarginContainer.new()
	for m in ["margin_left","margin_right","margin_top","margin_bottom"]: margin.add_theme_constant_override(m,_dp(8))
	panel.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",_dp(5))
	margin.add_child(content)
	return content

func _render_analysis(result: Dictionary, db: Resource) -> void:
	_clear(preview_box)
	preview_heading.text = "烹饪与平衡预览"
	preview_tabs.visible = result.ok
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
	match preview_tabs.current_tab:
		0: _render_stages(result,db)
		1: _render_probability(result.probability)
		2: _render_guests(result)

func _render_stages(result: Dictionary, db: Resource) -> void:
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
			icon.custom_minimum_size = Vector2(_dp(38),_dp(38))
			tile.add_child(icon)
			icon.setup(item.key,Color(item.color),"food",0,item.get("shape",""))
			var item_name := _label(item.name,12)
			item_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tile.add_child(item_name)
		block.add_child(_label("↓  %s  %.1f 秒 → %s" % [db.equipment[stage.station].name,stage.cook_seconds,stage.name],14,Color("dfc18f")))

func _render_guests(result: Dictionary) -> void:
	_section(preview_box,"食客适配")
	for guest in result.guests:
		var guest_box := _card(preview_box)
		var line := HBoxContainer.new()
		guest_box.add_child(line)
		var icon := Art.new()
		icon.custom_minimum_size = Vector2(_dp(36),_dp(36))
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
			cuisine_filter.select(0)
			_select_row(i)
			overview_dialog.hide()
			return
