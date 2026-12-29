extends RefCounted
## Read-only target plans using the game's actual matcher. A plan is for one
## dish at a time, not a promise to cook every listed dish simultaneously.
const Food = preload("res://scripts/food_data.gd")
const MAX_VARIANTS := 10000
const MAX_COMBINATIONS := 10000

static func query(inventory: Array, db: Resource = null) -> Array:
	var results: Array = []
	var bases: Dictionary = {}
	for recipe in (db.recipes if db!=null else Food.RECIPES):
		if not recipe.has("from"):
			bases[recipe.id] = variants(recipe,{},db)
	for recipe in (db.recipes if db!=null else Food.RECIPES):
		results.append(plan(recipe,inventory,bases,db))
	return results

static func _default_result(recipe: Dictionary) -> Dictionary:
	return {"id":recipe.id,"available":false,"possible":false,"uncertain":false,"missing":[],"missing_count":0,"prep_count":0,"stages":[],"prior_name":"","dish":{}}

static func plan(recipe: Dictionary, inventory: Array, bases: Dictionary = {}, db: Resource = null) -> Dictionary:
	var best := _default_result(recipe)
	if db!=null and Food.recipe_by_id(recipe.id,db).is_empty(): return best
	var truncated := false
	var attempts := 0
	if not recipe.has("from"):
		var base: Dictionary = bases.get(recipe.id,{})
		if base.is_empty(): base = variants(recipe,{},db)
		truncated = base.truncated
		for stage in base.stages:
			attempts += 1
			var candidate := _candidate(recipe,[stage],inventory,"")
			if _better(candidate,best): best = candidate
	else:
		var parent := Food.recipe_by_id(recipe.from,db)
		if parent.is_empty() or parent.has("from"): return best
		# A completed predecessor is consumed as one card. Its old ingredients
		# never re-enter the supply or satisfy fresh requirements.
		for item in inventory:
			if item.get("recipe_id","")==recipe.from and Food.can_recook(item,recipe.station):
				var final := variants(recipe,item,db)
				truncated = truncated or final.truncated
				for stage in final.stages:
					attempts += 1
					var candidate := _candidate(recipe,[stage],inventory,item.name)
					if _better(candidate,best): best = candidate
					if attempts>=MAX_COMBINATIONS: break
			if attempts>=MAX_COMBINATIONS: break
		# Alternatively, make the predecessor from fresh cards and then recook.
		# Match the flattened needs together, so stages cannot reuse a card.
		var parents: Dictionary = bases.get(parent.id,{})
		if parents.is_empty(): parents = variants(parent,{},db)
		truncated = truncated or parents.truncated
		if not parents.stages.is_empty() and attempts<MAX_COMBINATIONS:
			# Cut forms change times, not a parent's tags, quality or recipe ID.
			var finals := variants(recipe,parents.stages[0].dish,db)
			truncated = truncated or finals.truncated
			for first in parents.stages:
				for second in finals.stages:
					attempts += 1
					var candidate := _candidate(recipe,[first,second],inventory,"")
					if _better(candidate,best): best = candidate
					if attempts>=MAX_COMBINATIONS: break
				if attempts>=MAX_COMBINATIONS: break
	if not best.available and (truncated or attempts>=MAX_COMBINATIONS): best.uncertain = true
	return best

static func _better(a: Dictionary,b: Dictionary) -> bool:
	if not b.possible: return true
	if a.missing_count!=b.missing_count: return a.missing_count<b.missing_count
	if a.stages.size()!=b.stages.size(): return a.stages.size()<b.stages.size()
	return a.prep_count<b.prep_count

static func _candidate(recipe: Dictionary,stages: Array,inventory: Array,prior_name: String) -> Dictionary:
	var requirements: Array = []
	for stage in stages: requirements.append_array(stage.requirements)
	var matched := _allocate(requirements,inventory)
	return {"id":recipe.id,"available":matched.missing.is_empty(),"possible":true,"uncertain":false,"missing":matched.missing,"missing_count":matched.missing.size(),"prep_count":matched.prep_count,"stages":stages,"prior_name":prior_name,"dish":stages.back().dish}

# Fixed-shape / ready cards are assigned first, then flexible raw cards.
# With same-key ingredients the raw cards support every allowed cut, so this
# greedy allocation gives the minimum number of missing slots.
static func _allocate(requirements: Array, inventory: Array) -> Dictionary:
	var used: Dictionary = {}
	var matched: Dictionary = {}
	for i in range(requirements.size()):
		var need: Dictionary = requirements[i]
		for j in range(inventory.size()):
			var item: Dictionary = inventory[j]
			if used.has(j) or item.get("kind","")=="dish" or item.get("key","")!=need.key: continue
			if item.get("state","") in ["cut","ready"] and item.get("shape","")==need.shape:
				used[j] = true
				matched[i] = true
				break
	var prep_count := 0
	var missing: Array = []
	for i in range(requirements.size()):
		if matched.has(i): continue
		var need: Dictionary = requirements[i]
		var found := false
		for j in range(inventory.size()):
			var item: Dictionary = inventory[j]
			if used.has(j) or item.get("kind","")=="dish" or item.get("key","")!=need.key: continue
			if need.shape!="" and Food.can_cut_as(item,need.shape):
				used[j] = true
				prep_count += 1
				found = true
				break
		if not found: missing.append(need)
	return {"missing":missing,"prep_count":prep_count}

static func variants(recipe: Dictionary,prior: Dictionary = {},db: Resource = null) -> Dictionary:
	var result := {"stages":[],"truncated":false}
	if not Food.EQUIPMENT.has(recipe.station) or recipe.need.size()+int(not prior.is_empty())>Food.EQUIPMENT[recipe.station].capacity: return result
	if recipe.get("from","")!="" and (prior.is_empty() or not Food.can_recook(prior,recipe.station) or prior.get("recipe_id","")!=recipe.from): return result
	var keys: Array = []
	var choices: Array = []
	for key in recipe.need:
		if not Food.CATALOG.has(key): return result
		keys.append(key)
		var data: Dictionary = Food.CATALOG[key]
		if recipe.shapes.has(key):
			var shape: String = recipe.shapes[key]
			if not data.cuts.has(shape): return result
			choices.append([shape])
		elif data.cuts.is_empty(): choices.append([""])
		else: choices.append(data.get("cut_order",data.cuts.keys()))
	var indices: Array[int] = []
	indices.resize(keys.size())
	indices.fill(0)
	var tries := 0
	while tries<MAX_VARIANTS:
		tries += 1
		var requirements: Array = []
		var items: Array = []
		if not prior.is_empty(): items.append(prior)
		for i in range(keys.size()):
			var key: String = keys[i]
			var shape: String = choices[i][indices[i]]
			var item := Food.make_item(key,items.size()+1)
			if shape!="":
				if not Food.can_cut_as(item,shape): return result
				item = Food.cut_item(item,items.size()+1,shape)
			items.append(item)
			requirements.append({"key":key,"shape":shape,"name":item.name})
		var dish := Food.cook(items,recipe.station,-1,db)
		if dish.get("recipe_id","")==recipe.id:
			result.stages.append({"recipe_id":recipe.id,"name":recipe.name,"station":recipe.station,"requirements":requirements,"prior_name":prior.get("name",""),"dish":dish})
		var j := keys.size()-1
		while j>=0:
			indices[j] += 1
			if indices[j]<choices[j].size(): break
			indices[j] = 0
			j -= 1
		if j<0: return result
	result.truncated = true
	return result

static func hint(recipe: Dictionary) -> String:
	var station: String = Food.EQUIPMENT.get(recipe.station,{"name":"烹饪"}).name
	var hint_text := "%s · %d 张新增卡" % [station,recipe.need.size()]
	if recipe.has("from"): hint_text += " · 需要前置成品"
	for key in recipe.need:
		if Food.CATALOG.has(key) and Food.CATALOG[key].kind!="spice":
			hint_text += " · 含"+Food.CATALOG[key].name
			return hint_text
	return hint_text

static func missing_text(missing: Array) -> String:
	var counts: Dictionary = {}
	for item in missing: counts[item.name] = int(counts.get(item.name,0))+1
	var names: Array = []
	for name in counts: names.append(name+(" ×%d"%counts[name] if counts[name]>1 else ""))
	return "、".join(names)
