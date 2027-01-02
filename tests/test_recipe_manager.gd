extends SceneTree
const M=preload("res://scripts/tools/recipe_table_manager.gd")
const P=preload("res://scripts/research/position_data.gd")
const T=preload("res://scripts/core/recipe_table_resource.gd")
const Fixture="user://recipe_manager_test.tres"
const Split="user://split_recipe_fixture/ingredient_registry.tres"
const Storage=preload("res://scripts/tools/ingredient_storage.gd")
var failures:int=0
func check(ok:bool,message:String):
	if not ok:
		failures+=1
		push_error(message)
func _initialize():call_deferred("run")
func run():
	var project_hash:Dictionary=Storage.fingerprints(P.TABLE_PATH)
	var m=M.new()
	check(m.open(),"load real resource")
	check(m.rows==P.RECIPES and m.rows.size()==9,"manager and game share all nine recipes")
	var audit:Dictionary=m.validate()
	check(audit.ok and audit.counts==[9,0,0,0,0,0,0],"stock progression "+str(audit))
	check(m.matches("M------")[0][0]=="salt" and m.matches("A------")[0][0]=="vinegar","exact-position queries")
	var found:Array=m.filter_rows("",["W"],1)
	check(found.size()==1 and found[0][0]=="water","combined material and stage filters")
	check(m.same_materials("W------").size()==1,"same composition")
	check(m.filter_rows("蛋白质",[],1).any(func(row):return row[0]=="protein_block"),"Chinese search")
	# Work on an isolated editable resource; never modify repository data during test.
	var fixture=T.new()
	fixture.recipes=m.rows.duplicate(true)
	fixture.catalog_initialized=true
	fixture.ingredients=P.INGREDIENTS.duplicate(true)
	check(ResourceSaver.save(fixture,Fixture)==OK and m.open(Fixture),"fixture")
	check(m.update("salt","W------","conflict") and not m.validate().ok and not m.save() and not m.save(true),"reject conflicting recipe even with confirmation")
	check(m.undo() and m.validate().ok and m.redo() and not m.validate().ok and m.undo(),"undo/redo")
	var fixture_hash:String=FileAccess.get_sha256(Fixture)
	check(m.update("water","------W","too late"),"change water to level seven")
	audit=m.validate()
	check(audit.ok and not audit.warnings.is_empty() and audit.errors.is_empty(),"unreachable training is warning, not data error")
	check(not m.save() and FileAccess.get_sha256(Fixture)==fixture_hash,"warnings require explicit confirmation")
	check(m.save(true) and not m.dirty(),"confirmed warning saves successfully")
	var warning_reopen=M.new()
	check(warning_reopen.open(Fixture) and warning_reopen.get_row("water")[1]=="------W" and warning_reopen.validate().ok,"warning save persists")
	check(m.undo() and m.save(),"restore water")
	check(m.update("water","-------","empty recipe") and not m.validate().ok and not m.save(true),"empty recipe cannot be forced")
	check(m.undo(),"restore original recipe")
	check(m.validate().warnings.is_empty(),"restore stock progression")
	check(m.update("vinegar","-A-----","test") and m.validate().ok and m.dirty(),"valid later design edit")
	check(m.save() and not m.dirty(),"save and validate resource: "+m.last_error)
	var reopened=M.new()
	check(reopened.open(Fixture) and reopened.get_row("vinegar")==["vinegar","-A-----","test"],"save persists")
	# Confirm actual runtime functions interpret the persisted resource identically.
	var initial:Array=P.RECIPES
	P.RECIPES=reopened.rows
	check(P.match_board(["","m:acid","","","","",""])=="vinegar" and P.match_board(["m:acid","","","","","",""])=="","runtime consumes edited layout")
	P.RECIPES=initial
	check(reopened.swap_patterns("salt","sugar") and reopened.validate().ok,"swap without duplicate")
	# An independent writer must not be overwritten by a stale manager.
	check(m.update("msg","-T-----","external") and m.save(),"external writer")
	check(not reopened.save() and reopened.last_error.contains("其他程序"),"conflicting disk version blocked")
	DirAccess.remove_absolute(Fixture)
	var test_project_path:String="res://data/recipe_manager_test.tmp.tres"
	var test_resource=T.new()
	test_resource.recipes=P.RECIPES.duplicate(true)
	test_resource.catalog_initialized=true
	test_resource.ingredients=P.INGREDIENTS.duplicate(true)
	check(ResourceSaver.save(test_resource,test_project_path)==OK,"project fixture")
	check(m.open(test_project_path) and m.update("vinegar","-A-----","project save") and m.save(),"save project resource: "+m.last_error)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_project_path))
	var scene=load("res://scenes/recipe_manager.tscn").instantiate()
	root.size=Vector2i(1360,820)
	root.add_child(scene)
	await process_frame
	await process_frame
	check(scene.manager.rows.size()==9 and scene.tree.get_root().get_child_count()==9,"UI list")
	check(scene.get_node_or_null("invalid")==null and scene.find_child("RecipeBoard",true,false)!=null,"UI board")
	scene.switch_mode(true)
	scene.apply_pattern("M------")
	check(scene.result.text.contains("盐") and not scene.manager.dirty(),"query is non-mutating")
	scene.locate_match()
	check(scene.selected_id=="salt" and not scene.query_mode,"query locate")
	scene.apply_pattern("W------")
	check(scene.manager.dirty() and scene.save_btn.disabled and scene.result.text.contains("冲突"),"editor rejects duplicate save")
	scene.undo_edit()
	check(not scene.manager.dirty() and scene.current_pattern()=="M------","UI undo")
	scene.search.text="盐"
	scene.refresh_list()
	check(scene.tree.get_root().get_child_count()>0,"UI search")
	scene.clear_filters()
	scene.show_audit()
	await process_frame
	check(scene.diagnostics.text.contains("校验通过"),"audit UI")
	scene.audit_dialog.hide()
	await process_frame
	# UI confirmation writes only into an isolated fixture.
	DirAccess.make_dir_recursive_absolute(Storage.directory(Split))
	var entries:Array=[]
	for entry in P.TABLE.entries:
		entries.append(entry.id)
		check(DirAccess.copy_absolute(entry.resource_path,Storage.ingredient_path(Split,entry.id))==OK,"copy independent fixture")
	var registry_file=FileAccess.open(Split,FileAccess.WRITE)
	registry_file.store_string(Storage.registry_text(Split,entries,P.ID_REDIRECTS))
	registry_file.close()
	check(scene.manager.open(Split),"UI independent fixture")
	var before_split:Dictionary=Storage.fingerprints(Split)
	scene.selected_id="starch"
	scene.refresh_all()
	# The property dialog must offer an actual save, not just an in-memory apply.
	scene.open_properties("edit")
	await process_frame
	check(scene.property_save_btn.text=="保存修改" and scene.property_save_btn.is_visible_in_tree(),"visible direct save action")
	check(scene.get_viewport_rect().encloses(scene.property_save_btn.get_global_rect()) and scene.property_save_btn.global_position.y<scene.property_name.global_position.y,"save button visible above the editable form")
	# Simulate a shorter embedded game window and check the action stays visible.
	var normal_overlay_size:Vector2=scene.property_dialog.size
	scene.property_dialog.size=Vector2(900,480)
	scene.layout_property_dialog()
	await process_frame
	check(scene.property_dialog.get_global_rect().encloses(scene.property_save_btn.get_global_rect()),"save action stays visible in a short overlay")
	scene.property_dialog.size=normal_overlay_size
	scene.layout_property_dialog()
	await process_frame
	scene.property_name.text="测试淀粉"
	scene.property_save_btn.pressed.emit()
	await process_frame
	check(not scene.manager.dirty() and not scene.property_dialog.visible,"direct save clears draft")
	check(warning_reopen.open(Split) and warning_reopen.item_label("starch")=="测试淀粉" and warning_reopen.get_row("starch")[1]=="S------","starch renamed on disk without changing synthesis")
	var split_hash:Dictionary=Storage.fingerprints(Split)
	var changed:Array=[]
	for path in before_split:
		if before_split[path]!=split_hash.get(path):changed.append(path)
	check(changed==[Storage.ingredient_path(Split,"starch")],"single ingredient edit changes only its resource")
	scene.selected_id="water"
	scene.refresh_all()
	scene.open_properties("edit")
	scene.property_name.text="草稿饮用水"
	scene.property_draft_btn.pressed.emit()
	await process_frame
	check(scene.manager.dirty() and not scene.save_btn.disabled and Storage.fingerprints(Split)==split_hash,"draft does not save until footer action")
	scene.save_btn.pressed.emit()
	check(not scene.manager.dirty() and warning_reopen.open(Split) and warning_reopen.item_label("water")=="草稿饮用水","footer saves metadata draft")
	split_hash=Storage.fingerprints(Split)
	scene.open_properties("edit")
	scene.property_pattern.text="M------"
	scene.property_save_btn.pressed.emit()
	await process_frame
	check(scene.audit_dialog.visible and scene.manager.dirty() and scene.save_btn.disabled and Storage.fingerprints(Split)==split_hash,"direct save with duplicate pattern preserves unsaved draft")
	scene.audit_dialog.hide()
	scene.undo_edit()
	check(not scene.manager.dirty(),"undo invalid property draft")
	scene.open_properties("edit")
	scene.property_pattern.text="------W"
	scene.property_save_btn.pressed.emit()
	await process_frame
	check(not scene.save_btn.disabled and scene.save_btn.text=="确认后保存" and scene.summary.modulate==scene.GOLD,"yellow warning permits save")
	check(scene.warning_dialog.visible and scene.warning_details.text.contains("委托"),"confirmation dialog displays progression details")
	scene.warning_dialog.canceled.emit()
	scene.warning_dialog.hide()
	check(scene.manager.dirty() and Storage.fingerprints(Split)==split_hash,"cancel preserves draft and file")
	scene.save_table()
	await process_frame
	scene.warning_dialog.confirmed.emit()
	scene.warning_dialog.hide()
	check(not scene.manager.dirty() and Storage.fingerprints(Split)!=split_hash,"UI confirmation saves draft")
	check(warning_reopen.open(Split) and warning_reopen.get_row("water")[1]=="------W","UI confirmed file persists")
	# Restore water, then exercise actual independent file creation, rename and deletion.
	scene.undo_edit()
	check(scene.manager.save(),"restore water")
	var manager=scene.manager
	check(manager.create_ingredient("test_mint","薄荷","蔬菜","蔬菜") and manager.new_recipe("test_mint","WA-----","测试") and manager.save(),"create independent ingredient")
	check(FileAccess.file_exists(Storage.ingredient_path(Split,"test_mint")),"new file exists")
	check(manager.update_ingredient("test_mint","薄荷","蔬菜","蔬菜",null,"mint_new") and manager.save(),"rename independent ingredient")
	check(not FileAccess.file_exists(Storage.ingredient_path(Split,"test_mint")) and FileAccess.file_exists(Storage.ingredient_path(Split,"mint_new")),"rename changes filename")
	check(warning_reopen.open(Split) and warning_reopen.id_redirects.get("test_mint")=="mint_new","rename redirect persisted")
	check(manager.delete_ingredient("mint_new") and manager.save(),"delete independent ingredient")
	check(not FileAccess.file_exists(Storage.ingredient_path(Split,"mint_new")),"deleted file removed")
	check(warning_reopen.open(Split) and not warning_reopen.ingredients.has("mint_new"),"deleted registry entry removed")
	var external_file=Storage.ingredient_path(Split,"salt")
	var external=FileAccess.open(external_file,FileAccess.READ_WRITE)
	external.seek_end()
	external.store_string("\n")
	external.close()
	check(manager.update("salt","M------","外部修改测试") and not manager.save() and manager.last_error.contains("其他程序"),"external ingredient edit blocked")
	for file in DirAccess.get_files_at(Storage.directory(Split)):
		DirAccess.remove_absolute(Storage.directory(Split).path_join(file))
	DirAccess.remove_absolute(Storage.directory(Split))
	DirAccess.remove_absolute(Split)
	DirAccess.remove_absolute(Split.get_base_dir())
	await process_frame
	var margin:Control=scene.get_child(1)
	check(margin.get_combined_minimum_size().x<=1360 and margin.get_combined_minimum_size().y<=820,"layout minimum "+str(margin.get_combined_minimum_size()))
	check(Storage.fingerprints(P.TABLE_PATH)==project_hash,"repository resource unchanged")
	scene.queue_free()
	await process_frame
	print("Recipe manager: ",failures," failures")
	quit(failures)
