@tool
extends RefCounted
## Uses the same culinary functions as the game, but injects the unsaved DB.
const Food = preload("res://scripts/food_data.gd")
const Supply = preload("res://scripts/data/supply_rules.gd")
const MAX_VARIANTS := 10000

static func analyze(db: Resource, id: String) -> Dictionary:
	var recipe := Food.recipe_by_id(id,db)
	if recipe.is_empty(): return {"ok":false,"error":"找不到菜谱 "+id}
	if recipe.get("cuisine_id","")!="" and db.cuisine_by_id(recipe.cuisine_id)!=null:
		db = db.for_cuisine(recipe.cuisine_id)
	var stages: Array = []
	var all_keys: Array = []
	var prior: Dictionary = {}
	var chain: Array = [recipe]
	if recipe.has("from"):
		var parent := Food.recipe_by_id(recipe.from,db)
		if parent.is_empty() or parent.has("from"): return {"ok":false,"error":"前置菜谱无效"}
		chain.push_front(parent)
	for stage in chain: all_keys.append_array(stage.need)
	var probability := Supply.recipe_probability(db,all_keys,int(db.balance.base_rerolls))
	var probability_by_cuisine: Array = []
	if recipe.cuisine_id=="" and db.active_cuisine_id=="":
		for cuisine in db.cuisines:
			var scoped: Resource = db.for_cuisine(cuisine.id)
			var p := Supply.recipe_probability(scoped,all_keys,int(db.balance.base_rerolls))
			probability_by_cuisine.append({"name":cuisine.name,"value":p})
			if probability_by_cuisine.size()==1 or p.first<probability.first: probability = p
		probability["by_cuisine"] = probability_by_cuisine
	for stage in chain:
		var preview := _stage(db,stage,prior)
		if not preview.ok:
			return {"ok":false,"error":preview.error,"probability":probability,"stages":stages}
		stages.append(preview)
		prior = preview.dish

	var guests: Array = []
	for guest in db.guest_templates:
		var rating := Food.score(prior,guest)
		var matched: Array = []
		var missed: Array = []
		for tag in guest.needs:
			if prior.tags.has(tag): matched.append(tag)
			else: missed.append(tag)
		guests.append({"name":guest.name,"face":guest.face,"color":guest.color,"rating":rating,"earned":Food.earned_points(prior,rating),"matched":matched,"missed":missed,"avoid_hit":guest.avoid!="" and prior.tags.has(guest.avoid),"avoid":guest.avoid})
	var time := 0.0
	for stage in stages: time += stage.prep_seconds+stage.cook_seconds
	return {"ok":true,"dish":prior,"stages":stages,"seconds_serial":time,"guests":guests,"probability":probability}

static func _stage(db: Resource, recipe: Dictionary, prior: Dictionary) -> Dictionary:
	var keys: Array = []
	var options: Array = []
	for key in recipe.need:
		if keys.has(key): continue
		keys.append(key)
		var cut_order: Array = db.catalog[key].cut_order
		if recipe.shapes.has(key): options.append([recipe.shapes[key]])
		elif cut_order.is_empty(): options.append([""])
		else: options.append(cut_order.duplicate())
	var indices: Array[int] = []
	indices.resize(keys.size())
	indices.fill(0)
	var attempts := 0
	while attempts<MAX_VARIANTS:
		attempts += 1
		var assignment: Dictionary = {}
		for i in range(keys.size()): assignment[keys[i]] = options[i][indices[i]]
		var items: Array = []
		var prep: Array = []
		var prep_seconds := 0.0
		if not prior.is_empty(): items.append(prior)
		for key in recipe.need:
			var item := Food.make_item(key,items.size()+1,db)
			var shape: String = assignment[key]
			if shape!="":
				item = Food.cut_item(item,items.size()+1,shape,db)
				var seconds := Food.cut_seconds(db.equipment.board.seconds,shape,db)
				prep_seconds += seconds
				prep.append({"key":key,"name":item.name,"shape":shape,"seconds":seconds,"color":item.color,"wildcard":not recipe.shapes.has(key)})
			items.append(item)
		var dish := Food.cook(items,recipe.station,99,db)
		if dish.get("recipe_id","")==recipe.id:
			return {"ok":true,"recipe_id":recipe.id,"name":recipe.name,"station":recipe.station,"items":items,"prep":prep,"prep_seconds":prep_seconds,"cook_seconds":Food.cook_seconds(db.equipment[recipe.station].seconds,items,recipe.station,db),"dish":dish}
		var j := keys.size()-1
		while j>=0:
			indices[j] += 1
			if indices[j]<options[j].size(): break
			indices[j] = 0
			j -= 1
		if j<0:
			return {"ok":false,"error":"「%s」的合法切法均被更具体的菜谱覆盖，实际烹饪无法命中。" % recipe.name}
	return {"ok":false,"error":"切法组合超过 %d 种，尚不能确定是否能命中目标配方。" % MAX_VARIANTS}

static func audit(db: Resource) -> Array:
	var records: Array = []
	for recipe in db.recipes:
		var result := analyze(db,recipe.id)
		var eligible := 0
		if result.ok:
			for guest in result.guests:
				if guest.rating>=70: eligible += 1
		var probability: Dictionary = result.get("probability",{})
		var first: float = probability.get("first",0.0) if result.ok else 0.0
		var locked: float = probability.get("locked",0.0) if result.ok else 0.0
		var reasons: Array = probability.get("blocked",[])
		var warning: String = result.get("error","")
		if not reasons.is_empty():
			warning = (warning+"；" if warning!="" else "")+"；".join(reasons)
		records.append({"id":recipe.id,"name":recipe.name,"station":recipe.station,"ok":result.ok,"points":result.get("dish",{}).get("points",0),"first":first,"locked":locked,"happy":eligible,"guests":db.guest_templates.size(),"warning":warning})
	return records
