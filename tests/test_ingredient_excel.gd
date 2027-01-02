extends SceneTree
const M=preload("res://scripts/tools/recipe_table_manager.gd")
const X=preload("res://scripts/tools/ingredient_excel.gd")
const Storage=preload("res://scripts/tools/ingredient_storage.gd")
var failures:int=0
func check(ok:bool,message:String):
	if not ok:
		failures+=1
		push_error(message)
func _initialize():call_deferred("run")
func write_fixture(source:String,dest:String,items:Array,recipes:Array)->bool:
	var reader=ZIPReader.new()
	if reader.open(source)!=OK:return false
	var writer=ZIPPacker.new()
	if writer.open(dest)!=OK:
		reader.close()
		return false
	var ok:bool=true
	for part in reader.get_files():
		var data:PackedByteArray=reader.read_file(part)
		if part=="xl/worksheets/sheet1.xml":data=X.sheet_xml(items,[26,24,22,20,20,55]).to_utf8_buffer()
		if part=="xl/worksheets/sheet2.xml":data=X.sheet_xml(recipes,[24,18,60]).to_utf8_buffer()
		if writer.start_file(part)!=OK or writer.write_file(data)!=OK or writer.close_file()!=OK:
			ok=false
			break
	ok=writer.close()==OK and ok
	reader.close()
	return ok

func verify_rename(p:Dictionary,m,before:Dictionary):
	check(p.ok,"read edited workbook "+str(p.get("error","")))
	if not p.ok:return
	check(m.apply_excel(p),"apply edited workbook")
	check(m.ingredients.has("water_new") and not m.ingredients.has("water") and m.id_redirects.get("water")=="water_new","rename migration")
	check(m.ingredients.has("test_food") and not m.ingredients.has("vinegar"),"new and removed ingredients")
	check(m.recipe_indices("water_new").size()==2,"import alternative")
	check(m.undo() and m.items_snapshot()==before,"import undo")
func run():
	var m=M.new()
	check(m.open(),"open official catalog")
	var before:Dictionary=m.items_snapshot()
	var fingerprints:Dictionary=Storage.fingerprints(m.source_path)
	var path:String=OS.get_user_data_dir().path_join("ingredient_export.xlsx")
	check(m.export_excel(path),"export workbook "+m.last_error)
	var p:Dictionary=m.preview_excel(path)
	check(p.ok,"read exported workbook: "+str(p.get("error","")))
	if p.ok:
		check(m.apply_excel(p) and m.items_snapshot()==before and not m.dirty(),"unchanged workbook round trip")
	var rows:Array=m.rows.duplicate(true)
	var items:Dictionary=m.ingredients.duplicate(true)
	# Exported changes can include alternate arrangements and XML-sensitive text.
	items.water.name="水 & <测试> "+'"引号"'
	items.water.image=null
	rows.append(["water","WW-----","备用 & <测试>"])
	var edited:String=OS.get_user_data_dir().path_join("ingredient_edit.xlsx")
	check(X.export_file(edited,items,rows).ok,"export edited workbook")
	p=m.preview_excel(edited)
	check(p.ok,"preview edited workbook: "+str(p.get("error","")))
	check(m.items_snapshot()==before,"preview did not change draft")
	if p.ok:
		check(m.apply_excel(p) and m.ingredients.water.name==items.water.name and m.ingredients.water.image==null and m.recipe_indices("water").size()==2,"apply workbook including escaped text and alternate")
		check(m.dirty() and m.undo() and m.items_snapshot()==before and m.redo(),"one-step undo/redo")
		check(m.undo(),"restore original after redo")
	# A structurally invalid workbook cannot change the draft.
	rows.append(["water","M------","duplicate"])
	var bad:String=OS.get_user_data_dir().path_join("ingredient_conflict.xlsx")
	check(X.export_file(bad,items,rows).ok,"export invalid draft for repair")
	p=m.preview_excel(bad)
	check(not p.ok and m.items_snapshot()==before,"reject duplicate pattern without changes")
	check(Storage.fingerprints(m.source_path)==fingerprints,"project files unchanged")
	# Create a workbook with a renamed ID, new food, deleted food and alternate.
	var item_rows:Array=[X.ITEM_HEADERS]
	for id in m.ingredients:
		if id=="vinegar":continue
		var item:Dictionary=m.ingredients[id]
		item_rows.append([id,"water_new" if id=="water" else id,item.name,item.category,item.display_category,item.image.resource_path])
	item_rows.append(["","test_food","测试食材","蔬菜","蔬菜",""])
	var recipe_rows:Array=[X.RECIPE_HEADERS]
	for row in m.rows:
		if row[0]=="vinegar":continue
		recipe_rows.append(["water_new" if row[0]=="water" else row[0],row[1],row[2]])
	recipe_rows.append_array([["water_new","WW-----","备用"],["test_food","A------","测试"]])
	var rename_file:String=OS.get_user_data_dir().path_join("ingredient_rename.xlsx")
	check(write_fixture(path,rename_file,item_rows,recipe_rows),"generate renamed fixture")
	p=m.preview_excel(rename_file)
	verify_rename(p,m,before)
	# Verify save through the normal resource transaction on an isolated resource.
	var fixture=preload("res://scripts/core/recipe_table_resource.gd").new()
	fixture.recipes=m.rows.duplicate(true)
	fixture.catalog_initialized=true
	fixture.ingredients=m.ingredients.duplicate(true)
	fixture.id_redirects=m.id_redirects.duplicate(true)
	var temporary:String="user://excel_fixture.tres"
	check(ResourceSaver.save(fixture,temporary)==OK,"create isolated save fixture")
	var saved=M.new()
	check(saved.open(temporary),"open isolated save fixture")
	p=saved.preview_excel(rename_file)
	check(p.ok and saved.apply_excel(p) and saved.save(true),"save loaded workbook via manager: "+saved.last_error)
	var reopened=M.new()
	check(reopened.open(temporary) and reopened.ingredients.has("water_new") and reopened.id_redirects.get("water")=="water_new" and reopened.recipe_indices("water_new").size()==2,"saved Excel edits reload")
	DirAccess.remove_absolute(temporary)
	# Reject stale preview and missing image.
	p=m.preview_excel(edited)
	if p.ok:
		m.update("water","W------","new draft")
		check(not m.apply_excel(p),"reject stale preview")
		m.undo()
	item_rows[-1][5]="res://assets/ingredients/missing_image.png"
	var missing:String=OS.get_user_data_dir().path_join("ingredient_missing.xlsx")
	check(write_fixture(path,missing,item_rows,recipe_rows),"generate bad image fixture")
	check(not m.preview_excel(missing).ok and m.items_snapshot()==before,"bad image leaves draft intact")
	# Optional fixture from an external spreadsheet implementation.
	var args:Array=OS.get_cmdline_user_args()
	if not args.is_empty():verify_rename(m.preview_excel(args[0]),m,before)
	var ui=load("res://scenes/recipe_manager.tscn").instantiate()
	root.size=Vector2i(1360,820)
	root.add_child(ui)
	await process_frame
	check(ui.find_child("ExportExcel",true,false)!=null and ui.find_child("ImportExcel",true,false)!=null,"both Excel actions are available")
	check(ui.get_child_count()>0,"manager instantiated")
	ui.preview_excel_file(edited)
	check(ui.pending_excel.get("ok",false) and ui.excel_confirm.visible,"import preview dialog")
	ui.apply_excel_preview()
	check(ui.manager.dirty() and ui.manager.ingredients.water.name==items.water.name,"UI import applied draft")
	check(Storage.fingerprints(m.source_path)==fingerprints,"UI did not save game resources")
	print("Excel export, import, validation, preview, undo and UI: ",failures," failures; export: ",path)
	quit(1 if failures else 0)
