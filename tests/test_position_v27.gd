extends "res://tests/test_refinement_v20.gd"
const P=preload("res://scripts/research/position_data.gd")
const PM=preload("res://scripts/research/position_model.gd")
const Manager=preload("res://scripts/tools/recipe_table_manager.gd")
const Save="user://food_alchemy_workshop_v27_stage1.json"
const Prior="user://food_alchemy_workshop_v27.json"
const Old="user://food_alchemy_workshop_v25.json"

func discover(m,id:String)->bool:
	m.clear_positions()
	var b:Array=P.board_for(id)
	for i in range(7):
		if b[i]!="" and not m.edit_position(i,b[i]):return false
	return m.synthesize().ok

func run():
	var m=PM.new()
	check(m.blueprints.is_empty() and m.printer_level==1,"new progression begins at level 1")
	check(m.catalog().size()==9 and P.RECIPES.size()==9,"nine active ingredients")
	check(JSON.parse_string(FileAccess.get_file_as_string("res://data/archives/position_recipes_v027_full.json")).recipes.size()==66,"historical data retained")
	check(m.orders().size()==2 and P.archives().size()==2,"only two training orders")
	check(not m.edit_position(1,"m:mineral") and not m.accept("mapo"),"locked slot and order")
	check(not m.synthesize().ok and not m.upgrade(),"empty and upgrade rejected")
	var seen:Dictionary={}
	var counts:Array=[0,0,0,0,0,0,0]
	for r in P.RECIPES:
		check(not seen.has(r[1]) and m.catalog().has(r[0]),"unique valid pattern "+r[0])
		seen[r[1]]=true
		counts[P.level_for(r[0])-1]+=1
	check(counts==[9,0,0,0,0,0,0],"one active slot for all nine modules")
	var all:Array=P.archives()
	for r in P.RECIPES:check(discover(m,r[0]),"discover "+r[0])
	check(m.discoveries.size()==9 and m.blueprints.size()==9,"all nine discovered")
	for a in all:
		check(m.accept(a.id),"accept "+a.id)
		check(route(m,a.variants[0]),"complete "+a.id)
		check(m.delivery(a,int(m.groups[0].id)).ok,"real delivery "+a.id)
	check(not m.can_upgrade() and not m.upgrade(),"stage cap after both deliveries")
	check(not m.edit_position(1,"m:mineral") and not m.catalog().has("tofu"),"later ingredients and slots absent")
	var state:Dictionary=m.research_state()
	var restored=PM.new()
	restored.load_sample_state(m.sample_state())
	restored.load_research_state(state)
	check(restored.printer_level==1 and restored.discoveries.size()==9 and restored.position_board==m.position_board,"state round trip")
	var routes:int=0
	for a in all:
		for v in a.variants:
			var model=PM.new()
			model.printer_level=1
			for id in v.food+v.season:check(discover(model,id),"discover for route "+id)
			check(model.accept(a.id),"route accept "+a.id)
			if route(model,v):
				check(model.evaluate_sample(a,int(model.groups[0].id)).complete,"complete "+a.id)
				check(model.delivery(a,int(model.groups[0].id)).ok,"deliver "+a.id)
				routes+=1
			else:check(false,"route "+a.id)
	check(routes==2,"both active training routes")
	# Edit IDs used in recipes, substitutes, process checks, and previous saves.
	var manager=Manager.new()
	check(manager.open(),"open ingredient manager for rename")
	var original_rows:Array=P.RECIPES
	var original_items:Dictionary=P.INGREDIENTS
	var original_redirects:Dictionary=P.ID_REDIRECTS
	for id in ["water","oil","salt","sugar","msg"]:
		var item:Dictionary=manager.ingredients[id]
		check(manager.update_ingredient(id,"新版"+item.name,item.category,item.display_category,item.image,id+"_new"),"rename "+id)
	check(manager.validate().ok and manager.validate().warnings.is_empty(),"renamed ingredients do not break progression")
	check(manager.undo() and manager.ingredients.has("msg") and manager.redo() and manager.ingredients.has("msg_new"),"rename undo and redo")
	var item:Dictionary=manager.ingredients.water_new
	check(not manager.update_ingredient("water_new",item.name,item.category,item.display_category,null,"salt_new"),"reject colliding ID")
	check(not manager.create_ingredient("water","重复水","调味料","基础调味"),"reserve renamed ID")
	var fixture="user://renamed_ingredients.tres"
	var resource=preload("res://scripts/core/recipe_table_resource.gd").new()
	resource.recipes=original_rows
	check(ResourceSaver.save(resource,fixture)==OK,"rename fixture")
	manager.source_path=fixture
	manager.source_hash=FileAccess.get_sha256(fixture)
	check(manager.save(),"rename save "+manager.last_error)
	var reopened=Manager.new()
	check(reopened.open(fixture) and reopened.id_redirects.water=="water_new" and reopened.item_label("water_new")=="新版水","ID and name persisted")
	P.RECIPES=reopened.rows
	P.INGREDIENTS=reopened.ingredients
	P.ID_REDIRECTS=reopened.id_redirects
	var renamed=PM.new()
	check(renamed.catalog().has("water_new") and not renamed.catalog().has("water") and R.canonical("海盐")=="salt_new","actual ID changed with alias")
	renamed.load_sample_state({"blueprints":{"water":{"origin":"old save"}}})
	renamed.load_research_state({"schema":27,"level":1,"discoveries":{"water":true}})
	check(renamed.unlocked("water_new") and renamed.discoveries.has("water_new"),"old unlock and discovery preserved")
	var log={"materials":{"water":1,"salt":2}}
	P.migrate_materials(log)
	check(log.materials=={"water_new":1,"salt_new":2},"migrate saved ingredient counts")
	var renamed_routes:int=0
	for a in P.archives():
		for v in a.variants:
			var model=PM.new()
			model.printer_level=1
			for id in v.food+v.season:check(discover(model,id),"discover renamed "+id)
			check(model.accept(a.id),"renamed route accept "+a.id)
			if route(model,v):
				check(model.evaluate_sample(a,int(model.groups[0].id)).complete,"renamed complete "+a.id)
				renamed_routes+=1
			else:check(false,"renamed route "+a.id)
	check(renamed_routes==2,"both training routes with renamed IDs")
	var saved={"version":27,"active_order":"train_sugar","groups":[{"id":1,"materials":{"water":1},"name":"水","op":"未加工","station":"printer","history":[]}],"events":[],"undo_stack":[{"groups":[{"id":1,"materials":{"water":1},"name":"水","op":"未加工","station":"printer","history":[]}],"events":[],"next_id":2}],"next_id":2,"sample_collection":{"blueprints":{"water":{"origin":"old save"}}},"research":{"schema":27,"level":1,"discoveries":{"water":true}}}
	var file=FileAccess.open(Save,FileAccess.WRITE)
	file.store_string(JSON.stringify(saved))
	file.close()
	var renamed_scene=load("res://scenes/workshop.tscn").instantiate()
	root.add_child(renamed_scene)
	await process_frame
	check(renamed_scene.model.unlocked("water_new") and renamed_scene.model.discoveries.has("water_new") and renamed_scene.model.groups[0].materials.has("water_new") and renamed_scene.model.groups[0].name=="新版水","active saved order migrates IDs and names")
	check(renamed_scene.model.undo_stack[0].groups[0].materials.has("water_new"),"saved undo inventory migrated")
	renamed_scene.queue_free()
	await process_frame
	P.RECIPES=original_rows
	P.INGREDIENTS=original_items
	P.ID_REDIRECTS=original_redirects
	P.activate_catalog()
	DirAccess.remove_absolute(fixture)
	DirAccess.remove_absolute(Save)
	var scene=load("res://scenes/workshop.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.open_lab()
	await process_frame
	check(scene.root.find_child("PositionBoard",true,false)!=null,"board UI")
	scene.pick_module("m:mineral")
	scene.edit_slot(0)
	scene.run_synthesis()
	check(scene.model.unlocked("salt"),"UI synthesis")
	check(scene.root.get_combined_minimum_size().x<=1332,"lab layout")
	scene.close_lab()
	scene.open_commissions()
	await process_frame
	check(scene.order_buttons.has("train_sugar"),"training commission UI")
	scene.accept_order("train_sugar")
	await process_frame
	check(scene.root.find_child("Ingredient_water",true,false)!=null,"printer UI")
	scene.queue_free()
	await process_frame
	DirAccess.remove_absolute(Save)
	var legacy={"version":25,"credits":91,"feedstock":19,"active_order":"mapo","delivered":{},"sample_collection":{"blueprints":{"tofu":{"origin":"legacy"}}},"research":{"schema":25,"boards":{"f:rice":["old"]}},"groups":[]}
	var f=FileAccess.open(Old,FileAccess.WRITE)
	f.store_string(JSON.stringify(legacy))
	f.close()
	var old_bytes:String=FileAccess.get_file_as_string(Old)
	var old_main=FileAccess.open(Prior,FileAccess.WRITE)
	old_main.store_string(JSON.stringify({"version":27,"credits":91,"active_order":"mapo"}))
	old_main.close()
	var prior_bytes:String=FileAccess.get_file_as_string(Prior)
	scene=load("res://scenes/workshop.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	check(scene.model.printer_level==1 and scene.model.active_order.is_empty() and not scene.model.unlocked("tofu") and scene.model.credits==120,"redesign starts fresh")
	scene.save_state()
	check(FileAccess.get_file_as_string(Old)==old_bytes and FileAccess.get_file_as_string(Prior)==prior_bytes,"older saves untouched")
	scene.queue_free()
	await process_frame
	print("V27 stage 1: 9 position recipes; ",routes," cooking routes; failures: ",failures)
	quit(failures)
