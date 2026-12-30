extends SceneTree
const MatrixTest=preload("res://tests/test_reaction_matrix.gd")
const RD=preload("res://scripts/v04/reaction_restoration.gd")
var failures=0
func check(ok:bool,desc:String):
	if not ok:
		failures+=1
		printerr("FAIL: "+desc)

func _initialize():
	call_deferred("run")

func verify_layout(game:Control,desc:String):
	for i in range(4): await process_frame
	var min_size=game.view.get_combined_minimum_size()
	print(desc,": ",min_size)
	check(min_size.x<=1360 and min_size.y<=820,desc+" fits viewport")

func craft(game,id:String):
	if int(game.inv.get(id,0))>0: return
	if game.chemistry.profiles.has(id):
		game.refill(false)
		var p=game.chemistry.profiles[id]
		game.load_profile(id)
		if game.chemistry.total(game.deficits())>0:check(game.build_missing(),"build molecules "+id)
		check(game.execute_print(),"print "+id)
		return
	if id in game.Data.FLAVOR:
		game.refill(false);game.synthesize_season(id)
		return
	var inputs=game.data.items[id].inputs.duplicate()
	check(not inputs.is_empty(),"available ingredient "+id)
	if inputs.is_empty(): return
	# Ensure repeated inputs are built as many times as required.
	var reserved={}
	for x in inputs:
		var n=int(reserved.get(x,0))
		if n>0: game.add_item(x,-n)
		craft(game,x)
		if n>0: game.add_item(x,n)
		reserved[x]=n+1
	if game.research.reactor.output_rules.has(id):
		var r=game.research.reactor.output_rules[id]
		var params=game.research.reactor.parameters_for(id)
		game.lab_slots=inputs
		var plan=game.research.reactor.plan(inputs,r.op,params[0],params[1],params[2])
		check(plan.ok and plan.outputs.has(id),"reaction route "+id)
		game.execute_plan(r.op,params[0],params[1],params[2])
		return
	else:
		game.mode="lab";game.seasoning=true
		if inputs.size()>game.max_slots() and "@" in id:
			game.lab_slots=inputs.slice(0,game.max_slots())
			var partial=game.get_output()
			check(partial!="","staged enhancement")
			game.do_synthesis()
			inputs=[partial]+inputs.slice(game.max_slots())
		game.lab_slots=inputs
		check(game.get_output()==id,"craft route "+id)
		game.do_synthesis()

func teach(game,id:String):
	var graph=game.bonds.catalog[id].graph
	var legacy=[]
	for el in graph.atoms:legacy.append(["add",el])
	for e in graph.edges:legacy.append(["bond",e[0],e[1],e[2]])
	check(game.stage()=="research","research first "+id)
	check(game.save_program("",legacy,"balanced")=="","legacy drawing cannot bypass spatial research")
	check(not game.build_missing(),"shortcut prohibited before research")
	var ops=MatrixTest.solution(id)
	var key=""
	if id=="water":
		game.open_bond_editor();await process_frame
		var editor=game.popup.get_child(0).get_child(0)
		check(editor.get_combined_minimum_size().x<=1200 and editor.get_combined_minimum_size().y<=730,"matrix editor fits")
		editor.select_tool("feed");editor.atom="O";editor.on_cell(Vector2i(0,3))
		editor.select_tool("slide");editor.on_cell(Vector2i(0,3));editor.on_cell(Vector2i(4,3))
		editor.actions.seal.pressed.emit();editor.actions.export.pressed.emit()
		check(editor.actions.save.disabled,"requires run before save")
		editor.restart();editor.step();editor.step()
		check(editor.shown.atoms.has(Vector2i(1,3)) and editor.shown.cycles==2,"single-cycle slide animation")
		editor.validate()
		check(editor.tested and not editor.actions.save.disabled,"UI validation unlocks save")
		editor.actions.save.pressed.emit()
		await process_frame
		check(game.stage()=="factory","UI save advances")
		for k in game.blueprints:
			if game.blueprints[k].target==id:key=k
		game.popup.hide()
	else:key=game.save_spatial(id,ops)
	check(key!="","save verified "+id)
	check(game.stage()=="factory","factory after research")
	check(not game.build_missing(),"shortcut prohibited before actual factory commit")
	var layout=game.guide_layout()
	layout["4,4"]=game.machine.device("bond",0,key)
	var recipe=game.machine.recipe(layout["4,4"],game.machine_context())
	check(recipe.get("duration",0)==game.plan_blueprint(key,1).cycles,"actual spatial cycles used by factory")
	var s=game.machine.start(layout,game.machine_supply(),game.machine_context(),{})
	game.machine.run(s)
	print("MATRIX OUTPUT ",id," ",s.output)
	check(int(s.output.get("m:"+id,0))>=game.QUOTAS[id],"factory produces quota "+id)
	check(game.stage()=="factory","simulation alone cannot progress")
	check(game.commit_machine(s),"commit real production")
	check(not game.commit_machine(s),"no duplicate commit")
	check(game.engineering_ready(),"production goal reached "+id)

func run():
	root.size=Vector2i(1360,820)
	var r=RD.new()
	var d=r.data
	var tofu=d.predict(["cut_tofu","mala","spi","uma"])
	var meat=d.predict(["b03_mea","sal","uma"])
	var lean=d.predict(["tender_pork","sal"])
	var fat=d.predict(["b08_mea","swe","swe"])
	var rice=d.predict(["cooked_rice","sou"])
	var burger=d.predict(["patty","sal","uma","aro"])
	var hummus=d.predict(["chickpea_paste","sou","sal"])
	var beef=d.predict(["beef_strips","spi","sou"])
	var salted_fish=d.predict(["fried_fish","sal"])
	var solutions=[[tofu,"b03_mea"],["wrapper",meat,"cut_cabbage"],[lean,fat],[rice,"sliced_salmon"],["bun",burger,"lettuce"],[hummus,"tahini","olive_oil"],["taco_shell",beef,"lettuce"],[salted_fish,"fries"],["yogurt","apple_slice"],["icecream","mango_puree"]]
	var ops=["混合","包裹","分层","分层","分层","混合","包裹","混合","分层","分层"]
	var game=load("res://scenes/reaction_matrix.tscn").instantiate()
	root.add_child(game);await process_frame
	game.reset_progress()
	check(game.stage()=="research","new game starts research")
	check(not game.unlocked(1),"second archive locked")
	game.guide_action()
	await process_frame
	var mol=game.popup.get_child(0).get_child(0)
	check(mol.product_id=="water","tutorial shows water target")
	game.popup.hide()
	await verify_layout(game,"initial guide")

	for i in range(solutions.size()):
		game.choose_archive(i)
		if i<3:await teach(game,game.target())
		if i==0:
			check(game.stage()=="print","water opens print tutorial")
			game.guide_action()
			check(game.matching_sample()=="b03_veg","auto-load tofu reference")
		for id in solutions[i]:
			check(game.research.restore_id(id),"restore route "+id)
			craft(game,id)
			check(game.inv.get(id,0)==1,"crafted "+id)
		if i==0:check(game.stage()=="restore","print/process/season proofs completed")
		if i==0:
			game.navigate("season");await verify_layout(game,"season guide")
			game.navigate("reaction");await verify_layout(game,"reaction guide")
		game.select_mode("assembly")
		for id in solutions[i]:game.select_item(id)
		game.set_operation(ops[i]);game.report_sample()
		check(game.report.complete and game.report.score==100,"campaign "+str(i)+" "+str(game.report))
		game.taste_sample()
		check(game.completed.has(game.current().id),"archive completed "+str(i))
		print("MATRIX CAMPAIGN: ",game.current().name," ",game.best.get(game.current().id))
	check(game.completed.size()==10,"all archives")
	game.save_state()
	root.remove_child(game);game.queue_free()
	await process_frame
	game=load("res://scenes/reaction_matrix.tscn").instantiate();root.add_child(game)
	await process_frame
	check(game.completed.size()==10 and game.stage()=="complete","campaign restored")
	check(game.tutorial.get("season",false) and game.produced.get("glycerol",0)==2,"guide proof persisted")
	game.reset_progress()
	check(game.stage()=="research" and game.produced.is_empty() and game.tutorial.is_empty(),"reset clears proofs")
	var sandbox=load("res://scenes/workbench.tscn").instantiate();root.add_child(sandbox)
	await process_frame
	check(sandbox.save_path()!=game.save_path(),"sandbox save isolated")
	sandbox.load_profile("b03_veg")
	check(sandbox.build_missing() and sandbox.execute_print(),"sandbox shortcut retained")
	print("MATRIX CAMPAIGN TESTS: ",failures," failures")
	quit(failures)
