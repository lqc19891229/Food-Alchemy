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
	check(d.ingredient_ids.size()==70 and d.mixture_recipes.size()==70,"70 unique food ratios")
	var reactor=r.reactor
	print("REACTION DATA: ",reactor.all_rules.size()," rules; ",reactor.derived_ids.size()," unique outputs")
	check(reactor.derived_ids.size()>=100,"100+ named derivative products")
	for rule in reactor.all_rules:
		var plan=reactor.plan(rule.inputs,rule.op)
		check(plan.ok and plan.outputs.has(rule.primary),"reachable reaction "+rule.primary)
		for side in rule.sides:check(plan.outputs.has(side),"byproduct "+side)
		for variant in rule.variants:
			var params=reactor.parameters_for(variant)
			check(reactor.plan(rule.inputs,rule.op,params[0],params[1],params[2]).primary==variant,"variant "+variant)
		var reverse=rule.inputs.duplicate();reverse.reverse()
		check(reactor.plan(reverse,rule.op).primary==rule.primary,"unordered reaction "+rule.primary)
	check(reactor.plan(["b04_mea"],"烘焙",10,10,50).ok==false,"insufficient energy")
	check(reactor.plan(["b04_mea"],"烘焙",100,100,50).primary=="char_sample","thermal overload")
	check(reactor.plan(["apple_slice"],"脱水",50,50,90).ok==false,"humidity condition")
	check(reactor.plan(["egg_yolk","b06_veg","sou"],"乳化").primary=="mayonnaise","three-material reaction")
	check(reactor.plan(["apple"],"分离").outputs=={"apple_juice":1,"apple_pomace":1},"two-output separation")
	for k in d.items["apple"].composition:
		check(d.items["apple_juice"].composition.get(k,0)+d.items["apple_pomace"].composition.get(k,0)==d.items["apple"].composition[k],"split composition "+k)
	check(reactor.plan(["apple_pomace"],"脱水").primary=="apple_fiber","byproduct reprocessing")
	check(reactor.plan(["bread_slice"],"烘焙").primary=="toast","recursive process")
	check(reactor.plan(["b04_mea"],"冷冻").ok==false,"undefined reaction rejected")
	for id in d.ingredient_ids:
		var inputs=d.items[id].inputs
		check(d.predict(inputs)==id,"all formulas reachable "+id)
		var reverse=inputs.duplicate(); reverse.reverse()
		check(d.predict(reverse)==id,"unordered formula "+id)
		check(inputs.size()>=2 and inputs.size()<=4,"bounded slots "+id)
		for x in inputs: check(d.items[x].kind=="base","only bases "+id)
	check(not d.items.has("mea") and not d.items.has("veg"),"no consumable identity codes")
	check(d.predict(["b03","b05"])=="whitefish","two-base recipe")
	check(d.predict(["b05","b03","b05","b03"])=="whitefish" and d.output_count(["b05","b03","b05","b03"],"whitefish")==2,"proportional batch yields two")
	check(d.predict(["b03","b03","b05","b05"])=="whitefish","proportional order independence")
	check(d.predict(["b01","b15"])=="","undefined ratio")
	check(d.mixture_candidates(["b03"],3)>0 and d.mixture_candidates(["b01","b15"],3)==0,"partial recipe scanner")

	for i in range(solutions.size()):
		var result=r.evaluate(i,solutions[i],ops[i])
		check(result.complete and result.score==100,"canonical archive "+str(i)+" "+str(result))
		check(not r.evaluate(i,solutions[i],"包裹" if ops[i]!="包裹" else "混合").complete,"wrong operation rejected")
		check(not r.evaluate(i,[],ops[i]).complete,"missing food rejected")
	check(r.process(d.predict(["b03_veg","spi"]),"切分")=="cut_tofu@spi","processing preserves modifiers")
	check(r.process("b03_veg","压延")=="","invalid process")
	check(not r.evaluate(2,["tender_pork","b08_mea"],"分层").complete,"essential flavor cannot be skipped")
	check(not r.evaluate(0,[d.predict(["b03_veg","mala","spi","uma"]),"b03_mea"],"混合").complete,"unprocessed tofu rejected")
	var game=load("res://scenes/reaction.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.reset_progress()
	check(game.archive_index==0 and not game.unlocked(1),"new campaign locked")
	await verify_layout(game,"Initial lab")
	game.select_mode("reaction")
	await verify_layout(game,"Reaction tab fixed")
	game.set_reaction_op(game.RR.OPERATIONS.find("烘焙"))
	await verify_layout(game,"Reaction tab adjustable")
	game.select_mode("lab")
	check(game.max_slots()==3,"initial three slots")
	game.lab_slots=["b03","b05","b03","b05"];check(game.get_output()=="","four slots locked");game.lab_slots.clear()
	for i in range(solutions.size()):
		game.choose_archive(i)
		game.reveal_hint()
		for id in solutions[i]:
			check(game.research.restore_id(id),"rebuild recipe "+id)
			craft(game,id)
			check(game.inv.get(id,0)==1,"crafted "+id)
		game.select_mode("assembly")
		game.report_sample()
		check(not game.report.complete,"empty scan does not pass")
		for id in solutions[i]: game.select_item(id)
		game.set_operation(ops[i])
		var snapshot=game.inv.duplicate()
		game.report_sample()
		check(game.report.score==100 and game.report.complete,"full UI archive "+str(i))
		check(game.inv==snapshot,"scan consumes nothing")
		await verify_layout(game,"Archive "+str(i)+" report")
		game.taste_sample()
		check(game.completed.has(game.current().id) and game.reaction!="","first tasting")
		check(game.max_slots()==4,"first archive unlocks fourth slot")
		for id in solutions[i]:check(not game.inv.has(id),"taste consumes "+id)
		await verify_layout(game,"Archive "+str(i)+" reaction")
		if i<solutions.size()-1:check(game.unlocked(i+1),"next archive unlocked")
	game.select_mode("reaction")
	craft(game,"apple")
	game.lab_slots=["apple"]
	var snapshot=game.inv.duplicate()
	game.research.reactor.plan(game.lab_slots,"分离")
	check(game.inv==snapshot and not game.data.known.has("apple_juice"),"preview does not consume/discover")
	game.execute_plan("冷冻",50,50,50)
	check(game.inv==snapshot,"invalid recipe consumes nothing")
	game.execute_plan("分离",50,50,50)
	check(game.inv.get("apple_juice",0)==1 and game.inv.get("apple_pomace",0)==1 and not game.inv.has("apple"),"atomic split")
	craft(game,"apple_fiber")
	check(game.inv.get("apple_fiber",0)==1 and not game.inv.has("apple_pomace"),"side product reusable")
	craft(game,"toast")
	check(game.inv.get("toast",0)==1 and game.data.known.has("fermented_dough"),"full multistage chain")
	craft(game,"mayonnaise")
	check(game.inv.get("mayonnaise",0)==1,"full multicomponent reaction")
	craft(game,"b04_mea")
	game.lab_slots=["b04_mea"]
	snapshot=game.inv.duplicate()
	game.execute_plan("烘焙",10,10,50)
	check(game.inv==snapshot,"invalid dose consumes nothing")
	game.execute_plan("烘焙",100,100,50)
	check(game.inv.get("char_sample",0)==1 and not game.inv.has("b04_mea"),"overheat consumes to charred sample")
	game.select_mode("lab")
	game.inv["b03"]=2;game.inv["b05"]=2
	game.lab_slots=["b03","b05","b03","b05"];game.do_synthesis()
	check(game.inv.get("whitefish",0)==2 and not game.inv.has("b03") and game.data.known.has("whitefish"),"scaled batch consumes inputs and discovers blueprint")
	game.save_state()
	var saved=game.completed.duplicate()
	root.remove_child(game)
	game.queue_free()
	await process_frame
	var loaded=load("res://scenes/reaction.tscn").instantiate()
	root.add_child(loaded)
	await process_frame
	check(loaded.completed==saved and loaded.archive_index==solutions.size()-1,"save/load completed archives")
	check(loaded.data.items.has(fat) and loaded.data.known.has(fat) and loaded.data.known.has("whitefish") and loaded.data.known.has("toast") and loaded.data.known.has("apple_juice") and loaded.inv.get("apple_fiber",0)==1,"save/load dynamic recipe")
	loaded.open_book()
	await process_frame
	loaded.popup.hide()
	loaded.open_collection()
	await process_frame
	loaded.popup.hide()
	print("REACTION TESTS: ", "PASS" if failures==0 else "FAIL", " (",failures," failures)")
	quit(failures)
