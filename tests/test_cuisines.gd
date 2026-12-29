extends SceneTree
const Food = preload("res://scripts/food_data.gd")
const Model = preload("res://scripts/kitchen_model.gd")
const Advisor = preload("res://scripts/recipe_advisor.gd")
const Supply = preload("res://scripts/data/supply_rules.gd")
const Importer = preload("res://tools/data_importer.gd")
const Store = preload("res://tools/resource_store.gd")
const Sync = preload("res://tools/resource_csv_sync.gd")
var checks := 0
var failures := 0

func check(condition: bool, detail: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: "+detail)

func verify_draw(g: RefCounted) -> void:
	var seen: Dictionary = {}
	for i in range(3):
		check(g.reels[i].size()==4,"four cards per column")
		for key in g.reels[i]:
			check(g.supply_pools()[i].has(key) and not seen.has(key),"unique in-scope supply "+key)
			seen[key] = true
	var local_spice := false
	for key in g.reels[2]:
		if Food.CATALOG[key].cuisine_id==g.cuisine_id: local_spice = true
	check(local_spice,"at least one local seasoning")
	var used: Dictionary = {}
	check(g.guest_solutions.size()==3,"three separate candidate meals")
	for i in range(g.guest_solutions.size()):
		var witness: Dictionary = g.guest_solutions[i]
		var dish := Food.cook(witness.cards,witness.station,-1,g.recipe_db)
		check(Food.score(dish,g.guests[i])>=70,"candidate satisfies guest "+str(i))
		for card in witness.cards:
			check(seen.has(card.key) and not used.has(card.key),"guest solutions consume distinct available cards")
			used[card.key] = true

func play_day(g: RefCounted) -> void:
	g.start_service()
	var solutions: Array = g.guest_solutions
	for i in range(solutions.size()):
		var solution: Dictionary = solutions[i]
		var station_index := 1 if solution.station=="wok" else 2
		for card in solution.cards:
			var id := -1
			for item in g.pantry:
				if item.key==card.key: id = item.uid; break
			check(id>=0,"witness raw card in pantry")
			if card.shape!="":
				check(g.place(id,0) and g.select_cut(0,card.shape) and g.start_station(0),"cut using actual model")
				g.tick(g.stations[0].duration)
				id = g.stations[0].output.uid
			check(g.place(id,station_index),"load actual cooking station")
		check(g.start_station(station_index),"start actual station")
		g.tick(g.stations[station_index].duration)
		if g.guests[i].status=="incoming": g.tick(maxf(0.0,g.guests[i].arrival-g.elapsed))
		check(g.serve(g.stations[station_index].output.uid,i),"serve disjoint witness dish")
		check(g.guests[i].score>=70,"satisfying actual service")
	check(g.day_happy==3 and g.reputation==4 and g.pantry.size()==3,"three happy guests and three spare cards")

func _initialize() -> void:
	var db := Food.DATABASE
	check(db.cuisines.size()==3 and db.recipes.size()==55,"three cuisines, 55 classic recipes")
	var common := 0
	for recipe in db.recipes:
		if recipe.cuisine_id=="": common += 1
	check(common==10,"10 public recipes")
	for cuisine in db.cuisines:
		var scope: Resource = db.for_cuisine(cuisine.id)
		check(scope.active_cuisine_id==cuisine.id and scope.recipes.size()==25,"25 available to "+cuisine.id)
		var catalog: Dictionary = scope.catalog
		for recipe in scope.recipes:
			check(recipe.cuisine_id in ["",cuisine.id],"only correct recipe scope")
			for key in recipe.need: check(catalog.has(key),"recipe input in scoped catalog")
			if recipe.has("from"): check(not Food.recipe_by_id(recipe.from,scope).is_empty(),"predecessor in scope")
			var plan := Advisor.plan(recipe,[],{},scope)
			check(plan.possible,"scope matcher can hit "+recipe.id)
			check(Supply.recipe_probability(scope,plan.stages[0].requirements.map(func(req): return req.key),2).first>0.0,"stage input probability positive")
		var public_spices: Array = []
		for key in scope.pools[2]:
			if catalog[key].cuisine_id=="": public_spices.append(key)
		check(is_zero_approx(Supply.column_probability(scope.pools[2],catalog,public_spices.slice(0,4),2,cuisine.id)),"four public spices impossible")
		for seed_value in range(24):
			var g := Model.new(seed_value,null,cuisine.id)
			verify_draw(g)
			var locked: Array = g.reels[0].duplicate()
			g.lock_reel(0)
			check(g.reroll() and g.reels[0]==locked,"locked column survives")
			verify_draw(g)
			var plans := Advisor.query(g.planning_inventory(),scope)
			check(plans.size()==25,"advisor only returns current cuisine")
		var voyage := Model.new(981,null,cuisine.id)
		for day in range(3):
			verify_draw(voyage)
			play_day(voyage)
			if day<2:
				check(voyage.phase=="results","intermediate result")
				voyage.next_day()
		check(voyage.phase=="won" and voyage.total_happy==9 and voyage.cuisine_id==cuisine.id,"full cuisine voyage")
	# Same public-only ingredients may make an exclusive recipe in its home
	# cuisine, but a creative dish elsewhere. Score formula remains unchanged.
	var meat := Food.cut_item(Food.make_item("chicken",1),1,"block")
	var ingredients := [meat,Food.make_item("sugar",2),Food.make_item("vinegar",3),Food.make_item("soy",4)]
	check(Food.cook(ingredients,"wok",1,db.for_cuisine("shandong")).recipe_id=="sweet_sour_chicken","exclusive classic recognized at home")
	check(not Food.cook(ingredients,"wok",1,db.for_cuisine("sichuan")).recognized,"same ingredients cannot unlock another cuisine")
	check(Food.recipe_by_id("mapo",db.for_cuisine("cantonese")).is_empty(),"other cuisine recipe not indexed")
	# Explicit invalid memberships and insufficient exclusive pool are rejected.
	var folder := "user://wok_cuisine_test_%d"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(folder)
	for file in Sync.TABLES:
		check(DirAccess.copy_absolute(Importer.TABLE_DIR.path_join(file),folder.path_join(file))==OK,"copy "+file)
	var path := folder.path_join("recipes.csv")
	var original := FileAccess.get_file_as_string(path)
	var invalid := original.replace("mapo,麻婆豆腐,wok,,tofu,block,beanpaste,,,,,,8,4,6,,sichuan","mapo,麻婆豆腐,wok,,tofu,block,beanpaste,,,,,,8,4,6,,cantonese")
	check(invalid!=original,"membership conflict fixture")
	Store.write_bytes(path,invalid.to_utf8_buffer())
	check("菜系不能使用其他菜系专属食材" in "\n".join(Importer.new().compile(folder).errors),"cross-cuisine ingredient rejected")
	Store.remove_tree(folder)
	print("Cuisine rules: %d checks, %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)
