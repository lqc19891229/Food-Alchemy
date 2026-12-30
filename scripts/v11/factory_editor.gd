extends "res://scripts/v09/machine_editor.gd"

func board_hint()->String:return "白箭头＝主输出；金箭头＝侧输出（分离器、分流器、条件闸）；回收站与入库机没有输出箭头。左键布置 / 编辑，右键拆除。"

func lesson_text(lesson:Dictionary,id:String)->String:
	var t=super.lesson_text(lesson,id)
	if not context.get("reserve",{}).is_empty():t+=" · 共享仓保留："+model.describe_counts(context.reserve)
	if model.BUDGETS.has(id):
		var b=model.BUDGETS[id]
		t+="\n三星目标：≤%d周期 / ≤%d能耗 / ≤%d格 / ≤%d新投入"%[b.ticks,b.energy,b.area,b.input]
	return t

func best_text(best:Dictionary)->String:
	if not best.has("rating"):return super.best_text(best)
	return "\n最佳完整方案：%d/3 星 · %d周期 / %d能耗 / %d格 / %d新投入"%[best.rating,best.ticks,best.energy,best.area,best.input]

func add_top_controls(top:Node):
	buttons.best_layout=lab.button(top,"载入最佳方案",func():
		var best=lab.machine_records.get(lesson_id,{})
		if not best.get("layout") is Dictionary:return
		layout=model.clean_layout(best.layout);selected=Vector2i(-1,-1);changed_layout()
	)

func store_result():
	var m=model.metrics(runtime);m.layout=runtime.layout.duplicate(true)
	lab.record_machine(lesson_id,m)

func default_setting(t:String)->String:
	if t=="gate":return "u:0"
	return super.default_setting(t)

func value_control(row:Node,k:String,field:String,title:String,low:int,high:int):
	lab.label(row,title,13)
	var n=SpinBox.new();n.min_value=low;n.max_value=high;n.value=int(layout[k][field]);row.add_child(n)
	n.value_changed.connect(func(v):layout[k][field]=int(v);changed_layout(false))

func add_device_controls(k:String,d:Dictionary):
	match d.type:
		"buffer":
			var r=lab.row(inspector,4);value_control(r,k,"capacity","容量",20,240);value_control(r,k,"amount","出包上限",1,20)
			lab.wrap_label(inspector,"暂存输入，再按最多指定数量发包；容量不含正在输出的单个包。",13,lab.MUTED)
		"router":
			var policy=OptionButton.new();inspector.add_child(policy)
			policy.add_item("轮流：主口 / 侧口");policy.add_item("优先主口，阻塞时走侧口")
			policy.select(0 if d.policy=="alternate" else 1)
			policy.item_selected.connect(func(i):layout[k].policy=["alternate","priority"][i];changed_layout())
			lab.wrap_label(inspector,"整包路由，不复制物料；轮流模式独立记录下一出口。",13,lab.MUTED)
		"gate":
			var items=model.all_feed_keys(context)
			for material in supply:
				if not items.has(material):items.append(material)
			if not items.has(d.setting):items.push_front(d.setting)
			var select=OptionButton.new();select.size_flags_horizontal=Control.SIZE_EXPAND_FILL;inspector.add_child(select)
			for item in items:select.add_item("监测："+model.material_name(item))
			select.select(items.find(d.setting));select.item_selected.connect(func(i):layout[k].setting=items[i];changed_layout())
			var r=lab.row(inspector,4);value_control(r,k,"threshold","库存阈值",1,240)
			lab.wrap_label(inspector,"开始本周期时共享仓库存低于阈值 → 侧口，否则 → 主口。只决定方向，不自动修改库存。",13,lab.MUTED)
		"recycle":
			lab.wrap_label(inspector,"将元素、分子、组织组件返回所有供料器共享的仓库；从下一周期起可再次调用。拒收成品食材。",13,lab.MUTED)
	if d.type=="output":return
	var timing=lab.row(inspector,4)
	if d.type!="input":
		lab.label(timing,"间隔",13)
		var interval=SpinBox.new();interval.min_value=1;interval.max_value=4;interval.value=d.interval;timing.add_child(interval)
		interval.value_changed.connect(func(v):
			layout[k].interval=int(v);layout[k].phase=mini(int(layout[k].phase),int(v)-1);changed_layout()
		)
	value_control(timing,k,"phase","相位",0,int(d.interval)-1)
	var r=lab.row(inspector,4);value_control(r,k,"max_runs","运行上限（0=不限）",0,100)
	lab.wrap_label(inspector,"相位0在第1周期触发；按间隔循环。达到运行上限后停止加工，已产出的包仍可运走。",12,lab.MUTED)

func refresh_extra():
	buttons.best_layout.disabled=not lab.machine_records.get(lesson_id,{}).get("layout") is Dictionary
	if runtime.is_empty():return
	var m=model.metrics(runtime)
	metrics_info.text+="\n共享仓：新投入 %d · 总领取 %d · 回收 %d · 再用 %d"%[m.input,m.gross_draw,m.returned,m.reused]
	var key=model.key(selected)
	if runtime.boxes.has(key):
		var box=runtime.boxes[key];var d=runtime.layout[key]
		info.text+="\n设备已运行 %d 次"%box.runs+(" / "+str(d.max_runs) if d.max_runs>0 else "")
		if d.type!="output":info.text+=" · 下次时序窗口 +%d周期"%(posmod(d.phase-runtime.ticks,d.interval)+1)
		if d.type=="router" and d.policy=="alternate":info.text+="\n下一个分流包 → "+("侧口" if box.route==1 else "主口")
		if d.type=="gate" and box.observed_pool>=0:info.text+="\n最近判断：仓库 %d / 阈值 %d → %s"%[box.observed_pool,d.threshold,"侧口" if box.last_route==1 else "主口"]
	if not runtime.context.get("reserve",{}).is_empty():
		var parts=[]
		for k in runtime.context.reserve:parts.append("%s %d/%d"%[model.material_name(k),runtime.supply.get(k,0),runtime.context.reserve[k]])
		info.text+="\n储备："+"、".join(parts)
	if runtime.success and model.BUDGETS.has(lesson_id):
		var rating=model.rating(lesson_id,m)
		metrics_info.text+="\n本方案 %d / 3 星"%rating
		var b=model.BUDGETS[lesson_id];var parts=[]
		for k in ["ticks","energy","area","input"]:parts.append(("✓ " if int(m[k])<=int(b[k]) else "× ")+{"ticks":"周期","energy":"能耗","area":"占地","input":"新投入"}[k])
		metrics_info.text+=" · "+"  ".join(parts)
