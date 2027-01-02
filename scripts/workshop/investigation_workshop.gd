extends "res://scripts/workshop/pixel_workshop.gd"
const Evidence=preload("res://scripts/commissions/investigation_data.gd")
const InvestigationModel=preload("res://scripts/commissions/investigation_model.gd")
const SAVE_V22="user://food_alchemy_workshop_v22.json"
const PORTRAITS="res://assets/pixel/customers.png"
var questions_by_order:Dictionary={}
var experiments:Dictionary={}
var notebook_id:String=""
var compare_a:int=-1
var compare_b:int=-1

func new_workshop_model():return InvestigationModel.new()
func workshop_save_path()->String:return SAVE_V22
func workshop_save_version()->int:return 22
func workshop_version_label()->String:return "V0.22"
func workshop_migration_path()->String:
	return SAVE_V21 if FileAccess.file_exists(SAVE_V21) else super.workshop_migration_path()
func workshop_migration_version()->int:
	return 21 if FileAccess.file_exists(SAVE_V21) else super.workshop_migration_version()

func workshop_extra_state()->Dictionary:
	return {"questions":questions_by_order,"experiments":experiments}

func load_workshop_extra(s:Dictionary):
	questions_by_order=s.get("questions",{}).duplicate(true) if s.get("questions",{}) is Dictionary else {}
	experiments=s.get("experiments",{}).duplicate(true) if s.get("experiments",{}) is Dictionary else {}

func case_access(id:String)->bool:
	return not Evidence.dossier(id).is_empty() and (model.active_order==id or model.available(id) or model.delivered.has(id))

func asked(id:String)->Array:
	return questions_by_order.get(id,[])

func ask_customer(id:String,topic:int):
	if not case_access(id) or topic<0 or topic>=Evidence.QUESTIONS.size():return
	var known:Array=asked(id)
	if topic in known:return
	known.append(topic)
	questions_by_order[id]=known
	status="已记录顾客的新线索。"
	save_state()
	render()

func history(id:String)->Array:
	return experiments.get(id,[])

func open_notebook(id:String):
	if not case_access(id):return
	notebook_id=id
	compare_b=history(id).size()-1
	compare_a=maxi(0,compare_b-1) if compare_b>=0 else -1
	render()

func close_notebook():
	notebook_id=""
	render()

func render():
	if not notebook_id.is_empty():
		render_notebook()
		save_state()
	else:super.render()

func render_shop():
	super.render_shop()
	if viewing_atlas or scroll_views.size()<3:return
	var id:String=inspected
	if model.order_info(id).is_empty():
		id=model.active_order
	if id.is_empty():
		for o in model.orders():
			if model.available(o.id):
				id=o.id
				break
	if case_access(id):
		var right=scroll_views[2].get_child(0)
		var action=btn(right,"打开调查档案 / 实验笔记",open_notebook.bind(id))
		right.move_child(action,mini(3,right.get_child_count()-1))

func clues(parent:VBoxContainer,id:String):
	var c:Dictionary=Evidence.dossier(id)
	for i in range(Evidence.LABELS.size()):
		var block=PanelContainer.new()
		block.add_theme_stylebox_override("panel",panel_style(PIX_BG,PIX_BORDER,6,1))
		parent.add_child(block)
		var vb=box(block)
		make_label(vb,Evidence.LABELS[i],13,GOLD)
		make_label(vb,c.clues[i],14,INK)

func render_archive(parent:VBoxContainer):
	var id:String=model.active_order
	var o:Dictionary=model.order_info(id)
	make_label(parent,"当前私人委托",15,GOLD)
	make_label(parent,o.get("title",""),20)
	picture(parent,index,160)
	make_label(parent,o.get("customer",""),14,GREEN)
	make_label(parent,o.get("dialogue",""),13,MUTED)
	btn(parent,"调查档案 / 实验笔记（%d）"%history(id).size(),open_notebook.bind(id))
	make_label(parent,"顾客线索 %d / 4"%asked(id).size(),13,GOLD)
	clues(parent,id)
	if completed.has(id):
		make_label(parent,current().name+" · "+current().region,16,GREEN)
		make_label(parent,current().memory,13,MUTED)
	make_label(parent,"报酬 %d 信用点 · 声望 +%d"%[o.get("reward",0),o.get("rep",0)],13,GOLD)
	make_label(parent,"实验 %d 次 · 最高复原度 %d%%"%[int(attempts.get(id,0)),int(best.get(id,0))],13,MUTED)

func try_dish():
	if device!=Workflow.COOK or selected.size()!=1:
		status="请在料理机勾选一份要鉴定的成品。"
		render()
		return
	var sample_id:int=int(selected[0])
	var candidate:Dictionary=model.evaluate_sample(current(),sample_id)
	if candidate.is_empty():return
	confirmed_sample=sample_id
	report=candidate
	report["sample_name"]=model.get_group(sample_id).get("name","所选成品")
	var id:String=current().id
	attempts[id]=int(attempts.get(id,0))+1
	best[id]=maxi(int(best.get(id,0)),int(report.score))
	var records:Array=history(id)
	var snapshot:Dictionary=model.experiment_snapshot(report,sample_id,int(attempts[id]))
	if not snapshot.is_empty():
		records.append(snapshot)
		experiments[id]=records
	if report.complete:
		completed[id]=true
		recipes[id]=model.sample_recipe(sample_id)
		status="复原成功："+current().name+"！已收录食谱和实验记录。"
	else:status="品鉴完成。本次实验及反馈已写入实验笔记。"
	hint_open=false
	save_state()
	render()
	call_deferred("reveal_report")

func deliver_selected():
	# A direct submission is also a real tasting attempt; don't record twice
	# if the exact unchanged sample was already successfully assessed.
	if device!=Workflow.COOK or selected.size()!=1:return
	if confirmed_sample!=int(selected[0]) or not report.get("complete",false):
		try_dish()
		if not report.get("complete",false):return
	super.deliver_selected()

func score_bars(parent:VBoxContainer,sensory:Dictionary):
	for axis in InvestigationModel.AXES:
		var val:int=int(sensory.get(axis,0))
		var row=HBoxContainer.new()
		parent.add_child(row)
		var name=make_label(row,axis,13,INK)
		name.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		make_label(row,"%d%%"%val,13,GREEN if val>=85 else GOLD)
		var bar=ProgressBar.new()
		bar.min_value=0
		bar.max_value=100
		bar.value=val
		bar.show_percentage=false
		bar.custom_minimum_size.y=8
		bar.add_theme_stylebox_override("background",panel_style(PIX_BG,PIX_BORDER,0,1))
		bar.add_theme_stylebox_override("fill",panel_style(PIX_TEAL if val>=85 else Color("#ad8350"),PIX_BORDER,0,0))
		parent.add_child(bar)

func render_report(parent:VBoxContainer):
	if report.is_empty():return
	report_panel=PanelContainer.new()
	report_panel.add_theme_stylebox_override("panel",panel_style(PIX_BG,PIX_TEAL if report.complete else PIX_BORDER,8))
	parent.add_child(report_panel)
	var body=box(report_panel)
	make_label(body,"模拟品鉴 · "+str(report.get("sample_name","所选成品")),15,GOLD)
	make_label(body,"复原度 %d%% · %s"%[report.score,"复原成功，可交付" if report.complete else "继续研究"],22,GREEN if report.complete else GOLD)
	if report.complete and confirmed_sample>=0:
		var art=art_rect(body,Art.dish(index),0,116)
		art.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	score_bars(body,report.get("sensory",{}))
	make_label(body,"感官维度由实际材料与工艺估算；交付以复原规则为准。",12,MUTED)
	line(body)
	make_label(body,"品鉴发现",16,GOLD)
	for f in report.get("findings",[]):make_label(body,f,14,INK)
	if not report.hint.is_empty():
		if hint_open:make_label(body,report.hint,14,GOLD)
		else:btn(body,"查看具体诊断（可能揭示答案）",reveal_hint)
	btn(body,"比较实验记录",open_notebook.bind(current().id))

func render_notebook():
	scroll_views.clear()
	scroll_restore.clear()
	render_device=""
	if is_instance_valid(root):
		remove_child(root)
		root.queue_free()
	root=VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left=14
	root.offset_top=10
	root.offset_right=-14
	root.offset_bottom=-10
	root.add_theme_constant_override("separation",10)
	add_child(root)
	var header=HBoxContainer.new()
	root.add_child(header)
	var title=make_label(header,"调查档案 / "+str(model.order_info(notebook_id).title),23,GOLD)
	title.autowrap_mode=TextServer.AUTOWRAP_OFF
	title.clip_text=true
	title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	make_label(header,"线索与实验记录",15,MUTED).autowrap_mode=TextServer.AUTOWRAP_OFF
	btn(header,"返回",close_notebook)
	line(root)
	var main=HBoxContainer.new()
	main.size_flags_vertical=Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation",10)
	root.add_child(main)
	var left=section(main,285)
	var middle=section(main,435,true)
	var right=section(main,430)
	make_label(left,"现存档案",20,GOLD)
	picture(left,archive_index(notebook_id),172)
	clues(left,notebook_id)
	var a:Dictionary=archives[archive_index(notebook_id)]
	if completed.has(notebook_id):
		make_label(left,a.name+" · "+a.region,16,GREEN)
		make_label(left,a.memory,13,MUTED)
	var o:Dictionary=model.order_info(notebook_id)
	var portrait=HBoxContainer.new()
	middle.add_child(portrait)
	var tex:Texture2D=Art.cell(PORTRAITS,archive_index(notebook_id),2,5)
	if tex!=null:art_rect(portrait,tex,88,100)
	var intro=box(portrait)
	intro.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	make_label(intro,o.customer,20,GREEN)
	make_label(intro,o.dialogue,14)
	make_label(middle,"顾客追问 · %d/4"%asked(notebook_id).size(),19,GOLD)
	var c:Dictionary=Evidence.dossier(notebook_id)
	for i in range(Evidence.QUESTIONS.size()):
		var known:bool=i in asked(notebook_id)
		var block=PanelContainer.new()
		block.add_theme_stylebox_override("panel",panel_style(PIX_BG,PIX_BORDER,7,1))
		middle.add_child(block)
		var vb=box(block)
		make_label(vb,Evidence.TOPICS[i],13,GOLD)
		if known:
			make_label(vb,Evidence.QUESTIONS[i],14,MUTED)
			make_label(vb,c.answers[i],14,INK)
		else:
			var b=btn(vb,Evidence.QUESTIONS[i],ask_customer.bind(notebook_id,i))
			b.name="Question_%d"%i
			b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	render_experiments(right)
	var footer=make_label(root,status,14,GOLD)
	footer.autowrap_mode=TextServer.AUTOWRAP_OFF
	footer.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS

func select_comparison(value:int,is_a:bool):
	if is_a:compare_a=value
	else:compare_b=value
	render()

func history_chooser(parent:Node,records:Array,selected_index:int,is_a:bool):
	var opts=OptionButton.new()
	opts.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for rec in records:
		opts.add_item("#%d · %d%%"%[int(rec.number),int(rec.score)])
	opts.select(clampi(selected_index,0,records.size()-1))
	opts.item_selected.connect(func(i:int):select_comparison(i,is_a))
	parent.add_child(opts)

func format_steps(parent:VBoxContainer,e:Array,start:int=0):
	if e.is_empty():
		make_label(parent,"尚无加工步骤。",13,MUTED)
		return
	for i in range(start,e.size()):
		var step:Dictionary=e[i]
		make_label(parent,"%02d  %s · %s"%[i+1,step.op,model.names(step.materials)],12,MUTED)

func render_experiments(parent:VBoxContainer):
	var records:Array=history(notebook_id)
	make_label(parent,"实验笔记 · %d 条"%records.size(),20,GOLD)
	if records.is_empty():
		make_label(parent,"在料理机鉴定成品后自动记录。",14,MUTED)
		if int(attempts.get(notebook_id,0))>0:make_label(parent,"旧版的累计实验次数已保留，旧版没有逐次实验明细。",13,MUTED)
		return
	compare_a=clampi(compare_a,0,records.size()-1)
	compare_b=clampi(compare_b,0,records.size()-1)
	var chooser=HBoxContainer.new()
	parent.add_child(chooser)
	make_label(chooser,"A",14,GOLD)
	history_chooser(chooser,records,compare_a,true)
	make_label(chooser,"B",14,GOLD)
	history_chooser(chooser,records,compare_b,false)
	var a:Dictionary=records[compare_a]
	var b:Dictionary=records[compare_b]
	if compare_a!=compare_b:
		var diff:Dictionary=InvestigationModel.differences(a,b)
		var delta:int=int(diff.score)
		make_label(parent,"复原度 %d%% → %d%%  (%+d)"%[int(a.score),int(b.score),delta],17,GREEN if delta>0 else GOLD)
		for axis in InvestigationModel.AXES:
			make_label(parent,"%s：%d%% → %d%%"%[axis,int(a.sensory.get(axis,0)),int(b.sensory.get(axis,0))],13,MUTED)
		make_label(parent,"材料变化（B 相对 A）",15,GOLD)
		if diff.materials.is_empty():make_label(parent,"材料与份量未改变。",13,MUTED)
		for id in diff.materials:
			make_label(parent,"%+d  %s"%[int(diff.materials[id]),Refinement.label(id)],14,GREEN if diff.materials[id]>0 else GOLD)
		if int(diff.first_changed)==int(diff.before_steps) and int(diff.first_changed)==int(diff.after_steps):
			make_label(parent,"加工链未改变。",13,MUTED)
		else:
			make_label(parent,"从第 %d 步起有变化 · %d → %d 步"%[int(diff.first_changed)+1,int(diff.before_steps),int(diff.after_steps)],14,GOLD)
		line(parent)
		make_label(parent,"实验 A · #%d"%int(a.number),15,GOLD)
		make_label(parent,model.names(a.materials),13)
		format_steps(parent,a.events)
		for note in a.findings:make_label(parent,note,12,MUTED)
		line(parent)
	make_label(parent,"实验 B · #%d · %d%%"%[int(b.number),int(b.score)],16,GREEN if b.complete else GOLD)
	make_label(parent,model.names(b.materials),13)
	format_steps(parent,b.events)
	make_label(parent,"品鉴发现",15,GOLD)
	for note in b.findings:make_label(parent,note,13)
