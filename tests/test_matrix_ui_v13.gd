extends SceneTree
var failures=0
func check(ok:bool,desc:String):
	if not ok:failures+=1;printerr("FAIL: "+desc)
func _initialize():call_deferred("run")
func settle():
	for i in range(4):await process_frame
func run():
	root.size=Vector2i(1360,820)
	var game=load("res://scenes/reaction_matrix.tscn").instantiate();root.add_child(game);await settle()
	game.reset_progress()
	var ops=[["feed","O",0,1],["slide",0,1,4,1],["seal"],["export"]]
	var key=game.save_spatial("water",ops)
	check(key!="","water program saved")
	game.save_state();root.remove_child(game);game.queue_free();await settle()
	game=load("res://scenes/reaction_matrix.tscn").instantiate();root.add_child(game);await settle()
	check(game.blueprints.has(key) and game.plan_blueprint(key,1).ok,"spatial blueprint persists and revalidates")
	game.open_bond_editor();await settle()
	var editor=game.popup.get_child(0).get_child(0)
	check(editor.saved_keys.has(key),"saved solution available")
	check(editor.get_combined_minimum_size().x<=1200 and editor.get_combined_minimum_size().y<=700,"workbench min size")
	print("workbench min ",editor.get_combined_minimum_size()," canvas ",editor.board.size)
	editor.load_saved(1);await process_frame
	var d=editor.get_child(editor.get_child_count()-1)
	check(d is ConfirmationDialog,"load confirmation")
	d.confirmed.emit();await process_frame
	check(editor.ops.size()==ops.size() and game.interpreter.key_for("",[["matrix","water"]]+editor.ops,"balanced")==key and not editor.tested,"loaded copy needs validation")
	editor.seek_instruction(1)
	check(editor.shown.cycles==5 and editor.shown.atoms.has(Vector2i(4,1)),"timeline inspect")
	editor.truncate();await process_frame
	d=editor.get_child(editor.get_child_count()-1)
	check(d is ConfirmationDialog,"truncate confirmation")
	d.confirmed.emit();await process_frame
	check(editor.ops.size()==2 and not editor.draft.sealed,"truncation reconstructs prefix")
	editor.append(["seal"]);editor.append(["export"]);editor.validate()
	check(editor.tested and game.save_spatial("water",editor.ops)==key,"revalidated stable ID")
	editor.switch_target("glucose")
	check(editor.ops.is_empty() and editor.product_id=="glucose","separate target draft")
	editor.switch_target("water")
	check(editor.ops.size()==4,"session draft restored")
	game.popup.hide()
	check(game.blueprints.size()==1,"one unique blueprint")
	print("MATRIX WORKBENCH TESTS: ",failures," failures");quit(failures)
