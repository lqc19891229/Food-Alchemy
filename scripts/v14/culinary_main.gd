extends "res://scripts/v13/matrix_main.gd"
const GuidedMatrix=preload("res://scripts/v14/guided_matrix.gd")
const GuidedFactory=preload("res://scripts/v14/guided_factory.gd")
const FormationView=preload("res://scripts/v14/formation_view.gd")
# V0.14 is a UI/workflow upgrade: the V0.13 save schema stays intact.
var batch_mode=false
var season_choice="mala"
var direct_preview:Label
var direct_apply:Button
var live_report:Dictionary={}
var culinary_tab_buttons={}

func version_label()->String:return "V0.14 料理工作台"
func make_machine_editor():return GuidedFactory.new()

func workspace_navigation()->Array:
	return [["分子研发","molecule"],["炼金工厂","factory"],["组织打印","print"],["料理加工","culinary"]]

func in_culinary()->bool:return mode!="lab" or seasoning
func workspace_nav_active(dest:String)->bool:
	return (dest=="culinary" and in_culinary()) or (dest=="print" and not in_culinary())

func navigate(dest:String):
	match dest:
		"culinary":
			var s=stage()
			open_culinary("reaction" if s in ["print","process"] else "season" if s=="season" else "assembly")
		"reaction","season","assembly":open_culinary(dest)
		"print":batch_mode=false;super.navigate(dest)
		_:super.navigate(dest)

func open_culinary(page:String):
	if page not in ["reaction","season","assembly"]:return
	batch_mode=false;lab_slots.clear()
	mode="lab" if page=="season" else page
	seasoning=page=="season"
	render()

func select_mode(m:String):
	batch_mode=false
	super.select_mode(m)

func reset_samples():
	batch_mode=false
	super.reset_samples()

func open_bond_editor():
	var editor=GuidedMatrix.new()
	var window=open_workbench("分子研发 · 反应矩阵",editor)
	window.visibility_changed.connect(func():if is_instance_valid(window) and not window.visible and is_instance_valid(editor.timer):editor.timer.stop())

func guide()->Dictionary:
	var g=super.guide()
	match stage():
		"research":
			g.hint="料理需要%s。先设计可重复执行的制造程序，再交给工厂批量生产。"%bonds.catalog[target()].name
		"factory":g.hint="把刚研发的蓝图装入成键器，生产并确认真实入库。独立练习不计入主线。"
		"process":g.hint="在料理台选中主体豆腐，执行切分；加工产物会直接留在原槽。";g.action="加工豆腐"
		"season":g.hint="在料理台直接给豆腐丁添加麻、辣、鲜味。实时查看目标范围。";g.action="调整风味"
		"restore":g.hint="将食材放入对应槽，选择成型工艺。实时报告达标后直接邀请试吃。";g.action="打开料理加工"
	return g

func guide_action():
	match stage():
		"process","season":
			active_role=0
			if assigned.size()>0 and assigned[0]=="":
				var id="b03_veg" if stage()=="process" else "cut_tofu"
				if available(id)>0:assigned[0]=id
			if stage()=="process":reaction_op="切分";open_culinary("reaction")
			else:open_culinary("season")
		"restore":open_culinary("assembly")
		_:super.guide_action()

func extra_header_actions(head:Node):
	compact_button(head,"V0.15",func():save_state();get_tree().change_scene_to_file("res://scenes/archive_lab.tscn"))
	compact_button(head,"V0.13",func():save_state();get_tree().change_scene_to_file("res://scenes/reaction_matrix.tscn"))
	compact_button(head,"自由实验",func():save_state();get_tree().change_scene_to_file("res://scenes/workbench.tscn"))

func confirm_reset():
	var d=ConfirmationDialog.new();d.title="重置主线";d.dialog_text="清空 V0.13 / V0.14 共用的主线、库存、程序和工厂布局？V0.12 与自由实验不受影响。";add_child(d)
	d.confirmed.connect(func():reset_progress();d.queue_free());d.canceled.connect(d.queue_free);d.popup_centered()

func fill_recipe(id:String):
	if not data.items.has(id) or not can_fill(data.items[id].inputs):return
	batch_mode=true
	super.fill_recipe(id)
	if mode=="lab":seasoning=true;render()

func toggle_batch():
	batch_mode=not batch_mode;lab_slots.clear();render()

func selected_food()->String:
	return str(assigned[active_role]) if active_role>=0 and active_role<assigned.size() else ""

func assign_food(id:String):
	if not data.items.has(id) or data.items[id].kind!="food" or available(id)<=0 or active_role>=assigned.size():return
	assigned[active_role]=id;report={};reaction=""
	message="已放入"+current().roles[active_role].name+"："+data.items[id].name
	# Keep focus on selected role for subsequent processing / seasoning.
	if mode=="assembly":active_role=mini(active_role+1,assigned.size()-1)
	render()

func select_item(id:String):
	if not in_culinary() or batch_mode:
		super.select_item(id);return
	if not data.items.has(id) or available(id)<=0:return
	var kind=data.items[id].kind
	if kind=="food":assign_food(id)
	elif mode=="lab" and seasoning and kind in ["flavor","compound"]:
		season_choice=id;render()

func fill_inventory(content:VBoxContainer,query:String,kind:String,interactive:bool):
	if not interactive or not in_culinary() or batch_mode:
		super.fill_inventory(content,query,kind,interactive);return
	for child in content.get_children():content.remove_child(child);child.queue_free()
	var keys=inv.keys();keys.sort();var shown=0
	for id in keys:
		if not data.items.has(id):continue
		var item=data.items[id];var k=item.kind
		if kind=="food" and k!="food":continue
		if kind=="raw" and k not in ["structure","flavor"]:continue
		if kind=="other" and k not in ["base","compound"]:continue
		if not query.strip_edges().is_empty() and not query.to_lower() in (item.name+" "+id).to_lower():continue
		var n=available(id)
		var usable=n>0 and (k=="food" or (mode=="lab" and seasoning and k in ["flavor","compound"]))
		var b=button(content,"%s   ×%d"%[item.name,n],select_item.bind(id),usable)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT;b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		b.tooltip_text=item.name+"\n"+("点击放入当前料理槽" if k=="food" else "点击选择调味材料")+"\n"+item_detail(id)
		b.add_theme_color_override("font_color",Color(Data.COLORS[k]));shown+=1
	if shown==0:wrap_label(content,"没有匹配的库存。",14,MUTED)

func direct_process_plan()->Dictionary:
	var id=selected_food()
	if id=="":return {"ok":false,"reason":"先在上方选一个料理槽，从库存放入食材。"}
	if int(inv.get(id,0))<assigned.count(id):return {"ok":false,"reason":"库存不足"}
	return plan_for([id],reaction_op,energy,cycle,humidity)

func process_selected()->bool:
	var p=direct_process_plan()
	if not p.ok:return false
	var role=active_role;var id=selected_food()
	assigned[role]="";lab_slots=[id];reaction=""
	super.execute_plan(reaction_op,energy,cycle,humidity)
	# Parent transaction consumes the input and registers all products.
	if not lab_slots.is_empty():
		assigned[role]=id;lab_slots.clear();render();return false
	if data.items.has(p.primary) and data.items[p.primary].kind=="food":assigned[role]=p.primary
	report={};save_state();render();return true

# Plan preparation using existing stock first, then the old element costs and
# exact compound recipes. No stock changes until the entire plan is affordable.
func reserve_modifier(id:String,p:Dictionary)->bool:
	if not data.items.has(id):return false
	var n=int(p.stock.get(id,0))
	if n>0:p.stock[id]=n-1;return true
	if id in Data.FLAVOR:
		for el in Chemistry.SEASON_COST[id]:p.cost[el]=int(p.cost.get(el,0))+int(Chemistry.SEASON_COST[id][el])
		p.discovered[id]=true;return true
	var m=data.items[id]
	if m.kind!="compound" or m.inputs.is_empty() or data.predict(m.inputs)!=id:return false
	for input in m.inputs:
		if not reserve_modifier(input,p):return false
	p.discovered[id]=true;return true

func seasoning_plan(id:String)->Dictionary:
	var food=selected_food()
	if food=="":return {"ok":false,"reason":"先选中料理槽，将食材放入槽中。"}
	if int(inv.get(food,0))<assigned.count(food):return {"ok":false,"reason":"食材库存不足"}
	if not data.items.has(id) or data.items[id].kind not in ["flavor","compound"]:return {"ok":false,"reason":"选择一种风味材料。"}
	var out=data.predict([food,id])
	if out=="":return {"ok":false,"reason":"该食材已达调味容量，或材料不兼容。"}
	var stock={}
	for key in inv:stock[key]=maxi(0,available(key))
	var p={"ok":false,"stock":stock.duplicate(),"original":stock,"cost":{},"discovered":{},"output":out}
	if not reserve_modifier(id,p):p.reason="制剂配方无效";return p
	if not has_elements(p.cost):p.reason="元素不足，请补充实验原料。";return p
	p.ok=true;return p

func apply_seasoning(id:String)->bool:
	var p=seasoning_plan(id)
	if not p.ok:message=p.reason;render();return false
	var role=active_role;var food=selected_food()
	# Commit prepared modifier, including any consumed stock, then use the
	# original synthesis transaction (which also records mainline proof).
	for k in p.original:
		var used=int(p.original[k])-int(p.stock[k])
		if used>0:add_item(k,-used)
	spend(p.cost)
	for k in p.discovered:remember(k)
	add_item(id,1);remember(id)
	assigned[role]="";lab_slots=[food,id];reaction=""
	mode="lab";seasoning=true
	super.do_synthesis()
	if not lab_slots.is_empty():return false
	assigned[role]=p.output;report={};save_state();render();return true

func render_workspace_center(center:VBoxContainer):
	if not in_culinary():render_lab(center);return
	render_culinary(center)

func render_culinary(center:VBoxContainer):
	var h=row(center,6);label(h,"料理加工",22,ACCENT);space(h);label(h,current().name,16,GOLD)
	var tabs=row(center,5);culinary_tab_buttons={}
	for a in [["加工处理","reaction"],["风味调整","season"],["组合成型","assembly"]]:
		var page=a[1];var active=(page==mode or page=="season" and mode=="lab" and seasoning)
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
	elif mode=="lab":render_direct_season(body)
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
		var grid=GridContainer.new();grid.columns=4;body.add_child(grid)
		for id in Data.FLAVOR:compact_button(grid,"制备"+Data.NAMES[id],synthesize_season.bind(id),has_elements(Chemistry.SEASON_COST[id])).size_flags_horizontal=Control.SIZE_EXPAND_FILL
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
			var name=p.item.name if p.has("item") and id==p.primary else data.items[id].name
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
		wrap_label(body,"预计："+data.items[p.output].name+"\n料理风味："+data.flavor_text(after.total)+"\n"+("使用已有材料" if p.cost.is_empty() else "缺少风味材料时制备，扣除元素："+cost_text(p.cost)),14,INK)
	else:wrap_label(body,p.reason,14,MUTED)
	button(body,"添加 1 单位 · "+data.items[season_choice].name,apply_seasoning.bind(season_choice),p.ok,true)
	var r=row(body,5)
	for id in ["mala","spi","num","uma"]:
		if data.items.has(id):compact_button(r,data.items[id].name.replace("元素",""),func():season_choice=id;render(),true,season_choice==id).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	wrap_label(body,"配方容量、材料和元素消耗保持原规则。可在此直接追加风味，无需移除食材。",12,MUTED)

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

func open_help():
	var c=dialog("V0.14 操作手册")
	for line in ["分子研发设计一份制造程序；炼金工厂用玩家保存的蓝图批量生产并确认入库。首个水分子任务提供逐步提示，完整工具可随时开启。","组织打印制造原始食材。料理加工台把处理、调味、成型合在一起。点击料理槽再选择库存食材，切分和调味后产物直接留在原槽。","风味调整消耗已有制剂；若无库存，会按旧配方与元素成本制备并添加。可在独立配方模式手动混合制剂或使用多材料工艺。","混合、包裹、分层改变料理的空间结构，而不是虚构为化学反应。实时报告显示结构、质感和风味目标，达标后直接试吃。","V0.14 与 V0.13 共用存档格式，旧版仍可运行。料理槽和未保存的草稿仍为本次会话状态。"]:wrap_label(c,line,15,INK)
