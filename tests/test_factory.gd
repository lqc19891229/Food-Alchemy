extends SceneTree
const M=preload("res://scripts/v11/factory_model.gd")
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
	for id in model.lesson_ids():
		if id=="factory":continue
		var l=model.lesson(id);var s=model.start(model.example(id),l.supply,l.context,l.goal);model.run(s)
		var m=model.metrics(s)
		print(id," : ",m," rating ",model.rating(id,m)," reason ",s.reason)
		check(s.success,"solvable "+id)
		check(conserved(model,s),"conservation "+id)
		var starter=model.start(model.starter(id),l.supply,l.context,l.goal);model.run(starter)
		check(not starter.success and conserved(model,starter),"starter unsolved "+id)
		var repeat=model.start(model.example(id),l.supply,l.context,l.goal);model.run(repeat)
		check(repeat==s,"deterministic "+id)
	# The exercise cannot be completed by dumping its only circulating carbon atom.
	var l=model.lesson("recovery");var a=model.example("recovery")
	a["3,4"]=model.device("output")
	var blocked=model.start(a,l.supply,l.context,l.goal);model.run(blocked)
	check(not blocked.success and conserved(model,blocked),"closed loop required for order")
	a=model.example("recovery");a["2,3"].mode="eco"
	var optimized=model.start(a,l.supply,l.context,l.goal);model.run(optimized)
	var m=model.metrics(optimized)
	check(optimized.success and m.reused==5 and m.returned==6 and m.input==19 and m.gross_draw==24,"recycled material used five times; fresh ledger")
	check(model.rating("recovery",m)==3,"three-star recovery solution")
	check(conserved(model,optimized),"optimized conserved")
	print("optimized recovery: ",m)

	# Interval, offset and run cap are enforced on the actual device, not just UI.
	var d=model.device("input",0,"e:C",2,"balanced",4);d.phase=3;d.max_runs=2
	var layout={"1,1":d,"2,1":model.device("output")}
	var s=model.start(layout,{"e:C":10},model.default_context(),{})
	for i in range(3):model.tick(s)
	check(s.boxes["1,1"].runs==0 and not s.finished,"phase waits without false deadlock")
	model.tick(s);check(s.boxes["1,1"].runs==1,"first scheduled execution")
	model.run(s)
	check(s.output.get("e:C",0)==4 and s.supply.get("e:C",0)==6 and s.boxes["1,1"].runs==2,"cap enforced")
	check(conserved(model,s),"schedule ledger")

	# Two feeders compete for one pool; both get material, never overdraw.
	layout={"1,1":model.device("input",0,"e:C",2),"2,1":model.device("output"),"1,3":model.device("input",0,"e:C",2),"2,3":model.device("output")}
	s=model.start(layout,{"e:C":7},model.default_context(),{});model.run(s)
	check(s.output.get("e:C",0)==7 and s.fresh_input==7 and s.gross_draw==7,"shared stock draw")
	check(s.boxes["1,1"].runs>0 and s.boxes["1,3"].runs>0 and conserved(model,s),"both lines serve")

	# Buffer divides a large packet into smaller ones without losing any quantity.
	var buf=model.device("buffer",0,"",3);buf.capacity=20
	layout={"1,1":model.device("input",0,"e:C",10),"2,1":buf,"3,1":model.device("output")}
	s=model.start(layout,{"e:C":30},model.default_context(),{});model.run(s)
	check(s.output.get("e:C",0)==30 and s.boxes["2,1"].runs>=10 and conserved(model,s),"bounded buffer")
	var router=model.device("router",0);router.policy="priority"
	layout={"1,1":model.device("input",0,"e:C",2),"2,1":router,"2,2":model.device("output")}
	s=model.start(layout,{"e:C":8},model.default_context(),{});model.run(s)
	check(s.output.get("e:C",0)==8 and conserved(model,s),"priority overflow routes to side")

	# Reserve must remain in the shared pool, not merely exist in a device.
	l=model.lesson("reserve");a=model.example("reserve");a["3,5"]=model.device("output")
	s=model.start(a,l.supply,l.context,l.goal);model.run(s)
	check(not s.success and s.output.get("u:0",0)==5 and conserved(model,s),"reserve is real goal")
	# Physical loops have bounded execution and preserve matter even at the time limit.
	layout={"0,1":model.device("input",0,"e:C",1),"1,1":model.device("belt",0),"2,1":model.device("belt",1),"2,2":model.device("belt",2),"1,2":model.device("belt",3)}
	s=model.start(layout,{"e:C":1},model.default_context(),{});model.run(s)
	check(s.ticks==model.LIMIT and conserved(model,s),"cyclic belt time limit")
	# Recycle site cannot turn printed food into an input that can be committed.
	layout={"1,1":model.device("input",0,"f:lesson_gel"),"2,1":model.device("recycle")}
	s=model.start(layout,{"f:lesson_gel":1},model.default_context(),{});model.run(s)
	check(s.returned==0 and model.recovery(s).get("f:lesson_gel",0)==1,"food rejected by recycler")

	var game=load("res://scenes/factory.tscn").instantiate();root.add_child(game);await process_frame
	game.reset_progress()
	check(game.machine.lesson_ids().size()==8 and game.blueprints.size()==1,"latest scene has factory and starter")
	game.refill(false)
	var before=game.machine_supply();var ctx=game.machine_context()
	# Use real verified starter program, then return some product to the shared warehouse.
	var live=game.machine.example("water")
	live["4,4"]=game.machine.device("router",0);live["4,5"]=game.machine.device("recycle")
	s=game.machine.start(live,before,ctx,{});game.machine.run(s,12)
	check(s.returned>0 and game.machine_supply()==before and conserved(game.machine,s),"factory preview with recycler")
	check(game.commit_machine(s) and not game.commit_machine(s),"real commit once")
	check(game.small.get("water",0)>0,"real output and returned water in stock")
	game.machine_layouts.recovery=game.machine.example("recovery")
	m.layout=optimized.layout;game.record_machine("recovery",m);game.machine_lesson="recovery";game.save_state()
	game.open_machine();await process_frame;await process_frame
	var editor=game.popup.get_child(0).get_child(0)
	check(editor.lesson_id=="recovery" and editor.layout.has("3,4"),"new lesson UI")
	editor.fast_run();check(editor.runtime.success,"new lesson UI executes")
	check(not editor.buttons.best_layout.disabled,"best layout recall enabled")
	editor.buttons.best_layout.pressed.emit()
	check(editor.layout["2,3"].mode=="eco" and editor.runtime.is_empty(),"recall attainable three-star solution")
	for t in ["buffer","router","gate","recycle"]:
		editor.tool=t;editor.on_cell(Vector2i(9,9),false);await process_frame
		check(editor.layout["9,9"].type==t and editor.inspector.get_child_count()>0,"new device UI "+t)
		check(editor.get_combined_minimum_size().x<=game.popup.size.x,"UI fits width "+t)
		editor.on_cell(Vector2i(9,9),true)
	game.machine_layouts.recovery=game.machine.example("recovery")
	game.machine_layouts.recovery["2,3"].phase=2;game.machine_layouts.recovery["2,3"].interval=3
	game.save_state();game.queue_free();await process_frame
	var game2=load("res://scenes/factory.tscn").instantiate();root.add_child(game2);await process_frame
	check(game2.machine_layouts.recovery["2,3"].phase==2 and game2.machine_records.recovery.rating==3 and game2.machine_records.recovery.layout["2,3"].mode=="eco" and game2.machine_lesson=="recovery","new layout and best single run persist")
	print("FACTORY TEST: ",failures," failures")
	quit(failures)
