extends SceneTree
const RD=preload("res://scripts/v02/restoration_data.gd")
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
	if inputs.size()==1:
		game.lab_slots=[inputs[0]]
		for op in RD.PROCESS:
			if game.research.process(inputs[0],op)==id:
				game.do_process(op)
				return
		check(false,"processing route "+id)
	else:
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
	var solutions=[[tofu,"b03_mea"],["wrapper",meat,"cut_cabbage"],[lean,fat]]
	var ops=["混合","包裹","分层"]
	for i in range(3):
		var result=r.evaluate(i,solutions[i],ops[i])
		check(result.complete and result.score==100,"canonical archive "+str(i)+" "+str(result))
		check(not r.evaluate(i,solutions[i],ops[(i+1)%3]).complete,"wrong operation rejected")
		check(not r.evaluate(i,[],ops[i]).complete,"missing food rejected")
	check(r.process(d.predict(["b03_veg","spi"]),"切分")=="cut_tofu@spi","processing preserves modifiers")
	check(r.process("b03_veg","压延")=="","invalid process")
	check(not r.evaluate(2,["tender_pork","b08_mea"],"分层").complete,"essential flavor cannot be skipped")
	check(not r.evaluate(0,[d.predict(["b03_veg","mala","spi","uma"]),"b03_mea"],"混合").complete,"unprocessed tofu rejected")
	var game=load("res://scenes/restoration.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.reset_progress()
	check(game.archive_index==0 and not game.unlocked(1),"new campaign locked")
	await verify_layout(game,"Initial lab")
	for i in range(3):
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
		for id in solutions[i]:check(not game.inv.has(id),"taste consumes "+id)
		await verify_layout(game,"Archive "+str(i)+" reaction")
		if i<2:check(game.unlocked(i+1),"next archive unlocked")
	game.save_state()
	var saved=game.completed.duplicate()
	root.remove_child(game)
	game.queue_free()
	await process_frame
	var loaded=load("res://scenes/restoration.tscn").instantiate()
	root.add_child(loaded)
	await process_frame
	check(loaded.completed==saved and loaded.archive_index==2,"save/load completed archives")
	check(loaded.data.items.has(fat) and loaded.data.known.has(fat),"save/load dynamic recipe")
	loaded.open_book()
	await process_frame
	loaded.popup.hide()
	loaded.open_collection()
	await process_frame
	loaded.popup.hide()
	print("RESTORATION TESTS: ", "PASS" if failures==0 else "FAIL", " (",failures," failures)")
	quit(failures)
