extends RefCounted
## Authoritative game state. UI only invokes these operations.
const Food = preload("res://scripts/food_data.gd")
const Supply = preload("res://scripts/data/supply_rules.gd")
const Journal = preload("res://scripts/recipe_journal.gd")
signal changed
signal recipe_discovered(id: String, dish_name: String)
var journal: Journal
var cuisine_id := ""
var recipe_db: WokGameDatabase
## Verified disjoint example servings for the current draw (not consumed or revealed).
var guest_solutions: Array = []
const MAX_DAY := 3
const SHIFT_SECONDS := 110.0
var rng := RandomNumberGenerator.new()
var day := 1
var coins := 0
var reputation := 4
var total_happy := 0
var total_served := 0
var total_points := 0
var day_points := 0
var day_happy := 0
var day_served := 0
var day_earned := 0
var day_missed := 0
var phase := "supply"
var rerolls := 2
var bonus_rolls := 0
var locks: Array = [false,false,false]
var reels: Array = [[],[],[]]
var pantry: Array = []
var stations: Array = []
var guests: Array = []
var elapsed := 0.0
var paused := false
var next_uid := 1
var message := "锁定满意的补给转轮，或重抽后开始营业。"
var upgrades := {"board":0,"wok":0,"pot":0,"supply":0}

func _init(seed_value: int = -1, profile: Journal = null, selected_cuisine: String = "") -> void:
	cuisine_id = selected_cuisine
	if cuisine_id!="":
		recipe_db = Food.DATABASE.for_cuisine(cuisine_id)
		assert(recipe_db!=null,"Unknown cuisine")
	journal = profile if profile!=null else Journal.new()
	if seed_value < 0:
		rng.randomize()
	else:
		rng.seed = seed_value
	prepare_day()

func uid() -> int:
	var out := next_uid
	next_uid += 1
	return out

func prepare_day() -> void:
	phase = "supply"
	paused = false
	elapsed = 0.0
	day_happy = 0
	day_served = 0
	day_earned = 0
	day_points = 0
	day_missed = 0
	rerolls = int(Food.BALANCE.base_rerolls) + bonus_rolls
	locks = [false,false,false]
	pantry.clear()
	stations = [new_station("board"),new_station("wok"),new_station("pot")]
	for i in range(3):
		reels[i] = roll_column(i)
	guests = make_guests()
	if recipe_db!=null: fit_guest_preferences()
	message = "查看食客偏好，锁定满意的转轮后开始营业。"
	changed.emit()

func new_station(id: String) -> Dictionary:
	var data: Dictionary = Food.EQUIPMENT[id]
	var base := maxf(0.8, float(data.seconds) * pow(float(data.time_multiplier), upgrades[id]))
	return {"id":id,"name":data.name,"base_duration":base,"duration":base,"cut_shape":"","capacity":data.capacity,"inputs":[],"output":{},"state":"empty","remaining":0.0}

func roll_column(index: int) -> Array:
	return Supply.roll_column(supply_pools()[index],Food.CATALOG,index,rng,cuisine_id)

func supply_pools() -> Array:
	return recipe_db.pools if recipe_db!=null else Food.POOLS

func cuisine_name() -> String:
	var entry := Food.DATABASE.cuisine_by_id(cuisine_id)
	return entry.display_name if entry!=null else "全部菜系"

func make_guests() -> Array:
	var templates: Array = Food.GUEST_TEMPLATES
	var order: Array = []
	if day==1:
		for seat in range(1,4):
			for j in range(templates.size()):
				if templates[j].first_day_seat==seat: order.append(j); break
	else:
		for j in range(templates.size()): order.append(j)
		for j in range(order.size()-1,0,-1):
			var swap_index := rng.randi_range(0,j)
			var tmp: int = order[j]
			order[j] = order[swap_index]
			order[swap_index] = tmp
	var result: Array = []
	for i in range(3):
		var g: Dictionary = templates[order[i]].duplicate(true)
		g.base_needs = g.needs.duplicate()
		g.base_avoid = g.avoid
		g.status = "waiting" if i < 2 else "incoming"
		g.arrival = 0.0 if i < 2 else float(Food.BALANCE.guest_arrival_delay)
		g.patience = maxf(1.0,float(g.base_patience)-(day-1)*float(g.patience_loss_per_day))
		g.max_patience = g.patience
		g.score = -1
		g.points = 0
		g.dish = ""
		result.append(g)
	return result

## Build four disjoint candidate sets (one card from each column). Choose
## either heating station for each guest. If a profile cannot be satisfied,
## adapt its requested tags before service; keep the customer identity.
## Three guests always have separate material sets, even after lock/reroll.
func fit_guest_preferences() -> void:
	guest_solutions.clear()
	var groups: Array = []
	for j in range(Supply.REEL_SIZE):
		var cards: Array = []
		for i in range(3):
			var card := Food.make_item(reels[i][j],-1)
			var cuts := Food.cut_options(card)
			if not cuts.is_empty(): card = Food.cut_item(card,-1,cuts.keys()[0])
			cards.append(card)
		var variants: Array = []
		for station in ["wok","pot"]:
			var usable_cards := cards.slice(0,int(Food.EQUIPMENT[station].capacity))
			var dish := Food.cook(usable_cards,station,-1,recipe_db)
			variants.append({"dish":dish,"station":station,"cards":usable_cards})
		groups.append(variants)
	# Pick independent sets, preferring the original taste and avoiding taboos.
	for guest in guests:
		guest.needs = guest.base_needs.duplicate()
		guest.avoid = guest.base_avoid
		var best: Dictionary = {}
		var best_group := -1
		var best_rating := -1
		for i in range(groups.size()):
			for candidate in groups[i]:
				var rating := Food.score(candidate.dish,guest)
				if rating>best_rating:
					best_rating = rating
					best = candidate
					best_group = i
		groups.remove_at(best_group)
		if best_rating<70:
			var matched: Array = []
			for tag in guest.base_needs:
				if best.dish.tags.has(tag): matched.append(tag)
			for tag in best.dish.tags:
				if matched.size()>=2: break
				if not matched.has(tag): matched.append(tag)
			guest.needs = matched
			if best.dish.tags.has(guest.avoid): guest.avoid = ""
		guest_solutions.append(best)

func lock_reel(index: int) -> void:
	if phase != "supply" or index < 0 or index > 2: return
	locks[index] = not locks[index]
	changed.emit()

func reroll() -> bool:
	if phase != "supply" or rerolls <= 0 or (locks[0] and locks[1] and locks[2]):
		return false
	for i in range(3):
		if not locks[i]: reels[i] = roll_column(i)
	rerolls -= 1
	if recipe_db!=null: fit_guest_preferences()
	message = "补给已更新；锁定的转轮不会变化。食客偏好已匹配当前补给。" if recipe_db!=null else "补给已更新；锁定的转轮不会变化。"
	changed.emit()
	return true

func start_service() -> void:
	if phase != "supply": return
	for column in reels:
		for key in column:
			pantry.append(Food.make_item(key,uid()))
	phase = "service"
	message = "将生食材拖到菜板，选择切配形式后开始。加工完成再拖入锅中。"
	changed.emit()

## Snapshot of usable cards, without consuming cards or RNG state.
## Loading inputs can be removed; working inputs are committed until completion.
func planning_inventory() -> Array:
	var result: Array = []
	if phase=="supply":
		var temporary_uid := -1
		for column in reels:
			for key in column:
				result.append(Food.make_item(key,temporary_uid))
				temporary_uid -= 1
	elif phase=="service":
		result = pantry.duplicate()
		for station in stations:
			if station.state=="loading": result.append_array(station.inputs)
			elif station.state=="ready" and not station.output.is_empty(): result.append(station.output)
	return result

func find_item(item_uid: int) -> Dictionary:
	for item in pantry:
		if item.uid == item_uid: return item
	for station in stations:
		if not station.output.is_empty() and station.output.uid == item_uid: return station.output
	return {}

func take_item(item_uid: int) -> Dictionary:
	for i in range(pantry.size()):
		if pantry[i].uid == item_uid: return pantry.pop_at(i)
	for station in stations:
		if not station.output.is_empty() and station.output.uid == item_uid:
			var item: Dictionary = station.output
			station.output = {}
			reset_empty_station(station)
			return item
	return {}

func drop_error(item_uid: int, index: int) -> String:
	if phase != "service" or paused: return "请先开始或继续营业"
	if index < 0 or index >= stations.size(): return "无效工位"
	var item := find_item(item_uid)
	if item.is_empty(): return "食材已经不在这里"
	var station: Dictionary = stations[index]
	if station.state in ["working","ready"]: return "请等待加工完成或先取出成品"
	if station.inputs.size() >= station.capacity: return "工位已满"
	if station.id == "board":
		if not Food.can_cut(item): return "这个食材不需要再切配"
	elif item.kind == "dish":
		if not Food.can_recook(item,station.id): return "复烹需使用另一口锅，且最多复烹一次"
		for input in station.inputs:
			if input.kind=="dish": return "每次只能复烹一道成品"
	elif not Food.can_cook(item):
		return "生食材需要先在菜板切配"
	return ""

func place(item_uid: int, index: int) -> bool:
	var error := drop_error(item_uid,index)
	if error != "":
		message = error; changed.emit(); return false
	var station: Dictionary = stations[index]
	station.inputs.append(take_item(item_uid))
	station.state = "loading"
	if station.id == "board":
		station.cut_shape = ""
		station.duration = station.base_duration
		message = "选择%s的切配形式，再点击开始切配。" % station.inputs[0].name
	else:
		station.duration = Food.cook_seconds(station.base_duration,station.inputs,station.id)
		message = "%s 已放入；可继续加入食材或开始烹饪。" % station.name
	changed.emit()
	return true

func select_cut(index: int, shape: String) -> bool:
	if phase != "service" or paused or index < 0 or index >= stations.size(): return false
	var station: Dictionary = stations[index]
	if station.id != "board" or station.state != "loading" or station.inputs.is_empty(): return false
	if not Food.can_cut_as(station.inputs[0],shape): return false
	station.cut_shape = shape
	station.duration = Food.cut_seconds(station.base_duration,shape)
	message = "已选择%s（%.1f 秒）。点击开始切配。" % [Food.CUT_FORMS[shape].label,station.duration]
	changed.emit()
	return true

func reset_empty_station(station: Dictionary) -> void:
	station.state = "empty"
	station.cut_shape = ""
	station.duration = station.base_duration
	station.remaining = 0.0

func start_station(index: int) -> bool:
	if phase != "service" or paused or index < 0 or index >= stations.size(): return false
	var station: Dictionary = stations[index]
	if station.state != "loading": return false
	if station.id == "board":
		if station.inputs.is_empty() or not Food.can_cut_as(station.inputs[0],station.cut_shape):
			message = "请先选择切配形式"; changed.emit(); return false
		station.duration = Food.cut_seconds(station.base_duration,station.cut_shape)
	else:
		var error := Food.cook_error(station.inputs,station.id)
		if error != "":
			message = error; changed.emit(); return false
		station.duration = Food.cook_seconds(station.base_duration,station.inputs,station.id)
	station.state = "working"
	station.remaining = station.duration
	message = "%s 开始加工；可以同时使用其他工位。" % station.name
	changed.emit()
	return true

func unload(index: int) -> void:
	if phase != "service" or paused: return
	var station: Dictionary = stations[index]
	if station.state != "loading": return
	pantry.append_array(station.inputs)
	station.inputs.clear()
	reset_empty_station(station)
	message = "食材已退回食材架。"
	changed.emit()

func collect(index: int) -> void:
	if phase != "service" or paused: return
	var station: Dictionary = stations[index]
	if station.state != "ready": return
	var item: Dictionary = station.output
	pantry.append(item)
	station.output = {}
	reset_empty_station(station)
	message = "%s 已放回食材架。" % item.name
	changed.emit()

func serve_error(item_uid: int,index: int) -> String:
	if phase != "service" or paused: return "请先开始或继续营业"
	if index < 0 or index >= guests.size() or guests[index].status != "waiting": return "该食客当前不接收料理"
	var item := find_item(item_uid)
	if item.is_empty() or item.kind != "dish": return "请提供已完成的料理"
	return ""

func serve(item_uid: int,index: int) -> bool:
	var error := serve_error(item_uid,index)
	if error != "":
		message = error; changed.emit(); return false
	var dish := take_item(item_uid)
	var guest: Dictionary = guests[index]
	var rating := Food.score(dish,guest)
	guest.score = rating
	guest.dish = dish.name
	guest.status = "served"
	var points := Food.earned_points(dish,rating)
	guest.points = points
	total_points += points
	day_points += points
	var payment: int = Food.BALANCE.payment_base + int(floor(float(rating)/float(Food.BALANCE.rating_per_coin))) + int(floor(float(points)/float(Food.BALANCE.points_per_coin)))
	coins += payment
	day_earned += payment
	total_served += 1
	day_served += 1
	if rating >= 70:
		total_happy += 1
		day_happy += 1
	else:
		reputation -= 1
	message = "%s 收到%s：满意度 %d%%，料理分 +%d，收入 +%d。" % [guest.name,dish.name,rating,points,payment]
	check_end()
	changed.emit()
	return true

func tick(delta: float) -> void:
	if phase != "service" or paused: return
	elapsed += delta
	var dirty := false
	for station in stations:
		if station.state == "working":
			station.remaining = maxf(0.0,station.remaining - delta)
			if station.remaining <= 0.0:
				station.output = Food.cut_item(station.inputs[0],uid(),station.cut_shape) if station.id == "board" else Food.cook(station.inputs,station.id,uid(),recipe_db)
				station.inputs.clear()
				station.state = "ready"
				message = "%s 完成：%s。可直接拖动成品或收取。" % [station.name,station.output.name]
				if station.id!="board" and journal.record_completed(station.output):
					message = "新菜谱发现：%s！已收入料理图鉴。" % station.output.name
					recipe_discovered.emit(station.output.recipe_id,station.output.name)
				dirty = true
	for guest in guests:
		if guest.status == "incoming" and elapsed >= guest.arrival:
			guest.status = "waiting"
			dirty = true
		if guest.status == "waiting":
			guest.patience = maxf(0.0, guest.max_patience - (elapsed - guest.arrival))
			if guest.patience <= 0.0 or elapsed >= SHIFT_SECONDS:
				guest.status = "missed"
				day_missed += 1
				reputation -= 1
				message = "%s 等不及离开了，口碑 -1。" % guest.name
				dirty = true
	if check_end(): dirty = true
	if dirty: changed.emit()

func check_end() -> bool:
	if phase != "service": return false
	if reputation <= 0:
		phase = "failed"
		message = "口碑耗尽，航程结束。"
		return true
	for guest in guests:
		if guest.status in ["waiting","incoming"]: return false
	if day == MAX_DAY:
		phase = "won" if total_happy >= 6 else "failed"
		message = "完成航程，累计至少 6 位满意食客！" if phase == "won" else "航程结束，满意食客不足 6 位。"
	else:
		phase = "results"
		message = "本轮营业结束。可使用金币升级设备。"
	return true

func finish_early() -> void:
	if phase != "service": return
	for guest in guests:
		if guest.status in ["waiting","incoming"]:
			guest.status = "missed"
			day_missed += 1
			reputation -= 1
	check_end()
	changed.emit()

func toggle_pause() -> void:
	if phase == "service":
		paused = not paused
		changed.emit()

func upgrade_cost(key: String) -> int:
	return int(Food.EQUIPMENT[key].upgrade_base_cost) + upgrades[key] * int(Food.EQUIPMENT[key].upgrade_cost_step)

func buy_upgrade(key: String) -> bool:
	if phase != "results" or not upgrades.has(key) or coins < upgrade_cost(key) or upgrades[key] >= Food.EQUIPMENT[key].max_upgrade: return false
	coins -= upgrade_cost(key)
	upgrades[key] += 1
	if key == "supply": bonus_rolls += int(Food.EQUIPMENT[key].extra_rerolls)
	message = "升级完成，下次营业生效。"
	changed.emit()
	return true

func next_day() -> void:
	if phase != "results": return
	day += 1
	prepare_day()
