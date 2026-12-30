extends SceneTree
const Data=preload("res://scripts/v01/data.gd")
var failures:int=0

func check(ok:bool,desc:String):
	if not ok:
		failures+=1
		printerr("FAIL: "+desc)

func _initialize():
	call_deferred("run")

func run():
	var d=Data.new()
	var counts={}
	for item in d.items.values(): counts[item.kind]=counts.get(item.kind,0)+1
	check(counts.get("structure")==5 and counts.get("flavor")==8 and counts.get("code")==5,"18 elements")
	check(counts.get("base")==15 and counts.get("food")==38 and counts.get("compound")==10,"15 bases, 38 food, 10 compounds")
	check(d.predict(["lip","pro"])=="b02","unordered base recipe")
	check(d.predict(["num","spi"])=="mala","unordered compound")
	check(d.predict(["pro","sea"])=="","invalid recipe")
	check(d.predict(["b11_veg","spi","spi"])=="","capacity limit")
	check(d.predict(["b11_veg","spi","spi"],1)!="","capacity upgrade")
	check(d.predict(["b02_mea","b05_sea","spi"])=="","multiple foods cannot reinforce")
	for o in d.orders:
		var foods=o.foods.duplicate()
		for m in o.mods:
			var found=false
			for i in range(foods.size()):
				var out=d.predict([foods[i],m])
				if out!="":
					foods[i]=out; found=true; break
			check(found,"modifier fits "+o.name)
		check(d.matches(foods,o),"canonical solution "+o.name)
		check(not d.matches([],o),"empty delivery "+o.name)
	var game=load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	check(game.round_no==1,"game starts")
	check(game.can_take(game.active_orders[0].raw,game.inv),"first order guaranteed")
	game.select_pack(0)
	check(game.chosen==0,"pack selection")
	var old=game.inv.duplicate()
	game.select_pack(1)
	check(game.inv==old,"pack cannot repeat")
	game.inv={"pro":1,"sta":1,"veg":1,"spi":1,"num":1}
	game.slots=["pro","sta"]; game.synthesize()
	check(game.inv.get("b03",0)==1 and not game.inv.has("pro"),"resource deduction")
	game.slots=["b03","veg"]; game.synthesize()
	game.slots=["spi","num"]; game.synthesize()
	game.slots=["b03_veg","mala"]; game.synthesize()
	var enhanced=game.inv.keys()[0]
	check(game.data.matches([enhanced],game.active_orders[0]),"valid required flavors")
	game.slots=[enhanced]; game.deliver(0)
	check(game.completed==1 and game.stars==1 and game.credits==13 and game.inv.is_empty(),"delivery reward and deduction")
	game.end_round()
	check(game.round_no==2,"advance round")
	game.open_book()
	await process_frame
	game.popup.hide()
	game.open_market()
	await process_frame
	game.popup.hide()
	game.open_help()
	await process_frame
	game.popup.hide()
	# 100 generated rounds: all basic orders guaranteed; end order supply can be completed by first pack.
	for r in range(1,11):
		for j in range(10):
			game.inv={}; game.round_no=r; game.start_round()
			if r!=10: check(game.can_take(game.active_orders[0].raw,game.inv),"guaranteed round "+str(r))
			else:
				game.select_pack(0)
				check(game.can_take(game.active_orders[0].raw,game.inv),"final guaranteed with targeted pack")
	# Restore and verify milestone transitions.
	game.round_no=3; game.stars=3; game.chosen=0; game.end_round()
	check(game.phase=="tech","milestone grants technology")
	game.choose_tech("print")
	check(game.round_no==4 and "print" in game.techniques,"technology choice")
	game.inv={"pro":2};game.slots=["pro","pro"];game.synthesize()
	check(game.inv.get("b01",0)==2,"extra output")
	game.round_no=10;game.completed=1;game.chosen=0;game.end_round()
	check(game.phase=="win","win state")
	game.restart()
	check(game.round_no==1 and game.stars==0 and game.phase=="play","restart")
	print("ALCHEMY TESTS: ", "PASS" if failures==0 else "FAIL", " (",failures," failures); counts=",counts)
	quit(failures)
