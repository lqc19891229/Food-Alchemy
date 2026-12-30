extends SceneTree
var failures=0
func check(ok:bool,desc:String):
	if not ok:failures+=1;printerr("FAIL: "+desc)
func _initialize():call_deferred("run")
func run():
	root.size=Vector2i(1360,820)
	var old=load("res://scenes/archive_lab.tscn").instantiate();root.add_child(old);await process_frame
	old.reset_progress();old.completed.mapo=true;old.best.mapo=100
	old.inv.b03_veg=3;old.remember("b03_veg");old.small.glycine=2
	old.choose_archive(1);old.run_analysis("recipe");old.run_analysis("molecules");old.save_state()
	var path=old.save_path();var original=FileAccess.get_file_as_string(path)
	root.remove_child(old);old.queue_free();await process_frame
	var g=load("res://scenes/basis_lab.tscn").instantiate();root.add_child(g);await process_frame
	check(g.save_path()!=path and g.completed.has("mapo") and g.best.mapo==100 and g.archive_index==1,"completion and current archive migrated")
	check(g.inv.get("b03_veg",0)==3 and g.data.known.has("b03_veg"),"compatible stock and recipe migration")
	check(g.evidence.mapo.size()==4 and g.analyzed("recipe") and not g.analyzed("molecules"),"analysis records migrated without molecular requirement")
	check(g.inv.get("b03",0)>=6 and not g.inv.has("glycine"),"base supplies rather than molecular stock")
	check(g.analyze_remaining() and g.stage()=="restore","migration reaches basis workflow directly")
	g.reset_progress()
	check(FileAccess.get_file_as_string(path)==original,"old save byte-for-byte unchanged")
	root.remove_child(g);g.queue_free();await process_frame
	g=load("res://scenes/basis_lab.tscn").instantiate();root.add_child(g);await process_frame
	check(g.completed.is_empty() and g.evidence.is_empty() and g.stage()=="analysis","reset does not reimport older save")
	print("BASIS MIGRATION TESTS: ",failures," failures");quit(failures)
