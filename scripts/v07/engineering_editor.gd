extends VBoxContainer
const Canvas=preload("res://scripts/v07/engineering_canvas.gd")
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
func setup(owner_lab):
	lab=owner_lab
	add_theme_constant_override("separation",7)
	lab.wrap_label(self,"点击元素后添加原子，再用单/双/三键或自动成键连接两点；自动成键检查可用键位。氢默认补齐；支持撤销和重做。",14)
	var select=OptionButton.new();select.size_flags_horizontal=Control.SIZE_EXPAND_FILL;add_child(select)
	select.add_item("载入研究库骨架…")
	var ids=lab.bonds.catalog.keys()
	var unknown=lab.unknown_graphs.duplicate(true)
	for id in ids:select.add_item(lab.bonds.catalog[id].name+(" ✓" if lab.discovered.has(id) else ""))
	for j in range(unknown.size()):
		var p=lab.bonds.analyze(unknown[j])
		if p.ok:select.add_item("未知记录 %d · %s"%[j+1,lab.bonds.formula(p.counts)])
	select.item_selected.connect(func(i):
		if i>0 and i<=ids.size():
			current_id=ids[i-1];canvas.set_graph(lab.bonds.catalog[current_id].graph)
		elif i>ids.size():canvas.set_graph(unknown[i-ids.size()-1])
	)
	var tools=lab.row(self,4)
	for el in lab.bonds.ATOMS:lab.button(tools,el,func():canvas.set_atom(el)).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	lab.button(tools,"移动",func():canvas.set_tool("move"))
	var bar=lab.row(self,4)
	for n in range(1,4):lab.button(bar,["单键","双键","三键"][n-1],func():canvas.set_bond(n)).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	lab.button(bar,"自动成键",func():canvas.set_tool("auto_bond"))
	lab.button(bar,"断键",func():canvas.set_tool("erase_bond"))
	lab.button(bar,"删原子",func():canvas.set_tool("delete"))
	lab.button(bar,"清空",func():canvas.set_graph({"atoms":[],"edges":[]}))
	var history=lab.row(self,5)
	undo_button=lab.button(history,"撤销",func():canvas.undo())
	redo_button=lab.button(history,"重做",func():canvas.redo())
	tool_label=lab.wrap_label(history,"",13,lab.GOLD)
	valence_info=lab.wrap_label(self,"",13,lab.MUTED)
	canvas=Canvas.new();canvas.size_flags_horizontal=Control.SIZE_EXPAND_FILL;canvas.size_flags_vertical=Control.SIZE_EXPAND_FILL;add_child(canvas)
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
	blueprint_button=lab.button(actions,"保存生产蓝图",func():lab.open_blueprint_dialog(canvas.graph()))
	lab.button(actions,"返回打印",func():lab.popup.hide();lab.render())
	canvas.changed.connect(refresh);amount.value_changed.connect(func(_v):refresh())
	canvas.set_graph(lab.bonds.catalog.water.graph)
func refresh():
	if not is_instance_valid(canvas):return
	tool_label.text="当前工具："+({"move":"移动","auto_bond":"自动成键（检查空余键位）","delete":"删除原子","erase_bond":"断键","atom":"元素 "+canvas.atom_type,"bond":["","单键","双键","三键"][canvas.bond_order]}.get(canvas.tool,""))
	valence_info.text=canvas.selected_valence()
	undo_button.disabled=canvas.undo_stack.is_empty();redo_button.disabled=canvas.redo_stack.is_empty()
	var p=lab.bonds.describe(canvas.graph());selected_id=""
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
	blueprint_button.disabled=false
	var m=lab.bonds.catalog[selected_id]
	result.text=f+" · "+m.name+"  "+m.description
	var cost={};lab.bonds.add_counts(cost,p.counts,int(amount.value))
	stock_label.text="库存 "+str(lab.small.get(selected_id,0))+"  消耗："+lab.cost_text(cost)
	construct.text="构建并入库";construct.disabled=not lab.has_elements(cost)
func synthesize():
	var ok=lab.construct_graph(canvas.graph(),int(amount.value));refresh()
	if not ok:result.text="未入库：元素不足或研究记录已达上限。"
	elif selected_id=="":result.text+=" · 已记录"
