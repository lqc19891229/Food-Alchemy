extends Control
const Manager=preload("res://scripts/tools/recipe_table_manager.gd")
const Position=preload("res://scripts/v27/position_data.gd")
const Board=preload("res://scripts/v27/position_board.gd")
const Rules=preload("res://scripts/v20/refinement_data.gd")
const Art=preload("res://scripts/v21/pixel_assets.gd")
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
var pending_save_rows:Array=[]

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
	var title=label(head,"食物炼金术 / 配方表管理器",25,GOLD)
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	undo_btn=button(head,"撤销",undo_edit)
	redo_btn=button(head,"重做",redo_edit)
	button(head,"重新读取",request_reload)
	button(head,"检查配方",show_audit)
	save_btn=button(head,"保存至游戏",save_table)
	save_btn.name="SaveRecipes"
	save_btn.add_theme_stylebox_override("normal",style(Color("#35645d"),GOLD,10))
	summary=label(root,"",14,MUTED)
	line(root)
	var body=hbox(root)
	body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var left=panel(body)
	left.get_parent().size_flags_stretch_ratio=1.5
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
	tree.set_column_title(0,"产物 / ID")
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
	edit_mode_btn=button(mode,"修改选中配方",func():switch_mode(false))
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
	status=label(root,"",14,MUTED)
	status.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	status.autowrap_mode=TextServer.AUTOWRAP_OFF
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
	if not manager.open():
		status.text=manager.last_error
		refresh_all()
	else:
		refresh_all()
		status.text="编辑不会修改游戏存档。保存后重新运行游戏即使用新配方。"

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
	for row in visible:
		var item:TreeItem=tree.create_item(root_item)
		item.set_metadata(0,row[0])
		item.set_text(0,Rules.label(row[0])+" / "+row[0])
		item.set_tooltip_text(0,Rules.label(row[0])+" / "+row[0])
		item.set_text(1,"Lv.%d"%manager.level(row[1]))
		item.set_text(2,row[1])
		item.set_text(3,row[2])
		item.set_tooltip_text(3,row[2])
		if manager.matches(row[1]).size()>1 or not manager.pattern_valid(row[1]):
			item.set_custom_color(2,RED)
		if row[0]==selected_id:item.select(0)
	count_label.text="%d / %d 条配方"%[visible.size(),manager.rows.size()]
	refreshing_list=false

func select_row():
	if refreshing_list:return
	var selected:TreeItem=tree.get_selected()
	if selected==null:return
	selected_id=str(selected.get_metadata(0))
	if not query_mode:refresh_detail()

func current_pattern()->String:
	if query_mode:return query_pattern
	var row:Array=manager.get_row(selected_id)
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
		var row:Array=manager.get_row(selected_id)
		if row.is_empty() or not manager.update(selected_id,key,row[2]):return
	refresh_all()

func update_usage(value:String):
	if query_mode:return
	var row:Array=manager.get_row(selected_id)
	if not row.is_empty():
		manager.update(selected_id,row[1],value)
		refresh_list()
		refresh_summary()

func swap_selected():
	if query_mode or swap_target.selected<0:return
	var other:String=str(swap_target.get_item_metadata(swap_target.selected))
	if manager.swap_patterns(selected_id,other):refresh_all()

func locate_match():
	var matches:Array=manager.matches(current_pattern())
	if matches.size()!=1:return
	selected_id=matches[0][0]
	query_mode=false
	clear_filters()
	refresh_all()

func refresh_detail():
	var row:Array=manager.get_row(selected_id)
	var key:String=current_pattern()
	edit_mode_btn.disabled=not query_mode
	query_mode_btn.disabled=query_mode
	selected_preview.visible=not query_mode
	selected_preview.texture=Art.ingredient(selected_id)
	selected_title.text="自由组合查询" if query_mode else Rules.label(selected_id)
	selected_info.text="全七格开放；不会修改配方表" if query_mode else selected_id+" · 最低打印机 Lv.%d"%manager.level(key)
	var tokens:Array=[]
	for c in key:tokens.append(Position.CODES.get(c,""))
	board.configure(tokens,7)
	pattern_edit.text=key
	usage_row.visible=not query_mode
	swap_row.visible=not query_mode
	usage.text=row[2] if not row.is_empty() else ""
	swap_target.clear()
	for r in manager.rows:
		if r[0]==selected_id:continue
		swap_target.add_item(Rules.label(r[0])+" · "+r[1])
		swap_target.set_item_metadata(swap_target.item_count-1,r[0])
	if swap_target.item_count>0:swap_target.select(0)
	var matches:Array=manager.matches(key)
	var names:Array[String]=[]
	for r in matches:names.append(Rules.label(r[0]))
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
		if r[1]!=key:related.append(Rules.label(r[0])+" ("+r[1]+")")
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
	undo_btn.disabled=manager.undo_stack.is_empty()
	redo_btn.disabled=manager.redo_stack.is_empty()

func refresh_all():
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
	if not manager.dirty():return
	if not check.warnings.is_empty():
		pending_save_rows=manager.rows.duplicate(true)
		var lines:Array[String]=["以下问题可能使玩家无法完成委托或继续升级。", "配方数据本身有效，可以作为开发中的配方保存。确认后不会自动修改委托等级或升级条件。", ""]
		for warning in check.warnings:lines.append("• "+warning)
		warning_details.text="\n".join(lines)
		warning_dialog.popup_centered()
		return
	write_table(false)

func confirm_warning_save():
	if pending_save_rows.is_empty():return
	var same:bool=pending_save_rows==manager.rows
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
		status.text="已保存配方；重新运行游戏后生效。"+(" 当前仍有进度警告。请在正式发布前修复。" if accept_warnings else "")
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
		lines.append("\n部分替代路线较晚开放（仅供参考）：")
		for note in check.notes:lines.append("• "+note)
	diagnostics.text="\n".join(lines)
	diagnostics.modulate=RED if not check.ok else (GOLD if not check.warnings.is_empty() else GREEN)
	audit_dialog.popup_centered()
