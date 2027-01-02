extends SceneTree
const Model=preload("res://scripts/cooking/refinement_model.gd")
const R=preload("res://scripts/cooking/refinement_data.gd")
const W=preload("res://scripts/cooking/workflow_data.gd")
var failures:int=0

func check(ok:bool,msg:String):
	if not ok:
		failures+=1
		push_error(msg)

func key(s:Dictionary)->String:
	var ids:Array=s.ids.duplicate()
	ids.sort()
	return str([s.station,s.op,ids])

func route(m,v:Dictionary,replace_oil:bool=false)->bool:
	var steps:Dictionary={}
	var deps:Dictionary={}
	for chain in v.chains:
		var prev:String=""
		for s in chain:
			var k:String=key(s)
			steps[k]=s
			if not deps.has(k):deps[k]=[]
			if not prev.is_empty() and prev not in deps[k]:deps[k].append(prev)
			prev=k
	var ids:Array=v.food+v.season
	for id in v.get("quantity_min",{}):
		while ids.count(id)<int(v.quantity_min[id]):ids.append(id)
	if replace_oil:
		# V20 permits mixing ordinary and olive oil across independent portions.
		var i:int=ids.find(R.canonical("oil"))
		if i>=0:ids[i]=R.canonical("olive")
	m.select_station(W.PRINTER)
	if not m.print_batch(ids).ok:return false
	var done:Dictionary={}
	for attempt in range(steps.size()+1):
		var progress:bool=false
		for k in steps:
			if done.has(k):continue
			var ready:bool=true
			for prev in deps[k]:
				if not done.has(prev):ready=false
			if not ready:continue
			var s:Dictionary=steps[k]
			var remaining:Array=s.ids.duplicate()
			var selected:Array=[]
			for g in m.groups:
				var material_roles:Dictionary=m.role_counts(g.materials,v)
				var fits:bool=true
				for id in material_roles:
					if id not in remaining:fits=false
				if fits:
					selected.append(g.id)
					for id in material_roles:remaining.erase(id)
			# Final assembly must include both separately fried oil portions.
			if s.op==v.final and s.ids.size()==v.food.size()+v.season.size():
				selected=m.groups.map(func(g):return g.id)
				remaining.clear()
				var actual:Dictionary=m.role_counts(m.counts(),v)
				for id in s.ids:
					if not actual.has(id):remaining.append(id)
			if not remaining.is_empty():continue
			m.select_station(s.station)
			var result:Dictionary=m.apply(s.op,selected)
			if not result.ok:
				push_error(str(s)+" "+str(result.reason))
				return false
			done[k]=true
			progress=true
		if done.size()==steps.size():return true
		if not progress:break
	push_error("unresolved route "+str(v)+" remaining "+str(m.groups))
	return false

func _initialize():
	call_deferred("run")

func run():
	var archives:Array=R.archives()
	var total:int=0
	var sensory_routes:int=0
	for a in archives:
		for v in a.variants:
			var m=Model.new()
			m.reputation=10
			check(m.accept(a.id),"accept "+a.id)
			if not route(m,v):
				check(false,"route failed "+a.id)
				continue
			var r:Dictionary=m.evaluate_sample(a,int(m.groups[0].id))
			check(r.complete and r.score==100,"perfect "+a.id+" "+str(r))
			check(m.delivery(a,int(m.groups[0].id)).ok,"deliver "+a.id)
			total+=1
			var sensory_model=load("res://scripts/commissions/investigation_model.gd").new()
			sensory_model.reputation=10
			check(sensory_model.accept(a.id),"V22 accept "+a.id)
			if route(sensory_model,v):
				var sr:Dictionary=sensory_model.evaluate_sample(a,int(sensory_model.groups[0].id))
				check(sr.complete and sr.score==100 and sr.sensory.values().all(func(value):return value==100),"V22 route and report "+a.id)
				sensory_routes+=1
			else:check(false,"V22 route "+a.id)
	check(sensory_routes==28,"all V22 sensory routes")
	# The same actual substitution is accepted in cooking oil roles, but not
	# when the archive specifically calls for olive oil.
	var mapo:Dictionary=archives[0]
	var m=Model.new()
	m.accept("mapo")
	check(route(m,mapo.variants[0],true),"olive for cooking")
	var sample:int=m.groups[0].id
	var result:Dictionary=m.evaluate_sample(mapo,sample)
	check(result.complete and m.sample_recipe(sample).materials.has("olive") and not m.sample_recipe(sample).materials.has("oil"),"substitution preserves actual recipe")
	m=Model.new()
	m.reputation=10
	m.accept("fish_chips")
	check(route(m,archives[7].variants[0],true),"mixed oils split frying")
	check(m.evaluate_sample(archives[7],m.groups[0].id).complete,"mixed oils count as role with two portions")
	var hummus:Dictionary=archives[5]
	m=Model.new()
	m.reputation=10
	m.accept("hummus")
	var wrong:Dictionary=hummus.variants[0].duplicate(true)
	wrong.season[0]="oil"
	for chain in wrong.chains:
		for s in chain:
			s.ids=R.replace_ids(s.ids,"olive",["oil"])
	check(route(m,wrong),"ordinary oil hummus experiment")
	check(not m.evaluate_sample(hummus,m.groups[0].id).complete,"signature oil cannot be substituted")
	m=Model.new()
	m.accept("mapo")
	var stock:int=m.feedstock
	check(m.print_batch(["花生油","海盐","白砂糖","tofu"]).ok,"merged aliases")
	check(m.counts()=={"oil":1,"salt":1,"sugar":1,"tofu":1} and m.feedstock==stock-4,"canonical raw stock and cost")
	check(R.matches_search("oil","豆油") and not R.matches_search("olive","豆油"),"alias search")
	m.select_station(W.PREP)
	var oil_id:int=m.groups[0].id
	check(not m.apply("切片",[oil_id]).ok and m.events.is_empty(),"invalid cutting no mutation")
	var tofu_id:int=m.groups.back().id
	check(m.apply("切丁",[tofu_id]).ok,"valid cut")
	m.select_station(W.COOK)
	check(not m.apply("油炸",[m.groups.back().id]).ok,"missing fat blocked")
	# Wrong order and unnecessary core transformations never count as correct.
	m=Model.new()
	m.accept("mapo")
	check(route(m,mapo.variants[0]),"mapo for provenance")
	var g:Dictionary=m.groups[0]
	var report:Dictionary=m.evaluate_sample(mapo,g.id)
	check(report.complete,"baseline")
	m.apply("炖煮",[g.id])
	check(not m.evaluate_sample(mapo,m.groups[0].id).complete,"duplicate cooking not valid")
	m.undo()
	check(m.apply("装盘",[g.id]).ok and m.evaluate_sample(mapo,m.groups[0].id).complete,"optional plating")
	# Deliberately sever actual provenance without changing chronology or materials.
	m.undo()
	var last:Dictionary=m.events.back()
	var saved:Array=last.inputs.duplicate()
	last.inputs=[]
	check(not m.evaluate_sample(mapo,g.id).complete,"chronology alone is insufficient")
	last.inputs=saved
	check(m.evaluate_sample(mapo,g.id).complete,"restored ancestry")
	# A plausible optional core cut is tolerated, while repeated oil quantities are not.
	var taco:Dictionary=archives[6]
	var aux:Dictionary=taco.variants[0].duplicate(true)
	aux.chains.push_front([R.step("切碎",["onion"],W.PREP)])
	m=Model.new()
	m.reputation=10
	m.accept("taco")
	check(route(m,aux) and m.evaluate_sample(taco,m.groups[0].id).complete,"optional chopped onion accepted")
	m=Model.new()
	m.accept("mapo")
	check(route(m,mapo.variants[0]),"stock separation")
	var dish_id:int=m.groups[0].id
	m.select_station(W.PRINTER)
	m.print_batch(["oil","salt"])
	check(m.evaluate_sample(mapo,dish_id).complete,"unselected stock ignored")
	m.select_station(W.COOK)
	check(m.apply("炖煮",m.groups.map(func(x):return x.id)).ok and not m.evaluate_sample(mapo,m.groups[0].id).complete,"excess oil and repeated cooking rejected")
	# V19 save migration copies economy and unfinished raw stock without overwriting old save.
	var old_path="user://food_alchemy_workshop_v19.json"
	var old_text=JSON.stringify({"version":19,"credits":80,"feedstock":15,"loan":30,"delivered":{},"active_order":"mapo","groups":[{"id":1,"materials":{"tofu":1},"op":"未加工","name":"豆腐","station":"printer","history":[]}],"events":[],"undo_stack":[],"next_id":2,"selected":[1],"device":"printer","completed":{},"recipes":{},"best":{},"attempts":{}})
	var f=FileAccess.open(old_path,FileAccess.WRITE)
	f.store_string(old_text)
	f.close()
	var scene=load("res://tests/fixtures/refined_workshop.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	check(scene.model.credits==80 and scene.model.feedstock==15 and scene.model.loan==30 and scene.model.active_order=="mapo","V19 migration")
	scene.switch_device(W.PRINTER)
	scene.query="花生油"
	scene.refresh_materials()
	var checks=scene.materials_list.find_children("*","CheckBox",true,false)
	check(checks.size()==1 and checks[0].text.begins_with("食用油"),"printer alias UI")
	for station in W.STATIONS:
		scene.switch_device(station)
		await process_frame
		await process_frame
		check(scene.root.get_combined_minimum_size().x<=1332 and scene.root.get_combined_minimum_size().y<=800,"layout "+station)
	scene.switch_device(W.PREP)
	check(not scene.controls["切丁"].disabled and scene.controls["揉面"].disabled,"contextual operation availability")
	scene.perform("切丁")
	check(scene.model.groups[0].name=="豆腐丁","UI prep")
	scene.open_workshop()
	root.remove_child(scene)
	scene.queue_free()
	var scene2=load("res://tests/fixtures/refined_workshop.tscn").instantiate()
	root.add_child(scene2)
	await process_frame
	check(scene2.model.groups[0].name=="豆腐丁" and scene2.model.feedstock==15,"V20 resume")
	check(FileAccess.get_file_as_string(old_path)==old_text,"V19 save untouched")
	print("V20 refined routes: ",total,"; failures: ",failures,"; material count: ",R.Base.CATALOG.size())
	quit(1 if failures else 0)
