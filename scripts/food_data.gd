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
	"sugar": {"name":"白糖", "kind":"spice", "cuts":{}, "tags":["甜味"], "color":"e9d6aa"},
	"vinegar": {"name":"陈醋", "kind":"spice", "cuts":{}, "tags":["酸味","香味"], "color":"a77f60"},
	"soy": {"name":"生抽", "kind":"spice", "cuts":{}, "tags":["咸鲜","鲜味"], "color":"8b674c"},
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
const POOLS = [["tofu","pork","beef","chicken","egg"], ["tomato","mushroom","onion","cabbage","potato"], ["salt","chili","beanpaste","garlic","stock","pepper","sugar","vinegar","soy"]]
const SPICE_NAMES = {"salt":"咸香","chili":"香辣","beanpaste":"酱香","garlic":"蒜香","stock":"高汤","pepper":"椒麻","sugar":"甜味","vinegar":"酸香","soy":"酱油"}
# Each recipe specifies the new cards in this cook, exact forms when relevant,
# and an optional earlier named dish. Extra cards produce a creative variant.
const RECIPES = [
	{"id":"mapo","station":"wok","need":["tofu","beanpaste"],"shapes":{"tofu":"block"},"name":"麻婆豆腐"},
	{"id":"mapo_sichuan","station":"wok","need":["tofu","beanpaste","pepper"],"shapes":{"tofu":"block"},"name":"花椒麻婆豆腐"},
	{"id":"mapo_garlic","station":"wok","need":["tofu","beanpaste","garlic"],"shapes":{"tofu":"block"},"name":"蒜香麻婆豆腐"},
	{"id":"mapo_pepper","station":"wok","need":["tofu","beanpaste","pepper","garlic"],"shapes":{"tofu":"block"},"name":"椒香麻婆豆腐"},
	{"id":"garlic_tofu","station":"wok","need":["tofu","garlic"],"shapes":{"tofu":"slice"},"name":"蒜香豆腐片"},
	{"id":"soy_tofu","station":"wok","need":["tofu","soy","sugar"],"shapes":{"tofu":"block"},"name":"酱烧豆腐"},
	{"id":"tomato_egg","station":"wok","need":["egg","tomato"],"name":"番茄炒蛋"},
	{"id":"scallion_egg","station":"wok","need":["egg","onion","salt"],"shapes":{"onion":"strip"},"name":"洋葱炒蛋"},
	{"id":"beef_onion","station":"wok","need":["beef","onion"],"name":"洋葱炒牛肉"},
	{"id":"soy_beef","station":"wok","need":["beef","onion","soy"],"shapes":{"beef":"slice","onion":"strip"},"name":"酱香洋葱牛肉"},
	{"id":"pepper_beef","station":"wok","need":["beef","chili","pepper"],"shapes":{"beef":"strip"},"name":"麻辣牛肉丝"},
	{"id":"garlic_beef","station":"wok","need":["beef","garlic","soy"],"shapes":{"beef":"slice"},"name":"蒜香牛肉片"},
	{"id":"mushroom_chicken","station":"wok","need":["chicken","mushroom"],"shapes":{"chicken":"dice"},"name":"鲜菇炒鸡丁"},
	{"id":"garlic_chicken","station":"wok","need":["chicken","garlic"],"shapes":{"chicken":"dice"},"name":"蒜香鸡丁"},
	{"id":"spicy_chicken","station":"wok","need":["chicken","chili","pepper","garlic"],"shapes":{"chicken":"dice"},"name":"麻辣鸡丁"},
	{"id":"sweet_sour_chicken","station":"wok","need":["chicken","sugar","vinegar","soy"],"shapes":{"chicken":"block"},"name":"糖醋鸡块"},
	{"id":"garlic_cabbage","station":"wok","need":["cabbage","garlic"],"name":"蒜香白菜"},
	{"id":"vinegar_cabbage","station":"wok","need":["cabbage","vinegar","salt"],"shapes":{"cabbage":"segment"},"name":"醋溜白菜"},
	{"id":"chili_pork","station":"wok","need":["pork","chili"],"name":"辣椒炒肉"},
	{"id":"chili_pork_strip","station":"wok","need":["pork","chili"],"shapes":{"pork":"strip"},"name":"辣椒炒肉丝"},
	{"id":"pork_paste","station":"wok","need":["pork","beanpaste"],"shapes":{"pork":"mince"},"name":"酱香肉末"},
	{"id":"sweet_sour_pork","station":"wok","need":["pork","sugar","vinegar","soy"],"shapes":{"pork":"block"},"name":"糖醋肉块"},
	{"id":"potato_strip","station":"wok","need":["potato","vinegar","chili"],"shapes":{"potato":"strip"},"name":"酸辣土豆丝"},
	{"id":"garlic_potato","station":"wok","need":["potato","garlic"],"shapes":{"potato":"strip"},"name":"蒜香土豆丝"},
	{"id":"soy_mushroom","station":"wok","need":["mushroom","soy","garlic"],"shapes":{"mushroom":"slice"},"name":"酱香蘑菇片"},
	{"id":"tofu_mushroom_soup","station":"pot","need":["tofu","mushroom"],"name":"菌菇豆腐汤"},
	{"id":"tomato_egg_soup","station":"pot","need":["egg","tomato"],"name":"番茄蛋汤"},
	{"id":"tomato_egg_stock","station":"pot","need":["egg","tomato","stock","salt"],"name":"鲜香番茄蛋汤"},
	{"id":"beef_potato","station":"pot","need":["beef","potato"],"shapes":{"beef":"block","potato":"block"},"name":"土豆炖牛肉"},
	{"id":"beef_potato_stock","station":"pot","need":["beef","potato","stock","soy"],"shapes":{"beef":"block","potato":"block"},"name":"浓汤土豆牛肉"},
	{"id":"chicken_mushroom_pot","station":"pot","need":["chicken","mushroom"],"name":"鲜菇炖鸡"},
	{"id":"chicken_mushroom_stock","station":"pot","need":["chicken","mushroom","stock","salt"],"name":"高汤鲜菇鸡煲"},
	{"id":"cabbage_tofu_stock","station":"pot","need":["cabbage","tofu","stock"],"name":"白菜豆腐煲"},
	{"id":"soy_pork_pot","station":"pot","need":["pork","soy","sugar","stock"],"shapes":{"pork":"block"},"name":"红烧肉"},
	{"id":"advanced_mapo","from":"pork_paste","station":"pot","need":["tofu","stock","pepper"],"shapes":{"tofu":"block"},"name":"麻婆豆腐煲"},
	{"id":"advanced_beef","from":"soy_beef","station":"pot","need":["potato","stock"],"shapes":{"potato":"block"},"name":"酱香土豆牛肉煲"},
	{"id":"advanced_chicken","from":"garlic_chicken","station":"pot","need":["mushroom","stock"],"shapes":{"mushroom":"slice"},"name":"蒜香菌菇鸡煲"},
	{"id":"advanced_egg","from":"tomato_egg","station":"pot","need":["stock","salt"],"name":"番茄蛋浓汤"},
	{"id":"advanced_tofu","from":"tofu_mushroom_soup","station":"wok","need":["beanpaste","garlic"],"name":"酱香菌菇烩豆腐"},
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

static func can_recook(item: Dictionary, station: String) -> bool:
	# A dish can be used as a cooked ingredient once, in the other heating station.
	return item.get("kind","") == "dish" and item.get("heat_steps",0) == 1 and item.get("last_station","") != station and station in ["wok","pot"]

static func cook_error(items: Array, station: String = "") -> String:
	if items.is_empty(): return "先放入食材"
	var food_count := 0
	var prior_count := 0
	var fresh_count := 0
	for item in items:
		if item.kind == "dish":
			if not can_recook(item,station): return "这道料理不能继续复烹"
			prior_count += 1
		else:
			if not can_cook(item): return "生食材需要先切配"
			fresh_count += 1
			if item.kind != "spice": food_count += 1
	if prior_count > 1: return "每次只能复烹一道成品"
	if prior_count == 1 and fresh_count == 0: return "复烹需加入新食材或调料"
	if prior_count == 0 and food_count == 0: return "至少需要一份主料或配菜"
	return ""

static func find_recipe(items: Array, station: String) -> Dictionary:
	var fresh_keys: Array = []
	var prior_id := ""
	var shapes: Dictionary = {}
	for item in items:
		if item.kind == "dish":
			prior_id = item.get("recipe_id","__creative__")
			if prior_id.is_empty(): prior_id = "__creative__"
			continue
		fresh_keys.append(item.key)
		shapes[item.key] = item.get("shape","")
	fresh_keys.sort()
	var best: Dictionary = {}
	var best_specificity := -1
	for recipe in RECIPES:
		if recipe.station != station or recipe.get("from","") != prior_id: continue
		var required: Array = recipe.need.duplicate()
		required.sort()
		if required != fresh_keys: continue
		var req_shapes: Dictionary = recipe.get("shapes",{})
		var matches := true
		for key in req_shapes:
			if shapes.get(key,"") != req_shapes[key]:
				matches = false
				break
		if matches and req_shapes.size() > best_specificity:
			best = recipe
			best_specificity = req_shapes.size()
	return best

static func recipe_by_id(id: String) -> Dictionary:
	for recipe in RECIPES:
		if recipe.id == id: return recipe
	return {}

static func recipe_description(recipe: Dictionary) -> String:
	var names: Array = []
	if recipe.has("from"):
		names.append(recipe_by_id(recipe.from).get("name","前一道料理"))
	var shapes: Dictionary = recipe.get("shapes",{})
	for key in recipe.need:
		var data: Dictionary = CATALOG[key]
		names.append(data.cuts.get(shapes.get(key,""),data.name))
	return ("炒锅" if recipe.station=="wok" else "炖锅") + " · " + " + ".join(names)

static func creative_name(details: Array, station: String, steps: int) -> String:
	var foods: Array = []
	var flavor_names: Array = []
	var used_spices: Array = []
	for detail in details:
		if CATALOG[detail.key].kind == "spice":
			if not used_spices.has(detail.key):
				used_spices.append(detail.key)
				flavor_names.append(SPICE_NAMES[detail.key])
		elif not foods.has(detail.name):
			foods.append(detail.name)
	foods.sort()
	flavor_names.sort()
	var food_name := "、".join(foods)
	var flavor := "·".join(flavor_names)
	if flavor.is_empty(): flavor = "清"
	var suffix := ("复炒" if station=="wok" else "烩汤") if steps>1 else ("小炒" if station=="wok" else "汤")
	return flavor + food_name + suffix

static func cook(items: Array, station: String, uid: int) -> Dictionary:
	if cook_error(items,station) != "": return {}
	var details: Array = []
	var heat_steps := 1
	var tags: Array = []
	for item in items:
		if item.kind == "dish":
			details.append_array(item.ingredient_details.duplicate(true))
			heat_steps += int(item.heat_steps)
		else:
			details.append({"key":item.key,"name":item.name,"shape":item.get("shape","")})
		for tag in item.tags:
			if tag != "热汤" and not tags.has(tag): tags.append(tag)
	if station=="pot": tags.append("热汤")
	elif not tags.has("香味"): tags.append("香味")
	if tags.has("麻辣"): tags.erase("清淡")
	var keys: Array = []
	var spice_keys: Array = []
	var food_keys: Array = []
	var cut_count := 0
	for detail in details:
		keys.append(detail.key)
		if CATALOG[detail.key].kind == "spice":
			if not spice_keys.has(detail.key): spice_keys.append(detail.key)
		else:
			if not food_keys.has(detail.key): food_keys.append(detail.key)
			if detail.get("shape","") != "": cut_count += 1
	var recipe := find_recipe(items,station)
	var recognized := not recipe.is_empty()
	var name: String = recipe.name if recognized else creative_name(details,station,heat_steps)
	# Base score rewards actual ingredient variety and performed steps; named
	# recipes receive an additional bonus for their required (distinct) seasonings.
	# Extra quantities of the same seasoning do not generate extra points.
	var points := 10 + food_keys.size()*4 + spice_keys.size()*2 + cut_count*2 + (heat_steps-1)*6
	if recognized:
		points += 8 + spice_keys.size()*4 + (heat_steps-1)*6
	var quality := clampi(1+food_keys.size()+spice_keys.size()+int(recognized)+(heat_steps-1),1,5)
	return {"uid":uid,"key":"dish","name":name,"kind":"dish","state":"dish","tags":tags,"color":"f0c879","quality":quality,"points":points,"ingredients":keys,"ingredient_details":details,"recognized":recognized,"recipe_id":recipe.get("id",""),"heat_steps":heat_steps,"cut_steps":cut_count,"last_station":station,"seasoning_count":spice_keys.size()}

static func earned_points(dish: Dictionary, rating: int) -> int:
	return int(round(float(dish.get("points",10))*float(rating)/100.0))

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
