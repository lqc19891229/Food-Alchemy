extends "res://scripts/v11/ui/workspace_main.gd"
const CampaignFactory=preload("res://scripts/v12/campaign_factory.gd")
const SAVE_V12="user://food_alchemy_campaign_v12.json"
# First three archives teach reusable production skills. Later archives are open puzzles.
const TARGETS=["water","glycine","glycerol"]
const QUOTAS={"water":3,"glycine":2,"glycerol":2}
var verified:Dictionary={}
var produced:Dictionary={}
var tutorial:Dictionary={}

func version_label()->String:return "V0.12 主线"
func save_path()->String:return SAVE_V12
func save_version()->int:return 12
func make_machine_editor():return CampaignFactory.new()
func target()->String:return TARGETS[archive_index] if archive_index<TARGETS.size() else ""
func campaign_targets()->Array:return TARGETS
func quota(id:String)->int:return int(QUOTAS.get(id,0))
func engineering_ready()->bool:
	var id=target()
	return id=="" or completed.has(current().id) or (verified.has(id) and int(produced.get(id,0))>=quota(id))

func stage()->String:
	if completed.has(current().id):return "complete"
	var id=target()
	if id!="":
		if not verified.has(id):return "research"
		if int(produced.get(id,0))<quota(id):return "factory"
	if archive_index==0:
		for k in ["print","process","season"]:
			if not tutorial.get(k,false):return k
	return "restore"

func guide()->Dictionary:
	var t=target()
	var name=bonds.catalog[t].name if t!="" else ""
	match stage():
		"research":
			var hint="从空白开始，添加一个 O，隐式 H 自动补足。验证后保存生产蓝图。" if t=="water" else "重置旧骨架，从空白按参考添加原子和键（H 自动补足），保存元素直构蓝图。"
			return {"title":"研发 · "+name,"step":1,"hint":hint,"action":"打开分子研发"}
		"factory":
			return {"title":"生产 · "+name,"step":2,"hint":"真实库存入库 %d / %d U。运行后点击确认生产入库；独立练习不计入主线。"%[int(produced.get(t,0)),quota(t)],"action":"打开真实工厂"}
		"print":return {"title":"打印 · 豆腐","step":3,"hint":"载入豆腐参考；补齐材料，再打印豆腐。已生产的水优先用于组装。","action":"载入豆腐参考"}
		"process":return {"title":"加工 · 豆腐丁","step":4,"hint":"库存选豆腐，选择切分工艺；使用标准参数完成反应。","action":"打开加工台"}
		"season":return {"title":"调味 · 麻辣风味","step":5,"hint":"先合成辣、麻、鲜，再将辣＋麻合为麻辣制剂。豆腐丁＋制剂＋辣，最后加鲜。","action":"打开调味台"}
		"restore":return {"title":"复原 · "+current().name,"step":6 if archive_index==0 else 3,"hint":"打印并加工所需食材；按档案线索装配，扫描达标后邀请试吃。","action":"打开料理装配"}
		_:return {"title":"档案复原完成","step":6 if archive_index==0 else 3,"hint":"已保存试吃结果。可继续下一档案，也能回到此档案自由实验。","action":"下一份档案" if archive_index+1<research.archives.size() else "查看收藏"}

func guide_action():
	match stage():
		"research":
			open_bond_editor()
		"factory":
			machine_lesson="factory";open_machine()
		"print":load_profile("b03_veg")
		"process":navigate("reaction")
		"season":navigate("season")
		"restore":navigate("assembly")
		"complete":
			if archive_index+1<research.archives.size() and unlocked(archive_index+1):choose_archive(archive_index+1)
			else:open_collection()

func open_bond_editor():
	var editor=WorkbenchMolecule.new()
	open_workbench("分子工程 · 程序工作台",editor)
	if stage()=="research":editor.show_reference(target())

func open_machine():
	if stage()=="factory":machine_lesson="factory"
	super.open_machine()

func extra_header_actions(head:Node):
	if save_version()==12:compact_button(head,"V0.13",func():save_state();get_tree().change_scene_to_file("res://scenes/reaction_matrix.tscn"))
	compact_button(head,"自由实验",func():save_state();get_tree().change_scene_to_file("res://scenes/workbench.tscn"))

func render_archive_sidebar(parent:VBoxContainer):
	var g=guide()
	var total=6 if archive_index==0 else (3 if target()!="" else 1)
	var step=int(g.step) if target()!="" else 1
	label(parent,"主线  %02d / %02d"%[archive_index+1,research.archives.size()],16,ACCENT)
	wrap_label(parent,("✓ " if stage()=="complete" else "%d/%d · "%[step,total])+g.title,16,GOLD)
	wrap_label(parent,g.hint,13,INK)
	compact_button(parent,g.action,guide_action,true,true)
	sep(parent)
	super.render_archive_sidebar(parent)

func after_program_saved(key:String):
	if stage()=="factory" and blueprints[key].target==target() and blueprints[key].source=="":
		open_machine()
	else:super.after_program_saved(key)

func save_program(source:String,ops:Array,mode:String,name:String="")->String:
	var key=super.save_program(source,ops,mode,name)
	if key!="" and source=="" and blueprints[key].target in campaign_targets():
		verified[blueprints[key].target]=true
		save_state();render()
	return key

# A feed-only template: player places a bond device and binds a researched program.
# H,C merge through a belt; O,N feed directly from the other two sides.
func guide_layout()->Dictionary:
	var id=target()
	if not verified.has(id):return {}
	var req=bonds.molecule_cost(id)
	var a={"5,4":machine.device("output")}
	if req.has("H"):a["2,4"]=machine.device("input",0,"e:H",int(req.H))
	if req.has("C"):a["3,3"]=machine.device("input",1,"e:C",int(req.C))
	if req.has("H") or req.has("C"):a["3,4"]=machine.device("belt",0)
	if req.has("O"):a["4,3"]=machine.device("input",1,"e:O",int(req.O))
	if req.has("N"):a["4,5"]=machine.device("input",3,"e:N",int(req.N))
	# Limit each feeder to the same batch count, preventing one species
	# from filling the shared belt before the other species arrives.
	for k in a:
		if a[k].type=="input":a[k].max_runs=quota(id)
	return a

func machine_context()->Dictionary:
	var ctx=super.machine_context()
	if not engineering_ready():
		ctx.food_valid=false;ctx.food="";ctx.food_name="先完成主线分子生产"
	return ctx

func commit_machine(s:Dictionary)->bool:
	var before=small.duplicate();var tofu=int(inv.get("b03_veg",0))
	if not super.commit_machine(s):return false
	for id in campaign_targets():
		if not verified.has(id):continue
		var runs=0
		for k in s.layout:
			if s.layout[k].type=="bond" and s.recipes.get(k,{}).get("target","")==id and s.recipes[k].get("source","")=="":
				runs+=int(s.boxes[k].runs)
		var n=mini(runs,mini(int(s.output.get("m:"+id,0)),maxi(0,int(small.get(id,0))-int(before.get(id,0)))))
		produced[id]=mini(quota(id),int(produced.get(id,0))+n)
	if int(inv.get("b03_veg",0))>tofu and archive_index==0:tutorial.print=true
	save_state();render();return true

func build_modules(need:Array)->bool:
	if not engineering_ready():message="请先完成主线研发与真实工厂入库。";return false
	return super.build_modules(need)

func can_print()->bool:return engineering_ready() and super.can_print()

func update_print_preview():
	super.update_print_preview()
	if not engineering_ready() and is_instance_valid(build_button) and is_instance_valid(print_button):
		build_button.disabled=true;print_button.disabled=true
		print_status.text="主线：先完成分子研发与真实生产。"

func execute_print()->bool:
	var id=matching_sample()
	if not super.execute_print():return false
	if archive_index==0 and id=="b03_veg":
		tutorial.print=true;save_state();render()
	return true

func execute_plan(op:String,e:int,c:int,h:int):
	var n=int(inv.get("cut_tofu",0))
	super.execute_plan(op,e,c,h)
	if archive_index==0 and tutorial.get("print",false) and int(inv.get("cut_tofu",0))>n:
		tutorial.process=true;save_state();render()

func do_synthesis():
	var eligible=lab_slots.has("cut_tofu") and tutorial.get("process",false) and archive_index==0
	var id=get_output();var n=int(inv.get(id,0))
	super.do_synthesis()
	if eligible and id!="" and int(inv.get(id,0))>n:
		tutorial.season=true;save_state();render()

func can_taste()->bool:return stage() in ["restore","complete"] and super.can_taste()

func taste_sample():
	if stage() not in ["restore","complete"]:
		message="先完成当前主线步骤："+guide().title;render();return
	super.taste_sample()

func extend_save(saved:Dictionary):
	super.extend_save(saved)
	saved.campaign={"verified":verified,"produced":produced,"tutorial":tutorial}

func restore_extra(saved:Dictionary):
	super.restore_extra(saved)
	var c=saved.get("campaign",{})
	for id in campaign_targets():
		if c.get("verified",{}).get(id,false):
			verified[id]=true
			produced[id]=clampi(int(c.get("produced",{}).get(id,0)),0,quota(id))
	for k in ["print","process","season"]:
		if c.get("tutorial",{}).get(k,false):tutorial[k]=true

func reset_progress():
	verified.clear();produced.clear();tutorial.clear()
	super.reset_progress()

func confirm_reset():
	var d=ConfirmationDialog.new();d.title="重置主线";d.dialog_text="清空 V0.12 主线、库存、程序和工厂布局？自由实验及旧版本存档不受影响。";add_child(d)
	d.confirmed.connect(func():reset_progress();d.queue_free());d.canceled.connect(d.queue_free);d.popup_centered()

func open_help():
	var c=dialog("V0.12 主线手册")
	for line in ["左侧主线卡片会显示下一步。所有工作台可查看；前三档案需要完成真实分子生产才可快捷组装与打印。","在分子研发中按参考绘制重原子和键，H 隐式补足。保存经验证的元素直构蓝图。仅试制不算完成研发。","真实工厂可载入主线供料模板；在空格布置成键器并绑定目标蓝图。模拟不扣库存，确认生产入库后才推进主线。教学关卡不会计入主线。","第一份档案还需要实际打印豆腐、切丁、调味，最后按档案线索装配和扫描，邀请试吃。无需每次重新研发同一分子。","第4份档案起自由选择路线。自由实验使用原 V0.11 独立存档，不能跳过主线。化学为简化游戏模型。"]:wrap_label(c,line,15,INK)
