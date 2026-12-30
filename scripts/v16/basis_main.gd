extends "res://scripts/v04/reaction_main.gd"
const Analysis=preload("res://scripts/v16/basis_analysis.gd")
const FormationView=preload("res://scripts/v14/formation_view.gd")
const SAVE_V16="user://food_alchemy_basis_v16.json"
const IMPORTS=[["user://food_alchemy_archive_v15.json",15],["user://food_alchemy_matrix_v13.json",13],["user://food_alchemy_reaction_v04.json",4]]
var analyzer=Analysis.new()
var evidence:Dictionary={}
var archive_open=true
var analysis_tab="composition"
var prep_mode=false
var batch_mode=false
var season_choice="mala"
var stock_query=""
var direct_preview:Label
var direct_apply:Button
var live_report:Dictionary={}
var culinary_tab_buttons={}
var analysis_buttons={}
var synthesis_buttons={}

func version_label()->String:return "V0.16 结构基质"
func save_path()->String:return SAVE_V16
func max_slots()->int:return 4
func _ready():
	super._ready()
	save_state()

func current_evidence()->Dictionary:return analyzer.sanitize(evidence.get(current().id,{}))
func analyzed(key:String)->bool:return current_evidence().has(key)
func analysis_ready()->bool:return current_evidence().size()==Analysis.ORDER.size() or completed.has(current().id)
func stage()->String:
	if completed.has(current().id):return "complete"
	if not analysis_ready():return "analysis"
	return "restore"

func save_state():
	var f=FileAccess.open(SAVE_V16,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify({"version":16,"inv":inv,"known":data.known.keys(),"completed":completed,"best":best,"hints":hints,"experiments":experiments,"archive":archive_index,"archive_evidence":evidence}))

func load_state():
	var source=SAVE_V16;var version=16
	if not FileAccess.file_exists(source):
		for pair in IMPORTS:
			if FileAccess.file_exists(pair[0]):source=pair[0];version=pair[1];break
	if not FileAccess.file_exists(source):return
	var f=FileAccess.open(source,FileAccess.READ)
	if not f:return
	var s=JSON.parse_string(f.get_as_text())
	if not s is Dictionary or s.get("version",0)!=version:return
	for key in ["completed","best","hints","experiments"]:
		if s.get(key) is Dictionary:set(key,s[key])
	for id in s.get("known",[]):
		if id is String and research.restore_id(id):data.known[id]=true
	for id in s.get("inv",{}):
		if id is String and research.restore_id(id) and int(s.inv[id])>0:inv[id]=int(s.inv[id])
	var raw=s.get("archive_evidence",{})
	for a in research.archives:
		if completed.has(a.id):evidence[a.id]=analyzer.full()
		elif raw is Dictionary and raw.has(a.id):evidence[a.id]=analyzer.sanitize(raw[a.id])
	archive_index=clampi(int(s.get("archive",0)),0,research.archives.size()-1)
	if not unlocked(archive_index):archive_index=0
	# Molecular-only items are preserved in the old save; assign starter basis supplies on import.
	if version!=16:refill(false)

func needs_initial_refill()->bool:return inv.is_empty()
func refill(refresh:bool=true):
	super.refill(false)
	for i in range(Data.BASE_NAMES.size()):
		var id="b%02d"%(i+1)
		inv[id]=maxi(int(inv.get(id,0)),6)
	message="已补充结构基质、原始结构材料与风味材料。"
	if refresh:save_state();render()

func reset_samples():
	prep_mode=false;batch_mode=false
	super.reset_samples()
func reset_progress():
	evidence.clear();archive_open=true;analysis_tab="composition"
	super.reset_progress()

func choose_archive(i:int):
	if i<0 or i>=research.archives.size() or not unlocked(i):return
	archive_open=true;analysis_tab="composition"
	super.choose_archive(i)

func run_analysis(key:String)->bool:
	if key not in Analysis.ORDER or not unlocked(archive_index) or analyzed(key):return false
	var e=current_evidence();e[key]=true;evidence[current().id]=e
	archive_open=true;analysis_tab=key;message="已解析："+Analysis.LABELS[key]
	save_state();render();return true
func analyze_remaining()->bool:
	if not unlocked(archive_index) or analysis_ready():return false
	evidence[current().id]=analyzer.full();analysis_tab="composition";archive_open=true
	message="档案分析完成 · 可直接组合结构基质。";save_state();render();return true
func open_archive():
	archive_open=true;render()
func guide_action():
	if not analysis_ready():open_archive()
	elif completed.has(current().id) and archive_index+1<research.archives.size() and unlocked(archive_index+1):choose_archive(archive_index+1)
	else:select_mode("lab")
func navigate(dest:String):
	match dest:
		"archive":open_archive()
		"lab":select_mode("lab")
		"culinary":open_culinary("reaction")
		_:open_culinary(dest)
func select_mode(m:String):
	if not analysis_ready():open_archive();return
	if m!="lab":open_culinary(m);return
	archive_open=false;mode="lab";batch_mode=false;prep_mode=false;lab_slots.clear();render()
func open_culinary(page:String):
	if not analysis_ready():open_archive();return
	if page not in ["reaction","season","assembly"]:return
	archive_open=false;mode=page;batch_mode=false;lab_slots.clear();render()
func set_prep(on:bool):
	prep_mode=on;lab_slots.clear();render()
func toggle_batch():
	batch_mode=not batch_mode;lab_slots.clear();render()

func selected_food()->String:return str(assigned[active_role]) if active_role>=0 and active_role<assigned.size() else ""
func assign_food(id:String):
	if not data.items.has(id) or available(id)<=0 or active_role>=assigned.size():return
	var kind=data.items[id].kind
	if kind!="food" and not (kind=="base" and mode=="reaction"):return
	assigned[active_role]=id;report={};reaction=""
	message="已放入"+current().roles[active_role].name+"："+data.items[id].name
	if mode=="assembly":active_role=mini(active_role+1,assigned.size()-1)
	render()
func select_item(id:String):
	if not analysis_ready() or not data.items.has(id) or available(id)<=0:return
	var kind=data.items[id].kind
	if not batch_mode and mode!="lab":
		if kind=="food" or (kind=="base" and mode=="reaction"):assign_food(id)
		elif mode=="season" and kind in ["flavor","compound"]:season_choice=id;render()
		return
	if mode=="lab" and ((prep_mode and kind!="structure") or (not prep_mode and kind!="base")):return
	if lab_slots.size()>=max_slots():message="合成最多放入四份材料。";render();return
	lab_slots.append(id);render()

func get_output()->String:
	if not analysis_ready():return ""
	return super.get_output()
func do_synthesis():
	if not analysis_ready() or not can_fill(lab_slots):return
	super.do_synthesis()
func execute_plan(op:String,e:int,c:int,h:int):
	if not analysis_ready():return
	super.execute_plan(op,e,c,h)
func plan_for(ids:Array,op:String,e:int,c:int,h:int)->Dictionary:return research.reactor.plan(ids,op,e,c,h)
func direct_process_plan()->Dictionary:
	var id=selected_food()
	if id=="":return {"ok":false,"reason":"先在料理槽放入食材。"}
	if int(inv.get(id,0))<assigned.count(id):return {"ok":false,"reason":"库存不足。"}
	return plan_for([id],reaction_op,energy,cycle,humidity)
func process_selected()->bool:
	if not analysis_ready() or batch_mode:return false
	var p=direct_process_plan()
	if not p.ok:return false
	var id=selected_food();add_item(id,-1)
	for item in p.outputs:add_item(item,int(p.outputs[item]));remember(item)
	assigned[active_role]=p.primary if data.items[p.primary].kind=="food" else ""
	report={};reaction="";message="加工完成："+data.items[p.primary].name
	save_state();render();return true

func reserve_modifier(id:String,p:Dictionary,depth:int=0)->bool:
	if depth>=8 or not data.items.has(id):return false
	if int(p.stock.get(id,0))>0:p.stock[id]-=1;return true
	var item=data.items[id]
	if item.kind!="compound" or item.inputs.is_empty() or data.predict(item.inputs)!=id:return false
	for x in item.inputs:
		if not reserve_modifier(x,p,depth+1):return false
	p.discovered[id]=true;return true
func seasoning_plan(id:String)->Dictionary:
	var food=selected_food()
	if food=="" or data.items[food].kind!="food":return {"ok":false,"reason":"先选择需要调味的食材。"}
	if int(inv.get(food,0))<assigned.count(food):return {"ok":false,"reason":"食材库存不足。"}
	if not data.items.has(id) or data.items[id].kind not in ["flavor","compound"]:return {"ok":false,"reason":"选择风味材料。"}
	var out=data.predict([food,id])
	if out=="":return {"ok":false,"reason":"食材已达调味容量，或材料不兼容。"}
	var stock={}
	for key in inv:stock[key]=maxi(0,available(key))
	var p={"ok":false,"stock":stock.duplicate(),"original":stock,"discovered":{},"output":out,"used":{}}
	if not reserve_modifier(id,p):p.reason="风味材料不足，请补充实验原料。";return p
	for key in stock:
		var used=int(stock[key])-int(p.stock[key])
		if used>0:p.used[key]=used
	p.ok=true;return p
func apply_seasoning(id:String)->bool:
	if not analysis_ready() or batch_mode:return false
	var p=seasoning_plan(id)
	if not p.ok:message=p.reason;render();return false
	for k in p.used:add_item(k,-int(p.used[k]))
	for k in p.discovered:remember(k)
	add_item(selected_food(),-1);add_item(p.output);remember(p.output)
	assigned[active_role]=p.output;report={};reaction="";message="调味完成："+data.items[p.output].name
	save_state();render();return true
func tray_stock_valid()->bool:
	for id in assigned:
		if id!="" and int(inv.get(id,0))<assigned.count(id):return false
	return true
func can_taste()->bool:return analysis_ready() and tray_stock_valid() and super.can_taste()
func report_sample():
	if analysis_ready():super.report_sample()
func taste_sample():
	if not can_taste():return
	super.taste_sample()
	if first_taste and current().id=="mapo":message="复原成功：麻婆豆腐 · 已收入饮食档案。";render()

func fill_recipe(id:String):
	if not analysis_ready() or not data.items.has(id) or not can_fill(data.items[id].inputs):return
	var item=data.items[id]
	archive_open=false;batch_mode=false;prep_mode=false
	if research.reactor.output_rules.has(id):
		mode="reaction";batch_mode=true;reaction_op=research.reactor.output_rules[id].op
		var p=research.reactor.parameters_for(id);energy=p[0];cycle=p[1];humidity=p[2]
	elif item.kind=="base":mode="lab";prep_mode=true
	elif id in data.ingredient_ids:mode="lab"
	else:mode="season";batch_mode=true
	lab_slots=item.inputs.duplicate()
	if is_instance_valid(popup):popup.hide()
	render()

func compact_button(parent:Node,txt:String,action:Callable,active:bool=true,highlight:bool=false)->Button:
	var b=button(parent,txt,action,active,highlight);b.add_theme_font_size_override("font_size",13);b.custom_minimum_size.y=30;return b
func fit_column(parent:Node,width:int=0,ratio:float=1)->VBoxContainer:
	var b=panel(parent,true);var p=b.get_parent();p.custom_minimum_size.x=width;p.size_flags_stretch_ratio=ratio;return b
func render():
	var scroll_pos=stock_scroll.scroll_vertical if is_instance_valid(stock_scroll) else 0
	if is_instance_valid(view):remove_child(view);view.queue_free()
	stock_scroll=null
	view=MarginContainer.new();add_child(view);view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:view.add_theme_constant_override("margin_"+side,12)
	var root=col(view,8);var head=row(root,8);var brand=col(head,0)
	label(brand,"食物炼金术",25,ACCENT);label(brand,"FOOD ALCHEMY / "+version_label(),12,MUTED);space(head)
	label(head,"档案复原 %d/%d"%[completed.size(),research.archives.size()],15,GOLD)
	compact_button(head,"收藏",open_collection);compact_button(head,"图鉴",open_book);compact_button(head,"帮助",open_help)
	compact_button(head,"旧版 V0.15",func():save_state();get_tree().change_scene_to_file("res://scenes/archive_lab.tscn"))
	compact_button(head,"自由实验",func():save_state();get_tree().change_scene_to_file("res://scenes/workbench.tscn"))
	var nav=row(root,6)
	for x in [["档案分析","archive"],["食材合成","lab"],["料理加工","culinary"]]:
		var active=x[1]=="archive" if archive_open or not analysis_ready() else (x[1]=="lab" if mode=="lab" else x[1]=="culinary")
		button(nav,x[0],navigate.bind(x[1]),true,active).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var body=row(root,10);body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var side=panel(body);side.get_parent().custom_minimum_size.x=246;render_sidebar(side)
	var center=fit_column(body,0,1)
	if archive_open or not analysis_ready():render_analysis(center)
	elif mode=="lab":render_lab(center)
	else:
		render_culinary(center)
		var right=panel(body);right.get_parent().custom_minimum_size.x=280;render_inventory(right)
		if is_instance_valid(stock_scroll):stock_scroll.set_deferred("scroll_vertical",scroll_pos)
	var footer=row(root,6)
	wrap_label(footer,message if message!="" else "准备就绪 · "+current().name,13,MUTED).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	compact_button(footer,"重置进度",confirm_reset)

func render_sidebar(side:VBoxContainer):
	label(side,"主线 %02d/%02d"%[archive_index+1,research.archives.size()],16,ACCENT)
	label(side,"档案复原完成" if stage()=="complete" else "1/2 · 档案分析" if stage()=="analysis" else "2/2 · 食材与料理复原",16,GOLD)
	wrap_label(side,"解析资料，获取基质比例与处理线索。" if not analysis_ready() else "按基质比例合成食材，再加工、调味与成型。",13,INK)
	button(side,"查看分析" if not analysis_ready() else "下一份档案" if stage()=="complete" and archive_index+1<research.archives.size() else "打开食材合成",guide_action,true,true)
	sep(side)
	label(side,"饮食档案",18,ACCENT)
	var select=OptionButton.new();select.fit_to_longest_item=false;side.add_child(select)
	for i in range(research.archives.size()):
		var a=research.archives[i];select.add_item(("✓ " if completed.has(a.id) else "◇ ")+a.name);select.set_item_disabled(i,not unlocked(i))
	select.select(archive_index);select.item_selected.connect(choose_archive)
	var body=scroll_col(side)
	label(body,current().name,22,INK);label(body,current().region,13,MUTED)
	wrap_label(body,current().clue,14,INK)
	label(body,"档案解析 %d/%d"%[current_evidence().size(),Analysis.ORDER.size()],14,ACCENT)
	label(body,"最高复原度 %d%%"%int(best.get(current().id,0)),14,GOLD)
	button(side,"查看档案",open_archive)
	button(side,"实验库存",open_inventory)
	button(side,"补充基质与风味",refill.bind(true),true,true)

func render_analysis(center:VBoxContainer):
	var head=row(center,6);label(head,"食品档案分析",22,ACCENT);space(head);label(head,current().code+" · "+current().name,16,GOLD)
	var split=row(center,8);split.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var source=fit_column(split,220,0.6);label(source,"信息源",18,INK);wrap_label(source,current().clue,14,MUTED);sep(source)
	analysis_buttons={}
	for key in Analysis.ORDER:
		var b=button(source,("✓ " if analyzed(key) else "◇ ")+Analysis.LABELS[key],func():analysis_tab=key;render(),true,analysis_tab==key);analysis_buttons[key]=b
	button(source,"解析全部记录",analyze_remaining,not analysis_ready(),true)
	var content=fit_column(split,330,1.6);label(content,Analysis.LABELS[analysis_tab],20,ACCENT);wrap_label(content,Analysis.SOURCES[analysis_tab],13,MUTED)
	var body=scroll_col(content)
	if not analyzed(analysis_tab):
		wrap_label(body,"此记录尚未解析。解析可提供历史食物的复原线索，不消耗库存。",15,INK)
		button(body,"执行解析",run_analysis.bind(analysis_tab),true,true)
	else:
		match analysis_tab:
			"recipe":
				for hint in current().hints:
					if not hint.begins_with("目标："):wrap_label(body,hint,15,INK)
			"composition":
				wrap_label(body,"参考组合是现有游戏的真实基质配方；无需分子、化学键或身份编码。其他符合档案的食材仍可使用。",13,MUTED)
				for record in analyzer.references(current(),data):
					var p=panel(body);label(p,record.role+" · "+data.items[record.id].name,17,ACCENT)
					wrap_label(p,analyzer.ratio_text(record.bases,data),15,GOLD)
					if data.items[record.id].kind=="base":wrap_label(p,"可直接用作加工原料。",13,MUTED)
					else:compact_button(p,"载入组合",fill_recipe.bind(record.id),analysis_ready() and can_fill(record.bases))
			"structure":
				for role in current().roles:wrap_label(body,role.name+" · "+"/".join(role.textures)+" · "+("形态未限定" if role.form=="" else role.form),16,INK)
				wrap_label(body,"组合成型："+current().op,15,GOLD)
			"flavor":
				for k in current().flavor:
					var bounds=current().flavor[k];label(body,Data.NAMES[k]+" · "+("避免" if bounds[1]==0 else "%d–%d U"%[bounds[0],bounds[1]]),16,GOLD)
	var bottom=row(center,6);wrap_label(bottom,"档案为虚构的游戏结构基质模型，不是实际食品配方。",12,MUTED).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(bottom,"进入食材合成",select_mode.bind("lab"),analysis_ready(),true)

func render_lab(center:VBoxContainer):
	var h=row(center,5);label(h,"结构基质合成",22,ACCENT);space(h);label(h,"四槽 · 无序组合",14,GOLD)
	var tabs=row(center,6)
	button(tabs,"组合食材",set_prep.bind(false),true,not prep_mode).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(tabs,"制备基质（可选）",set_prep.bind(true),true,prep_mode).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var body=row(center,8);body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var palette=fit_column(body,340,1.3);label(palette,"原始结构材料" if prep_mode else "可用结构基质",17,INK)
	var sc=scroll_col(palette);var grid=GridContainer.new();grid.columns=3;grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL;sc.add_child(grid)
	var ids=Data.STRUCT.duplicate() if prep_mode else []
	if not prep_mode:
		for i in range(Data.BASE_NAMES.size()):ids.append("b%02d"%(i+1))
	synthesis_buttons={}
	for id in ids:
		var b=button(grid,data.items[id].name+"\n×"+str(maxi(0,available(id))),select_item.bind(id),available(id)>0 and lab_slots.size()<max_slots())
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;b.custom_minimum_size.y=54;b.tooltip_text=item_detail(id);synthesis_buttons[id]=b
	wrap_label(palette,"点击基质放入合成槽；相同基质可重复添加。" if not prep_mode else "选择两份结构材料，可制备对应基质。",13,MUTED)
	var result=fit_column(body,320,1)
	label(result,"组合槽",17,INK)
	var slots=GridContainer.new();slots.columns=2;result.add_child(slots)
	for i in range(max_slots()):
		var id=lab_slots[i] if i<lab_slots.size() else ""
		var b=button(slots,"空槽" if id=="" else data.items[id].name+" ×1",remove_lab.bind(i),id!="");b.custom_minimum_size.y=42;b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var out=get_output()
	var preview=panel(result,true)
	var title="等待组合" if lab_slots.is_empty() else "未匹配组合" if out=="" else ("新食材待鉴定" if data.items[out].kind=="food" and not data.known.has(out) else data.items[out].name)
	wrap_label(preview,title,20,ACCENT if out!="" else GOLD)
	if out!="":
		wrap_label(preview,"预计产出 ×%d · "%data.output_count(lab_slots,out)+item_detail(out),14,INK)
	elif not prep_mode and not lab_slots.is_empty():
		wrap_label(preview,"相容配方 %d 种。可查看档案中的基质配比。"%data.mixture_candidates(lab_slots,max_slots()),14,MUTED)
	else:wrap_label(preview,"按照配比选择材料，顺序不影响结果。",14,MUTED)
	var actions=row(result,5);button(actions,"执行合成",do_synthesis,out!="" and can_fill(lab_slots),true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	compact_button(actions,"清空",func():lab_slots.clear();render(),not lab_slots.is_empty())
	button(result,"查看已分析配方",open_archive)
	button(result,"进入料理加工",open_culinary.bind("reaction"),true,true)

func render_inventory(parent:VBoxContainer,interactive:bool=true):
	label(parent,"实验库存",18,ACCENT)
	var search=LineEdit.new();search.placeholder_text="搜索食材或材料";search.text=stock_query;parent.add_child(search)
	var kinds=OptionButton.new();kinds.add_item("全部材料");kinds.add_item("食材");kinds.add_item("基质");kinds.add_item("风味");parent.add_child(kinds)
	var filters=["all","food","base","flavor"];kinds.select(maxi(0,filters.find(filter_kind)))
	var body=scroll_col(parent);stock_scroll=body.get_parent()
	var populate=func():
		for child in body.get_children():body.remove_child(child);child.queue_free()
		var keys=inv.keys();keys.sort()
		for id in keys:
			if not data.items.has(id):continue
			var m=data.items[id];var k=m.kind
			if filter_kind=="food" and k!="food":continue
			if filter_kind=="base" and k!="base":continue
			if filter_kind=="flavor" and k not in ["flavor","compound"]:continue
			if stock_query!="" and not stock_query.to_lower() in (m.name+" "+id).to_lower():continue
			var n=maxi(0,available(id))
			var usable=batch_mode or k=="food" or (mode=="reaction" and k=="base") or (mode=="season" and k in ["flavor","compound"])
			var b=button(body,m.name+"  ×"+str(n),select_item.bind(id),interactive and n>0 and usable)
			b.alignment=HORIZONTAL_ALIGNMENT_LEFT;b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;b.tooltip_text=item_detail(id)
			b.add_theme_color_override("font_color",Color(Data.COLORS[k]))
	search.text_changed.connect(func(v):stock_query=v;populate.call())
	kinds.item_selected.connect(func(i):filter_kind=filters[i];populate.call())
	populate.call()
func open_inventory():
	var c=dialog("实验库存");render_inventory(c,false)

func render_culinary(center:VBoxContainer):
	var h=row(center,6);label(h,"料理加工",22,ACCENT);space(h);label(h,current().name,16,GOLD)
	var tabs=row(center,5);culinary_tab_buttons={}
	for a in [["加工处理","reaction"],["风味调整","season"],["组合成型","assembly"]]:
		var page=a[1];var active=(page==mode)
		var b=button(tabs,a[0],open_culinary.bind(page),true,active);b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;culinary_tab_buttons[page]=b
	var tray=panel(center);var tr=row(tray,5)
	for i in range(assigned.size()):
		var id=assigned[i];var c=col(tr,3);c.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		label(c,current().roles[i].name+(" · 当前" if i==active_role else ""),13,GOLD if i==active_role else MUTED)
		var b=button(c,"＋ 放入食材" if id=="" else data.items[id].name,select_role.bind(i),true,i==active_role)
		b.custom_minimum_size.y=42;b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		if id!="":b.tooltip_text=item_detail(id)
		compact_button(c,"移除",remove_role.bind(i),id!="")
	wrap_label(tray,"点击槽位选择工作对象，再从右侧库存放入食材。加工和调味会保留槽位。",12,MUTED)
	# A fixed live report is visible during every operation, not only after scan.
	live_report=report if reaction!="" and not report.is_empty() else research.evaluate(archive_index,assigned,operation)
	if reaction=="":report=live_report
	var sum=live_report.total
	var stats=row(center,6)
	label(stats,"复原 %d%%"%live_report.score,19,ACCENT if live_report.complete else GOLD)
	space(stats);label(stats,"结构 %d/40 · 质感 %d/25 · 风味 %d/35"%[live_report.structure,live_report.texture,live_report.flavor],13,MUTED)
	var flavors=GridContainer.new();flavors.columns=3;center.add_child(flavors)
	for k in current().flavor:
		var v=int(sum.get(k,0));var bounds=current().flavor[k]
		var text="%s %d / %d–%d"%[Data.NAMES[k],v,bounds[0],bounds[1]]
		label(flavors,text,13,ACCENT if v>=bounds[0] and v<=bounds[1] else GOLD)
	var body=scroll_col(center)
	if reaction!="":
		label(body,"复原成功 · "+current().name,20,ACCENT);label(body,current().persona,16,GOLD)
		wrap_label(body,"“"+reaction+"”\n"+current().memory,15,INK)
		if archive_index+1<research.archives.size():button(body,"下一份饮食档案",choose_archive.bind(archive_index+1),unlocked(archive_index+1),true)
		else:wrap_label(body,"全部饮食档案已复原。",16,ACCENT)
		return
	if mode!="assembly":
		var bar=row(body,5);label(bar,"独立配方" if batch_mode else "当前槽位操作",15,INK);space(bar)
		compact_button(bar,"返回槽位" if batch_mode else "独立配方 / 多材料",toggle_batch,true,batch_mode)
	if batch_mode:render_batch_tools(body)
	elif mode=="reaction":render_direct_process(body)
	elif mode=="season":render_direct_season(body)
	else:render_formation(body)
	sep(body)
	if live_report.complete:wrap_label(body,"✓ 结构、质感与必要风味达标。",14,ACCENT)
	else:
		for f in live_report.feedback:wrap_label(body,"• "+f,13,MUTED)
	var actions=row(center,6)
	var next="season" if mode=="reaction" else "assembly"
	if mode!="assembly":button(actions,"下一步：风味调整" if next=="season" else "下一步：组合成型",open_culinary.bind(next),true,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	else:
		compact_button(actions,"继续加工",open_culinary.bind("reaction"))
		compact_button(actions,"调整风味",open_culinary.bind("season"))
		compact_button(actions,"记录报告",report_sample)
		button(actions,"邀请试吃",taste_sample,can_taste(),true).size_flags_horizontal=Control.SIZE_EXPAND_FILL

func render_batch_tools(body:VBoxContainer):
	wrap_label(body,"从右侧库存选择独立配方原料；不会占用料理槽中的食材。",13,MUTED)
	var slots=row(body,4)
	for i in range(lab_slots.size()):
		var b=compact_button(slots,data.items[lab_slots[i]].name,remove_lab.bind(i));b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	compact_button(slots,"清空",func():lab_slots.clear();render(),not lab_slots.is_empty())
	if mode=="reaction":
		render_direct_process(body)
	else:
		var out=get_output()
		wrap_label(body,"预计："+data.items[out].name if out!="" else "等待有效的独立配方。",14,INK)
		button(body,"执行配方",do_synthesis,out!="" and can_fill(lab_slots),true)

func render_direct_process(body:VBoxContainer):
	var id=selected_food()
	if not batch_mode:wrap_label(body,"加工对象："+(data.items[id].name if id!="" else "未选择"),15,GOLD)
	var choices=OptionButton.new();choices.fit_to_longest_item=false;body.add_child(choices)
	for op in RR.OPERATIONS:choices.add_item(op+" · "+RR.DEVICES[op])
	choices.select(RR.OPERATIONS.find(reaction_op))
	choices.item_selected.connect(func(i):reaction_op=RR.OPERATIONS[i];render())
	if reaction_op in RR.PARAMETRIC:
		for pair in [["能量强度","energy"],["反应周期","cycle"],["舱内湿度","humidity"]]:
			var r=row(body,5);label(r,pair[0],13,MUTED).custom_minimum_size.x=90
			var n=SpinBox.new();n.min_value=0;n.max_value=100;n.step=5;n.value=get(pair[1]);r.add_child(n);n.value_changed.connect(func(v):set(pair[1],int(v));refresh_direct_plan())
		compact_button(body,"标准参数",func():energy=50;cycle=50;humidity=50;render())
	direct_preview=wrap_label(body,"",15,INK)
	direct_apply=button(body,"执行独立加工" if batch_mode else "执行加工 · 原槽保留",execute_reaction if batch_mode else process_selected,true,true)
	refresh_direct_plan()

func refresh_direct_plan():
	if not is_instance_valid(direct_preview) or not is_instance_valid(direct_apply):return
	var p=plan_for(lab_slots,reaction_op,energy,cycle,humidity) if batch_mode else direct_process_plan()
	direct_apply.disabled=not p.ok or (batch_mode and not can_fill(lab_slots))
	var desc=str(p.reason)
	if p.ok:
		var parts=[]
		for id in p.outputs:
			var name=data.items[id].name
			parts.append("%s ×%d"%[name,p.outputs[id]])
		desc+="\n预计产物："+"、".join(parts)
	direct_preview.text=desc

func render_direct_season(body:VBoxContainer):
	var food=selected_food()
	wrap_label(body,"调味对象："+(data.items[food].name if food!="" else "未选择"),15,GOLD)
	var ids=[]
	for id in Data.FLAVOR:ids.append(id)
	for id in data.items:
		if data.items[id].kind=="compound":ids.append(id)
	if season_choice not in ids:season_choice=ids[0]
	var select=OptionButton.new();select.fit_to_longest_item=false;body.add_child(select)
	for id in ids:select.add_item(data.items[id].name+" · 库存 "+str(maxi(0,available(id))))
	select.select(ids.find(season_choice));select.item_selected.connect(func(i):season_choice=ids[i];render())
	var p=seasoning_plan(season_choice)
	if p.ok:
		var projected=assigned.duplicate();projected[active_role]=p.output
		var after=research.evaluate(archive_index,projected,operation)
		wrap_label(body,"预计："+data.items[p.output].name+"\n料理风味："+data.flavor_text(after.total)+"\n消耗："+analyzer.ratio_text(expand_counts(p.used),data),14,INK)
	else:wrap_label(body,p.reason,14,MUTED)
	button(body,"添加 1 单位 · "+data.items[season_choice].name,apply_seasoning.bind(season_choice),p.ok,true)
	var r=row(body,5)
	for id in ["mala","spi","num","uma"]:
		if data.items.has(id):compact_button(r,data.items[id].name.replace("元素",""),func():season_choice=id;render(),true,season_choice==id).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	wrap_label(body,"优先使用已有制剂；缺少制剂时按基础风味配方组合。不涉及元素或分子成本。",12,MUTED)

func render_formation(body:VBoxContainer):
	var ops=row(body,5)
	for op in RD.OPS:
		button(ops,op,set_operation.bind(op),true,operation==op).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var diagram=FormationView.new();body.add_child(diagram);diagram.show_formation(assigned,operation)
	var legend=row(body,8)
	for i in range(assigned.size()):
		if assigned[i]!="":label(legend,"● "+current().roles[i].name,13,FormationView.COLORS[i%FormationView.COLORS.size()])
	var descriptions={"":"还未选择组合方式；请依据档案线索决定。","混合":"食材均匀分布于同一料理中。","包裹":"首个结构槽形成外层，其他槽构成内馅。","分层":"食材按槽位顺序叠放，形成独立层次。"}
	wrap_label(body,descriptions.get(operation,""),14,GOLD)
	if archive_index==0 and operation!="混合":wrap_label(body,"档案线索：白色小块与细碎肉粒混在一起 → 混合。",13,MUTED)


func expand_counts(counts:Dictionary)->Array:
	var out=[]
	for k in counts:
		for i in range(int(counts[k])):out.append(k)
	return out
func confirm_reset():
	var d=ConfirmationDialog.new();d.title="重置 V0.16";d.dialog_text="仅清除 V0.16 结构基质主线、库存与档案记录。旧版本不受影响。";add_child(d)
	d.confirmed.connect(func():reset_progress();d.queue_free());d.canceled.connect(d.queue_free);d.popup_centered()
func open_help():
	var c=dialog("V0.16 结构基质操作手册")
	for line in ["首先解析食品档案，查看结构基质比例、加工线索和风味目标。可一次解析全部历史记录。","直接将库存中的结构基质按数量放入四格合成槽。同一比例与顺序无关；相同比例的整倍数批次会增加产量。15种基质直接补给，也能任选两份原始结构材料制备基质。","合成食材后进入料理加工，选择槽位，再从库存放入食材。直接加工与调味保留该槽。多材料加工可用独立配方。","制剂可按既有风味配方自动制备，实际消耗库存的风味材料；达标后直接邀请试吃。","V0.16 独立存档。首次导入旧版兼容食材和历史档案进度；不转换化学元素、分子、工厂布局或自定义分子样品。旧版本仍可运行。"]:wrap_label(c,line,15,INK)
