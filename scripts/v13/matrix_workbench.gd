extends VBoxContainer
const Matrix=preload("res://scripts/v13/reaction_matrix.gd")
const Board=preload("res://scripts/v13/matrix_board.gd")
const RefCanvas=preload("res://scripts/v11/ui/reference_canvas.gd")
var lab
var model=Matrix.new()
var product_id="water"
var ops:Array=[]
var draft:Dictionary={}
var shown:Dictionary={}
var anchor=Vector2i(-1,-1)
var tool="feed"
var atom="O"
var order=1
var board:Control
var reference:Control
var target_select:OptionButton
var saved_select:OptionButton
var saved_keys:Array=[]
var stock_label:Label
var status:Label
var instruction_list:ItemList
var target_info:Label
var tool_info:Label
var tools={}
var actions={}
var timer:Timer
var playing=false
var preview=false
var tested=false
var trace:Array=[]
var cursor=0

func setup(owner_lab):
	lab=owner_lab
	custom_minimum_size=Vector2(1180,660);add_theme_constant_override("separation",7)
	var top=lab.row(self,8)
	lab.label(top,"分子反应矩阵",21,lab.ACCENT)
	lab.space(top);lab.label(top,"目标",14,lab.MUTED)
	target_select=OptionButton.new();target_select.fit_to_longest_item=false;target_select.custom_minimum_size.x=230;top.add_child(target_select)
	for id in Matrix.TARGETS:target_select.add_item(model.chemistry.catalog[id].name)
	target_select.item_selected.connect(func(i):switch_target(Matrix.TARGETS[i]))
	saved_select=OptionButton.new();saved_select.fit_to_longest_item=false;saved_select.custom_minimum_size.x=205;top.add_child(saved_select)
	saved_select.item_selected.connect(load_saved)
	lab.compact_button(top,"旧式研发",func():timer.stop();lab.open_legacy_editor())
	var middle=lab.row(self,8);middle.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var left=lab.panel(middle);left.get_parent().custom_minimum_size.x=174
	lab.label(left,"反应指令",17,lab.ACCENT)
	var left_scroll=lab.scroll_col(left)
	lab.label(left_scroll,"供料元素",12,lab.MUTED)
	var feed=GridContainer.new();feed.columns=2;left_scroll.add_child(feed)
	for el in ["C","O","N","P","S"]:
		add_tool(feed,"供 "+el,"feed:"+el,func():atom=el;select_tool("feed"))
	lab.sep(left_scroll)
	add_tool(left_scroll,"平移分子","slide",func():select_tool("slide"))
	add_tool(left_scroll,"顺时针旋转","cw",func():select_tool("cw"))
	add_tool(left_scroll,"逆时针旋转","ccw",func():select_tool("ccw"))
	lab.sep(left_scroll)
	for n in range(4):add_tool(left_scroll,["断键","单键","双键","三键"][n],"bond:"+str(n),func():order=n;select_tool("bond"))
	add_tool(left_scroll,"回收游离原子","recycle",func():select_tool("recycle"))
	lab.sep(left_scroll)
	actions.seal=lab.button(left_scroll,"氢封端",func():append(["seal"]),true,true)
	actions.export=lab.button(left_scroll,"出料",func():append(["export"]),true,true)
	var work=lab.panel(middle,true)
	var head=lab.row(work,5)
	lab.label(head,"反应空间",18,lab.INK);lab.space(head)
	tool_info=lab.wrap_label(head,"",13,lab.GOLD);tool_info.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	board=Board.new();work.add_child(board);board.cell_clicked.connect(on_cell)
	stock_label=lab.wrap_label(work,"",14,lab.MUTED)
	lab.wrap_label(work,"蓝色：供料/回收列  ·  绿色：检测与出料区  ·  平移可移动整个相连分子",12,lab.MUTED)
	var right=lab.panel(middle);right.get_parent().custom_minimum_size.x=305
	var sc=lab.scroll_col(right)
	target_info=lab.wrap_label(sc,"",15,lab.GOLD)
	reference=RefCanvas.new();sc.add_child(reference);reference.custom_minimum_size=Vector2(250,145)
	lab.wrap_label(sc,"目标骨架仅作参考；H 在封端时从储备扣除。",12,lab.MUTED)
	lab.sep(sc);lab.label(sc,"指令时间轴",17,lab.ACCENT)
	instruction_list=ItemList.new();instruction_list.custom_minimum_size=Vector2(252,180);instruction_list.size_flags_vertical=Control.SIZE_EXPAND_FILL;sc.add_child(instruction_list)
	instruction_list.item_selected.connect(seek_instruction)
	var r=lab.row(right,4)
	actions.undo=lab.compact_button(r,"撤销末条",undo)
	actions.truncate=lab.compact_button(r,"截断",truncate)
	actions.clear=lab.compact_button(r,"清空",clear_draft)
	actions.undo.size_flags_horizontal=Control.SIZE_EXPAND_FILL;actions.truncate.size_flags_horizontal=Control.SIZE_EXPAND_FILL;actions.clear.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	status=lab.wrap_label(self,"",14,lab.GOLD)
	var bottom=lab.row(self,6)
	actions.edit=lab.button(bottom,"返回编辑",edit)
	actions.restart=lab.button(bottom,"回到起点",restart)
	actions.step=lab.button(bottom,"单周期",step)
	actions.play=lab.button(bottom,"播放",toggle_play,true,true)
	actions.fast=lab.button(bottom,"快速验证",validate,true)
	lab.space(bottom)
	actions.save=lab.button(bottom,"保存反应蓝图",save_blueprint,false,true)
	lab.button(bottom,"关闭",func():timer.stop();lab.popup.hide())
	timer=Timer.new();timer.wait_time=0.18;add_child(timer);timer.timeout.connect(tick)
	var current=lab.target()
	switch_target(current if current in Matrix.TARGETS else "water")

func add_tool(parent:Node,title:String,key:String,callback:Callable):
	var b=lab.compact_button(parent,title,callback);b.toggle_mode=true;b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;tools[key]=b

func switch_target(id:String):
	if is_instance_valid(timer):timer.stop()
	playing=false;preview=false;tested=false;product_id=id;anchor=Vector2i(-1,-1)
	target_select.select(Matrix.TARGETS.find(id))
	ops=lab.matrix_drafts.get(id,[]).duplicate(true)
	rebuild();edit()
	var g=model.chemistry.catalog[id].graph
	reference.set_reference(g)
	target_info.text=model.chemistry.catalog[id].name+" · "+model.chemistry.formula(model.chemistry.molecule_cost(id))
	saved_keys.clear();saved_select.clear();saved_select.add_item("载入已保存方案…")
	for key in lab.blueprints:
		var b=lab.blueprints[key]
		if b.target==id and lab.interpreter.is_spatial(b.ops):
			saved_keys.append(key);saved_select.add_item(b.name)
	saved_select.disabled=saved_keys.is_empty()
	var req=model.chemistry.molecule_cost(id)
	for el in ["O","C","N","P","S"]:
		if int(req.get(el,0))>0:atom=el;break
	select_tool("feed")
	status.text="选择元素，在蓝色供料列点击空格；再用平移和成键构建目标。"

func load_saved(i:int):
	if i<=0 or i>saved_keys.size():return
	var key=saved_keys[i-1]
	saved_select.select(0)
	if not lab.blueprints.has(key):return
	var d=ConfirmationDialog.new();d.title="载入反应方案";d.dialog_text="将验证过的蓝图复制到编辑时间轴，替换当前未保存草稿？"
	add_child(d)
	d.confirmed.connect(func():
		ops=lab.blueprints[key].ops.slice(1).duplicate(true);tested=false;rebuild();edit()
		status.text="已载入方案副本；可撤销末条、继续修改并重新验证。";d.queue_free())
	d.canceled.connect(d.queue_free);d.popup_centered()

func seek_instruction(i:int):
	if i<0 or i>=ops.size():return
	restart()
	for j in range(1,trace.size()):
		if int(trace[j].index)>i:break
		cursor=j
	shown=trace[cursor].state;instruction_list.select(i)
	status.text="查看周期 %d · %s"%[shown.cycles,model.describe(ops[i])]
	refresh()

func rebuild():
	draft=model.initial(product_id);var valid=[]
	instruction_list.clear()
	for op in ops:
		var r=model.apply(draft,op)
		if not r.ok:break
		draft=r.state;valid.append(op)
		instruction_list.add_item("%03d  %s"%[draft.cycles,model.describe(op)])
	ops=valid;lab.matrix_drafts[product_id]=ops.duplicate(true)

func select_tool(t:String):
	if preview:edit()
	tool=t;anchor=Vector2i(-1,-1);refresh()

func append(op:Array):
	if preview:edit()
	if ops.size()>=Matrix.MAX_OPS:status.text="已达指令上限";return
	var result=model.apply(draft,op)
	if not result.ok:status.text=result.reason;return
	ops.append(op);draft=result.state;shown=draft;tested=false;anchor=Vector2i(-1,-1)
	lab.matrix_drafts[product_id]=ops.duplicate(true)
	instruction_list.add_item("%03d  %s"%[draft.cycles,model.describe(op)])
	instruction_list.select(instruction_list.item_count-1);instruction_list.ensure_current_is_visible()
	status.text="已录制 · "+model.describe(op)
	refresh()

func on_cell(p:Vector2i):
	if preview:edit()
	match tool:
		"feed":append(["feed",atom,p.x,p.y])
		"cw","ccw":append(["rotate",p.x,p.y,1 if tool=="cw" else -1])
		"recycle":append(["recycle",p.x,p.y])
		"slide","bond":
			if anchor.x<0:
				if not draft.atoms.has(p):status.text="先选择需要操作的原子";return
				anchor=p;refresh()
			else:
				var a=anchor;anchor=Vector2i(-1,-1)
				if tool=="slide":append(["slide",a.x,a.y,p.x,p.y])
				else:append(["bond",a.x,a.y,p.x,p.y,order])
				refresh()

func undo():
	if ops.is_empty():return
	ops.pop_back();tested=false;rebuild();edit();status.text="已撤销末条指令"
func truncate():
	var items=instruction_list.get_selected_items()
	if items.is_empty():return
	var n=int(items[0])+1
	if n>=ops.size():return
	var d=ConfirmationDialog.new();d.title="从选中指令继续";d.dialog_text="保留前 %d 条指令，删除其后的指令并返回编辑？"%n;add_child(d)
	d.confirmed.connect(func():ops=ops.slice(0,n);tested=false;rebuild();edit();d.queue_free())
	d.canceled.connect(d.queue_free);d.popup_centered()

func clear_draft():
	var d=ConfirmationDialog.new();d.title="清空反应程序";d.dialog_text="清空当前目标未保存的完整时间轴？";add_child(d)
	d.confirmed.connect(func():ops.clear();tested=false;rebuild();edit();d.queue_free())
	d.canceled.connect(d.queue_free);d.popup_centered()
func edit():
	timer.stop();playing=false;preview=false;shown=draft;anchor=Vector2i(-1,-1);refresh()

# Expand each straight slide into unit moves for per-cycle playback. The
# recorded instruction itself was validated atomically before being stored.
func restart():
	timer.stop();playing=false;preview=true;cursor=0;anchor=Vector2i(-1,-1);trace=[]
	var s=model.initial(product_id);trace.append({"state":s,"index":-1})
	for i in range(ops.size()):
		var op=ops[i]
		if op[0]=="slide":
			var a=Vector2i(int(op[1]),int(op[2]));var b=Vector2i(int(op[3]),int(op[4]));var d=b-a;var delta=Vector2i(signi(d.x),signi(d.y))
			while a!=b:
				var end=a+delta;var r=model.apply(s,["slide",a.x,a.y,end.x,end.y])
				if not r.ok:status.text=r.reason;return
				s=r.state;trace.append({"state":s,"index":i});a=end
		else:
			var r=model.apply(s,op)
			if not r.ok:status.text=r.reason;return
			s=r.state;trace.append({"state":s,"index":i})
	shown=trace[0].state;instruction_list.deselect_all();status.text="等待运行";refresh()

func tick():
	if cursor+1>=trace.size():
		timer.stop();playing=false;refresh();return
	cursor+=1;shown=trace[cursor].state
	var i=int(trace[cursor].index)
	if i>=0:instruction_list.select(i);instruction_list.ensure_current_is_visible()
	status.text="周期 %d · %s"%[shown.cycles,model.describe(ops[i])]
	if cursor+1==trace.size():
		timer.stop();playing=false
		if shown.exported:
			tested=model.replay(product_id,ops).ok
			status.text="验证通过 · 原子守恒，目标结构及出料均正确"
		else:status.text="程序运行完毕；目标尚未完成出料"
	refresh()
func step():
	if not preview or cursor+1>=trace.size():restart()
	tick()
func toggle_play():
	if playing:timer.stop();playing=false;refresh();return
	if not preview or cursor+1>=trace.size():restart()
	if trace.size()>1:playing=true;timer.start()
	refresh()
func validate():
	restart()
	while cursor+1<trace.size():tick()
func save_blueprint():
	if not tested:return
	var key=lab.save_spatial(product_id,ops)
	if key=="":status.text="保存失败：请重新验证或检查蓝图容量";return
	timer.stop();lab.after_program_saved(key)

func refresh():
	if not is_instance_valid(board) or draft.is_empty():return
	board.show_state(shown,anchor)
	var pieces=[]
	for el in ["C","H","O","N","P","S"]:
		if shown.stock.has(el):pieces.append(el+" "+str(shown.stock[el]))
	stock_label.text="元素储备： "+"   ".join(pieces)+"   |   周期 %d   能耗 %d"%[shown.cycles,shown.energy]
	var mode_key="feed:"+atom if tool=="feed" else "bond:"+str(order) if tool=="bond" else tool
	for key in tools:
		tools[key].set_pressed_no_signal(key==mode_key)
		tools[key].disabled=key.begins_with("feed:") and not draft.stock.has(key.substr(5))
	tool_info.text="播放 / 检查时间轴" if preview else "选择目标格" if anchor.x>=0 else "当前： "+tools[mode_key].text
	actions.seal.disabled=draft.sealed
	actions.export.disabled=not draft.sealed or draft.exported
	actions.undo.disabled=ops.is_empty()
	var items=instruction_list.get_selected_items()
	actions.truncate.disabled=items.is_empty() or int(items[0])>=ops.size()-1
	actions.clear.disabled=ops.is_empty()
	actions.step.disabled=ops.is_empty()
	actions.play.disabled=ops.is_empty();actions.play.text="暂停" if playing else "播放"
	actions.fast.disabled=ops.is_empty()
	actions.save.disabled=not tested
	actions.edit.disabled=not preview
