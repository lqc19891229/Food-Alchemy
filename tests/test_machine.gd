extends SceneTree
const M=preload("res://scripts/v09/machine_model.gd")
var failures=0
func check(ok:bool,desc:String):
	if not ok:failures+=1;printerr("FAIL: "+desc)
func _initialize():call_deferred("run")

func atom_counts(model,packet:Dictionary,ctx:Dictionary)->Dictionary:
	var counts={}
	for k in packet:
		var n=int(packet[k]);var a=k.split(":");var c={}
		match a[0]:
			"e":c[a[1]]=1
			"m":c=model.chemistry.molecule_cost(a[1])
			"u":
				var i=int(a[1]);var config=ctx.assembly.duplicate()
				var fat=ctx.fat;var sugar=ctx.sugar
				if i==1:sugar=a[2]
				elif i==4:fat=a[2]
				elif i==2:config.starch_length=int(a[2]);config.starch_branch=int(a[3])
				elif i==3:config.protein_length=int(a[2])
				elif i==5:config.fiber_length=int(a[2])
				model.chemistry.config=config;model.chemistry.fat_source=fat
				var req=model.chemistry.module_inputs(i,sugar)
				for id in req:model.add_counts(c,model.chemistry.molecule_cost(id),int(req[id]))
				model.add_counts(c,{"H":2,"O":1},-model.chemistry.module_water(i))
			"f":
				var r=model.recipe(model.device("tissue"),ctx)
				c=atom_counts(model,r.req,ctx)
		model.add_counts(counts,c,n)
	return counts

func conserved(model,s:Dictionary)->bool:
	var final=s.supply.duplicate();model.add_counts(final,s.output);model.add_counts(final,model.recovery(s))
	return atom_counts(model,s.initial,s.context)==atom_counts(model,final,s.context)

func run():
	root.size=Vector2i(1360,820)
	var model=M.new()
	for id in M.LESSONS:
		if id=="factory":continue
		var l=model.lesson(id);var s=model.start(model.example(id),l.supply,l.context,l.goal)
		var initial=s.supply.duplicate()
		check(s.output.is_empty(),"initial output empty "+id)
		model.tick(s);check(s.output.is_empty(),"no instant transit "+id)
		model.run(s)
		check(s.success,"example "+id+" "+s.reason+" "+str(s.output))
		check(conserved(model,s),"atom ledger "+id)
		print(id," · ",model.metrics(s))
		var blank=model.start(model.starter(id),l.supply,l.context,l.goal)
		model.run(blank);check(not blank.success and conserved(model,blank),"unsolved starter "+id)
		check(blank.initial==initial,"preview supply snapshot")
	var l=model.lesson("water")
	var fast=model.example("water");fast["3,4"].mode="fast"
	var eco=model.example("water");eco["3,4"].mode="eco"
	var a=model.start(fast,l.supply,l.context,l.goal);model.run(a)
	var b=model.start(eco,l.supply,l.context,l.goal);model.run(b)
	check(a.success and b.success and a.ticks<b.ticks,"speed modes")
	check(model.operating_energy(fast["3,4"])>model.operating_energy(eco["3,4"]),"energy modes")
	var slow=model.example("water");slow["2,4"].interval=4;slow["3,3"].interval=4
	var timed=model.start(slow,l.supply,l.context,l.goal);model.run(timed)
	check(timed.success and conserved(model,timed),"periodic supply")
	var bad=model.example("water");bad["3,4"].dir=2
	var blocked=model.start(bad,l.supply,l.context,l.goal);model.run(blocked)
	check(not blocked.success and blocked.finished and conserved(model,blocked),"wrong output direction blocks")
	# A split from a known molecule returns elemental counts; reroute them back to the bond device.
	var x={"1,1":model.device("input",0,"m:water",1),"2,1":model.device("break",0),"3,1":model.device("bond",0,"water"),"4,1":model.device("output")}
	var reroute=model.start(x,{"m:water":2},l.context,{"m:water":2});model.run(reroute)
	check(reroute.success and conserved(model,reroute),"break and rebuild")
	var game=load("res://scenes/machine.tscn").instantiate();root.add_child(game);await process_frame
	game.reset_progress()
	var before=game.machine_supply()
	var real=model.start(model.example("water"),before,game.machine_context(),{})
	model.run(real,12)
	check(not real.output.is_empty() and game.machine_supply()==before,"free preview does not modify stock")
	check(conserved(model,real),"free preview atom ledger")
	check(game.commit_machine(real) and int(game.small.get("water",0))>0,"commit small molecule")
	check(not game.commit_machine(real),"double commit rejected")
	var stale=model.start(model.example("water"),game.machine_supply(),game.machine_context(),{})
	model.run(stale,12);game.elements.H+=1
	check(not game.commit_machine(stale),"stale stock rejected")
	check(not game.commit_machine(blocked),"lesson cannot commit")
	# Print a real reference food from the actual module inventory.
	game.load_profile("b09_mea");game.refill(false);check(game.build_missing(),"prepare real food modules")
	var ctx=game.machine_context()
	var required=model.recipe(model.device("tissue"),ctx).req
	for k in required:
		if k.begins_with("m:"):
			var target=k.substr(2)
			if target!="salt":check(game.construct_graph(game.bonds.catalog[target].graph,required[k]),"prepare flavor "+k)
	var tiles={};var keys=required.keys()
	# Vertical feeder spine: every input sends into a north-facing belt,
	# then the top belt turns east into the tissue constructor.
	for i in range(keys.size()):
		tiles["2,"+str(i+1)]=model.device("input",0,keys[i],20)
		tiles["3,"+str(i+1)]=model.device("belt",3)
	tiles["3,0"]=model.device("belt",0)
	tiles["4,0"]=model.device("tissue",0);tiles["5,0"]=model.device("output")
	var print_state=model.start(tiles,game.machine_supply(),ctx,{})
	model.run(print_state)
	check(int(print_state.output.get("f:"+ctx.food,0))>0,"actual food produced "+str(print_state.output))
	check(conserved(model,print_state),"food atom ledger")
	var quantity=int(print_state.output.get("f:"+ctx.food,0))
	check(game.commit_machine(print_state) and int(game.inv.get(ctx.food,0))==quantity,"food transaction")
	# Verify pending organization packets do not become inventory food on salvage.
	game.mixture=[60,0,0,40,0,0,0,0];game.flavor_mix=[0,0,0,0,0,0,0,0,0]
	game.set_assembly(game.tissue.reference_config(4));game.refill(false)
	check(game.build_modules([120,0,0,80,0,0,0,0]),"prepare two gel portions")
	var gelctx=game.machine_context()
	var gel=model.start(model.example("gel"),game.machine_supply(),gelctx,{})
	model.run(gel,8)
	check(int(gel.output.get("f:"+gelctx.food,0))==1 and int(model.recovery(gel).get("f:"+gelctx.food,0))==1,"pending gel packet")
	var available_water=game.molecules[0];var available_protein=game.selected_stock(3)
	check(game.commit_machine(gel),"partial production commit")
	check(game.inv.get(gelctx.food,0)==1 and game.molecules[0]==available_water-60 and game.selected_stock(3)==available_protein-40,"unfinished food salvaged")
	game.machine_layouts.water=model.example("water")
	game.record_machine("water",model.metrics(reroute))
	game.open_machine();await process_frame;await process_frame
	check(is_instance_valid(game.popup),"machine editor opens")
	var editor=game.popup.get_child(0).get_child(0)
	editor.load_lesson("water");editor.fast_run()
	check(editor.runtime.success,"editor run")
	editor.on_cell(Vector2i(9,9),false)
	check(editor.layout.has("9,9") and editor.runtime.is_empty(),"placement invalidates")
	editor.on_cell(Vector2i(9,9),true)
	check(not editor.layout.has("9,9"),"remove device")
	check(game.popup.size.x<=1360 and game.popup.size.y<=820,"popup viewport")
	check(editor.get_combined_minimum_size().x<=game.popup.size.x,"editor fits width")
	game.save_state();game.queue_free();await process_frame
	var reload=load("res://scenes/machine.tscn").instantiate();root.add_child(reload);await process_frame
	check(reload.machine_layouts.has("water") and reload.machine_records.has("water"),"layout and scores persist")
	check(int(reload.inv.get(ctx.food,0))==quantity,"food persists")
	print("MACHINE TEST: ",failures," failures")
	quit(1 if failures else 0)
