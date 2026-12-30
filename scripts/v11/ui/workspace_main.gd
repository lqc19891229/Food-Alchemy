extends "res://scripts/v11/factory_main.gd"
const WorkbenchFactory=preload("res://scripts/v11/ui/factory_workbench.gd")
const WorkbenchMolecule=preload("res://scripts/v11/ui/molecule_workbench.gd")
var stock_grid:VBoxContainer
var stock_query:String=""
var show_hints:bool=false
var mix_inputs:Array=[]
var molecule_draft:Dictionary={}

func version_label()->String:return "V0.11.1 工作台"
func make_machine_editor():return WorkbenchFactory.new()
func machine_window_title()->String:return "炼金工厂"

func style(bg:Color,border:Color,r:int=6)->StyleBoxFlat:
	var s=super.style(bg,border,r)
	s.content_margin_top=6;s.content_margin_bottom=6;s.content_margin_left=10;s.content_margin_right=10
	return s

func make_theme()->Theme:
	var t=super.make_theme()
	t.default_font_size=15
	t.set_stylebox("panel","PanelContainer",style(Color("#14252c"),Color("#29414b"),8))
	t.set_stylebox("normal","Button",style(Color("#203640"),Color("#344a54"),5))
	t.set_stylebox("hover","Button",style(Color("#2b4b51"),ACCENT,5))
	t.set_stylebox("pressed","Button",style(Color("#2f5b51"),ACCENT,5))
	t.set_stylebox("disabled","Button",style(Color("#19282e"),Color("#263940"),5))
	t.set_stylebox("normal","LineEdit",style(Color("#0f2027"),Color("#344a54"),5))
	t.set_stylebox("normal","OptionButton",style(Color("#203640"),Color("#344a54"),5))
	t.set_stylebox("background","ProgressBar",style(Color("#22363d"),Color("#344a54"),3))
	t.set_stylebox("fill","ProgressBar",style(Color("#4cae99"),Color("#4cae99"),3))
	t.set_stylebox("panel","TabContainer",style(Color("#14252c"),Color("#29414b"),6))
	for state in ["tab_selected","tab_hovered","tab_unselected","tab_disabled"]:
		t.set_stylebox(state,"TabContainer",style(Color("#285248") if state=="tab_selected" else Color("#192e37"),Color("#42675f") if state=="tab_selected" else Color("#293f48"),5))
	for k in ["font_selected_color","font_hovered_color","font_unselected_color","font_disabled_color"]:
		t.set_color(k,"TabContainer",ACCENT if k=="font_selected_color" else INK)
	t.set_constant("separation","VBoxContainer",6)
	return t

func button(parent:Node,txt:String,action:Callable,active:bool=true,highlight:bool=false)->Button:
	var b=super.button(parent,txt,action,active,highlight)
	b.custom_minimum_size.y=34
	return b

func compact_button(parent:Node,txt:String,action:Callable,active:bool=true,highlight:bool=false)->Button:
	var b=button(parent,txt,action,active,highlight)
	b.add_theme_font_size_override("font_size",13);b.custom_minimum_size.y=30
	# Fixed toolbar actions must keep their full text minimum width.
	# Ellipsis gave compact buttons an almost-zero minimum width, so
	# expanding OptionButtons and spacers could consume all their text.
	b.text_overrun_behavior=TextServer.OVERRUN_NO_TRIMMING
	return b

func fit_column(parent:Node,width:int=0,ratio:float=1)->VBoxContainer:
	var b=panel(parent,true);var p=b.get_parent()
	p.custom_minimum_size.x=width;p.size_flags_stretch_ratio=ratio
	return b

func tab_scroll(tabs:TabContainer,title:String)->VBoxContainer:
	var sc=ScrollContainer.new();sc.name=title;sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(sc);var c=col(sc,7);c.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	return c

func render():
	var scroll_pos=stock_scroll.scroll_vertical if is_instance_valid(stock_scroll) else 0
	if is_instance_valid(view):remove_child(view);view.queue_free()
	stock_scroll=null;stock_grid=null
	view=MarginContainer.new();add_child(view);view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:view.add_theme_constant_override("margin_"+side,12)
	var root=col(view,8)
	var head=row(root,10)
	var brand=col(head,0);label(brand,"食物炼金术",25,ACCENT);label(brand,"FOOD ALCHEMY  /  "+version_label(),12,MUTED)
	space(head)
	label(head,"档案复原  %d / %d"%[completed.size(),research.archives.size()],15,GOLD)
	compact_button(head,"收藏",open_collection);compact_button(head,"图鉴",open_book);compact_button(head,"帮助",open_help)
	extra_header_actions(head)
	var nav=row(root,6)
	for p in workspace_navigation():
		var dest=p[1]
		var active=workspace_nav_active(dest)
		var b=button(nav,p[0],func():navigate(dest),true,active);b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var body=row(root,10);body.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var archive=panel(body);archive.get_parent().custom_minimum_size.x=246
	render_archive_sidebar(archive)
	var center=fit_column(body,0,1.0)
	render_workspace_center(center)
	if workspace_inventory_visible():
		var right=panel(body);right.get_parent().custom_minimum_size.x=310
		render_inventory(right,true)
		if is_instance_valid(stock_scroll):stock_scroll.set_deferred("scroll_vertical",scroll_pos)
	var footer=row(root,8)
	var msg=wrap_label(footer,message if message!="" else "准备就绪 · 当前档案："+current().name,13,MUTED);msg.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	compact_button(footer,"重置进度",confirm_reset)

func workspace_inventory_visible()->bool:return mode!="lab" or seasoning

func workspace_navigation()->Array:
	return [["组织打印","print"],["调味合成","season"],["加工反应","reaction"],["料理装配","assembly"],["分子研发","molecule"],["炼金工厂","factory"]]

func workspace_nav_active(dest:String)->bool:
	return (dest=="print" and mode=="lab" and not seasoning) or (dest=="season" and mode=="lab" and seasoning) or dest==mode

func render_workspace_center(center:VBoxContainer):
	if mode=="lab" and not seasoning:render_lab(center)
	elif mode=="lab":render_seasoning(center)
	elif mode=="reaction":render_reaction(center)
	else:render_assembly(center)

func extra_header_actions(head:Node):
	compact_button(head,"主线模式",func():save_state();get_tree().change_scene_to_file("res://scenes/campaign.tscn"))

func navigate(dest:String):
	match dest:
		"print":select_mode("lab")
		"season":mode="lab";seasoning=true;lab_slots.clear();render()
		"reaction","assembly":select_mode(dest)
		"molecule":open_bond_editor()
		"factory":open_machine()

func render_archive_sidebar(parent:VBoxContainer):
	label(parent,"饮食档案",18,ACCENT)
	var selector=OptionButton.new();selector.fit_to_longest_item=false;selector.size_flags_horizontal=Control.SIZE_EXPAND_FILL;parent.add_child(selector)
	for i in range(research.archives.size()):
		var a=research.archives[i]
		selector.add_item(("✓ " if completed.has(a.id) else "◇ " if unlocked(i) else "· ")+a.name)
		selector.set_item_disabled(i,not unlocked(i))
	selector.select(archive_index);selector.item_selected.connect(choose_archive)
	var a=current();sep(parent)
	label(parent,a.region,12,MUTED);label(parent,a.name,23,INK)
	var archive_scroll=scroll_col(parent)
	wrap_label(archive_scroll,a.clue,15,INK)
	label(archive_scroll,"最高复原度 %d%%"%int(best.get(a.id,0)),14,GOLD)
	var progress=ProgressBar.new();progress.show_percentage=false;progress.max_value=100;progress.value=best.get(a.id,0);progress.custom_minimum_size.y=7;archive_scroll.add_child(progress)
	compact_button(archive_scroll,"收起线索" if show_hints else "查看研究线索",func():show_hints=not show_hints;render())
	if show_hints:
		for i in range(mini(int(hints.get(a.id,0)),a.hints.size())):wrap_label(archive_scroll,a.hints[i],13,MUTED)
		compact_button(archive_scroll,"解析下一条线索",reveal_hint,int(hints.get(a.id,0))<a.hints.size())
	compact_button(parent,"实验库存",open_inventory)
	button(parent,"补充实验原料",refill.bind(true),true,true)

func render_inventory(parent:VBoxContainer,interactive:bool):
	var heading=row(parent,4);label(heading,"实验库存",18,ACCENT);space(heading)
	label(heading,"%d类"%inv.size(),13,MUTED)
	var query=LineEdit.new();query.placeholder_text="搜索食材或编号";query.clear_button_enabled=true;query.text=stock_query if interactive else "";parent.add_child(query)
	var f=OptionButton.new();f.fit_to_longest_item=false;parent.add_child(f)
	var kinds=["all","raw","food","other"]
	for title in ["全部材料","风味分子","食材","基质 / 制剂"]:f.add_item(title)
	f.select(maxi(0,kinds.find(filter_kind)) if interactive else 0)
	var sc=ScrollContainer.new();sc.size_flags_vertical=Control.SIZE_EXPAND_FILL;sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;parent.add_child(sc)
	if not interactive:sc.custom_minimum_size.y=330
	var content=col(sc,4);content.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	if interactive:stock_scroll=sc;stock_grid=content
	var refresh=func():
		if interactive:stock_query=query.text;filter_kind=kinds[f.selected]
		fill_inventory(content,query.text,kinds[f.selected],interactive)
	query.text_changed.connect(func(_text):refresh.call());f.item_selected.connect(func(_i):refresh.call());refresh.call()

func fill_inventory(content:VBoxContainer,query:String,kind:String,interactive:bool):
	for child in content.get_children():content.remove_child(child);child.queue_free()
	var keys=inv.keys();keys.sort();var shown=0
	for id in keys:
		if not data.items.has(id):continue
		var item=data.items[id];var k=item.kind
		if kind=="raw" and k not in ["structure","flavor"]:continue
		if kind=="food" and k!="food":continue
		if kind=="other" and k not in ["base","compound"]:continue
		if not query.strip_edges().is_empty() and not query.to_lower() in (item.name+" "+id).to_lower():continue
		var n=available(id)
		if interactive:
			var b=button(content,"%s   ×%d"%[item.name,n],select_item.bind(id),n>0 and (mode!="assembly" or k=="food"))
			b.alignment=HORIZONTAL_ALIGNMENT_LEFT;b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;b.tooltip_text=item.name+"\n"+item_detail(id)
			b.add_theme_color_override("font_color",Color(Data.COLORS[k]))
		else:
			var r=row(content,8);var l=label(r,item.name,14,INK);l.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS;l.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			label(r,"×%d"%int(inv[id]),14,GOLD);r.tooltip_text=item_detail(id)
		shown+=1
	if shown==0:wrap_label(content,"没有匹配的库存。",14,MUTED)

func open_inventory():
	var c=dialog("实验库存")
	wrap_label(c,"元素储备："+cost_text(elements),14,GOLD)
	render_inventory(c,false)

func render_lab(center:VBoxContainer):
	var head=row(center,6);label(head,"组织打印",22,ACCENT);space(head)
	compact_button(head,"分子组装",open_modules);compact_button(head,"生产蓝图",open_production);compact_button(head,"研究任务",open_research)
	var select=OptionButton.new();select.size_flags_horizontal=Control.SIZE_EXPAND_FILL;select.fit_to_longest_item=false;center.add_child(select)
	select.add_item("载入档案参考样本…")
	var refs:Array=[]
	for r in current().roles:
		for id in r.ids:
			if chemistry.profiles.has(id) and not refs.has(id):refs.append(id)
	if current().id=="icecream_cup":
		for id in ["b09_mea","cream","mango"]:
			if not refs.has(id):refs.append(id)
	for id in refs:select.add_item("档案参考 · "+data.items[id].name)
	var options=refs.duplicate()
	for id in chemistry.profiles:
		if id in refs:continue
		options.append(id);select.add_item(data.items[id].name if data.known.has(id) else "未鉴定参考样本 %02d"%options.size())
	select.item_selected.connect(func(i):if i>0:load_profile(options[i-1]))
	var work=row(center,10);work.size_flags_vertical=Control.SIZE_EXPAND_FILL
	var comp=fit_column(work,410,1.05)
	label(comp,"材料配比",18,INK)
	var h=row(comp,6);label(h,"材料",12,MUTED);space(h);label(h,"份数 / 库存",12,MUTED)
	var scroll=scroll_col(comp);value_labels.clear();molecule_bars.clear();mix_inputs.clear()
	var names=["水分","糖类","淀粉","蛋白质","脂质","膳食纤维","膜质","风味载体"]
	for i in range(8):
		var r=row(scroll,6)
		var l=label(r,names[i],14,INK);l.custom_minimum_size.x=80;l.tooltip_text=BondModel.MODULE_NAMES[i]
		var slider=HSlider.new();slider.min_value=0;slider.max_value=100;slider.step=1;slider.value=mixture[i];slider.size_flags_horizontal=Control.SIZE_EXPAND_FILL;r.add_child(slider)
		var num=SpinBox.new();num.min_value=0;num.max_value=100;num.step=1;num.value=mixture[i];num.custom_minimum_size.x=68;r.add_child(num);mix_inputs.append(num)
		var stock=label(r,"",12,MUTED);stock.custom_minimum_size.x=73;molecule_bars.append(stock)
		slider.value_changed.connect(func(v):num.set_value_no_signal(v);update_molecule(v,i))
		slider.drag_ended.connect(func(_changed):save_state())
		num.value_changed.connect(func(v):slider.set_value_no_signal(v);update_molecule(v,i);save_state())
	sep(comp);mix_status=wrap_label(comp,"",13,GOLD)
	var r=row(comp,6);button(r,"制造参数",open_structure_parameters).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	button(r,"通用参数",func():set_assembly(Tissue.default_config())).size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var preview=fit_column(work,325,0.95);label(preview,"样品预览",18,INK)
	var pv=scroll_col(preview)
	print_status=wrap_label(pv,"",16,ACCENT)
	section_preview=SectionPreview.new();pv.add_child(section_preview)
	structure_info=wrap_label(pv,"",13,INK)
	var metrics=GridContainer.new();metrics.columns=2;metrics.size_flags_horizontal=Control.SIZE_EXPAND_FILL;pv.add_child(metrics);metric_labels.clear()
	for k in Tissue.METRICS:metric_labels[k]=label(metrics,"",13,MUTED);metric_labels[k].size_flags_horizontal=Control.SIZE_EXPAND_FILL
	sep(pv);var f=row(pv,4);label(f,"风味组合",14,INK);space(f);compact_button(f,"调整",open_flavor_editor)
	flavor_info=wrap_label(pv,"",13,GOLD);resource_status=wrap_label(pv,"",12,MUTED)
	var actions=row(center,8);build_button=button(actions,"补齐缺少的分子",build_missing,true,false);build_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	print_button=button(actions,"打印食材",execute_print,true,true);print_button.size_flags_horizontal=Control.SIZE_EXPAND_FILL;update_print_preview()

func update_molecule(value:float,i:int):
	mixture[i]=int(value)
	if i<mix_inputs.size() and is_instance_valid(mix_inputs[i]):mix_inputs[i].set_value_no_signal(value)
	update_print_preview()

# Full-size workbench dialogs keep only the side panels scrollable.
func open_workbench(title:String,editor:Control):
	if is_instance_valid(popup):popup.hide();popup.queue_free()
	popup=AcceptDialog.new();popup.title=title;popup.ok_button_text="关闭";popup.size=Vector2i(1260,754);popup.max_size=Vector2i(1260,754);add_child(popup)
	var sc=ScrollContainer.new();sc.custom_minimum_size=Vector2(1200,660);sc.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;sc.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_SHOW_NEVER;popup.add_child(sc)
	editor.size_flags_horizontal=Control.SIZE_EXPAND_FILL;editor.size_flags_vertical=Control.SIZE_EXPAND_FILL;sc.add_child(editor)
	editor.setup(self);popup.popup_centered(Vector2i(1260,754))
	return popup

func open_machine():
	var editor=make_machine_editor();var window=open_workbench("炼金工厂 · 调度工作台",editor)
	window.visibility_changed.connect(func():if is_instance_valid(window) and not window.visible and is_instance_valid(editor.timer):editor.timer.stop())

func open_bond_editor():
	open_workbench("分子工程 · 程序工作台",WorkbenchMolecule.new())

func reset_progress():
	molecule_draft.clear();super.reset_progress()
