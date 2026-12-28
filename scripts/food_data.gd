extends RefCounted
## Pure culinary rules. IDs are stable; names and tags are display data.

const CATALOG = {
	"tofu": {"name":"豆腐", "kind":"main", "cuts":{"block":"豆腐块","slice":"豆腐片"}, "tags":["蛋白","清淡"], "color":"e8d6aa"},
	"pork": {"name":"猪肉", "kind":"main", "cuts":{"block":"猪肉块","slice":"猪肉片","strip":"猪肉丝","mince":"肉末"}, "tags":["蛋白","饱腹"], "color":"d88a80"},
	"beef": {"name":"牛肉", "kind":"main", "cuts":{"block":"牛肉块","slice":"牛肉片","strip":"牛肉丝","mince":"牛肉末"}, "tags":["蛋白","饱腹"], "color":"b86e60"},
	"chicken": {"name":"鸡肉", "kind":"main", "cuts":{"block":"鸡肉块","slice":"鸡肉片","strip":"鸡肉丝","dice":"鸡丁"}, "tags":["蛋白","饱腹"], "color":"e2a66f"},
	"egg": {"name":"鸡蛋", "kind":"main", "cuts":{}, "tags":["蛋白","清淡"], "color":"f2d777"},
	"tomato": {"name":"番茄", "kind":"side", "cuts":{"block":"番茄块","slice":"番茄片","dice":"番茄丁"}, "tags":["清淡","鲜味"], "color":"ec8066"},
	"mushroom": {"name":"蘑菇", "kind":"side", "cuts":{"slice":"蘑菇片","block":"蘑菇块","strip":"蘑菇丝"}, "tags":["鲜味","清淡"], "color":"d4b69d"},
	"onion": {"name":"洋葱", "kind":"side", "cuts":{"strip":"洋葱丝","ring":"洋葱圈","slice":"洋葱片","mince":"洋葱末"}, "tags":["香味"], "color":"d4a9dd"},
	"cabbage": {"name":"白菜", "kind":"side", "cuts":{"segment":"白菜段","strip":"白菜丝"}, "tags":["清淡","鲜味"], "color":"9ebf78"},
	"potato": {"name":"土豆", "kind":"side", "cuts":{"block":"土豆块","slice":"土豆片","strip":"土豆丝","dice":"土豆丁"}, "tags":["饱腹"], "color":"d6b777"},
	"salt": {"name":"食盐", "kind":"spice", "cuts":{}, "tags":["咸鲜"], "color":"d8e6ee"},
	"chili": {"name":"辣椒", "kind":"spice", "cuts":{}, "tags":["麻辣","香味"], "color":"ed7265"},
	"beanpaste": {"name":"豆瓣酱", "kind":"spice", "cuts":{}, "tags":["麻辣","咸鲜"], "color":"cb8654"},
	"garlic": {"name":"大蒜", "kind":"spice", "cuts":{}, "tags":["香味","咸鲜"], "color":"dcd4bd"},
	"stock": {"name":"高汤", "kind":"spice", "cuts":{}, "tags":["鲜味","清淡"], "color":"d9bc70"},
	"pepper": {"name":"花椒", "kind":"spice", "cuts":{}, "tags":["麻辣","香味"], "color":"a6b373"},
}
# Cutting forms trade time on the board for faster heat processing.
# A batch is limited by its slowest food; seasonings do not extend cooking.
const CUT_FORMS = {
	"block": {"label":"切块","prep":1.0,"wok":1.0,"pot":1.0},
	"slice": {"label":"切片","prep":1.10,"wok":0.82,"pot":0.90},
	"strip": {"label":"切丝","prep":1.35,"wok":0.70,"pot":0.85},
	"mince": {"label":"切末","prep":1.50,"wok":0.65,"pot":0.80},
	"dice": {"label":"切丁","prep":1.25,"wok":0.80,"pot":0.87},
	"segment": {"label":"切段","prep":0.90,"wok":1.0,"pot":1.0},
	"ring": {"label":"切圈","prep":1.10,"wok":0.82,"pot":0.90},
}
const POOLS = [["tofu","pork","beef","chicken","egg"], ["tomato","mushroom","onion","cabbage","potato"], ["salt","chili","beanpaste","garlic","stock","pepper"]]
const RECIPES = [
	{"station":"wok", "need":["tofu","beanpaste"], "name":"麻婆豆腐"},
	{"station":"wok", "need":["egg","tomato"], "name":"番茄炒蛋"},
	{"station":"wok", "need":["beef","onion"], "name":"洋葱炒牛肉"},
	{"station":"wok", "need":["chicken","mushroom"], "name":"鲜菇炒鸡丁"},
	{"station":"wok", "need":["cabbage","garlic"], "name":"蒜香白菜"},
	{"station":"wok", "need":["pork","chili"], "name":"辣椒炒肉"},
	{"station":"pot", "need":["tofu","mushroom"], "name":"菌菇豆腐汤"},
	{"station":"pot", "need":["egg","tomato"], "name":"番茄蛋汤"},
	{"station":"pot", "need":["beef","potato"], "name":"土豆炖牛肉"},
	{"station":"pot", "need":["chicken","mushroom"], "name":"鲜菇炖鸡"},
]

static func make_item(key: String, uid: int) -> Dictionary:
	var data: Dictionary = CATALOG[key]
	return {"uid":uid, "key":key, "name":data.name, "kind":data.kind, "state":"ready" if data.cuts.is_empty() else "raw", "shape":"", "tags":data.tags.duplicate(), "color":data.color}

static func cut_options(item: Dictionary) -> Dictionary:
	if item.get("state", "") != "raw" or not CATALOG.has(item.get("key", "")):
		return {}
	return CATALOG[item.key].cuts

static func can_cut(item: Dictionary) -> bool:
	return not cut_options(item).is_empty()

static func can_cut_as(item: Dictionary, shape: String) -> bool:
	return CUT_FORMS.has(shape) and cut_options(item).has(shape)

static func cut_item(item: Dictionary, uid: int, shape: String) -> Dictionary:
	if not can_cut_as(item,shape):
		return {}
	var out: Dictionary = item.duplicate(true)
	out.uid = uid
	out.state = "cut"
	out.shape = shape
	out.name = CATALOG[item.key].cuts[shape]
	return out

static func cut_seconds(base_seconds: float, shape: String) -> float:
	return maxf(0.8,base_seconds*float(CUT_FORMS.get(shape,{"prep":1.0}).prep))

static func cook_seconds(base_seconds: float, items: Array, station: String) -> float:
	var multiplier := 0.0
	for item in items:
		if item.kind == "spice": continue
		var shape: String = item.get("shape","")
		multiplier = maxf(multiplier,float(CUT_FORMS.get(shape,{"wok":1.0,"pot":1.0}).get(station,1.0)))
	return maxf(0.8,base_seconds*(multiplier if multiplier > 0.0 else 1.0))

static func can_cook(item: Dictionary) -> bool:
	return item.get("kind", "") != "dish" and item.get("state", "") in ["ready", "cut"]

static func cook_error(items: Array) -> String:
	if items.is_empty():
		return "先放入食材"
	for item in items:
		if item.kind != "spice":
			return ""
	return "至少需要一份主料或配菜"

static func cook(items: Array, station: String, uid: int) -> Dictionary:
	var keys: Array = []
	var ingredients_detail: Array = []
	var tags: Array = []
	var flavor_count := 0
	var food_count := 0
	for item in items:
		keys.append(item.key)
		ingredients_detail.append({"key":item.key,"name":item.name,"shape":item.get("shape","")})
		for tag in item.tags:
			if not tags.has(tag):
				tags.append(tag)
		if item.kind == "spice":
			flavor_count += 1
		else:
			food_count += 1
	if station == "pot":
		tags.append("热汤")
	else:
		if not tags.has("香味"):
			tags.append("香味")
	# Spicy dishes are not also considered mild.
	if tags.has("麻辣"):
		tags.erase("清淡")
	var dish_name := "星际热汤" if station == "pot" else "星际小炒"
	var recognized := false
	for recipe in RECIPES:
		if recipe.station != station:
			continue
		var matches := true
		for key in recipe.need:
			if not keys.has(key):
				matches = false
				break
		if matches:
			dish_name = recipe.name
			recognized = true
			break
	return {"uid":uid,"key":"dish", "name":dish_name, "kind":"dish", "state":"dish", "tags":tags, "color":"f0c879", "quality":clampi(1 + food_count + flavor_count + int(recognized), 1, 5), "ingredients":keys, "ingredient_details":ingredients_detail, "recognized":recognized}

static func score(dish: Dictionary, guest: Dictionary) -> int:
	var needs: Array = guest.needs
	var matches := 0
	for need in needs:
		if dish.tags.has(need):
			matches += 1
	var score_value := 25 + int(round(60.0 * float(matches) / maxf(1.0, float(needs.size())))) + int(dish.quality) * 3
	if dish.tags.has(guest.avoid) and guest.avoid != "":
		score_value -= 30
	return clampi(score_value, 0, 100)
