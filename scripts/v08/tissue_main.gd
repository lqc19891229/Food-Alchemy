extends "res://scripts/v07/engineering_main.gd"
const Tissue=preload("res://scripts/v08/tissue_model.gd")
const SectionPreview=preload("res://scripts/v08/tissue_preview.gd")
const SAVE_V8="user://food_alchemy_tissue_v08.json"
var tissue=Tissue.new()
var assembly:Dictionary=Tissue.default_config()
var polymer_stock:Dictionary={}
var section_preview:Control
var metric_labels:Dictionary={}

func version_label()->String:return "V0.8 动态组织"

func sync_model():
	assembly=tissue.sanitize(assembly)
	tissue.config=assembly;tissue.fat_source=fat_source

func get_tissue()->Dictionary:return tissue.derive(mixture,assembly,fat_source)

func selected_stock(i:int)->int:
	if i in Tissue.POLYMERS:return int(polymer_stock.get(tissue.material_key(i,assembly),0))
	if i==1:return fructose_units if sugar_source=="fructose" else int(molecules[1])-fructose_units
	if i==4:return int(fat_stock.get(fat_source,0))
	return int(molecules[i])

func deficits()->Array:
	var need=[]
	for i in range(8):need.append(maxi(0,int(mixture[i])-selected_stock(i)))
	return need

func set_assembly(c:Dictionary):
	assembly=tissue.sanitize(c);sync_model();update_print_preview();save_state()

func set_fat_source(id:String):
	if Engineering.FATS.has(id):
		fat_source=id;bonds.fat_source=id;sync_model();update_print_preview();save_state()

func build_modules(need:Array)->bool:
	if need.size()!=8 or chemistry.total(need)<=0:return false
	for n in need:
		if n<0 or int(n)!=n:return false
	sync_model()
	var p=tissue.module_plan(need,small,sugar_source)
	if not has_elements(p.cost):return false
	apply_reservation(p)
	for i in range(8):
		molecules[i]+=int(p.output[i])
		if i in Tissue.POLYMERS and int(p.output[i])>0:
			var key=tissue.material_key(i,assembly)
			polymer_stock[key]=int(polymer_stock.get(key,0))+int(p.output[i])
	if sugar_source=="fructose":fructose_units+=int(p.output[1])
	fat_stock[fat_source]=int(fat_stock.get(fat_source,0))+int(p.output[4])
	message="聚合物组装完成 · 回收水分 %d U"%p.water
	save_state();update_print_preview();return true

func effective_params()->Array:return get_tissue().params

func can_print()->bool:
	var derived=get_tissue()
	return valid_flavor() and chemistry.valid(mixture,derived.structure,profile_aroma()) and chemistry.total(deficits())==0 and has_elements(trace_cost())

func matching_sample()->String:
	if fat_source!="palmitic" and mixture[4]>0:return ""
	if sugar_source=="fructose" and mixture[1]>0:return ""
	var a=bonds.flavor_index(flavor_mix)
	if a<0:return ""
	var d=get_tissue()
	var id=chemistry.identify(mixture,d.structure,a)
	if id=="" or tissue.signature(mixture,assembly)!=tissue.signature(mixture,tissue.reference_config(d.structure)):return ""
	return id

func attach_tissue(m:Dictionary,v:Array,c:Dictionary,fat:String,keep_texture:bool=false,op:String=""):
	var d=tissue.derive(v,c,fat)
	var metrics=d.metrics.duplicate()
	if op=="冷冻":metrics.firmness=mini(100,int(metrics.firmness)+12);metrics.viscosity=mini(100,int(metrics.viscosity)+10)
	m.profile.water=metrics.water;m.profile.firmness=metrics.firmness;m.profile.porosity=metrics.porosity
	m.molecular_profile.structure=d.structure;m.molecular_profile.params=d.params.duplicate()
	m.molecular_profile.assembly=d.config.duplicate();m.molecular_profile.tissue_metrics=metrics
	m.molecular_profile.fat_source=fat
	if not keep_texture:m.texture=d.texture
	return d

func prepare_references():
	for id in chemistry.profiles:
		var p=chemistry.profiles[id]
		var m=data.items[id]
		attach_tissue(m,p.molecules,tissue.reference_config(p.structure),"palmitic",true)

func execute_print()->bool:
	if not can_print():return false
	var d=get_tissue();structure_index=d.structure
	var id=matching_sample()
	if id=="":
		var fat=fat_source if mixture[4]>0 else "palmitic"
		var sugar=sugar_source if mixture[1]>0 else "glucose"
		id="syn_"+JSON.stringify([normalized(mixture),normalized(flavor_mix),sugar,fat,tissue.signature(mixture,assembly)]).sha256_text().substr(0,16)
		if not data.items.has(id):
			var m=chemistry.make_custom(id,mixture,d.structure,profile_aroma(),"","原始",d.params)
			m.molecular_profile.flavor_mix=normalized(flavor_mix);m.molecular_profile.sugar_source=sugar
			attach_tissue(m,mixture,assembly,fat)
			for i in range(9):
				var key=["uma","aro","sal","sou","swe","sou","aro","aro","aro"][i]
				if int(flavor_mix[i])>0:m.flavors[key]=maxi(int(m.flavors.get(key,0)),1)
			chemistry.register_custom(m)
	apply_reservation(bonds.flavor_plan(flavor_mix,int(mixture[7]),small))
	for i in range(8):
		molecules[i]-=int(mixture[i])
		if i in Tissue.POLYMERS and int(mixture[i])>0:
			var key=tissue.material_key(i,assembly)
			polymer_stock[key]=int(polymer_stock.get(key,0))-int(mixture[i])
	if sugar_source=="fructose":fructose_units-=int(mixture[1])
	fat_stock[fat_source]=int(fat_stock.get(fat_source,0))-int(mixture[4])
	var first=not data.known.has(id)
	add_item(id);remember(id)
	message=("首次发现：" if first else "打印成功：")+data.items[id].name
	save_state();render();return true

func load_profile(id:String):
	assembly=tissue.reference_config(chemistry.profiles[id].structure)
	sync_model()
	super.load_profile(id)
	sync_model();update_print_preview();save_state()

func load_custom(id:String):
	var mp=data.items[id].molecular_profile
	assembly=tissue.sanitize(mp.get("assembly",tissue.reference_config(mp.structure)))
	fat_source=mp.get("fat_source","palmitic")
	if not Engineering.FATS.has(fat_source):fat_source="palmitic"
	bonds.fat_source=fat_source
	sugar_source=mp.get("sugar_source","glucose")
	flavor_mix=normalized(mp.get("flavor_mix",BondModel.FLAVOR_PROFILES[int(mp.aroma)]))
	mixture=normalized(mp.molecules);aroma_index=profile_aroma()
	mode="lab";seasoning=false;lab_slots.clear()
	if is_instance_valid(popup):popup.hide()
	sync_model();render();save_state()

# Legacy chooser is not presented in V0.8; only manufacturing knobs affect output.
func choose_structure(_i:int):update_print_preview()

func plan_for(ids:Array,op:String,e:int,c:int,h:int)->Dictionary:
	var p=super.plan_for(ids,op,e,c,h)
	if p.ok and p.has("item"):
		var mp=data.items[ids[0]].get("molecular_profile",{})
		if mp.has("assembly"):
			var m=p.item;var v=m.molecular_profile.molecules
			var cfg=tissue.process_config(mp.assembly,op)
			var fat=mp.get("fat_source","palmitic")
			attach_tissue(m,v,cfg,fat,false,op)
			m.molecular_profile.sugar_source=mp.get("sugar_source","glucose")
			m.molecular_profile.flavor_mix=mp.get("flavor_mix",BondModel.FLAVOR_PROFILES[int(mp.aroma)]).duplicate()
			m.flavors=data.items[ids[0]].flavors.duplicate(true)
			# Separate processed identity, retain the material / assembly fingerprint.
			var id="syn_"+JSON.stringify([ids[0],op,normalized(v),tissue.signature(v,cfg),m.form]).sha256_text().substr(0,16)
			m.id=id;m.base_id=id;p.primary=id;p.outputs={id:1}
			p.reason+=" · 推导组织："+Tissue.STRUCTURE_NAMES[m.molecular_profile.structure]
	return p

func update_print_preview():
	if not is_instance_valid(print_status):return
	sync_model()
	var d=get_tissue();structure_index=d.structure
	var need=deficits();var p=tissue.module_plan(need,small,sugar_source)
	resource_status.text="元素储备："+cost_text(elements)
	mix_status.text="配比 %d/100 U · 待组装 %d U\n组装补料：%s\n风味补料：%s"%[chemistry.total(mixture),chemistry.total(need),cost_text(p.cost),cost_text(trace_cost())]
	for i in range(molecule_bars.size()):
		if is_instance_valid(molecule_bars[i]):molecule_bars[i].text="库存 "+str(selected_stock(i))
	if is_instance_valid(flavor_info):flavor_info.text=bonds.flavor_text(flavor_mix)
	var id=matching_sample()
	if chemistry.total(mixture)!=100:print_status.text="将配比调整至 100 U。"
	elif not valid_flavor():print_status.text="风味载荷超限或缺少载体。"
	elif not chemistry.valid(mixture,d.structure,profile_aroma()):print_status.text="当前材料不足以形成可打印组织，调整配比。"
	elif id=="":print_status.text="新组织 · 打印后成为独立样品"
	else:print_status.text="匹配档案："+(data.items[id].name if data.known.has(id) else "未鉴定天然样本")
	if is_instance_valid(structure_info):
		structure_info.text="自动组织：%s · %s\n糖：%s · 脂质：%s\n%s / %s / %s"%[d.name,d.texture,"果糖" if sugar_source=="fructose" else "葡萄糖",Engineering.FATS[fat_source],tissue.material_name(2,assembly),tissue.material_name(3,assembly),tissue.material_name(5,assembly)]
	for k in metric_labels:
		if is_instance_valid(metric_labels[k]):metric_labels[k].text="%s %d"%[Tissue.METRICS[k],d.metrics[k]]
	if is_instance_valid(section_preview):section_preview.set_sample(mixture,d)
	build_button.disabled=chemistry.total(need)==0 or not has_elements(p.cost)
	print_button.disabled=not can_print()

func item_detail(id:String)->String:
	var detail=super.item_detail(id)
	var mp=data.items[id].get("molecular_profile",{})
	if mp.has("tissue_metrics"):
		var m=mp.tissue_metrics
		detail=detail.replace(" · 紧实度修正 "+str(mp.get("fat_firmness_delta",0)),"")
		detail+="\n动态组织："+Tissue.STRUCTURE_NAMES[int(mp.structure)]+" · 弹性 "+str(m.elasticity)+" · 黏稠 "+str(m.viscosity)+" · 定向 "+str(m.alignment)
		detail+="\n"+tissue.material_name(2,mp.assembly)+" / "+tissue.material_name(3,mp.assembly)+" / "+tissue.material_name(5,mp.assembly)
	return detail

func open_structure_parameters():
	var c=dialog("组织制造参数 · 不直接指定质感")
	wrap_label(c,"链长决定单体用量和缩合水；支链改变α连接拓扑。缔合、定向、分散、孔隙和分层是虚构打印工艺，不另产生共价键。改变聚合链或支链时使用独立库存。",15)
	var status=wrap_label(c,"",15,GOLD)
	var topology=wrap_label(c,"",13,MUTED)
	var inputs={}
	var refresh=func():
		var d=get_tissue()
		status.text="推导："+d.name+" · "+d.texture+"\n紧实 %d · 弹性 %d · 黏稠 %d · 孔隙 %d"%[d.metrics.firmness,d.metrics.elasticity,d.metrics.viscosity,d.metrics.porosity]
		topology.text="淀粉："+tissue.topology_text(2,assembly)+"\n蛋白质："+tissue.topology_text(3,assembly)+"\n纤维："+tissue.topology_text(5,assembly)
		if inputs.has("starch_branch"):
			var b=inputs.starch_branch;b.max_value=(int(assembly.starch_length)-2)/2;b.set_value_no_signal(assembly.starch_branch)
		update_print_preview()
	for k in Tissue.CONTROL_KEYS:
		var r=row(c,6);label(r,Tissue.CONTROL_NAMES[k],15).custom_minimum_size.x=130
		var n=SpinBox.new();r.add_child(n);inputs[k]=n
		n.min_value=2 if k.ends_with("_length") else 0;n.max_value=6 if k.ends_with("_length") else 2;n.step=2 if k.ends_with("_length") else 1
		if k=="starch_branch":n.max_value=(int(assembly.starch_length)-2)/2
		n.value=assembly[k]
		var suffix="代表单体" if k.ends_with("_length") else ("分支点" if k=="starch_branch" else "0低 · 1中 · 2高")
		wrap_label(r,suffix,14,MUTED)
		n.value_changed.connect(func(value):assembly[k]=int(value);assembly=tissue.sanitize(assembly);sync_model();refresh.call();save_state())
	refresh.call()
	button(c,"恢复通用制造参数",func():set_assembly(Tissue.default_config());open_structure_parameters())

func open_help():
	var c=dialog("V0.8 动态组织手册")
	for line in ["材料配比合计100 U，质感由聚合链、支链及制造参数自动推导，不再手选组织。","蛋白质、淀粉和纤维有独立链长库存。切换型号必须组装对应材料，旧库存不会消失。代表单元越长，单体消耗和缩合水越多。","组织截面为概念示意；颜色、尺寸及指标不是显微图或真实定量性质。","可载入档案制造参考参数，保留原料理身份及评分；修改制造参数后可得到新样品。","研究蓝图、自动生产、加工及传统调味继续可用。通用加工会重新推导样品组织，命名料理反应维持原有路径。","本版是科幻游戏的分子与组织模型，不模拟完整空间结构、蛋白质折叠、真实食品安全或反应条件。旧版存档独立。"]:wrap_label(c,line,16,INK)

func confirm_reset():
	var d=ConfirmationDialog.new();d.title="重置动态组织实验室";d.dialog_text="清空 V0.8 研究、库存、蓝图和料理进度？旧版不受影响。";add_child(d)
	d.confirmed.connect(func():reset_progress();d.queue_free());d.canceled.connect(d.queue_free);d.popup_centered()

func reset_progress():
	assembly=Tissue.default_config();polymer_stock.clear();sync_model()
	super.reset_progress()

func save_state():
	var f=FileAccess.open(SAVE_V8,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify({"version":8,"elements":elements,"molecules":molecules,"small":small,"discovered":discovered,"unknown_graphs":unknown_graphs,"sugar_source":sugar_source,"fructose_units":fructose_units,"fat_stock":fat_stock,"fat_source":fat_source,"assembly":assembly,"polymer_stock":polymer_stock,"draft_mixture":mixture,"draft_flavor":flavor_mix,"blueprints":blueprints,"queue":production_queue,"records":production_records,"milestones":milestones,"custom":chemistry.custom,"inv":inv,"completed":completed,"best":best,"hints":hints,"experiments":experiments,"archive":archive_index,"known":data.known.keys()}))

func load_state():
	prepare_references()
	if not FileAccess.file_exists(SAVE_V8):return
	var f=FileAccess.open(SAVE_V8,FileAccess.READ)
	if not f:return
	var saved=JSON.parse_string(f.get_as_text())
	if not saved is Dictionary or saved.get("version",0)!=8:return
	for k in Chemistry.ELEMENTS:elements[k]=maxi(0,int(saved.get("elements",{}).get(k,0)))
	var stored=saved.get("molecules",[])
	if stored is Array and stored.size()==8:
		for i in range(8):molecules[i]=maxi(0,int(stored[i]))
	fructose_units=clampi(int(saved.get("fructose_units",0)),0,int(molecules[1]))
	fat_stock={"palmitic":0,"stearic":0,"oleic":0}
	var remaining=int(molecules[4])
	for id in Engineering.FATS:
		fat_stock[id]=clampi(int(saved.get("fat_stock",{}).get(id,0)),0,remaining)
		remaining-=int(fat_stock[id])
	fat_stock.palmitic+=remaining
	fat_source=str(saved.get("fat_source","palmitic"))
	if not Engineering.FATS.has(fat_source):fat_source="palmitic"
	bonds.fat_source=fat_source
	assembly=tissue.sanitize(saved.get("assembly",Tissue.default_config()))
	polymer_stock.clear()
	for i in Tissue.POLYMERS:
		var available=int(molecules[i])
		for key in saved.get("polymer_stock",{}):
			if tissue.valid_stock_key(i,key):
				var n=clampi(int(saved.polymer_stock[key]),0,available)
				polymer_stock[key]=n;available-=n
		if available>0:
			var key=tissue.material_key(i,Tissue.default_config())
			polymer_stock[key]=int(polymer_stock.get(key,0))+available
	sync_model()
	for key in saved.get("blueprints",{}):
		var b=saved.blueprints[key]
		if b is Dictionary and bonds.blueprint_plan(str(b.get("target","")),str(b.get("source","")),1,str(b.get("mode",""))).ok:blueprints[key]=b
	for j in saved.get("queue",[]):
		if j is Dictionary and production_queue.size()<12 and plan_blueprint(str(j.get("key","")),int(j.get("count",0))).ok:production_queue.append(j)
	for key in saved.get("records",{}):
		var r=saved.records[key];var parts=key.split("|")
		if parts.size()==3 and bonds.catalog.has(parts[0]) and (parts[1]=="" or bonds.catalog.has(parts[1])) and r is Dictionary and int(r.get("units",0))>0:
			production_records[key]=r
	for t in TASKS:
		if saved.get("milestones",{}).get(t[0],false):milestones[t[0]]=true
	for id in saved.get("small",{}):
		if bonds.catalog.has(id):small[id]=maxi(0,int(saved.small[id]))
	for id in saved.get("discovered",{}):
		if bonds.catalog.has(id) or id=="salt":discovered[id]=true
	for g in saved.get("unknown_graphs",[]):
		if g is Dictionary and bonds.analyze(g).ok:unknown_graphs.append(g)
	sugar_source="fructose" if saved.get("sugar_source","")=="fructose" else "glucose"
	var draft=saved.get("draft_mixture",[])
	if draft is Array and draft.size()==8:
		mixture=[]
		for x in draft:mixture.append(clampi(int(x),0,100))
	var flavor=saved.get("draft_flavor",[])
	if flavor is Array and flavor.size()==9:
		flavor_mix=[]
		for x in flavor:flavor_mix.append(clampi(int(x),0,3))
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



func open_modules():
	var c=dialog("分子组装 / 库存")
	wrap_label(c,"按所选链长及支链组装代表单元。先消耗小分子库存，缺少的才从元素构建。缩合回收水。",15)
	button(c,"调整聚合物与制造参数",open_structure_parameters)
	var r=row(c,6);label(r,"糖类单体",15)
	var choice=OptionButton.new();r.add_child(choice)
	choice.add_item("葡萄糖");choice.add_item("果糖");choice.select(0 if sugar_source=="glucose" else 1)
	choice.item_selected.connect(func(i):sugar_source="glucose" if i==0 else "fructose";save_state();open_modules();update_print_preview())
	var fat=row(c,6);label(fat,"脂质单体",15)
	var ft=OptionButton.new();fat.add_child(ft)
	var fat_ids=Engineering.FATS.keys()
	for id in fat_ids:ft.add_item(Engineering.FATS[id])
	ft.select(fat_ids.find(fat_source))
	ft.item_selected.connect(func(i):set_fat_source(fat_ids[i]);open_modules())
	var fat_labels:Array[String]=[]
	for id in fat_ids:fat_labels.append(Engineering.FATS[id]+" "+str(fat_stock[id]))
	wrap_label(c,"脂质独立库存："+" · ".join(fat_labels),14,MUTED)
	wrap_label(c,"淀粉和纤维只使用葡萄糖；α/β 连接是代表聚合模块。",14,MUTED)
	sync_model()
	for i in range(8):
		var p=panel(c);label(p,BondModel.MODULE_NAMES[i]+" · 库存 "+str(selected_stock(i)),16,ACCENT)
		if i in Tissue.POLYMERS:wrap_label(p,tissue.material_name(i,assembly)+" · "+tissue.topology_text(i,assembly),14,GOLD)
		var req=tissue.module_inputs(i,sugar_source)
		var parts:Array[String]=[]
		for id in req:parts.append(bonds.catalog[id].name+" ×"+str(req[id]))
		wrap_label(p," + ".join(parts)+(" → 回收水 ×"+str(tissue.module_water(i)) if tissue.module_water(i)>0 else ""),13)
		var rr=row(p,5);var n=SpinBox.new();n.min_value=1;n.max_value=100;n.value=1;rr.add_child(n)
		var preview=wrap_label(p,"",13,GOLD)
		var build=button(rr,"组装",func():
			var need=[0,0,0,0,0,0,0,0];need[i]=int(n.value)
			if build_modules(need):open_modules()
		)
		var refresh=func():
			var need=[0,0,0,0,0,0,0,0];need[i]=int(n.value)
			var plan=tissue.module_plan(need,small,sugar_source)
			preview.text="补足元素："+cost_text(plan.cost)
			build.disabled=not has_elements(plan.cost)
		n.value_changed.connect(func(_v):refresh.call());refresh.call()
	label(c,"所有已组装聚合物型号",18,ACCENT)
	for key in polymer_stock:
		if int(polymer_stock[key])>0:
			var parts=key.split(":");var kind=int(parts[0]);var text=BondModel.MODULE_NAMES[kind]+" · 链长 "+parts[1]
			if kind==2:text+=" · 支链 "+parts[2]
			wrap_label(c,text+" ×"+str(polymer_stock[key]),14)
	label(c,"小分子库存",18,ACCENT)
	for id in small:
		if int(small[id])>0:wrap_label(c,bonds.catalog.get(id,{"name":id}).name+" ×"+str(small[id]),14)
	wrap_label(c,"已研究骨架 %d/%d · 未知骨架记录 %d"%[discovered.size(),bonds.catalog.size()+1,unknown_graphs.size()],14)



func render_lab(center:VBoxContainer):
	var tabs=row(center,5)
	button(tabs,"组织打印",func():seasoning=false;lab_slots.clear();render(),true,not seasoning).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(tabs,"风味构建 / 调味",func():seasoning=true;lab_slots.clear();render(),true,seasoning).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(tabs,"分子工程",open_bond_editor).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if seasoning:
		render_seasoning(center);return
	var sc=scroll_col(center)
	label(sc,"分子 → 动态组织 → 食物打印",20,ACCENT)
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
	var tools=row(sc,5)
	button(tools,"分子组装",open_modules)
	button(tools,"生产蓝图",open_production)
	button(tools,"研究任务",open_research)
	sep(sc)
	value_labels.clear();molecule_bars.clear()
	for i in range(8):
		var r=row(sc,6)
		label(r,BondModel.MODULE_NAMES[i],15,INK).custom_minimum_size.x=128
		var slider=HSlider.new();slider.min_value=0;slider.max_value=100;slider.step=1;slider.value=mixture[i];slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL;r.add_child(slider)
		var amount=label(r,str(mixture[i]),14,GOLD);amount.custom_minimum_size.x=34;value_labels.append(amount)
		var stock=label(r,"",13,MUTED);stock.custom_minimum_size.x=82;molecule_bars.append(stock)
		slider.value_changed.connect(update_molecule.bind(i))
		slider.drag_ended.connect(func(_changed):save_state())
	mix_status=wrap_label(sc,"",14,GOLD)
	var r=row(sc,6)
	button(r,"制造参数",open_structure_parameters).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(r,"通用参数",func():set_assembly(Tissue.default_config())).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	structure_info=wrap_label(sc,"",14,GOLD)
	section_preview=SectionPreview.new();sc.add_child(section_preview)
	wrap_label(sc,"截面示意：红蛋白 · 黄脂质 · 白淀粉 · 绿纤维 · 深色孔隙",12,MUTED)
	var metrics=GridContainer.new();metrics.columns=2;sc.add_child(metrics)
	metric_labels.clear()
	for k in Tissue.METRICS:
		metric_labels[k]=label(metrics,"",14,INK);metric_labels[k].size_flags_horizontal=Control.SIZE_EXPAND_FILL
	r=row(sc,6);label(r,"风味分子",15,MUTED)
	button(r,"调整组合",open_flavor_editor)
	flavor_info=wrap_label(sc,"",14,GOLD)
	print_status=wrap_label(sc,"",16,ACCENT)

	var actions=row(center,6)
	build_button=button(actions,"1 · 批量组装缺少分子",build_missing,true,true);build_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	print_button=button(actions,"2 · 执行组织打印",execute_print,true,true);print_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	update_print_preview()
