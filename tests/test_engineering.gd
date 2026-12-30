extends SceneTree
const Model=preload("res://scripts/v07/engineering_model.gd")
var failures=0
func check(ok:bool,desc:String):
	if not ok:failures+=1;printerr("FAIL: "+desc)
func _initialize():call_deferred("run")
func click_atom(canvas,i:int):
	var event=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.pressed=true;event.position=canvas.positions[i]
	canvas._gui_input(event)

func run():
	root.size=Vector2i(1360,820)
	var b=Model.new()
	for id in b.catalog:
		var p=b.describe(b.catalog[id].graph)
		check(p.ok and p.properties.size()==6,"analyze "+id)
	var glucose=b.describe(b.catalog.glucose.graph)
	var fructose=b.describe(b.catalog.fructose.graph)
	check(glucose.groups.aldehyde==1 and glucose.groups.hydroxyl==5,"glucose groups")
	check(fructose.groups.ketone==1 and fructose.groups.aldehyde==0 and fructose.groups.hydroxyl==5,"fructose groups")
	var gly=b.describe(b.catalog.glycine.graph)
	check(gly.groups.carboxyl==1 and gly.groups.amino==1 and gly.groups.hydroxyl==0,"amino acid groups no duplicate acid OH")
	var citric=b.describe(b.catalog.citric.graph)
	check(citric.groups.carboxyl==3 and citric.groups.hydroxyl==1,"citric acid groups")
	var ester={"atoms":["C","C","O","O","C"],"edges":[[0,1,1],[1,2,2],[1,3,1],[3,4,1]]}
	check(b.describe(ester).groups.ester==1 and b.describe(ester).groups.ether==0,"ester distinction")
	var peptide={"atoms":["N","C","C","O","N","C","C","O","O"],"edges":[[0,1,1],[1,2,1],[2,3,2],[2,4,1],[4,5,1],[5,6,1],[6,7,2],[6,8,1]]}
	check(b.describe(peptide).groups.peptide==1 and b.describe(peptide).groups.amino==1,"peptide vs amino")
	var oleic=b.describe(b.catalog.oleic.graph)
	var stearic=b.describe(b.catalog.stearic.graph)
	check(oleic.chain==18 and oleic.groups.alkene==1 and oleic.properties.flow>stearic.properties.flow,"unsaturated variation")
	check(b.precursor_changes("glucose","fructose")==2,"isomer route")
	check(b.precursor_changes("glucose","oleic")==-1,"incompatible precursor")
	var fast=b.blueprint_plan("glucose","",10,"fast")
	var eco=b.blueprint_plan("glucose","",10,"eco")
	check(fast.energy>eco.energy and fast.cycles<eco.cycles and fast.cost==eco.cost,"efficiency tradeoff")
	var p=b.blueprint_plan("oleic","stearic",3,"eco")
	check(p.ok and p.recovered.H==6 and p.consume.stearic==3,"hydrogen conservation")
	var game=load("res://scenes/engineering.tscn").instantiate();root.add_child(game);await process_frame
	game.reset_progress()
	var direct=game.save_blueprint(b.catalog.glucose.graph,"","fast")
	var convert=game.save_blueprint(b.catalog.fructose.graph,"glucose","eco")
	check(direct!="" and convert!="","save blueprint")
	var before=game.elements.duplicate()
	check(not game.execute_jobs([{"key":convert,"count":10}]) and game.elements==before and game.small.is_empty(),"failed precursor atomic")
	check(game.enqueue(direct,10) and game.enqueue(convert,10),"enqueue")
	var trial=game.plan_jobs(game.production_queue)
	check(trial.ok and game.elements==before,"preview pure")
	check(game.execute_queue() and game.small.glucose==0 and game.small.fructose==10,"dependent queue")
	check(before.C-game.elements.C==60 and before.H-game.elements.H==120 and before.O-game.elements.O==60,"queue atom conservation")
	check(game.milestones.has("queue") and game.milestones.has("precursor") and game.milestones.has("batch") and game.milestones.has("polyol"),"milestones")
	check(game.production_records.size()==2 and game.production_queue.is_empty(),"production records")
	game.refill(false)
	check(game.construct_graph(b.catalog.oleic.graph,3),"manual oleic")
	game.set_fat_source("oleic")
	before=game.elements.duplicate()
	check(game.build_modules([0,0,0,0,1,0,0,0]),"fat assembly")
	check(game.small.oleic==0 and game.fat_stock.oleic==1 and game.molecules[4]==1,"separate fat stock")
	check(before.C-game.elements.C==3 and game.molecules[0]==3,"fat stock and water")
	var target="b03_mea"
	if not game.chemistry.profiles.has(target) or game.chemistry.profiles[target].molecules[4]==0:
		for id in game.chemistry.profiles:
			if game.chemistry.profiles[id].molecules[4]>=10:target=id;break
	game.load_profile(target);game.refill(false)
	check(game.build_missing() and game.execute_print() and game.inv.has(target),"canonical print")
	check(game.fat_stock.oleic==1,"canonical does not consume oleic")
	game.load_profile(target);game.set_fat_source("oleic");game.refill(false)
	check(game.build_missing() and game.execute_print(),"unsaturated print")
	var sample=""
	for id in game.chemistry.custom:sample=id
	check(sample!="" and game.data.items[sample].molecular_profile.fat_source=="oleic","variant identity")
	check(game.molecules[4]==int(game.fat_stock.oleic)+int(game.fat_stock.palmitic)+int(game.fat_stock.stearic),"fat stock invariant")
	game.open_bond_editor();await process_frame;await process_frame
	check(is_instance_valid(game.popup),"editor open")
	var editor=game.popup.get_child(0).get_child(0).get_child(0)
	var canvas=editor.canvas
	canvas.set_graph({"atoms":["C","O"],"edges":[]})
	canvas.set_tool("auto_bond");click_atom(canvas,0);click_atom(canvas,1)
	check(canvas.edges.size()==1 and canvas.edges[0][2]==1,"auto bond")
	click_atom(canvas,0);click_atom(canvas,1)
	check(canvas.edges[0][2]==2,"auto increase bond")
	click_atom(canvas,0);click_atom(canvas,1)
	check(canvas.edges[0][2]==2 and canvas.notice!="","auto valence rejects overbond")
	canvas.undo();check(canvas.edges[0][2]==1,"undo")
	canvas.redo();check(canvas.edges[0][2]==2,"redo")
	game.open_blueprint_dialog(b.catalog.glucose.graph);await process_frame
	game.open_production();await process_frame
	game.open_research();await process_frame
	game.open_modules();await process_frame
	game.save_state();game.queue_free();await process_frame
	var reload=load("res://scenes/engineering.tscn").instantiate();root.add_child(reload);await process_frame
	check(reload.blueprints.size()==2 and reload.production_records.size()==2 and reload.milestones.has("queue"),"reload blueprint records")
	check(reload.data.items.has(sample),"reload custom")
	reload.open_book();reload.load_custom(sample);reload.refill(false)
	check(reload.build_missing() and reload.execute_print() and reload.chemistry.custom.size()==1,"repeat variant")
	for i in range(4):await process_frame
	check(reload.view.get_combined_minimum_size().x<=1360 and reload.view.get_combined_minimum_size().y<=820,"viewport")
	print("ENGINEERING TEST: ",failures," failures; ",b.catalog.size()," skeletons")
	quit(1 if failures else 0)
