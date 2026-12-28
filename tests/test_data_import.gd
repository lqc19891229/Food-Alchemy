extends SceneTree
const Importer = preload("res://tools/data_importer.gd")
const Food = preload("res://scripts/food_data.gd")
const Model = preload("res://scripts/kitchen_model.gd")
const TABLES := ["ingredients","ingredient_cuts","cut_forms","recipes","equipment","guests","balance"]
var failures := 0
var checks := 0

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + message)

func text_at(path: String) -> String:
	return FileAccess.get_file_as_string(path)

func write_text(path: String, content: String) -> void:
	var f := FileAccess.open(path,FileAccess.WRITE)
	f.store_string(content)

func _initialize() -> void:
	var folder := "user://wok_csv_test_%d" % Time.get_ticks_usec()
	var output := folder.path_join("test_data.tres")
	DirAccess.make_dir_recursive_absolute(folder)
	for table in TABLES:
		var file_name: String = table + ".csv"
		check(DirAccess.copy_absolute(Importer.TABLE_DIR.path_join(file_name),folder.path_join(file_name))==OK,"copy " + file_name)
	var compiler := Importer.new()
	var baseline: Dictionary = compiler.compile(folder)
	check(baseline.errors.is_empty(),"original CSV valid")
	check(baseline.data.source_hashes==Food.DATABASE.source_hashes,"source hashes match packaged data")
	check(baseline.data.catalog==Food.CATALOG and baseline.data.recipes==Food.RECIPES,"compiled data equals packaged runtime data")

	var recipe_path := folder.path_join("recipes.csv")
	var original := text_at(recipe_path)
	var renamed := original.replace("mapo,麻婆豆腐,wok,,tofu,block,beanpaste,,,,,,8,4,6,","mapo,测试麻婆豆腐,wok,,tofu,block,beanpaste,,,,,,18,4,6,")
	check(original!=renamed,"recipe fixture edited")
	write_text(recipe_path,renamed)
	var equipment_path := folder.path_join("equipment.csv")
	write_text(equipment_path,text_at(equipment_path).replace("wok,炒锅,5,4,","wok,测试炒锅,7,4,"))
	var guest_path := folder.path_join("guests.csv")
	write_text(guest_path,text_at(guest_path).replace("brook,布鲁克,","brook,测试顾客,"))

	var result: Dictionary = compiler.import_tables(folder,output)
	check(result.errors.is_empty(),"edited CSV imports: " + str(result.errors))
	if result.errors.is_empty():
		var db := ResourceLoader.load(output,"",ResourceLoader.CACHE_MODE_IGNORE)
		check(db != null,"generated resource loads")
		check(db.source_hashes!=Food.DATABASE.source_hashes,"changed CSV generates changed hashes")
		Food.RECIPES = db.recipes
		Food.EQUIPMENT = db.equipment
		Food.GUEST_TEMPLATES = db.guest_templates
		var dish := Food.cook([Food.cut_item(Food.make_item("tofu",1),2,"block"),Food.make_item("beanpaste",3)],"wok",4)
		check(dish.name=="测试麻婆豆腐","actual cooking reads edited name")
		check(dish.points==40,"actual cooking reads edited score bonus")
		var model := Model.new(123)
		check(model.stations[1].name=="测试炒锅" and is_equal_approx(model.stations[1].base_duration,7.0),"actual equipment reads edited duration")
		check(model.guests[0].name=="测试顾客","actual guests read edited template")
		var old_hash := FileAccess.get_sha256(output)
		write_text(recipe_path,renamed.replace("tofu,block,beanpaste","tofu,invalid_shape,no_such_item"))
		var invalid: Dictionary = compiler.import_tables(folder,output)
		check(not invalid.errors.is_empty(),"invalid references rejected")
		var errors := "\n".join(invalid.errors)
		check("recipes.csv:" in errors and "invalid_shape" in errors and "no_such_item" in errors,"error details include row and bad references")
		check(FileAccess.get_sha256(output)==old_hash,"invalid CSV cannot overwrite last good resource")
		write_text(recipe_path,renamed+"\nmapo,重复菜谱,wok,,tofu,block,beanpaste,,,,,,8,4,6,\n")
		check("重复菜谱 ID" in "\n".join(compiler.compile(folder).errors),"duplicate recipe ID rejected")
		write_text(recipe_path,renamed.replace("mapo,测试麻婆豆腐,wok,,","mapo,测试麻婆豆腐,wok,no_such_recipe,"))
		check("不存在的前置菜谱" in "\n".join(compiler.compile(folder).errors),"missing prerequisite rejected")
	for table in TABLES:
		DirAccess.remove_absolute(folder.path_join(table+".csv"))
	if FileAccess.file_exists(output): DirAccess.remove_absolute(output)
	DirAccess.remove_absolute(folder)
	print("Data import: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)
