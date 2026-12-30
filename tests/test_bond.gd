extends SceneTree
const Model=preload("res://scripts/v06/bond_model.gd")
var failures=0
func check(ok:bool,desc:String):
	if not ok:failures+=1;printerr("FAIL: "+desc)
func _initialize():call_deferred("run")
func run():
	root.size=Vector2i(1360,820)
	var b=Model.new()
	for id in b.catalog:
		var g=b.catalog[id].graph
		check(b.analyze(g).ok,"valid "+id)
		check(b.identify(g)==id,"unique "+id)
	check(b.formula(b.molecule_cost("glucose"))=="C6H12O6","glucose formula")
	check(b.formula(b.molecule_cost("fructose"))=="C6H12O6","fructose formula")
	check(b.identify({"atoms":["H","O","H"],"edges":[[0,1,1],[1,2,1]]})=="water","explicit hydrogen")
	check(not b.analyze({"atoms":["O","C"],"edges":[[0,1,3]]}).ok,"valence")
	check(not b.analyze({"atoms":["O","C"],"edges":[]}).ok,"disconnected")
	check(not b.analyze({"atoms":["O","C"],"edges":[[0,1,1],[0,1,1]]}).ok,"duplicate")
	var p=b.module_plan([0,0,1,0,0,1,0,0],{"glucose":4})
	check(p.cost.is_empty() and p.consume.glucose==4 and p.output[0]==2,"alpha/beta consumes monomers and recovers water")
	var game=load("res://scenes/bond.tscn").instantiate();root.add_child(game);await process_frame
	game.reset_progress()
	var before=game.elements.duplicate()
	check(game.construct_graph(b.catalog.glucose.graph,2),"manual glucose")
	check(game.small.glucose==2 and before.C-game.elements.C==12,"manual cost")
	before=game.elements.duplicate()
	check(game.build_modules([0,0,1,0,0,0,0,0]),"starch assembly")
	check(game.small.glucose==0 and game.elements==before and game.molecules[0]==1,"manual inventory and water")
	var unknown={"atoms":["C","C"],"edges":[[0,1,1]]}
	before=game.elements.duplicate()
	check(game.construct_graph(unknown,1) and game.unknown_graphs.size()==1 and game.elements==before,"unknown research only")
	check(game.construct_graph(unknown,1) and game.unknown_graphs.size()==1,"dedup research")
	var target=""
	for id in game.chemistry.profiles:
		if game.chemistry.profiles[id].molecules[1]>0 and game.chemistry.profiles[id].molecules[7]>0:target=id;break
	check(target!="","sugar profile")
	game.load_profile(target);game.refill(false)
	check(game.build_missing(),"canonical modules")
	check(game.execute_print() and game.inv.has(target),"canonical print")
	game.load_profile(target);game.sugar_source="fructose";game.refill(false)
	check(game.build_missing(),"fructose modules")
	check(game.execute_print(),"fructose variant print")
	var custom=""
	for id in game.chemistry.custom:custom=id
	check(custom!="" and game.data.items[custom].molecular_profile.sugar_source=="fructose","isomer difference persists")
	game.load_profile(target);game.flavor_mix=[0,0,1,0,0,0,0,0,1];game.refill(false)
	check(game.build_missing(),"flavor variant modules")
	check(game.execute_print(),"custom flavor print")
	check(game.chemistry.custom.size()==2,"flavor difference persists")
	var saved=game.chemistry.custom.duplicate(true)
	await process_frame
	check(game.view.get_combined_minimum_size().x<=1360 and game.view.get_combined_minimum_size().y<=820,"print viewport")
	game.open_bond_editor();await process_frame;await process_frame
	check(is_instance_valid(game.popup),"editor opens")
	game.open_modules();await process_frame;game.open_flavor_editor();await process_frame
	game.save_state();game.queue_free();await process_frame
	var reload=load("res://scenes/bond.tscn").instantiate();root.add_child(reload);await process_frame
	check(reload.chemistry.custom.size()==saved.size() and reload.unknown_graphs.size()==1,"reload")
	reload.open_book();reload.load_custom(custom);reload.refill(false)
	check(reload.build_missing() and reload.execute_print() and reload.chemistry.custom.size()==saved.size(),"repeat saved isomer sample")
	print("BOND TEST: ",failures," failures; ",b.catalog.size()," skeletons")
	quit(1 if failures else 0)
