extends Control
const Data=preload("res://scripts/v17/culinary_data.gd")
const Model=preload("res://scripts/v17/culinary_model.gd")
const SAVE_PATH="user://food_alchemy_culinary_v17.json"
const ATLAS="res://assets/archives/dishes.png"
const FONT=preload("res://assets/LabSans.otf")
const BG=Color("#101b22")
const PANEL=Color("#1b2a32")
const INK=Color("#edf0e9")
const MUTED=Color("#adbec1")
const GOLD=Color("#f2c581")
const GREEN=Color("#a7d2a4")
var archives:Array=Data.archives()
var model=Model.new()
var completed:Dictionary={}
var best:Dictionary={}
var attempts:Dictionary={}
var recipes:Dictionary={}
var index:int=0
var selected:Array=[]
var category:String="全部"
var query:String=""
var report:Dictionary={}
var hint_open:bool=false
var viewing_atlas:bool=false
var status:String="观察影像和残存记录，打印材料，勾选样品后执行料理工艺。"
var root:VBoxContainer
var materials_list:VBoxContainer
var dish_atlas:Texture2D
var scroll_views:Array=[]
var scroll_restore:Array=[]

func _ready():
	var t=Theme.new()
	t.default_font=FONT
	t.default_font_size=15
	t.set_color("font_color","Label",INK)
	t.set_color("font_color","Button",INK)
	t.set_color("font_hover_color","Button",GOLD)
	t.set_color("font_pressed_color","Button",GOLD)
	t.set_color("font_disabled_color","Button",Color("#68787e"))
	for style in ["normal","hover","pressed","disabled","focus"]:
		var sb=StyleBoxFlat.new()
		sb.bg_color=Color("#29404b") if style=="normal" else (Color("#354e5a") if style=="hover" or style=="focus" else Color("#1c303a"))
		if style=="pressed":sb.bg_color=Color("#42605a")
		sb.set_corner_radius_all(6)
		sb.content_margin_left=10
		sb.content_margin_right=10
		sb.content_margin_top=7
		sb.content_margin_bottom=7
		if style=="focus":
			sb.set_border_width_all(1)
			sb.border_color=GOLD
		t.set_stylebox(style,"Button",sb)
	theme=t
	if ResourceLoader.exists(ATLAS):dish_atlas=load(ATLAS)
	load_state()
	render()

func load_state():
	if not FileAccess.file_exists(SAVE_PATH):return
	var f=FileAccess.open(SAVE_PATH,FileAccess.READ)
	if f==null:return
	var s=JSON.parse_string(f.get_as_text())
	if not s is Dictionary or int(s.get("version",0))!=17:return
	for a in archives:
		var id:String=a.id
		if s.get("completed",{}) is Dictionary and s.get("completed",{}).get(id)==true:completed[id]=true
		if s.get("best",{}) is Dictionary and s.get("best",{}).has(id):best[id]=clampi(int(s.best[id]),0,100)
		if s.get("attempts",{}) is Dictionary and s.get("attempts",{}).has(id):attempts[id]=maxi(0,int(s.attempts[id]))
		if s.get("recipes",{}) is Dictionary and s.get("recipes",{}).get(id) is Dictionary:
			var saved:Dictionary=s.recipes[id]
			if saved.get("materials") is Dictionary and saved.get("events") is Array:recipes[id]=saved
	index=clampi(int(s.get("index",0)),0,archives.size()-1)

func save_state():
	var f=FileAccess.open(SAVE_PATH,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify({"version":17,"completed":completed,"best":best,"attempts":attempts,"recipes":recipes,"index":index}))

func current()->Dictionary:return archives[index]

func clear_workspace():
	model.reset()
	selected.clear()
	report.clear()
	hint_open=false

func choose_archive(i:int):
	if i!=index:
		clear_workspace()
		index=i
		status="已载入新的食品影像。"
	viewing_atlas=false
	save_state()
	render()

func add_material(id:String):
	if model.print_material(id):
		selected=[model.groups.back().id]
		report.clear()
		hint_open=false
		status="已打印："+Data.CATALOG[id][0]+"。可继续打印或勾选样品加工。"
	else:status="实验台已满，请撤销或清空。"
	render()

func toggle_group(id:int, checked:bool):
	if checked and id not in selected:selected.append(id)
	elif not checked:selected.erase(id)

func perform(op:String):
	var r:Dictionary=model.apply(op,selected)
	status=r.reason
	if r.ok:
		selected=[r.id]
		report.clear()
		hint_open=false
	render()

func undo_action():
	if model.undo():
		selected.clear()
		report.clear()
		hint_open=false
		status="已撤销上一步。"
	render()

func restart():
	clear_workspace()
	status="实验台已清空，档案记录保留。"
	render()

func try_dish():
	if model.groups.is_empty():return
	report=model.evaluate(current())
	var id:String=current().id
	attempts[id]=int(attempts.get(id,0))+1
	best[id]=maxi(int(best.get(id,0)),report.score)
	if report.complete:
		completed[id]=true
		recipes[id]={"materials":model.counts(),"events":model.events.duplicate(true)}
		status="复原成功："+current().name+"！已收录世界美食图鉴。"
	else:status="鉴定完成。根据反馈继续实验，或查看一条研究线索。"
	hint_open=false
	save_state()
	render()

func reveal_hint():
	if report.is_empty():return
	hint_open=true
	render()

func show_atlas():
	viewing_atlas=not viewing_atlas
	render()

func make_label(parent:Node,s:String,size:int=15,color:Color=INK)->Label:
	var l=Label.new()
	l.text=s
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(l)
	return l

func btn(parent:Node,s:String,action:Callable,enabled:bool=true)->Button:
	var b=Button.new()
	b.text=s
	b.disabled=not enabled
	b.pressed.connect(action)
	parent.add_child(b)
	return b

func line(parent:Node):
	var h=HSeparator.new()
	parent.add_child(h)

func box(parent:Node)->VBoxContainer:
	var vb=VBoxContainer.new()
	vb.add_theme_constant_override("separation",8)
	parent.add_child(vb)
	return vb

func section(parent:Node, min_width:int, expand:bool=false)->VBoxContainer:
	var p=PanelContainer.new()
	var sb=StyleBoxFlat.new()
	sb.bg_color=PANEL
	sb.set_corner_radius_all(10)
	sb.content_margin_left=14
	sb.content_margin_right=14
	sb.content_margin_top=12
	sb.content_margin_bottom=12
	p.add_theme_stylebox_override("panel",sb)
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

func picture(parent:Node,i:int,height:int):
	var tex=TextureRect.new()
	tex.custom_minimum_size.y=height
	tex.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	tex.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tex.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if dish_atlas:
		var a=AtlasTexture.new()
		a.atlas=dish_atlas
		var w:float=dish_atlas.get_width()/2.0
		var h:float=dish_atlas.get_height()/5.0
		a.region=Rect2((i%2)*w+2,floori(i/2.0)*h+2,w-4,h-4)
		a.filter_clip=true
		tex.texture=a
	parent.add_child(tex)

func render():
	scroll_restore.clear()
	for sv in scroll_views:
		if is_instance_valid(sv):scroll_restore.append(sv.scroll_vertical)
	scroll_views.clear()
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
	make_label(header,"食物炼金术  /  美食复原档案",23,GOLD).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	make_label(header,"V0.17  ·  %d/%d 已收录"%[completed.size(),archives.size()],15,MUTED)
	btn(header,"料理工作台" if viewing_atlas else "世界美食图鉴",show_atlas)
	btn(header,"旧版 V0.16",func():get_tree().change_scene_to_file("res://scenes/basis_lab.tscn"))
	line(root)
	if viewing_atlas:
		render_atlas()
		return
	var main=HBoxContainer.new()
	main.add_theme_constant_override("separation",10)
	main.size_flags_vertical=Control.SIZE_EXPAND_FILL
	root.add_child(main)
	var left=section(main,300)
	var center=section(main,440,true)
	var right=section(main,300)
	render_archive(left)
	render_workspace(center)
	render_printer(right)
	make_label(root,status,15,GOLD)
	call_deferred("restore_scroll")

func restore_scroll():
	for i in range(mini(scroll_restore.size(),scroll_views.size())):
		if is_instance_valid(scroll_views[i]):scroll_views[i].scroll_vertical=int(scroll_restore[i])

func render_archive(parent:VBoxContainer):
	var chooser=OptionButton.new()
	for i in range(archives.size()):
		var a:Dictionary=archives[i]
		chooser.add_item("F-%03d  %s"%[i+1,a.name if completed.has(a.id) else "未知料理"])
	chooser.select(index)
	chooser.item_selected.connect(choose_archive)
	parent.add_child(chooser)
	picture(parent,index,180)
	make_label(parent,"F-%03d · %s"%[index+1,"已收录" if completed.has(current().id) else "待复原档案"],13,GOLD)
	make_label(parent,current().name if completed.has(current().id) else "未知料理",23)
	if completed.has(current().id):make_label(parent,current().region,15,GREEN)
	make_label(parent,"现存感官记录",16,GOLD)
	make_label(parent,current().clue,15,MUTED)
	if completed.has(current().id):
		line(parent)
		make_label(parent,"饮食文化",16,GOLD)
		make_label(parent,current().memory,15)
		if recipes.has(current().id):
			line(parent)
			make_label(parent,"我的复原菜谱",16,GOLD)
			var saved:Dictionary=recipes[current().id]
			make_label(parent,model.names(saved.materials),13,MUTED)
			for i in range(saved.events.size()):
				var e=saved.events[i]
				if e is Dictionary and e.get("materials") is Dictionary:
					make_label(parent,"%02d %s · %s"%[i+1,e.get("op",""),model.names(e.materials)],12,MUTED)
	line(parent)
	make_label(parent,"实验次数 %d  ·  最高复原度 %d%%"%[int(attempts.get(current().id,0)),int(best.get(current().id,0))],14,MUTED)
	make_label(parent,"影像是重建示意；装饰与摆盘不一定是必要材料。",12,MUTED)

func render_workspace(parent:VBoxContainer):
	var header=HBoxContainer.new()
	parent.add_child(header)
	make_label(header,"料理工作台",21,GOLD).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	btn(header,"撤销",undo_action,not model.undo_stack.is_empty())
	btn(header,"清空",restart,not model.groups.is_empty())
	make_label(parent,"勾选一份或多份样品后加工；组合工艺会把选中样品合并。打印份量和加工次序都会影响鉴定。",13,MUTED)
	if model.groups.is_empty():make_label(parent,"从右侧打印食材开始实验。",16,MUTED)
	for g in model.groups:
		var row=CheckButton.new()
		row.text="%s  ·  %s"%[g.op,model.names(g.materials)]
		row.button_pressed=g.id in selected
		row.toggled.connect(func(c:bool):toggle_group(g.id,c))
		row.clip_text=true
		row.tooltip_text=row.text
		parent.add_child(row)
	line(parent)
	make_label(parent,"加工方式",17,GOLD)
	var ops=GridContainer.new()
	ops.columns=4
	parent.add_child(ops)
	for op in Data.OPS:
		var b=btn(ops,op,perform.bind(op),not model.groups.is_empty())
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	line(parent)
	make_label(parent,"操作记录",17,GOLD)
	if model.events.is_empty():make_label(parent,"尚无加工步骤。",13,MUTED)
	for i in range(model.events.size()):
		var e:Dictionary=model.events[i]
		make_label(parent,"%02d  %s · %s"%[i+1,e.op,model.names(e.materials)],13,MUTED)
	line(parent)
	btn(parent,"试吃 / 鉴定",try_dish,not model.groups.is_empty())
	if not report.is_empty():
		make_label(parent,"复原度 %d%%"%report.score,24,GREEN if report.complete else GOLD)
		make_label(parent,"食材 %d/35  ·  调味 %d/25  ·  工艺 %d/40"%[report.food,report.season,report.process],14,MUTED)
		for s in report.feedback:make_label(parent,s,14)
		if not report.hint.is_empty():
			if hint_open:make_label(parent,report.hint,14,GOLD)
			else:btn(parent,"查看一条线索",reveal_hint)

func render_printer(parent:VBoxContainer):
	make_label(parent,"食品打印终端",21,GOLD)
	make_label(parent,"直接打印一份原料或调味料至实验台。免费、无前置研发。",13,MUTED)
	var filter=OptionButton.new()
	for c in Data.CATEGORIES:filter.add_item(c)
	filter.select(Data.CATEGORIES.find(category))
	filter.item_selected.connect(func(i:int):category=Data.CATEGORIES[i];refresh_materials())
	parent.add_child(filter)
	var search=LineEdit.new()
	search.placeholder_text="搜索食材 / 调味料"
	search.text=query
	search.text_changed.connect(func(s:String):query=s;refresh_materials())
	parent.add_child(search)
	materials_list=box(parent)
	refresh_materials()

func refresh_materials():
	if not is_instance_valid(materials_list):return
	for child in materials_list.get_children():
		materials_list.remove_child(child)
		child.queue_free()
	for id in Data.CATALOG:
		var m:Array=Data.CATALOG[id]
		if category!="全部" and m[1]!=category:continue
		if not query.is_empty() and not m[0].contains(query) and not id.contains(query.to_lower()):continue
		var b=btn(materials_list,"+  "+m[0]+"  ·  "+m[1],add_material.bind(id),model.total()<Model.MAX_PORTIONS)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT

func render_atlas():
	var scroll=ScrollContainer.new()
	scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	var grid=GridContainer.new()
	grid.columns=3
	grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation",12)
	grid.add_theme_constant_override("v_separation",12)
	scroll.add_child(grid)
	for i in range(archives.size()):
		var a:Dictionary=archives[i]
		var card=PanelContainer.new()
		card.custom_minimum_size.x=250
		card.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var sb=StyleBoxFlat.new()
		sb.bg_color=PANEL
		sb.set_corner_radius_all(8)
		sb.content_margin_left=12
		sb.content_margin_right=12
		sb.content_margin_top=10
		sb.content_margin_bottom=10
		card.add_theme_stylebox_override("panel",sb)
		grid.add_child(card)
		var vb=box(card)
		picture(vb,i,165)
		make_label(vb,"F-%03d  %s"%[i+1,a.name if completed.has(a.id) else "未知料理"],17,GOLD)
		make_label(vb,(a.region+" · 已收录" if completed.has(a.id) else "待复原 · 最高 %d%%"%int(best.get(a.id,0))),13,MUTED)
		if completed.has(a.id):make_label(vb,a.memory,13,MUTED)
		btn(vb,"继续实验" if i==index else "研究此档案",choose_archive.bind(i))
