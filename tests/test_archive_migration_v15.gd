extends SceneTree
var failures=0
func check(ok:bool,desc:String):
	if not ok:failures+=1;printerr("FAIL: "+desc)
func _initialize():call_deferred("run")
func run():
	root.size=Vector2i(1360,820)
	var old=load("res://scenes/culinary.tscn").instantiate()
	root.add_child(old);await process_frame
	old.reset_progress()
	var old_path=old.save_path()
	var key=old.save_spatial("water",[["feed","O",0,3],["slide",0,3,4,3],["seal"],["export"]])
	old.produced.water=3;old.tutorial={"print":true,"process":true,"season":true}
	old.completed.mapo=true;old.best.mapo=100;old.inv.b03_veg=2
	old.choose_archive(1);old.save_state()
	var original=FileAccess.get_file_as_string(old_path)
	root.remove_child(old);old.queue_free();await process_frame
	var new_game=load("res://scenes/archive_lab.tscn").instantiate()
	root.add_child(new_game);await process_frame
	check(new_game.save_path()!=old_path,"independent save")
	check(new_game.archive_index==1 and new_game.completed.has("mapo") and new_game.best.mapo==100,"retained completion and archive")
	check(new_game.inv.get("b03_veg",0)==2 and new_game.blueprints.has(key) and new_game.produced.water==3,"retained stock, blueprint and quota")
	check(new_game.evidence.mapo.size()==5 and new_game.stage()=="analysis","completed archive analyzed, next archive gets analysis")
	check(new_game.analyze_remaining() and new_game.target()=="glycine","next archive activates correct requirement")
	new_game.reset_progress()
	check(FileAccess.get_file_as_string(old_path)==original,"V0.14 save byte-for-byte unchanged on upgrade and reset")
	root.remove_child(new_game);new_game.queue_free();await process_frame
	new_game=load("res://scenes/archive_lab.tscn").instantiate();root.add_child(new_game);await process_frame
	check(new_game.completed.is_empty() and new_game.evidence.is_empty() and new_game.stage()=="analysis","reset does not reimport old progress")
	print("ARCHIVE MIGRATION TESTS: ",failures," failures")
	quit(failures)
