extends "res://scripts/v05/element_main.gd"
const BondModel=preload("res://scripts/v06/bond_model.gd")
const Editor=preload("res://scripts/v06/molecule_editor.gd")
const SAVE_V6="user://food_alchemy_bond_v06.json"
var bonds=BondModel.new()
var small:Dictionary={}
var discovered:Dictionary={}
var unknown_graphs:Array=[]
var flavor_mix:Array=BondModel.FLAVOR_PROFILES[1].duplicate()
var sugar_source:String="glucose"
var fructose_units:int=0
var flavor_info:Label

func version_label()->String:return "V0.6 化学键炼金"

func refill(refresh:bool=true):
	super.refill(false)
	for e in ["Na","Cl"]:elements[e]=maxi(int(elements.get(e,0)),1000)
	if refresh:save_state();render()

func cost_text(cost:Dictionary)->String:
	var parts:Array[String]=[]
	for e in BondModel.ELEMENTS:
		if int(cost.get(e,0))>0:parts.append(e+" "+str(cost[e]))
	return "无（使用库存）" if parts.is_empty() else " · ".join(parts)

func construct_graph(g:Dictionary,n:int)->bool:
	var p=bonds.analyze(g)
	if not p.ok or n<1 or n>100:return false
	var id=bonds.identify(g)
	if id=="":
		for q in unknown_graphs:
			if bonds.isomorphic(q,p.graph):return true
		if unknown_graphs.size()>=200:return false
		unknown_graphs.append(p.graph.duplicate(true))
	else:
		var cost={}
		bonds.add_counts(cost,p.counts,n)
		if not has_elements(cost):return false
		spend(cost);small[id]=int(small.get(id,0))+n;discovered[id]=true
	save_state();return true

func apply_reservation(p:Dictionary):
	spend(p.cost)
	for id in p.consume:small[id]=int(small.get(id,0))-int(p.consume[id])
	for id in p.make:discovered[id]=true

func deficits()->Array:
	var need=super.deficits()
	var available=fructose_units if sugar_source=="fructose" else int(molecules[1])-fructose_units
	need[1]=maxi(0,int(mixture[1])-available)
	return need

func build_modules(need:Array)->bool:
	if need.size()!=8 or chemistry.total(need)<=0:return false
	for n in need:
		if n<0 or int(n)!=n:return false
	var p=bonds.module_plan(need,small,sugar_source)
	if not has_elements(p.cost):return false
	apply_reservation(p)
	for i in range(8):molecules[i]+=int(p.output[i])
	if sugar_source=="fructose":fructose_units+=int(p.output[1])
	message="组装完成 · 回收水分 %d U"%p.water
	save_state();update_print_preview();return true

func build_missing()->bool:return build_modules(deficits())

func trace_cost()->Dictionary:return bonds.flavor_plan(flavor_mix,int(mixture[7]),small).cost

func profile_aroma()->int:return maxi(0,bonds.flavor_index(flavor_mix))

func valid_flavor()->bool:
	if flavor_mix.size()!=9:return false
	for n in flavor_mix:
		if n<0 or n>3 or int(n)!=n:return false
	return chemistry.total(flavor_mix)<=6 and (chemistry.total(flavor_mix)==0 or int(mixture[7])>0)

func can_print()->bool:
	return valid_flavor() and chemistry.valid(mixture,structure_index,profile_aroma()) and chemistry.total(deficits())==0 and has_elements(trace_cost())

func matching_sample()->String:
	var a=bonds.flavor_index(flavor_mix)
	return "" if a<0 or (sugar_source=="fructose" and mixture[1]>0) else chemistry.identify(mixture,structure_index,a,effective_params())

func normalized(v:Array)->Array:
	var out:Array=[]
	for x in v:out.append(int(x))
	return out

func execute_print()->bool:
	if not can_print():return false
	var id=matching_sample()
	if id=="":
		id="syn_"+JSON.stringify([normalized(mixture),structure_index,normalized(effective_params()),normalized(flavor_mix),sugar_source if mixture[1]>0 else "glucose"]).sha256_text().substr(0,16)
		if not data.items.has(id):
			var m=chemistry.make_custom(id,mixture,structure_index,profile_aroma(),"","原始",effective_params())
			m.molecular_profile.flavor_mix=flavor_mix.duplicate()
			m.molecular_profile.sugar_source=sugar_source if mixture[1]>0 else "glucose"
			# Flavor scores are game abstractions, not predictions of molecular taste.
			var f:Dictionary=m.flavors
			for i in range(9):
				var key=["uma","aro","sal","sou","swe","sou","aro","aro","aro"][i]
				if int(flavor_mix[i])>0:f[key]=maxi(int(f.get(key,0)),1)
			chemistry.register_custom(m)
	apply_reservation(bonds.flavor_plan(flavor_mix,int(mixture[7]),small))
	for i in range(8):molecules[i]-=int(mixture[i])
	if sugar_source=="fructose":fructose_units-=int(mixture[1])
	var first=not data.known.has(id)
	add_item(id);remember(id)
	message=("首次发现：" if first else "打印成功：")+data.items[id].name
	save_state();render();return true

func load_profile(id:String):
	sugar_source="glucose"
	flavor_mix=BondModel.FLAVOR_PROFILES[chemistry.profiles[id].aroma].duplicate()
	super.load_profile(id)

func load_custom(id:String):
	var p=data.items[id].molecular_profile
	sugar_source=p.get("sugar_source","glucose")
	flavor_mix=p.get("flavor_mix",BondModel.FLAVOR_PROFILES[p.aroma]).duplicate()
	super.load_custom(id)
	mixture=normalized(mixture);param_override=normalized(param_override);flavor_mix=normalized(flavor_mix)
	update_print_preview()

func choose_aroma(i:int):
	flavor_mix=BondModel.FLAVOR_PROFILES[i].duplicate()
	super.choose_aroma(i)

func dialog(n:String)->VBoxContainer:
	if is_instance_valid(popup):popup.hide()
	return super.dialog(n)

func open_bond_editor():
	var c=dialog("化学键实验台")
	var editor=Editor.new();c.add_child(editor);editor.setup(self)

func open_flavor_editor():
	var c=dialog("风味分子组合")
	wrap_label(c,"每份风味载体最多搭载 6 个代表分子。调整比例而非选择固定香气；盐走离子模块。",15)
	var status=wrap_label(c,"",15,GOLD)
	var refresh=func():
		status.text="载荷 %d/6 · %s"%[chemistry.total(flavor_mix),bonds.flavor_text(flavor_mix)]
		aroma_index=profile_aroma();update_print_preview()
	for i in range(9):
		var r=row(c,6);label(r,BondModel.FLAVOR_NAMES[i],15).custom_minimum_size.x=155
		var s=SpinBox.new();s.min_value=0;s.max_value=3;s.value=flavor_mix[i];r.add_child(s)
		s.value_changed.connect(func(v):flavor_mix[i]=int(v);refresh.call())
	refresh.call()

func open_modules():
	var c=dialog("分子组装 / 库存")
	wrap_label(c,"以实际分子骨架为原料，组装代表单元。优先消耗手工构建的分子，缺少的才自动从元素构建。缩合回收水。",15)
	var r=row(c,6);label(r,"糖类单体",15)
	var choice=OptionButton.new();r.add_child(choice)
	choice.add_item("葡萄糖");choice.add_item("果糖");choice.select(0 if sugar_source=="glucose" else 1)
	choice.item_selected.connect(func(i):sugar_source="glucose" if i==0 else "fructose";save_state();open_modules();update_print_preview())
	wrap_label(c,"淀粉和纤维只使用葡萄糖；α/β 连接是聚合物模块，简化立体化学。",14,MUTED)
	for i in range(8):
		var p=panel(c);label(p,BondModel.MODULE_NAMES[i]+" · 库存 "+str(molecules[i]),16,ACCENT)
		var req=BondModel.MODULE_INPUTS[i] if i!=1 else {sugar_source:1}
		var parts:Array[String]=[]
		for id in req:parts.append(bonds.catalog[id].name+" ×"+str(req[id]))
		wrap_label(p," + ".join(parts)+(" → 回收水 ×"+str(BondModel.MODULE_WATER[i]) if BondModel.MODULE_WATER[i]>0 else ""),13)
		var rr=row(p,5);var n=SpinBox.new();n.min_value=1;n.max_value=100;n.value=1;rr.add_child(n)
		var preview=wrap_label(p,"",13,GOLD)
		var build=button(rr,"组装",func():
			var need=[0,0,0,0,0,0,0,0];need[i]=int(n.value)
			if build_modules(need):open_modules()
		)
		var refresh=func():
			var need=[0,0,0,0,0,0,0,0];need[i]=int(n.value)
			var plan=bonds.module_plan(need,small,sugar_source)
			preview.text="补足元素："+cost_text(plan.cost)
			build.disabled=not has_elements(plan.cost)
		n.value_changed.connect(func(_v):refresh.call());refresh.call()
	label(c,"小分子库存",18,ACCENT)
	for id in small:
		if int(small[id])>0:wrap_label(c,bonds.catalog.get(id,{"name":id}).name+" ×"+str(small[id]),14)
	wrap_label(c,"已研究骨架 %d/%d · 未知骨架记录 %d"%[discovered.size(),bonds.catalog.size()+1,unknown_graphs.size()],14)

func update_print_preview():
	if not is_instance_valid(print_status):return
	var need=deficits()
	var p=bonds.module_plan(need,small,sugar_source)
	resource_status.text="元素储备："+cost_text(elements)
	mix_status.text="配比 %d/100 U · 待组装 %d U · %s单体\n组装补足元素：%s\n风味补足元素（当前库存）：%s"%[chemistry.total(mixture),chemistry.total(need),"果糖" if sugar_source=="fructose" else "葡萄糖",cost_text(p.cost),cost_text(trace_cost())]
	for i in range(molecule_bars.size()):
		if is_instance_valid(molecule_bars[i]):molecule_bars[i].text="库存 "+str(molecules[i])
	if molecule_bars.size()>1 and is_instance_valid(molecule_bars[1]):molecule_bars[1].text="库存 "+str(fructose_units if sugar_source=="fructose" else int(molecules[1])-fructose_units)
	if is_instance_valid(flavor_info):flavor_info.text=bonds.flavor_text(flavor_mix)
	var id=matching_sample()
	if chemistry.total(mixture)!=100:print_status.text="将配比调整至100 U。"
	elif not valid_flavor():print_status.text="风味载荷超限或缺少载体。"
	elif not chemistry.valid(mixture,structure_index,profile_aroma()):print_status.text="组织不稳定：检查配比与结构。"
	elif id=="":print_status.text="稳定未知组合 · 打印后成为独立样品"
	elif data.known.has(id):print_status.text="匹配已发现食材："+data.items[id].name
	else:print_status.text="检测到天然食材特征 · 打印后识别"
	if is_instance_valid(structure_info):
		var pp=effective_params();var parts:Array[String]=[]
		for i in range(7):parts.append(Chemistry.PARAM_NAMES[i]+str(pp[i]))
		structure_info.text="组织参数："+ " · ".join(parts)
	build_button.disabled=chemistry.total(need)==0 or not has_elements(p.cost)
	print_button.disabled=not can_print()

func item_detail(id:String)->String:
	var detail=super.item_detail(id)
	var mp=data.items[id].get("molecular_profile",{})
	if not mp.is_empty():
		detail=detail.replace("\n组织："+Chemistry.STRUCTURES[int(mp.structure)]+" · "+Chemistry.AROMAS[int(mp.aroma)],"\n组织："+Chemistry.STRUCTURES[int(mp.structure)])
		detail+="\n风味分子："+bonds.flavor_text(mp.get("flavor_mix",BondModel.FLAVOR_PROFILES[int(mp.aroma)]))
	if mp.get("sugar_source","")=="fructose":detail+=" · 果糖单体"
	return detail

func plan_for(ids:Array,op:String,e:int,c:int,h:int)->Dictionary:
	var p=super.plan_for(ids,op,e,c,h)
	if p.ok and p.has("item"):
		var source=data.items[ids[0]]
		var mp=source.get("molecular_profile",{})
		if mp.has("flavor_mix"):
			var m=p.item
			m.molecular_profile.flavor_mix=mp.flavor_mix.duplicate()
			m.molecular_profile.sugar_source=mp.get("sugar_source","glucose")
			var id="syn_"+JSON.stringify([m.id,mp.flavor_mix,mp.get("sugar_source","glucose")]).sha256_text().substr(0,16)
			m.id=id;m.base_id=id;p.primary=id;p.outputs={id:1};m.flavors=source.flavors.duplicate(true)
	return p

func open_help():
	var c=dialog("V0.6 化学键炼金手册")
	for line in ["1. 实验台：添加原子、连接单/双/三键，氢由常见价态自动补足；移动节点不改变分子身份。","2. 已知骨架可构建并入库；未知骨架仅记录研究，价态通过不等于化合物稳定或可食用。","3. 大分子用代表单元组装：糖苷键、肽键、酯键与膜质模块；副产水自动回收，不必重复画几百个原子。","4. 打印：调整八种材料共100 U、组织及风味分子载荷。档案参考可快速载入，非固定配方也可得到独立样品。","5. 保留加工、调味、全球料理档案及装配流程。传统调味仍使用独立游戏制剂。","本游戏的价态、键连通性和反应物计数为化学简化模型，不模拟完整立体化学、反应条件、营养或食品安全。U不是克。V0.6 存档与旧版独立。"]:wrap_label(c,line,16,INK)

func confirm_reset():
	var d=ConfirmationDialog.new();d.title="重置化学键实验室";d.dialog_text="清空 V0.6 研究、库存和进度？旧版本存档不受影响。";add_child(d)
	d.confirmed.connect(func():reset_progress();d.queue_free());d.canceled.connect(d.queue_free);d.popup_centered()

func reset_progress():
	small.clear();discovered.clear();unknown_graphs.clear()
	flavor_mix=BondModel.FLAVOR_PROFILES[1].duplicate();sugar_source="glucose";fructose_units=0
	super.reset_progress()

func save_state():
	var f=FileAccess.open(SAVE_V6,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify({"version":6,"elements":elements,"molecules":molecules,"small":small,"discovered":discovered,"unknown_graphs":unknown_graphs,"sugar_source":sugar_source,"fructose_units":fructose_units,"custom":chemistry.custom,"inv":inv,"completed":completed,"best":best,"hints":hints,"experiments":experiments,"archive":archive_index,"known":data.known.keys()}))

func load_state():
	if not FileAccess.file_exists(SAVE_V6):return
	var f=FileAccess.open(SAVE_V6,FileAccess.READ)
	if not f:return
	var saved=JSON.parse_string(f.get_as_text())
	if not saved is Dictionary or saved.get("version",0)!=6:return
	for k in Chemistry.ELEMENTS:elements[k]=maxi(0,int(saved.get("elements",{}).get(k,0)))
	var stored=saved.get("molecules",[])
	if stored is Array and stored.size()==8:
		for i in range(8):molecules[i]=maxi(0,int(stored[i]))
	fructose_units=clampi(int(saved.get("fructose_units",0)),0,int(molecules[1]))
	for id in saved.get("small",{}):
		if bonds.catalog.has(id):small[id]=maxi(0,int(saved.small[id]))
	for id in saved.get("discovered",{}):
		if bonds.catalog.has(id) or id=="salt":discovered[id]=true
	for g in saved.get("unknown_graphs",[]):
		if g is Dictionary and bonds.analyze(g).ok:unknown_graphs.append(g)
	sugar_source="fructose" if saved.get("sugar_source","")=="fructose" else "glucose"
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

func render_lab(center:VBoxContainer):
	var tabs=row(center,5)
	button(tabs,"分子打印",func():seasoning=false;lab_slots.clear();render(),true,not seasoning).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(tabs,"风味构建 / 调味",func():seasoning=true;lab_slots.clear();render(),true,seasoning).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(tabs,"化学键实验台",open_bond_editor).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if seasoning:
		render_seasoning(center);return
	var sc=scroll_col(center)
	label(sc,"原子 → 化学键 → 食物打印",20,ACCENT)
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
	button(sc,"分子组装 / 库存",open_modules)
	sep(sc)
	value_labels.clear();molecule_bars.clear()
	for i in range(8):
		var r=row(sc,6)
		label(r,BondModel.MODULE_NAMES[i],15,INK).custom_minimum_size.x=128
		var slider=HSlider.new();slider.min_value=0;slider.max_value=100;slider.step=1;slider.value=mixture[i];slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL;r.add_child(slider)
		var amount=label(r,str(mixture[i]),14,GOLD);amount.custom_minimum_size.x=34;value_labels.append(amount)
		var stock=label(r,"",13,MUTED);stock.custom_minimum_size.x=82;molecule_bars.append(stock)
		slider.value_changed.connect(update_molecule.bind(i))
	mix_status=wrap_label(sc,"",14,GOLD)
	var r=row(sc,6);label(r,"组织",15,MUTED)
	var st=OptionButton.new();st.size_flags_horizontal=Control.SIZE_EXPAND_FILL;r.add_child(st)
	for x in Chemistry.STRUCTURES:st.add_item(x)
	st.select(structure_index);st.item_selected.connect(choose_structure)
	r=row(sc,6);label(r,"风味分子",15,MUTED)
	button(r,"调整组合",open_flavor_editor)
	flavor_info=wrap_label(sc,"",14,GOLD)
	print_status=wrap_label(sc,"",16,ACCENT)
	structure_info=wrap_label(sc,"",13,MUTED)
	button(sc,"编辑组织参数",open_structure_parameters)

	var actions=row(center,6)
	build_button=button(actions,"1 · 批量组装缺少分子",build_missing,true,true);build_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	print_button=button(actions,"2 · 执行组织打印",execute_print,true,true);print_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	update_print_preview()
