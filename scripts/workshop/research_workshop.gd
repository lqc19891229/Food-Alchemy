extends "res://scripts/workshop/sample_workshop.gd"
const ResearchModel=preload("res://scripts/research/research_model.gd")
const Lab=preload("res://scripts/research/research_data.gd")
const HexBoard=preload("res://scripts/research/research_hex_board.gd")
const TileButton=preload("res://scripts/research/research_tile_button.gd")
var research_open:bool=false
var research_id:String="m:water"
var research_layer:String="化学工程"
var chosen_tile:String=""
var hex_board:Control
var lab_feedback:Label
var lab_choice:Label
var lab_count:Label
var lab_result:Dictionary={}
var reveal_pattern:bool=false

func new_workshop_model():return ResearchModel.new()

func workshop_extra_state()->Dictionary:
	var state:Dictionary=super.workshop_extra_state()
	state["research"]=model.research_state()
	return state

func load_workshop_extra(s:Dictionary):
	super.load_workshop_extra(s)
	if s.get("research") is Dictionary:model.load_research_state(s.research)

func render():
	if research_open:
		render_lab()
		save_state()
		return
	super.render()
	if not notebook_id.is_empty():return
	if sample_page!="" and is_instance_valid(root):
		btn(root.get_child(1),"食材研发",open_lab)
	elif in_workshop and not viewing_atlas and scroll_views.size()>=2:
		var center=scroll_views[1].get_child(0)
		var b=btn(center,"食材研发 / 文献资料",open_lab)
		center.move_child(b,mini(2,center.get_child_count()-1))

func lab_printer_label()->String:return "食材研发 · 化学与生物工程"

func render_printer(parent:VBoxContainer):
	btn(parent,lab_printer_label(),open_lab)
	super.render_printer(parent)

func open_lab():
	research_open=true
	render()

func close_lab():
	research_open=false
	render()

func choose_project(id:String):
	if not model.research_projects.has(id):return
	research_id=id
	research_layer=model.research_projects[id].layer
	chosen_tile=""
	lab_result.clear()
	reveal_pattern=false
	render()

func choose_layer(layer:String):
	for id in model.research_projects:
		if model.research_projects[id].layer==layer:
			choose_project(id)
			return

# Future exploration can deliver either physical samples or documents via separate APIs.
func receive_research_document(id:String,source:String)->bool:
	var ok:bool=model.receive_document(id,source)
	status="已收录文献：" + model.research_documents[id].title if ok else "该文献不存在或已经收录。"
	lab_result.clear()
	render()
	return ok

func claim_document(id:String):
	receive_research_document(id,"临时文献交接 · 非正式探索")

func select_tile(token:String):
	chosen_tile=token
	if is_instance_valid(hex_board):
		hex_board.selected_token=token
	if is_instance_valid(lab_choice):lab_choice.text="当前模块："+(Lab.label(token) if token!="" else "擦除")
	if is_instance_valid(root):
		for b in root.find_children("Tile_*","Button",true,false):
			b.set_pressed_no_signal(b.token==token)

func change_tile(slot:int,token:String,remove:bool=false):
	var current_board:Array=model.project_board(research_id)
	if slot<0 or slot>=current_board.size():return
	var target:String="" if remove or token==current_board[slot] else token
	if not model.put_tile(research_id,slot,target):return
	lab_result.clear()
	if is_instance_valid(hex_board):hex_board.queue_redraw()
	if is_instance_valid(lab_feedback):
		lab_feedback.text="棋盘已修改，等待验证。"
		lab_feedback.modulate=Color.WHITE
	if is_instance_valid(lab_count):lab_count.text="已放置 %d / %d 格"%[current_board.size()-current_board.count(""),current_board.size()]
	save_state()

func clear_lab_board():
	var b:Array=model.project_board(research_id)
	for i in range(b.size()):model.put_tile(research_id,i,"")
	lab_result.clear()
	status="研发棋盘已清空；已解锁的模块、文献、蓝图均保留。"
	render()

func validate_lab():
	lab_result=model.complete_research(research_id)
	status=lab_result.reason
	render()

func show_pattern():
	reveal_pattern=true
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
	root.add_theme_constant_override("separation",8)
	add_child(root)
	var header=HBoxContainer.new()
	root.add_child(header)
	var title=make_label(header,"食物炼金术 / 食材研发实验室",23,GOLD)
	title.autowrap_mode=TextServer.AUTOWRAP_OFF
	title.clip_text=true
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	make_label(header,"文献 %d/%d · 研发 %d/%d"%[model.knowledge.size(),model.research_documents.size(),model.researched.size(),model.research_projects.size()],14,MUTED).autowrap_mode=TextServer.AUTOWRAP_OFF
	btn(header,"返回",close_lab)
	var nav=HBoxContainer.new()
	root.add_child(nav)
	for layer in ["化学工程","生物工程","食材复原"]:
		var b=btn(nav,layer,choose_layer.bind(layer),research_layer!=layer)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y=42
	line(root)
	var main=HBoxContainer.new()
	main.size_flags_vertical=Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation",10)
	root.add_child(main)
	var left=section(main,235)
	var center=section(main,460,true)
	var right=section(main,350)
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
	make_label(center,p.title+" · %d格"%Lab.coords(p.radius).size(),22,GOLD)
	if p.material!="":
		var h=HBoxContainer.new()
		center.add_child(h)
		art_rect(h,Art.ingredient(p.material),60,60)
		make_label(h,"打印蓝图："+("已解锁" if model.unlocked(p.material) else "待复原"),15,GREEN if model.unlocked(p.material) else MUTED).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	make_label(center,"点击或拖拽模块放置 · 右键清除 · 全部模块连接核心",13,MUTED)
	hex_board=HexBoard.new()
	hex_board.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	center.add_child(hex_board)
	hex_board.configure(p.radius,model.project_board(research_id))
	hex_board.selected_token=chosen_tile
	hex_board.tile_action.connect(change_tile)
	var actions=HBoxContainer.new()
	center.add_child(actions)
	btn(actions,"清空",clear_lab_board)
	btn(actions,"擦除",select_tile.bind(""))
	var check=btn(actions,"验证组织 / 研发",validate_lab)
	check.name="ValidateResearch"
	check.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	lab_count=make_label(center,"已放置 %d / %d 格"%[model.project_board(research_id).size()-model.project_board(research_id).count(""),model.project_board(research_id).size()],14,MUTED)
	lab_feedback=make_label(center,"等待验证。",14,GOLD)
	if not lab_result.is_empty():
		var r:Dictionary=lab_result
		lab_feedback.text=r.reason+"\n成分 %d%% · 核心 %s · 连通 %s · 邻接 %s"%[r.match,"匹配" if r.core else "不符","通过" if r.connected else "断开","通过" if r.pairs.is_empty() else "不符"]
		if not r.documents.is_empty():lab_feedback.text+="\n仍缺失 %d 份必要文献。"%r.documents.size()
		if r.ok:lab_feedback.modulate=GREEN
	make_label(left,"研发完成后模块永久复用。已有打印蓝图也可练习，不重复获得奖励。",13,MUTED)
	render_research_docs(right,p)
	line(right)
	make_label(right,"模块库",19,GOLD)
	lab_choice=make_label(right,"当前模块："+(Lab.label(chosen_tile) if chosen_tile!="" else "未选择 / 擦除"),14,MUTED)
	var grid=GridContainer.new()
	grid.columns=3
	grid.add_theme_constant_override("h_separation",5)
	grid.add_theme_constant_override("v_separation",5)
	right.add_child(grid)
	var tokens:Array=Lab.ELEMENTS.keys() if p.layer=="化学工程" else model.research_projects.keys().filter(func(id):return model.allowed_layer(p.layer,id))
	if p.layer=="食材复原":tokens.append(p.core)
	for token in tokens:
		var b=TileButton.new()
		b.token=token
		b.name="Tile_"+token.replace(":","_")
		b.text=Lab.label(token)
		b.clip_text=true
		b.custom_minimum_size=Vector2(92,40)
		b.tooltip_text=Lab.label(token)+(" · 已解锁" if model.available_token(token) else " · 需完成前置研发或文献")
		b.disabled=not model.available_token(token)
		b.toggle_mode=true
		b.set_pressed_no_signal(token==chosen_tile)
		b.add_theme_color_override("font_color",Lab.family(token).lightened(0.4))
		grid.add_child(b)
		b.pressed.connect(select_tile.bind(token))
	var footer=make_label(root,status,14,GOLD)
	footer.autowrap_mode=TextServer.AUTOWRAP_OFF
	footer.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	footer.tooltip_text=status

func render_research_docs(parent:VBoxContainer,p:Dictionary):
	make_label(parent,"文献与残存信息",19,GOLD)
	var all_docs:bool=true
	for id in p.docs:
		var d:Dictionary=model.research_documents[id]
		var box_panel=PanelContainer.new()
		parent.add_child(box_panel)
		var vb=box(box_panel)
		make_label(vb,d.book,13,GOLD)
		make_label(vb,d.title,14,INK)
		if model.knowledge.has(id):
			make_label(vb,d.text,13,MUTED)
			make_label(vb,"已收录 · "+str(model.knowledge[id]),12,GREEN)
		else:
			all_docs=false
			make_label(vb,"记录缺失；需通过文献获取。",13,MUTED)
			btn(vb,"临时领取残页",claim_document.bind(id)).name="Doc_"+id.replace(":","_")
	if all_docs:
		make_label(parent,p.clue,14,INK)
		if reveal_pattern:
			var lines:Array[String]=[]
			for token in p.tiles:lines.append("%s ×%d"%[Lab.label(token),p.tiles[token]])
			make_label(parent,"核心："+Lab.label(p.core)+"\n模块："+ "、".join(lines),13,GOLD)
			for pair in p.pairs:make_label(parent,"相邻："+Lab.label(pair[0])+" / "+Lab.label(pair[1]),12,MUTED)
		else:btn(parent,"查看残页工程标注",show_pattern)
	else:make_label(parent,"收齐相关残页，才能验证该研发。领取仅为框架测试入口。",12,MUTED)
	var prereqs:Array=[]
	for token in p.tiles:
		if (token.begins_with("m:") or token.begins_with("t:")) and not model.available_token(token):prereqs.append(token)
	if not prereqs.is_empty():
		make_label(parent,"缺少可复用模块",14,GOLD)
		for token in prereqs:
			btn(parent,"研发 "+Lab.label(token),choose_project.bind(token))
