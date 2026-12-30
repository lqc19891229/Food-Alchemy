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
	if game.chemistry.profiles.has(id):
		game.refill(false)
		var p=game.chemistry.profiles[id]
		game.mixture=p.molecules.duplicate();game.structure_index=p.structure;game.aroma_index=p.aroma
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
	var game=load("res://scenes/element.tscn").instantiate()
	root.add_child(game);await process_frame
	game.reset_progress()
	for i in range(solutions.size()):
		game.choose_archive(i)
		for id in solutions[i]:
			check(game.research.restore_id(id),"restore route "+id)
			craft(game,id)
			check(game.inv.get(id,0)==1,"crafted "+id)
		game.select_mode("assembly")
		for id in solutions[i]:game.select_item(id)
		game.set_operation(ops[i]);game.report_sample()
		check(game.report.complete and game.report.score==100,"campaign "+str(i)+" "+str(game.report))
		game.taste_sample()
		check(game.completed.has(game.current().id),"archive completed "+str(i))
		print("ELEMENT CAMPAIGN: ",game.current().name," ",game.best.get(game.current().id))
	check(game.completed.size()==10,"all archives")
	print("ELEMENT CAMPAIGN TESTS: ",failures," failures")
	quit(failures)
