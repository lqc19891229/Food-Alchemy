extends SceneTree
const Food = preload("res://scripts/food_data.gd")
const Model = preload("res://scripts/kitchen_model.gd")
var count := 0
var failures := 0
var item_uid := 1000
func check(ok: bool, reason: String) -> void:
	count += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + reason)
func ingredient(key: String, shape: String = "") -> Dictionary:
	item_uid += 1
	var raw := Food.make_item(key,item_uid)
	if Food.can_cut(raw):
		var chosen: String = shape if shape!="" else Food.cut_options(raw).keys()[0]
		item_uid += 1
		return Food.cut_item(raw,item_uid,chosen)
	return raw
func recipe_items(recipe: Dictionary) -> Array:
	var items: Array = []
	if recipe.has("from"):
		var prior := Food.recipe_by_id(recipe.from)
		items.append(Food.cook(recipe_items(prior),prior.station,-1))
	for key in recipe.need:
		items.append(ingredient(key,recipe.get("shapes",{}).get(key,"")))
	return items
func _initialize() -> void:
	var seen: Array = []
	for recipe in Food.RECIPES:
		check(not seen.has(recipe.id),"unique recipe id " + recipe.id)
		seen.append(recipe.id)
		var items := recipe_items(recipe)
		check(items.size()<=4,"fits physical station " + recipe.id)
		var result := Food.cook(items,recipe.station,1)
		check(not result.is_empty() and result.get("recipe_id","")==recipe.id,"recipe creatable " + recipe.id)
		if not result.is_empty():
			check(result.points>0 and result.heat_steps==(2 if recipe.has("from") else 1),"recipe scores and stage count " + recipe.id)
			items.reverse()
			var reordered := Food.cook(items,recipe.station,2)
			check(reordered.name==result.name and reordered.points==result.points,"recipe independent of card order " + recipe.id)
	# Any one food + any one seasoning in either pot creates a named dish.
	for group in [Food.POOLS[0],Food.POOLS[1]]:
		for food in group:
			for spice in Food.POOLS[2]:
				for station in ["wok","pot"]:
					var output := Food.cook([ingredient(food),ingredient(spice)],station,11)
					check(not output.is_empty() and output.name!="" and output.ingredients.has(spice),"free combo " + food + " " + spice + " " + station)
	var tofu := ingredient("tofu","block")
	var paste := ingredient("beanpaste")
	var pepper := ingredient("pepper")
	var garlic := ingredient("garlic")
	var simple := Food.cook([tofu,paste],"wok",1)
	var middle := Food.cook([tofu,paste,pepper],"wok",6)
	var rich := Food.cook([tofu,paste,pepper,garlic],"wok",2)
	check(simple.name=="麻婆豆腐" and rich.name=="椒香麻婆豆腐" and middle.name=="花椒麻婆豆腐" and rich.points>middle.points and middle.points>simple.points,"more required seasonings increase score")
	var duplicate := Food.cook([tofu,paste,ingredient("beanpaste")],"wok",3)
	check(duplicate.points<=simple.points,"duplicate same seasoning cannot farm recipe points")
	var sliced := Food.cook([ingredient("tofu","slice"),paste],"wok",3)
	check(not sliced.recognized and sliced.name.contains("豆腐片"),"wrong shape creates creative alternative")
	var salty := Food.cook([tofu,ingredient("salt")],"wok",3)
	var garlicky := Food.cook([tofu,garlic],"wok",4)
	check(salty.name!=garlicky.name,"different seasonings produce different dish names")
	var pork_paste := Food.cook([ingredient("pork","mince"),paste],"wok",4)
	var advanced_items := [pork_paste,tofu,ingredient("stock"),pepper]
	var advanced := Food.cook(advanced_items,"pot",5)
	check(advanced.name=="麻婆豆腐煲" and advanced.points>rich.points and advanced.heat_steps==2,"actual second cooking step rewards higher grade")
	check(advanced.ingredients.size()==5 and advanced.cut_steps==2,"recook preserves inputs and prep history")
	check(not Food.can_recook(advanced,"wok"),"third heating prohibited")
	check(not Food.can_recook(pork_paste,"wok"),"repeat same station prohibited")
	check(Food.cook([pork_paste],"pot",5).is_empty(),"reheat without new ingredients forbidden")
	check(Food.cook([pork_paste,simple,ingredient("stock")],"pot",5).is_empty(),"cannot combine two complete dishes")
	check(Food.earned_points(advanced,50)<Food.earned_points(advanced,100),"guest fit adjusts earned points")
	print("Example base/intermediate/complex/staged scores: ",simple.points," / ",middle.points," / ",rich.points," / ",advanced.points)
	# End-to-end staged operation through game state.
	var g = Model.new(2)
	g.start_service()
	g.pantry = [ingredient("pork","mince"),ingredient("beanpaste"),ingredient("tofu","block"),ingredient("stock"),ingredient("pepper")]
	var pork_id: int = g.pantry[0].uid
	var paste_id: int = g.pantry[1].uid
	var tofu_id: int = g.pantry[2].uid
	var stock_id: int = g.pantry[3].uid
	var pepper_id: int = g.pantry[4].uid
	check(g.place(pork_id,1) and g.place(paste_id,1) and g.start_station(1),"stage 1 starts")
	g.tick(6.0)
	var prior: Dictionary = g.stations[1].output
	check(prior.name=="酱香肉末","stage 1 dish is real and serveable")
	check(g.place(prior.uid,2),"drag completed dish to other station")
	check(not g.start_station(2),"staged cooking requires new material")
	check(g.place(tofu_id,2) and g.place(stock_id,2) and g.place(pepper_id,2) and g.start_station(2),"stage 2 starts")
	g.tick(9.0)
	var final: Dictionary = g.stations[2].output
	check(final.name=="麻婆豆腐煲" and final.points==advanced.points,"model stage 2 matches preview")
	check(g.serve(final.uid,0) and g.total_points>0 and g.total_points==g.day_points and g.guests[0].points==g.day_points,"earned points credited")
	# Expanded seasoning pool must still cover spicy tastes every draw.
	for seed_value in range(60):
		var run = Model.new(seed_value)
		var any_spicy := false
		for key in run.reels[2]:
			if Food.CATALOG[key].tags.has("麻辣"): any_spicy = true
		check(any_spicy,"supply spicy guarantee")
	print("Recipe checks: %d passed, %d failed" % [count-failures,failures])
	quit(1 if failures else 0)
