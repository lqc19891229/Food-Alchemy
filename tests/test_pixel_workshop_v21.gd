extends SceneTree
const Art=preload("res://scripts/ui/pixel_assets.gd")
const W=preload("res://scripts/cooking/workflow_data.gd")
const Data=preload("res://scripts/core/culinary_data.gd")
var failures:int=0

func check(ok:bool,msg:String):
	if not ok:
		failures+=1
		push_error(msg)

func _initialize():
	call_deferred("run")

func run():
	for id in Data.CATALOG:
		var visual:Texture2D=Art.ingredient(id)
		if ResourceLoader.exists(Art.INGREDIENT_DIRECTORY+id+".png"):
			check(visual!=null and not visual is AtlasTexture and visual.resource_path==Art.INGREDIENT_DIRECTORY+id+".png","standalone sprite "+id)
		else:check(visual==null,"removed legacy sprite has no atlas fallback "+id)
	for i in range(10):check(Art.dish(i)!=null,"dish "+str(i))
	for i in range(16):check(Art.cell(Art.STATES,i,4,4)!=null,"state "+str(i))
	for station in W.STATIONS:check(Art.machine(station)!=null,"machine crop "+station)
	var v20="user://food_alchemy_workshop_v20.json"
	var old_text=JSON.stringify({"version":20,"credits":90,"feedstock":18,"loan":0,"delivered":{},"active_order":"mapo","groups":[],"events":[],"undo_stack":[],"next_id":1,"selected":[],"device":"printer","completed":{},"recipes":{},"best":{},"attempts":{}})
	var f=FileAccess.open(v20,FileAccess.WRITE)
	f.store_string(old_text)
	f.close()
	var scene=load("res://tests/fixtures/pixel_workshop.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	check(scene.model.credits==90 and scene.model.feedstock==18 and scene.model.active_order=="mapo","migrate V20")
	check(scene.texture_filter==CanvasItem.TEXTURE_FILTER_NEAREST,"nearest filter")
	check(scene.root.get_combined_minimum_size().x<=1332 and scene.root.get_combined_minimum_size().y<=800,"shop layout")
	var room=scene.root.find_child("食品打印机",true,false)
	check(room!=null and not room.disabled and room.size.x>50,"room hotspot")
	room.pressed.emit()
	await process_frame
	await process_frame
	check(scene.device==W.PRINTER,"hotspot switch")
	var tofu=scene.materials_list.find_child("Ingredient_tofu",true,false)
	check(tofu!=null and tofu.icon==null,"tofu card with intentionally absent legacy image")
	tofu.button_pressed=true
	check(scene.print_selection.has("tofu") and scene.print_strip.get_child_count()>0,"live print queue")
	scene.category="油脂"
	scene.query="花生油"
	scene.refresh_materials()
	var oil=scene.materials_list.find_child("Ingredient_oil",true,false)
	check(oil!=null and oil.icon!=null,"alias card")
	oil.button_pressed=true
	check(scene.print_selection.size()==2,"persistent cross-category selection")
	scene.print_checked()
	await process_frame
	await process_frame
	check(scene.model.groups.size()==2 and scene.model.feedstock==16,"actual print costs")
	check(scene.last_action.after.size()==2 and scene.result_panel!=null,"print result from actual outputs")
	scene.switch_device(W.PREP)
	scene.clear_selected()
	var tofu_id:int=0
	for g in scene.model.groups:
		if g.materials.has("tofu"):tofu_id=g.id
	scene.inventory_checks[tofu_id].button_pressed=true
	check(scene.selected==[tofu_id] and scene.input_strip.get_child_count()==1,"actual selected input")
	check(not scene.controls["切丁"].disabled,"preflight")
	scene.perform("切丁")
	await process_frame
	await process_frame
	var diced:Dictionary=scene.model.get_group(int(scene.selected[0]))
	check(diced.name=="豆腐丁" and Art.state_index(diced)==1,"actual diced state")
	check(scene.last_action.before[0].op=="未加工" and scene.last_action.after[0].op=="切丁","before-after exact")
	check(scene.result_panel!=null,"visual result")
	check(scene.root.get_combined_minimum_size().x<=1332 and scene.root.get_combined_minimum_size().y<=800,"prep result layout "+str(scene.root.get_combined_minimum_size()))
	scene.undo_action()
	check(scene.last_action.is_empty() and not scene.model.get_group(tofu_id).is_empty(),"undo clears result")
	scene.switch_device(W.COOK)
	await process_frame
	await process_frame
	check(scene.root.get_combined_minimum_size().x<=1332 and scene.root.get_combined_minimum_size().y<=800,"cook layout")
	check(scene.delivery_button!=null,"delivery retained")
	scene.open_workshop()
	scene.show_atlas()
	await process_frame
	check(scene.viewing_atlas,"pixel atlas")
	check(FileAccess.get_file_as_string(v20)==old_text,"legacy save untouched")
	root.remove_child(scene)
	scene.queue_free()
	var scene2=load("res://tests/fixtures/pixel_workshop.tscn").instantiate()
	root.add_child(scene2)
	await process_frame
	check(scene2.model.feedstock==16 and scene2.model.groups.size()==2,"V21 persistent stock")
	# Perform a real complete dish through the pixel presentation and deliver it.
	scene2.switch_device(W.PRINTER)
	scene2.restart()
	scene2.commit_print(["tofu","mince","oil","paste","pepper"])
	var id_by_material:Dictionary={}
	for g in scene2.model.groups:
		id_by_material[g.materials.keys()[0]]=g.id
	scene2.switch_device(W.PREP)
	scene2.selected=[id_by_material.tofu]
	scene2.perform("切丁")
	scene2.switch_device(W.COOK)
	scene2.selected=[id_by_material.mince,id_by_material.oil,id_by_material.paste]
	scene2.perform("煎制")
	scene2.selected=scene2.model.groups.map(func(g):return g.id)
	scene2.perform("炖煮")
	await process_frame
	check(scene2.last_action.op=="炖煮" and scene2.last_action.after.size()==1,"actual cooking result")
	scene2.try_dish()
	await process_frame
	await process_frame
	check(scene2.report.complete and scene2.report_panel!=null and scene2.confirmed_sample==scene2.selected[0],"confirmed pixel dish")
	check(scene2.root.get_combined_minimum_size().x<=1332 and scene2.root.get_combined_minimum_size().y<=800,"report layout")
	scene2.deliver_selected()
	check(scene2.model.active_order.is_empty() and scene2.model.credits==200,"delivery unchanged")
	print("V21 visual assets, migration, layout and interactive production checks: ",failures," failures")
	quit(1 if failures else 0)
