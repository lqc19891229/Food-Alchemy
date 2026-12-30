extends SceneTree
var game
func _initialize():
	call_deferred("run")
func get_plan(o:Dictionary)->Array:
	var foods=o.foods.duplicate()
	for m in o.mods:
		for i in range(foods.size()):
			var out=game.data.predict([foods[i],m],game.bonus())
			if out!="":
				foods[i]=out
				break
	return foods
func ensure(id:String,need:int=1):
	while game.inv.get(id,0)<need:
		var inputs=game.data.items[id].inputs
		if inputs.is_empty(): return false
		var counts=game.count_list(inputs)
		for k in counts:
			if not ensure(k,counts[k]): return false
		game.slots=inputs.duplicate()
		game.synthesize()
	return true
func run():
	game=load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	game.rng.seed=2186
	game.restart()
	await process_frame
	await process_frame
	for r in range(1,11):
		var best={}
		for p in range(3):
			var available=game.inv.duplicate()
			for id in game.packs[p]: available[id]=available.get(id,0)+1
			for mask in range(1,1<<game.active_orders.size()):
				var ids=[];var raw=[];var points=0;var pay=0
				for i in range(game.active_orders.size()):
					if mask & (1<<i):
						ids.append(i);raw.append_array(game.active_orders[i].raw);points+=game.active_orders[i].star;pay+=game.active_orders[i].pay
				if ids.size()>2: continue
				var missing=[];var cost=0;var counts=game.count_list(raw)
				for id in counts:
					for n in range(maxi(0,counts[id]-available.get(id,0))):
						missing.append(id);cost+=maxi(1,(3 if id in preload("res://scripts/v01/data.gd").CODES else 2)-(1 if "discount" in game.techniques else 0))
				if missing.size()>3 or cost>game.credits: continue
				var score=points*100+pay-cost*2
				if best.is_empty() or score>best.score: best={"p":p,"orders":ids,"missing":missing,"score":score}
		if best.is_empty(): printerr("No reachable orders at round ",r);quit(1);return
		game.select_pack(best.p)
		for id in best.missing: game.buy(id)
		for i in best.orders:
			var o=game.active_orders[i]
			var plan=get_plan(o)
			var counts=game.count_list(plan)
			for id in counts:
				if not ensure(id,counts[id]): printerr("Craft failed ",id);quit(1);return
			game.slots=plan
			game.deliver(i)
		print("ROUND ",r," stars=",game.stars," credits=",game.credits," completed=",game.completed)
		game.end_round()
		if game.phase=="tech":
			for t in ["print","inject","discount"]:
				if t not in game.techniques: game.choose_tech(t);break
		await process_frame
		if r<10 and game.phase!="play": printerr("Milestone failed at ",r);quit(1);return
	if game.phase!="win": printerr("Final challenge failed");quit(1);return
	print("FULL PLAYTHROUGH PASS")
	quit()
