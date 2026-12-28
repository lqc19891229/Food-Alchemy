extends SceneTree
const Food = preload("res://scripts/food_data.gd")
const Journal = preload("res://scripts/recipe_journal.gd")
const Advisor = preload("res://scripts/recipe_advisor.gd")
const Model = preload("res://scripts/kitchen_model.gd")
var checks := 0
var failures := 0
var discovered: Array = []

func check(ok: bool, detail: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: "+detail)

func _items(keys: Array) -> Array:
	var items: Array = []
	for key in keys: items.append(Food.make_item(key,items.size()+1))
	return items

func _cut(key: String, shape: String, id: int = 10) -> Dictionary:
	return Food.cut_item(Food.make_item(key,id),id,shape)

func _plan(id: String,items: Array) -> Dictionary:
	return Advisor.plan(Food.recipe_by_id(id),items)

func _find_uid(g: RefCounted,key: String) -> int:
	for item in g.pantry:
		if item.key==key: return item.uid
	return -1

func _setup_mapo(g: RefCounted) -> void:
	g.reels = [["tofu","pork","egg","chicken"],["mushroom","tomato","onion","potato"],["beanpaste","pepper","salt","stock"]]
	g.start_service()
	g.place(_find_uid(g,"tofu"),0)
	g.select_cut(0,"block")
	g.start_station(0)
	g.tick(3.0)
	g.place(g.stations[0].output.uid,1)
	g.place(_find_uid(g,"beanpaste"),1)

func _initialize() -> void:
	var folder := "user://wok_journal_test_%d"%Time.get_ticks_usec()
	var path := folder.path_join("recipes.json")
	DirAccess.make_dir_recursive_absolute(folder)
	var profile := Journal.new(path)
	var game := Model.new(123,profile)
	game.recipe_discovered.connect(func(id,_name): discovered.append(id))
	check(profile.discovered_count()==0 and not FileAccess.file_exists(path),"new journal empty")
	var reels := game.reels.duplicate(true)
	var rng_state := game.rng.state
	var count := game.planning_inventory().size()
	var advice := Advisor.query(game.planning_inventory())
	check(count==12 and advice.size()==Food.RECIPES.size(),"all recipes analyzed from supply")
	check(game.reels==reels and game.rng.state==rng_state and profile.records.is_empty(),"query doesn't mutate supply RNG or discovery")
	_setup_mapo(game)
	check(not profile.has_recipe("mapo"),"loading and cutting never discover classic recipe")
	check(Food.cook(game.stations[1].inputs,"wok",-1).recipe_id=="mapo","actual preview matches unknown recipe")
	check(not profile.has_recipe("mapo") and not FileAccess.file_exists(path),"preview doesn't write save")
	check(_plan("mapo",game.planning_inventory()).available,"loading inputs may be returned")
	game.start_station(1)
	check(not _plan("mapo",game.planning_inventory()).available,"working inputs not counted again")
	game.tick(1.0)
	check(not profile.has_recipe("mapo"),"partial cooking doesn't discover")
	game.tick(5.0)
	check(profile.has_recipe("mapo") and discovered==["mapo"],"completed cooking emits first discovery")
	check(profile.records.mapo.cooked==1 and profile.records.mapo.best_points==30,"record stores count and best score")
	check(FileAccess.file_exists(path) and not FileAccess.file_exists(path+".pending"),"atomic journal created")
	check(game.serve(game.stations[1].output.uid,0),"dish can serve normally")
	check(profile.records.mapo.cooked==1,"serving does not count again")
	var restored := Journal.new(path)
	check(restored.has_recipe("mapo") and restored.records.mapo.cooked==1,"journal restored from disk")
	var next := Model.new(456,restored)
	next.recipe_discovered.connect(func(id,_name): discovered.append(id))
	_setup_mapo(next)
	next.start_station(1)
	next.tick(6.0)
	check(restored.records.mapo.cooked==2 and discovered==["mapo"],"new voyage retains discovery, repeat only increments count")
	var reloaded := Journal.new(path)
	check(reloaded.records.mapo.cooked==2,"repeat count persisted")
	next.place(_find_uid(next,"egg"),2)
	next.place(_find_uid(next,"salt"),2)
	next.start_station(2)
	next.tick(9.0)
	check(not next.stations[2].output.recognized and restored.discovered_count()==1,"creative completed dish does not add journal entry")

	# Real current-inventory cases.
	check(_plan("mapo",_items(["tofu","beanpaste"])).available,"raw ingredient can be cut for known recipe")
	check(_plan("mapo",[_cut("tofu","slice"),Food.make_item("beanpaste",2)]).missing_count==1,"wrong committed cut is missing")
	check(_plan("garlic_tofu",[_cut("tofu","slice"),Food.make_item("garlic",2)]).available,"right committed cut is usable")
	check(_plan("mapo_sichuan",_items(["tofu","beanpaste"])).missing_count==1,"missing specific seasoning")
	check(_plan("mapo_sichuan",_items(["tofu","beanpaste","pepper"])).available,"added seasoning makes recipe possible")
	check(_plan("mapo_pepper",_items(["tofu","beanpaste","pepper","garlic"])).available,"complex recipe possible")
	check(_plan("chili_pork",_items(["pork","chili"])).available,"wildcard chooses legal non-specialized form")
	var strip_items := [_cut("pork","strip"),Food.make_item("chili",2)]
	check(not _plan("chili_pork",strip_items).available and _plan("chili_pork_strip",strip_items).available,"specific recipe shadows general one")
	var advanced := _plan("advanced_mapo",_items(["pork","beanpaste","tofu","stock","pepper"]))
	check(advanced.available and advanced.stages.size()==2 and advanced.dish.points==60,"full two-step plan from raw inventory")
	var prior := Food.cook([_cut("pork","mince"),Food.make_item("beanpaste",2)],"wok",20)
	var held := _items(["tofu","stock","pepper"])
	held.append(prior)
	var short_plan := _plan("advanced_mapo",held)
	check(short_plan.available and short_plan.stages.size()==1 and short_plan.prior_name=="酱香肉末","held predecessor bypasses historic ingredients")
	check(not _plan("advanced_mapo",_items(["tofu","stock","pepper"])).available,"missing predecessor and raw inputs")
	var cooked_twice: Dictionary = prior.duplicate(true)
	cooked_twice.heat_steps = 2
	held.pop_back()
	held.append(cooked_twice)
	check(not _plan("advanced_mapo",held).available,"twice-heated prior cannot be recooked again")

	# Actually cook both stages to verify the discovery events.
	var staged := Model.new(451,restored)
	staged.recipe_discovered.connect(func(id,_name): discovered.append(id))
	staged.reels = [["tofu","pork","egg","chicken"],["mushroom","tomato","onion","potato"],["beanpaste","pepper","salt","stock"]]
	staged.start_service()
	staged.place(_find_uid(staged,"pork"),0)
	staged.select_cut(0,"mince")
	staged.start_station(0)
	staged.tick(4.0)
	staged.place(staged.stations[0].output.uid,1)
	staged.place(_find_uid(staged,"beanpaste"),1)
	staged.start_station(1)
	staged.tick(5.0)
	check(restored.has_recipe("pork_paste") and discovered.has("pork_paste"),"predecessor discovered when finished")
	staged.place(staged.stations[1].output.uid,2)
	staged.place(_find_uid(staged,"tofu"),0)
	staged.select_cut(0,"block")
	staged.start_station(0)
	staged.tick(3.0)
	staged.place(staged.stations[0].output.uid,2)
	staged.place(_find_uid(staged,"stock"),2)
	staged.place(_find_uid(staged,"pepper"),2)
	staged.start_station(2)
	check(not restored.has_recipe("advanced_mapo"),"loading recook doesn't discover")
	staged.tick(9.0)
	check(staged.stations[2].output.recipe_id=="advanced_mapo" and restored.has_recipe("advanced_mapo") and discovered.has("advanced_mapo"),"final recook discovers its own entry")
	check(Journal.new(path).discovered_count()==3,"all classic discoveries persisted")

	# Synthetic future recipes verify quantities, flexible forms and no card reuse.
	var original := Food.RECIPES
	Food.RECIPES = original.duplicate(true)
	Food.RECIPES.append({"id":"repeat_test","name":"重复食材测试","station":"wok","need":["tofu","tofu","garlic"],"shapes":{},"bonus_base":8,"bonus_per_spice":4,"bonus_per_extra_heat":6})
	check(_plan("repeat_test",_items(["tofu","garlic"])).missing_count==1,"one card cannot satisfy two equal requirements")
	check(_plan("repeat_test",[_cut("tofu","slice"),_cut("tofu","block",11),Food.make_item("garlic",2)]).available,"unrestricted repeated cards may have different cuts")
	Food.RECIPES.append({"id":"repeat_block_test","name":"双豆腐块测试","station":"wok","need":["tofu","tofu","garlic"],"shapes":{"tofu":"block"},"bonus_base":8,"bonus_per_spice":4,"bonus_per_extra_heat":6})
	var mixed := [_cut("tofu","slice"),_cut("tofu","block",11),Food.make_item("garlic",2)]
	check(Food.cook(mixed,"wok",12).recipe_id=="repeat_test","specific shape applies to every matching ingredient, not merely last card")
	check(not _plan("repeat_block_test",mixed).available,"planner refuses wrong cut for either repeated slot")
	Food.RECIPES.append({"id":"parent_test","name":"前置测试","station":"wok","need":["egg","salt"],"shapes":{},"bonus_base":8,"bonus_per_spice":4,"bonus_per_extra_heat":6})
	Food.RECIPES.append({"id":"stage_test","name":"复烹重复测试","station":"pot","from":"parent_test","need":["egg","stock"],"shapes":{},"bonus_base":8,"bonus_per_spice":4,"bonus_per_extra_heat":6})
	check(_plan("stage_test",_items(["egg","salt","stock"])).missing_count==1,"two stages cannot spend same egg twice")
	check(_plan("stage_test",_items(["egg","egg","salt","stock"])).available,"second physical egg satisfies both stages")
	Food.RECIPES = original

	# Keep unknown old IDs and guard corrupt/unsupported files.
	var doc: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	doc.recipes["removed_recipe"] = {"cooked":1,"best_points":15}
	var f := FileAccess.open(path,FileAccess.WRITE)
	f.store_string(JSON.stringify(doc)); f.close()
	var archived := Journal.new(path)
	check(archived.has_recipe("removed_recipe") and archived.discovered_count()==3,"retired IDs preserved but excluded from current completion")
	var bad_path := folder.path_join("invalid.json")
	f = FileAccess.open(bad_path,FileAccess.WRITE)
	f.store_string('{"version":999,"recipes":{}}'); f.close()
	var invalid := Journal.new(bad_path)
	var before := FileAccess.get_sha256(bad_path)
	check(invalid.read_only and invalid.last_error!="","unsupported format detected")
	var mapo := Food.cook([_cut("tofu","block"),Food.make_item("beanpaste",2)],"wok",1)
	check(invalid.record_completed(mapo) and invalid.has_recipe("mapo"),"invalid save uses temporary in-memory progress")
	check(FileAccess.get_sha256(bad_path)==before,"unsupported save original preserved")
	for name in DirAccess.get_files_at(folder): DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)
	print("Recipe journal / advisor: %d checks, %d failures"%[checks,failures])
	quit(0 if failures==0 else 1)
