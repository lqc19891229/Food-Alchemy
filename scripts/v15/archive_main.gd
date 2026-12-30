extends "res://scripts/v14/culinary_main.gd"
const Analysis=preload("res://scripts/v15/archive_analysis.gd")
const SAVE_V15="user://food_alchemy_archive_v15.json"
const ANALYSIS_QUOTAS={"water":3,"glycine":2,"glycerol":2,"glucose":1}
var analyzer=Analysis.new()
var evidence:Dictionary={}
var archive_open=true
var analysis_tab="recipe"
var analysis_buttons:Dictionary={}

func version_label()->String:return "V0.15 食品逆向工程"
func save_path()->String:return SAVE_V15
func save_version()->int:return 15
func campaign_targets()->Array:return ANALYSIS_QUOTAS.keys()
func quota(id:String)->int:return int(ANALYSIS_QUOTAS.get(id,0))

func load_state():
	# One-way migration. Never rewrite the V0.13/V0.14 file.
	if not FileAccess.file_exists(SAVE_V15) and FileAccess.file_exists(SAVE_V13):
		var f=FileAccess.open(SAVE_V13,FileAccess.READ)
		if f:
			var old=JSON.parse_string(f.get_as_text());f.close()
			if old is Dictionary and old.get("version",0)==13:
				old.version=15
				var dest=FileAccess.open(SAVE_V15,FileAccess.WRITE)
				if dest:dest.store_string(JSON.stringify(old));dest.close()
	super.load_state()

func extend_save(saved:Dictionary):
	super.extend_save(saved)
	saved.archive_evidence=evidence

func restore_extra(saved:Dictionary):
	super.restore_extra(saved)
	var raw=saved.get("archive_evidence",{})
	for a in research.archives:
		if saved.get("completed",{}).has(a.id):evidence[a.id]=analyzer.full()
		elif raw is Dictionary and raw.has(a.id):evidence[a.id]=analyzer.sanitize(raw[a.id])
	# An already researched glucose blueprint from an imported save is reusable.
	# Production still requires a new real factory commit if no credit was recorded.
	for key in blueprints:
		var b=blueprints[key]
		if b.target in campaign_targets() and b.source=="" and valid_saved_blueprint(b):verified[b.target]=true

func reset_progress():
	evidence.clear();archive_open=true;analysis_tab="recipe"
	super.reset_progress()

func current_evidence()->Dictionary:return analyzer.sanitize(evidence.get(current().id,{}))
func analyzed(key:String)->bool:return current_evidence().has(key)
func analysis_ready()->bool:return analyzer.complete(current_evidence()) or completed.has(current().id)
func target()->String:return analyzer.focus(current()) if analyzed("molecules") or completed.has(current().id) else ""
func stage()->String:
	if not analysis_ready():return "analysis"
	return super.stage()

func engineering_ready()->bool:return analysis_ready() and super.engineering_ready()

func guide()->Dictionary:
	if stage()=="analysis":
		return {"title":"分析 · "+current().name,"step":1,"hint":"解析历史记录与样品分析数据，建立复原目标。已完成 %d / %d 项。"%[analyzer.count(current_evidence()),Analysis.ORDER.size()],"action":"打开档案分析"}
	var g=super.guide()
	g.step=int(g.step)+1
	if target()!="" and stage()=="research":g.hint="分子分析指向%s（%s）。验证制造蓝图后交给工厂。"%[bonds.catalog[target()].name,Analysis.PURPOSE[target()]]
	if stage()=="factory":g.hint="本章分子生产：%d / %d U。运行生产线，再确认真实入库。"%[int(produced.get(target(),0)),quota(target())]
	return g

func guide_action():
	if stage()=="analysis":open_archive();return
	if stage() not in ["research","factory"]:archive_open=false
	super.guide_action()

func open_archive():
	archive_open=true;render()

func run_analysis(key:String)->bool:
	if key not in Analysis.ORDER or not unlocked(archive_index) or analyzed(key):return false
	var state=current_evidence();state[key]=true;evidence[current().id]=state
	analysis_tab=key;archive_open=true
	message="已解析："+Analysis.LABELS[key]+" · "+current().name
	if analysis_ready():message+=" · 复原目标已建立"
	save_state();render();return true

func analyze_remaining()->bool:
	# First archive teaches each source; later archives can recover all records in one action.
	if archive_index==0 or not unlocked(archive_index) or analysis_ready():return false
	evidence[current().id]=analyzer.full();analysis_tab="molecules";archive_open=true
	message="档案批量解析完成 · "+current().name
	save_state();render();return true

func choose_archive(i:int):
	if i<0 or i>=research.archives.size() or not unlocked(i):return
	archive_open=true;analysis_tab="recipe"
	super.choose_archive(i)

func workspace_navigation()->Array:return [["档案分析","archive"],["分子研发","molecule"],["炼金工厂","factory"],["组织打印","print"],["料理加工","culinary"]]
func workspace_nav_active(dest:String)->bool:
	if archive_open or not analysis_ready():return dest=="archive"
	return super.workspace_nav_active(dest)
func workspace_inventory_visible()->bool:
	return not archive_open and analysis_ready() and super.workspace_inventory_visible()

func navigate(dest:String):
	if dest=="archive":open_archive();return
	if not analysis_ready():
		message="先完成档案分析，确认本章的复原目标。";open_archive();return
	archive_open=false;super.navigate(dest)

func select_mode(m:String):
	if analysis_ready():archive_open=false
	super.select_mode(m)

func open_culinary(page:String):
	if not analysis_ready():open_archive();return
	archive_open=false;super.open_culinary(page)

func load_profile(id:String):
	if not analysis_ready():message="先解析档案，再载入参考样本。";open_archive();return
	archive_open=false;super.load_profile(id)

func load_custom(id:String):
	if not analysis_ready():open_archive();return
	archive_open=false;super.load_custom(id)

func open_bond_editor():
	if not analysis_ready():open_archive();return
	super.open_bond_editor()

func open_machine():
	if not analysis_ready():open_archive();return
	super.open_machine()

func render_workspace_center(center:VBoxContainer):
	if archive_open or not analysis_ready():render_analysis(center)
	else:super.render_workspace_center(center)

func render_archive_sidebar(parent:VBoxContainer):
	var g=guide()
	label(parent,"主线 %02d / %02d"%[archive_index+1,research.archives.size()],16,ACCENT)
	var total=7 if archive_index==0 else 4
	wrap_label(parent,("✓ " if stage()=="complete" else "%d/%d · "%[int(g.step),total])+g.title,16,GOLD)
	wrap_label(parent,g.hint,13,INK)
	button(parent,g.action,guide_action,true,true)
	sep(parent)
	label(parent,"饮食档案",18,ACCENT)
	var select=OptionButton.new();select.fit_to_longest_item=false;parent.add_child(select)
	for i in range(research.archives.size()):
		var a=research.archives[i]
		select.add_item(("✓ " if completed.has(a.id) else "◇ " if unlocked(i) else "· ")+a.name)
		select.set_item_disabled(i,not unlocked(i))
	select.select(archive_index);select.item_selected.connect(choose_archive)
	var body=scroll_col(parent)
	label(body,current().region,12,MUTED);label(body,current().name,22,INK)
	wrap_label(body,current().clue,14,INK)
	label(body,"信息解析 %d/%d"%[analyzer.count(current_evidence()),Analysis.ORDER.size()],14,ACCENT)
	for key in Analysis.ORDER:label(body,("✓ " if analyzed(key) else "· ")+Analysis.LABELS[key],13,ACCENT if analyzed(key) else MUTED)
	label(body,"最高复原度 %d%%"%int(best.get(current().id,0)),14,GOLD)
	button(parent,"查看档案分析",open_archive,true,archive_open)
	compact_button(parent,"实验库存",open_inventory)
	button(parent,"补充实验原料",refill.bind(true),true)

func extra_header_actions(head:Node):
	compact_button(head,"V0.16",func():save_state();get_tree().change_scene_to_file("res://scenes/basis_lab.tscn"))
	compact_button(head,"V0.14",func():save_state();get_tree().change_scene_to_file("res://scenes/culinary.tscn"))
	compact_button(head,"自由实验",func():save_state();get_tree().change_scene_to_file("res://scenes/workbench.tscn"))

func confirm_reset():
	var d=ConfirmationDialog.new();d.title="重置 V0.15";d.dialog_text="清空 V0.15 分析档案、主线、库存及程序？升级前的 V0.13 / V0.14 存档不会改变。";add_child(d)
	d.confirmed.connect(func():reset_progress();d.queue_free());d.canceled.connect(d.queue_free);d.popup_centered()

func render_analysis(center:VBoxContainer):
	var h=row(center,6);label(h,"食品逆向工程",22,ACCENT);space(h);label(h,current().code+" · "+current().name,16,GOLD)
	var split=row(center,10);split.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var sources=fit_column(split,220,0.65)
	label(sources,"信息源",18,INK)
	wrap_label(sources,"历史影像文字索引",13,ACCENT);wrap_label(sources,current().clue,14,INK)
	sep(sources)
	analysis_buttons={}
	for key in Analysis.ORDER:
		var mark="✓ " if analyzed(key) else "◇ "
		var b=button(sources,mark+Analysis.LABELS[key],func():analysis_tab=key;render(),true,analysis_tab==key)
		b.alignment=HORIZONTAL_ALIGNMENT_LEFT;analysis_buttons[key]=b
	var progress=ProgressBar.new();progress.max_value=Analysis.ORDER.size();progress.value=analyzer.count(current_evidence());progress.show_percentage=false;progress.custom_minimum_size.y=8;sources.add_child(progress)
	label(sources,"%d / %d 已解析"%[analyzer.count(current_evidence()),Analysis.ORDER.size()],13,MUTED)
	if archive_index>0 and not analysis_ready():button(sources,"批量解析剩余记录",analyze_remaining,true)
	var report_col=fit_column(split,320,1.6)
	label(report_col,Analysis.LABELS[analysis_tab],20,ACCENT)
	wrap_label(report_col,Analysis.SOURCES[analysis_tab],13,MUTED)
	sep(report_col)
	var report_body=scroll_col(report_col)
	if not analyzed(analysis_tab):
		wrap_label(report_body,"档案中保留了此类历史资料，尚未转化为可用的复原线索。",16,INK)
		wrap_label(report_body,"解析不消耗玩家的食材或元素，也不自动授予制造蓝图。",13,MUTED)
		button(report_body,"执行"+Analysis.LABELS[analysis_tab],run_analysis.bind(analysis_tab),true,true)
	else:
		match analysis_tab:
			"recipe":
				for line in analyzer.recipe_lines(current()):wrap_label(report_body,line,15,INK)
				for entry in analyzer.role_refs(current(),chemistry.profiles,data.items):
					var names=[]
					for id in entry.ids:names.append(data.items[id].name)
					wrap_label(report_body,entry.role+"：疑似 "+ " / ".join(names),14,GOLD)
				wrap_label(report_body,"残缺记录无法给出完整加工参数；通过实验决定。",13,MUTED)
			"composition":render_composition_evidence(report_body)
			"molecules":render_molecule_evidence(report_body)
			"structure":render_structure_evidence(report_body)
			"flavor":
				wrap_label(report_body,"历史感官记录 · 游戏强度单位（非测得的浓度）",13,MUTED)
				for k in current().flavor:
					var bounds=current().flavor[k]
					var r=row(report_body,8);label(r,Data.NAMES[k],16,INK);space(r)
					label(r,"避免" if bounds[1]==0 else "%d – %d U"%[bounds[0],bounds[1]],16,GOLD)
		var pos=Analysis.ORDER.find(analysis_tab)
		if pos<Analysis.ORDER.size()-1:
			var next=Analysis.ORDER[pos+1];button(report_body,"查看"+Analysis.LABELS[next],func():analysis_tab=next;render(),true)
	var bottom=row(center,8)
	wrap_label(bottom,"档案指标为游戏模拟数据，不是实际食品检测结果。",12,MUTED).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if analysis_ready():
		var g=guide()
		button(bottom,g.action,guide_action,true,true)
		compact_button(bottom,"进入打印",navigate.bind("print"))
	else:
		button(bottom,"继续主线 · 待解析",guide_action,false)

func render_composition_evidence(body:VBoxContainer):
	wrap_label(body,"代表食材或加工前体每 100 U 的成分区间，条形显示区间下限；不代表真实食品质量百分比。",13,MUTED)
	for rec in analyzer.composition(current(),chemistry.profiles,data.items):
		var card=panel(body)
		label(card,rec.role+" · "+(data.items[rec.id].name if analyzed("recipe") else "代表样本"),16,ACCENT)
		for band in rec.bands:
			var r=row(card,6);label(r,band.name,14,INK).custom_minimum_size.x=80
			var bar=ProgressBar.new();bar.max_value=100;bar.value=int(band.low);bar.show_percentage=false;bar.custom_minimum_size.y=9;bar.size_flags_horizontal=Control.SIZE_EXPAND_FILL;r.add_child(bar)
			label(r,band.band,13,GOLD)
		if analyzed("recipe") and analysis_ready():
			compact_button(card,"载入参考参数",load_profile.bind(rec.id))

func render_structure_evidence(body:VBoxContainer):
	for role in current().roles:
		var p=panel(body)
		label(p,role.name,17,ACCENT)
		wrap_label(p,"目标质感："+"/".join(role.textures)+" · 形态："+("未限定" if role.form=="" else role.form),15,INK)
		for id in role.ids:
			if chemistry.profiles.has(id):
				var ix=int(chemistry.profiles[id].structure)
				wrap_label(p,"原始样本的代表组织："+Tissue.STRUCTURE_NAMES[ix],13,MUTED)
				break
	wrap_label(body,"空间结构线索："+current().op+"。具体加工、配比和参数仍须实验。",15,GOLD)

func render_molecule_evidence(body:VBoxContainer):
	var candidates=analyzer.candidates(current(),chemistry.profiles,data.items,bonds)
	var focus=analyzer.focus(current())
	var p=panel(body)
	label(p,"本章工程重点 · "+bonds.catalog[focus].name,18,ACCENT)
	wrap_label(p,Analysis.PURPOSE[focus]+"；保留研究成果与入库记录，后续档案无需重复生产教学配额。",14,INK)
	var researched=verified.has(focus)
	var credited=int(produced.get(focus,0))
	label(p,("已验证" if researched else "待研发")+" · 真实入库 %d / %d U"%[credited,quota(focus)],14,GOLD)
	# Evidence is connected to the actual mainline, not a cosmetic checkbox.
	if analysis_ready() and not researched:button(p,"研发重点分子",guide_action,true,true)
	elif analysis_ready() and credited<quota(focus):button(p,"打开真实工厂",guide_action,true,true)
	wrap_label(body,"候选分子来自代表食材的基质与风味前体模型，不能证明真实样品含有游离单体。",13,MUTED)
	for id in candidates:
		var nm="盐类（离子材料）" if id=="salt" else bonds.catalog[id].name
		var f="" if id=="salt" else " · "+bonds.formula(bonds.molecule_cost(id))
		var r=row(body,6)
		wrap_label(r,nm+f+" · "+"/".join(candidates[id]),14,INK).size_flags_horizontal=Control.SIZE_EXPAND_FILL
		if id in MatrixModel.TARGETS:
			compact_button(r,"已研发" if research_targets.has(id) else "查看研发",open_evidence_molecule.bind(id),analysis_ready())
		else:label(r,"快捷材料模型",12,MUTED)
	if current().id=="mapo":wrap_label(body,"历史感官线索：辣椒素类、山椒素类是可能的麻辣相关分子；当前仍由既有风味材料抽象，尚无专用分子蓝图。",13,MUTED)

func open_evidence_molecule(id:String):
	if not analysis_ready() or id not in MatrixModel.TARGETS:return
	super.open_bond_editor()
	var editor=popup.get_child(0).get_child(0)
	editor.switch_target(id)

func open_help():
	var c=dialog("V0.15 食品逆向工程")
	for line in ["食品分析读取残存的历史档案数据，不是对玩家制作样品的实时仪器检测。先通过菜谱、成分、分子、组织和感官记录建立目标，再开展研发与真实工厂生产。","成分为游戏 U 区间，不能还原唯一配方；玩家可手工调整制造参数，也可载入既有参考样本。候选分子来自现有材料模型，不代表旧食物的真实完整分子谱。","水、甘氨酸、甘油和葡萄糖用于前四章真实研发与入库。之后优先复用已完成的教学生产记录，其他分子保留旧式快捷材料。可从候选表打开空间研发。","完成五项分析和当前工程目标后方可打印或试吃。新章可批量解析剩余记录；已复原档案自动视为已建立目标。","V0.15 首次载入时复制 V0.13/V0.14 存档；独立保存，旧版不变。"]:wrap_label(c,line,15,INK)
