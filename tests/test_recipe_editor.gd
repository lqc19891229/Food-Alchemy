extends SceneTree
const Importer = preload("res://tools/data_importer.gd")
const Store = preload("res://tools/resource_store.gd")
const Workspace = preload("res://tools/recipe_workspace.gd")
const Analysis = preload("res://tools/recipe_analysis.gd")
const Editor = preload("res://addons/wok_data/recipe_editor.gd")
const Food = preload("res://scripts/food_data.gd")
const Supply = preload("res://scripts/data/supply_rules.gd")
const Model = preload("res://scripts/kitchen_model.gd")
const TABLES := ["cuisines","ingredients","ingredient_cuts","cut_forms","recipes","equipment","guests","balance"]
var failures := 0
var checks := 0

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: "+message)

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var db: Resource = Importer.new().compile().data
	var expected := {"mapo":30,"mapo_sichuan":36,"mapo_pepper":42,"advanced_mapo":60}
	for recipe in db.recipes:
		var result := Analysis.analyze(db,recipe.id)
		check(result.ok,"recipe preview "+recipe.id+": "+str(result.get("error","")))
		if not result.ok: continue
		check(result.dish.recipe_id==recipe.id,"actual matched recipe "+recipe.id)
		check(result.guests.size()==db.guest_templates.size(),"guest preview "+recipe.id)
		check(result.probability.first>=0 and result.probability.locked<=1 and result.probability.locked>=result.probability.first-0.00000001,"probability range "+recipe.id)
		if expected.has(recipe.id): check(result.dish.points==expected[recipe.id],"baseline score "+recipe.id)
		if recipe.has("from"): check(result.stages.size()==2,"two stages "+recipe.id)
		if recipe.id=="chili_pork":
			check(result.stages[0].prep[0].shape!="strip","wildcard avoids more specific chili_pork_strip")
	var advanced := Analysis.analyze(db,"advanced_mapo")
	check(advanced.stages[0].dish.recipe_id=="pork_paste","actual predecessor matches")
	check(advanced.probability.columns[0].required.size()==2 and advanced.probability.columns[2].required.size()==3,"flattened advanced requirements")
	check(is_equal_approx(Supply.column_probability(db.for_cuisine("sichuan").pools[0],db.catalog,["tofu"],0),0.8),"four of five")
	check(is_equal_approx(Supply.column_probability(db.for_cuisine("sichuan").pools[0],db.catalog,["tofu","pork"],0),0.6),"two of five")
	check(Supply.recipe_probability(db,["tofu","tofu"],2).first==0.0,"duplicate same card impossible")
	check(not Supply.recipe_probability(db,["tofu","tofu"],2).blocked.is_empty(),"duplicate blocker")
	var spice_pool: Array = db.for_cuisine("sichuan").pools[2]
	# Exhaustively enumerate every initial 4-card subset and replacement outcome.
	var distribution: Dictionary = {}
	for a in range(spice_pool.size()):
		for b in range(a+1,spice_pool.size()):
			for c in range(b+1,spice_pool.size()):
				for d in range(c+1,spice_pool.size()):
					var initial: Array = [spice_pool[a],spice_pool[b],spice_pool[c],spice_pool[d]]
					var spicy: Array = []
					for key in spice_pool:
						if Supply.guaranteed(key,db.catalog,"sichuan"): spicy.append(key)
					var already := false
					for key in initial:
						if spicy.has(key): already = true
					if already: _accumulate(distribution,initial,1.0)
					else:
						for pos in range(4):
							for replacement in spicy:
								var fixed := initial.duplicate()
								fixed[pos] = replacement
								_accumulate(distribution,fixed,1.0/(4.0*spicy.size()))
	var total := Supply.choose(spice_pool.size(),4)
	for mask in range(1<<spice_pool.size()):
		var required: Array = []
		for i in range(spice_pool.size()):
			if mask & (1<<i): required.append(spice_pool[i])
		if required.size()>4: continue
		var p := 0.0
		for outcome in distribution:
			var valid := true
			for key in required:
				if not outcome.has(key): valid = false
			if valid: p += distribution[outcome]/total
		check(absf(p-Supply.column_probability(spice_pool,db.catalog,required,2,"sichuan"))<0.00000001,"exact spice distribution "+str(required))
	var model := Model.new(12345,null,"sichuan")
	var rng := RandomNumberGenerator.new()
	rng.state = model.rng.state
	check(model.roll_column(2)==Supply.roll_column(spice_pool,db.catalog,2,rng,"sichuan"),"runtime uses same supply rule")

	var folder := "user://recipe_editor_test_%d"%Time.get_ticks_usec()
	DirAccess.make_dir_recursive_absolute(folder)
	var output := folder.path_join("game_data.tres")
	for table in TABLES:
		var file_name: String = table+".csv"
		check(DirAccess.copy_absolute(Importer.TABLE_DIR.path_join(file_name),folder.path_join(file_name))==OK,"copy "+file_name)
	check(Importer.new().import_tables(folder,output).errors.is_empty(),"baseline import")
	var editor := Editor.new()
	editor.workspace.folder = folder
	editor.workspace.output = output
	# Reproduce the editor's host container instead of sizing the child directly.
	var host := VBoxContainer.new()
	root.add_child(host)
	host.size = Vector2(1350,650)
	host.add_child(editor)
	for frame in range(5): await process_frame
	check(editor.size.y>=640,"editor fills main-screen container vertically: "+str(editor.size))
	check(editor.recipe_list.size.y>=320,"recipe list uses remaining height: "+str(editor.recipe_list.size))
	check(editor.form_scroll.size.y>=440,"form scroll expands: "+str(editor.form_scroll.size))
	check(editor.preview_scroll.size.y>=400,"preview scroll expands: "+str(editor.preview_scroll.size))
	check(not editor.compact and editor.form_panel.visible and editor.preview_panel.visible,"wide layout shows both work panes")
	for i in range(1,5):
		var slot: Control = editor.form_box.get_node("IngredientSlot%d"%i)
		check(slot.size.x<=editor.form_scroll.size.x and slot.size.y>=30,"compact ingredient row within scroll width")
		var a: Rect2 = editor.fields["ingredient_%d"%i].get_global_rect()
		var b: Rect2 = editor.fields["shape_%d"%i].get_global_rect()
		check(a.end.x<=b.position.x and slot.get_global_rect().encloses(b),"ingredient and cut are on one non-overlapping row")
	# Simulate narrower editor main-screen and switch to preview without losing selection.
	host.size = Vector2(830,500)
	for frame in range(5): await process_frame
	check(editor.compact and editor.form_panel.visible and not editor.preview_panel.visible,"compact editor shows form only")
	editor._toggle_preview()
	for frame in range(3): await process_frame
	check(editor.preview_panel.visible and not editor.form_panel.visible and editor.preview_scroll.size.y>=250,"compact preview is reachable")
	editor.preview_tabs.current_tab = 1
	check(editor.last_analysis.has("probability"),"supply tab retains analysis")
	editor.preview_tabs.current_tab = 2
	check(editor.last_analysis.has("guests"),"guest tab retains analysis")
	editor.preview_tabs.current_tab = 0
	editor._toggle_preview()
	host.size = Vector2(1350,650)
	for frame in range(4): await process_frame
	editor.cuisine_filter.select(2)
	editor.cuisine_filter.item_selected.emit(2)
	check(editor.recipe_list.item_count==15,"cuisine filter shows 15 exclusive recipes")
	editor.cuisine_filter.select(1)
	editor.cuisine_filter.item_selected.emit(1)
	check(editor.recipe_list.item_count==10,"public recipe filter shows 10")
	editor.cuisine_filter.select(0)
	editor.cuisine_filter.item_selected.emit(0)
	editor.search.text = "豆腐"
	editor.search.text_changed.emit("豆腐")
	check(editor.recipe_list.item_count>5 and editor.recipe_list.item_count<55,"search matches ingredient names as well as recipe names")
	editor.search.clear()
	editor.search.text_changed.emit("")
	check(editor.loaded and editor.recipe_list.item_count==55,"editor loads list")
	check(editor.last_analysis.get("dish",{}).get("points",0)==30,"editor initial score")
	editor._open_overview()
	check(editor.overview_records.size()==55,"overview audits all recipes")
	var root_item: TreeItem = editor.overview_tree.get_root()
	check(root_item!=null and root_item.get_child_count()==55,"overview displays all recipes")
	editor.overview_dialog.hide()
	editor.search.text = "麻婆"
	editor.search.text_changed.emit("麻婆")
	check(editor.recipe_list.item_count==5,"search filters")
	editor.search.clear()
	editor.search.text_changed.emit("")
	editor._select_row(34)
	check(editor.last_analysis.stages.size()==2,"editor staged preview")
	editor._add()
	check(editor.dirty and editor.workspace.rows.size()==56,"editor creates draft")
	_edit_text(editor,"id","test_egg_salt")
	_edit_text(editor,"name","测试盐炒蛋")
	var name_field: Control = editor.fields["name"]
	var first_ingredient: Control = editor.fields["ingredient_1"]
	editor._open_picker(1)
	editor.picker_search.text = "egg"
	editor.picker_search.text_changed.emit("egg")
	check(editor.picker_list.item_count==1,"ingredient picker filters by ID")
	editor._accept_picker()
	editor.picker.hide()
	check(editor.workspace.rows[editor.selected].ingredient_1=="egg","ingredient picker updates correct slot")
	check(editor.fields["name"]==name_field and editor.fields["ingredient_1"]==first_ingredient,"ingredient changes preserve existing form controls")
	editor._set_slot_ingredient(1,"")
	check(editor.workspace.rows[editor.selected].ingredient_1=="" and editor.fields["shape_1"].disabled,"clear empties slot and disables cut selection")
	_select_option(editor,"ingredient_1","egg")
	_select_option(editor,"ingredient_2","salt")
	editor.fields["bonus_base"].value = 18
	editor.fields["notes"].text = "策划备注,带引号\"\n第二行"
	editor.fields["notes"].text_changed.emit()
	editor._refresh_preview()
	check(editor.last_errors.is_empty() and editor.last_analysis.ok,"editor dropdowns produce valid draft")
	check(editor.last_analysis.dish.name=="测试盐炒蛋" and editor.last_analysis.dish.points==38,"live score and name")
	check(Food.recipe_by_id("test_egg_salt").is_empty(),"preview doesn't mutate runtime resource")
	var old_csv := FileAccess.get_sha256(folder.path_join("recipes.csv"))
	var old_db := FileAccess.get_sha256(output)
	editor._duplicate()
	editor._refresh_preview()
	check(not editor.last_errors.is_empty(),"duplicate overlapping recipe rejected")
	editor._save()
	check(FileAccess.get_sha256(folder.path_join("recipes.csv"))==old_csv and FileAccess.get_sha256(output)==old_db,"invalid save preserves both files")
	editor._ask_delete()
	editor.confirm.confirmed.emit()
	editor.confirm.hide()
	await process_frame
	check(editor.workspace.rows.size()==56,"delete duplicate draft")
	editor._select_row(55)
	editor._save()
	check(not editor.dirty,"editor saves valid draft")
	var recompiled := Importer.new().compile(folder)
	check(recompiled.errors.is_empty(),"reopened CSV valid: "+str(recompiled.errors))
	var saved := ResourceLoader.load(output,"",ResourceLoader.CACHE_MODE_IGNORE)
	check(saved.source_hashes==recompiled.data.source_hashes and saved.recipes==recompiled.data.recipes,"saved resource matches actual CSV")
	check(Food.recipe_by_id("test_egg_salt",saved).notes=="策划备注,带引号\"\n第二行","CSV quoted multiline note round trip: "+str(Food.recipe_by_id("test_egg_salt",saved).notes))
	check(Analysis.analyze(saved,"test_egg_salt").dish.points==38,"saved runtime score")
	var source := folder.path_join("recipes.csv")
	var file := FileAccess.open(source,FileAccess.READ_WRITE)
	file.seek_end()
	file.store_string("\n")
	file.close()
	var external_hash := FileAccess.get_sha256(source)
	editor._select_row(55)
	_edit_text(editor,"name","不能覆盖外部修改")
	editor._save()
	check(editor.dirty and FileAccess.get_sha256(source)==external_hash,"external file conflict protected")
	editor._reload()
	check(not editor.dirty and editor.workspace.rows[55].name=="测试盐炒蛋","reload restores external data")
	root.remove_child(host)
	host.free()
	Store.remove_tree(folder)
	print("Recipe editor: %d checks, %d failures" % [checks,failures])
	quit(0 if failures==0 else 1)

func _accumulate(distribution: Dictionary, keys: Array, weight: float) -> void:
	var sorted := keys.duplicate()
	sorted.sort()
	distribution[sorted] = float(distribution.get(sorted,0.0))+weight

func _edit_text(editor: Control, key: String, value: String) -> void:
	var control: LineEdit = editor.fields[key]
	control.text = value
	control.text_changed.emit(value)

func _select_option(editor: Control, key: String, value: String) -> void:
	var control: OptionButton = editor.fields[key]
	for i in range(control.item_count):
		if control.get_item_metadata(i)==value:
			control.select(i)
			control.item_selected.emit(i)
			return
	check(false,"missing dropdown "+key+" "+value)
