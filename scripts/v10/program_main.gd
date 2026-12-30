extends "res://scripts/v09/machine_main.gd"
const Program=preload("res://scripts/v10/program_model.gd")
const ProgramMachine=preload("res://scripts/v10/program_machine.gd")
const ProgramEditor=preload("res://scripts/v10/program_editor.gd")
const SAVE_V10="user://food_alchemy_program_v10.json"
var interpreter=Program.new()
var program_records:Dictionary={}
var research_targets:Dictionary={}

func make_machine():return ProgramMachine.new()

func _ready():
	machine=make_machine()
	reset_programs()
	super._ready()

func reset_programs():
	blueprints=interpreter.starter()
	research_targets={"water":true}
	program_records.clear()

func version_label()->String:return "V0.10 分子程序"
func save_path()->String:return SAVE_V10
func save_version()->int:return 10
func quick_build_label()->String:return "1 · 档案快捷组装"
func can_delete_blueprint(key:String)->bool:return not interpreter.starter().has(key)
func production_intro()->String:return "生产蓝图保存已验证的原子操作，可在这里批量执行，也可在机器成键器中绑定。队列整批预检；前项产物可用于后项。"
func production_empty_hint()->String:return "在实验台从空白或已研究前体录制操作并保存程序。"
func researched_targets()->Array:return research_targets.keys()

func machine_context()->Dictionary:
	var c=super.machine_context()
	c.programs=blueprints.duplicate(true)
	return c

func sample_plan(source:String,ops:Array,n:int)->Dictionary:
	if source!="" and not research_targets.has(source):return {"ok":false,"reason":"先研究前体分子"}
	var p=interpreter.replay(source,ops)
	if not p.ok:return p
	return interpreter.plan({"target":p.target,"source":source,"ops":ops,"mode":"balanced"},n)

func run_sample(source:String,ops:Array,n:int)->bool:
	var p=sample_plan(source,ops,n)
	if not p.ok or not has_elements(p.cost):return false
	for id in p.consume:
		if int(small.get(id,0))<p.consume[id]:return false
	spend(p.cost)
	for id in p.consume:small[id]=int(small.get(id,0))-p.consume[id]
	for el in p.recovered:elements[el]=int(elements.get(el,0))+p.recovered[el]
	small[p.target]=int(small.get(p.target,0))+n
	discovered[p.target]=true;observe_molecule(p.target,n);save_state();return true

# Only an actual verified operation sequence can authorize a new production route.
func save_blueprint(_g:Dictionary,_source:String,_mode:String,_name:String="")->String:return ""

func save_program(source:String,ops:Array,mode:String,name:String="")->String:
	var p=sample_plan(source,ops,1)
	if not p.ok or mode not in ["balanced","fast","eco"]:return ""
	var key=interpreter.key_for(source,ops,mode)
	if not blueprints.has(key) and blueprints.size()>=90:return ""
	var title=name.strip_edges().substr(0,40)
	if title=="":title=bonds.catalog[p.target].name+" · "+("元素直构" if source=="" else bonds.catalog[source].name+" 前体")+" · "+mode_name(mode)+" · "+str(ops.size())+"步"
	blueprints[key]={"target":p.target,"source":source,"mode":mode,"name":title,"ops":ops.duplicate(true)}
	research_targets[p.target]=true;save_state();return key

func valid_saved_blueprint(b:Dictionary)->bool:return interpreter.plan(b).ok

func plan_blueprint(key:String,n:int)->Dictionary:
	if not blueprints.has(key):return {"ok":false,"reason":"程序已删除或尚未研究"}
	var b=blueprints[key]
	if not valid_saved_blueprint(b) or interpreter.key_for(b.source,b.ops,b.mode)!=key:return {"ok":false,"reason":"程序验证失败"}
	return interpreter.plan(b,n)

func add_program_record(key:String,n:int,energy:int,cycles:int,actions:int):
	var r=program_records.get(key,{"units":0,"energy":0,"cycles":0,"actions":actions})
	r.units=int(r.units)+n;r.energy=int(r.energy)+energy;r.cycles=int(r.cycles)+cycles
	program_records[key]=r

func execute_jobs(jobs:Array)->bool:
	if not super.execute_jobs(jobs):return false
	for j in jobs:
		var p=plan_blueprint(j.key,int(j.count))
		add_program_record(j.key,p.n,p.energy,p.cycles,p.actions)
	save_state();return true

func record_machine_program(d:Dictionary,r:Dictionary,runs:int):
	if not r.has("target"):return
	milestones.blueprint=true
	if r.source!="":milestones.precursor=true
	add_program_record(d.setting,runs,int(r.energy)*runs,int(r.duration)*runs,int(r.actions))

func extend_save(saved:Dictionary):
	saved.research_targets=research_targets;saved.program_records=program_records

func restore_extra(saved:Dictionary):
	# Reverify instructions and content-derived IDs on load; never trust saved costs.
	for key in blueprints.keys():
		var b=blueprints[key]
		if not valid_saved_blueprint(b) or interpreter.key_for(b.source,b.ops,b.mode)!=key:blueprints.erase(key)
		else:research_targets[b.target]=true
	# Research survives deleting a blueprint. Only catalog identities are persisted.
	for id in saved.get("research_targets",{}):
		if bonds.catalog.has(id):research_targets[id]=true
	for key in saved.get("program_records",{}):
		var r=saved.program_records[key]
		if r is Dictionary and int(r.get("units",0))>0 and int(r.get("actions",0))>0:program_records[key]=r

func reset_progress():
	program_records.clear();research_targets.clear()
	super.reset_progress()
	reset_programs();save_state()

func confirm_reset():
	var d=ConfirmationDialog.new();d.title="重置分子程序";d.dialog_text="清空 V0.10 研究、程序、布局、库存和料理进度？保留教学水程序；旧版本不受影响。";add_child(d)
	d.confirmed.connect(func():reset_progress();d.queue_free());d.canceled.connect(d.queue_free);d.popup_centered()

func open_bond_editor():
	var c=dialog("分子工程实验台 · 程序录制")
	var editor=ProgramEditor.new();c.add_child(editor);editor.setup(self)

func open_program_dialog(source:String,ops:Array):
	var p=sample_plan(source,ops,1)
	if not p.ok:return
	var c=dialog("验证并保存生产程序")
	label(c,bonds.catalog[p.target].name+" · "+bonds.formula(bonds.molecule_cost(p.target)),20,ACCENT)
	wrap_label(c,"保存后解锁该分子的工程研究；自由生产成键器只能绑定已验证的程序。保存本身不制造原料。",14)
	var modes=["balanced","fast","eco"];var mode=OptionButton.new();c.add_child(mode)
	for m in modes:mode.add_item(mode_name(m))
	var name=LineEdit.new();name.placeholder_text="程序名称（可选）";name.max_length=40;c.add_child(name)
	var info=wrap_label(c,"",14,GOLD)
	var refresh=func():info.text=plan_text(interpreter.plan({"target":p.target,"source":source,"mode":modes[mode.selected],"ops":ops}))
	mode.item_selected.connect(func(_i):refresh.call());refresh.call()
	button(c,"验证并保存",func():
		var key=save_program(source,ops,modes[mode.selected],name.text)
		if key!="":after_program_saved(key)
		else:info.text="保存失败：程序无效或已达上限。"
	)

func after_program_saved(_key:String):open_production()

func open_research():
	var c=dialog("分子研发 · 程序优化")
	label(c,"已研究分子 %d / %d"%[research_targets.size(),bonds.catalog.size()],18,ACCENT)
	for id in ["water","glycine","glucose","fructose","glycerol","oleic"]:
		if not bonds.catalog.has(id):continue
		wrap_label(c,("✓ " if research_targets.has(id) else "○ ")+bonds.catalog[id].name+" · "+bonds.formula(bonds.molecule_cost(id)),14)
	wrap_label(c,"进阶：先研究葡萄糖，再使用已研究葡萄糖作为起点，通过断键和成键构建果糖程序；比较直接构建与前体重组的代价。",14,GOLD)
	sep(c);label(c,"程序效率 · 按程序分别记录",18,ACCENT)
	for key in blueprints:
		var b=blueprints[key];var p=plan_blueprint(key,1)
		if not p.ok:continue
		var r=program_records.get(key,{})
		var box=panel(c);label(box,b.name,16,ACCENT)
		wrap_label(box,"%s · %d步 · 预计能耗%d / 周期%d\n%s"%[bonds.catalog[p.target].name,p.actions,p.energy,p.cycles,"尚未生产" if r.is_empty() else "已生产%d份 · 平均能耗%.1f / 周期%.1f"%[r.units,float(r.energy)/r.units,float(r.cycles)/r.units]],14)
	sep(c);label(c,"原工程任务",18,ACCENT)
	for t in TASKS:wrap_label(c,("✓ " if milestones.has(t[0]) else "○ ")+t[1]+" · "+t[2],14)
	button(c,"返回生产程序",open_production)

func open_help():
	var c=dialog("V0.10 分子程序手册")
	for line in ["实验台从空白或已研究前体开始；添加、删除、替换、断键或调整键级形成实际操作记录。中间可有断开的片段，但不允许超过简化化合价；终点必须匹配研究库。撤销与重做同步更改操作序列。","只读参考用于观察，不能自动生成程序。验证并保存解锁该分子的研发记录；程序由确定的起点和操作序列构成。试制、生产队列和成键器均按程序的元素及前体消耗结算。","机器成键器只列出已验证程序，逐份投入并按程序长度和模式计时、计能。多余元素随产物输出，可用分离器回收。教学水程序预置。","档案快捷组装、盐类离子计数与旧料理任务保留，方便完成全球料理档案；快捷组装不授予程序研发解锁。真实化学反应条件、食品安全和合成可行性不由本游戏推断。"]:wrap_label(c,line,16,INK)
