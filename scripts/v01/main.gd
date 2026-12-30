extends Control

const Data = preload("res://scripts/v01/data.gd")
const BG = Color("#101b20")
const PANEL = Color("#19272e")
const INK = Color("#e7efed")
const MUTED = Color("#91a9ae")
const ACCENT = Color("#72dfb6")
const GOLD = Color("#f0b66d")
var data = Data.new()
var inv:Dictionary = {}
var slots:Array = []
var round_no:int = 1
var credits:int = 6
var stars:int = 0
var completed:int = 0
var active_orders:Array = []
var done:Array = []
var packs:Array = []
var chosen:int = -1
var purchases:int = 0
var techniques:Array = []
var extra_used:bool = false
var phase:String = "play"
var message:String = ""
var rng = RandomNumberGenerator.new()
var view:Control
var stock_scroll:ScrollContainer
var theme_lab:Theme
var popup:AcceptDialog
var inventory_filter:String = "all"

func _ready():
	rng.randomize()
	theme_lab = make_theme()
	theme = theme_lab
	load_discovery()
	start_round()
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

func add_stock(id:String,n:int=1):
	inv[id]=int(inv.get(id,0))+n
	if inv[id]<=0: inv.erase(id)

func count_list(list:Array)->Dictionary:
	var d:Dictionary={}
	for id in list: d[id]=d.get(id,0)+1
	return d

func can_take(list:Array,stock:Dictionary)->bool:
	var req=count_list(list)
	for id in req:
		if stock.get(id,0)<req[id]: return false
	return true

func take(list:Array):
	for id in list: add_stock(id,-1)

func missing(raw:Array)->Array:
	var temp=inv.duplicate(); var out:Array=[]
	for id in raw:
		if temp.get(id,0)>0: temp[id]-=1
		else: out.append(id)
	return out

func random_basic()->String:
	var all=Data.STRUCT+Data.FLAVOR+Data.CODES
	return all[rng.randi_range(0,all.size()-1)]

func pick_from(a:Array)->Dictionary:
	return a[rng.randi_range(0,a.size()-1)]

func start_round():
	slots.clear(); done.clear(); completed=0; purchases=0; chosen=-1; extra_used=false; phase="play"
	var easy=data.orders.slice(0,6)
	var advanced=data.orders.slice(6,10)
	var expert=data.orders.slice(10,11)
	var first=pick_from(easy)
	if round_no==1: first=data.orders[0]
	if round_no==10:
		active_orders=[data.orders[11]]
	else:
		var second_pool=easy.filter(func(o): return o.name!=first.name) if round_no<=3 else advanced
		var second=pick_from(second_pool)
		var third_pool=easy.filter(func(o): return o.name!=first.name and o.name!=second.name) if round_no<=3 else (advanced.filter(func(o): return o.name!=second.name) if round_no<=6 else expert)
		active_orders=[first,second,pick_from(third_pool)]
	var supply_target=active_orders[0].raw
	var raw_missing=missing(supply_target)
	var free_count=10 if round_no==10 else 6
	var base:Array=[]
	for id in raw_missing:
		if base.size()>=free_count: break
		base.append(id)
	while base.size()<free_count: base.append(random_basic())
	for id in base: add_stock(id)
	packs.clear()
	for i in range(3):
		var target=active_orders[mini(i+1,active_orders.size()-1)]
		var p:Array=[]
		if i<2 or round_no==10:
			var needs=missing(target.raw)
			for id in needs:
				if p.size()<4: p.append(id)
		while p.size()<4: p.append(random_basic())
		packs.append(p)
	message="基础补给已入库（%d份）。选择一份额外补给，再合成食材。" % free_count

func select_pack(i:int):
	if chosen!=-1 or phase!="play": return
	chosen=i
	for id in packs[i]: add_stock(id)
	message="补给已领取。可以开始实验。"; render()

func select_item(id:String):
	if phase!="play": return
	if slots.size()>=4: message="合成台最多放入4份物品。"; render(); return
	if slots.count(id)>=inv.get(id,0): return
	slots.append(id); message=""; render()

func remove_slot(i:int):
	slots.remove_at(i); render()

func bonus()->int:
	return 1 if "inject" in techniques else 0

func output_id()->String:
	return data.predict(slots,bonus())

func remember(id:String):
	if not data.known.has(id):
		data.known[id]=true
		save_discovery()

func synthesize():
	if phase!="play": return
	var id=output_id()
	if id=="" or not can_take(slots,inv): return
	take(slots); add_stock(id)
	var qty=1
	if data.items[id].kind=="base" and "print" in techniques and not extra_used:
		add_stock(id); extra_used=true; qty=2
	remember(id); slots.clear()
	message="合成成功：%s ×%d" % [data.items[id].name,qty]; render()

func deliver(i:int):
	if phase!="play" or i in done or completed>=2: return
	var o=active_orders[i]
	if not data.matches(slots,o) or not can_take(slots,inv): return
	take(slots); slots.clear(); completed+=1; done.append(i); credits+=o.pay; stars+=o.star
	message="交付成功：%s  +%d信用点  +%d研究星" % [o.name,o.pay,o.star]; render()

func buy(id:String):
	var price=3 if id in Data.CODES else 2
	if "discount" in techniques: price=maxi(1,price-1)
	if phase!="play" or purchases>=3 or credits<price: return
	credits-=price; purchases+=1; add_stock(id); message="采购："+data.items[id].name; render()

func end_round():
	if chosen==-1: message="请先领取一份额外补给。"; render(); return
	if round_no==10:
		phase="win" if completed>0 else "loss"; message="最终订单交付成功。" if completed>0 else "最终订单未交付，研发计划未通过。"; render(); return
	var targets={3:3,6:7,9:12}
	if targets.has(round_no):
		if stars<targets[round_no]:
			phase="loss"; message="阶段考核未通过：需要%d研究星。" % targets[round_no]; render(); return
		phase="tech"; render(); return
	round_no+=1; start_round(); render()

func choose_tech(t:String):
	if t not in techniques: techniques.append(t)
	round_no+=1; start_round(); render()

func restart():
	inv.clear(); slots.clear(); techniques.clear(); round_no=1; credits=6; stars=0; inventory_filter="all"; start_round(); render()

func item_summary(id:String)->String:
	var item=data.items[id]
	var detail=data.flavor_text(item.flavors)
	if item.texture!="": detail=item.texture+" · "+detail
	if item.kind=="food": detail+=" · %d/%d" % [item.mods.size(),int(item.cap)+bonus()]
	return detail

func display_list(ids:Array)->String:
	var out:Array[String]=[]
	var counts=count_list(ids)
	for id in counts: out.append(data.items[id].name+(" ×"+str(counts[id]) if counts[id]>1 else ""))
	return "、".join(out)

func render():
	var scroll_pos=stock_scroll.scroll_vertical if is_instance_valid(stock_scroll) else 0
	if is_instance_valid(view):
		remove_child(view); view.queue_free()
	view=MarginContainer.new()
	add_child(view); view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]: view.add_theme_constant_override("margin_"+side,16)
	var root=col(view,8)
	var header=row(root,12)
	var identity=col(header,2)
	label(identity,"食物炼金术",30,ACCENT)
	label(identity,"FOOD ALCHEMY  /  2367 · 失味时代",13,MUTED)
	space(header)
	var status=col(header,2)
	label(status,"研发周期  %02d / 10     信用点  %d     研究星  %d" % [round_no,credits,stars],21,GOLD)
	var target = "最终考核" if round_no==10 else "阶段目标 %d★" % (3 if round_no<=3 else (7 if round_no<=6 else 12))
	label(status,"%s  |  图鉴 %d  |  交付 %d/2  |  采购 %d/3" % [target,data.known.size(),completed,purchases],14,MUTED)
	button(header,"配方图鉴",open_book)
	button(header,"采购",open_market,phase=="play")
	button(header,"帮助",open_help)
	if phase!="play":
		render_result(root); return
	var body=row(root,12); body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var left=panel(body); left.get_parent().custom_minimum_size.x=320
	label(left,"订单终端",22,ACCENT)
	label(left,"选择食材放入工作台，再交付匹配订单。",14,MUTED)
	var order_scroll=scroll_col(left)
	for i in range(active_orders.size()):
		var o=active_orders[i]
		var p=panel(order_scroll)
		var top=row(p)
		var l=label(top,o.name,19,INK); l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		label(top,"%d★  %d¢" % [o.star,o.pay],14,GOLD)
		label(p,o.quote,14,MUTED).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		label(p,"食材  "+display_list(o.foods),15).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		label(p,"风味  "+data.flavor_text(o.req),15,GOLD).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		button(p,"已交付" if i in done else "交付槽内食材",deliver.bind(i),i not in done and completed<2 and data.matches(slots,o),true)
	var center=panel(body,true); center.add_theme_constant_override("separation",6); center.get_parent().size_flags_stretch_ratio=1.25
	var ch=row(center); label(ch,"分子合成工作台",23,ACCENT); space(ch); label(ch,"无序合成 · 4槽",14,MUTED)
	label(center,"点击库存添加材料，点击槽位移除。合成前可自由预览。",15,MUTED).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var slotrow=row(center,7)
	for i in range(4):
		var txt="＋\n空槽"
		if i<slots.size(): txt=data.items[slots[i]].name
		var b=button(slotrow,txt,remove_slot.bind(i),i<slots.size())
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL; b.custom_minimum_size=Vector2(82,68); b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		if i<slots.size():
			var item=data.items[slots[i]]; b.tooltip_text=item_summary(slots[i]); b.add_theme_stylebox_override("normal",style(Color("#2c4145"),Color(Data.COLORS[item.kind])))
	label(center,"↓  合成结果预览",16,MUTED)
	var preview=panel(center,true)
	var out=output_id()
	var visual=label(preview,"◇" if out=="" else "◆",44,ACCENT if out!="" else MUTED); visual.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var output_label=label(preview,"等待有效组合" if out=="" else data.items[out].name,28,ACCENT if out!="" else INK); output_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	output_label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var summary=label(preview,"两种结构元素组成基质；基质 + 编码生成食材。" if out=="" else item_summary(out),17,GOLD if out!="" else MUTED)
	summary.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	if out!="" and not data.known.has(out): label(preview,"新发现 · 合成后永久记录",15,ACCENT).horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	var actions=row(center)
	var syn=button(actions,"执行合成",synthesize,out!="",true); syn.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(actions,"清空",func(): slots.clear(); render(),not slots.is_empty())
	sep(center)
	label(center,"额外补给  /  3选1",18,ACCENT)
	for i in range(packs.size()):
		var txt=("已领取  " if chosen==i else "补给 %s  " % char(65+i))+display_list(packs[i])
		var pb=button(center,txt,select_pack.bind(i),chosen==-1,chosen==i); pb.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS; pb.tooltip_text=txt
	var right=panel(body,true); right.get_parent().size_flags_stretch_ratio=0.95
	var rh=row(right); label(rh,"元素库存",22,ACCENT); space(rh)
	var total=0
	for n in inv.values(): total+=n
	label(rh,"%d份" % total,16,MUTED)
	var filters=row(right,4)
	for f in [["all","全部"],["raw","元素"],["food","食材"],["other","基质/剂"]]:
		button(filters,f[1],set_filter.bind(f[0]),true,inventory_filter==f[0]).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	stock_scroll=ScrollContainer.new(); stock_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL; stock_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED; right.add_child(stock_scroll)
	var inventory_grid=GridContainer.new(); inventory_grid.columns=2; inventory_grid.size_flags_horizontal=Control.SIZE_EXPAND_FILL; inventory_grid.add_theme_constant_override("h_separation",6); inventory_grid.add_theme_constant_override("v_separation",6); stock_scroll.add_child(inventory_grid)
	var keys=inv.keys(); keys.sort()
	for id in keys:
		var item=data.items[id]; var k=item.kind
		if inventory_filter=="raw" and k not in ["structure","flavor","code"]: continue
		if inventory_filter=="food" and k!="food": continue
		if inventory_filter=="other" and k not in ["base","compound"]: continue
		var n=inv[id]-slots.count(id)
		var b=button(inventory_grid,"%s\n×%d" % [item.name,n],select_item.bind(id),n>0)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL; b.custom_minimum_size=Vector2(100,64); b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
		b.add_theme_stylebox_override("normal",style(Color("#23353b"),Color(Data.COLORS[k])))
		b.add_theme_color_override("font_color",Color(Data.COLORS[k])); b.tooltip_text=item.name+"\n"+item_summary(id)
	stock_scroll.set_deferred("scroll_vertical",scroll_pos)
	var footer=row(root,10)
	var msg=label(footer,message if message!="" else "提示：将两个结构元素合成，再加入特征编码。",15,ACCENT); msg.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(footer,"结束研发周期 →",end_round,true,true)

func set_filter(f:String):
	inventory_filter=f; render()

func render_result(root:VBoxContainer):
	var p=panel(root,true)
	if phase=="tech":
		label(p,"阶段考核通过",38,ACCENT); label(p,"选择一项研发技术 · 剩余周期内生效",20,MUTED)
		for t in [["print","双重打印","每轮第一次基质合成额外产出1份。"],["inject","精密注入","全部合成食材强化容量增加1。"],["discount","定向采购优化","每份基础元素的采购价格降低1。"]]:
			button(p,t[1]+"  —  "+t[2],choose_tech.bind(t[0]),t[0] not in techniques,true)
	else:
		label(p,"研发计划通过" if phase=="win" else "研发计划终止",42,ACCENT if phase=="win" else GOLD)
		label(p,message,20)
		label(p,"研究星 %d    信用点 %d    发现配方 %d" % [stars,credits,data.known.size()],24)
		label(p,"失落的味道，等待下一次实验。配方发现已保留。",17,MUTED)
		button(p,"开始新研发计划",restart,true,true)

func new_dialog(title_text:String)->VBoxContainer:
	if is_instance_valid(popup): popup.queue_free()
	popup=AcceptDialog.new(); popup.title=title_text; popup.ok_button_text="关闭"; popup.size=Vector2i(700,620)
	add_child(popup)
	var sc=ScrollContainer.new(); sc.custom_minimum_size=Vector2(660,510); sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	popup.add_child(sc)
	var b=col(sc,8); b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	popup.popup_centered(); return b

func open_help():
	var b=new_dialog("实验室操作手册")
	for text in ["2367：营养液与营养棒已经取代传统料理。用开放式合成器重建人类遗忘的味道。","1. 从库存选择蛋白质、水分，执行合成得到蛋白凝胶。","2. 蛋白凝胶 + 水产编码 = 合成虾仁。","3. 鲜味元素 + 香味元素 = 鲜香制剂。","4. 虾仁 + 鲜香制剂，得到鲜2、香1的强化食材。","5. 将强化食材放入工作台，对匹配订单点击交付。","每轮最多交付2份订单。补给可三选一；采购最多3份。剩余库存跨轮保留。","第3/6/9轮累计至少3/7/12颗研究星；第10轮完成最终订单。配方图鉴跨局保存。","本原型的所有元素和合成方式均为虚构游戏规则。"]:
		label(b,text,18).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART

func open_market():
	var b=new_dialog("定向供应商")
	var info=label(b,"信用点 %d  |  本轮采购 %d/3" % [credits,purchases],20,GOLD)
	for id in Data.STRUCT+Data.FLAVOR+Data.CODES:
		var price=3 if id in Data.CODES else 2
		if "discount" in techniques: price=maxi(1,price-1)
		button(b,data.items[id].name+"    %d¢" % price,func(): buy(id); popup.hide(); open_market(),purchases<3 and credits>=price)

func open_book():
	var b=new_dialog("配方图鉴")
	label(b,"已发现 %d 项。首次合成后解锁快速制造；未知配方提供材料提示。" % data.known.size(),17,MUTED).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	var ids=data.items.keys(); ids.sort()
	for id in ids:
		var item=data.items[id]
		if item.inputs.is_empty() or ("@" in id and not data.known.has(id)): continue
		var discovered=data.known.has(id)
		var p=row(b)
		var v=col(p,2); v.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		label(v,item.name if discovered else "未发现 · "+item.name,17,ACCENT if discovered else MUTED)
		label(v,display_list(item.inputs),14,MUTED).autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		if discovered:
			button(p,"快捷合成",func(): quick_craft(id); popup.hide(),phase=="play")
		else:
			button(p,"填充材料",func(): fill_recipe(id); popup.hide(),can_take(item.inputs,inv) and phase=="play")
 
func fill_recipe(id:String):
	if can_take(data.items[id].inputs,inv):
		slots=data.items[id].inputs.duplicate(); render()

func craft_recursive(id:String,stock:Dictionary,root:bool=false)->bool:
	if not root and stock.get(id,0)>0:
		stock[id]-=1; return true
	if not data.known.has(id) or data.items[id].inputs.is_empty(): return false
	for input in data.items[id].inputs:
		if not craft_recursive(input,stock): return false
	return true

func quick_craft(id:String):
	var temp=inv.duplicate()
	if not craft_recursive(id,temp,true):
		message="快捷合成失败：库存不足或中间配方尚未发现。"; render(); return
	inv=temp
	for k in inv.keys():
		if inv[k]<=0: inv.erase(k)
	add_stock(id); slots.clear(); message="快捷合成："+data.items[id].name+"（不触发额外打印）"; render()

func save_discovery():
	var f=FileAccess.open("user://alchemy_discoveries.json",FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(data.known.keys()))

func load_discovery():
	if not FileAccess.file_exists("user://alchemy_discoveries.json"): return
	var f=FileAccess.open("user://alchemy_discoveries.json",FileAccess.READ)
	if f:
		var arr=JSON.parse_string(f.get_as_text())
		if arr is Array:
			for id in arr:
				if data.items.has(id): data.known[id]=true
				elif id is String and "@" in id:
					var parts=id.split("@")
					if parts.size()==2 and data.items.has(parts[0]):
						var args:Array=[parts[0]]
						for m in parts[1].split("."): 
							if data.items.has(m): args.append(m)
						var result=data.predict(args,1)
						if result==id: data.known[id]=true
