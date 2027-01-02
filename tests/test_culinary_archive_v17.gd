extends SceneTree
const Data=preload("res://scripts/core/culinary_data.gd")
const Model=preload("res://scripts/core/culinary_model.gd")
var fails:int=0

func check(ok:bool, msg:String):
	if not ok:
		fails+=1
		push_error(msg)

func print_all(m, ids:Array):
	for id in ids:check(m.print_material(id),"print "+id)

func act(m, op:String, ids:Array):
	var selected:Array=[]
	var remaining:Array=ids.duplicate()
	for g in m.groups:
		var fits:bool=true
		for id in g.materials:
			if id not in remaining:fits=false
		if fits:
			selected.append(g.id)
			for id in g.materials:remaining.erase(id)
	check(remaining.is_empty(),"missing action material "+op+str(remaining))
	var r:Dictionary=m.apply(op,selected)
	check(r.ok,"action "+op+" "+str(r.reason))

func route(m, v:Dictionary):
	# Resolve independent chains in dependency order, defer shared final assembly.
	var all:Array=v.food+v.season
	print_all(m,all)
	for chain in v.chains:
		for s in chain:
			if s.op==v.final and s.ids.size()==all.size():continue
			var exists:bool=false
			for e in m.events:
				if m.material_matches(e,s,v.optional):exists=true
			if exists:continue
			# Fish and chips needs two independent portions of frying oil.
			if s.op=="油炸" and "potato" in s.ids and "oil" in s.ids:
				m.print_material("oil")
			act(m,s.op,s.ids)
	var final_ids:Array=[]
	for g in m.groups:final_ids.append(g.id)
	check(m.apply(v.final,final_ids).ok,"final assembly")

func _initialize():
	call_deferred("run")

func run():
	var archives:Array=Data.archives()
	check(archives.size()==10,"ten archives")
	check(Data.CATALOG.size()>=40,"catalog size")
	var n:int=0
	for a in archives:
		for v in a.variants:
			var m=Model.new()
			route(m,v)
			var r:Dictionary=m.evaluate(a)
			check(r.complete,"route "+a.id+" "+str(r))
			check(r.score==100,"perfect "+a.id+" "+str(r))
			n+=1
	# Wrong order and ingredients cannot be replaced by clicking an operation label.
	var m=Model.new()
	var a:Dictionary=archives[0]
	print_all(m,["tofu","mince","oil","paste","pepper"])
	act(m,"炖煮",["tofu","mince","oil","paste","pepper"])
	check(not m.evaluate(a).complete,"raw combine must fail")
	check(m.undo(),"undo")
	check(m.groups.size()==5 and m.events.is_empty(),"undo restores all portions")
	act(m,"切分",["tofu"])
	act(m,"煎制",["mince","oil","paste"])
	act(m,"炖煮",["tofu","mince","oil","paste","pepper"])
	check(m.evaluate(a).complete,"correct sequence")
	check(m.print_material("sugar"),"extra material print")
	check(not m.evaluate(a).complete,"wrong flavor must fail")
	check(m.undo(),"undo extra")
	check(m.evaluate(a).complete,"undo restores good solution")
	check(not m.print_material("pro"),"no legacy structural materials")
	check(not m.apply("切分",[999]).ok,"unknown target")
	# UI startup and persistence via isolated XDG user data.
	var scene=load("res://tests/fixtures/culinary_archive.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	check(scene.dish_atlas!=null,"atlas resource")
	check(scene.archives.size()==10,"UI archives")
	scene.model=Model.new()
	route(scene.model,scene.archives[0].variants[0])
	scene.try_dish()
	check(scene.completed.has("mapo"),"UI complete")
	scene.show_atlas()
	await process_frame
	check(scene.viewing_atlas,"atlas view")
	root.remove_child(scene)
	scene.queue_free()
	var scene2=load("res://tests/fixtures/culinary_archive.tscn").instantiate()
	root.add_child(scene2)
	await process_frame
	check(scene2.completed.has("mapo"),"save reload")
	check(scene2.recipes.has("mapo") and scene2.recipes.mapo.events.size()==3,"saved player recipe")
	print("V17 routes: ",n,"; failures: ",fails)
	quit(1 if fails else 0)
