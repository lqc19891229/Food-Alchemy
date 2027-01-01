extends SceneTree
const M=preload("res://scripts/tools/recipe_table_manager.gd")
const P=preload("res://scripts/v27/position_data.gd")
const T=preload("res://scripts/v27/recipe_table_resource.gd")
const Fixture="user://recipe_manager_test.tres"
var failures:int=0
func check(ok:bool,message:String):
	if not ok:
		failures+=1
		push_error(message)
func _initialize():call_deferred("run")
func run():
	var hash:String=FileAccess.get_sha256(P.TABLE_PATH)
	var m=M.new()
	check(m.open(),"load real resource")
	check(m.rows==P.RECIPES and m.rows.size()==66,"manager and game share all 66 recipes")
	var audit:Dictionary=m.validate()
	check(audit.ok and audit.counts==[7,6,14,14,11,8,6],"stock progression "+str(audit))
	check(m.matches("M------")[0][0]=="salt" and m.matches("-M-----")[0][0]=="alkali","exact-position queries")
	var found:Array=m.filter_rows("",["W","G"],4)
	check(not found.is_empty() and found.all(func(row):return str(row[1]).contains("W") and str(row[1]).contains("G") and m.level(row[1])==4),"combined material and stage filters")
	check(m.same_materials("WGFA---").any(func(row):return row[0]=="tomato"),"same composition, different arrangement")
	check(m.filter_rows("牛肉",[],7).any(func(row):return row[0]=="beef"),"Chinese search")
	# Work on an isolated editable resource; never modify repository data during test.
	var fixture=T.new()
	fixture.recipes=m.rows.duplicate(true)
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
	for id in ["water","salt","sugar","protein_block"]:
		var code:String=m.get_row(id)[1][0]
		check(m.update(id,"------"+code,"stage count test"),"move "+id)
	audit=m.validate()
	check(audit.ok and audit.warnings.any(func(warning):return warning.contains("Lv.1 仅有")),"insufficient stage discoveries is warning")
	check(m.update("water","-------","empty recipe") and not m.validate().ok and not m.save(true),"empty recipe cannot be forced")
	for i in range(5):check(m.undo(),"restore original recipes")
	check(m.validate().warnings.is_empty(),"restore stock progression")
	check(m.update("salt","A------","test") and m.validate().ok and m.dirty(),"valid position edit")
	check(m.save() and not m.dirty(),"save and validate resource: "+m.last_error)
	var reopened=M.new()
	check(reopened.open(Fixture) and reopened.get_row("salt")==["salt","A------","test"],"save persists")
	# Confirm actual runtime functions interpret the persisted resource identically.
	var initial:Array=P.RECIPES
	P.RECIPES=reopened.rows
	check(P.match_board(["m:acid","","","","","",""])=="salt" and P.match_board(["m:mineral","","","","","",""])=="","runtime consumes edited layout")
	P.RECIPES=initial
	check(reopened.swap_patterns("salt","sugar") and reopened.validate().ok,"swap without duplicate")
	# An independent writer must not be overwritten by a stale manager.
	check(m.update("salt","T------","external") and m.save(),"external writer")
	check(not reopened.save() and reopened.last_error.contains("其他程序"),"conflicting disk version blocked")
	DirAccess.remove_absolute(Fixture)
	var test_project_path:String="res://data/recipe_manager_test.tmp.tres"
	var test_resource=T.new()
	test_resource.recipes=P.RECIPES.duplicate(true)
	check(ResourceSaver.save(test_resource,test_project_path)==OK,"project fixture")
	check(m.open(test_project_path) and m.update("salt","A------","project save") and m.save(),"save project resource: "+m.last_error)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_project_path))
	var scene=load("res://scenes/recipe_manager.tscn").instantiate()
	root.size=Vector2i(1360,820)
	root.add_child(scene)
	await process_frame
	await process_frame
	check(scene.manager.rows.size()==66 and scene.tree.get_root().get_child_count()==66,"UI list")
	check(scene.get_node_or_null("invalid")==null and scene.find_child("RecipeBoard",true,false)!=null,"UI board")
	scene.switch_mode(true)
	scene.apply_pattern("-M-----")
	check(scene.result.text.contains("食用碱") and not scene.manager.dirty(),"query is non-mutating")
	scene.locate_match()
	check(scene.selected_id=="alkali" and not scene.query_mode,"query locate")
	scene.apply_pattern("--M----")
	check(scene.manager.dirty() and scene.save_btn.disabled and scene.result.text.contains("冲突"),"editor rejects duplicate save")
	scene.undo_edit()
	check(not scene.manager.dirty() and scene.current_pattern()=="-M-----","UI undo")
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
	var ui_fixture=T.new()
	ui_fixture.recipes=P.RECIPES.duplicate(true)
	check(ResourceSaver.save(ui_fixture,Fixture)==OK and scene.manager.open(Fixture),"UI warning fixture")
	scene.selected_id="water"
	scene.refresh_all()
	scene.apply_pattern("------W")
	check(not scene.save_btn.disabled and scene.save_btn.text=="确认后保存" and scene.summary.modulate==scene.GOLD,"yellow warning permits save")
	fixture_hash=FileAccess.get_sha256(Fixture)
	scene.save_table()
	await process_frame
	check(scene.warning_dialog.visible and scene.warning_details.text.contains("委托"),"confirmation dialog displays progression details")
	scene.warning_dialog.canceled.emit()
	scene.warning_dialog.hide()
	check(scene.manager.dirty() and FileAccess.get_sha256(Fixture)==fixture_hash,"cancel preserves draft and file")
	scene.save_table()
	await process_frame
	scene.warning_dialog.confirmed.emit()
	scene.warning_dialog.hide()
	check(not scene.manager.dirty() and FileAccess.get_sha256(Fixture)!=fixture_hash,"UI confirmation saves draft")
	check(warning_reopen.open(Fixture) and warning_reopen.get_row("water")[1]=="------W","UI confirmed file persists")
	DirAccess.remove_absolute(Fixture)
	await process_frame
	var margin:Control=scene.get_child(1)
	check(margin.get_combined_minimum_size().x<=1360 and margin.get_combined_minimum_size().y<=820,"layout minimum "+str(margin.get_combined_minimum_size()))
	check(FileAccess.get_sha256(P.TABLE_PATH)==hash,"repository resource unchanged")
	scene.queue_free()
	await process_frame
	print("Recipe manager: ",failures," failures")
	quit(failures)
