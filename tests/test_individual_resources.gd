extends SceneTree
const Importer = preload("res://tools/data_importer.gd")
const Store = preload("res://tools/resource_store.gd")
const Sync = preload("res://tools/resource_csv_sync.gd")
const Food = preload("res://scripts/food_data.gd")
const Ingredient = preload("res://scripts/data/ingredient_resource.gd")
const Recipe = preload("res://scripts/data/recipe_resource.gd")
var checks := 0
var failures := 0

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: "+message)

func _initialize() -> void:
	var folder := "user://wok_resource_test_%d"%Time.get_ticks_usec()
	var output := folder.path_join("generated/game_data.tres")
	var tables := folder.path_join("tables")
	DirAccess.make_dir_recursive_absolute(tables)
	for file in Sync.TABLES:
		check(DirAccess.copy_absolute(Importer.TABLE_DIR.path_join(file),tables.path_join(file))==OK,"copy "+file)
	var imported := Importer.new().import_tables(tables,output)
	check(imported.errors.is_empty(),"first import "+str(imported.errors))
	if not imported.errors.is_empty():
		Store.remove_tree(folder)
		quit(1)
		return
	var db: Resource = Store.load_index(output)
	check(db.ingredient_entries.size()==29 and db.recipe_entries.size()==55 and db.cuisine_entries.size()==3,"87 entries in index")
	check(Store.link_errors(db,output).is_empty(),"all index links are actual external resources")
	check(db.mapped_signature==db.mapped_digest(),"saved mapped fingerprint matches")
	check(DirAccess.get_files_at(folder.path_join("ingredients")).size()==13,"13 independent ingredients")
	check(DirAccess.get_files_at(folder.path_join("seasonings")).size()==16,"16 independent seasonings")
	check(DirAccess.get_files_at(folder.path_join("recipes")).size()==55,"55 independent recipes")
	check(DirAccess.get_files_at(folder.path_join("cuisines")).size()==3,"3 independent cuisines")
	for entry in db.ingredient_entries:
		check(FileAccess.file_exists(entry.resource_path),"individual ingredient "+entry.id)
	for entry in db.recipe_entries:
		check(FileAccess.file_exists(entry.resource_path),"individual recipe "+entry.id)
	var tofu_path := folder.path_join("ingredients/tofu.tres")
	var mapo_path := folder.path_join("recipes/mapo.tres")
	var tofu: Ingredient = ResourceLoader.load(tofu_path,"",ResourceLoader.CACHE_MODE_IGNORE_DEEP)
	var mapo: Recipe = ResourceLoader.load(mapo_path,"",ResourceLoader.CACHE_MODE_IGNORE_DEEP)
	check(tofu.id=="tofu" and tofu.cuts.size()==2,"each ingredient can load individually")
	check(mapo.inputs[0].ingredient.resource_path==tofu_path and mapo.inputs[0].shape_id=="block","recipe refers to ingredient and cut")
	check(mapo.inputs[1].ingredient.resource_path==folder.path_join("seasonings/beanpaste.tres"),"recipe references shared seasoning")
	check(db.recipe_by_id("advanced_mapo").prerequisite.resource_path==folder.path_join("recipes/pork_paste.tres"),"two-step recipe references predecessor")
	var old_hash := Store.current_hash(mapo_path)
	check(Importer.new().import_tables(tables,output).errors.is_empty(),"unchanged reimport")
	check(Store.current_hash(mapo_path)==old_hash,"unchanged Resource file is byte-identical")
	# Opt-in artwork survives importer re-generation. No CSV columns required.
	var gradient := GradientTexture2D.new()
	gradient.gradient = Gradient.new()
	tofu.icon = gradient
	tofu.display_name = "测试豆腐"
	mapo.display_name = "测试麻婆豆腐"
	mapo.bonus_base = 18
	check(ResourceSaver.save(tofu,tofu_path)==OK and ResourceSaver.save(mapo,mapo_path)==OK,"Inspector-like individual changes saved")
	var cuisine_path := folder.path_join("cuisines/sichuan.tres")
	var cuisine: Resource = ResourceLoader.load(cuisine_path,"",ResourceLoader.CACHE_MODE_IGNORE_DEEP)
	cuisine.description = "测试菜系描述"
	check(ResourceSaver.save(cuisine,cuisine_path)==OK,"independent cuisine resource editable")
	db = Store.load_index(output)
	check(db.catalog.tofu.name=="测试豆腐","runtime index derives values from changed ingredient")
	check(db.recipe_by_id("mapo").display_name=="测试麻婆豆腐","runtime index derives changed recipe")
	var dish := Food.cook([Food.cut_item(Food.make_item("tofu",1,db),2,"block",db),Food.make_item("beanpaste",3,db)],"wok",4,db)
	check(dish.points==40 and dish.name=="测试麻婆豆腐","actual cooking reads independent recipe field")
	check(db.mapped_signature!=db.mapped_digest(),"individual edits detected")
	var csv_hash := Store.current_hash(tables.path_join("recipes.csv"))
	var edited_hash := Store.current_hash(mapo_path)
	var conflict := Importer.new().import_tables(tables,output)
	check(not conflict.errors.is_empty() and Store.current_hash(mapo_path)==edited_hash,"CSV import cannot silently overwrite Inspector edits")
	var exported := Sync.export_tables(tables,output)
	check(exported.errors.is_empty(),"Resource -> CSV export "+str(exported.errors))
	if not exported.errors.is_empty():
		Store.remove_tree(folder)
		quit(1)
		return
	check(Store.current_hash(tables.path_join("recipes.csv"))!=csv_hash,"recipe table updated")
	var compiled := Importer.new().compile(tables)
	check(compiled.errors.is_empty() and compiled.data.catalog.tofu.name=="测试豆腐","ingredient CSV updated")
	check(compiled.data.recipe_by_id("mapo").bonus_base==18,"recipe CSV updated")
	check(compiled.data.cuisine_by_id("sichuan").description=="测试菜系描述","cuisine CSV updated from Inspector")
	db = Store.load_index(output)
	check(db.mapped_signature==db.mapped_digest() and Store.link_errors(db,output).is_empty(),"round trip keeps links and signature")
	check(db.ingredient_by_id("tofu").icon!=null,"artwork preserved after Resource export")
	var recipe_csv := tables.path_join("recipes.csv")
	var before := FileAccess.get_file_as_string(recipe_csv)
	# A normal CSV change updates the single resource; unrelated ingredient remains.
	var changed := before.replace("mapo,测试麻婆豆腐,","mapo,表格麻婆豆腐,")
	check(changed!=before,"CSV fixture changed")
	Store.write_bytes(recipe_csv,changed.to_utf8_buffer())
	var result := Importer.new().import_tables(tables,output)
	check(result.errors.is_empty(),"CSV -> independent resource "+str(result.errors))
	db = Store.load_index(output)
	check(db.recipe_by_id("mapo").display_name=="表格麻婆豆腐" and db.ingredient_by_id("tofu").icon!=null,"CSV updates recipe, keeps art")
	# Add and delete a genuine recipe through the table. Existing files persist.
	var extra := "\nresource_egg_salt,新增盐炒蛋,wok,,egg,,salt,,,,,,8,4,6,\n"
	Store.write_bytes(recipe_csv,(changed+extra).to_utf8_buffer())
	check(Importer.new().import_tables(tables,output).errors.is_empty(),"CSV adds recipe")
	check(FileAccess.file_exists(folder.path_join("recipes/resource_egg_salt.tres")),"new .tres created")
	Store.write_bytes(recipe_csv,changed.to_utf8_buffer())
	check(Importer.new().import_tables(tables,output).errors.is_empty(),"CSV deletes recipe")
	check(not FileAccess.file_exists(folder.path_join("recipes/resource_egg_salt.tres")),"only obsolete tracked .tres removed")
	check(FileAccess.file_exists(mapo_path) and FileAccess.file_exists(tofu_path),"other resources retained")
	# External table change prevents Resource export.
	Store.write_bytes(recipe_csv,(changed+"\n").to_utf8_buffer())
	var external := Store.current_hash(recipe_csv)
	check(not Sync.export_tables(tables,output).errors.is_empty(),"external CSV changes prevent overwrite")
	check(Store.current_hash(recipe_csv)==external,"external CSV unchanged")
	Store.remove_tree(folder)
	print("Individual resources: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
