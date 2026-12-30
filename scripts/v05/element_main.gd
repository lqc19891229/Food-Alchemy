extends "res://scripts/v04/reaction_main.gd"
const Chemistry=preload("res://scripts/v05/element_chemistry.gd")
const SAVE_V5="user://food_alchemy_element_v05.json"
var chemistry=Chemistry.new(data)
var elements:Dictionary={}
var molecules:Array=[0,0,0,0,0,0,0,0]
var mixture:Array=[54,0,0,25,18,0,2,1]
var structure_index:int=1
var aroma_index:int=1
var param_override:Array=[]
var param_for:int=-1
var structure_info:Label
var seasoning:bool=false
var print_status:Label
var resource_status:Label
var mix_status:Label
var build_button:Button
var print_button:Button
var value_labels:Array=[]
var molecule_bars:Array=[]

func _ready():
	chemistry.propagate_reactions(research.reactor)
	# Replace old ratio hints with molecular-research references.
	for a in research.archives:
		var updated:Array=[]
		for hint in a.hints:
			if not hint.begins_with("配方定位：") and "致密淀粉" not in hint and "脂质纤维" not in hint and "软质蛋白" not in hint:updated.append(hint)
		updated.append("分子档案参考样本已开放；打印后进入加工或调味。")
		a.hints=updated
	super._ready()

func needs_initial_refill()->bool:return elements.is_empty()
func raw_filter_label()->String:return "风味"
func show_legacy_composition()->bool:return false

func version_label()->String:return "V0.5 元素打印"

func refill(refresh:bool=true):
	for i in range(Chemistry.ELEMENTS.size()):
		var k=Chemistry.ELEMENTS[i]
		elements[k]=maxi(int(elements.get(k,0)),12000 if i<6 else 60)
	message="元素储备已补充。请先构建分子，再打印食材；补给免费。"
	if refresh:save_state();render()

func select_mode(m:String):
	if m!=mode:lab_slots.clear()
	seasoning=false
	super.select_mode(m)

func select_item(id:String):
	if mode=="lab" and not seasoning:
		message="打印终端从分子储备取料。调味请切换到调味工作台。";render();return
	super.select_item(id)

func get_output()->String:
	if mode=="lab" and not seasoning:return ""
	for id in lab_slots:
		if not data.items.has(id) or data.items[id].kind not in ["food","flavor","compound"]:return ""
	return super.get_output()

func has_elements(cost:Dictionary)->bool:
	for e in cost:
		if int(elements.get(e,0))<int(cost[e]):return false
	return true

func spend(cost:Dictionary):
	for e in cost:elements[e]=int(elements.get(e,0))-int(cost[e])

func deficits()->Array:
	var v=[]
	for i in range(8):v.append(maxi(0,int(mixture[i])-int(molecules[i])))
	return v

func build_missing()->bool:
	var need=deficits()
	var cost=chemistry.element_cost(need,0)
	if chemistry.total(need)<=0 or not has_elements(cost):return false
	spend(cost)
	for i in range(8):molecules[i]+=need[i]
	message="分子合成完成，物质已进入独立分子储备。"
	save_state();update_print_preview();return true

func trace_cost()->Dictionary:
	var cost={}
	for j in range(6):cost[Chemistry.ELEMENTS[j+6]]=Chemistry.TRACE[aroma_index][j]*int(mixture[7])
	return cost

func can_print()->bool:
	return chemistry.valid(mixture,structure_index,aroma_index) and chemistry.total(deficits())==0 and has_elements(trace_cost())

func effective_params()->Array:
	return param_override.duplicate() if param_for==structure_index and param_override.size()==7 else Chemistry.STRUCT_PARAMS[structure_index].duplicate()

func execute_print()->bool:
	if not can_print():return false
	var id=chemistry.print_food(mixture,structure_index,aroma_index,effective_params())
	if id=="":return false
	spend(trace_cost())
	for i in range(8):molecules[i]-=int(mixture[i])
	var first=not data.known.has(id)
	add_item(id);remember(id)
	message=("首次发现：" if first else "打印成功：")+data.items[id].name
	save_state();render();return true

func synthesize_season(id:String):
	var cost=Chemistry.SEASON_COST[id]
	if not has_elements(cost):return
	spend(cost);add_item(id);remember(id)
	message="已构建风味分子："+data.items[id].name
	save_state();render()

func load_profile(id:String):
	var p=chemistry.profiles[id]
	mixture=p.molecules.duplicate();structure_index=p.structure;aroma_index=p.aroma
	param_override=p.get("params",[]).duplicate();param_for=structure_index
	mode="lab";seasoning=false;lab_slots.clear()
	if is_instance_valid(popup):popup.hide()
	render()

func update_molecule(value:float,i:int):
	mixture[i]=int(value)
	if i<value_labels.size() and is_instance_valid(value_labels[i]):value_labels[i].text=str(int(value))
	update_print_preview()

func choose_structure(i:int):
	structure_index=i;param_override.clear();param_for=-1;update_print_preview()
func choose_aroma(i:int):aroma_index=i;update_print_preview()

func update_print_preview():
	if not is_instance_valid(print_status):return
	var sum=chemistry.total(mixture)
	var need=deficits()
	var cost=chemistry.element_cost(need,0)
	var charges=[]
	for e in Chemistry.ELEMENTS:
		var extra=int(cost.get(e,0))+int(trace_cost().get(e,0))
		if extra>0:charges.append(e+" "+str(extra))
	var stock=[]
	for e in Chemistry.ELEMENTS:stock.append(e+" "+str(elements.get(e,0)))
	resource_status.text="元素储备："+ "  ".join(stock)
	mix_status.text="配比 %d/100 U  ·  待合成 %d U\n剩余元素消耗：%s"%[sum,chemistry.total(need),"  ".join(charges)]
	for i in range(molecule_bars.size()):
		if is_instance_valid(molecule_bars[i]):molecule_bars[i].text="库存 "+str(molecules[i])
	var ok=chemistry.valid(mixture,structure_index,aroma_index)
	var id=chemistry.identify(mixture,structure_index,aroma_index,effective_params())
	if sum!=100:print_status.text="将分子配比调整至100 U。"
	elif not ok:print_status.text="组织不稳定：检查分子配比与结构相容性。"
	elif id=="":print_status.text="稳定未知样品 · 打印后生成独立食材"
	elif data.known.has(id):print_status.text="匹配已发现食材："+data.items[id].name
	else:print_status.text="检测到天然食材特征 · 打印后识别"
	if is_instance_valid(structure_info):
		var pp=effective_params()
		var parts:Array[String]=[]
		for i in range(7):parts.append(Chemistry.PARAM_NAMES[i]+str(pp[i]))
		structure_info.text="组织参数："+ " · ".join(parts)
	build_button.disabled=chemistry.total(need)==0 or not has_elements(cost)
	print_button.disabled=not can_print()

func render_lab(center:VBoxContainer):
	var tabs=row(center,5)
	button(tabs,"分子打印",func():seasoning=false;lab_slots.clear();render(),true,not seasoning).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(tabs,"风味构建 / 调味",func():seasoning=true;lab_slots.clear();render(),true,seasoning).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if seasoning:
		render_seasoning(center);return
	var sc=scroll_col(center)
	label(sc,"元素 → 分子 → 组织打印",20,ACCENT)
	var select=OptionButton.new();select.size_flags_horizontal=Control.SIZE_EXPAND_FILL;sc.add_child(select)
	select.add_item("载入分子参考样本…")
	var refs:Array=[]
	for r in current().roles:
		for id in r.ids:
			if chemistry.profiles.has(id) and not refs.has(id):refs.append(id)
	# Additional precursors for chained archive ingredients.
	if current().id=="icecream_cup":
		for id in ["b09_mea","cream","mango"]:
			if not refs.has(id):refs.append(id)
	for id in refs:select.add_item("档案参考 · "+data.items[id].name)
	var options=refs.duplicate()
	for id in chemistry.profiles:
		if id in refs:continue
		options.append(id)
		select.add_item(data.items[id].name if data.known.has(id) else "未鉴定参考样本 %02d"%options.size())
	select.item_selected.connect(func(i):if i>0:load_profile(options[i-1]))
	resource_status=wrap_label(sc,"",13,GOLD)
	sep(sc)
	value_labels.clear();molecule_bars.clear()
	for i in range(8):
		var r=row(sc,6)
		label(r,Chemistry.MOLECULES[i],15,INK).custom_minimum_size.x=78
		var slider=HSlider.new();slider.min_value=0;slider.max_value=100;slider.step=1;slider.value=mixture[i];slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL;r.add_child(slider)
		var amount=label(r,str(mixture[i]),14,GOLD);amount.custom_minimum_size.x=34;value_labels.append(amount)
		var stock=label(r,"",13,MUTED);stock.custom_minimum_size.x=82;molecule_bars.append(stock)
		slider.value_changed.connect(update_molecule.bind(i))
	mix_status=wrap_label(sc,"",14,GOLD)
	var r=row(sc,6);label(r,"组织",15,MUTED)
	var st=OptionButton.new();st.size_flags_horizontal=Control.SIZE_EXPAND_FILL;r.add_child(st)
	for x in Chemistry.STRUCTURES:st.add_item(x)
	st.select(structure_index);st.item_selected.connect(choose_structure)
	r=row(sc,6);label(r,"香气",15,MUTED)
	var ar=OptionButton.new();ar.size_flags_horizontal=Control.SIZE_EXPAND_FILL;r.add_child(ar)
	for x in Chemistry.AROMAS:ar.add_item(x)
	ar.select(aroma_index);ar.item_selected.connect(choose_aroma)
	print_status=wrap_label(sc,"",16,ACCENT)
	structure_info=wrap_label(sc,"",13,MUTED)
	button(sc,"编辑组织参数",open_structure_parameters)

	var actions=row(center,6)
	build_button=button(actions,"1 · 合成缺少的分子",build_missing,true,true);build_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	print_button=button(actions,"2 · 执行组织打印",execute_print,true,true);print_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	update_print_preview()

func open_structure_parameters():
	var c=dialog("组织精密构建")
	param_override=effective_params();param_for=structure_index
	wrap_label(c,"调整结构可改变样品的物理属性。偏离天然组织标准时，结果会作为独立合成样品保存。",15)
	for i in range(7):
		var r=row(c,8);label(r,Chemistry.PARAM_NAMES[i],16).custom_minimum_size.x=100
		var slider=HSlider.new();slider.min_value=0;slider.max_value=100;slider.step=1;slider.value=param_override[i];slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL;r.add_child(slider)
		var value=label(r,str(param_override[i]),15,GOLD);value.custom_minimum_size.x=35
		slider.value_changed.connect(func(x):param_override[i]=int(x);value.text=str(int(x));update_print_preview())
	button(c,"恢复标准结构",func():param_override.clear();param_for=-1;popup.hide();update_print_preview())

func render_seasoning(center:VBoxContainer):
	label(center,"风味分子构建",20,ACCENT)
	var g=GridContainer.new();g.columns=4;center.add_child(g)
	for id in Data.FLAVOR:
		button(g,"合成"+Data.NAMES[id],synthesize_season.bind(id),has_elements(Chemistry.SEASON_COST[id])).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	wrap_label(center,"从库存选择食材和风味分子，或将风味分子组合成复合制剂。",14,MUTED)
	var slots=row(center,5)
	for i in range(max_slots()):
		var id=lab_slots[i] if i<lab_slots.size() else ""
		var b=slot_button(slots,"＋\n空槽" if id=="" else data.items[id].name,remove_lab.bind(i),id);b.disabled=id==""
	var p=panel(center,true)
	var out=get_output()
	wrap_label(p,data.items[out].name+" · "+item_detail(out) if out!="" else "等待有效的风味组合。",17,ACCENT)
	var r=row(center)
	button(r,"执行调味合成",do_synthesis,out!="",true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(r,"清空",func():lab_slots.clear();render(),not lab_slots.is_empty())

func item_detail(id:String)->String:
	var detail=super.item_detail(id)
	var v=chemistry.get_molecules(id)
	if chemistry.total(v)>0:
		var parts:Array[String]=[]
		for i in range(8):
			if v[i]>0:parts.append(Chemistry.MOLECULES[i]+str(v[i]))
		detail+="\n分子："+ " · ".join(parts)
		var mp:Dictionary=data.items[id].get("molecular_profile",{})
		if not mp.is_empty():detail+="\n组织："+Chemistry.STRUCTURES[mp.structure]+" · "+Chemistry.AROMAS[mp.aroma]
	return detail

func plan_for(ids:Array,op:String,e:int,c:int,h:int)->Dictionary:
	var p=research.reactor.plan(ids,op,e,c,h)
	if not p.ok and ids.size()==1 and data.items.has(ids[0]) and not op in research.reactor.compatible_ops(ids):
		return chemistry.generic_plan(ids,op,e,c,h)
	return p

func refresh_reaction_preview():
	if not is_instance_valid(reaction_preview) or not is_instance_valid(execute_button):return
	var p=plan_for(lab_slots,reaction_op,energy,cycle,humidity)
	execute_button.disabled=not p.ok or not can_fill(lab_slots)
	if not p.ok:
		reaction_preview.text=p.reason
		return
	if not p.has("item"):
		super.refresh_reaction_preview()
		var recover=int(chemistry.recovered.get(data.items[p.primary].base_id,0))
		if recover>0:reaction_preview.text+="\n回收水分基质 "+str(recover)+" U"
		return
	reaction_preview.text=p.reason+"\n"+p.item.name+" · "+p.item.texture
	reaction_preview.add_theme_color_override("font_color",ACCENT)

func execute_plan(op:String,e:int,c:int,h:int):
	if not can_fill(lab_slots):return
	var p=plan_for(lab_slots,op,e,c,h)
	if not p.ok:return
	if not p.has("item"):
		molecules[0]+=int(chemistry.recovered.get(data.items[p.primary].base_id,0))
		super.execute_plan(op,e,c,h);return
	chemistry.register_custom(p.item)
	for id in lab_slots:add_item(id,-1)
	add_item(p.primary);remember(p.primary)
	molecules[0]+=int(p.water_recovered)
	lab_slots.clear()
	message="通用反应完成："+p.item.name
	save_state();render()

func open_book():
	var c=dialog("分子配方与反应图鉴")
	wrap_label(c,"食材由分子组成和组织识别。初始未知参考样本可在打印终端实验；已发现配方可反复载入。",15)
	for id in chemistry.profiles:
		if not data.known.has(id):continue
		var p=panel(c);label(p,data.items[id].name,18,ACCENT);wrap_label(p,item_detail(id),14)
		button(p,"载入打印参数",load_profile.bind(id))
	for id in chemistry.custom:
		if not data.known.has(id):continue
		var p=panel(c);label(p,data.items[id].name,17,ACCENT);wrap_label(p,item_detail(id),14)
		if data.items[id].form=="原始":button(p,"载入打印参数",load_custom.bind(id))
		var edit=row(p,5)
		var name_input=LineEdit.new();name_input.text=data.items[id].name;name_input.max_length=40;name_input.size_flags_horizontal=Control.SIZE_EXPAND_FILL;edit.add_child(name_input)
		button(edit,"保存名称",func():rename_sample(id,name_input.text))
	for id in data.items:
		var m=data.items[id]
		if not research.reactor.output_rules.has(id) and m.kind!="compound" and not ("@" in id and data.known.has(id)):continue
		if m.kind=="food" and not data.known.has(id):continue
		var p=panel(c);label(p,m.name,17,ACCENT)
		var ns:Array[String]=[]
		for x in m.inputs:ns.append(data.items[x].name)
		wrap_label(p," + ".join(ns),14)
		if research.reactor.output_rules.has(id):wrap_label(p,"工艺："+research.reactor.output_rules[id].op,14,GOLD)
		button(p,"填入原料",fill_recipe.bind(id),can_fill(m.inputs))

func rename_sample(id:String,n:String)->bool:
	n=n.strip_edges()
	if not chemistry.custom.has(id) or n.is_empty() or n.length()>40:return false
	chemistry.custom[id].name=n;data.items[id].name=n
	save_state();message="样品已命名："+n
	if is_instance_valid(popup):popup.hide()
	render();return true

func load_custom(id:String):
	var p=data.items[id].molecular_profile
	mixture=p.molecules.duplicate();structure_index=p.structure;aroma_index=p.aroma
	param_override=p.get("params",[]).duplicate();param_for=structure_index
	mode="lab";seasoning=false;lab_slots.clear();popup.hide();render()

func fill_recipe(id:String):
	seasoning=not research.reactor.output_rules.has(id)
	super.fill_recipe(id)

func open_help():
	var c=dialog("V0.5 元素炼金手册")
	for line in ["先领取元素补给，在分子打印终端调整八种分子基质的配比，总量需要100 U。","选择组织和香气前体特征。参考样本可以载入参数，但不消耗物种编码或食材蓝图。","先从元素储备合成缺少的分子，再执行打印。成功打印后才识别天然食材；稳定但未知的组合会产生独立样品。","调味工作台将元素合成为风味分子，继续使用原有的复合调味及强化规则。","加工反应保留原有命名料理路径，自由打印样品可进行若干通用加工。","进入结构装配、免费扫描报告，复原度达标后邀请试吃。","所有数量、设备参数为虚构游戏单位，不是真实食品制作或化学配方。V0.5 存档独立，旧 V0.4 场景仍可用。"]:wrap_label(c,line,17,INK)

func confirm_reset():
	var d=ConfirmationDialog.new();d.title="重置元素实验室";d.dialog_text="清空 V0.5 元素储备、分子、食材与档案？V0.4 存档不会受影响。";add_child(d)
	d.confirmed.connect(func():reset_progress();d.queue_free());d.canceled.connect(d.queue_free);d.popup_centered()

func reset_progress():
	elements.clear();molecules=[0,0,0,0,0,0,0,0]
	for id in chemistry.custom:
		data.items.erase(id);chemistry.compositions.erase(id)
	chemistry.custom.clear();seasoning=false
	super.reset_progress()

func save_state():
	var f=FileAccess.open(SAVE_V5,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify({"version":5,"elements":elements,"molecules":molecules,"custom":chemistry.custom,"inv":inv,"completed":completed,"best":best,"hints":hints,"experiments":experiments,"archive":archive_index,"known":data.known.keys()}))

func load_state():
	if not FileAccess.file_exists(SAVE_V5):return
	var f=FileAccess.open(SAVE_V5,FileAccess.READ)
	if not f:return
	var saved=JSON.parse_string(f.get_as_text())
	if not saved is Dictionary or saved.get("version",0)!=5:return
	for k in Chemistry.ELEMENTS:elements[k]=maxi(0,int(saved.get("elements",{}).get(k,0)))
	var stored=saved.get("molecules",[])
	if stored is Array and stored.size()==8:
		for i in range(8):molecules[i]=maxi(0,int(stored[i]))
	for id in saved.get("custom",{}):
		var m=saved.custom[id]
		if id.begins_with("syn_") and m is Dictionary and m.get("id","")==id:
			chemistry.register_custom(m)
	for id in saved.get("known",[]):
		if id is String and research.restore_id(id):data.known[id]=true
	for id in saved.get("inv",{}):
		if research.restore_id(id) and int(saved.inv[id])>0:inv[id]=int(saved.inv[id])
	for key in ["completed","best","hints","experiments"]:
		if saved.get(key) is Dictionary:set(key,saved[key])
	archive_index=clampi(int(saved.get("archive",0)),0,research.archives.size()-1)
	if not unlocked(archive_index):archive_index=0
