extends SceneTree
const Data=preload("res://scripts/v17/culinary_data.gd")
const Model=preload("res://scripts/v18/workflow_model.gd")
const Workflow=preload("res://scripts/v18/workflow_data.gd")
var fails:int=0

func check(ok:bool, msg:String):
	if not ok:
		fails+=1
		push_error(msg)

func print_all(m, ids:Array):
	check(m.select_station(Workflow.PRINTER),"printer selection")
	for id in ids:check(m.print_material(id),"print "+id)

func act(m, op:String, ids:Array, station:String):
	check(m.select_station(station),"machine selection")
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
				m.select_station(Workflow.PRINTER)
				m.print_material("oil")
			act(m,s.op,s.ids,s.station)
	var final_ids:Array=[]
	for g in m.groups:final_ids.append(g.id)
	check(m.select_station(Workflow.COOK),"cooking selection")
	check(m.apply(v.final,final_ids).ok,"final assembly")

func _initialize():
	call_deferred("run")

func run():
	var archives:Array=Workflow.archives()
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
	act(m,"炖煮",["tofu","mince","oil","paste","pepper"],Workflow.COOK)
	check(not m.evaluate(a).complete,"raw combine must fail")
	check(m.undo(),"undo")
	check(m.groups.size()==5 and m.events.is_empty(),"undo restores all portions")
	act(m,"切丁",["tofu"],Workflow.PREP)
	act(m,"煎制",["mince","oil","paste"],Workflow.COOK)
	act(m,"炖煮",["tofu","mince","oil","paste","pepper"],Workflow.COOK)
	check(m.evaluate(a).complete,"correct sequence")
	m.select_station(Workflow.PRINTER)
	check(m.print_material("sugar"),"extra material print")
	check(not m.evaluate(a).complete,"wrong flavor must fail")
	check(m.undo(),"undo extra")
	check(m.evaluate(a).complete,"undo restores good solution")
	check(not m.print_material("pro"),"no legacy structural materials")
	check(not m.apply("切丁",[999]).ok,"wrong station")
	# Preparation and cooking devices cannot run each other's operations. Rejected actions are non-mutating.
	var flow=Model.new()
	print_all(flow,["tofu","egg"])
	var tofu_id:int=flow.groups[0].id
	var egg_id:int=flow.groups[1].id
	check(not flow.apply("切丁",[tofu_id]).ok,"printer cannot prep")
	check(flow.select_station(Workflow.PREP),"prep select")
	check(not flow.print_material("oil"),"prep cannot print")
	check(not flow.apply("蒸煮",[tofu_id]).ok,"prep cannot cook")
	check(flow.events.is_empty() and flow.groups.size()==2,"rejection preserves inventory")
	var diced:Dictionary=flow.apply("切丁",[tofu_id])
	check(diced.ok and flow.get_group(diced.id).name=="豆腐丁","named prep output")
	var liquid:Dictionary=flow.apply("搅拌",[egg_id])
	check(liquid.ok and flow.get_group(liquid.id).name=="蛋液","named single-ingredient stirring")
	check(flow.select_station(Workflow.COOK),"cook select")
	check(not flow.apply("切片",[diced.id]).ok,"cook cannot prep")
	var cooked:Dictionary=flow.apply("蒸煮",[diced.id])
	check(cooked.ok and flow.get_group(cooked.id).history.size()==2,"cook preserves preparation history")
	check(flow.counts()=={"tofu":1,"egg":1},"conservation")
	check(flow.select_station(Workflow.PREP),"return prep")
	check(flow.get_group(cooked.id).station==Workflow.COOK,"cross-device state")
	check(flow.undo() and flow.get_group(diced.id).name=="豆腐丁","cross-device undo")
	# Plating does not substitute for required cooking.
	check(m.select_station(Workflow.COOK),"plate select")
	check(m.apply("装盘",[m.groups[0].id]).ok and m.evaluate(a).complete,"optional plating after completed dish")
	check(not m.apply("蒸煮",[m.groups[0].id]).ok,"plated food cannot silently recook")
	# A wrong cut should not be credited as the required preparation.
	var wrong=Model.new()
	print_all(wrong,["tofu","mince","oil","paste","pepper"])
	act(wrong,"切片",["tofu"],Workflow.PREP)
	act(wrong,"煎制",["mince","oil","paste"],Workflow.COOK)
	act(wrong,"炖煮",["tofu","mince","oil","paste","pepper"],Workflow.COOK)
	check(not wrong.evaluate(a).complete,"wrong preparation shape is not accepted")
	# Distinguish the same operation on different devices for intermediate and final assembly.
	var sushi=archives[3]
	var mixed=Model.new()
	print_all(mixed,sushi.variants[0].food+sushi.variants[0].season)
	act(mixed,"蒸煮",["rice"],Workflow.COOK)
	act(mixed,"混合",["rice","vinegar"],Workflow.COOK)
	act(mixed,"切片",["salmon"],Workflow.PREP)
	act(mixed,"分层",["rice","vinegar","salmon"],Workflow.COOK)
	check(not mixed.evaluate(sushi).complete,"assembly done on wrong device fails")
	# Seed a V17 save in the isolated test directory, verify migration without overwriting it.
	var old_path="user://food_alchemy_culinary_v17.json"
	var f=FileAccess.open(old_path,FileAccess.WRITE)
	f.store_string(JSON.stringify({"version":17,"completed":{"pork":true},"best":{"pork":95},"attempts":{"pork":2},"recipes":{},"index":0}))
	f.close()
	var old_text=FileAccess.get_file_as_string(old_path)

	# UI startup and persistence via isolated XDG user data.
	var scene=load("res://scenes/culinary_workflow.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	check(scene.dish_atlas!=null,"atlas resource")
	check(scene.archives.size()==10,"UI archives")
	check(scene.completed.has("pork"),"V17 archive migration")
	check(scene.device==Workflow.PRINTER,"printer initially active")
	for station in Workflow.STATIONS:
		scene.switch_device(station)
		await process_frame
		var minimum:Vector2=scene.root.get_combined_minimum_size()
		check(minimum.x<=1332 and minimum.y<=800,"layout "+station+" "+str(minimum))
	scene.switch_device(Workflow.PRINTER)
	scene.add_material("tofu")
	var sample:int=scene.model.groups[0].id
	scene.switch_device(Workflow.PREP)
	scene.perform("切丁")
	check(scene.model.groups[0].name=="豆腐丁","UI prep action")
	scene.switch_device(Workflow.COOK)
	check(scene.model.groups.size()==1 and scene.model.get_group(sample).is_empty(),"UI shared inventory")
	scene.restart()
	scene.model=Model.new()
	route(scene.model,scene.archives[0].variants[0])
	scene.switch_device(Workflow.COOK)
	scene.try_dish()
	check(scene.completed.has("mapo"),"UI complete")
	scene.show_atlas()
	await process_frame
	check(scene.viewing_atlas,"atlas view")
	root.remove_child(scene)
	scene.queue_free()
	var scene2=load("res://scenes/culinary_workflow.tscn").instantiate()
	root.add_child(scene2)
	await process_frame
	check(scene2.completed.has("mapo") and scene2.completed.has("pork"),"save reload")
	check(FileAccess.get_file_as_string(old_path)==old_text,"legacy save not overwritten")
	check(scene2.recipes.has("mapo") and scene2.recipes.mapo.events.size()==3,"saved player recipe")
	print("V18 routes: ",n,"; failures: ",fails)
	quit(1 if fails else 0)
