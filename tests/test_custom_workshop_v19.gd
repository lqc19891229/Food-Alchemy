extends SceneTree
const Model=preload("res://scripts/commissions/workshop_model.gd")
const Workflow=preload("res://scripts/cooking/workflow_data.gd")
const Missions=preload("res://scripts/commissions/workshop_data.gd")
var fails:int=0

func check(ok:bool,msg:String):
	if not ok:
		fails+=1
		push_error(msg)

func route(m,v:Dictionary):
	m.select_station(Workflow.PRINTER)
	check(m.print_batch(v.food+v.season).ok,"batch")
	var all:Array=v.food+v.season
	for chain in v.chains:
		for s in chain:
			if s.op==v.final and s.ids.size()==all.size():continue
			var exists:bool=false
			for e in m.events:
				if m.material_matches(e,s,v.optional):exists=true
			if exists:continue
			if s.op=="油炸" and "potato" in s.ids and "oil" in s.ids:
				m.select_station(Workflow.PRINTER)
				check(m.print_material("oil"),"extra oil")
			m.select_station(s.station)
			var remaining:Array=s.ids.duplicate()
			var ids:Array=[]
			for g in m.groups:
				var fits:bool=true
				for id in g.materials:
					if id not in remaining:fits=false
				if fits:
					ids.append(g.id)
					for id in g.materials:remaining.erase(id)
			check(remaining.is_empty(),"route ingredients")
			check(m.apply(s.op,ids).ok,"route step "+s.op)
	m.select_station(Workflow.COOK)
	check(m.apply(v.final,m.groups.map(func(g):return g.id)).ok,"route final")

func _initialize():
	call_deferred("run")

func run():
	var archives:Array=Workflow.archives()
	var m=Model.new()
	check(not m.available("pork") and m.available("mapo"),"initial unlocking")
	check(not m.print_material("tofu"),"no printing without order")
	check(not m.accept("pork"),"locked order")
	check(m.accept("mapo") and not m.accept("dumpling"),"single commission")
	var stock:int=m.feedstock
	check(not m.print_batch(["tofu","fake"]).ok and m.feedstock==stock,"invalid batch no charge")
	check(m.print_batch(["tofu","salt"]).ok and m.feedstock==stock-2,"batch costs")
	check(m.remove_group(m.groups.back().id) and m.feedstock==stock-2,"removal no refund")
	check(m.undo() and m.feedstock==stock-2,"undo removal")
	check(m.undo() and m.feedstock==stock,"undo print refund")
	check(m.print_material("egg"),"wrong material")
	check(not m.delivery(archives[0],m.groups[0].id).ok,"bad dish rejected")
	m.reset()
	check(m.feedstock==stock-1,"reset does not refund")
	check(m.buy_pack() and m.credits==90,"paid restock")
	var c:int=m.credits
	route(m,archives[0].variants[0])
	var sample:int=m.groups[0].id
	check(not m.delivery(archives[1],sample).ok,"wrong archive rejected")
	var r:Dictionary=m.delivery(archives[0],sample)
	check(r.ok and m.credits==c+110 and m.reputation==1,"successful delivery")
	check(m.active_order.is_empty() and m.groups.is_empty() and m.undo_stack.is_empty(),"delivery clears grouped stock")
	check(not m.delivery(archives[0],sample).ok and not m.accept("mapo"),"no duplicate payout")
	check(m.available("pork"),"next tier opens")
	m.credits=0
	m.feedstock=0
	check(m.emergency_pack() and m.loan==30 and m.feedstock==12,"emergency supply")
	check(not m.emergency_pack(),"no repeated full-stock loan")
	# Every archived dish is reachable and pays out; all ten can progress without routine sales.
	var campaign=Model.new()
	for a in archives:
		check(campaign.accept(a.id),"accept "+a.id)
		while campaign.feedstock<15:check(campaign.buy_pack(),"restock")
		route(campaign,a.variants[0])
		check(campaign.delivery(a,campaign.groups[0].id).ok,"deliver "+a.id)
	check(campaign.delivered.size()==10 and campaign.reputation==10,"campaign complete")
	# Migration from V18 and save/reload of active inventory and economy.
	var old_path="user://food_alchemy_culinary_v18.json"
	var old_text=JSON.stringify({"version":18,"completed":{"pork":true},"best":{"pork":100},"attempts":{"pork":1},"recipes":{},"index":0,"device":"cook"})
	var f=FileAccess.open(old_path,FileAccess.WRITE)
	f.store_string(old_text)
	f.close()
	var scene=load("res://tests/fixtures/custom_workshop.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	check(scene.in_workshop and scene.completed.has("pork") and scene.model.reputation==0,"migrate archive only")
	check(scene.root.get_combined_minimum_size().x<=1332 and scene.root.get_combined_minimum_size().y<=800,"shop layout")
	check(ResourceLoader.exists(scene.ROOM),"original workshop image import")
	var printer_hotspot=scene.root.find_child("食品打印机",true,false)
	check(printer_hotspot!=null and printer_hotspot.disabled,"hotspot disabled before commission")
	scene.accept_order("mapo")
	await process_frame
	await process_frame
	check(not scene.in_workshop and scene.model.active_order=="mapo","accept UI")
	check(scene.header_bar.size.y<=64 and scene.nav_bar.size.y<=65,"compact header")
	scene.commit_print(["tofu","salt"])
	var supply:int=scene.model.feedstock
	scene.open_workshop()
	await process_frame
	await process_frame
	var prep_hotspot=scene.root.find_child("备料机",true,false)
	check(prep_hotspot!=null and not prep_hotspot.disabled and prep_hotspot.size.x>50,"machine hotspot enabled and sized")
	prep_hotspot.pressed.emit()
	check(scene.device==Workflow.PREP and not scene.in_workshop,"scene hotspot opens station")
	scene.open_workshop()
	root.remove_child(scene)
	scene.queue_free()
	var scene2=load("res://tests/fixtures/custom_workshop.tscn").instantiate()
	root.add_child(scene2)
	await process_frame
	check(scene2.model.active_order=="mapo" and scene2.model.groups.size()==2 and scene2.model.feedstock==supply,"reload in-progress stock")
	scene2.switch_device(Workflow.PRINTER)
	scene2.undo_action()
	check(scene2.model.groups.is_empty() and scene2.model.feedstock==supply+2,"persist undo")
	route(scene2.model,scene2.archives[0].variants[0])
	scene2.switch_device(Workflow.COOK)
	scene2.selected=[int(scene2.model.groups[0].id)]
	scene2.try_dish()
	check(scene2.completed.has("mapo") and scene2.model.credits==120,"research does not pay")
	await process_frame
	check(scene2.delivery_button!=null and not scene2.delivery_button.disabled,"delivery button")
	check(scene2.root.get_combined_minimum_size().x<=1332 and scene2.root.get_combined_minimum_size().y<=800,"cook UI layout")
	scene2.deliver_selected()
	check(scene2.in_workshop and scene2.model.credits==230 and scene2.model.reputation==1,"UI delivery payout")
	check(FileAccess.get_file_as_string(old_path)==old_text,"legacy save unchanged")
	scene2.show_atlas()
	await process_frame
	check(scene2.viewing_atlas,"atlas UI")
	root.remove_child(scene2)
	scene2.queue_free()
	var scene3=load("res://tests/fixtures/custom_workshop.tscn").instantiate()
	root.add_child(scene3)
	await process_frame
	check(scene3.model.delivered.has("mapo") and scene3.model.credits==230 and scene3.model.reputation==1,"delivery persistent")
	print("V19: ten commissions + resource, delivery, save and UI checks; failures: ",fails)
	quit(1 if fails else 0)
