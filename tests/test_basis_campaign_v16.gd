extends SceneTree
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
		if inputs.size()>game.max_slots() and "@" in id:
			game.lab_slots=inputs.slice(0,game.max_slots())
			var partial=game.get_output()
			check(partial!="","staged enhancement")
			game.do_synthesis()
			inputs=[partial]+inputs.slice(game.max_slots())
		game.lab_slots=inputs
		check(game.get_output()==id,"craft route "+id)
		game.do_synthesis()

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
	check(d.ingredient_ids.size()==70 and d.mixture_recipes.size()==70,"70 unique original ratios")
	for id in d.ingredient_ids:
		var inputs=d.items[id].inputs
		check(d.predict(inputs)==id,"original recipe "+id)
		var reverse=inputs.duplicate();reverse.reverse()
		check(d.predict(reverse)==id,"unordered recipe "+id)
	var game=load("res://scenes/basis_lab.tscn").instantiate()
	root.add_child(game);await process_frame
	game.reset_progress()
	check(game.stage()=="analysis" and not game.unlocked(1),"new campaign starts evidence")
	var snapshot=game.inv.duplicate()
	check(game.run_analysis("composition") and not game.run_analysis("composition"),"one analysis only")
	check(game.inv==snapshot and not game.analysis_ready(),"analysis consumes nothing")
	await verify_layout(game,"partial evidence")
	game.save_state();root.remove_child(game);game.queue_free();await process_frame
	game=load("res://scenes/basis_lab.tscn").instantiate();root.add_child(game);await process_frame
	check(game.analyzed("composition") and not game.analyzed("recipe"),"partial evidence reload")
	check(game.analyze_remaining(),"scan remaining without molecular research")
	check(game.max_slots()==4,"all four slots available")
	check(game.analyzer.resolve("fried_fish",game.data)==["whitefish","b06_veg"],"processed archive traces fish and oil")
	for a in game.research.archives:
		var refs=game.analyzer.references(a,game.data)
		check(refs.size()>=a.roles.size(),"each role has a reference "+a.id)
	for i in range(solutions.size()):
		game.choose_archive(i)
		if i>0:check(game.analyze_remaining(),"analyze chapter "+str(i))
		check(game.analysis_ready(),"no engineering prerequisites")
		if i==0:
			game.select_mode("lab");await verify_layout(game,"basis combination")
			check(game.synthesis_buttons.size()==15,"15 primary bases")
			var n=int(game.inv.b03)
			game.synthesis_buttons["b03"].pressed.emit()
			game.synthesis_buttons["b14"].pressed.emit()
			game.synthesis_buttons["b03"].pressed.emit()
			check(game.get_output()=="b03_veg","2 soft protein + hydrated fiber -> tofu")
			game.do_synthesis()
			check(game.inv.get("b03_veg",0)==1 and game.inv.b03==n-2 and game.data.known.has("b03_veg"),"actual basis inventory consumption")
			game.open_culinary("reaction");game.select_item("b03_veg")
			check(game.direct_process_plan().ok and game.process_selected() and game.assigned[0]=="cut_tofu","direct cut in same slot")
			game.open_culinary("season")
			var spi=int(game.inv.spi);var num=int(game.inv.num)
			check(game.apply_seasoning("mala"),"automatic spice blend from stored flavor inputs")
			check(game.inv.spi==spi-1 and game.inv.num==num-1,"exact blend inventory consumption")
			check(game.apply_seasoning("spi") and game.apply_seasoning("uma"),"continuous seasoning")
			check(game.assigned[0]==tofu,"same slot result")
			snapshot=game.inv.duplicate()
			check(not game.apply_seasoning("spi") and game.inv==snapshot,"invalid seasoning atomic")
			await verify_layout(game,"direct season")
			game.select_mode("lab");craft(game,"b03_mea")
			game.open_culinary("assembly");game.select_role(1);game.select_item("b03_mea")
			game.set_operation("包裹")
			check(not game.can_taste(),"wrong formation despite correct ingredients")
			game.set_operation("混合")
		else:
			game.select_mode("lab")
			for id in solutions[i]:
				check(game.research.restore_id(id),"restore item "+id);craft(game,id)
			game.open_culinary("assembly")
			for id in solutions[i]:game.select_item(id)
			game.set_operation(ops[i])
		check(game.report.score==100 and game.can_taste(),"live 100 percent for archive "+str(i))
		await verify_layout(game,"archive "+str(i)+" report")
		game.taste_sample()
		check(game.completed.has(game.current().id),"archive completed "+str(i))
		print("BASIS CAMPAIGN: ",game.current().name," ",game.best.get(game.current().id))
	check(game.completed.size()==10,"ten complete")
	game.select_mode("lab");game.set_prep(true)
	game.lab_slots=["pro","pro"]
	var b1=int(game.inv.b01);game.do_synthesis()
	check(game.inv.b01==b1+1,"optional primitive materials prepare base")
	game.set_prep(false);game.inv["b03"]=2;game.inv["b05"]=2
	game.lab_slots=["b03","b05","b05","b03"]
	game.do_synthesis();check(game.inv.get("whitefish",0)==2 and not game.inv.has("b03"),"scaled batch real consumption")
	game.save_state();root.remove_child(game);game.queue_free();await process_frame
	game=load("res://scenes/basis_lab.tscn").instantiate();root.add_child(game);await process_frame
	check(game.completed.size()==10 and game.data.known.has("whitefish") and game.evidence.size()==10,"save reload")
	print("BASIS CAMPAIGN TESTS: ",failures," failures")
	quit(failures)
