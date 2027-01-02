extends Control
const Manager=preload("res://scripts/tools/recipe_table_manager.gd")
const Position=preload("res://scripts/research/position_data.gd")
const Board=preload("res://scripts/research/position_board.gd")
const Rules=preload("res://scripts/cooking/refinement_data.gd")
const Art=preload("res://scripts/ui/pixel_assets.gd")
const FONT=preload("res://assets/LabSans.otf")
const BG=Color("#101b24")
const PANEL=Color("#1a2932")
const BORDER=Color("#465b5d")
const INK=Color("#edf0e9")
const MUTED=Color("#aebfc4")
const GOLD=Color("#f2c581")
const GREEN=Color("#a7d2a4")
const RED=Color("#f19a90")
var manager=Manager.new()
var selected_id:String="water"
var selected_slot:int=0
var refreshing_list:bool=false
var query_mode:bool=false
var query_pattern:String="-------"
var chosen_code:String="W"
var search:LineEdit
var stage_filter:OptionButton
var filter_buttons:Dictionary={}
var filters:Array=[]
var tree:Tree
var count_label:Label
var summary:Label
var selected_title:Label
var selected_preview:TextureRect
var selected_info:Label
var board:Control
var palette:Dictionary={}
var pattern_edit:LineEdit
var usage:LineEdit
var usage_row:HBoxContainer
var swap_row:HBoxContainer
var swap_target:OptionButton
var lookup_btn:Button
var edit_mode_btn:Button
var query_mode_btn:Button
var result:Label
var similar:Label
var save_btn:Button
var undo_btn:Button
var redo_btn:Button
var status:Label
var diagnostics:RichTextLabel
var reload_dialog:ConfirmationDialog
var audit_dialog:AcceptDialog
var warning_dialog:ConfirmationDialog
var warning_details:RichTextLabel
var pending_save_rows:Dictionary={}
var property_dialog:ColorRect
var property_panel:PanelContainer
var property_title:Label
var property_save_btn:Button
var property_draft_btn:Button
var property_id:LineEdit
var property_name:LineEdit
var property_pattern:LineEdit
var property_usage:LineEdit
var property_source_id:String=""
var variants_row:HBoxContainer
var variants_picker:OptionButton
var property_category:OptionButton
var property_display:OptionButton
var property_preview:TextureRect
var property_image_label:Label
var property_error:Label
var property_image:Texture2D
var property_mode:String=""
var image_picker:FileDialog
var remove_dialog:ConfirmationDialog
var remove_kind:String=""
var remove_id:String=""
var remove_slot:int=0
var reference_label:Label
var action_buttons:Dictionary={}
var excel_export_dialog:FileDialog
var excel_import_dialog:FileDialog
var excel_confirm:ConfirmationDialog
var excel_details:RichTextLabel
var excel_error:AcceptDialog
var pending_excel:Dictionary={}

func style(bg:Color,border:Color,margin:int=8)->StyleBoxFlat:
	var s=StyleBoxFlat.new()
	s.bg_color=bg
	s.border_color=border
	s.set_border_width_all(1)
	s.set_content_margin_all(margin)
	return s

func label(parent:Node,value:String,size:int=15,color:Color=INK)->Label:
	var l=Label.new()
	l.text=value
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	parent.add_child(l)
	return l
func button(parent:Node,value:String,action:Callable)->Button:
	var b=Button.new()
	b.text=value
	b.pressed.connect(action)
	parent.add_child(b)
	return b
func hbox(parent:Node)->HBoxContainer:
	var h=HBoxContainer.new()
	h.add_theme_constant_override("separation",8)
	parent.add_child(h)
	return h
func vbox(parent:Node)->VBoxContainer:
	var v=VBoxContainer.new()
	v.add_theme_constant_override("separation",8)
	parent.add_child(v)
	return v
func panel(parent:Node)->VBoxContainer:
	var p=PanelContainer.new()
	p.add_theme_stylebox_override("panel",style(PANEL,BORDER,12))
	p.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	p.size_flags_vertical=Control.SIZE_EXPAND_FILL
	parent.add_child(p)
	return vbox(p)
func line(parent:Node):
	parent.add_child(HSeparator.new())

func _ready():
	var t=Theme.new()
	t.default_font=FONT
	t.default_font_size=15
	for type in ["Label","Button","OptionButton","Tree","LineEdit","CheckButton"]:
		t.set_color("font_color",type,INK)
	t.set_color("font_disabled_color","Button",MUTED.darkened(0.35))
	t.set_color("font_hover_color","Button",GOLD)
	t.set_color("font_pressed_color","Button",GOLD)
	for state in ["normal","hover","pressed","disabled","focus"]:
		var fill:Color=Color("#263b45")
		if state=="hover":fill=Color("#3b515a")
		if state=="pressed":fill=Color("#35645d")
		if state=="disabled":fill=Color("#182830")
		t.set_stylebox(state,"Button",style(fill,GOLD if state=="focus" else BORDER,7))
		t.set_stylebox(state,"OptionButton",style(fill,BORDER,6))
	t.set_stylebox("normal","LineEdit",style(BG,BORDER,7))
	t.set_stylebox("focus","LineEdit",style(BG,GOLD,7))
	t.set_stylebox("panel","Tree",style(BG,BORDER,2))
	t.set_stylebox("selected","Tree",style(Color("#35645d"),GOLD,0))
	t.set_stylebox("selected_focus","Tree",style(Color("#35645d"),GOLD,0))
	t.set_constant("v_separation","Tree",9)
	t.set_constant("h_separation","Tree",6)
	theme=t
	var bg=ColorRect.new()
	bg.color=BG
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.mouse_filter=MOUSE_FILTER_IGNORE
	add_child(bg)
	var margin=MarginContainer.new()
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:margin.add_theme_constant_override("margin_"+side,14)
	add_child(margin)
	var root=vbox(margin)
	var head=hbox(root)
	var title=label(head,"食物炼金术 / 食材管理器",25,GOLD)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	undo_btn=button(head,"撤销",undo_edit)
	redo_btn=button(head,"重做",redo_edit)
	button(head,"重新读取",request_reload)
	button(head,"检查配方",show_audit)
	button(head,"导出 Excel",open_excel_export).name="ExportExcel"
	button(head,"载入 Excel",open_excel_import).name="ImportExcel"
	summary=label(root,"",14,MUTED)
	line(root)
	var body=hbox(root)
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var left=panel(body)
	left.get_parent().size_flags_stretch_ratio=1.5
	var actions=hbox(left)
	button(actions,"新建食材",open_properties.bind("new"))
	action_buttons["edit"]=button(actions,"编辑食材",open_properties.bind("edit"))
	action_buttons["copy"]=button(actions,"复制食材",open_properties.bind("copy"))
	action_buttons["delete"]=button(actions,"删除食材",request_remove.bind("ingredient"))
	var filter_row=hbox(left)
	search=LineEdit.new()
	search.placeholder_text="搜索食材、英文 ID、排列或料理用途"
	search.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	search.text_changed.connect(func(_s):refresh_list())
	filter_row.add_child(search)
	stage_filter=OptionButton.new()
	stage_filter.add_item("全部等级",0)
	for i in range(1,8):stage_filter.add_item("Lv.%d"%i,i)
	stage_filter.item_selected.connect(func(_i):refresh_list())
	filter_row.add_child(stage_filter)
	label(left,"包含基质（可多选，满足全部条件）",13,MUTED)
	var chips=GridContainer.new()
	chips.columns=5
	left.add_child(chips)
	for c in Position.CODES:
		if c=="-":continue
		var check=CheckButton.new()
		check.text=Position.label(Position.CODES[c])
		check.add_theme_color_override("font_color",Position.Modules.family(Position.CODES[c]).lightened(0.3))
		chips.add_child(check)
		filter_buttons[c]=check
		check.toggled.connect(func(pressed:bool):
			if pressed:filters.append(c)
			else:filters.erase(c)
			refresh_list())
	var list_top=hbox(left)
	count_label=label(list_top,"",14,GOLD)
	count_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(list_top,"清除筛选",clear_filters)
	tree=Tree.new()
	tree.name="RecipeList"
	tree.columns=4
	tree.hide_root=true
	tree.column_titles_visible=true
	tree.set_column_title(0,"食材 / ID")
	tree.set_column_title(1,"等级")
	tree.set_column_title(2,"1–7 号位")
	tree.set_column_title(3,"料理用途")
	tree.set_column_custom_minimum_width(0,132)
	tree.set_column_custom_minimum_width(1,54)
	tree.set_column_custom_minimum_width(2,103)
	tree.set_column_expand(1,false)
	tree.set_column_expand(2,false)
	tree.size_flags_vertical=Control.SIZE_EXPAND_FILL
	tree.custom_minimum_size.y=260
	left.add_child(tree)
	tree.item_selected.connect(select_row)
	label(left,"W 水分  P 蛋白质  L 脂质  S 淀粉  G 糖类  F 纤维  M 矿物质  A 有机酸  T 风味  - 空",12,MUTED).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var right=panel(body)
	right.get_parent().custom_minimum_size.x=465
	var mode=hbox(right)
	edit_mode_btn=button(mode,"编辑选中食材",func():switch_mode(false))
	query_mode_btn=button(mode,"自由组合查询",func():switch_mode(true))
	edit_mode_btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	query_mode_btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var scroll=ScrollContainer.new()
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	right.add_child(scroll)
	var detail=vbox(scroll)
	detail.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var item_head=hbox(detail)
	selected_preview=TextureRect.new()
	selected_preview.custom_minimum_size=Vector2(52,52)
	selected_preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	selected_preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	item_head.add_child(selected_preview)
	var item_text=vbox(item_head)
	item_text.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	selected_title=label(item_text,"",22,GOLD)
	selected_info=label(item_text,"",13,MUTED)
	selected_info.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	action_buttons["detail_edit"]=button(item_text,"编辑 ID / 名称 / 图片 / 合成",open_properties.bind("edit"))
	variants_row=hbox(detail)
	label(variants_row,"合成排列")
	variants_picker=OptionButton.new()
	variants_picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	variants_row.add_child(variants_picker)
	variants_picker.item_selected.connect(func(i:int):selected_slot=i;refresh_all())
	action_buttons["add"]=button(variants_row,"添加备选",add_recipe)
	action_buttons["remove"]=button(variants_row,"移除备选",request_remove.bind("recipe"))
	reference_label=label(detail,"",13,MUTED)
	reference_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	board=Board.new()
	board.name="RecipeBoard"
	board.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	detail.add_child(board)
	board.slot_pressed.connect(edit_slot)
	var code_row=hbox(detail)
	label(code_row,"排列")
	pattern_edit=LineEdit.new()
	pattern_edit.name="PatternInput"
	pattern_edit.max_length=7
	pattern_edit.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	pattern_edit.text_submitted.connect(apply_pattern)
	code_row.add_child(pattern_edit)
	button(code_row,"应用排列",func():apply_pattern(pattern_edit.text))
	button(code_row,"清空",func():apply_pattern("-------"))
	var grid=GridContainer.new()
	grid.columns=5
	detail.add_child(grid)
	for c in Position.CODES:
		var name:String="擦除" if c=="-" else Position.label(Position.CODES[c])
		var b=button(grid,name,choose_code.bind(c))
		b.custom_minimum_size=Vector2(78,33)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if c!="-":b.add_theme_color_override("font_color",Position.Modules.family(Position.CODES[c]).lightened(0.3))
		palette[c]=b
	var lookup_row=hbox(detail)
	result=label(lookup_row,"",15,GREEN)
	result.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	result.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	lookup_btn=button(lookup_row,"定位产物",locate_match)
	similar=label(detail,"",13,MUTED)
	similar.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	usage_row=hbox(detail)
	label(usage_row,"料理用途")
	usage=LineEdit.new()
	usage.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	usage.text_changed.connect(update_usage)
	usage_row.add_child(usage)
	swap_row=hbox(detail)
	label(swap_row,"交换排列")
	swap_target=OptionButton.new()
	swap_target.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	swap_row.add_child(swap_target)
	button(swap_row,"交换",swap_selected)
	line(root)
	# Keep the disk save action in a fixed footer outside the scrolling detail.
	var footer=hbox(root)
	status=label(footer,"",14,MUTED)
	status.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	status.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	status.autowrap_mode=TextServer.AUTOWRAP_OFF
	save_btn=button(footer,"保存至游戏",save_table)
	save_btn.name="SaveRecipes"
	save_btn.custom_minimum_size.x=168
	save_btn.add_theme_stylebox_override("normal",style(Color("#35645d"),GOLD,10))
	audit_dialog=AcceptDialog.new()
	audit_dialog.title="配方与成长校验"
	audit_dialog.min_size=Vector2i(680,410)
	add_child(audit_dialog)
	diagnostics=RichTextLabel.new()
	diagnostics.custom_minimum_size=Vector2(650,340)
	diagnostics.fit_content=false
	diagnostics.scroll_active=true
	audit_dialog.add_child(diagnostics)
	warning_dialog=ConfirmationDialog.new()
	warning_dialog.title="配方存在游戏进度警告"
	warning_dialog.min_size=Vector2i(680,410)
	warning_dialog.ok_button_text="仍然保存"
	warning_dialog.cancel_button_text="返回修改"
	add_child(warning_dialog)
	warning_details=RichTextLabel.new()
	warning_details.custom_minimum_size=Vector2(650,340)
	warning_details.scroll_active=true
	warning_details.add_theme_color_override("default_color",GOLD)
	warning_dialog.add_child(warning_details)
	warning_dialog.confirmed.connect(confirm_warning_save)
	warning_dialog.canceled.connect(cancel_warning_save)
	reload_dialog=ConfirmationDialog.new()
	reload_dialog.title="重新读取配方"
	reload_dialog.dialog_text="未保存的修改将丢失，确定重新读取磁盘？"
	reload_dialog.confirmed.connect(reload_table)
	add_child(reload_dialog)
	build_property_dialog()
	build_excel_dialogs()
	if not manager.open():
		status.text=manager.last_error
		refresh_all()
	else:
		refresh_all()
		status.text="编辑食材可直接保存，或先应用草稿，再点击右下角保存至游戏。"

func clear_filters():
	search.text=""
	stage_filter.select(0)
	filters.clear()
	for b in filter_buttons.values():b.set_pressed_no_signal(false)
	refresh_list()

func refresh_list():
	refreshing_list=true
	tree.clear()
	var root_item:TreeItem=tree.create_item()
	var visible:Array=manager.filter_rows(search.text,filters,stage_filter.get_selected_id())
	var listed:Dictionary={}
	for row in visible:
		if listed.has(row[0]):continue
		listed[row[0]]=true
		var item:TreeItem=tree.create_item(root_item)
		var slot:int=manager.slot_for_row(row)
		if row[0]==selected_id and manager.get_row(selected_id,selected_slot) in visible:
			slot=selected_slot
			row=manager.get_row(selected_id,selected_slot)
		item.set_metadata(0,[row[0],slot])
		item.set_text(0,manager.item_label(row[0])+" / "+row[0])
		item.set_tooltip_text(0,manager.item_label(row[0])+" / "+row[0])
		item.set_text(1,"无配方" if row[1]=="" else "Lv.%d"%manager.level(row[1]))
		item.set_text(2,"—" if row[1]=="" else row[1])
		item.set_text(3,row[2])
		item.set_tooltip_text(3,row[2])
		if row[1]!="" and (manager.matches(row[1]).size()>1 or not manager.pattern_valid(row[1])):
			item.set_custom_color(2,RED)
		if row[0]==selected_id:item.select(0)
	count_label.text="%d 种结果 · 共 %d 种食材"%[listed.size(),manager.ingredients.size()]
	refreshing_list=false

func select_row():
	if refreshing_list:return
	var selected:TreeItem=tree.get_selected()
	if selected==null:return
	var metadata:Array=selected.get_metadata(0)
	selected_id=str(metadata[0])
	selected_slot=int(metadata[1])
	if not query_mode:refresh_detail()

func current_pattern()->String:
	if query_mode:return query_pattern
	var row:Array=manager.get_row(selected_id,selected_slot)
	return row[1] if not row.is_empty() else "-------"

func choose_code(code:String):
	chosen_code=code
	refresh_palette()

func refresh_palette():
	for c in palette:
		var b:Button=palette[c]
		if c==chosen_code:b.add_theme_stylebox_override("normal",style(Color("#35645d"),GOLD,6))
		else:b.remove_theme_stylebox_override("normal")

func switch_mode(is_query:bool):
	if is_query and not query_mode:query_pattern=current_pattern()
	query_mode=is_query
	refresh_detail()

func edit_slot(slot:int,erase:bool):
	var key:String=current_pattern()
	var code:String="-" if erase or key[slot]==chosen_code else chosen_code
	apply_pattern(key.substr(0,slot)+code+key.substr(slot+1))

func apply_pattern(value:String):
	var key:String=value.strip_edges().to_upper()
	if not manager.pattern_valid(key) and key!="-------":
		status.text="排列必须是七个字符：W P L S G F M A T 或 -。"
		return
	if query_mode:query_pattern=key
	else:
		var row:Array=manager.get_row(selected_id,selected_slot)
		if row.is_empty():
			if not manager.ingredients.has(selected_id) or not manager.new_recipe(selected_id,key):return
			selected_slot=manager.recipe_indices(selected_id).size()-1
		elif not manager.update(selected_id,key,row[2],selected_slot):return
	refresh_all()

func update_usage(value:String):
	if query_mode:return
	var row:Array=manager.get_row(selected_id,selected_slot)
	if not row.is_empty():
		manager.update(selected_id,row[1],value,selected_slot)
		refresh_list()
		refresh_summary()

func swap_selected():
	if query_mode or swap_target.selected<0:return
	var other:Array=swap_target.get_item_metadata(swap_target.selected)
	if manager.swap_patterns(selected_id,other[0],selected_slot,other[1]):refresh_all()

func locate_match():
	var matches:Array=manager.matches(current_pattern())
	if matches.size()!=1:return
	selected_id=matches[0][0]
	selected_slot=manager.slot_for(selected_id,matches[0][1])
	query_mode=false
	clear_filters()
	refresh_all()

func refresh_detail():
	var row:Array=manager.get_row(selected_id,selected_slot)
	var key:String=current_pattern()
	edit_mode_btn.disabled=not query_mode
	query_mode_btn.disabled=query_mode
	selected_preview.visible=not query_mode
	selected_preview.texture=preview_for(selected_id)
	selected_title.text="自由组合查询" if query_mode else manager.item_label(selected_id)
	selected_info.text="全七格开放；不会修改食材" if query_mode else selected_id+(" · 尚未配置合成" if row.is_empty() else " · 合成 %d/%d · Lv.%d"%[selected_slot+1,manager.recipe_indices(selected_id).size(),manager.level(key)])
	if not query_mode and manager.ingredients.has(selected_id) and manager.source_path==manager.registry_path:
		selected_info.text+="\n"+Manager.Storage.ingredient_path(manager.source_path,selected_id)
	variants_row.visible=not query_mode and manager.ingredients.has(selected_id)
	variants_picker.clear()
	for i in range(manager.recipe_indices(selected_id).size()):
		var r:Array=manager.get_row(selected_id,i)
		variants_picker.add_item(("主排列" if i==0 else "备选 %d"%i)+" · "+r[1])
	if variants_picker.item_count>0:variants_picker.select(selected_slot)
	var refs:Array=manager.references(selected_id)
	reference_label.visible=not query_mode
	reference_label.text="关联料理："+("、".join(refs) if not refs.is_empty() else "无")
	for action in action_buttons:
		action_buttons[action].disabled=query_mode or not manager.ingredients.has(selected_id) or (action=="remove" and (row.is_empty() or selected_slot==0))
	var tokens:Array=[]
	for c in key:tokens.append(Position.CODES.get(c,""))
	board.configure(tokens,7)
	pattern_edit.text=key
	usage_row.visible=not query_mode and not row.is_empty()
	swap_row.visible=not query_mode and not row.is_empty()
	usage.text=row[2] if not row.is_empty() else ""
	swap_target.clear()
	for r in manager.rows:
		var slot:int=manager.slot_for_row(r)
		if r[0]==selected_id and slot==selected_slot:continue
		swap_target.add_item(manager.item_label(r[0])+" · "+r[1])
		swap_target.set_item_metadata(swap_target.item_count-1,[r[0],slot])
	if swap_target.item_count>0:swap_target.select(0)
	var matches:Array=manager.matches(key)
	var names:Array[String]=[]
	for r in matches:names.append(manager.item_label(r[0]))
	if matches.size()>1:
		result.text="排列冲突："+ " / ".join(names)
		result.modulate=RED
	elif matches.size()==1:
		result.text="匹配产物： "+names[0]
		result.modulate=GREEN
	else:
		result.text="尚无匹配产物"
		result.modulate=MUTED
	lookup_btn.disabled=matches.size()!=1 or (not query_mode and matches[0][0]==selected_id)
	var related:Array[String]=[]
	for r in manager.same_materials(key):
		if r[1]!=key:related.append(manager.item_label(r[0])+" ("+r[1]+")")
	similar.text="同配比、不同位置："+ " / ".join(related) if not related.is_empty() else "没有其他相同配比的位置配方。"
	refresh_palette()

func refresh_summary():
	var check:Dictionary=manager.validate()
	var stages:Array[String]=[]
	for i in range(7):stages.append("Lv.%d: %d"%[i+1,check.counts[i]])
	var has_warnings:bool=not check.warnings.is_empty()
	var state:String="%d 个阻止保存的问题"%check.errors.size() if not check.ok else ("%d 个进度警告（可确认后保存）"%check.warnings.size() if has_warnings else "校验通过")
	summary.text="  ·  ".join(stages)+"    |    "+("未保存" if manager.dirty() else "已保存")+"    |    "+state
	summary.modulate=RED if not check.ok else (GOLD if has_warnings else GREEN)
	save_btn.disabled=not manager.dirty() or not check.ok
	save_btn.text="确认后保存" if has_warnings and check.ok else "保存至游戏"
	save_btn.tooltip_text=("请先修正配方错误，再保存。" if not check.ok else ("保存所有未保存的食材与配方草稿。" if manager.dirty() else "没有未保存的修改。"))
	undo_btn.disabled=manager.undo_stack.is_empty()
	redo_btn.disabled=manager.redo_stack.is_empty()

func refresh_all():
	if not manager.ingredients.has(selected_id):
		selected_id=str(manager.ingredients.keys()[0]) if not manager.ingredients.is_empty() else ""
		selected_slot=0
	selected_slot=clampi(selected_slot,0,maxi(0,manager.recipe_indices(selected_id).size()-1))
	refresh_list()
	refresh_detail()
	refresh_summary()

func undo_edit():
	if manager.undo():refresh_all()
func redo_edit():
	if manager.redo():refresh_all()
func request_reload():
	if manager.dirty():reload_dialog.popup_centered()
	else:reload_table()
func reload_table():
	if manager.open():
		refresh_all()
		status.text="已重新读取游戏配方资源。"
	else:status.text=manager.last_error
func save_table():
	var check:Dictionary=manager.validate()
	if not check.ok:
		status.text=check.errors[0]
		refresh_all()
		return
	if not manager.dirty():
		status.text="没有未保存的修改；当前数据已与磁盘一致。"
		return
	if not check.warnings.is_empty():
		pending_save_rows=manager.items_snapshot()
		var lines:Array[String]=["以下问题可能使玩家无法完成委托或继续升级。", "配方数据本身有效，可以作为开发中的配方保存。确认后不会自动修改委托等级或升级条件。", ""]
		for warning in check.warnings:lines.append("• "+warning)
		warning_details.text="\n".join(lines)
		warning_dialog.popup_centered()
		return
	write_table(false)

func confirm_warning_save():
	if pending_save_rows.is_empty():return
	var same:bool=pending_save_rows==manager.items_snapshot()
	pending_save_rows.clear()
	if not same:
		save_table()
		return
	write_table(true)

func cancel_warning_save():
	pending_save_rows.clear()
	status.text="已取消保存，保留当前草稿。"

func write_table(accept_warnings:bool):
	if manager.save(accept_warnings):
		status.text="食材与配方已保存；重新运行游戏后生效。"+(" 当前仍有进度警告。请在正式发布前修复。" if accept_warnings else "")
	else:status.text=manager.last_error
	refresh_all()

func show_audit():
	var check:Dictionary=manager.validate()
	var lines:Array[String]=["存在阻止保存的数据错误：" if not check.ok else ("配方数据有效，但有进度警告，可以确认后保存。" if not check.warnings.is_empty() else "校验通过，可以安全保存。")]
	for error in check.errors:lines.append("• "+error)
	if not check.warnings.is_empty():
		lines.append("\n游戏进度警告（确认后允许保存）：")
		for warning in check.warnings:lines.append("• "+warning)
	if not check.notes.is_empty():
		lines.append("\n美术规格、后续阶段与替代路线（仅供参考）：")
		for note in check.notes:lines.append("• "+note)
	diagnostics.text="\n".join(lines)
	diagnostics.modulate=RED if not check.ok else (GOLD if not check.warnings.is_empty() else GREEN)
	audit_dialog.popup_centered()

func preview_for(id:String)->Texture2D:
	var data:Dictionary=manager.ingredients.get(id,{})
	return data.get("image")

func build_property_dialog():
	# Use an in-scene overlay rather than a native dialog: the editor's embedded
	# game window can otherwise clip the native dialog's bottom action buttons.
	property_dialog=ColorRect.new()
	property_dialog.name="IngredientEditorOverlay"
	property_dialog.color=Color(0,0,0,0.62)
	property_dialog.mouse_filter=Control.MOUSE_FILTER_STOP
	property_dialog.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(property_dialog)
	property_dialog.hide()
	property_panel=PanelContainer.new()
	property_panel.add_theme_stylebox_override("panel",style(PANEL,BORDER,16))
	property_dialog.add_child(property_panel)
	var content=vbox(property_panel)
	var heading=hbox(content)
	property_title=label(heading,"食材属性",22,GOLD)
	property_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(heading,"关闭",property_dialog.hide)
	var actions=hbox(content)
	property_save_btn=button(actions,"保存修改",apply_properties.bind(true))
	property_save_btn.name="SaveIngredient"
	property_save_btn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	property_save_btn.add_theme_stylebox_override("normal",style(Color("#35645d"),GOLD,10))
	property_draft_btn=button(actions,"仅应用草稿",apply_properties)
	button(actions,"取消",property_dialog.hide)
	var save_hint=label(content,"保存修改：写入游戏资源中的所有草稿。仅应用草稿：稍后统一保存。",13,MUTED)
	save_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	property_error=label(content,"",14,RED)
	property_error.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	line(content)
	var form_scroll=ScrollContainer.new()
	form_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	form_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	content.add_child(form_scroll)
	var form=vbox(form_scroll)
	form.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	property_dialog.resized.connect(layout_property_dialog)
	label(form,"食材 ID（可修改，自动保留旧 ID 引用）")
	property_id=LineEdit.new()
	property_id.placeholder_text="example_food"
	form.add_child(property_id)
	label(form,"食材名称")
	property_name=LineEdit.new()
	form.add_child(property_name)
	label(form,"七格合成排列（W P L S G F M A T -）")
	property_pattern=LineEdit.new()
	property_pattern.max_length=7
	property_pattern.placeholder_text="W------"
	form.add_child(property_pattern)
	label(form,"料理用途")
	property_usage=LineEdit.new()
	form.add_child(property_usage)
	var categories=hbox(form)
	label(categories,"基础分类")
	property_category=OptionButton.new()
	for c in Manager.Catalog.CATEGORIES.slice(1):property_category.add_item(c)
	categories.add_child(property_category)
	label(categories,"打印列表分类")
	property_display=OptionButton.new()
	for c in Rules.CATEGORIES.slice(1):property_display.add_item(c)
	categories.add_child(property_display)
	var image_row=hbox(form)
	property_preview=TextureRect.new()
	property_preview.custom_minimum_size=Vector2(100,100)
	property_preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	property_preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	image_row.add_child(property_preview)
	var image_actions=vbox(image_row)
	image_actions.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	property_image_label=label(image_actions,"",13,MUTED)
	property_image_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	button(image_actions,"选择项目图片资源",func():image_picker.popup_centered_ratio(0.8))
	button(image_actions,"移除图片",func():property_image=null;refresh_property_image())
	image_picker=FileDialog.new()
	image_picker.title="选择 Texture2D 图片资源"
	image_picker.access=FileDialog.ACCESS_RESOURCES
	image_picker.file_mode=FileDialog.FILE_MODE_OPEN_FILE
	image_picker.filters=PackedStringArray(["*.png, *.jpg, *.jpeg, *.webp, *.svg, *.bmp, *.tga; 图片","*.tres, *.res; Godot 资源"])
	image_picker.current_dir=Art.INGREDIENT_DIRECTORY.trim_suffix("/")
	image_picker.file_selected.connect(select_image_resource)
	property_dialog.add_child(image_picker)
	remove_dialog=ConfirmationDialog.new()
	remove_dialog.title="确认删除"
	remove_dialog.ok_button_text="删除"
	remove_dialog.cancel_button_text="取消"
	remove_dialog.confirmed.connect(confirm_remove)
	add_child(remove_dialog)

func open_properties(mode:String):
	property_mode=mode
	property_source_id=selected_id
	var item:Dictionary=manager.ingredients.get(selected_id,{})
	property_title.text={"new":"新建食材","edit":"编辑食材属性","copy":"复制为新食材"}[mode]
	property_id.editable=true
	property_id.text=selected_id if mode=="edit" else (selected_id+"_copy" if mode=="copy" else "")
	property_name.editable=true
	property_name.text=str(item.get("name",""))+(" 副本" if mode=="copy" else "") if mode!="new" else ""
	var row:Array=manager.get_row(selected_id,selected_slot) if mode!="new" else []
	property_pattern.text=row[1] if not row.is_empty() else "-------"
	property_usage.text=row[2] if not row.is_empty() else ""
	property_category.select(maxi(0,Manager.Catalog.CATEGORIES.slice(1).find(item.get("category","谷物"))))
	property_display.select(maxi(0,Rules.CATEGORIES.slice(1).find(item.get("display_category","谷物"))))
	property_image=item.get("image") if mode!="new" else null
	if mode=="copy" and property_image==null:property_image=preview_for(selected_id)
	property_error.text="复制后请修改排列，重复排列不能保存。" if mode=="copy" and not row.is_empty() else ""
	refresh_property_image()
	property_dialog.show()
	layout_property_dialog()
	property_name.grab_focus()

func layout_property_dialog():
	var available:Vector2=property_dialog.size
	# Fixed top action bar; only the form scrolls when height is limited.
	property_panel.size=Vector2(minf(660.0,maxf(0.0,available.x-32.0)),minf(680.0,maxf(0.0,available.y-32.0)))
	property_panel.position=(available-property_panel.size)*0.5

func _unhandled_key_input(event:InputEvent):
	if property_dialog!=null and property_dialog.visible and not image_picker.visible and event is InputEventKey and event.pressed and event.keycode==KEY_ESCAPE:
		property_dialog.hide()
		get_viewport().set_input_as_handled()

func refresh_property_image():
	property_preview.texture=property_image
	var spec:String=manager.image_spec_note(property_image)
	if property_image==null:
		property_image_label.text="未绑定图片 · "+spec
	else:
		var path:String=property_image.resource_path if not property_image.resource_path.is_empty() else "内嵌纹理"
		property_image_label.text="图片："+path+"\n尺寸：%d×%d · %s"%[property_image.get_width(),property_image.get_height(),"符合文件规格" if spec.is_empty() else spec]

func select_image_resource(path:String):
	if not path.begins_with("res://"):
		property_error.text="请选择项目内的图片。"
		return
	var texture=ResourceLoader.load(path)
	if not texture is Texture2D or texture is AtlasTexture:
		property_error.text="请选择独立 Texture2D 图片，而不是图集裁剪资源。"
		return
	property_image=texture
	property_error.text=""
	refresh_property_image()

func apply_properties(save_now:bool=false):
	var id:String=property_id.text.strip_edges()
	var n:String=property_name.text.strip_edges()
	var category:String=property_category.get_item_text(property_category.selected)
	var display:String=property_display.get_item_text(property_display.selected)
	var key:String=property_pattern.text.strip_edges().to_upper()
	if not manager.pattern_valid(key) and key!="-------":
		property_error.text="合成排列必须填写七个有效字符。"
		return
	var slot:int=selected_slot if property_mode=="edit" else 0
	var ok:bool=manager.apply_ingredient(property_source_id,id,n,category,display,property_image,key,property_usage.text,slot,property_mode!="edit")
	if not ok:
		property_error.text="请输入非空名称与唯一英文 ID（小写字母开头、仅字母数字及下划线）；当前已存在的 ID 或其他食材的迁移 ID 不能复用。"
		return
	selected_id=id
	selected_slot=slot
	query_mode=false
	property_dialog.hide()
	clear_filters()
	refresh_all()
	if save_now:
		# Keep the draft when validation fails or a progression warning is cancelled.
		if not manager.validate().ok:
			status.text="已应用草稿，但配方存在数据错误，尚未保存。"
			show_audit()
		else:
			save_table()
	elif manager.dirty():
		status.text="已应用食材修改（未保存），点击右下角保存至游戏。"

func add_recipe():
	if manager.new_recipe(selected_id):
		selected_slot=manager.recipe_indices(selected_id).size()-1
		query_mode=false
		clear_filters()
		refresh_all()

func request_remove(kind:String):
	if not manager.ingredients.has(selected_id) or (kind=="recipe" and selected_slot==0):return
	remove_kind=kind
	remove_id=selected_id
	remove_slot=selected_slot
	var refs:Array=manager.references(selected_id)
	remove_dialog.dialog_text=("删除食材及其所有配方："+manager.item_label(selected_id) if kind=="ingredient" else "删除当前备选排列，保留食材与主排列。")+"\n"+("关联料理："+ "、".join(refs)+"\n删除后相关料理可能无法完成。" if not refs.is_empty() else "未发现现有料理引用。")+"\n此操作可撤销。"
	remove_dialog.popup_centered()

func confirm_remove():
	if remove_kind=="ingredient":manager.delete_ingredient(remove_id)
	else:manager.delete_recipe(remove_id,remove_slot)
	refresh_all()

func build_excel_dialogs():
	excel_export_dialog=FileDialog.new()
	excel_export_dialog.title="导出全部食材及合成配方"
	excel_export_dialog.access=FileDialog.ACCESS_FILESYSTEM
	excel_export_dialog.file_mode=FileDialog.FILE_MODE_SAVE_FILE
	excel_export_dialog.filters=PackedStringArray(["*.xlsx; Excel 工作簿"])
	excel_export_dialog.current_dir=OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	excel_export_dialog.current_file="FoodAlchemy_食材.xlsx"
	excel_export_dialog.file_selected.connect(export_excel_file)
	add_child(excel_export_dialog)
	excel_import_dialog=FileDialog.new()
	excel_import_dialog.title="载入食材 Excel（预览后应用草稿）"
	excel_import_dialog.access=FileDialog.ACCESS_FILESYSTEM
	excel_import_dialog.file_mode=FileDialog.FILE_MODE_OPEN_FILE
	excel_import_dialog.filters=PackedStringArray(["*.xlsx; Excel 工作簿"])
	excel_import_dialog.current_dir=OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	excel_import_dialog.file_selected.connect(preview_excel_file)
	add_child(excel_import_dialog)
	excel_confirm=ConfirmationDialog.new()
	excel_confirm.title="确认 Excel 载入"
	excel_confirm.min_size=Vector2i(680,360)
	excel_confirm.ok_button_text="应用到草稿"
	excel_confirm.cancel_button_text="取消"
	excel_details=RichTextLabel.new()
	excel_details.custom_minimum_size=Vector2(650,280)
	excel_confirm.add_child(excel_details)
	excel_confirm.confirmed.connect(apply_excel_preview)
	excel_confirm.canceled.connect(func():pending_excel.clear())
	add_child(excel_confirm)
	excel_error=AcceptDialog.new()
	excel_error.title="Excel 操作失败"
	excel_error.min_size=Vector2i(520,160)
	add_child(excel_error)

func open_excel_export():
	excel_export_dialog.popup_centered_ratio(0.8)
func open_excel_import():
	pending_excel.clear()
	excel_import_dialog.popup_centered_ratio(0.8)

func export_excel_file(path:String):
	if manager.export_excel(path):
		status.text="已导出全部 %d 种食材、%d 条配方（包含未保存草稿）。"%[manager.ingredients.size(),manager.rows.size()]
	else:show_excel_error(manager.last_error)
func show_excel_error(message:String):
	status.text=message.get_slice("\n",0)
	excel_error.dialog_text=message
	excel_error.popup_centered_ratio(0.65)
func preview_excel_file(path:String):
	pending_excel=manager.preview_excel(path)
	if not pending_excel.ok:
		show_excel_error(pending_excel.error)
		pending_excel.clear()
		return
	var p:Dictionary=pending_excel
	var lines:Array[String]=["载入后：%d 种食材、%d 条配方。"%[p.ingredient_count,p.recipe_count],"新增 %d · 改名 %d · 属性修改 %d · 删除 %d"%[p.added.size(),p.renamed.size(),p.changed.size(),p.deleted.size()]]
	for spec in [["新增","added"],["改名","renamed"],["删除","deleted"]]:
		if not p[spec[1]].is_empty():lines.append(spec[0]+"："+ "、".join(p[spec[1]]))
	if manager.dirty():lines.append("当前有未保存修改；应用会以此工作簿整体替换草稿，可以撤销。")
	if not p.warnings.is_empty():lines.append("游戏进度警告：\n"+"\n".join(p.warnings))
	lines.append("此操作只更新管理器草稿，不写入磁盘。确认后请检查配方，再点击右下角保存至游戏。")
	excel_details.text="\n\n".join(lines)
	excel_confirm.popup_centered()
func apply_excel_preview():
	if pending_excel.is_empty():return
	if manager.apply_excel(pending_excel):
		query_mode=false
		selected_slot=0
		clear_filters()
		refresh_all()
		status.text="Excel 已载入草稿，可撤销；确认后点击保存至游戏。"
	else:show_excel_error(manager.last_error)
	pending_excel.clear()
