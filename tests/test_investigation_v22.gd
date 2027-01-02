extends SceneTree
const Evidence=preload("res://scripts/commissions/investigation_data.gd")
const Model=preload("res://scripts/commissions/investigation_model.gd")
const W=preload("res://scripts/cooking/workflow_data.gd")
const R=preload("res://scripts/cooking/refinement_data.gd")
var failures:int=0

func check(ok:bool,msg:String):
	if not ok:
		failures+=1
		push_error(msg)

func _initialize():
	call_deferred("run")

func make_mapo(scene,pepper:bool,extra:bool=false):
	scene.switch_device(W.PRINTER)
	scene.restart()
	var materials:Array=["tofu","mince","oil","paste"]
	if pepper:materials.append("pepper")
	if extra:materials.append("salt")
	scene.commit_print(materials)
	var ids:Dictionary={}
	for g in scene.model.groups:ids[g.materials.keys()[0]]=g.id
	scene.switch_device(W.PREP)
	scene.selected=[ids.tofu]
	scene.perform("切丁")
	scene.switch_device(W.COOK)
	scene.selected=[ids.mince,ids.oil,ids.paste]
	scene.perform("煎制")
	scene.selected=scene.model.groups.filter(func(g):return not g.materials.has("salt")).map(func(g):return g.id)
	scene.perform("炖煮")

func run():
	for a in R.archives():
		var c:Dictionary=Evidence.dossier(a.id)
		check(c.get("clues",[]).size()==4 and c.get("answers",[]).size()==4,"four clues and memories "+a.id)
	for i in range(10):
		check(load("res://scripts/ui/pixel_assets.gd").cell("res://assets/pixel/customers.png",i,2,5)!=null,"portrait "+str(i))
	var old="user://food_alchemy_workshop_v21.json"
	var old_text=JSON.stringify({"version":21,"credits":120,"feedstock":24,"loan":0,"delivered":{},"active_order":"mapo","groups":[],"events":[],"undo_stack":[],"next_id":1,"selected":[],"device":"printer","completed":{},"recipes":{},"best":{"mapo":40},"attempts":{"mapo":2}})
	var f=FileAccess.open(old,FileAccess.WRITE)
	f.store_string(old_text)
	f.close()
	var scene=load("res://tests/fixtures/investigation_workshop.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	check(scene.model.active_order=="mapo" and scene.model.feedstock==24 and scene.attempts.mapo==2,"V21 migration")
	scene.open_notebook("hummus")
	check(scene.notebook_id.is_empty(),"locked dossier denied")
	scene.open_notebook("mapo")
	await process_frame
	await process_frame
	check(scene.notebook_id=="mapo" and scene.history("mapo").is_empty(),"notebook no invented historic records")
	check(scene.root.get_combined_minimum_size().x<=1332 and scene.root.get_combined_minimum_size().y<=800,"notebook layout "+str(scene.root.get_combined_minimum_size()))
	var q=scene.root.find_child("Question_0",true,false)
	check(q!=null,"question button")
	q.pressed.emit()
	check(scene.asked("mapo")==[0],"question actual unlock")
	scene.ask_customer("mapo",0)
	scene.ask_customer("mapo",3)
	scene.ask_customer("hummus",0)
	check(scene.asked("mapo").size()==2 and scene.asked("hummus").is_empty(),"no duplicate or locked clues")
	check(scene.model.feedstock==24 and scene.model.credits==120,"questions free")
	scene.close_notebook()
	make_mapo(scene,false,true)
	var sample:int=scene.selected[0]
	scene.try_dish()
	await process_frame
	await process_frame
	check(not scene.report.complete and scene.report.sensory["风味"]<100,"missing pepper taste")
	check("缺少舌尖的麻感。" in scene.report.findings,"indirect missing pepper note")
	check(scene.report.sensory["食材构成"]==100,"ingredients match")
	check(scene.history("mapo").size()==1 and int(scene.history("mapo")[0].number)==3,"experiment recorded after migrated count")
	check(not scene.history("mapo")[0].materials.has("salt"),"unselected inventory not recorded")
	check(scene.report_panel!=null and scene.confirmed_sample==sample,"report UI")
	var saved_record:Dictionary=scene.history("mapo")[0].duplicate(true)
	make_mapo(scene,true)
	scene.try_dish()
	await process_frame
	await process_frame
	check(scene.report.complete and scene.report.score==100 and scene.report.sensory.values().all(func(v):return v==100),"successful sensory report")
	check(scene.history("mapo").size()==2 and scene.history("mapo")[0]==saved_record,"immutable first attempt")
	scene.open_notebook("mapo")
	await process_frame
	await process_frame
	check(scene.compare_a==0 and scene.compare_b==1,"current comparison")
	var delta:Dictionary=Model.differences(scene.history("mapo")[0],scene.history("mapo")[1])
	check(delta.materials=={"pepper":1} and delta.score>0 and delta.first_changed==2,"actual material process changes")
	check(scene.root.get_combined_minimum_size().x<=1332 and scene.root.get_combined_minimum_size().y<=800,"comparison layout")
	scene.close_notebook()
	scene.deliver_selected()
	check(scene.model.credits==230 and scene.model.delivered.has("mapo") and scene.history("mapo").size()==2,"delivery no duplicate record")
	check(FileAccess.get_file_as_string(old)==old_text,"legacy save untouched")
	root.remove_child(scene)
	scene.queue_free()
	var restored=load("res://tests/fixtures/investigation_workshop.tscn").instantiate()
	root.add_child(restored)
	await process_frame
	check(restored.asked("mapo").size()==2 and restored.history("mapo").size()==2 and restored.model.delivered.has("mapo"),"persistent clues/history")
	var restored_delta:Dictionary=Model.differences(restored.history("mapo")[0],restored.history("mapo")[1])
	check(restored_delta==delta,"comparison after JSON reload")
	restored.open_notebook("mapo")
	await process_frame
	check(restored.notebook_id=="mapo","read delivered dossier")
	restored.close_notebook()
	restored.accept_order("dumpling")
	check(restored.asked("dumpling").is_empty() and restored.history("dumpling").is_empty(),"separate case notebooks")
	print("V22: 10 dossiers, 40 customer memories; migration, sensory, records, compare and UI failures: ",failures)
	quit(1 if failures else 0)
