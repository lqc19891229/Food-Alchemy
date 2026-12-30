extends SceneTree
var failures=0
func check(ok:bool,desc:String):
	if not ok:failures+=1;printerr("FAIL: "+desc)
func _initialize():call_deferred("run")
func run():
	root.size=Vector2i(1360,820)
	var game=load("res://scenes/element.tscn").instantiate()
	root.add_child(game);await process_frame
	game.reset_progress()
	var c=game.chemistry
	check(c.profiles.size()==71,"70 ingredients plus wrapper precursor")
	for id in c.profiles:
		var p=c.profiles[id]
		check(c.valid(p.molecules,p.structure,p.aroma),"valid "+id)
		check(c.identify(p.molecules,p.structure,p.aroma)==id,"unique "+id)
		var cost=c.element_cost(p.molecules,p.aroma)
		var sum=0
		for e in c.ELEMENTS.slice(0,6):sum+=cost[e]
		check(sum==1000,"conserved base resource "+id)
	for id in game.research.reactor.derived_ids:
		check(c.total(c.get_molecules(id))>0,"molecular metadata "+id)
	for rule in game.research.reactor.all_rules:
		var input=[0,0,0,0,0,0,0,0]
		for id in rule.inputs:input=c.sum_vectors(input,c.get_molecules(id))
		var output=c.get_molecules(rule.primary)
		for id in rule.sides:output=c.sum_vectors(output,c.get_molecules(id))
		output[0]+=c.recovered.get(rule.primary,0)
		check(input==output,"molecular material accounting "+rule.primary)
	var beef=c.profiles["b04_mea"]
	var altered=c.STRUCT_PARAMS[beef.structure].duplicate();altered[0]+=1
	check(c.identify(beef.molecules,beef.structure,beef.aroma,altered)=="","structure parameter changes identity")
	check(game.inv.is_empty(),"no legacy raw items supplied")
	game.load_profile("b04_mea")
	var before=game.elements.duplicate()
	var need=c.element_cost(game.mixture,0)
	check(not game.execute_print(),"cannot print without molecules")
	check(game.build_missing(),"construct molecules")
	for e in c.ELEMENTS:check(game.elements[e]==before[e]-need[e],"resource debit "+e)
	check(game.execute_print(),"print canonical")
	check(game.inv.get("b04_mea")==1 and c.total(game.molecules)==0,"consume molecular stock")
	var original=[50,5,20,10,5,8,1,1]
	game.mixture=original.duplicate();game.structure_index=2;game.aroma_index=6
	game.refill(false)
	check(game.build_missing() and game.execute_print(),"print unknown sample")
	var custom_id=""
	for id in c.custom:custom_id=id
	check(custom_id.begins_with("syn_") and game.inv.get(custom_id)==1,"unknown stored")
	game.select_mode("reaction");game.lab_slots=[custom_id]
	var snapshot=game.inv.duplicate()
	var plan=game.plan_for([custom_id],"脱水",50,50,50)
	check(plan.ok and game.inv==snapshot and not game.data.items.has(plan.primary),"pure preview")
	game.execute_plan("脱水",50,50,50)
	check(game.inv.get(plan.primary)==1 and not game.inv.has(custom_id),"generic processing")
	check(game.rename_sample(plan.primary,"晶化果肉测试"),"rename sample")
	check(c.total(c.get_molecules(plan.primary))+game.molecules[0]==100,"recover water")
	game.select_mode("lab");game.seasoning=true;game.render()
	game.synthesize_season("sal")
	check(game.inv.get("sal")==1,"auxiliary salt")
	game.lab_slots=["b04_mea","sal"]
	check(game.get_output()=="b04_mea@sal","seasoning route")
	game.do_synthesis()
	game.select_mode("reaction");game.lab_slots=["b04_mea@sal"];game.execute_plan("切分",50,50,50)
	check(game.inv.has("beef_strips@sal"),"existing processing preserved")
	game.select_mode("lab")
	for i in range(3):await process_frame
	check(game.view.get_combined_minimum_size().x<=1360 and game.view.get_combined_minimum_size().y<=820,"print viewport")
	game.save_state()
	var saved_elements=game.elements.duplicate();var saved_stock=game.molecules.duplicate()
	root.remove_child(game);game.queue_free();await process_frame
	var loaded=load("res://scenes/element.tscn").instantiate();root.add_child(loaded);await process_frame
	check(loaded.elements==saved_elements and loaded.molecules==saved_stock,"element and molecule save")
	check(loaded.inv.has(plan.primary) and loaded.data.items.has(plan.primary),"custom result save")
	check(loaded.data.items[plan.primary].name=="晶化果肉测试","renamed sample survives save")
	print("ELEMENT TESTS: ",failures," failures")
	quit(failures)
