extends "res://tests/test_refinement_v20.gd"
const SampleModel=preload("res://scripts/research/sample_model.gd")
const Samples=preload("res://scripts/research/sample_data.gd")
const Catalog=preload("res://scripts/core/culinary_data.gd")
const SavePath="user://food_alchemy_workshop_v23.json"
const OldPath="user://food_alchemy_workshop_v22.json"

func unlock_for_test(m,id:String):
	if m.unlocked(id):return
	var hint:Dictionary=Samples.suggested(id)
	check(m.receive_sample(id,hint.source,hint.form,"test").ok,"receive "+id)
	check(m.scan_sample(id).ok,"scan "+id)

func run():
	var m=SampleModel.new()
	check(m.blueprints.size()==Samples.STARTER.size() and not m.unlocked("番茄"),"initial catalog")
	check(m.accept("mapo"),"accept")
	var initial:int=m.feedstock
	check(not m.print_batch(["rice","pepper"]).ok and m.feedstock==initial and m.groups.is_empty() and m.undo_stack.is_empty(),"atomic locked batch")
	check(not m.receive_sample("not_real","source",Samples.FORMS[0]).ok,"invalid sample")
	check(not m.scan_sample("pepper").ok,"cannot scan without sample")
	check(not m.print_material("pepper") and m.feedstock==initial,"legacy print entry point guarded")
	check(m.receive_sample("pepper","古地球遗址","古生物遗存","mission-1").ok,"reward adapter")
	check(not m.receive_sample("pepper","other","数字档案").ok and not m.print_batch(["pepper"]).ok,"pending not printable; duplicate prevented")
	check(m.scan_sample("pepper").ok and m.unlocked("pepper") and m.pending_samples.is_empty(),"scan unlock")
	check(not m.scan_sample("pepper").ok and not m.receive_sample("pepper","other","数字档案").ok,"no repeated unlock")
	check(m.print_batch(["花生油","pepper"]).ok and m.feedstock==initial-2,"alias and scanned printing")
	check(m.undo() and m.feedstock==initial and m.unlocked("pepper"),"cooking undo cannot retract blueprints")
	m.abandon()
	check(m.unlocked("pepper") and m.blueprints.pepper.reference=="mission-1","progress independent from commission")
	var routes:int=0
	for a in R.archives():
		for v in a.variants:
			m=SampleModel.new()
			m.reputation=10
			check(m.accept(a.id),"accept "+a.id)
			for id in v.food+v.season:unlock_for_test(m,id)
			if route(m,v):
				check(m.evaluate_sample(a,int(m.groups[0].id)).complete,"restoration after scan "+a.id)
				check(m.delivery(a,int(m.groups[0].id)).ok,"delivery "+a.id)
				routes+=1
			else:check(false,"route "+a.id)
	check(routes==28,"all 28 recipes")
	# Fresh UI: sample intake and scanning work even without active order, then printer blocks locked cards.
	var scene=load("res://tests/fixtures/sample_workshop.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.open_samples("intake")
	await process_frame
	var b=scene.root.find_child("Intake_pepper",true,false)
	check(b!=null,"temporary intake action")
	if b:b.pressed.emit()
	check(scene.model.sample_pending("pepper"),"actual intake")
	scene.open_samples("scan")
	await process_frame
	var scan=scene.root.find_child("Scan_pepper",true,false)
	check(scan!=null,"scan button")
	if scan:scan.pressed.emit()
	check(scene.model.unlocked("pepper") and scene.model.active_order.is_empty(),"scan without commission")
	scene.open_samples("catalog")
	await process_frame
	await process_frame
	check(scene.root.get_combined_minimum_size().x<=1332 and scene.root.get_combined_minimum_size().y<=800,"catalog layout "+str(scene.root.get_combined_minimum_size()))
	scene.close_samples()
	await process_frame
	check(scene.root.get_combined_minimum_size().x<=1332 and scene.root.get_combined_minimum_size().y<=800,"shop layout "+str(scene.root.get_combined_minimum_size()))
	scene.accept_order("mapo")
	await process_frame
	check(scene.root.get_combined_minimum_size().x<=1332 and scene.root.get_combined_minimum_size().y<=800,"printer layout "+str(scene.root.get_combined_minimum_size()))
	var locked=scene.root.find_child("Ingredient_mince",true,false)
	var printed=scene.root.find_child("Ingredient_pepper",true,false)
	check(locked!=null and locked.disabled and printed!=null and not printed.disabled,"locked/unlocked print cards")
	scene.commit_print(["pepper"])
	check(scene.model.counts()=={"pepper":1},"print actual scanned ingredient")
	scene.receive_exploration_sample("salmon","回收探测器","冷冻标本","adapter")
	check(scene.model.sample_pending("salmon"),"external reward during active order")
	check(scene.model.counts()=={"pepper":1},"reward leaves cooking inventory untouched")
	scene.queue_free()
	await process_frame
	scene=load("res://tests/fixtures/sample_workshop.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	check(scene.model.unlocked("pepper") and scene.model.sample_pending("salmon") and scene.model.active_order=="mapo" and scene.model.counts()=={"pepper":1},"reload samples and cooking")
	scene.scan_material("salmon")
	check(scene.model.unlocked("salmon") and scene.model.blueprints.salmon.origin=="回收探测器","provenance persists")
	scene.queue_free()
	await process_frame
	DirAccess.remove_absolute(SavePath)
	var old={"version":22,"credits":91,"feedstock":21,"loan":0,"delivered":{},"active_order":"mapo","groups":[{"id":1,"materials":{"beef":1},"op":"未加工","name":"牛肉","station":"printer","history":[]}],"events":[],"undo_stack":[],"next_id":2,"selected":[1],"device":"printer","completed":{},"recipes":{},"best":{},"attempts":{"mapo":1},"questions":{"mapo":[0]},"experiments":{"mapo":[{"materials":{"mince":1,"paste":1}}]}}
	var f=FileAccess.open(OldPath,FileAccess.WRITE)
	var original:String=JSON.stringify(old)
	f.store_string(original)
	f.close()
	scene=load("res://tests/fixtures/sample_workshop.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	check(scene.model.unlocked("beef") and scene.model.unlocked("mince") and scene.model.unlocked("paste"),"used materials migration")
	check(not scene.model.unlocked("salmon") and scene.model.credits==91 and scene.model.feedstock==21 and scene.model.counts()=={"beef":1} and scene.asked("mapo").size()==1 and int(scene.asked("mapo")[0])==0,"old history and balances preserved")
	check(FileAccess.get_file_as_string(OldPath)==original,"V22 save untouched")
	print("V23: 56 catalog ingredients, ",routes," restoration routes; samples, scan, persistence, migration and UI failures: ",failures)
	quit(0 if failures==0 else 1)
