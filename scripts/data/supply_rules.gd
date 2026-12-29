@tool
extends RefCounted
## Shared supply algorithm and its exact target-recipe probability.
const REEL_SIZE := 4
const GROUPS := ["main","side","spice"]

## Preserve the legacy full-catalog spicy guarantee in tools; in an actual
## cuisine run the same protection guarantees a local specialty seasoning.
static func guaranteed(key: String, catalog: Dictionary, cuisine_id: String) -> bool:
	return catalog[key].get("cuisine_id","")==cuisine_id if cuisine_id!="" else catalog[key].tags.has("麻辣")

static func roll_column(pool: Array, catalog: Dictionary, index: int, rng: RandomNumberGenerator, cuisine_id: String = "") -> Array:
	var remaining := pool.duplicate()
	var result: Array = []
	for i in range(REEL_SIZE):
		result.append(remaining.pop_at(rng.randi_range(0,remaining.size()-1)))
	if index == 2:
		var spicy := false
		for key in result:
			if guaranteed(key,catalog,cuisine_id): spicy = true
		if not spicy:
			var options: Array = []
			for key in pool:
				if guaranteed(key,catalog,cuisine_id): options.append(key)
			if not options.is_empty():
				result[rng.randi_range(0,result.size()-1)] = options[rng.randi_range(0,options.size()-1)]
	return result

static func choose(n: int, k: int) -> float:
	if n<0 or k<0 or k>n: return 0.0
	var result := 1.0
	for i in range(1,mini(k,n-k)+1):
		result *= float(n-i+1)/float(i)
	return result

static func column_probability(pool: Array, catalog: Dictionary, required: Array, index: int, cuisine_id: String = "") -> float:
	var n := pool.size()
	var k := required.size()
	if k>REEL_SIZE or n<REEL_SIZE: return 0.0
	var unique: Dictionary = {}
	for key in required:
		if not pool.has(key) or unique.has(key): return 0.0
		unique[key] = true
	var total := choose(n,REEL_SIZE)
	var initial := choose(n-k,REEL_SIZE-k)/total
	if index!=2: return initial
	var spicy := 0
	var required_spicy := 0
	for key in pool:
		if guaranteed(key,catalog,cuisine_id): spicy += 1
	for key in required:
		if guaranteed(key,catalog,cuisine_id): required_spicy += 1
	if spicy==0: return initial
	# All-nonspicy initial draws replace one uniformly selected card with
	# a uniformly selected spicy card. Account for both gains and losses.
	var t := k-required_spicy
	var no_spicy_with_required_nonspicy := choose(n-spicy-t,REEL_SIZE-t)/total
	var survives := float(REEL_SIZE-t)/float(REEL_SIZE)
	if required_spicy==0:
		initial -= no_spicy_with_required_nonspicy*(1.0-survives)
	elif required_spicy==1:
		initial += no_spicy_with_required_nonspicy*survives/float(spicy)
	return clampf(initial,0.0,1.0)

static func recipe_probability(db: Resource, ingredients: Array, rerolls: int) -> Dictionary:
	var groups: Array = [[],[],[]]
	var blocked: Array[String] = []
	var counts: Dictionary = {}
	for key in ingredients:
		if not db.catalog.has(key):
			blocked.append("未知食材 "+str(key)); continue
		var group := GROUPS.find(db.catalog[key].kind)
		if group<0: continue
		groups[group].append(key)
		counts[key] = int(counts.get(key,0))+1
	for key in counts:
		var group := GROUPS.find(db.catalog[key].kind)
		if counts[key]>1: blocked.append("%s ×%d：每站同种食材仅抽到一张" % [db.catalog[key].name,counts[key]])
		if not db.pools[group].has(key): blocked.append("%s 不在补给池" % db.catalog[key].name)
	var first := 1.0
	var with_locks := 1.0
	var columns: Array = []
	for i in range(3):
		if groups[i].size()>REEL_SIZE: blocked.append("%s 需求超过 4 张" % ["主料","配菜","调料"][i])
		var p := column_probability(db.pools[i],db.catalog,groups[i],i,db.active_cuisine_id)
		var eventual := 1.0-pow(1.0-p,1+maxi(rerolls,0))
		columns.append({"first":p,"locked":eventual,"required":groups[i]})
		first *= p
		with_locks *= eventual
	if not blocked.is_empty():
		first = 0.0
		with_locks = 0.0
	return {"first":first,"locked":with_locks,"columns":columns,"blocked":blocked,"rerolls":rerolls}
