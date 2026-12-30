extends Control

const RD=preload("res://scripts/v04/reaction_restoration.gd")
const RR=preload("res://scripts/v04/reaction_rules.gd")
const Data=preload("res://scripts/v03/matrix_data.gd")
const BG=Color("#101b20")
const PANEL=Color("#19272e")
const INK=Color("#e7efed")
const MUTED=Color("#91a9ae")
const ACCENT=Color("#72dfb6")
const GOLD=Color("#f0b66d")
const SAVE_PATH="user://food_alchemy_reaction_v04.json"
var research=RD.new()
var data=research.data
var inv:Dictionary={}
var completed:Dictionary={}
var best:Dictionary={}
var hints:Dictionary={}
var experiments:Dictionary={}
var archive_index:int=0
var mode:String="lab"
var lab_slots:Array=[]
var assigned:Array=[]
var active_role:int=0
var operation:String=""
var report:Dictionary={}
var message:String=""
var reaction:String=""
var first_taste:bool=false
var view:Control
var stock_scroll:ScrollContainer
var theme_lab:Theme
var popup:AcceptDialog
var filter_kind:String="all"
var reaction_op:String="切分"
var energy:int=50
var cycle:int=50
var humidity:int=50
var reaction_preview:Label
var execute_button:Button

func _ready():
	theme_lab=make_theme()
	theme=theme_lab
	load_state()
	if needs_initial_refill(): refill(false)
	reset_samples()
	render()

func make_theme()->Theme:
	var t = Theme.new()
	t.default_font_size = 17
	t.default_font = preload("res://assets/LabSans.otf")
	t.set_color("font_color","Label",INK)
	for s in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]: t.set_color(s,"Button",INK)
	t.set_color("font_disabled_color","Button",Color("#627981"))
	t.set_stylebox("normal","Button",style(Color("#263940"),Color("#39505a")))
	t.set_stylebox("hover","Button",style(Color("#33514f"),ACCENT))
	t.set_stylebox("pressed","Button",style(Color("#305d51"),ACCENT))
	t.set_stylebox("disabled","Button",style(Color("#202e33"),Color("#293b43")))
	t.set_stylebox("focus","Button",style(Color(0,0,0,0),ACCENT))
	t.set_stylebox("panel","PanelContainer",style(PANEL,Color("#34484f"),12))
	t.set_stylebox("panel","AcceptDialog",style(PANEL,Color("#4f766e"),14))
	t.set_color("font_color","RichTextLabel",INK)
	return t

func style(bg:Color,border:Color,r:int=8)->StyleBoxFlat:
	var s=StyleBoxFlat.new()
	s.bg_color=bg; s.border_color=border; s.set_border_width_all(1); s.set_corner_radius_all(r)
	s.content_margin_left=10; s.content_margin_right=10; s.content_margin_top=8; s.content_margin_bottom=8
	return s

func label(parent:Node,txt:String,size:int=17,color:Color=INK)->Label:
	var l=Label.new(); l.text=txt; l.add_theme_font_size_override("font_size",size); l.add_theme_color_override("font_color",color)
	l.autowrap_mode=TextServer.AUTOWRAP_OFF
	parent.add_child(l); return l

func button(parent:Node,txt:String,action:Callable,active:bool=true,highlight:bool=false)->Button:
	var b=Button.new(); b.text=txt; b.disabled=not active; b.custom_minimum_size.y=36
	if highlight:
		b.add_theme_stylebox_override("normal",style(Color("#265449"),ACCENT))
		b.add_theme_color_override("font_color",ACCENT)
	b.pressed.connect(action); parent.add_child(b); return b

func col(parent:Node,gap:int=8)->VBoxContainer:
	var b=VBoxContainer.new(); b.add_theme_constant_override("separation",gap); parent.add_child(b); return b

func row(parent:Node,gap:int=8)->HBoxContainer:
	var b=HBoxContainer.new(); b.add_theme_constant_override("separation",gap); parent.add_child(b); return b

func panel(parent:Node,expand:bool=false)->VBoxContainer:
	var p=PanelContainer.new(); parent.add_child(p)
	if expand: p.size_flags_horizontal=Control.SIZE_EXPAND_FILL; p.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var b=col(p,8); return b

func space(parent:Node):
	var s=Control.new(); s.size_flags_horizontal=Control.SIZE_EXPAND_FILL; parent.add_child(s)

func sep(parent:Node):
	var s=HSeparator.new(); parent.add_child(s)

func scroll_col(parent:Node)->VBoxContainer:
	var s=ScrollContainer.new(); s.size_flags_vertical=Control.SIZE_EXPAND_FILL; s.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED; parent.add_child(s)
	var b=col(s,7); b.size_flags_horizontal=Control.SIZE_EXPAND_FILL; return b

func current()->Dictionary:
	return research.archives[archive_index]

func reset_samples():
	lab_slots.clear(); assigned.clear()
	for r in current().roles: assigned.append("")
	active_role=0; operation=""; report={}; reaction=""

func unlocked(i:int)->bool:
	return i==0 or completed.has(research.archives[i-1].id)

func choose_archive(i:int):
	if i<0 or i>=research.archives.size() or not unlocked(i): return
	archive_index=i; reset_samples(); mode="lab"; refill(false)
	message="已打开档案："+current().name; save_state(); render()

func refill(refresh:bool=true):
	for id in current().supply:
		inv[id]=maxi(int(inv.get(id,0)),int(current().supply[id]))
	message="实验补给已补至档案配额；可重复领取，不消耗研究进度。"
	if refresh: save_state(); render()

func select_mode(m:String):
	mode=m
	if m=="assembly": lab_slots.clear()
	render()

func available(id:String)->int:
	return int(inv.get(id,0))-lab_slots.count(id)-assigned.count(id)

func max_slots()->int:
	return 4 if completed.has("mapo") else 3

func select_item(id:String):
	if available(id)<=0: return
	if mode!="assembly":
		if lab_slots.size()>=max_slots(): message="实验槽最多放入%d份物品。"%max_slots(); render(); return
		lab_slots.append(id)
	else:
		if assigned.is_empty(): return
		if data.items[id].kind!="food":
			message="装配槽只能放入合成食材或加工后的结构件。"; render(); return
		assigned[active_role]=id
		active_role=mini(active_role+1,assigned.size()-1)
		report={}; reaction=""
	message=""; render()

func remove_lab(i:int):
	lab_slots.remove_at(i); render()

func select_role(i:int):
	active_role=i; render()

func remove_role(i:int):
	assigned[i]=""; active_role=i; report={}; reaction=""; render()

func set_operation(op:String):
	operation=op; report={}; reaction=""; render()

func get_output()->String:
	return data.predict(lab_slots) if lab_slots.size()<=max_slots() else ""

func add_item(id:String,n:int=1):
	inv[id]=int(inv.get(id,0))+n
	if inv[id]<=0: inv.erase(id)

func remember(id:String):
	data.known[id]=true

func do_synthesis():
	var id=get_output()
	if id=="": return
	var count=data.output_count(lab_slots,id)
	var first=not data.known.has(id)
	for item in lab_slots: add_item(item,-1)
	add_item(id,count); remember(id); lab_slots.clear()
	message=("发现新配方：" if first else "合成成功：")+data.items[id].name+" ×"+str(count); save_state(); render()

func do_process(op:String):
	# Compatibility shortcut uses the standard parameter preset.
	execute_plan(op,50,50,50)

func execute_reaction():
	execute_plan(reaction_op,energy,cycle,humidity)

func execute_plan(op:String,e:int,c:int,h:int):
	if not can_fill(lab_slots):return
	var plan=research.reactor.plan(lab_slots,op,e,c,h)
	if not plan.ok:return
	var found:Array[String]=[]
	for id in lab_slots:add_item(id,-1)
	for id in plan.outputs:
		add_item(id,int(plan.outputs[id]));remember(id)
		found.append(data.items[id].name+" ×"+str(plan.outputs[id]))
	lab_slots.clear()
	message="反应完成："+ "、".join(found)
	save_state();render()

func set_reaction_op(index:int):
	reaction_op=RR.OPERATIONS[index]
	refresh_reaction_preview()
	render()

func set_parameter(value:float,key:String,display:Label):
	set(key,int(value))
	display.text=str(int(value))
	refresh_reaction_preview()

func refresh_reaction_preview():
	if not is_instance_valid(reaction_preview) or not is_instance_valid(execute_button):return
	var p=research.reactor.plan(lab_slots,reaction_op,energy,cycle,humidity)
	execute_button.disabled=not p.ok or not can_fill(lab_slots)
	if not p.ok:
		var possible=research.reactor.compatible_ops(lab_slots)
		reaction_preview.text=p.reason+("  可用工艺："+"、".join(possible) if not possible.is_empty() else "")
		reaction_preview.add_theme_color_override("font_color",MUTED)
		return
	var parts:Array[String]=[]
	for id in p.outputs:
		var m=data.items[id]
		parts.append(m.name+" ×"+str(p.outputs[id])+" · "+item_detail(id))
	reaction_preview.text=p.reason+"
"+"
".join(parts)
	reaction_preview.add_theme_color_override("font_color",GOLD if p.primary=="char_sample" else ACCENT)

func parameter_slider(parent:Node,caption:String,key:String):
	var r=row(parent,6)
	label(r,caption,14,MUTED).custom_minimum_size.x=94
	var slider=HSlider.new();slider.min_value=0;slider.max_value=100;slider.step=5
	slider.value=float(get(key));slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL;r.add_child(slider)
	var amount=label(r,str(int(slider.value)),14,GOLD);amount.custom_minimum_size.x=30
	slider.value_changed.connect(set_parameter.bind(key,amount))

func reveal_hint():
	var id=current().id
	var n=int(hints.get(id,0))
	if n<current().hints.size(): hints[id]=n+1
	save_state(); render()

func report_sample():
	report=research.evaluate(archive_index,assigned,operation)
	var id=current().id
	experiments[id]=int(experiments.get(id,0))+1
	best[id]=maxi(int(best.get(id,0)),int(report.score))
	reaction=""
	message="扫描完成：复原度 %d%%。样品未消耗，可继续调整。" % report.score
	save_state(); render()

func taste_sample():
	var now=research.evaluate(archive_index,assigned,operation)
	if report.is_empty() or not now.complete: return
	for id in assigned:
		if id!="": add_item(id,-1)
	var a=current()
	best[a.id]=maxi(int(best.get(a.id,0)),int(now.score))
	first_taste=not completed.has(a.id)
	completed[a.id]=true
	reaction=a.reaction
	report=now
	assigned.clear()
	for r in a.roles: assigned.append("")
	active_role=0
	message="复原成功："+a.name+" · 已收入美食档案。"
	if a.id=="mapo" and first_taste: message+=" 已解锁四槽精密构筑。"
	save_state(); render()

func reset_progress():
	inv.clear(); completed.clear(); best.clear(); hints.clear(); experiments.clear()
	data.known.clear()
	archive_index=0; mode="lab"; reset_samples(); refill(false); save_state(); render()

func save_state():
	var f=FileAccess.open(SAVE_PATH,FileAccess.WRITE)
	if f: f.store_string(JSON.stringify({"version":4,"inv":inv,"completed":completed,"best":best,"hints":hints,"experiments":experiments,"archive":archive_index,"known":data.known.keys()}))

func load_state():
	if not FileAccess.file_exists(SAVE_PATH): return
	var f=FileAccess.open(SAVE_PATH,FileAccess.READ)
	if not f: return
	var v=JSON.parse_string(f.get_as_text())
	if not v is Dictionary or v.get("version",0)!=4: return
	for id in v.get("known",[]):
		if id is String and research.restore_id(id): data.known[id]=true
	for id in v.get("inv",{}):
		if research.restore_id(id) and int(v.inv[id])>0: inv[id]=int(v.inv[id])
	for key in ["completed","best","hints","experiments"]:
		if v.get(key) is Dictionary: set(key,v[key])
	archive_index=clampi(int(v.get("archive",0)),0,research.archives.size()-1)
	if not unlocked(archive_index): archive_index=0

func item_detail(id:String)->String:
	var m=data.items[id]
	var s=data.flavor_text(m.flavors)
	if m.texture!="": s=m.texture+" · "+s
	if m.get("form","")!="": s=m.form+" · "+s
	if m.kind=="food": s+=" · 强化%d/%d" % [m.mods.size(),m.cap]
	if m.has("profile"):s+="
含水 %d · 紧实 %d · 孔隙 %d" % [m.profile.water,m.profile.firmness,m.profile.porosity]
	return s

func header_label(parent:Node,txt:String,size:int=17,c:Color=INK)->Label:
	var l=label(parent,txt,size,c); return l

func wrap_label(parent:Node,txt:String,size:int=15,c:Color=MUTED)->Label:
	var l=label(parent,txt,size,c); l.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; return l

func slot_button(parent:Node,txt:String,action:Callable,id:String="",selected:bool=false)->Button:
	var b=button(parent,txt,action,true,selected)
	b.size_flags_horizontal=Control.SIZE_EXPAND_FILL; b.custom_minimum_size=Vector2(82,56)
	b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	if id!="" and data.items.has(id):
		b.tooltip_text=data.items[id].name+"\n"+item_detail(id)
		b.add_theme_stylebox_override("normal",style(Color("#2a4045"),ACCENT if selected else Color(Data.COLORS[data.items[id].kind])))
	return b

func needs_initial_refill()->bool:return inv.is_empty()

func raw_filter_label()->String:return "元素"
func show_legacy_composition()->bool:return true

func version_label()->String:
	return "V0.4"

func render():
	var scroll_pos=stock_scroll.scroll_vertical if is_instance_valid(stock_scroll) else 0
	if is_instance_valid(view): remove_child(view); view.queue_free()
	view=MarginContainer.new(); add_child(view); view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]: view.add_theme_constant_override("margin_"+side,14)
	var root=col(view,8)
	var h=row(root,10)
	var brand=col(h,1); header_label(brand,"食物炼金术",28,ACCENT); header_label(brand,"FOOD ALCHEMY  /  2367 · 失味时代",13,MUTED)
	space(h)
	var discovered=0
	for id in data.ingredient_ids:
		if data.known.has(id):discovered+=1
	var stats=col(h,2); label(stats,"档案 %d/%d   食材蓝图 %d/%d" % [completed.size(),research.archives.size(),discovered,data.ingredient_ids.size()],18,GOLD)
	var processed=0
	for id in research.reactor.derived_ids:
		if data.known.has(id):processed+=1
	label(stats,"%s  衍生食材 %d/%d" % [version_label(),processed,research.reactor.derived_ids.size()],13,MUTED)
	button(h,"美食收藏",open_collection); button(h,"配方图鉴",open_book); button(h,"帮助",open_help)
	var body=row(root,10); body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var left=panel(body); left.get_parent().custom_minimum_size.x=300
	label(left,"历史饮食档案",21,ACCENT)
	var lscroll=scroll_col(left)
	for i in range(research.archives.size()):
		var a=research.archives[i]
		var status="已复原" if completed.has(a.id) else ("可研究" if unlocked(i) else "未解锁")
		var text="%s  %s  %s" % [a.code,a.name,status]
		var b=button(lscroll,text,choose_archive.bind(i),unlocked(i),i==archive_index)
		b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	sep(lscroll); var a=current()
	label(lscroll,a.code+"  /  "+a.region,13,GOLD); label(lscroll,a.name,25,INK)
	wrap_label(lscroll,a.clue,16,INK)
	label(lscroll,"研究线索",17,ACCENT)
	for i in range(int(hints.get(a.id,0))):
		if i<a.hints.size(): wrap_label(lscroll,a.hints[i],15,MUTED)
	button(lscroll,"解析下一条线索",reveal_hint,int(hints.get(a.id,0))<a.hints.size())
	label(lscroll,"实验 %d 次   最高复原 %d%%" % [experiments.get(a.id,0),best.get(a.id,0)],14,GOLD)
	var center=panel(body,true); center.get_parent().size_flags_stretch_ratio=1.42
	var tabs=row(center,5)
	button(tabs,"元素合成",select_mode.bind("lab"),true,mode=="lab").size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(tabs,"加工反应",select_mode.bind("reaction"),true,mode=="reaction").size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(tabs,"结构装配 / 复原",select_mode.bind("assembly"),true,mode=="assembly").size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if mode=="lab": render_lab(center)
	elif mode=="reaction": render_reaction(center)
	else: render_assembly(center)
	var right=panel(body,true); right.get_parent().size_flags_stretch_ratio=0.86
	var rh=row(right); label(rh,"实验库存",21,ACCENT); space(rh)
	var total=0
	for n in inv.values(): total+=int(n)
	label(rh,"%d份" % total,16,MUTED)
	var filters=row(right,4)
	for pair in [["all","全部"],["raw",raw_filter_label()],["food","食材"],["other","基质/剂"]]:
		button(filters,pair[1],set_filter.bind(pair[0]),true,filter_kind==pair[0]).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	stock_scroll=ScrollContainer.new(); stock_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL; stock_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;right.add_child(stock_scroll)
	var grid=GridContainer.new(); grid.columns=2; grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL;grid.add_theme_constant_override("h_separation",5);grid.add_theme_constant_override("v_separation",5);stock_scroll.add_child(grid)
	var keys=inv.keys(); keys.sort()
	for id in keys:
		if not data.items.has(id): continue
		var item=data.items[id]; var k=item.kind
		if filter_kind=="raw" and k not in ["structure","flavor"]: continue
		if filter_kind=="food" and k!="food": continue
		if filter_kind=="other" and k not in ["base","compound"]: continue
		var n=available(id)
		var b=button(grid,"%s\n×%d" % [item.name,n],select_item.bind(id),n>0 and (mode!="assembly" or k=="food"))
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL;b.custom_minimum_size=Vector2(98,56);b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		b.add_theme_color_override("font_color",Color(Data.COLORS[k]));b.add_theme_stylebox_override("normal",style(Color("#23353b"),Color(Data.COLORS[k])))
		b.tooltip_text=item.name+"\n"+item_detail(id)
		if show_legacy_composition() and item.has("composition"):
			var comp:Array[String]=[]
			for component in Data.STRUCT:
				if item.composition.get(component,0)>0:comp.append(Data.NAMES[component]+str(item.composition[component]))
			b.tooltip_text+="\n结构组成："+(" · ".join(comp) if not comp.is_empty() else "无可用结构信息")
	stock_scroll.set_deferred("scroll_vertical",scroll_pos)
	button(right,"领取本档案实验补给",refill.bind(true),true,true)
	var footer=row(root,8)
	var m=wrap_label(footer,message if message!="" else "实验分析不会消耗样品，成功试吃才会消耗装配食材。",14,ACCENT)
	m.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(footer,"重置进度",confirm_reset)

func set_filter(f:String):
	filter_kind=f;render()

func render_lab(center:VBoxContainer):
	label(center,"分子合成工作台",21,ACCENT)
	wrap_label(center,"无序放入2–%d份元素或基质。首次复原解锁第四槽。"%max_slots(),14,MUTED)
	var slots_row=row(center,5)
	for i in range(max_slots()):
		var id=lab_slots[i] if i<lab_slots.size() else ""
		var b=slot_button(slots_row,"＋\n空槽" if id=="" else data.items[id].name,remove_lab.bind(i),id)
		b.disabled=id==""
	var p=panel(center,true)
	var out=get_output()
	var stamp=label(p,"◆" if out!="" else "◇",45,ACCENT if out!="" else MUTED);stamp.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var unknown=out!="" and data.items[out].kind=="food" and not data.known.has(out)
	var t=wrap_label(p,("新食材待鉴定" if unknown else data.items[out].name+" ×"+str(data.output_count(lab_slots,out))) if out!="" else ("未匹配组合" if lab_slots.size()>=2 else "等待合成"),24,ACCENT if out!="" else INK);t.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var sub=wrap_label(p,("完成合成以解锁食材身份与蓝图" if unknown else item_detail(out)) if out!="" else "结构元素 → 多基质组合 → 食材 → 风味制剂",15,GOLD if out!="" else MUTED);sub.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	if out=="" and not lab_slots.is_empty():
		var base_only=true
		for id in lab_slots:
			if data.items[id].kind!="base":base_only=false
		if base_only:
			var candidates=data.mixture_candidates(lab_slots,max_slots())
			var clue=wrap_label(p,"结构扫描：%d 种配方与当前基质相容。"%candidates if candidates>0 else "结构扫描：当前组合没有可达配方，尝试替换一种基质。",14,MUTED)
			clue.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var actions=row(center)
	button(actions,"执行合成",do_synthesis,out!="",true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(actions,"清空",func(): lab_slots.clear();render(),not lab_slots.is_empty())
	sep(center)
	button(center,"将当前样品送入加工反应舱",select_mode.bind("reaction"),true,true)
	wrap_label(center,"同一样品可连续加工；设备支持多材料输入与副产物。",14,MUTED)

func render_reaction(center:VBoxContainer):
	label(center,"加工反应终端",21,ACCENT)
	wrap_label(center,"将食材或制剂放入槽中选择工艺。预览免费，确认反应后才消耗材料。",14,MUTED)
	var slots_row=row(center,5)
	for i in range(max_slots()):
		var id=lab_slots[i] if i<lab_slots.size() else ""
		var b=slot_button(slots_row,"＋
空槽" if id=="" else data.items[id].name,remove_lab.bind(i),id)
		b.disabled=id==""
	var selector=OptionButton.new();selector.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	for op in RR.OPERATIONS:selector.add_item(RR.DEVICES[op]+" / "+op)
	selector.select(RR.OPERATIONS.find(reaction_op));selector.item_selected.connect(set_reaction_op);center.add_child(selector)
	if reaction_op in RR.PARAMETRIC:
		parameter_slider(center,"能量强度","energy")
		parameter_slider(center,"反应周期","cycle")
		parameter_slider(center,"舱内湿度","humidity")
		button(center,"恢复标准参数",func():energy=50;cycle=50;humidity=50;render())
	else:
		wrap_label(center,"此为固定工艺，按材料状态匹配反应。",14,MUTED)
	var p=panel(center,true);var info=scroll_col(p)
	reaction_preview=wrap_label(info,"",17,ACCENT)
	var buttons=row(center)
	execute_button=button(buttons,"执行反应",execute_reaction,true,true)
	execute_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(buttons,"清空",func():lab_slots.clear();render(),not lab_slots.is_empty())
	refresh_reaction_preview()

func can_taste()->bool:return not report.is_empty() and report.get("complete",false) and reaction==""

func render_assembly(center:VBoxContainer):
	label(center,"食品结构装配",21,ACCENT)
	wrap_label(center,"先选一个结构槽，再从库存点击食材。选择装配工艺后扫描复原度。",14,MUTED)
	var rs=row(center,5)
	for i in range(assigned.size()):
		var id=assigned[i]
		var c=col(rs,3);c.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		label(c,current().roles[i].name,14,GOLD if i==active_role else MUTED)
		slot_button(c,"选择食材" if id=="" else data.items[id].name,select_role.bind(i),id,i==active_role)
		button(c,"移除",remove_role.bind(i),id!="")
	var opbar=row(center,5)
	for op in RD.OPS: button(opbar,op,set_operation.bind(op),true,operation==op).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var sum={}
	for id in assigned:
		if id!="":sum=data.sum_flavors(sum,data.items[id].flavors)
	wrap_label(center,"样品风味： "+data.flavor_text(sum),15,GOLD)
	var actions=row(center)
	button(actions,"扫描复原报告",report_sample,true,true).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(actions,"邀请试吃",taste_sample,can_taste(),true)
	var box=panel(center,true);var report_col=scroll_col(box)
	if reaction!="":
		label(report_col,"首次试吃反馈" if first_taste else "试吃反馈",20,ACCENT)
		label(report_col,current().persona,16,GOLD)
		wrap_label(report_col,"“"+reaction+"”",18,INK)
		wrap_label(report_col,current().memory,15,MUTED)
		if archive_index+1<research.archives.size(): button(report_col,"开启下一份饮食档案 →",choose_archive.bind(archive_index+1),unlocked(archive_index+1),true)
		else: wrap_label(report_col,"全部饮食档案已复原。可以返回继续发现世界食材。",15,ACCENT)
	elif report.is_empty():
		wrap_label(report_col,"扫描仪将分析结构、质感和风味。分析不会消耗材料，报告会指出需要改进的方向。",16,MUTED)
	else:
		label(report_col,"复原度 %d%%  ·  %s" % [report.score,"可邀请试吃" if report.complete else "需要继续实验"],22,ACCENT if report.complete else GOLD)
		var scores=row(report_col,8)
		for v in [["结构",report.structure,40],["质感",report.texture,25],["风味",report.flavor,35]]:
			var c=col(scores,1);c.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			label(c,v[0],14,MUTED);label(c,"%d/%d" % [v[1],v[2]],20,GOLD)
		for f in report.feedback: wrap_label(report_col,"• "+f,15,MUTED)
		if not report.complete: wrap_label(report_col,"试吃门槛：结构、质感及必要风味匹配，总复原度 ≥85%。",14,GOLD)

func dialog(n:String)->VBoxContainer:
	if is_instance_valid(popup):popup.queue_free()
	popup=AcceptDialog.new();popup.title=n;popup.ok_button_text="关闭";popup.size=Vector2i(760,620);add_child(popup)
	var sc=ScrollContainer.new();sc.custom_minimum_size=Vector2(720,520);sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;popup.add_child(sc)
	var c=col(sc,8);c.size_flags_horizontal=Control.SIZE_EXPAND_FILL;popup.popup_centered();return c

func open_collection():
	var c=dialog("美食收藏 · 饮食文明复原")
	for a in research.archives:
		var p=panel(c)
		label(p,a.name+"  ·  "+("已复原" if completed.has(a.id) else "未复原"),21,ACCENT if completed.has(a.id) else MUTED)
		label(p,"最高复原度 %d%%" % best.get(a.id,0),15,GOLD)
		if completed.has(a.id):wrap_label(p,a.memory,16,INK)

func open_book():
	var c=dialog("配方图鉴")
	wrap_label(c,"基础基质与制剂可查阅；食材配方只有实际发现后才会揭示。已发现食材蓝图可反复使用。",16)
	var families={}
	for id in data.ingredient_ids:
		var family=data.items[id].tags[0]
		if not families.has(family):families[family]=[0,0]
		families[family][1]+=1
		if data.known.has(id):families[family][0]+=1
	var progress:Array[String]=[]
	for family in families:
		progress.append("%s %d/%d"%[family,families[family][0],families[family][1]])
	wrap_label(c,"食材蓝图进度："+"  ·  ".join(progress),15,GOLD)
	var keys=data.items.keys();keys.sort()
	for id in keys:
		var item=data.items[id]
		if item.inputs.is_empty() or (item.kind=="food" and not data.known.has(id)):continue
		var p=panel(c)
		label(p,("已发现  " if data.known.has(id) else "未研究  ")+item.name,17,ACCENT if data.known.has(id) else MUTED)
		if research.reactor.output_rules.has(id):wrap_label(p,"工艺："+research.reactor.output_rules[id].op,14,GOLD)
		var names:Array[String]=[]
		for x in item.inputs:names.append(data.items[x].name)
		wrap_label(p," + ".join(names),14,MUTED)
		if (research.reactor.output_rules.has(id) or item.inputs.size()>=2) and item.inputs.size()<=max_slots() and not ("@" in id and not data.known.has(id)):
			button(p,"填入原料",fill_recipe.bind(id),can_fill(item.inputs))

func can_fill(ids:Array)->bool:
	if ids.size()>max_slots():return false
	var counts={}
	for id in ids: counts[id]=counts.get(id,0)+1
	for id in counts:
		if int(inv.get(id,0))-assigned.count(id)<counts[id]:return false
	return true

func fill_recipe(id:String):
	if not can_fill(data.items[id].inputs):return
	mode="lab";lab_slots=data.items[id].inputs.duplicate()
	if research.reactor.output_rules.has(id):
		mode="reaction";reaction_op=research.reactor.output_rules[id].op
		var params=research.reactor.parameters_for(id)
		energy=params[0];cycle=params[1];humidity=params[2]
	popup.hide();render()

func open_help():
	var c=dialog("实验室手册")
	for txt in ["2367年：人类已经习惯营养液和营养棒。用未来科技找回旧时代的食物。","阅读档案文字，按需解析研究线索。库存不足时领取补给。","两份结构元素合成基质；不同种类与数量的基质组合生成食材。发现食材即解锁永久蓝图，无需消耗编码。","混合比例相同且数量为整数倍时，只增加产量。完成首份档案后解锁四槽。加工反应页支持多材料、连续加工、副产物。选择工艺后可免费预览，改变强度、周期与湿度会影响部分反应。","进入结构装配，选择不同部件与装配工艺；扫描报告无需消耗样品。结构、质感及必要风味匹配且达到85%即可试吃。","复原成功会保存记录、解锁下一份档案。重复研究可提升最高复原度。","旧版场景 main.tscn、restoration.tscn、matrix.tscn 均保留，V0.4 存档独立。"]:
		wrap_label(c,txt,17,INK)

func confirm_reset():
	var d=ConfirmationDialog.new();d.title="重置研究进度";d.dialog_text="清空 V0.4 的研究记录、库存和收藏？旧版配方记录不受影响。";add_child(d)
	d.confirmed.connect(func():reset_progress();d.queue_free())
	d.canceled.connect(d.queue_free);d.popup_centered()
