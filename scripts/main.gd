extends Control
const Model = preload("res://scripts/kitchen_model.gd")
const Food = preload("res://scripts/food_data.gd")
const Art = preload("res://scripts/art.gd")
const Card = preload("res://scripts/item_card.gd")
const Target = preload("res://scripts/drop_target.gd")
const Journal = preload("res://scripts/recipe_journal.gd")
const Advisor = preload("res://scripts/recipe_advisor.gd")
const INK := Color("101b25")
const PANEL := Color("202f3b")
const EDGE := Color("465a67")
const TEXT := Color("f2ebdb")
const MUTED := Color("a9bdc8")
const GOLD := Color("efc27d")
const GREEN := Color("92cd9c")
const RED := Color("e58c7b")
var game: RefCounted
var root_ui: Control
var ui_font: SystemFont
var selected_uid := -1
var needs_refresh := true
var guide_open := false
var guide_page := 0
const GUIDE_PAGE_SIZE := 8
var guide_mode := "journal"
var guide_cuisine_filter := "current"
var guide_selected_id := ""
var guide_entries: Array = []
var current_plans: Array = []
var profile: Journal
## Test scenes can select an in-memory journal before entering the tree.
var journal_path := Journal.DEFAULT_PATH
var notice_name := ""
var notice_remaining := 0.0
var notice_queue: Array[String] = []
var run_discoveries: Array[String] = []
var station_previews: Array = []
var station_bars: Array = []
var station_times: Array = []
var guest_bars: Array = []
var guest_times: Array = []
var clock_label: Label
var slot_previews: Array = []
var spin_left := 0.0
var spin_step := 0.0

func _ready() -> void:
	ui_font = SystemFont.new()
	ui_font.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","PingFang SC","WenQuanYi Micro Hei","Arial Unicode MS","Arial"])
	ui_font.allow_system_fallback = true
	var ui_theme := Theme.new()
	ui_theme.default_font = ui_font
	ui_theme.default_font_size = 16
	theme = ui_theme
	profile = Journal.new(journal_path)
	reset_game()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,Vector2(1440,900)),INK)
	# The top viewport suggests a ship's observation window behind the diners.
	draw_rect(Rect2(0,77,1440,208),Color("142734"))
	for i in range(68):
		var x := float((i * 137 + 33) % 1432)
		var y := float(82 + (i * 71) % 194)
		draw_circle(Vector2(x,y),1.0 + float(i%3)*0.25,Color("829da9"))
	draw_circle(Vector2(1267,112),94,Color("203d51"))
	draw_arc(Vector2(1267,112),109,0,TAU,80,Color("355469"),3.0,true)
	for x in [14,470,936,1418]:
		draw_line(Vector2(x,78),Vector2(x,285),Color("355261"),3.0,true)
	draw_rect(Rect2(0,78,1440,5),Color("4b6572"))
	draw_rect(Rect2(0,281,1440,5),Color("4b6572"))
	for y in [297,629,862]: draw_line(Vector2(24,y),Vector2(1416,y),Color("3b515e"),1.0,true)

func reset_game() -> void:
	game = null
	spin_left = 0.0
	guide_open = false
	mark_refresh()

func choose_cuisine(id: String) -> void:
	if Food.DATABASE.cuisine_by_id(id)==null: return
	if profile==null: profile = Journal.new(journal_path)
	game = Model.new(-1,profile,id)
	game.changed.connect(mark_refresh)
	game.recipe_discovered.connect(_on_recipe_discovered)
	selected_uid = -1
	guide_open = false
	guide_page = 0
	guide_mode = "journal"
	guide_cuisine_filter = "current"
	guide_selected_id = ""
	guide_entries.clear()
	current_plans.clear()
	notice_name = ""
	notice_remaining = 0.0
	notice_queue.clear()
	run_discoveries.clear()
	spin_left = 0.60
	spin_step = 0.0
	mark_refresh()

func mark_refresh() -> void:
	needs_refresh = true

func _process(delta: float) -> void:
	if game == null:
		if needs_refresh:
			needs_refresh = false
			build_cuisine_selection()
		return
	if not guide_open:
		game.tick(delta)
	if notice_remaining>0.0:
		notice_remaining = maxf(0.0,notice_remaining-delta)
		if notice_remaining==0.0:
			if not notice_queue.is_empty():
				notice_name = notice_queue.pop_front()
				notice_remaining = 4.0
			else: notice_name = ""
			mark_refresh()
	if spin_left > 0.0:
		spin_left = maxf(0.0,spin_left-delta)
		spin_step -= delta
		if spin_step <= 0.0:
			spin_step = 0.075
			animate_reels()
		if spin_left <= 0.0: needs_refresh = true
	# Keep the original drag source alive until the native drag operation ends.
	if needs_refresh and not get_viewport().gui_is_dragging():
		needs_refresh = false
		rebuild()
	update_timers()

func _unhandled_key_input(event: InputEvent) -> void:
	if game==null or not event is InputEventKey or not event.pressed or event.echo: return
	if event.keycode == KEY_SPACE and not guide_open:
		game.toggle_pause()
		get_viewport().set_input_as_handled()
	elif event.keycode == KEY_ESCAPE:
		if guide_open: guide_open = false
		else: selected_uid = -1
		mark_refresh()

func style(bg: Color, border: Color = EDGE, radius: int = 12, width: int = 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(radius)
	return box

func put(node: Control,parent: Control, r: Rect2) -> Control:
	parent.add_child(node)
	node.position = r.position
	node.size = r.size
	return node

func panel(parent: Control,r: Rect2,bg: Color = PANEL,border: Color = EDGE,radius: int = 12) -> Panel:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel",style(bg,border,radius))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	put(p,parent,r)
	return p

func txt(parent: Control,r: Rect2,content: String, size_px: int = 16, color: Color = TEXT, align: int = HORIZONTAL_ALIGNMENT_LEFT, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = content
	l.add_theme_font_size_override("font_size",size_px)
	l.add_theme_color_override("font_color",color)
	l.horizontal_alignment = align
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if wrap: l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else: l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	put(l,parent,r)
	return l

func btn(parent: Control,r: Rect2,content: String,callback: Callable,disabled: bool = false,primary: bool = false) -> Button:
	var b := Button.new()
	b.text = content
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",16)
	b.add_theme_stylebox_override("normal",style(Color("cfa668") if primary else Color("344955"),Color("f0c986") if primary else EDGE,8))
	b.add_theme_stylebox_override("hover",style(Color("e7c084") if primary else Color("4d6470"),GOLD,8))
	b.add_theme_stylebox_override("pressed",style(Color("a58046") if primary else Color("273b46"),GOLD,8))
	b.add_theme_stylebox_override("disabled",style(Color("26343d"),Color("384950"),8))
	b.add_theme_color_override("font_color",INK if primary else TEXT)
	b.add_theme_color_override("font_hover_color",INK if primary else TEXT)
	b.add_theme_color_override("font_pressed_color",INK if primary else TEXT)
	b.add_theme_color_override("font_disabled_color",Color("758991"))
	b.disabled = disabled
	put(b,parent,r)
	b.pressed.connect(callback)
	return b

func bar(parent: Control,r: Rect2,color: Color) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.max_value = 1.0
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("background",style(Color("111e27"),Color("354855"),4))
	b.add_theme_stylebox_override("fill",style(color,color,4,0))
	put(b,parent,r)
	return b

func icon_art(parent: Control,r: Rect2,key: String,color: Color,mode: String = "food",face: int = 0) -> Control:
	var art := Art.new()
	put(art,parent,r)
	art.setup(key,color,mode,face)
	return art

func food_card(parent: Control,r: Rect2,item: Dictionary,interactive: bool = true,compact: bool = false) -> Button:
	var c := Card.new()
	put(c,parent,r)
	c.setup(item,interactive and not game.paused,selected_uid == item.uid,ui_font,compact)
	if interactive:
		c.pressed.connect(select_item.bind(int(item.uid)))
	else:
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c

func select_item(item_uid: int) -> void:
	if game.phase != "service" or game.paused: return
	selected_uid = -1 if selected_uid == item_uid else item_uid
	mark_refresh()

func drop_station(item_uid: int,index: int) -> void:
	if game.place(item_uid,index): selected_uid = -1
	mark_refresh()

func drop_guest(item_uid: int,index: int) -> void:
	if game.serve(item_uid,index): selected_uid = -1
	mark_refresh()

func station_accept(item_uid: int,index: int) -> bool:
	return game.drop_error(item_uid,index) == ""

func guest_accept(item_uid: int,index: int) -> bool:
	return game.serve_error(item_uid,index) == ""

func selected_to_station(index: int) -> void:
	if selected_uid >= 0: drop_station(selected_uid,index)

func selected_to_guest(index: int) -> void:
	if selected_uid >= 0: drop_guest(selected_uid,index)

func show_guide() -> void:
	if guide_open:
		guide_open = false
		mark_refresh()
	else: open_guide("journal")

func open_guide(mode: String = "journal") -> void:
	guide_open = true
	guide_mode = mode
	guide_page = 0
	guide_selected_id = ""
	mark_refresh()

func _on_recipe_discovered(id: String,dish_name: String) -> void:
	run_discoveries.append(id)
	if notice_remaining>0.0: notice_queue.append(dish_name)
	else:
		notice_name = dish_name
		notice_remaining = 4.0
	mark_refresh()

func preview_name(preview: Dictionary) -> String:
	if preview.get("recognized",false) and not profile.has_recipe(preview.get("recipe_id","")):
		return "未知经典料理"
	return preview.name

func plan_count() -> int:
	var count := 0
	for plan in current_plans:
		if plan.available: count += 1
	return count

func rebuild() -> void:
	if selected_uid >= 0 and game.find_item(selected_uid).is_empty(): selected_uid = -1
	if is_instance_valid(root_ui):
		remove_child(root_ui)
		root_ui.queue_free()
	root_ui = Control.new()
	root_ui.name = "Interface"
	root_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	put(root_ui,self,Rect2(0,0,1440,900))
	station_bars.clear(); station_times.clear(); station_previews.clear(); guest_bars.clear(); guest_times.clear(); slot_previews.clear()
	if guide_open or (game.phase=="supply" and spin_left<=0.0):
		current_plans = Advisor.query(game.planning_inventory(),game.recipe_db)
	else: current_plans.clear()
	build_header()
	build_guests()
	build_stations()
	build_pantry()
	txt(root_ui,Rect2(26,864,790 if (notice_name!="" or profile.last_error!="") and not guide_open else 1388,30),game.message,17,GOLD)
	if game.phase == "supply": build_supply()
	elif game.phase in ["results","won","failed"]: build_results()
	if guide_open: build_guide()
	elif notice_name!="":
		var notice := panel(root_ui,Rect2(832,861,584,36),Color("2e493d"),GREEN,7)
		txt(notice,Rect2(12,2,560,32),"新菜谱发现！ %s · %d/%d" % [notice_name,profile.discovered_count(),Food.RECIPES.size()],18,GREEN,HORIZONTAL_ALIGNMENT_CENTER)
	elif profile.last_error!="":
		var warning := txt(root_ui,Rect2(820,864,594,30),"图鉴存档异常 · 打开图鉴查看",14,RED,HORIZONTAL_ALIGNMENT_RIGHT)
		warning.tooltip_text = profile.last_error

func build_cuisine_selection() -> void:
	if is_instance_valid(root_ui):
		remove_child(root_ui)
		root_ui.queue_free()
	root_ui = Control.new()
	root_ui.name = "CuisineSelection"
	put(root_ui,self,Rect2(0,0,1440,900))
	panel(root_ui,Rect2(0,0,1440,900),INK,INK,0)
	txt(root_ui,Rect2(40,36,1360,46),"食神号 / WOK EXPRESS",30,GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	txt(root_ui,Rect2(40,119,1360,70),"选择本次航程的菜系",42,TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	txt(root_ui,Rect2(40,192,1360,46),"每个菜系共享基础食材，并拥有自己的专属食材、调味和菜谱。",20,MUTED,HORIZONTAL_ALIGNMENT_CENTER)
	var cuisines: Array = Food.DATABASE.cuisines
	var scroll := ScrollContainer.new()
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	put(scroll,root_ui,Rect2(84,265,1272,500))
	var lineup := HBoxContainer.new()
	lineup.add_theme_constant_override("separation",18)
	scroll.add_child(lineup)
	for cuisine in cuisines:
		var scope := Food.DATABASE.for_cuisine(cuisine.id)
		var accent: Color = {"sichuan":RED,"cantonese":GREEN,"shandong":GOLD}.get(cuisine.id,GOLD)
		var tile := PanelContainer.new()
		tile.name = "CuisineCard_"+cuisine.id
		tile.custom_minimum_size = Vector2(412,474)
		tile.add_theme_stylebox_override("panel",style(PANEL,EDGE,16))
		lineup.add_child(tile)
		var body := _cuisine_column(tile,20,10)
		_cuisine_label(body,cuisine.name,36,accent,52,HORIZONTAL_ALIGNMENT_CENTER)
		var description := _cuisine_label(body,cuisine.description,20,TEXT,64,HORIZONTAL_ALIGNMENT_CENTER)
		description.name = "CuisineDescription_"+cuisine.id
		var spices: Array = []
		var foods: Array = []
		for item in scope.ingredient_entries:
			if item.cuisine_id!=cuisine.id: continue
			if item.category=="spice": spices.append(item.display_name)
			else: foods.append(item.display_name)
		var details := PanelContainer.new()
		details.add_theme_stylebox_override("panel",style(Color("172731"),EDGE,8))
		body.add_child(details)
		var details_body := _cuisine_column(details,12,5)
		_cuisine_label(details_body,"专属调料",16,MUTED,22)
		var spice_names := _cuisine_label(details_body,"、".join(spices),19,accent,42)
		spice_names.name = "CuisineSpices_"+cuisine.id
		details_body.add_child(HSeparator.new())
		_cuisine_label(details_body,"专属食材",16,MUTED,22)
		var food_names := _cuisine_label(details_body,"、".join(foods),19,TEXT,28)
		food_names.name = "CuisineFood_"+cuisine.id
		var count := _cuisine_label(body,"本局 %d 道经典菜谱" % scope.recipe_entries.size(),20,TEXT,32,HORIZONTAL_ALIGNMENT_CENTER)
		count.name = "CuisineCount_"+cuisine.id
		var spacer := Control.new()
		spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
		spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		body.add_child(spacer)
		var pick := btn(body,Rect2(0,0,364,57),"选择"+cuisine.name,choose_cuisine.bind(cuisine.id),false,true)
		pick.custom_minimum_size.y = 57
		pick.name = "ChooseCuisine_"+cuisine.id
	txt(root_ui,Rect2(40,778,1360,56),"菜系在本次航程固定。全部菜系使用相同的工位、烹饪和计分规则。",17,MUTED,HORIZONTAL_ALIGNMENT_CENTER)

# Container layout keeps wrapped labels and their siblings in flow, even when
# the font fallback or the contents change.
func _cuisine_column(parent: Container, inset: int, separation: int) -> VBoxContainer:
	var margin := MarginContainer.new()
	for edge in ["margin_left","margin_right","margin_top","margin_bottom"]:
		margin.add_theme_constant_override(edge,inset)
	parent.add_child(margin)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation",separation)
	margin.add_child(content)
	return content

func _cuisine_label(parent: VBoxContainer, value: String, font_size: int, color: Color, height: float, alignment: int = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size",font_size)
	label.add_theme_color_override("font_color",color)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.custom_minimum_size.y = height
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label

func build_header() -> void:
	panel(root_ui,Rect2(0,0,1440,76),Color("14222e"),Color("344957"),0)
	txt(root_ui,Rect2(25,8,358,35),"食神号  /  WOK EXPRESS",26,GOLD)
	txt(root_ui,Rect2(27,43,350,22),"%s航程  ·  第 %d / %d 站" % [game.cuisine_name(),game.day,Model.MAX_DAY],14,MUTED)
	var phase_label: String = {"supply":"补给准备","service":"营业中","results":"营业结算","won":"航程成功","failed":"航程结束"}.get(game.phase,"准备")
	txt(root_ui,Rect2(417,11,186,26),str(phase_label),20,GREEN)
	clock_label = txt(root_ui,Rect2(417,40,190,21),"",15,MUTED)
	txt(root_ui,Rect2(610,13,145,23),"金币  %d" % game.coins,19,GOLD)
	txt(root_ui,Rect2(610,40,165,21),"口碑  %d / 4" % maxi(0,game.reputation),15,GREEN if game.reputation > 1 else RED)
	txt(root_ui,Rect2(782,15,166,22),"满意食客  %d / 6" % game.total_happy,18,TEXT)
	txt(root_ui,Rect2(782,40,166,20),"累计料理分  %d" % game.total_points,14,MUTED)
	btn(root_ui,Rect2(970,19,160,39),"图鉴 %d/%d" % [profile.discovered_count(),Food.RECIPES.size()],show_guide)
	btn(root_ui,Rect2(1141,19,122,39),"继续 [空格]" if game.paused else "暂停 [空格]",game.toggle_pause,game.phase != "service")
	btn(root_ui,Rect2(1275,19,140,39),"提前结算",game.finish_early,game.phase != "service")

func build_guests() -> void:
	for i in range(3):
		var g: Dictionary = game.guests[i]
		var p := Target.new()
		p.add_theme_stylebox_override("panel",style(Color("20333e"),Color(g.color).darkened(0.45),14))
		p.accept_drop = guest_accept.bind(i)
		p.perform_drop = drop_guest.bind(i)
		put(p,root_ui,Rect2(24+i*466,94,460,179))
		var hidden: bool = g.status == "incoming"
		if hidden:
			icon_art(p,Rect2(15,30,100,100),"",Color("65818d"),"guest",1)
			txt(p,Rect2(130,20,305,35),"即将到站",24,MUTED)
			txt(p,Rect2(130,62,305,33),"新食客的口味将在到站后公开",16,MUTED)
		else:
			icon_art(p,Rect2(13,17,105,112),"",Color(g.color),"guest",g.face)
			txt(p,Rect2(132,9,310,32),"%s  ·  %s" % [g.name,g.species],22,TEXT)
			txt(p,Rect2(132,43,310,26),"偏好  " + "  /  ".join(g.needs),17,GOLD)
			if g.avoid != "": txt(p,Rect2(132,73,310,22),"忌口  " + g.avoid,14,RED)
			else: txt(p,Rect2(132,73,310,22),"无特殊忌口",14,MUTED)
			if g.status == "served":
				txt(p,Rect2(132,104,306,32),"%s  ·  %d%%" % [g.dish,g.score],19,GREEN if g.score>=70 else RED)
			elif g.status == "missed": txt(p,Rect2(132,104,306,32),"已离开  ·  口碑 -1",19,RED)
			else:
				var selected: Dictionary = game.find_item(selected_uid)
				var hint := "拖入成品料理"
				if not selected.is_empty() and selected.kind == "dish":
					var rating := Food.score(selected,g)
					hint = "预计 %d%% · %d分" % [rating,Food.earned_points(selected,rating)]
				txt(p,Rect2(132,101,175,27),hint,14,MUTED)
				btn(p,Rect2(310,98,132,35),"上菜",selected_to_guest.bind(i),selected_uid<0 or not guest_accept(selected_uid,i),true)
		var pb := bar(p,Rect2(15,146,430,10),GREEN if g.status != "missed" else RED)
		var tim := txt(p,Rect2(16,158,428,17),"",12,MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
		guest_bars.append(pb); guest_times.append(tim)

func build_stations() -> void:
	txt(root_ui,Rect2(25,294,800,31),"厨房工位",22,TEXT)
	txt(root_ui,Rect2(800,296,613,25),"独立计时  ·  成品不会烧焦，取出后继续使用",15,MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in range(3):
		var station: Dictionary = game.stations[i]
		var preview: Dictionary = {}
		if station.id != "board" and not station.inputs.is_empty():
			preview = Food.cook(station.inputs,station.id,-1,game.recipe_db)
		station_previews.append(preview)
		var p := Target.new()
		p.add_theme_stylebox_override("panel",style(PANEL,EDGE,14))
		p.accept_drop = station_accept.bind(i)
		p.perform_drop = drop_station.bind(i)
		put(p,root_ui,Rect2(24+i*466,331,460,285))
		icon_art(p,Rect2(14,9,72,69),station.id,Color("b5c0bd"),"station")
		txt(p,Rect2(92,11,260,32),station.name + "  ·  Lv.%d" % (game.upgrades[station.id]+1),21,TEXT)
		var info := "单张生料，选择切配形式" if station.id == "board" else "最多 %d 张，可复烹一次" % station.capacity
		if not preview.is_empty():
			info = "%s · %d 分" % [("经典菜谱" if profile.has_recipe(preview.recipe_id) else "未知经典料理") if preview.recognized else "创意料理",preview.points]
		txt(p,Rect2(92,43,278,24),info,14,MUTED)
		var state_name: String = {"empty":"空闲","loading":"装料","working":"加工中","ready":"已完成"}[station.state]
		if station.id == "board" and station.state == "loading": state_name = "待切配"
		txt(p,Rect2(350,10,95,28),state_name,16,GREEN if station.state == "ready" else GOLD,HORIZONTAL_ALIGNMENT_RIGHT)
		var bay := panel(p,Rect2(12,79,436,113),Color("14232d"),Color("3e555f"),8)
		if station.state == "ready":
			food_card(bay,Rect2(8,6,103,100),station.output,true,true)
			txt(bay,Rect2(123,10,300,30),station.output.name,21,GREEN)
			txt(bay,Rect2(123,42,300,27),"  /  ".join(station.output.tags),14,GOLD)
			var result_hint := "拖动成品，或点击收取到食材架"
			if station.output.kind == "dish":
				result_hint = "%d分 · %d道热加工 · %s" % [station.output.points,station.output.heat_steps,"可复烹一次" if station.output.heat_steps==1 else "可上菜"]
			txt(bay,Rect2(123,75,300,25),result_hint,14,GOLD if station.output.kind=="dish" else MUTED)
		elif station.inputs.is_empty():
			txt(bay,Rect2(12,15,412,45),"拖放食材到这里",22,Color("839ba7"),HORIZONTAL_ALIGNMENT_CENTER)
			txt(bay,Rect2(12,63,412,27),"生料须先切配" if station.id != "board" else "切配完成后可送往炒锅或炖锅",14,MUTED,HORIZONTAL_ALIGNMENT_CENTER)
		elif station.id == "board":
			var raw: Dictionary = station.inputs[0]
			food_card(bay,Rect2(8,6,103,100),raw,false,true)
			if station.state == "loading":
				# Only show forms actually supported by the loaded food.
				var options: Dictionary = Food.cut_options(raw)
				txt(bay,Rect2(122,3,305,23),"选择切法 · 细切可缩短后续烹饪",13,MUTED)
				var j := 0
				for shape in options:
					var cut_time := Food.cut_seconds(station.base_duration,shape)
					var label_text := "%s %.1fs" % [Food.CUT_FORMS[shape].label,cut_time]
					btn(bay,Rect2(122+(j%2)*151,28+int(j/2.0)*39,146,34),label_text,game.select_cut.bind(i,shape),game.paused,station.cut_shape==shape)
					j += 1
			else:
				var result_name: String = Food.CATALOG[raw.key].cuts[station.cut_shape]
				txt(bay,Rect2(123,11,300,30),"%s → %s" % [raw.name,result_name],20,GREEN)
				txt(bay,Rect2(123,45,300,24),Food.CUT_FORMS[station.cut_shape].label + " · 加工中",16,GOLD)
				txt(bay,Rect2(123,75,300,24),"完成后取出，可继续烹饪",14,MUTED)
		else:
			for j in range(station.inputs.size()):
				food_card(bay,Rect2(8+j*105,7,99,99),station.inputs[j],false,true)
		var pb := bar(p,Rect2(14,204,432,12),Color("dfad70") if station.id == "wok" else GREEN if station.id == "board" else Color("88bdcf"))
		var tim := txt(p,Rect2(14,218,432,20),"",13,MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
		station_bars.append(pb); station_times.append(tim)
		btn(p,Rect2(14,242,138,33),"放入所选",selected_to_station.bind(i),selected_uid<0 or not station_accept(selected_uid,i))
		if station.state == "ready":
			btn(p,Rect2(162,242,284,33),"收取成品",game.collect.bind(i),game.paused,true)
		else:
			var can_start: bool = not game.paused and station.state == "loading" and (station.cut_shape != "" if station.id=="board" else Food.cook_error(station.inputs,station.id)=="")
			btn(p,Rect2(162,242,138,33),"开始切配" if station.id == "board" else "开始烹饪",game.start_station.bind(i),not can_start,true)
			btn(p,Rect2(310,242,136,33),"退回食材",game.unload.bind(i),game.paused or station.state != "loading")

func build_pantry() -> void:
	var p := panel(root_ui,Rect2(24,639,1392,215),Color("1c2933"),EDGE,14)
	txt(p,Rect2(14,6,330,30),"食材架  /  %d 张" % game.pantry.size(),21,TEXT)
	var selection: Dictionary = game.find_item(selected_uid)
	var hint := "拖拽卡牌到工位；也可点击选中后使用工位按钮。"
	if not selection.is_empty(): hint = "已选：%s  ·  %s" % [selection.name,"  /  ".join(selection.tags)]
	txt(p,Rect2(360,7,820,29),hint,15,GOLD if not selection.is_empty() else MUTED,HORIZONTAL_ALIGNMENT_RIGHT)
	btn(p,Rect2(1203,5,172,33),"查询可制作",open_guide.bind("available"),game.phase!="service")
	for i in range(game.pantry.size()):
		# Maximum supply is 12 items; processing preserves or reduces the count.
		food_card(p,Rect2(12+i*114,46,106,138),game.pantry[i])
	if game.pantry.is_empty():
		txt(p,Rect2(14,55,1363,110),"补给确认后，食材将出现在这里。" if game.phase == "supply" else "当前食材架为空；检查其他工位的成品。",21,MUTED,HORIZONTAL_ALIGNMENT_CENTER)
	txt(p,Rect2(15,188,1360,21),"操作：拖放 / 点击选中   ·   空格暂停   ·   Esc 取消选择或关闭指南",13,MUTED)

func overlay() -> Control:
	var layer := Control.new()
	put(layer,root_ui,Rect2(0,0,1440,900))
	var shadow := ColorRect.new()
	shadow.color = Color(0.025,0.048,0.065,0.88)
	shadow.mouse_filter = Control.MOUSE_FILTER_STOP
	put(shadow,layer,Rect2(0,0,1440,900))
	return layer

func supply_reroll() -> void:
	if spin_left > 0.0: return
	if game.reroll():
		spin_left = 0.60
		spin_step = 0.0
		mark_refresh()

func build_supply() -> void:
	var layer := overlay()
	var p := panel(layer,Rect2(150,76,1140,748),Color("1b2c37"),Color("8b7757"),16)
	txt(p,Rect2(28,18,720,49),"食材补给机",34,GOLD)
	txt(p,Rect2(30,66,1065,28),"%s  ·  第 %d 站  ·  仅抽取公共和本菜系食材" % [game.cuisine_name(),game.day],17,MUTED)
	txt(p,Rect2(860,22,250,38),"剩余重抽  %d" % game.rerolls,23,GREEN,HORIZONTAL_ALIGNMENT_RIGHT)
	btn(p,Rect2(860,61,250,30),"补给抽取中…" if spin_left>0 else "可制作 %d 道  ·  查看" % plan_count(),open_guide.bind("available"),spin_left>0)
	var guest_preview := "%s：%s    |    %s：%s    |    第三位待到站" % [game.guests[0].name," / ".join(game.guests[0].needs),game.guests[1].name," / ".join(game.guests[1].needs)]
	var preview := panel(p,Rect2(28,108,1084,48),Color("273e49"),Color("4b626a"),7)
	txt(preview,Rect2(12,6,1060,36),"预告食客  ·  " + guest_preview,17,TEXT)
	for i in range(3):
		var col := panel(p,Rect2(28+i*365,174,354,458),Color("13242e"),GOLD if game.locks[i] else Color("53636a"),10)
		txt(col,Rect2(11,7,332,38),["主食材","配菜","调味料"][i],22,GOLD,HORIZONTAL_ALIGNMENT_CENTER)
		for j in range(4):
			var key: String = game.reels[i][j]
			var d: Dictionary = Food.CATALOG[key]
			var reel_slot := panel(col,Rect2(12,51+j*85,330,77),Color("263b46"),Color("3e5762"),7)
			var a := icon_art(reel_slot,Rect2(12,5,70,67),key,Color(d.color))
			var n := txt(reel_slot,Rect2(91,8,226,34),d.name,21,TEXT)
			var tags := txt(reel_slot,Rect2(91,44,229,23),"  /  ".join(d.tags),13,MUTED)
			slot_previews.append({"name":n,"tags":tags,"art":a,"column":i})
		btn(col,Rect2(12,399,330,43),"已锁定  ·  点击解锁" if game.locks[i] else "锁定本组",game.lock_reel.bind(i),spin_left>0.0,game.locks[i])
	txt(p,Rect2(30,637,1080,27),"重抽时食客偏好将匹配新补给。确认后不再刷新。菜谱查询按单道菜独立估算。",15,MUTED)
	btn(p,Rect2(29,675,510,48),"重抽未锁定转轮  (%d)" % game.rerolls,supply_reroll,spin_left>0.0 or game.rerolls<=0 or (game.locks[0] and game.locks[1] and game.locks[2]))
	btn(p,Rect2(555,675,556,48),"确认补给 · 开始营业",game.start_service,spin_left>0.0,true)

func animate_reels() -> void:
	if game.phase != "supply": return
	for row in slot_previews:
		var col: int = row.column
		if game.locks[col] or not is_instance_valid(row.name): continue
		var pool: Array = game.supply_pools()[col]
		var key: String = pool[randi_range(0,pool.size()-1)]
		var d: Dictionary = Food.CATALOG[key]
		row.name.text = d.name
		row.tags.text = "  /  ".join(d.tags)
		row.art.setup(key,Color(d.color))

func build_results() -> void:
	var layer := overlay()
	var p := panel(layer,Rect2(210,113,1020,674),Color("20303b"),Color("8b7757"),16)
	var final: bool = game.phase != "results"
	var title := "航程成功" if game.phase == "won" else "航程结束" if game.phase == "failed" else "第 %d 站 · 营业结算" % game.day
	txt(p,Rect2(28,20,964,50),title,34,GOLD,HORIZONTAL_ALIGNMENT_CENTER)
	btn(p,Rect2(806,24,184,39),"料理图鉴 %d/%d"%[profile.discovered_count(),Food.RECIPES.size()],show_guide)
	txt(p,Rect2(29,75,962,37),game.message,19,TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	var stats := ["满意食客\n%d / 3" % game.day_happy,"本轮收入\n+%d 金币" % game.day_earned,"剩余口碑\n%d / 4" % maxi(0,game.reputation),"本轮料理分\n%d" % game.day_points]
	for i in range(stats.size()):
		var tile := panel(p,Rect2(30+i*243,127,232,97),Color("162630"),EDGE,9)
		txt(tile,Rect2(5,8,222,78),stats[i],22,GOLD if i==1 else TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	if final:
		txt(p,Rect2(30,258,960,130),"星际航线结束 · 总料理分 %d\n累计上菜 %d 份 · 满意食客 %d 位 · 余款 %d 金币" % [game.total_points,game.total_served,game.total_happy,game.coins],24,TEXT,HORIZONTAL_ALIGNMENT_CENTER)
		txt(p,Rect2(30,399,960,60),"目标：在三次营业中服务至少六位满意食客，并保住口碑。",18,MUTED,HORIZONTAL_ALIGNMENT_CENTER)
		txt(p,Rect2(30,470,960,42),"本次航程新发现 %d 道菜谱 · 图鉴记录跨航程保留" % run_discoveries.size(),20,GREEN,HORIZONTAL_ALIGNMENT_CENTER)
		btn(p,Rect2(230,537,560,61),"开启新的航程",reset_game,false,true)
	else:
		txt(p,Rect2(30,242,960,32),"厨房升级  ·  可用金币 %d" % game.coins,22,GOLD)
		var entries: Array = []
		for key in ["board","wok","pot","supply"]:
			var data: Dictionary = Food.EQUIPMENT[key]
			entries.append([key,data.upgrade_name,data.upgrade_description])
		for i in range(entries.size()):
			var e: Array = entries[i]
			var tile := panel(p,Rect2(30+(i%2)*489,286+int(i/2.0)*102,474,92),Color("162630"),EDGE,9)
			txt(tile,Rect2(12,6,270,31),"%s  ·  Lv.%d" % [e[1],game.upgrades[e[0]]],19,TEXT)
			txt(tile,Rect2(12,43,270,32),e[2],15,MUTED)
			btn(tile,Rect2(297,22,164,45),"购买  %d G" % game.upgrade_cost(e[0]),game.buy_upgrade.bind(e[0]),game.coins<game.upgrade_cost(e[0]) or game.upgrades[e[0]]>=Food.EQUIPMENT[e[0]].max_upgrade,true)
		btn(p,Rect2(30,527,960,62),"前往下一站  /  重新抽取食材",game.next_day,false,true)
		txt(p,Rect2(30,599,960,37),"未使用的食材在离站时清空；升级和金币保留。",15,MUTED,HORIZONTAL_ALIGNMENT_CENTER)

func change_guide_page(delta: int) -> void:
	guide_page = clampi(guide_page+delta,0,maxi(0,ceili(guide_entries.size()/float(GUIDE_PAGE_SIZE))-1))
	guide_selected_id = ""
	mark_refresh()

func _find_guide_plan(id: String) -> Dictionary:
	for plan in current_plans:
		if plan.id==id: return plan
	return {}

func _prepare_guide_entries() -> void:
	guide_entries.clear()
	for recipe in Food.RECIPES:
		if guide_mode!="journal" or guide_cuisine_filter=="current":
			if game.recipe_db!=null and Food.recipe_by_id(recipe.id,game.recipe_db).is_empty(): continue
		elif guide_cuisine_filter!="all" and recipe.get("cuisine_id","")!=("" if guide_cuisine_filter=="public" else guide_cuisine_filter): continue
		var plan := _find_guide_plan(recipe.id)
		if guide_mode=="available" and not plan.get("available",false): continue
		if guide_mode=="missing" and (not plan.get("possible",false) or plan.get("available",false) or plan.get("uncertain",false)): continue
		guide_entries.append({"recipe":recipe,"plan":plan})
	if guide_mode=="missing":
		guide_entries.sort_custom(func(a,b):
			if a.plan.missing_count!=b.plan.missing_count: return a.plan.missing_count<b.plan.missing_count
			return a.recipe.id<b.recipe.id)
	guide_page = clampi(guide_page,0,maxi(0,ceili(guide_entries.size()/float(GUIDE_PAGE_SIZE))-1))
	var page_items := guide_entries.slice(guide_page*GUIDE_PAGE_SIZE,(guide_page+1)*GUIDE_PAGE_SIZE)
	var selected_exists := false
	for entry in page_items:
		if entry.recipe.id==guide_selected_id: selected_exists = true
	if not selected_exists:
		guide_selected_id = page_items[0].recipe.id if not page_items.is_empty() else ""

func _guide_select(id: String) -> void:
	guide_selected_id = id
	mark_refresh()

func _guide_status(plan: Dictionary,discovered: bool) -> String:
	if plan.is_empty() and game.phase in ["supply","service"]: return "非本局菜谱"
	if game.phase not in ["supply","service"]: return "已发现" if discovered else "待探索"
	if plan.get("available",false): return "可制作 · "+("已发现" if discovered else "待探索")
	if plan.get("uncertain",false): return "组合待验证"
	if plan.get("possible",false): return "缺 %d 张卡" % plan.missing_count
	return "当前不可命中"

func _guide_tile(parent: Control,r: Rect2,entry: Dictionary) -> void:
	var recipe: Dictionary = entry.recipe
	var plan: Dictionary = entry.plan
	var known := profile.has_recipe(recipe.id)
	var selected: bool = recipe.id==guide_selected_id
	var tile := btn(parent,r,"",_guide_select.bind(recipe.id))
	tile.name = "RecipeEntry_"+recipe.id
	tile.tooltip_text = (recipe.name if known else Advisor.hint(recipe))+" · "+_guide_status(plan,known)
	tile.add_theme_stylebox_override("normal",style(Color("324441") if selected else Color("182a34"),GOLD if selected else EDGE,8,2 if selected else 1))
	tile.add_theme_stylebox_override("hover",style(Color("344955"),GOLD,8))
	if known:
		var icon := Food.illustration({"kind":"dish","recipe_id":recipe.id})
		if icon!=null:
			var texture := TextureRect.new()
			texture.texture = icon
			texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
			put(texture,tile,Rect2(8,4,52,52))
		else: icon_art(tile,Rect2(8,4,52,52),"dish",GOLD)
	else:
		var locked := panel(tile,Rect2(9,6,48,48),Color("101f29"),Color("40535e"),8)
		txt(locked,Rect2(0,0,48,48),"?",30,MUTED,HORIZONTAL_ALIGNMENT_CENTER)
	var name_text: String = recipe.name if known else "未知料理"
	txt(tile,Rect2(69,4,285,25),name_text,18,TEXT if known else MUTED)
	var info := "制作 %d 次 · 最高 %d 分" % [profile.records[recipe.id].cooked,profile.records[recipe.id].best_points] if known else Advisor.hint(recipe)
	var sub := txt(tile,Rect2(69,30,425,22),info,13,MUTED)
	sub.tooltip_text = info
	txt(tile,Rect2(347,5,150,23),_guide_status(plan,known),14,GREEN if plan.get("available",false) else GOLD if plan.get("possible",false) else MUTED,HORIZONTAL_ALIGNMENT_RIGHT)

func _full_stage_text(recipe: Dictionary) -> String:
	var ingredients: Array = []
	if recipe.has("from"): ingredients.append(Food.recipe_by_id(recipe.from).get("name","前置料理"))
	for key in recipe.need:
		var data: Dictionary = Food.CATALOG[key]
		var shape: String = recipe.shapes.get(key,"")
		var name: String = data.cuts.get(shape,data.name)
		if shape=="" and not data.cuts.is_empty(): name += "（任意切法）"
		ingredients.append(name)
	return " + ".join(ingredients)

func _guide_detail(parent: Control,entry: Dictionary) -> void:
	if entry.is_empty():
		txt(parent,Rect2(24,94,572,250),"当前筛选下没有菜谱。

可切换到图鉴，查看探索线索。",20,MUTED,HORIZONTAL_ALIGNMENT_CENTER,true)
		return
	var recipe: Dictionary = entry.recipe
	var plan: Dictionary = entry.plan
	var known := profile.has_recipe(recipe.id)
	if not known:
		var mystery := panel(parent,Rect2(22,20,98,98),Color("101f29"),Color("4b626a"),12)
		txt(mystery,Rect2(0,0,98,98),"?",52,MUTED,HORIZONTAL_ALIGNMENT_CENTER)
		txt(parent,Rect2(140,21,450,40),"未发现的料理",27,GOLD)
		txt(parent,Rect2(140,67,450,43),_guide_status(plan,false),19,GREEN if plan.get("available",false) else MUTED)
		txt(parent,Rect2(23,143,574,37),"探索线索",21,TEXT)
		txt(parent,Rect2(23,193,574,83),Advisor.hint(recipe),20,GOLD,HORIZONTAL_ALIGNMENT_LEFT,true)
		var advice := "原料齐全，尝试不同食材、调味与切法。"
		if game.phase not in ["supply","service"]: advice = "进入下一站补给后尝试发现这道菜。"
		elif plan.is_empty(): advice = "这道菜属于其他菜系，在对应航程中探索。"
		elif not plan.get("available",false):
			advice = "可在补给阶段调整转轮，或尝试不同切配、烹饪组合。"
		txt(parent,Rect2(23,306,574,110),advice+"

首次实际完成经典料理后，图鉴将公开名称、完整配方和制作记录。",18,MUTED,HORIZONTAL_ALIGNMENT_LEFT,true)
		return
	var icon := Food.illustration({"kind":"dish","recipe_id":recipe.id})
	if icon!=null:
		var texture := TextureRect.new()
		texture.texture = icon
		texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		put(texture,parent,Rect2(22,20,98,98))
	else: icon_art(parent,Rect2(22,20,98,98),"dish",GOLD)
	txt(parent,Rect2(140,18,450,35),recipe.name,26,GOLD)
	var record: Dictionary = profile.records[recipe.id]
	txt(parent,Rect2(140,57,450,26),"制作 %d 次   ·   最高料理分 %d" % [record.cooked,record.best_points],17,TEXT)
	txt(parent,Rect2(140,86,450,26),_guide_status(plan,true),17,GREEN if plan.get("available",false) else MUTED)
	txt(parent,Rect2(23,133,574,28),"完整配方",20,TEXT)
	var chain: Array = [recipe]
	if recipe.has("from"):
		var previous := Food.recipe_by_id(recipe.from)
		if not previous.is_empty(): chain.push_front(previous)
	for i in range(chain.size()):
		var stage: Dictionary = chain[i]
		var stage_panel := panel(parent,Rect2(22,166+i*75,576,69),Color("152731"),EDGE,8)
		txt(stage_panel,Rect2(11,3,552,24),"阶段 %d  ·  %s → %s" % [i+1,Food.EQUIPMENT[stage.station].name,stage.name],16,GOLD)
		txt(stage_panel,Rect2(11,29,552,34),_full_stage_text(stage),14,TEXT,HORIZONTAL_ALIGNMENT_LEFT,true)
	txt(parent,Rect2(23,324,574,28),"当前库存分析",20,TEXT)
	if game.phase not in ["supply","service"]:
		txt(parent,Rect2(23,360,574,114),"进入补给或营业阶段后可查询当前食材能否制作此菜。",17,MUTED,HORIZONTAL_ALIGNMENT_LEFT,true)
	elif plan.is_empty():
		txt(parent,Rect2(23,359,574,114),"这道菜不属于本次航程；选择对应菜系后即可制作。",17,MUTED,HORIZONTAL_ALIGNMENT_LEFT,true)
	elif plan.get("available",false):
		var lines: Array = []
		if plan.prior_name!="": lines.append("直接使用现有成品："+plan.prior_name)
		for stage in plan.stages:
			var names: Array = []
			for need in stage.requirements: names.append(need.name)
			lines.append(Food.EQUIPMENT[stage.station].name+"： "+" + ".join(names))
		lines.append("仍需切配 %d 张卡 · 可行切法示例" % plan.prep_count)
		txt(parent,Rect2(23,360,574,124),"
".join(lines),16,GREEN,HORIZONTAL_ALIGNMENT_LEFT,true)
	elif plan.get("uncertain",false):
		txt(parent,Rect2(23,359,574,114),"切法组合过多，尚不能确认当前库存能否命中。",17,MUTED,HORIZONTAL_ALIGNMENT_LEFT,true)
	elif plan.get("possible",false):
		txt(parent,Rect2(23,359,574,80),"缺少 "+Advisor.missing_text(plan.missing)+"
（包括已切成不兼容形式的食材）",17,RED,HORIZONTAL_ALIGNMENT_LEFT,true)
	else:
		txt(parent,Rect2(23,359,574,114),"目前无法用该配方命中目标料理，可能被更具体的配方覆盖。",17,MUTED,HORIZONTAL_ALIGNMENT_LEFT,true)
	var note := "无需先解锁即可自由制作，不影响料理评分。"
	if plan.get("available",false) and game.phase in ["supply","service"]:
		var guests: Array = []
		for guest in game.guests:
			if guest.status=="waiting": guests.append("%s %d%%"%[guest.name,Food.score(plan.dish,guest)])
		if not guests.is_empty(): note = "预计满意度："+ "  ·  ".join(guests)
	txt(parent,Rect2(23,495,574,42),note,14,MUTED,HORIZONTAL_ALIGNMENT_LEFT,true)

func build_guide() -> void:
	_prepare_guide_entries()
	var layer := overlay()
	var p := panel(layer,Rect2(100,60,1240,780),Color("21343e"),Color("a18d69"),14)
	txt(p,Rect2(29,15,890,49),"星际料理图鉴",31,GOLD)
	btn(p,Rect2(1050,21,160,42),"关闭  [Esc]",show_guide,false,true)
	btn(p,Rect2(30,78,168,40),"料理图鉴",set_guide_mode.bind("journal"),false,guide_mode=="journal")
	var active: bool = game.phase in ["supply","service"]
	btn(p,Rect2(208,78,208,40),"可制作 %d 道"%plan_count(),set_guide_mode.bind("available"),not active,guide_mode=="available")
	btn(p,Rect2(426,78,150,40),"缺料查询",set_guide_mode.bind("missing"),not active,guide_mode=="missing")
	var filter := OptionButton.new()
	filter.add_theme_font_size_override("font_size",16)
	var choices: Array = [["current","本局菜谱"],["all","全部菜系"],["public","公共菜谱"]]
	for cuisine in Food.DATABASE.cuisines: choices.append([cuisine.id,cuisine.name])
	for i in range(choices.size()):
		filter.add_item(choices[i][1])
		filter.set_item_metadata(i,choices[i][0])
		if choices[i][0]==guide_cuisine_filter: filter.select(i)
	filter.disabled = guide_mode!="journal"
	filter.item_selected.connect(func(i): set_guide_cuisine(str(filter.get_item_metadata(i))))
	put(filter,p,Rect2(586,78,150,40))
	txt(p,Rect2(750,76,460,27),"已发现 %d / %d" % [profile.discovered_count(),Food.RECIPES.size()],20,GREEN,HORIZONTAL_ALIGNMENT_RIGHT)
	var progress := bar(p,Rect2(862,111,348,8),GREEN)
	progress.value = float(profile.discovered_count())/maxi(1,Food.RECIPES.size())
	var left := panel(p,Rect2(30,140,540,554),Color("152630"),EDGE,10)
	var right := panel(p,Rect2(590,140,620,554),Color("192c37"),EDGE,10)
	var page_count := maxi(1,ceili(guide_entries.size()/float(GUIDE_PAGE_SIZE)))
	txt(left,Rect2(14,6,210,27),"%d 道菜谱" % guide_entries.size(),15,MUTED)
	btn(left,Rect2(280,6,75,29),"上一页",change_guide_page.bind(-1),guide_page==0)
	txt(left,Rect2(361,6,90,29),"%d / %d"%[guide_page+1,page_count],15,TEXT,HORIZONTAL_ALIGNMENT_CENTER)
	btn(left,Rect2(454,6,75,29),"下一页",change_guide_page.bind(1),guide_page>=page_count-1)
	var chosen: Dictionary = {}
	for j in range(GUIDE_PAGE_SIZE):
		var i := guide_page*GUIDE_PAGE_SIZE+j
		if i>=guide_entries.size(): break
		var entry: Dictionary = guide_entries[i]
		_guide_tile(left,Rect2(10,43+j*63,520,59),entry)
		if entry.recipe.id==guide_selected_id: chosen = entry
	if guide_entries.is_empty():
		txt(left,Rect2(12,75,516,310),"没有匹配的菜谱",22,MUTED,HORIZONTAL_ALIGNMENT_CENTER,true)
	_guide_detail(right,chosen)
	var foot := "每道菜独立计算，配方可能争抢相同食材。工作中的输入不计入库存；已完成的输出计入。"
	if game.phase=="supply": foot = "按当前转轮材料计算，可先锁定满意列再重抽；未发现料理只展示探索线索。"
	if not active: foot = "图鉴跨航程保留；返回后可查看下一站食材。"
	if profile.last_error!="": foot = profile.last_error
	txt(p,Rect2(30,707,1180,55),foot,15,RED if profile.last_error!="" else MUTED,HORIZONTAL_ALIGNMENT_LEFT,true)

func set_guide_cuisine(id: String) -> void:
	guide_cuisine_filter = id
	guide_page = 0
	guide_selected_id = ""
	mark_refresh()

func set_guide_mode(mode: String) -> void:
	guide_mode = mode
	guide_page = 0
	guide_selected_id = ""
	mark_refresh()

func update_timers() -> void:
	if not is_instance_valid(clock_label): return
	clock_label.text = "已营业 %02d:%02d%s" % [int(game.elapsed)/60,int(game.elapsed)%60,"  ·  暂停" if game.paused else ""] if game.phase == "service" else "等待补给 / 结算"
	for i in range(mini(station_bars.size(),game.stations.size())):
		var station: Dictionary = game.stations[i]
		station_bars[i].value = 1.0 if station.state == "ready" else (1.0 - station.remaining/station.duration if station.state == "working" else 0.0)
		station_times[i].text = "剩余 %.1f 秒" % station.remaining if station.state == "working" else ("加工完成" if station.state == "ready" else "加工耗时 %.1f 秒" % station.duration)
		if station.id == "board" and station.state == "loading" and station.cut_shape == "":
			station_times[i].text = "请选择切配形式"
		if station.id != "board" and station.state in ["loading","working"] and i < station_previews.size():
			var preview: Dictionary = station_previews[i]
			if not preview.is_empty():
				station_times[i].text = "%s · %d分 · %.1fs" % [preview_name(preview),preview.points,station.remaining if station.state=="working" else station.duration]
				station_times[i].tooltip_text = station_times[i].text
			elif station.state=="loading":
				station_times[i].text = Food.cook_error(station.inputs,station.id)
	for i in range(mini(guest_bars.size(),game.guests.size())):
		var g: Dictionary = game.guests[i]
		guest_bars[i].value = g.patience/g.max_patience if g.status == "waiting" else (1.0 if g.status=="served" else 0.0)
		guest_times[i].text = "耐心剩余 %.0f 秒" % g.patience if g.status=="waiting" else ("将在 %.0f 秒后到站" % maxf(0.0,g.arrival-game.elapsed) if g.status=="incoming" else ("满意度 %d%% · +%d分" % [g.score,g.points] if g.status=="served" else "离店"))
