extends "res://scripts/v06/bond_main.gd"
const Engineering=preload("res://scripts/v07/engineering_model.gd")
const EngineeringEditor=preload("res://scripts/v07/engineering_editor.gd")
const SAVE_V7="user://food_alchemy_engineering_v07.json"
const TASKS=[
	["polyol","多羟基研究","构建含至少3个非羧酸羟基的已知骨架"],
	["amino","氨基酸研究","构建含氨基和羧基的已知骨架"],
	["unsaturated","不饱和脂质研究","构建含碳碳双键且碳链至少12的脂肪酸"],
	["blueprint","自动化启动","保存并执行生产蓝图"],
	["precursor","前体利用","执行一次前体重组蓝图"],
	["batch","批量生产","一次生产至少10份"],
	["queue","工程流水线","连续执行至少两项蓝图生产"]]
var blueprints:Dictionary={}
var production_queue:Array=[]
var production_records:Dictionary={}
var milestones:Dictionary={}
var fat_stock:Dictionary={"palmitic":0,"stearic":0,"oleic":0}
var fat_source:String="palmitic"

func _ready():
	bonds=Engineering.new()
	super._ready()

func version_label()->String:return "V0.7 分子工程"

func set_fat_source(id:String):
	if Engineering.FATS.has(id):
		fat_source=id;bonds.fat_source=id;update_print_preview();save_state()

func deficits()->Array:
	var need=super.deficits()
	need[4]=maxi(0,int(mixture[4])-int(fat_stock.get(fat_source,0)))
	return need

func build_modules(need:Array)->bool:
	if need.size()!=8 or chemistry.total(need)<=0:return false
	for n in need:
		if n<0 or int(n)!=n:return false
	bonds.fat_source=fat_source
	var p=bonds.module_plan(need,small,sugar_source)
	if not has_elements(p.cost):return false
	apply_reservation(p)
	for i in range(8):molecules[i]+=int(p.output[i])
	if sugar_source=="fructose":fructose_units+=int(p.output[1])
	fat_stock[fat_source]=int(fat_stock.get(fat_source,0))+int(p.output[4])
	message="组装完成 · 回收水分 %d U"%p.water
	save_state();update_print_preview();return true

func matching_sample()->String:
	if fat_source!="palmitic" and mixture[4]>0:return ""
	return super.matching_sample()

func execute_print()->bool:
	if not can_print():return false
	var id=matching_sample()
	if id=="":
		var fat=fat_source if mixture[4]>0 else "palmitic"
		id="syn_"+JSON.stringify([normalized(mixture),structure_index,normalized(effective_params()),normalized(flavor_mix),sugar_source if mixture[1]>0 else "glucose",fat]).sha256_text().substr(0,16)
		if not data.items.has(id):
			var m=chemistry.make_custom(id,mixture,structure_index,profile_aroma(),"","原始",effective_params())
			m.molecular_profile.flavor_mix=flavor_mix.duplicate()
			m.molecular_profile.sugar_source=sugar_source if mixture[1]>0 else "glucose"
			m.molecular_profile.fat_source=fat
			var f:Dictionary=m.flavors
			for i in range(9):
				var key=["uma","aro","sal","sou","swe","sou","aro","aro","aro"][i]
				if int(flavor_mix[i])>0:f[key]=maxi(int(f.get(key,0)),1)
			# A bounded, intentional game modifier, not a real food property prediction.
			var adjustment=fat_firmness_delta(fat,mixture[4])
			m.profile.firmness=clampi(int(m.profile.firmness)+adjustment,0,100)
			m.molecular_profile.fat_firmness_delta=adjustment
			if adjustment<=-3:m.texture="顺滑"
			elif adjustment>=3:m.texture="紧密"
			chemistry.register_custom(m)
	apply_reservation(bonds.flavor_plan(flavor_mix,int(mixture[7]),small))
	for i in range(8):molecules[i]-=int(mixture[i])
	if sugar_source=="fructose":fructose_units-=int(mixture[1])
	fat_stock[fat_source]=int(fat_stock.get(fat_source,0))-int(mixture[4])
	var first=not data.known.has(id)
	add_item(id);remember(id)
	message=("首次发现：" if first else "打印成功：")+data.items[id].name
	save_state();render();return true

func fat_firmness_delta(id:String,units:int)->int:
	var base=bonds.describe(bonds.catalog.palmitic.graph).properties.flow
	var flow=bonds.describe(bonds.catalog[id].graph).properties.flow
	return roundi((base-flow)*float(units)/100.0)

func load_profile(id:String):
	fat_source="palmitic";bonds.fat_source=fat_source
	super.load_profile(id)

func load_custom(id:String):
	fat_source=data.items[id].molecular_profile.get("fat_source","palmitic")
	if not Engineering.FATS.has(fat_source):fat_source="palmitic"
	bonds.fat_source=fat_source
	super.load_custom(id)

func plan_for(ids:Array,op:String,e:int,c:int,h:int)->Dictionary:
	var p=super.plan_for(ids,op,e,c,h)
	if p.ok and p.has("item"):
		var mp=data.items[ids[0]].get("molecular_profile",{})
		if mp.has("fat_source"):
			var m=p.item;var fat=mp.fat_source
			var id="syn_"+JSON.stringify([m.id,fat]).sha256_text().substr(0,16)
			m.id=id;m.base_id=id;p.primary=id;p.outputs={id:1};m.molecular_profile.fat_source=fat
			var adjustment=fat_firmness_delta(fat,m.molecular_profile.molecules[4])
			m.molecular_profile.fat_firmness_delta=adjustment
			m.profile.firmness=clampi(int(m.profile.firmness)+adjustment,0,100)
	return p

func item_detail(id:String)->String:
	var detail=super.item_detail(id)
	var p=data.items[id].get("molecular_profile",{})
	if p.has("fat_source") and int(p.molecules[4])>0:detail+="\n脂质单体："+Engineering.FATS.get(p.fat_source,p.fat_source)+" · 紧实度修正 "+str(p.get("fat_firmness_delta",0))
	return detail

func update_print_preview():
	super.update_print_preview()
	if not is_instance_valid(print_status):return
	if molecule_bars.size()>4 and is_instance_valid(molecule_bars[4]):molecule_bars[4].text="库存 "+str(fat_stock.get(fat_source,0))
	mix_status.text+="\n脂质单体："+Engineering.FATS[fat_source]+" · 紧实度修正 "+str(fat_firmness_delta(fat_source,int(mixture[4])))

func observe_molecule(id:String,n:int):
	if not bonds.catalog.has(id):return
	var p=bonds.describe(bonds.catalog[id].graph);var g=p.groups
	if g.hydroxyl>=3:milestones.polyol=true
	if g.amino>0 and g.carboxyl>0:milestones.amino=true
	if g.alkene>0 and g.carboxyl>0 and p.chain>=12:milestones.unsaturated=true
	if n>=10:milestones.batch=true

func construct_graph(g:Dictionary,n:int)->bool:
	if not super.construct_graph(g,n):return false
	var id=bonds.identify(g)
	if id!="":observe_molecule(id,n)
	save_state();return true

func save_blueprint(g:Dictionary,source:String,mode:String,name:String="")->String:
	var id=bonds.identify(g)
	if id=="":return ""
	var p=bonds.blueprint_plan(id,source,1,mode)
	if not p.ok:return ""
	var key="bp_"+(id+"|"+source+"|"+mode).sha256_text().substr(0,14)
	if not blueprints.has(key) and blueprints.size()>=90:return ""
	var title=name.strip_edges().substr(0,40)
	if title=="":title=bonds.catalog[id].name+" · "+("元素直构" if source=="" else bonds.catalog[source].name+"前体")+" · "+mode_name(mode)
	blueprints[key]={"target":id,"source":source,"mode":mode,"name":title}
	save_state();return key

func mode_name(mode:String)->String:return {"fast":"高速","eco":"节能","balanced":"均衡"}.get(mode,mode)

func plan_blueprint(key:String,n:int)->Dictionary:
	if not blueprints.has(key):return {"ok":false,"reason":"蓝图不存在"}
	var b=blueprints[key]
	return bonds.blueprint_plan(b.target,b.source,n,b.mode)

func plan_jobs(jobs:Array)->Dictionary:
	if jobs.is_empty() or jobs.size()>12:return {"ok":false,"reason":"请加入1–12项生产任务"}
	var e=elements.duplicate();var s=small.duplicate();var plans=[];var energy=0;var cycles=0
	for job in jobs:
		var p=plan_blueprint(str(job.get("key","")),int(job.get("count",0)))
		if not p.ok:return p
		for id in p.consume:
			if int(s.get(id,0))<int(p.consume[id]):return {"ok":false,"reason":"前体库存不足："+bonds.catalog[id].name}
		for el in p.cost:
			if int(e.get(el,0))<int(p.cost[el]):return {"ok":false,"reason":"元素不足："+el}
		for id in p.consume:s[id]=int(s.get(id,0))-int(p.consume[id])
		for el in p.cost:e[el]=int(e.get(el,0))-int(p.cost[el])
		for el in p.recovered:e[el]=int(e.get(el,0))+int(p.recovered[el])
		s[p.target]=int(s.get(p.target,0))+p.n
		energy+=p.energy;cycles+=p.cycles;plans.append(p)
	return {"ok":true,"elements":e,"small":s,"plans":plans,"energy":energy,"cycles":cycles}

func execute_jobs(jobs:Array)->bool:
	var trial=plan_jobs(jobs)
	if not trial.ok:message=trial.reason;return false
	elements=trial.elements;small=trial.small
	for p in trial.plans:
		discovered[p.target]=true;observe_molecule(p.target,p.n)
		milestones.blueprint=true
		if p.source!="":milestones.precursor=true
		var key=p.target+"|"+p.source+"|"+p.mode
		var r:Dictionary=production_records.get(key,{"units":0,"runs":0,"energy":0,"cycles":0,"fresh_atoms":0,"precursors":0})
		r.units=int(r.units)+p.n;r.runs=int(r.runs)+1;r.energy=int(r.energy)+p.energy;r.cycles=int(r.cycles)+p.cycles
		for el in p.cost:r.fresh_atoms=int(r.fresh_atoms)+int(p.cost[el])
		if p.source!="":r.precursors=int(r.precursors)+p.n
		production_records[key]=r
	if jobs.size()>=2:milestones.queue=true
	message="生产完成 · 能耗 %d · 周期 %d（虚构单位）"%[trial.energy,trial.cycles]
	save_state();update_print_preview();return true

func enqueue(key:String,n:int)->bool:
	if production_queue.size()>=12 or not plan_blueprint(key,n).ok:return false
	production_queue.append({"key":key,"count":n});save_state();return true

func execute_queue()->bool:
	if not execute_jobs(production_queue):return false
	production_queue.clear();save_state();return true

func open_bond_editor():
	var c=dialog("分子工程实验台")
	var editor=EngineeringEditor.new();c.add_child(editor);editor.setup(self)

func open_blueprint_dialog(g:Dictionary):
	var id=bonds.identify(g)
	if id=="":return
	var c=dialog("保存生产蓝图")
	label(c,bonds.catalog[id].name+" · "+bonds.formula(bonds.molecule_cost(id)),20,ACCENT)
	wrap_label(c,"选择元素直构或已兼容的前体骨架。重组是虚构打印机操作，实际化学反应不由此推断。",14)
	var sources=[""];sources.append_array(bonds.precursors(id))
	var source=OptionButton.new();c.add_child(source);source.add_item("元素直构")
	for x in sources.slice(1):source.add_item(bonds.catalog[x].name+" 前体")
	var modes=["balanced","fast","eco"]
	var mode=OptionButton.new();c.add_child(mode)
	for x in modes:mode.add_item(mode_name(x))
	var name=LineEdit.new();name.placeholder_text="蓝图名称（可选）";name.max_length=40;c.add_child(name)
	var info=wrap_label(c,"",15,GOLD)
	var refresh=func():
		var p=bonds.blueprint_plan(id,sources[source.selected],1,modes[mode.selected])
		info.text=plan_text(p)
	source.item_selected.connect(func(_i):refresh.call());mode.item_selected.connect(func(_i):refresh.call());refresh.call()
	button(c,"保存蓝图",func():
		if save_blueprint(g,sources[source.selected],modes[mode.selected],name.text)!="":open_production()
		else:info.text="无法保存蓝图：已达上限或参数无效。"
	)

func plan_text(p:Dictionary)->String:
	if not p.ok:return p.reason
	var input="元素 "+cost_text(p.cost)
	for id in p.consume:input+=" · 前体 "+bonds.catalog[id].name+" ×"+str(p.consume[id])
	return input+("\n回收元素："+cost_text(p.recovered) if not p.recovered.is_empty() else "")+"\n能耗 %d · 周期 %d · 每份构建操作 %d\n%s"%[p.energy,p.cycles,p.actions," → ".join(p.steps)]

func can_delete_blueprint(_key:String)->bool:return true
func production_intro()->String:return "蓝图可重复运行。队列按顺序执行，前项产物可供后项使用；整批预检失败不会扣料。能耗和周期仅用于效率比较，不要求实时等待。"
func production_empty_hint()->String:return "先在实验台绘制或载入已知骨架，再保存蓝图。"

func open_production():
	var c=dialog("自动生产 · 蓝图与队列")
	wrap_label(c,production_intro(),15)
	var nav=row(c,5)
	button(nav,"分子实验台",open_bond_editor);button(nav,"研究任务 / 效率",open_research)
	label(c,"生产蓝图 %d"%blueprints.size(),18,ACCENT)
	if blueprints.is_empty():wrap_label(c,production_empty_hint(),14,MUTED)
	for key in blueprints:
		var b=blueprints[key];var p=panel(c)
		label(p,b.name,16,ACCENT)
		var r=row(p,5);label(r,"数量",14)
		var n=SpinBox.new();n.min_value=1;n.max_value=100;n.value=1;r.add_child(n)
		var preview=wrap_label(p,"",14,GOLD)
		var run=button(r,"生产",func():
			if execute_jobs([{"key":key,"count":int(n.value)}]):open_production()
		)
		var add=button(r,"加入队列",func():
			if enqueue(key,int(n.value)):open_production()
		)
		var delete_button=button(r,"删除蓝图",func():
			blueprints.erase(key)
			for j in range(production_queue.size()-1,-1,-1):
				if production_queue[j].key==key:production_queue.remove_at(j)
			save_state();open_production()
		)
		delete_button.disabled=not can_delete_blueprint(key)
		var refresh=func():
			var plan=plan_blueprint(key,int(n.value))
			var trial=plan_jobs([{"key":key,"count":int(n.value)}])
			preview.text=plan_text(plan)+("" if trial.ok else "\n"+trial.reason);run.disabled=not trial.ok;add.disabled=production_queue.size()>=12
		n.value_changed.connect(func(_v):refresh.call());refresh.call()
	sep(c);label(c,"生产队列 %d/12"%production_queue.size(),18,ACCENT)
	for i in range(production_queue.size()):
		var j=production_queue[i];var r=row(c,5)
		wrap_label(r,"%d. %s ×%d"%[i+1,blueprints[j.key].name,j.count],14).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		button(r,"↑",func():production_queue[i]=production_queue[i-1];production_queue[i-1]=j;save_state();open_production(),i>0)
		button(r,"移除",func():production_queue.remove_at(i);save_state();open_production())
	var trial=plan_jobs(production_queue)
	wrap_label(c,"整批能耗 %d · 周期 %d"%[trial.energy,trial.cycles] if trial.ok else trial.reason,15,GOLD)
	button(c,"运行队列",func():if execute_queue():open_production(),trial.ok,true)
	button(c,"清空队列",func():production_queue.clear();save_state();open_production(),not production_queue.is_empty())

func open_research():
	var c=dialog("分子研究档案与工程效率")
	label(c,"研究进度 %d/%d"%[milestones.size(),TASKS.size()],18,ACCENT)
	for t in TASKS:
		wrap_label(c,("✓ " if milestones.has(t[0]) else "○ ")+t[1]+" · "+t[2],15,ACCENT if milestones.has(t[0]) else MUTED)
	sep(c);label(c,"生产效率记录",18,ACCENT)
	wrap_label(c,"按相同产物比较每份平均能耗、周期和新投入原子。前体单独记账，不把已有前体当作免费的元素。",14)
	for key in production_records:
		var r=production_records[key];var parts=key.split("|")
		var p=panel(c);label(p,bonds.catalog[parts[0]].name+" · "+mode_name(parts[2]),16,ACCENT)
		var src="元素直构" if parts[1]=="" else bonds.catalog[parts[1]].name+" 前体"
		wrap_label(p,"%s · 已生产 %d · 运行 %d 次\n每份新元素 %.1f · 前体 %.1f · 能耗 %.1f · 周期 %.1f"%[src,r.units,r.runs,float(r.fresh_atoms)/r.units,float(r.precursors)/r.units,float(r.energy)/r.units,float(r.cycles)/r.units],14)
	button(c,"返回生产",open_production)

func open_help():
	var c=dialog("V0.7 分子工程手册")
	for line in ["在实验台编辑骨架并观察官能团、碳骨架长度和动态属性；这些数值为游戏倾向而非真实物性。","蓝图可从任一已识别骨架保存，选择元素直构或兼容前体，并选择高速、均衡、节能方案。队列依序预检再执行，库存不足整批不会扣料。","脂质模块可选择16:0、18:0或18:1代表脂肪酸，独立库存与打印样品，影响模拟紧实度。其余食材沿用组织打印系统。","研究任务不阻塞料理流程，旧参考样本仍可快速打印。未知骨架仅用于研究。","本模型不模拟完整立体化学、真实反应条件、食品安全或定量物性。V0.7 存档与旧版独立。"]:wrap_label(c,line,16,INK)

func confirm_reset():
	var d=ConfirmationDialog.new();d.title="重置分子工程";d.dialog_text="清空 V0.7 库存、蓝图、研究和料理进度？旧版不受影响。";add_child(d)
	d.confirmed.connect(func():reset_progress();d.queue_free());d.canceled.connect(d.queue_free);d.popup_centered()

func reset_progress():
	blueprints.clear();production_queue.clear();production_records.clear();milestones.clear()
	fat_stock={"palmitic":0,"stearic":0,"oleic":0};fat_source="palmitic";bonds.fat_source=fat_source
	super.reset_progress()

func save_state():
	var f=FileAccess.open(SAVE_V7,FileAccess.WRITE)
	if f:f.store_string(JSON.stringify({"version":7,"elements":elements,"molecules":molecules,"small":small,"discovered":discovered,"unknown_graphs":unknown_graphs,"sugar_source":sugar_source,"fructose_units":fructose_units,"fat_stock":fat_stock,"fat_source":fat_source,"blueprints":blueprints,"queue":production_queue,"records":production_records,"milestones":milestones,"custom":chemistry.custom,"inv":inv,"completed":completed,"best":best,"hints":hints,"experiments":experiments,"archive":archive_index,"known":data.known.keys()}))

func load_state():
	if not FileAccess.file_exists(SAVE_V7):return
	var f=FileAccess.open(SAVE_V7,FileAccess.READ)
	if not f:return
	var saved=JSON.parse_string(f.get_as_text())
	if not saved is Dictionary or saved.get("version",0)!=7:return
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
	wrap_label(c,"以实际分子骨架为原料，组装代表单元。优先消耗手工构建的分子，缺少的才自动从元素构建。缩合回收水。",15)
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
	wrap_label(c,"淀粉和纤维只使用葡萄糖；α/β 连接是聚合物模块，简化立体化学。",14,MUTED)
	for i in range(8):
		var p=panel(c);label(p,BondModel.MODULE_NAMES[i]+" · 库存 "+str(fat_stock[fat_source] if i==4 else molecules[i]),16,ACCENT)
		var req=bonds.module_inputs(i,sugar_source)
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


func render_lab(center:VBoxContainer):
	var tabs=row(center,5)
	button(tabs,"分子打印",func():seasoning=false;lab_slots.clear();render(),true,not seasoning).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(tabs,"风味构建 / 调味",func():seasoning=true;lab_slots.clear();render(),true,seasoning).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(tabs,"分子工程",open_bond_editor).size_flags_horizontal=Control.SIZE_EXPAND_FILL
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
