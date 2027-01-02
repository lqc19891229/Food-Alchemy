extends SceneTree
const M=preload("res://scripts/tools/recipe_table_manager.gd")
const P=preload("res://scripts/v27/position_data.gd")
const T=preload("res://scripts/v27/recipe_table_resource.gd")
const Model=preload("res://scripts/v27/position_model.gd")
const Rules=preload("res://scripts/v20/refinement_data.gd")
const Art=preload("res://scripts/v21/pixel_assets.gd")
const Fixture="user://ingredient_manager_test.tres"
var failures:int=0
func check(ok:bool,message:String):
	if not ok:
		failures+=1
		push_error(message)
func _initialize():call_deferred("run")
func run():
	var hash:String=FileAccess.get_sha256(P.TABLE_PATH)
	var m=M.new()
	check(m.open() and m.ingredients.size()==9,"catalog load")
	check(m.image_spec_note(m.ingredients.water.image).contains("旧规格"),"126 pixel legacy accepted")
	check(m.image_spec_note(null).contains("待补图"),"missing image advisory")
	check(m.validate().ok and m.validate().warnings.is_empty() and not m.validate().notes.any(func(note):return note.contains("待补图")),"complete image bindings do not report missing art")
	var prototype:Texture2D=load("res://assets/pixel/workshop.png")
	check(m.image_spec_note(prototype).contains("建议 128×128"),"nonstandard image size advisory")
	P.activate_catalog()
	var linked:int=0
	for id in m.ingredients:
		var icon:Texture2D=m.ingredients[id].image
		if icon==null:
			check(Art.ingredient(id)==null,"unillustrated ingredient "+id)
			continue
		linked+=1
		check(not icon is AtlasTexture and icon.resource_path==Art.INGREDIENT_DIRECTORY+id+".png" and icon.get_size() in [Vector2(126,126),Vector2(128,128)],"independent binding "+id)
		check(Art.ingredient(id).resource_path==icon.resource_path,"runtime binding "+id)
	check(linked==9,"all nine independent sprites bound")
	var resource=T.new()
	resource.recipes=m.rows.duplicate(true)
	resource.catalog_initialized=true
	resource.ingredients=m.ingredients.duplicate(true)
	check(ResourceSaver.save(resource,Fixture)==OK and m.open(Fixture),"fixture")
	# A legacy catalog ID absent from the active table can be restored by renaming.
	var vinegar_icon:Texture2D=load("res://assets/ingredients/vinegar.png")
	check(m.update_ingredient("citric","醋","调味料","基础调味",vinegar_icon,"vinegar"),"rename citric to inactive legacy vinegar ID")
	check(m.get_row("vinegar")[1]=="A------" and not m.ingredients.has("citric") and m.id_redirects.get("citric")=="vinegar" and m.validate().ok,"renamed vinegar retains active recipe")
	check(m.save(),"save restored legacy ID: "+m.last_error)
	var vinegar_reopen=M.new()
	check(vinegar_reopen.open(Fixture) and vinegar_reopen.item_label("vinegar")=="醋","restored ID persisted")
	var saved_redirects:Dictionary=M.Catalog.managed_id_redirects
	M.Catalog.managed_id_redirects=vinegar_reopen.id_redirects
	check(M.Catalog.current_id("citric")=="vinegar" and M.Catalog.original_id("vinegar")=="vinegar","restored ID uses its own cooking semantics")
	M.Catalog.managed_id_redirects=saved_redirects
	check(m.undo() and m.ingredients.has("citric") and m.save(),"undo restored legacy ID")
	var image:Texture2D=load("res://assets/pixel/workshop.png")
	check(m.delete_ingredient("citric") and m.delete_ingredient("msg"),"free unused test patterns")
	check(m.create_ingredient("new_food","新食材","蔬菜","蔬菜",image),"new ingredient")
	check(m.filter_rows("新食材",[],0).size()==1 and m.get_row("new_food").is_empty(),"ingredient without recipe")
	check(m.new_recipe("new_food","A------","测试用途") and m.new_recipe("new_food","T------","替代配方"),"multiple recipes")
	check(m.validate().ok and m.validate().counts[0]==8,"count distinct ingredients, not alternate recipes")
	check(m.update_ingredient("new_food","测试食材","水果","水果",image),"modify metadata")
	check(m.undo() and m.item_label("new_food")=="新食材" and m.redo(),"attribute undo redo")
	check(m.save(),"save with image: "+m.last_error)
	var r=M.new()
	check(r.open(Fixture) and r.ingredients.new_food.image is Texture2D and r.recipe_indices("new_food").size()==2,"metadata and image persisted")
	var previous_rows:Array=P.RECIPES
	var previous_ingredients:Dictionary=P.INGREDIENTS
	P.RECIPES=r.rows
	P.INGREDIENTS=r.ingredients
	var model=Model.new()
	check(model.catalog().has("new_food") and Rules.label("new_food")=="测试食材" and Rules.category("new_food")=="水果","runtime metadata")
	check(Art.ingredient("new_food")!=null,"runtime custom image")
	var water_icon:Texture2D=r.ingredients.water.image
	check(r.update_ingredient("water","水","调味料","基础调味",null),"clear image")
	P.activate_catalog()
	check(Art.ingredient("water")==null,"cleared image has no fallback")
	check(r.update_ingredient("water","水","调味料","基础调味",water_icon),"restore water image")
	P.activate_catalog()
	check(P.match_board(P.pattern_board("A------"))=="new_food" and P.match_board(P.pattern_board("T------"))=="new_food","alternative actual matching")
	model.edit_position(0,"m:acid")
	check(model.synthesize().ok and model.discovery_count()==1,"actual synthesis")
	model.edit_position(0,"m:aroma")
	check(model.synthesize().ok and model.discovery_count()==1,"alternative doesn't count twice")
	check(model.accept("train_sugar") and model.print_batch(["new_food"]).ok and model.counts().has("new_food"),"new food actually printable")
	check(r.delete_recipe("new_food",0) and r.ingredients.has("new_food") and r.recipe_indices("new_food").size()==1,"delete only recipe")
	check(r.delete_ingredient("water") and r.validate().ok and not r.validate().warnings.is_empty(),"referenced deletion allowed with warning")
	check(not r.save() and r.save(true),"confirmed deletion")
	check(r.undo() and r.ingredients.has("water"),"restore deleted ingredient")
	check(r.update_ingredient("new_food","测试食材","水果","水果",Art.default_ingredient("rice")) and r.save(),"independent image save: "+r.last_error)
	P.RECIPES=previous_rows
	P.INGREDIENTS=previous_ingredients
	P.activate_catalog()
	DirAccess.remove_absolute(Fixture)
	var ui=load("res://scenes/recipe_manager.tscn").instantiate()
	root.size=Vector2i(1360,820)
	root.add_child(ui)
	await process_frame
	check(ui.preview_for("water").resource_path=="res://assets/ingredients/water.png","UI displays direct binding")
	ui.open_properties("edit")
	check(ui.property_image.resource_path=="res://assets/ingredients/water.png" and ui.property_image_label.text.contains("126×126"),"UI displays bound image and dimensions")
	ui.property_image=null
	ui.refresh_property_image()
	check(ui.property_preview.texture==null,"UI clears image without fallback")
	ui.property_dialog.hide()
	ui.manager.delete_ingredient("citric")
	ui.manager.delete_ingredient("msg")
	ui.refresh_all()
	ui.open_properties("new")
	ui.property_id.text="ui_food"
	ui.property_name.text="界面食材"
	ui.property_pattern.text="A------"
	ui.select_image_resource("res://assets/pixel/workshop.png")
	ui.apply_properties()
	check(ui.manager.ingredients.has("ui_food") and ui.selected_id=="ui_food" and ui.selected_preview.texture!=null,"UI create and select resource")
	ui.add_recipe()
	ui.apply_pattern("T------")
	check(ui.manager.recipe_indices("ui_food").size()==2 and ui.tree.get_root().get_child_count()==8,"UI alternatives belong to one ingredient row")
	ui.request_remove("recipe")
	ui.confirm_remove()
	ui.remove_dialog.hide()
	check(ui.manager.recipe_indices("ui_food").size()==1,"UI delete recipe")
	ui.open_properties("edit")
	check(ui.property_id.editable and ui.property_name.editable,"UI ID and name editable")
	ui.property_id.text="ui_renamed"
	ui.property_name.text="更名后的食材"
	ui.apply_properties()
	check(ui.selected_id=="ui_renamed" and ui.manager.item_label("ui_renamed")=="更名后的食材" and ui.manager.get_row("ui_renamed")[1]=="A------","UI rename retains synthesis")
	ui.open_properties("copy")
	ui.property_id.text="ui_copy"
	ui.apply_properties()
	check(ui.manager.ingredients.has("ui_copy") and not ui.manager.validate().ok,"copy creates editable duplicate")
	ui.apply_pattern("AA-----")
	check(ui.manager.validate().ok,"modify duplicate")
	ui.request_remove("ingredient")
	ui.confirm_remove()
	ui.remove_dialog.hide()
	check(not ui.manager.ingredients.has("ui_copy"),"UI delete ingredient")
	ui.undo_edit()
	check(ui.manager.ingredients.has("ui_copy"),"UI undo deletion")
	await process_frame
	check(ui.get_child(1).get_combined_minimum_size().x<=1360 and ui.get_child(1).get_combined_minimum_size().y<=820,"manager layout")
	check(FileAccess.get_sha256(P.TABLE_PATH)==hash,"project resource not modified")
	ui.queue_free()
	await process_frame
	print("Ingredient manager: ",failures," failures")
	quit(failures)
