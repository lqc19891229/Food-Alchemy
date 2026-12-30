extends VBoxContainer
const Canvas=preload("res://scripts/v10/program_canvas.gd")
var lab
var canvas
var result:Label
var stock_label:Label
var construct:Button
var amount:SpinBox
var tool_label:Label
var selected_id:String=""
var current_id:String=""
var blueprint_button:Button
var property_info:Label
var group_info:Label
var property_bars:Dictionary={}
var valence_info:Label
var undo_button:Button
var redo_button:Button
var program_info:Label
var reference_info:Label
var instructions:ItemList
func setup(owner_lab):
	lab=owner_lab
	add_theme_constant_override("separation",7)
	lab.wrap_label(self,"从空白或已研究前体开始，逐步编辑。每条操作可重放；氢在最终结构自动补齐。参考结构不会自动解锁程序。",14)
	var sources=[""]
	for id in lab.researched_targets():
		if lab.bonds.catalog.has(id):sources.append(id)
	var select=OptionButton.new();select.size_flags_horizontal=Control.SIZE_EXPAND_FILL;add_child(select)
	select.add_item("起点：元素直构（空白）")
	for id in sources.slice(1):select.add_item("起点："+lab.bonds.catalog[id].name+" 前体")
	select.item_selected.connect(func(i):canvas.start_source(sources[i]))
	var refs=OptionButton.new();add_child(refs);refs.add_item("查看目标参考（只读）…")
	var ids=lab.bonds.catalog.keys()
	for id in ids:refs.add_item(lab.bonds.catalog[id].name)
	reference_info=lab.wrap_label(self,"",12,lab.MUTED)
	refs.item_selected.connect(func(i):
		if i==0:reference_info.text="";return
		var g=lab.bonds.catalog[ids[i-1]].graph;var atoms_text=[];var edges_text=[]
		for j in range(g.atoms.size()):atoms_text.append(str(j+1)+":"+g.atoms[j])
		for e in g.edges:edges_text.append("%d-%d(%d)"%[e[0]+1,e[1]+1,e[2]])
		reference_info.text=lab.bonds.formula(lab.bonds.molecule_cost(ids[i-1]))+"  |  "+" ".join(atoms_text)+"\n键："+" ".join(edges_text)
	)
	var tools=lab.row(self,4)
	for el in lab.bonds.ATOMS:lab.button(tools,el,func():canvas.set_atom(el)).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	lab.button(tools,"移动",func():canvas.set_tool("move"))
	var bar=lab.row(self,4)
	for n in range(1,4):lab.button(bar,["单键","双键","三键"][n-1],func():canvas.set_bond(n)).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	lab.button(bar,"自动成键",func():canvas.set_tool("auto_bond"))
	lab.button(bar,"断键",func():canvas.set_tool("erase_bond"))
	lab.button(bar,"删原子",func():canvas.set_tool("delete"))
	lab.button(bar,"清空",func():canvas.start_source(canvas.source))
	var history=lab.row(self,5)
	undo_button=lab.button(history,"撤销",func():canvas.undo())
	redo_button=lab.button(history,"重做",func():canvas.redo())
	tool_label=lab.wrap_label(history,"",13,lab.GOLD)
	valence_info=lab.wrap_label(self,"",13,lab.MUTED)
	canvas=Canvas.new();canvas.size_flags_horizontal=Control.SIZE_EXPAND_FILL;canvas.size_flags_vertical=Control.SIZE_EXPAND_FILL;add_child(canvas)
	program_info=lab.wrap_label(self,"",13,lab.GOLD)
	instructions=ItemList.new();instructions.custom_minimum_size.y=80;add_child(instructions)
	result=lab.wrap_label(self,"",15,lab.ACCENT)
	group_info=lab.wrap_label(self,"",14,lab.INK)
	property_info=lab.wrap_label(self,"",13,lab.MUTED)
	var metrics=GridContainer.new();metrics.columns=2;add_child(metrics)
	for k in lab.bonds.PROPERTY_NAMES:
		var rr=lab.row(metrics,4);rr.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		lab.label(rr,lab.bonds.PROPERTY_NAMES[k],13).custom_minimum_size.x=110
		var b=ProgressBar.new();b.min_value=0;b.max_value=100;b.show_percentage=false;b.custom_minimum_size=Vector2(74,12);b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;rr.add_child(b)
		var v=lab.label(rr,"—",13,lab.GOLD);v.custom_minimum_size.x=30
		property_bars[k]=[b,v]
	stock_label=lab.wrap_label(self,"",13,lab.MUTED)
	var actions=lab.row(self,5)
	lab.label(actions,"批量",14)
	amount=SpinBox.new();amount.min_value=1;amount.max_value=100;amount.value=1;actions.add_child(amount)
	construct=lab.button(actions,"构建并入库",synthesize);construct.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	blueprint_button=lab.button(actions,"保存生产蓝图",func():lab.open_program_dialog(canvas.source,canvas.operations.duplicate(true)))
	lab.button(actions,"返回打印",func():lab.popup.hide();lab.render())
	canvas.changed.connect(refresh);amount.value_changed.connect(func(_v):refresh())
	canvas.start_source("")
func refresh():
	if not is_instance_valid(canvas):return
	tool_label.text="当前工具："+({"move":"移动","auto_bond":"自动成键（检查空余键位）","delete":"删除原子","erase_bond":"断键","atom":"元素 "+canvas.atom_type,"bond":["","单键","双键","三键"][canvas.bond_order]}.get(canvas.tool,""))
	valence_info.text=canvas.selected_valence()
	undo_button.disabled=canvas.undo_stack.is_empty();redo_button.disabled=canvas.redo_stack.is_empty()
	var p=lab.bonds.describe(canvas.graph());selected_id=""
	var replay=canvas.program.replay(canvas.source,canvas.operations)
	program_info.text="已记录 %d / %d 步 · "%[canvas.operations.size(),canvas.program.MAX_STEPS]+("可执行 · 能耗 %d / 周期 %d"%[replay.energy,replay.cycles] if replay.ok else replay.reason)
	refresh_instruction_list()
	blueprint_button.disabled=true
	if not p.ok:
		group_info.text="官能团：等待完整骨架";property_info.text="属性：待验证"
		for k in property_bars:property_bars[k][0].value=0;property_bars[k][1].text="—"
	else:
		group_info.text="官能团："+lab.bonds.groups_text(p)
		property_info.text="碳 %d · 碳链 %d（环结构为下界） · 分支 %d · 环 %d；属性为游戏倾向"%[p.carbon_count,p.chain,p.branches,p.rings]
		for k in property_bars:
			var available=k!="flow" or p.lipid_relevant
			property_bars[k][0].value=p.properties[k] if available else 0
			property_bars[k][1].text=str(p.properties[k]) if available else "—"
	if not p.ok:result.text=p.reason;construct.disabled=true;stock_label.text="";return
	selected_id=lab.bonds.identify(canvas.graph())
	var f=lab.bonds.formula(p.counts)
	if selected_id=="":
		result.text=f+" · 价态通过，未匹配研究库；可记录骨架，但不可作为食品原料。"
		construct.text="记录未知骨架";construct.disabled=false;stock_label.text="记录不消耗元素，不生成可食用物质。";return
	blueprint_button.disabled=not replay.ok
	var m=lab.bonds.catalog[selected_id]
	result.text=f+" · "+m.name+"  "+m.description
	var trial=lab.sample_plan(canvas.source,canvas.operations,int(amount.value))
	stock_label.text="库存 "+str(lab.small.get(selected_id,0))+" · "+("投入："+lab.cost_text(trial.cost)+(" · 前体 "+str(int(amount.value))+"份" if canvas.source!="" else "")+(" · 回收："+lab.cost_text(trial.recovered) if not trial.recovered.is_empty() else "") if trial.ok else trial.reason)
	construct.text="试制并入库";construct.disabled=not trial.ok or not lab.has_elements(trial.get("cost",{})) or (canvas.source!="" and int(lab.small.get(canvas.source,0))<int(amount.value))
func refresh_instruction_list():
	instructions.clear()
	for i in range(canvas.operations.size()):instructions.add_item("%03d  %s"%[i+1,canvas.program.op_text(canvas.operations[i])])

func synthesize():
	var ok=lab.construct_graph(canvas.graph(),int(amount.value)) if selected_id=="" else lab.run_sample(canvas.source,canvas.operations,int(amount.value));refresh()
	if not ok:result.text="未入库：元素不足或研究记录已达上限。"
	elif selected_id=="":result.text+=" · 已记录"
