@tool
extends RefCounted
## Pure culinary rules. IDs are stable; names and tags are display data.

# The index derives its runtime lookup tables from independent Resources.
# CSV is kept in sync by the import/export tool.
const DATABASE = preload("res://data/generated/game_data.tres")
static var CATALOG: Dictionary = DATABASE.catalog
static var CUT_FORMS: Dictionary = DATABASE.cut_forms
static var POOLS: Array = DATABASE.pools
static var SPICE_NAMES: Dictionary = DATABASE.spice_names
static var RECIPES: Array = DATABASE.recipes
static var EQUIPMENT: Dictionary = DATABASE.equipment
static var GUEST_TEMPLATES: Array = DATABASE.guest_templates
static var BALANCE: Dictionary = DATABASE.balance

static func illustration(item: Dictionary) -> Texture2D:
	var entry: Resource
	if item.get("kind","")=="dish":
		entry = DATABASE.recipe_by_id(item.get("recipe_id",""))
	else:
		entry = DATABASE.ingredient_by_id(item.get("key",""))
	return entry.icon if entry!=null else null

static func make_item(key: String, uid: int, db: Resource = null) -> Dictionary:
	var data: Dictionary = (db.catalog if db != null else CATALOG)[key]
	return {"uid":uid, "key":key, "name":data.name, "kind":data.kind, "state":"ready" if data.cuts.is_empty() else "raw", "shape":"", "tags":data.tags.duplicate(), "color":data.color}

static func cut_options(item: Dictionary, db: Resource = null) -> Dictionary:
	if item.get("state", "") != "raw" or not (db.catalog if db != null else CATALOG).has(item.get("key", "")):
		return {}
	var data: Dictionary = (db.catalog if db != null else CATALOG)[item.key]
	var ordered: Dictionary = {}
	for shape in data.get("cut_order",data.cuts.keys()):
		ordered[shape] = data.cuts[shape]
	return ordered

static func can_cut(item: Dictionary, db: Resource = null) -> bool:
	return not cut_options(item,db).is_empty()

static func can_cut_as(item: Dictionary, shape: String, db: Resource = null) -> bool:
	return (db.cut_forms if db != null else CUT_FORMS).has(shape) and cut_options(item,db).has(shape)

static func cut_item(item: Dictionary, uid: int, shape: String, db: Resource = null) -> Dictionary:
	if not can_cut_as(item,shape,db):
		return {}
	var out: Dictionary = item.duplicate(true)
	out.uid = uid
	out.state = "cut"
	out.shape = shape
	out.name = (db.catalog if db != null else CATALOG)[item.key].cuts[shape]
	return out

static func cut_seconds(base_seconds: float, shape: String, db: Resource = null) -> float:
	return maxf(0.8,base_seconds*float((db.cut_forms if db != null else CUT_FORMS).get(shape,{"prep":1.0}).prep))

static func cook_seconds(base_seconds: float, items: Array, station: String, db: Resource = null) -> float:
	var multiplier := 0.0
	for item in items:
		if item.kind == "spice": continue
		var shape: String = item.get("shape","")
		multiplier = maxf(multiplier,float((db.cut_forms if db != null else CUT_FORMS).get(shape,{"wok":1.0,"pot":1.0}).get(station,1.0)))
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

static func find_recipe(items: Array, station: String, db: Resource = null) -> Dictionary:
	var fresh_keys: Array = []
	var prior_id := ""
	var shapes: Dictionary = {}
	for item in items:
		if item.kind == "dish":
			prior_id = item.get("recipe_id","__creative__")
			if prior_id.is_empty(): prior_id = "__creative__"
			continue
		fresh_keys.append(item.key)
		if not shapes.has(item.key): shapes[item.key] = []
		shapes[item.key].append(item.get("shape",""))
	fresh_keys.sort()
	var best: Dictionary = {}
	var best_specificity := -1
	for recipe in (db.recipes if db != null else RECIPES):
		if recipe.station != station or recipe.get("from","") != prior_id: continue
		var required: Array = recipe.need.duplicate()
		required.sort()
		if required != fresh_keys: continue
		var req_shapes: Dictionary = recipe.get("shapes",{})
		var matches := true
		for key in req_shapes:
			if not shapes.has(key):
				matches = false
				break
			for actual in shapes[key]:
				if actual!=req_shapes[key]:
					matches = false
					break
			if not matches: break
		if matches and req_shapes.size() > best_specificity:
			best = recipe
			best_specificity = req_shapes.size()
	return best

static func recipe_by_id(id: String, db: Resource = null) -> Dictionary:
	for recipe in (db.recipes if db != null else RECIPES):
		if recipe.id == id: return recipe
	return {}

static func recipe_description(recipe: Dictionary, db: Resource = null) -> String:
	var names: Array = []
	if recipe.has("from"):
		names.append(recipe_by_id(recipe.from,db).get("name","前一道料理"))
	var shapes: Dictionary = recipe.get("shapes",{})
	for key in recipe.need:
		var data: Dictionary = (db.catalog if db != null else CATALOG)[key]
		names.append(data.cuts.get(shapes.get(key,""),data.name))
	return str((db.equipment if db != null else EQUIPMENT)[recipe.station].name) + " · " + " + ".join(names)

static func creative_name(details: Array, station: String, steps: int, db: Resource = null) -> String:
	var foods: Array = []
	var flavor_names: Array = []
	var used_spices: Array = []
	for detail in details:
		if (db.catalog if db != null else CATALOG)[detail.key].kind == "spice":
			if not used_spices.has(detail.key):
				used_spices.append(detail.key)
				flavor_names.append((db.spice_names if db != null else SPICE_NAMES)[detail.key])
		elif not foods.has(detail.name):
			foods.append(detail.name)
	foods.sort()
	flavor_names.sort()
	var food_name := "、".join(foods)
	var flavor := "·".join(flavor_names)
	if flavor.is_empty(): flavor = "清"
	var suffix := ("复炒" if station=="wok" else "烩汤") if steps>1 else ("小炒" if station=="wok" else "汤")
	return flavor + food_name + suffix

static func cook(items: Array, station: String, uid: int, db: Resource = null) -> Dictionary:
	if cook_error(items,station) != "": return {}
	var balance: Dictionary = db.balance if db != null else BALANCE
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
		if (db.catalog if db != null else CATALOG)[detail.key].kind == "spice":
			if not spice_keys.has(detail.key): spice_keys.append(detail.key)
		else:
			if not food_keys.has(detail.key): food_keys.append(detail.key)
			if detail.get("shape","") != "": cut_count += 1
	var recipe := find_recipe(items,station,db)
	var recognized := not recipe.is_empty()
	var name: String = recipe.name if recognized else creative_name(details,station,heat_steps,db)
	# Base score rewards actual ingredient variety and performed steps; named
	# recipes receive an additional bonus for their required (distinct) seasonings.
	# Extra quantities of the same seasoning do not generate extra points.
	var points: int = balance.dish_base_points + food_keys.size()*balance.food_points + spice_keys.size()*balance.spice_points + cut_count*balance.cut_points + (heat_steps-1)*balance.extra_heat_points
	if recognized:
		points += int(recipe.bonus_base) + spice_keys.size()*int(recipe.bonus_per_spice) + (heat_steps-1)*int(recipe.bonus_per_extra_heat)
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
