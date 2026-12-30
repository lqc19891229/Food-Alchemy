extends SceneTree
const Model=preload("res://scripts/v08/tissue_model.gd")
var failures=0
func check(ok:bool,desc:String):
	if not ok:failures+=1;printerr("FAIL: "+desc)
func _initialize():call_deferred("run")
func run():
	root.size=Vector2i(1360,820)
	var b=Model.new()
	var default=b.default_config()
	var c=default.duplicate();c.protein_length=6;c.starch_length=6;c.starch_branch=2;c.fiber_length=4
	b.config=c
	var p=b.module_plan([0,0,1,1,0,1,0,0],{"glucose":10,"glycine":3,"alanine":3})
	check(p.cost.is_empty() and p.consume.glucose==10 and p.consume.glycine==3 and p.consume.alanine==3 and p.output[0]==13,"polymer atom counts and net water")
	check(b.sanitize({"starch_length":2,"starch_branch":2}).starch_branch==0,"branch bounded")
	var topo=b.polymer_topology(2,c)
	check(topo.nodes.size()==6 and topo.links.size()==5 and topo.links[3][2]=="α(1→6)" and topo.links[4][2]=="α(1→6)","actual symbolic branch topology")
	check(b.polymer_topology(3,c).links.size()==5 and b.polymer_topology(5,c).links[0][2]=="β(1→4)","polymer linkage types")
	var v=[55,0,20,15,5,3,1,1]
	var loose=b.derive(v,default)
	c.network=2;c.alignment=2
	var tight=b.derive(v,c)
	check(tight.metrics.elasticity>loose.metrics.elasticity and tight.metrics.firmness>loose.metrics.firmness,"chain/network effects")
	var branched=c.duplicate();branched.starch_branch=0
	check(b.derive(v,c).metrics.viscosity>b.derive(v,branched).metrics.viscosity,"branch viscosity effect")
	var porous=c.duplicate();porous.aeration=2
	check(b.derive(v,porous).structure==6 and b.derive(v,porous).metrics.porosity>b.derive(v,c).metrics.porosity,"aeration")
	var layer=c.duplicate();layer.layering=2
	check(b.derive(v,layer).structure==7 and b.derive(v,layer).metrics.layering>0,"layering")
	var gelatin=b.derive([65,0,20,12,0,2,0,1],{"network":2})
	check(gelatin.structure==4,"gel derived")
	var game=load("res://scenes/tissue.tscn").instantiate();root.add_child(game);await process_frame
	game.reset_progress()
	var direct=game.save_blueprint(game.bonds.catalog.glucose.graph,"","fast")
	var convert=game.save_blueprint(game.bonds.catalog.fructose.graph,"glucose","eco")
	check(game.enqueue(direct,4) and game.enqueue(convert,2) and game.execute_queue(),"V0.7 blueprint queue compatibility")
	check(game.small.glucose==2 and game.small.fructose==2,"queue output inventory")
	for id in game.chemistry.profiles:
		var prof=game.chemistry.profiles[id]
		var derived=b.derive(prof.molecules,b.reference_config(prof.structure))
		check(derived.structure==prof.structure,"reference structure "+id+" expected "+str(prof.structure)+" got "+str(derived.structure))
		game.mixture=prof.molecules.duplicate();game.flavor_mix=game.BondModel.FLAVOR_PROFILES[prof.aroma].duplicate();game.assembly=b.reference_config(prof.structure)
		check(game.matching_sample()==id,"reference recognition "+id)
	game.load_profile("flour")
	game.refill(false)
	check(game.build_missing() and game.execute_print() and game.inv.has("flour"),"canonical print")
	# Independent polymer variants: the same game U cannot be used for other chain lengths.
	game.load_profile("flour");game.refill(false)
	check(game.build_modules([0,0,1,0,0,0,0,0]),"short starch build")
	var original_key=b.material_key(2,game.assembly)
	c=game.assembly.duplicate();c.starch_length=6;c.starch_branch=2
	game.set_assembly(c)
	check(game.selected_stock(2)==0 and game.polymer_stock[original_key]==1,"short and long stock isolated")
	var before=game.elements.duplicate()
	check(game.build_modules([0,0,1,0,0,0,0,0]),"branched starch build")
	check(before.C-game.elements.C==36 and before.H-game.elements.H==72 and before.O-game.elements.O==36,"long starch actual atom charge")
	check(game.selected_stock(2)==1 and game.polymer_stock[original_key]==1,"two starch inventories")
	game.refill(false)
	check(game.build_missing() and game.execute_print(),"dynamic starch variant print")
	var id=""
	for x in game.chemistry.custom:id=x
	check(id!="" and game.data.items[id].molecular_profile.assembly.starch_length==6,"assembly fingerprint")
	check(game.polymer_stock[original_key]==1,"unselected stock preserved")
	var var_item=game.data.items[id]
	var rec=game.plan_for([id],"研磨",50,50,50)
	check(rec.ok and rec.has("item") and rec.item.molecular_profile.has("tissue_metrics"),"generic processing recalculates")
	game.lab_slots=[id];game.execute_plan("研磨",50,50,50)
	check(game.inv.has(rec.primary),"processed sample created")
	# Reference-only texture remains compatible, metrics computed from settings.
	check(game.data.items.flour.molecular_profile.has("tissue_metrics"),"canonical metrics")
	game.open_structure_parameters();await process_frame
	check(is_instance_valid(game.popup),"parameters dialog")
	game.open_modules();await process_frame
	game.open_production();await process_frame
	game.open_bond_editor();await process_frame
	game.save_state();game.queue_free();await process_frame
	var again=load("res://scenes/tissue.tscn").instantiate();root.add_child(again);await process_frame
	check(again.polymer_stock[original_key]==1 and again.chemistry.custom.has(id),"saved stock and sample")
	check(again.blueprints.size()==2 and again.production_records.size()==2,"saved V0.7 production data")
	again.load_custom(id);again.refill(false)
	check(again.build_missing() and again.execute_print() and again.chemistry.custom.size()==2,"repeat restored sample")
	for i in range(3):await process_frame
	check(again.view.get_combined_minimum_size().x<=1360 and again.view.get_combined_minimum_size().y<=820,"print viewport")
	print("TISSUE TEST: ",failures," failures; ",again.chemistry.profiles.size()," reference profiles")
	quit(1 if failures else 0)
