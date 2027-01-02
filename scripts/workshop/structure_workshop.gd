extends "res://scripts/workshop/research_workshop.gd"
const V24Model=preload("res://scripts/research/structure_model.gd")
const V24Board=preload("res://scripts/research/structure_board.gd")
const Structure=preload("res://scripts/research/structure_data.gd")
const SAVE_V24="user://food_alchemy_workshop_v24.json"
var selected_slot:int=-1
var chosen_angle:int=0
var inspect_mode:bool=true
var dependency_open:bool=false
var back_projects:Array=[]
var search_modules:String=""
var action_undo:Button
var action_redo:Button
var action_rotate:Button
var action_copy:Button
var selection_note:Label
var live_structure:Label
var module_grid:GridContainer

func lab_catalog():return Lab
func space_catalog():return Structure
func lab_layers()->Array:return ["化学工程","生物工程","食材复原"]
func palette_tokens(p:Dictionary)->Array:
	var tokens:Array=Lab.ELEMENTS.keys() if p.layer=="化学工程" else model.research_projects.keys().filter(func(id):return model.allowed_layer(p.layer,id))
	if p.layer=="食材复原":tokens.append(p.core)
	return tokens
func new_lab_board():return V24Board.new()
func lab_nav_label()->String:return ""
func graph_label()->String:return "依赖网络"
func show_parent_navigation()->bool:return true
func lab_left_hint()->String:return "研发完成后模块永久复用。已有打印蓝图也可练习，不重复获得奖励。"
func palette_heading()->String:return "模块库"
func validate_label()->String:return "验证组织 / 研发"
func palette_tooltip(token:String)->String:return lab_catalog().label(token)+(" · 已解锁" if model.available_token(token) else " · 需完成前置研发或文献")

func new_workshop_model():return V24Model.new()
func workshop_save_path()->String:return SAVE_V24
func workshop_save_version()->int:return 24
func workshop_version_label()->String:return "V0.24"
func workshop_migration_path()->String:return SAVE_V23 if FileAccess.file_exists(SAVE_V23) else super.workshop_migration_path()
func workshop_migration_version()->int:return 23 if FileAccess.file_exists(SAVE_V23) else super.workshop_migration_version()

func choose_project(id:String):
	dependency_open=false
	selected_slot=-1
	chosen_angle=0
	inspect_mode=true
	search_modules=""
	super.choose_project(id)

func jump_project(id:String):
	if id!=research_id:back_projects.append(research_id)
	choose_project(id)

func return_project():
	if not back_projects.is_empty():choose_project(back_projects.pop_back())

func close_lab():
	dependency_open=false
	super.close_lab()

func select_tile(token:String):
	chosen_angle=0
	inspect_mode=false
	super.select_tile(token)
	if is_instance_valid(lab_choice):
		lab_choice.text="操作：擦除" if token=="" else "放置："+lab_catalog().label(token)

func inspect_only():
	inspect_mode=true
	chosen_tile=""
	chosen_angle=0
	if is_instance_valid(hex_board):hex_board.selected_token=""
	if is_instance_valid(lab_choice):lab_choice.text="操作：检查/移动格位（不擦除）"
	if is_instance_valid(root):
		for b in root.find_children("Tile_*","Button",true,false):b.set_pressed_no_signal(false)

func focus_slot(slot:int):
	selected_slot=slot
	refresh_selection()

func refresh_selection():
	var b:Array=model.project_board(research_id)
	var filled:bool=selected_slot>=0 and selected_slot<b.size() and b[selected_slot]!=""
	if is_instance_valid(action_rotate):action_rotate.disabled=not filled
	if is_instance_valid(action_copy):action_copy.disabled=not filled
	if is_instance_valid(selection_note):
		selection_note.text="选中格位："+(str(selected_slot)+" · "+lab_catalog().label(b[selected_slot])+" · 方向 "+str(int(model.orientations(research_id)[selected_slot])+1) if filled else ("空格 "+str(selected_slot) if selected_slot>=0 else "未选择"))

func change_tile(slot:int,token:String,remove:bool=false):
	var b:Array=model.project_board(research_id)
	if slot<0 or slot>=b.size():return
	selected_slot=slot
	# Inspect mode allows selecting and dragging existing tiles without destroying them.
	if not remove and token=="" and inspect_mode:
		refresh_selection()
		return
	var target:String="" if remove or token=="" else token
	var angle:int=chosen_angle if target==chosen_tile else 0
	if model.put_tile(research_id,slot,target,angle):refresh_board()

func move_slot(from:int,to:int):
	if model.move_tile(research_id,from,to):
		selected_slot=to
		refresh_board()

func rotate_selected(delta:int=1):
	if model.rotate_tile(research_id,selected_slot,delta):refresh_board()

func copy_selected():
	var b:Array=model.project_board(research_id)
	if selected_slot<0 or selected_slot>=b.size() or b[selected_slot]=="":return
	select_tile(b[selected_slot])
	chosen_angle=int(model.orientations(research_id)[selected_slot])
	lab_choice.text="复制："+lab_catalog().label(chosen_tile)+" · 方向 "+str(chosen_angle+1)

func undo_board():
	if model.undo_lab(research_id):refresh_board()
func redo_board():
	if model.redo_lab(research_id):refresh_board()
func clear_lab_board():
	if model.clear_board(research_id):refresh_board()

func refresh_board():
	lab_result.clear()
	refresh_live()
	save_state()

func refresh_live():
	var r:Dictionary=model.evaluate_research(research_id)
	var b:Array=model.project_board(research_id)
	if is_instance_valid(hex_board):
		hex_board.inspection=selected_slot
		hex_board.set_diagnostics(r,model.orientations(research_id))
	if is_instance_valid(lab_count):lab_count.text="已放置 %d / %d 格 · 成分 %d%%"%[b.size()-b.count(""),b.size(),r.match]
	if is_instance_valid(live_structure):
		live_structure.text="核心 %s · 连通 %s · 邻接 %s · 空间结构 %d/%d"%["通过" if r.core else "不符","通过" if r.connected else "不全","通过" if r.pairs.is_empty() else "不符",r.structure.passed,r.structure.total]
	if is_instance_valid(action_undo):action_undo.disabled=not model.can_undo(research_id)
	if is_instance_valid(action_redo):action_redo.disabled=not model.can_redo(research_id)
	if is_instance_valid(lab_feedback):
		var lines:Array[String]=[]
		if not lab_result.is_empty():lines.append(str(lab_result.reason))
		elif r.ok:lines.append("当前配置符合全部规则，可以执行研发。")
		else:lines.append("实时诊断：继续调整，绿色为已连通且无已知问题。")
		if not r.documents.is_empty():lines.append("缺少物种/来源特征档案，无法生成食材蓝图。")
		for msg in r.structure.failures:lines.append(msg)
		lab_feedback.text="\n".join(lines)
		lab_feedback.modulate=GREEN if r.ok else Color.WHITE
	refresh_selection()

func validate_lab():
	var first_completion:bool=not model.researched.has(research_id)
	lab_result=model.complete_research(research_id)
	status=lab_result.reason
	render()
	if first_completion and lab_result.ok and is_instance_valid(hex_board):
		hex_board.modulate=Color(1.35,1.28,1.05)
		create_tween().tween_property(hex_board,"modulate",Color.WHITE,0.55)

func show_pattern():
	if model.knowledge.has(space_catalog().engineering_id(model.research_projects[research_id])):
		reveal_pattern=true
		render()

func switch_graph():
	dependency_open=not dependency_open
	render()

func on_module_search(value:String):
	search_modules=value
	if not is_instance_valid(module_grid):return
	for b in module_grid.get_children():
		b.visible=value.strip_edges().is_empty() or b.text.contains(value) or b.token.to_lower().contains(value.to_lower())

func render_network(main:HBoxContainer):
	var root_project:Dictionary=model.research_projects[research_id]
	var present:Dictionary={}
	var queue:Array=[research_id]
	while not queue.is_empty():
		var id:String=queue.pop_front()
		if present.has(id):continue
		present[id]=true
		for token in model.research_projects[id].tiles:
			if model.research_projects.has(token):queue.append(token)
	for layer in lab_layers():
		var col=section(main,245,true)
		make_label(col,layer,20,GOLD)
		if layer=="化学工程":make_label(col,"基础物质 →",13,MUTED)
		elif layer=="生物工程":make_label(col,"可复用组织 →",13,MUTED)
		else:make_label(col,"食材蓝图",13,MUTED)
		var count:int=0
		for id in present:
			var p:Dictionary=model.research_projects[id]
			if p.layer!=layer:continue
			count+=1
			var panel=PanelContainer.new()
			col.add_child(panel)
			var content=box(panel)
			var b=btn(content,p.title+(" · 已研发" if model.researched.has(id) else " · 待研发"),jump_project.bind(id))
			b.name="Graph_"+id.replace(":","_")
			var dep:Array[String]=[]
			for token in p.tiles:
				if model.research_projects.has(token):dep.append(lab_catalog().label(token)+(" ✓" if model.available_token(token) else " ○"))
			if not dep.is_empty():make_label(content,"依赖："+ "、".join(dep),13,MUTED)
			var users:Array[String]=[]
			for target in present:
				if id!=target and model.research_projects[target].tiles.has(id):users.append(model.research_projects[target].title)
			if not users.is_empty():make_label(content,"供给："+ "、".join(users),12,GREEN)
			if p.material!="":make_label(content,"打印蓝图："+("已解锁" if model.unlocked(p.material) else "未解锁"),12,GOLD)
		if count==0:make_label(col,"当前目标不依赖此层。",14,MUTED)
	make_label(root,"目标："+root_project.title+" · 点击任一节点进入对应研发，返回按钮可继续原目标。",13,GOLD)

func render_research_docs(parent:VBoxContainer,p:Dictionary):
	make_label(parent,"文献与线索",19,GOLD)
	for id in space_catalog().display_docs(p):
		var d:Dictionary=model.research_documents[id]
		var mandatory:bool=id in space_catalog().hard_docs(p)
		var box_panel=PanelContainer.new()
		parent.add_child(box_panel)
		var vb=box(box_panel)
		make_label(vb,d.title+(" · 必要" if mandatory else " · 可选"),14,GOLD if mandatory else MUTED)
		if model.knowledge.has(id):
			make_label(vb,d.text,13,INK)
			make_label(vb,"已收录 · "+str(model.knowledge[id]),11,GREEN)
		else:
			btn(vb,"临时领取残页",claim_document.bind(id)).name="Doc_"+id.replace(":","_")
	if model.knowledge.has(p.docs[0]):make_label(parent,p.clue,13,INK)
	var full:bool=model.knowledge.has(space_catalog().engineering_id(p))
	if full and reveal_pattern:
		var lines:Array[String]=[]
		for token in p.tiles:lines.append("%s ×%d"%[lab_catalog().label(token),p.tiles[token]])
		make_label(parent,"核心："+lab_catalog().label(p.core)+"\n模块："+ "、".join(lines),13,GOLD)
		for pair in p.pairs:make_label(parent,"相邻："+lab_catalog().label(pair[0])+" / "+lab_catalog().label(pair[1]),12,MUTED)
		for rule in space_catalog().rules(p.id):make_label(parent,space_catalog().description(rule),12,GOLD)
	elif full:btn(parent,"查看完整工程标注",show_pattern)
	else:make_label(parent,"可直接试验；完整工程资料只提供提示。",12,MUTED)
	var prereqs:Array=[]
	for token in p.tiles:
		if (token.begins_with("m:") or token.begins_with("t:")) and not model.available_token(token):prereqs.append(token)
	if not prereqs.is_empty():
		make_label(parent,"缺少可复用模块",14,GOLD)
		for token in prereqs:btn(parent,"研发 "+lab_catalog().label(token),jump_project.bind(token))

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
	root.add_theme_constant_override("separation",8)
	add_child(root)
	var header=HBoxContainer.new()
	root.add_child(header)
	var title=make_label(header,"食物炼金术 / 食材研发实验室",23,GOLD)
	title.autowrap_mode=TextServer.AUTOWRAP_OFF
	title.clip_text=true
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	make_label(header,"文献 %d/%d · 研发 %d/%d"%[model.knowledge.size(),model.research_documents.size(),model.researched.size(),model.research_projects.size()],14,MUTED).autowrap_mode=TextServer.AUTOWRAP_OFF
	btn(header,"返回工作台",close_lab)
	if show_parent_navigation():btn(header,"返回上级研发",return_project,not back_projects.is_empty())
	btn(header,"返回棋盘" if dependency_open else graph_label(),switch_graph)
	var nav=HBoxContainer.new()
	root.add_child(nav)
	if lab_nav_label()!="":make_label(nav,lab_nav_label(),15,GOLD).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for layer in lab_layers():
		var b=btn(nav,layer,choose_layer.bind(layer),research_layer!=layer)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y=42
	line(root)
	var main=HBoxContainer.new()
	main.size_flags_vertical=Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation",10)
	root.add_child(main)
	if dependency_open:
		render_network(main)
		return
	var left=section(main,220)
	var center=section(main,460,true)
	var right=section(main,365)
	make_label(left,"研发目录",20,GOLD)
	for id in model.research_projects:
		var p:Dictionary=model.research_projects[id]
		if p.layer!=research_layer:continue
		var done:bool=model.researched.has(id)
		var unlocked:bool=p.layer=="食材复原" and model.unlocked(p.material)
		var b=btn(left,p.title+"\n"+("研发完成" if done else ("已有打印蓝图 · 可训练" if unlocked else "未完成")),choose_project.bind(id),id!=research_id)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT
		if done:b.add_theme_color_override("font_color",GREEN)
	var p:Dictionary=model.research_projects[research_id]
	make_label(center,p.title+" · %d格"%lab_catalog().coords(p.radius).size(),22,GOLD)
	if p.material!="":
		var h=HBoxContainer.new()
		center.add_child(h)
		art_rect(h,Art.ingredient(p.material),60,60)
		make_label(h,"打印蓝图："+("已解锁" if model.unlocked(p.material) else "待复原"),15,GREEN if model.unlocked(p.material) else MUTED).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	make_label(center,"拖拽格位移动/交换 · 右键清除 · R旋转 · C复制",13,MUTED)
	hex_board=new_lab_board()
	hex_board.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	center.add_child(hex_board)
	hex_board.configure(p.radius,model.project_board(research_id))
	hex_board.selected_token=chosen_tile
	hex_board.tile_action.connect(change_tile)
	hex_board.focus_changed.connect(focus_slot)
	hex_board.tile_move.connect(move_slot)
	hex_board.rotate_requested.connect(rotate_selected)
	hex_board.copy_requested.connect(copy_selected)
	hex_board.undo_requested.connect(undo_board)
	hex_board.redo_requested.connect(redo_board)
	var actions=HBoxContainer.new()
	center.add_child(actions)
	action_undo=btn(actions,"撤销",undo_board)
	action_redo=btn(actions,"重做",redo_board)
	btn(actions,"清空",clear_lab_board)
	btn(actions,"检查",inspect_only)
	btn(actions,"擦除",select_tile.bind(""))
	var edit_row=HBoxContainer.new()
	center.add_child(edit_row)
	action_rotate=btn(edit_row,"↻ 旋转",rotate_selected.bind(1))
	action_copy=btn(edit_row,"复制",copy_selected)
	selection_note=make_label(edit_row,"未选择",13,MUTED)
	selection_note.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var check=btn(actions,validate_label(),validate_lab)
	check.name="ValidateResearch"
	check.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	lab_count=make_label(center,"",14,MUTED)
	live_structure=make_label(center,"",14,GOLD)
	lab_feedback=make_label(center,"等待验证。",13,INK)
	make_label(center,"绿：已连通且无已知问题 · 黄：结构/邻接待修正 · 红：错误或断开",12,MUTED)
	make_label(left,lab_left_hint(),13,MUTED)
	make_label(right,palette_heading(),19,GOLD)
	var search=LineEdit.new()
	search.placeholder_text="搜索模块"
	search.text=search_modules
	search.text_changed.connect(on_module_search)
	right.add_child(search)
	lab_choice=make_label(right,"当前模块："+(lab_catalog().label(chosen_tile) if chosen_tile!="" else "未选择 / 擦除"),14,MUTED)
	var grid=GridContainer.new()
	module_grid=grid
	grid.columns=3
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",5)
	right.add_child(grid)
	var tokens:Array=palette_tokens(p)
	for token in tokens:
		var b=TileButton.new()
		b.token=token
		b.name="Tile_"+token.replace(":","_")
		b.text=lab_catalog().label(token)
		b.clip_text=true
		b.custom_minimum_size=Vector2(92,40)
		b.tooltip_text=palette_tooltip(token)
		b.disabled=not model.available_token(token)
		b.toggle_mode=true
		b.set_pressed_no_signal(token==chosen_tile)
		b.add_theme_color_override("font_color",lab_catalog().family(token).lightened(0.4))
		grid.add_child(b)
		b.pressed.connect(select_tile.bind(token))
	on_module_search(search_modules)
	line(right)
	render_research_docs(right,p)
	var footer=make_label(root,status,14,GOLD)
	footer.autowrap_mode=TextServer.AUTOWRAP_OFF
	footer.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.tooltip_text=status
	refresh_live()
	if inspect_mode:inspect_only()
