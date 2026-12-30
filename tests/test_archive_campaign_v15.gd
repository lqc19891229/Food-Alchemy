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
		check(editor.water_step()=="feed" and not editor.tools["feed:O"].disabled and editor.tools["slide"].disabled,"guided feed step")
		editor.select_tool("feed");editor.atom="O";editor.on_cell(Vector2i(0,3))
		check(editor.water_step()=="slide" and not editor.tools["slide"].disabled,"guided slide step")
		editor.select_tool("slide");editor.on_cell(Vector2i(0,3));editor.on_cell(Vector2i(4,3))
		check(editor.water_step()=="seal","guided seal step")
		editor.actions.seal.pressed.emit();editor.actions.export.pressed.emit()
		check(editor.water_step()=="verify","guided verify step")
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
	check(int(s.output.get("m:"+id,0))>=game.quota(id),"factory produces quota "+id)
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
	var game=load("res://scenes/archive_lab.tscn").instantiate()
	root.add_child(game);await process_frame
	game.reset_progress()
	check(game.stage()=="analysis" and game.target()=="","new game begins with no engineering target")
	check(not game.unlocked(1),"second archive locked")
	check(not game.build_missing() and not game.can_print() and not game.can_taste(),"cannot bypass analysis")
	game.guide_action()
	await verify_layout(game,"analysis initial")
	var analysis_before=game.elements.duplicate()
	check(game.run_analysis("recipe"),"parse recipe")
	check(not game.run_analysis("recipe") and not game.run_analysis("invalid"),"invalid/repeat analysis rejected")
	check(game.target()=="","recipe does not reveal molecular target")
	check(game.run_analysis("composition"),"parse composition")
	check(game.elements==analysis_before,"archive evidence doesn't cost elements")
	await verify_layout(game,"composition report")
	# Verify partial state persists across reload.
	game.save_state();root.remove_child(game);game.queue_free();await process_frame
	game=load("res://scenes/archive_lab.tscn").instantiate();root.add_child(game);await process_frame
	check(game.analyzed("recipe") and game.analyzed("composition") and not game.analyzed("molecules"),"partial evidence persisted")
	check(game.stage()=="analysis","partial evidence cannot advance")
	for i in range(solutions.size()):
		game.choose_archive(i)
		if i==0:
			for key in ["molecules","structure","flavor"]:
				check(game.run_analysis(key),"first archive "+key)
				await verify_layout(game,key+" analysis")
		else:
			check(game.analyze_remaining(),"batch analysis "+str(i))
		check(game.analysis_ready(),"analysis complete")
		var candidates=game.analyzer.candidates(game.current(),game.chemistry.profiles,game.data.items,game.bonds)
		check(candidates.has(game.target()),"focus genuinely comes from material model "+game.target())
		if i<4:await teach(game,game.target())
		else:check(game.stage()=="restore" and game.engineering_ready(),"reuse existing engineering "+str(i))
		if i==0:
			check(game.stage()=="print","water opens print tutorial")
			game.guide_action()
			check(game.matching_sample()=="b03_veg","auto-load tofu reference")
		if i==0:
			craft(game,"b03_veg")
			check(game.stage()=="process","printed tofu opens processing")
			game.guide_action()
			check(game.selected_food()=="b03_veg","guide selects tofu")
			check(game.direct_process_plan().ok and game.process_selected(),"direct cut")
			check(game.assigned[0]=="cut_tofu" and game.stage()=="season","cut replaces original slot")
			game.guide_action()
			check(game.assigned[0]=="cut_tofu","season keeps tray")
			await verify_layout(game,"direct season")
			var p=game.seasoning_plan("mala")
			check(p.ok and not p.cost.is_empty(),"mala auto-preparation")
			var before=game.elements.duplicate()
			check(game.apply_seasoning("mala"),"apply mala")
			for el in p.cost:check(game.elements[el]==before[el]-p.cost[el],"exact element cost "+el)
			# Independent recipe mode must not consume the reserved food.
			var kept=game.assigned.duplicate()
			game.toggle_batch();game.synthesize_season("spi");game.synthesize_season("num")
			game.select_item("spi");game.select_item("num")
			check(game.get_output()=="mala","independent compound recipe")
			game.do_synthesis();game.toggle_batch()
			check(game.assigned==kept and game.inv.get("mala",0)==1,"batch recipe leaves tray intact")
			game.synthesize_season("spi")
			before=game.elements.duplicate()
			check(game.seasoning_plan("spi").cost.is_empty(),"existing stock preferred")
			check(game.apply_seasoning("spi") and game.elements==before,"consume stored seasoning")
			check(game.apply_seasoning("uma"),"add umami")
			check(game.assigned[0]==tofu and game.stage()=="restore","three modifiers on same slot")
			before=game.elements.duplicate()
			check(not game.apply_seasoning("spi") and game.elements==before and game.assigned[0]==tofu,"capacity failure leaves stock and tray intact")
			craft(game,"b03_mea")
			game.navigate("assembly");game.select_role(1);game.select_item("b03_mea")
			check(game.assigned==solutions[0],"formation keeps completed ingredients")
			game.set_operation("分层")
			check(not game.can_taste() and game.report.score==87,"incorrect formation despite 87 percent blocked")
			game.set_operation("混合")
			check(game.report.complete and game.report.score==100 and game.can_taste(),"live full score without manual scan")
			await verify_layout(game,"formation guide")
		else:
			for id in solutions[i]:
				check(game.research.restore_id(id),"restore route "+id)
				craft(game,id)
				check(game.inv.get(id,0)==1,"crafted "+id)
			game.select_mode("assembly")
			for id in solutions[i]:game.select_item(id)
			game.set_operation(ops[i])
			check(game.report.complete and game.report.score==100,"campaign "+str(i)+" "+str(game.report))
		game.taste_sample()
		check(game.completed.has(game.current().id),"archive completed "+str(i))
		print("MATRIX CAMPAIGN: ",game.current().name," ",game.best.get(game.current().id))
	check(game.completed.size()==10,"all archives")
	game.save_state()
	root.remove_child(game);game.queue_free()
	await process_frame
	game=load("res://scenes/archive_lab.tscn").instantiate();root.add_child(game)
	await process_frame
	check(game.completed.size()==10 and game.stage()=="complete","V0.15 campaign reload")
	check(game.tutorial.get("season",false) and game.produced.get("glycerol",0)==2,"guide proof persisted")
	game.reset_progress()
	check(game.stage()=="analysis" and game.produced.is_empty() and game.tutorial.is_empty() and game.evidence.is_empty(),"reset clears proofs and evidence")
	var sandbox=load("res://scenes/workbench.tscn").instantiate();root.add_child(sandbox)
	await process_frame
	check(sandbox.save_path()!=game.save_path(),"sandbox save isolated")
	sandbox.load_profile("b03_veg")
	check(sandbox.build_missing() and sandbox.execute_print(),"sandbox shortcut retained")
	print("ARCHIVE CAMPAIGN TESTS: ",failures," failures")
	quit(failures)
