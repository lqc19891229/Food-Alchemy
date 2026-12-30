extends VBoxContainer
const Board=preload("res://scripts/v09/machine_board.gd")
const Model=preload("res://scripts/v09/machine_model.gd")
var lab
var model=Model.new()
var layout:Dictionary={}
var context:Dictionary={}
var supply:Dictionary={}
var goal:Dictionary={}
var runtime:Dictionary={}
var lesson_id:String="water"
var selected=Vector2i(-1,-1)
var tool:String="belt"
var direction:int=0
var board
var timer:Timer
var inspector:VBoxContainer
var info:Label
var task_info:Label
var metrics_info:Label
var status:Label
var buttons:Dictionary={}
var mode_select:OptionButton

func setup(owner_lab):
	lab=owner_lab;model=lab.machine
	add_theme_constant_override("separation",6)
	var top=lab.row(self,6)
	mode_select=OptionButton.new();mode_select.size_flags_horizontal=Control.SIZE_EXPAND_FILL;top.add_child(mode_select)
	for id in model.lesson_ids():mode_select.add_item(model.lesson(id).title)
	mode_select.select(model.lesson_ids().find(lab.machine_lesson) if lab.machine_lesson in model.lesson_ids() else 0)
	mode_select.item_selected.connect(func(i):load_lesson(model.lesson_ids()[i]))
	buttons.example=lab.button(top,"载入示例",func():
		if lesson_id=="factory":return
		layout=model.example(lesson_id);selected=Vector2i(-1,-1);changed_layout()
	)
	lab.button(top,"恢复初始",func():layout=model.starter(lesson_id);selected=Vector2i(-1,-1);changed_layout())
	add_top_controls(top)
	task_info=lab.wrap_label(self,"",14,lab.INK)
	var middle=lab.row(self,12)
	var left=lab.col(middle,6);left.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	board=Board.new();board.model=model;left.add_child(board)
	board.cell_clicked.connect(on_cell)
	lab.wrap_label(left,board_hint(),12,lab.MUTED)
	var right=lab.col(middle,6);right.custom_minimum_size.x=360;right.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var palette=GridContainer.new();palette.columns=2;right.add_child(palette)
	for t in model.device_names():
		lab.button(palette,model.device_names()[t],func():tool=t;selected=Vector2i(-1,-1);refresh_inspector();refresh()).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	inspector=lab.col(right,5)
	status=lab.wrap_label(right,"",14,lab.GOLD)
	info=lab.wrap_label(right,"",13,lab.MUTED)
	metrics_info=lab.wrap_label(right,"",14,lab.INK)
	var actions=lab.row(self,6)
	buttons.step=lab.button(actions,"单步",step_once)
	buttons.play=lab.button(actions,"自动运行",toggle_run,true,true)
	buttons.fast=lab.button(actions,"快速跑完",fast_run)
	buttons.reset=lab.button(actions,"重置模拟",reset_sim)
	buttons.commit=lab.button(actions,"确认生产入库",commit,true,true)
	lab.button(actions,"返回打印",func():lab.popup.hide();timer.stop();lab.render())
	timer=Timer.new();timer.wait_time=0.18;add_child(timer);timer.timeout.connect(step_once)
	load_lesson(model.lesson_ids()[mode_select.selected])

func board_hint()->String:return "白箭头＝主输出，分离器金色箭头＝侧输出；左键布置或选择，右键拆除。"
func lesson_text(lesson:Dictionary,id:String)->String:
	return lesson.hint+"\n目标："+(model.describe_counts(goal) if id!="factory" else context.food_name+" · "+("草稿有效" if context.food_valid else "草稿不能打印，仍可生产分子和模块"))
func best_text(best:Dictionary)->String:return "\n教学最佳：%d 周期 / %d 能耗 / %d 格 / %d 投入（分别记录）"%[best.ticks,best.energy,best.area,best.input]
func add_top_controls(_top:Node):pass
func add_device_controls(_k:String,_d:Dictionary):pass
func refresh_extra():pass

func load_lesson(id:String):
	timer.stop();lesson_id=id;lab.machine_lesson=id;selected=Vector2i(-1,-1)
	var lesson=model.lesson(id)
	context=lab.machine_context() if id=="factory" else lesson.context
	supply=lab.machine_supply() if id=="factory" else lesson.supply
	goal=lesson.goal
	buttons.example.disabled=id=="factory"
	layout=model.clean_layout(lab.machine_layouts.get(id,model.starter(id)))
	runtime={}
	task_info.text=lesson_text(lesson,id)
	refresh_inspector();refresh();lab.save_state()

func changed_layout(rebuild:bool=true):
	timer.stop();runtime={};lab.machine_layouts[lesson_id]=layout.duplicate(true)
	lab.save_state()
	if rebuild:refresh_inspector()
	refresh()

func default_setting(t:String)->String:
	match t:
		"input":
			return supply.keys()[0] if not supply.is_empty() else "e:C"
		"bond":return model.default_bond(context)
		"polymer":return "2"
		"split":return "u:0"
	return ""

func on_cell(p:Vector2i,remove:bool):
	var k=model.key(p)
	if remove:
		if layout.has(k):layout.erase(k);selected=Vector2i(-1,-1);changed_layout()
		return
	selected=p
	if not layout.has(k):
		layout[k]=model.device(tool,direction,default_setting(tool),1);changed_layout()
	else:refresh_inspector();refresh()

func clear_inspector():
	for child in inspector.get_children():inspector.remove_child(child);child.queue_free()

func refresh_inspector():
	clear_inspector()
	var k=model.key(selected);var existing=layout.has(k)
	var d=layout[k] if existing else model.device(tool,direction,default_setting(tool))
	lab.label(inspector,("设备 "+str(selected.x+1)+","+str(selected.y+1)+" · " if existing else "放置工具 · ")+model.device_names()[d.type],17,lab.ACCENT)
	var r=lab.row(inspector,5)
	lab.button(r,"旋转90°",func():
		if existing:layout[k].dir=posmod(int(layout[k].dir)+1,4);changed_layout()
		else:direction=posmod(direction+1,4);refresh_inspector();refresh()
	)
	if existing:lab.button(r,"拆除",func():layout.erase(k);selected=Vector2i(-1,-1);changed_layout())
	lab.label(r,["→ 东","↓ 南","← 西","↑ 北"][d.dir],14,lab.GOLD)
	if not existing:
		lab.wrap_label(inspector,"点击空格放置；点已放设备可编辑参数。",13,lab.MUTED);return
	var options:Array=[]
	match d.type:
		"input":
			options=model.all_feed_keys(context)
			for material in supply:
				if not options.has(material):options.append(material)
			var available:Array=[]
			for material in options:
				if int(supply.get(material,0))>0:available.append(material)
			options=available if lesson_id!="factory" and not model.device_names().has("recycle") else options
			if not options.has(d.setting):options.push_front(d.setting)
		"bond":
			options=model.bond_options(context)
			if not options.has(d.setting):options.push_front(d.setting)
		"polymer":
			options=["0","1","2","3","4","5","6","7"]
		"split":
			options=model.all_feed_keys(context)
			for material in supply:
				if not options.has(material):options.append(material)
	if not options.is_empty():
		var choice=OptionButton.new();choice.size_flags_horizontal=Control.SIZE_EXPAND_FILL;inspector.add_child(choice)
		for opt in options:
			var name=str(opt)
			if d.type=="polymer":name=model.chemistry.MODULE_NAMES[int(opt)]
			elif d.type=="bond":name=model.bond_name(str(opt),context)
			else:name=model.material_name(str(opt))
			choice.add_item(name)
		choice.select(maxi(0,options.find(d.setting)))
		choice.item_selected.connect(func(i):
			layout[k].setting=options[i]
			if d.type=="bond" and context.get("programs",{}).has(options[i]):layout[k].mode=context.programs[options[i]].mode
			changed_layout()
		)
	if d.type=="input":
		r=lab.row(inspector,5);lab.label(r,"每周期数量",14)
		var n=SpinBox.new();n.min_value=1;n.max_value=20;n.value=d.amount;r.add_child(n)
		n.value_changed.connect(func(v):layout[k].amount=int(v);changed_layout(false))
		var interval=SpinBox.new();interval.min_value=1;interval.max_value=4;interval.value=d.interval
		var timing=lab.row(inspector,5);lab.label(timing,"供料间隔（周期）",14);timing.add_child(interval)
		interval.value_changed.connect(func(v):
			layout[k].interval=int(v)
			if layout[k].has("phase"):
				layout[k].phase=mini(int(layout[k].phase),int(v)-1);changed_layout()
			else:changed_layout(false)
		)
		lab.wrap_label(inspector,"供料库存："+str(supply.get(d.setting,0)),13,lab.MUTED)
	elif d.type in ["bond","polymer","tissue"]:
		var modes=["balanced","fast","eco"];var ms=OptionButton.new();inspector.add_child(ms)
		for name in ["均衡","高速（较耗能）","节能（较慢）"]:ms.add_item(name)
		ms.select(modes.find(d.mode));ms.item_selected.connect(func(i):layout[k].mode=modes[i];changed_layout())
		var p=model.recipe(d,context)
		lab.wrap_label(inspector,"需求："+model.describe_counts(p.req)+"\n产物："+model.describe_counts(p.out)+"\n处理 %d 周期"%p.duration if not p.is_empty() else "配方尚不可用；请先在实验台保存有效程序",13,lab.MUTED)
		if p.has("actions"):lab.wrap_label(inspector,"程序 %d 步 · 每份能耗 %d"%[p.actions,p.energy],13,lab.GOLD)
	elif d.type=="split":lab.wrap_label(inspector,"匹配材料走右侧，其余从主输出口离开。",13)
	elif d.type=="break":lab.wrap_label(inspector,"将已识别分子包变为元素计数；不接受聚合物或食品。",13)
	elif d.type=="output":lab.wrap_label(inspector,"收集所有到达的物料。训练不会发放真实库存。",13)
	add_device_controls(k,d)

func ensure_runtime():
	if not runtime.is_empty():return
	if lesson_id=="factory":
		context=lab.machine_context();supply=lab.machine_supply()
	runtime=model.start(layout,supply,context,goal)

func store_result():lab.record_machine(lesson_id,model.metrics(runtime))

func step_once():
	ensure_runtime()
	if not runtime.finished:model.tick(runtime)
	if runtime.finished:
		timer.stop()
		if runtime.success and lesson_id!="factory":store_result()
	refresh()

func toggle_run():
	if not timer.is_stopped():timer.stop();refresh();return
	ensure_runtime()
	if not runtime.finished:timer.start()
	refresh()

func fast_run():
	timer.stop();ensure_runtime();model.run(runtime)
	if runtime.success and lesson_id!="factory":store_result()
	refresh()

func reset_sim():
	timer.stop();runtime={};refresh()

func commit():
	timer.stop()
	if lesson_id=="factory" and lab.commit_machine(runtime):
		runtime={};context=lab.machine_context();supply=lab.machine_supply();refresh_inspector();refresh();status.text="生产已确认；输出与剩余材料已入库。"
	else:refresh();status.text="未结算；检查库存与打印草稿后重新模拟。"

func refresh():
	board.update_board(layout,selected,runtime)
	var best=lab.machine_records.get(lesson_id,{})
	if runtime.is_empty():
		status.text="尚未运行 · 已布置 %d 台设备"%layout.size()
		info.text="供料："+model.describe_counts(supply,6)
		metrics_info.text="占用面积 %d 格"%model.area(layout)
	else:
		var m=model.metrics(runtime);status.text="周期 %d / %d · %s"%[m.ticks,Model.LIMIT,runtime.reason if runtime.finished else ("运行中" if not timer.is_stopped() else "暂停")]
		var k=model.key(selected)
		if runtime.boxes.has(k):status.text+=" · "+runtime.boxes[k].status
		info.text="已输出："+model.describe_counts(m.output,5)+"\n剩余供料："+model.describe_counts(runtime.supply,4)
		if runtime.boxes.has(k):
			var box=runtime.boxes[k]
			info.text+="\n设备缓冲："+model.describe_counts(box.in,3)+" · 出口："+model.describe_counts(box.out,2)
			if model.side_port(runtime.layout[k].type):info.text+=" · 侧口："+model.describe_counts(box.side,2)
			var r=runtime.recipes.get(k,{})
			if r.has("steps") and not box.out.is_empty():
				var completed_steps=clampi(floori(float(r.actions)*(r.duration-int(box.delay))/maxi(1,int(r.duration))),0,int(r.actions))
				info.text+="\n程序进度 %d/%d"%[completed_steps,r.actions]
				if completed_steps<int(r.actions):info.text+=" · 下一步："+r.steps[completed_steps]
		metrics_info.text="能耗 %d · 占地 %d · 设备 %d · 投入单位 %d · 传输 %d"%[m.energy,m.area,m.devices,m.input,m.moves]
	if not runtime.is_empty() and lesson_id!="factory":metrics_info.text+="\n目标达成率 %d%%"%model.metrics(runtime).quality
	if not best.is_empty():metrics_info.text+=best_text(best)
	refresh_extra()
	buttons.step.disabled=not runtime.is_empty() and runtime.finished
	buttons.play.disabled=buttons.step.disabled;buttons.play.text="自动运行" if timer.is_stopped() else "暂停"
	buttons.fast.disabled=buttons.step.disabled
	buttons.commit.disabled=lesson_id!="factory" or runtime.is_empty() or runtime.output.is_empty() or runtime.get("committed",false)
