extends "res://scripts/v08/tissue_main.gd"
const Machine=preload("res://scripts/v09/machine_model.gd")
const MachineEditor=preload("res://scripts/v09/machine_editor.gd")
const SAVE_V9="user://food_alchemy_machine_v09.json"
var machine=Machine.new()
var machine_layouts:Dictionary={}
var machine_records:Dictionary={}
var machine_lesson:String="water"

func version_label()->String:return "V0.9 炼金机器"

func machine_context()->Dictionary:
	var d=get_tissue()
	var valid=valid_flavor() and chemistry.valid(mixture,d.structure,profile_aroma())
	var fat=fat_source if mixture[4]>0 else "palmitic"
	var sugar=sugar_source if mixture[1]>0 else "glucose"
	var id=matching_sample() if valid else ""
	if valid and id=="":
		id="syn_"+JSON.stringify([normalized(mixture),normalized(flavor_mix),sugar,fat,tissue.signature(mixture,assembly)]).sha256_text().substr(0,16)
	return {"assembly":tissue.sanitize(assembly),"sugar":sugar_source,"fat":fat_source,"mixture":normalized(mixture),"flavor":normalized(flavor_mix),"food":id,"food_valid":valid,"food_name":data.items[id].name if valid and data.items.has(id) and data.known.has(id) else ("当前组织："+d.name if valid else "无有效打印草稿")}

func machine_supply()->Dictionary:
	var stock={}
	for e in elements:
		if int(elements[e])>0:stock["e:"+e]=int(elements[e])
	for id in small:
		if int(small[id])>0:stock["m:"+id]=int(small[id])
	for i in [0,6,7]:
		if int(molecules[i])>0:stock["u:"+str(i)]=int(molecules[i])
	if int(molecules[1])-fructose_units>0:stock["u:1:glucose"]=int(molecules[1])-fructose_units
	if fructose_units>0:stock["u:1:fructose"]=fructose_units
	for id in fat_stock:
		if int(fat_stock[id])>0:stock["u:4:"+id]=int(fat_stock[id])
	for k in polymer_stock:
		if int(polymer_stock[k])>0:stock["u:"+k]=int(polymer_stock[k])
	return stock

func register_machine_food(ctx:Dictionary):
	var id=ctx.food
	if data.items.has(id):return
	var d=tissue.derive(ctx.mixture,ctx.assembly,ctx.fat)
	var a=maxi(0,bonds.flavor_index(ctx.flavor))
	var m=chemistry.make_custom(id,ctx.mixture,d.structure,a,"","原始",d.params)
	m.molecular_profile.flavor_mix=ctx.flavor.duplicate()
	m.molecular_profile.sugar_source=ctx.sugar if ctx.mixture[1]>0 else "glucose"
	attach_tissue(m,ctx.mixture,ctx.assembly,ctx.fat if ctx.mixture[4]>0 else "palmitic")
	for i in range(9):
		var k=["uma","aro","sal","sou","swe","sou","aro","aro","aro"][i]
		if int(ctx.flavor[i])>0:m.flavors[k]=maxi(int(m.flavors.get(k,0)),1)
	chemistry.register_custom(m)

func commit_machine(s:Dictionary)->bool:
	if s.is_empty() or s.get("committed",false) or s.output.is_empty():return false
	# Preview is a transaction against an exact snapshot. Changing stock or
	# manufacture parameters invalidates it; lesson supplies cannot be committed.
	if s.initial!=machine_supply() or s.context!=machine_context() or not s.goal.is_empty():
		message="库存或打印草稿已改变，请重新模拟。";return false
	var recovered=machine.recovery(s)
	# An unfinished food packet isn't a printed item. Reclaim its original
	# module and flavor inputs; only packets collected by a printer become food.
	var fkey="f:"+str(s.context.food)
	if recovered.has(fkey):
		var p=machine.recipe(machine.device("tissue"),s.context)
		if p.is_empty():return false
		machine.add_counts(recovered,p.req,int(recovered[fkey]));recovered.erase(fkey)
	var result=s.supply.duplicate()
	machine.add_counts(result,recovered)
	machine.add_counts(result,s.output)
	var new_elements={};var new_small={};var new_molecules=[0,0,0,0,0,0,0,0]
	var new_fats={"palmitic":0,"stearic":0,"oleic":0};var new_polymers={};var new_fructose=0;var foods=0
	for el in BondModel.ELEMENTS:new_elements[el]=0
	for k in result:
		var n=int(result[k])
		if n<0:return false
		if n==0:continue
		var parts=k.split(":")
		if parts.size()<2:return false
		match parts[0]:
			"e":
				if parts.size()!=2 or not new_elements.has(parts[1]):return false
				new_elements[parts[1]]=n
			"m":
				if parts.size()!=2 or (not bonds.catalog.has(parts[1]) and parts[1]!="salt"):return false
				new_small[parts[1]]=n
			"u":
				if not parts[1].is_valid_int():return false
				var i=int(parts[1])
				if i<0 or i>=8:return false
				if i==1:
					if parts.size()!=3 or not parts[2] in ["glucose","fructose"]:return false
					if parts[2]=="fructose":new_fructose=n
				elif i==4:
					if parts.size()!=3 or not new_fats.has(parts[2]):return false
					new_fats[parts[2]]=n
				elif i in Tissue.POLYMERS:
					var subtype=k.substr(2)
					if not tissue.valid_stock_key(i,subtype):return false
					new_polymers[subtype]=n
				elif parts.size()!=2:return false
				new_molecules[i]+=n
			"f":
				if k!=fkey or not s.context.food_valid:return false
				foods+=n
			_:return false
	# Commit only after every returned key is validated.
	elements=new_elements;small=new_small;molecules=new_molecules;fat_stock=new_fats;polymer_stock=new_polymers;fructose_units=new_fructose
	for k in small:discovered[k]=true
	for tile in s.layout:
		if s.layout[tile].type=="bond" and int(s.boxes[tile].runs)>0:
			var r=s.recipes.get(tile,{})
			for material in r.get("out",{}):
				if not material.begins_with("m:"):continue
				var target=material.substr(2)
				discovered[target]=true
				if bonds.catalog.has(target):observe_molecule(target,int(s.boxes[tile].runs))
				record_machine_program(s.layout[tile],r,int(s.boxes[tile].runs))
	if foods>0:
		register_machine_food(s.context)
		add_item(s.context.food,foods);remember(s.context.food)
	s.committed=true
	message="机器生产结算完成 · 打印食材 %d 份"%foods
	save_state();update_print_preview();return true

func record_machine_program(_device:Dictionary,_recipe:Dictionary,_runs:int):pass

func record_machine(id:String,m:Dictionary):
	if id=="factory" or not id in machine.lesson_ids():return
	var old=machine_records.get(id,{})
	machine_records[id]={"ticks":mini(int(old.get("ticks",m.ticks)),int(m.ticks)),"energy":mini(int(old.get("energy",m.energy)),int(m.energy)),"area":mini(int(old.get("area",m.area)),int(m.area)),"input":mini(int(old.get("input",m.input)),int(m.input))}
	save_state()

func make_machine_editor():return MachineEditor.new()
func machine_window_title()->String:return "炼金机器 · 工程工作台"

func open_machine():
	if is_instance_valid(popup):popup.hide();popup.queue_free()
	popup=AcceptDialog.new();popup.title=machine_window_title();popup.ok_button_text="关闭"
	popup.size=Vector2i(1170,730);add_child(popup)
	var sc=ScrollContainer.new();sc.custom_minimum_size=Vector2(1110,635);sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;popup.add_child(sc)
	var editor=make_machine_editor();editor.size_flags_horizontal=Control.SIZE_EXPAND_FILL;sc.add_child(editor)
	editor.setup(self)
	popup.popup_centered()
	var window=popup
	window.visibility_changed.connect(func():if is_instance_valid(window) and not window.visible and is_instance_valid(editor.timer):editor.timer.stop())

func open_help():
	var c=dialog("V0.9 炼金机器手册")
	for line in ["工程工作台使用10×10网格，点击空格布置、点击设备编辑，旋转调整主输出方向。传输、成键、解键、组装、分离、组织构建和入库均为独立设备。","输入端接收非输出侧的传输，分离器右侧输出选定物料，主端口输出剩余物料。每个周期先传输后加工，不会瞬间跨越多格。","单步观察或自动运行；连续3周期无移动会停止，120周期为单次上限。阻塞与错误配方只影响模拟，不扣真实资源。","四项教学使用独立物料，达标记录周期、能耗、占地与投入单位；自由生产使用真实库存和当前打印草稿的副本，确认生产才结算。未入库食材还原其组件。","保留分子实验台、蓝图、动态组织与原料理任务。此为虚构生产计数与调度模型，不模拟真实反应条件、食品安全或机械物理。"]:wrap_label(c,line,16,INK)

func confirm_reset():
	var d=ConfirmationDialog.new();d.title="重置炼金机器";d.dialog_text="清空 V0.9 布局、教学记录、库存与料理进度？旧版不受影响。";add_child(d)
	d.confirmed.connect(func():reset_progress();d.queue_free());d.canceled.connect(d.queue_free);d.popup_centered()

func reset_progress():
	machine_layouts.clear();machine_records.clear();machine_lesson="water"
	super.reset_progress()

func save_path()->String:return SAVE_V9
func save_version()->int:return 9
func extend_save(_saved:Dictionary):pass
func restore_extra(_saved:Dictionary):pass
func valid_saved_blueprint(b:Dictionary)->bool:return bonds.blueprint_plan(str(b.get("target","")),str(b.get("source","")),1,str(b.get("mode",""))).ok

func save_state():
	var f=FileAccess.open(save_path(),FileAccess.WRITE)
	var saved={"version":save_version(),"elements":elements,"molecules":molecules,"small":small,"discovered":discovered,"unknown_graphs":unknown_graphs,"sugar_source":sugar_source,"fructose_units":fructose_units,"fat_stock":fat_stock,"fat_source":fat_source,"assembly":assembly,"polymer_stock":polymer_stock,"draft_mixture":mixture,"draft_flavor":flavor_mix,"machine_layouts":machine_layouts,"machine_records":machine_records,"machine_lesson":machine_lesson,"blueprints":blueprints,"queue":production_queue,"records":production_records,"milestones":milestones,"custom":chemistry.custom,"inv":inv,"completed":completed,"best":best,"hints":hints,"experiments":experiments,"archive":archive_index,"known":data.known.keys()}
	extend_save(saved)
	if f:f.store_string(JSON.stringify(saved))

func load_state():
	prepare_references()
	if not FileAccess.file_exists(save_path()):return
	var f=FileAccess.open(save_path(),FileAccess.READ)
	if not f:return
	var saved=JSON.parse_string(f.get_as_text())
	if not saved is Dictionary or saved.get("version",0)!=save_version():return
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
	for id in machine.lesson_ids():
		if saved.get("machine_layouts",{}).has(id):
			machine_layouts[id]=machine.clean_layout(saved.machine_layouts[id])
		if saved.get("machine_records",{}).has(id):
			machine_records[id]=saved.machine_records[id]
	machine_lesson=str(saved.get("machine_lesson","water"))
	if not machine_lesson in machine.lesson_ids():machine_lesson="water"
	for key in saved.get("blueprints",{}):
		var b=saved.blueprints[key]
		if b is Dictionary and valid_saved_blueprint(b):blueprints[key]=b
	restore_extra(saved)
	for j in saved.get("queue",[]):
		if j is Dictionary and production_queue.size()<12 and plan_blueprint(str(j.get("key","")),int(j.get("count",0))).ok:production_queue.append(j)
	for key in saved.get("records",{}):
		var r=saved.records[key];var parts=key.split("|")
		if parts.size()==3 and bonds.catalog.has(parts[0]) and (parts[1]=="" or bonds.catalog.has(parts[1])) and r is Dictionary and int(r.get("units",0))>0:
			production_records[key]=r
	for t in TASKS:
		if saved.get("milestones",{}).get(t[0],false):milestones[t[0]]=true
	for id in saved.get("small",{}):
		if bonds.catalog.has(id) or id=="salt":small[id]=maxi(0,int(saved.small[id]))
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




func quick_build_label()->String:return "1 · 批量组装缺少分子"

func render_lab(center:VBoxContainer):
	var tabs=row(center,5)
	button(tabs,"组织打印",func():seasoning=false;lab_slots.clear();render(),true,not seasoning).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(tabs,"风味构建 / 调味",func():seasoning=true;lab_slots.clear();render(),true,seasoning).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(tabs,"分子工程",open_bond_editor).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if seasoning:
		render_seasoning(center);return
	var sc=scroll_col(center)
	label(sc,"分子 → 动态组织 → 食物打印",20,ACCENT)
	button(sc,machine_window_title(),open_machine,true,true)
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
	build_button=button(actions,quick_build_label(),build_missing,true,true);build_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	print_button=button(actions,"2 · 执行组织打印",execute_print,true,true);print_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	update_print_preview()
