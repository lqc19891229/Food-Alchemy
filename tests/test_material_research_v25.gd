extends "res://tests/test_refinement_v20.gd"
const M=preload("res://scripts/research/material_model.gd")
const MaterialData=preload("res://scripts/research/material_data.gd")
const Old=preload("res://scripts/research/structure_model.gd")
const Lab=preload("res://scripts/research/research_data.gd")
const V24="user://food_alchemy_workshop_v24.json"
const V25="user://food_alchemy_workshop_v25.json"

func solve(m,id:String)->bool:
	var p:Dictionary=m.research_projects[id]
	for doc in m.structure_catalog().hard_docs(p):
		if not m.knowledge.has(doc):m.receive_document(doc,"test")
	var coords:Array=Lab.coords(p.radius)
	var board:Array=m.project_board(id)
	var dirs:Array=m.orientations(id)
	var required:Array=[]
	for tok in p.tiles:
		for n in range(int(p.tiles[tok])-(1 if tok==p.core else 0)):required.append(tok)
	var attempts:int=1 if required.is_empty() else 12000
	for n in range(attempts):
		board.fill("")
		dirs.fill(0)
		board[0]=p.core
		var remaining:Array=required.duplicate()
		var filled:Array=[0]
		# Give special positional rules a chance, then expand with random connected cells.
		for rule in m.structure_catalog().rules(id):
			if rule[0] not in ["near","rim"]:continue
			var pool:Array=[]
			for i in range(1,coords.size()):
				var c:Vector2i=coords[i]
				var distance:int=maxi(absi(c.x),maxi(absi(c.y),absi(c.x+c.y)))
				if distance==(1 if rule[0]=="near" else p.radius) and board[i]=="":pool.append(i)
			pool.shuffle()
			for i in pool:
				if rule[1] not in remaining:break
				board[i]=rule[1]
				filled.append(i)
				remaining.erase(rule[1])
		remaining.shuffle()
		var slots:Array=[]
		for i in range(1,coords.size()):
			if board[i]=="":slots.append(i)
		slots.shuffle()
		# Prefer internally adjacent slots, but occasionally use all board positions.
		if n%4!=0:
			slots.sort_custom(func(i,j):
				var x:Vector2i=coords[i]
				var y:Vector2i=coords[j]
				return maxi(absi(x.x),maxi(absi(x.y),absi(x.x+x.y)))<maxi(absi(y.x),maxi(absi(y.y),absi(y.x+y.y))))
		for i in range(remaining.size()):board[slots[i]]=remaining[i]
		for rule in m.structure_catalog().rules(id):
			if rule[0]!="port":continue
			for i in m.slots_for(board,rule[1]):
				for d in range(6):
					var target_idx:int=coords.find(coords[i]+Lab.NEIGHBORS[d])
					if target_idx>=0 and board[target_idx]==rule[2]:
						dirs[i]=d
						break
		if m.evaluate_research(id).ok:
			return m.complete_research(id).ok
	return false

func run():
	seed(25)
	var m=M.new()
	check(m.research_projects.size()==10 and MaterialData.MODULES.size()==9,"10 food projects and exactly nine basics")
	for t in MaterialData.MODULES:check(m.available_token(t),"available "+t)
	for t in ["e:C","m:plant_protein","m:animal_protein","m:pigment","m:salt","t:muscle"]:
		check(not m.available_token(t) and not m.put_tile("f:rice",1,t),"retired token rejected "+t)
	check(not m.available_token("s:beef") and not m.unlocked("beef"),"species gate and locked print")
	check(not m.put_tile("f:beef",0,"s:beef"),"species required")
	check(m.print_batch(["beef"]).ok==false and m.feedstock==24,"locked print atomic")
	for id in m.research_projects:
		var p:Dictionary=m.research_projects[id]
		check(p.layer=="食材复原" and p.tiles.size()>1,"direct project "+id)
		for t in p.tiles:check(t==p.core or MaterialData.MODULES.has(t),"no legacy prerequisites")
		check(solve(m,id),"solvable "+id)
		check(m.unlocked(p.material),"unlocked "+p.material)
		check(not m.knowledge.has("engineering:"+p.material),"engineering hint optional")
	check(m.researched.size()==10 and m.feedstock==24 and m.credits==120,"all direct projects without cost")
	var old_blueprint:Dictionary=m.blueprints.beef.duplicate(true)
	check(m.complete_research("f:beef").ok and m.blueprints.beef==old_blueprint,"repeat no reward")
	# Wrong arrow is a spatial failure even with exact quantities.
	var slot:int=m.project_board("f:tomato").find("m:acid")
	var angle:int=m.orientations("f:tomato")[slot]
	var changed:bool=false
	for d in range(1,6):
		m.rotate_tile("f:tomato",slot,1)
		if not m.evaluate_research("f:tomato").ok:changed=true;break
	check(changed and m.evaluate_research("f:tomato").match==100,"spatial constraint remains meaningful")
	m.rotate_tile("f:tomato",slot,angle-int(m.orientations("f:tomato")[slot]))
	check(m.evaluate_research("f:tomato").ok,"orientation repaired")
	var reload=M.new()
	reload.load_sample_state(m.sample_state())
	reload.load_research_state(m.research_state())
	check(reload.evaluate_research("f:tomato").ok and reload.unlocked("beef"),"new boards and blueprints persisted")
	var routes:int=0
	for archive in R.archives():
		for v in archive.variants:
			var cook=M.new()
			cook.load_sample_state(m.sample_state())
			cook.reputation=10
			check(cook.accept(archive.id),"accept "+archive.id)
			for id in v.food+v.season:
				if not cook.unlocked(id):
					cook.receive_sample(id,"test","数字档案")
					cook.scan_sample(id)
			if route(cook,v):
				check(cook.evaluate_sample(archive,int(cook.groups[0].id)).complete,"recipe "+archive.id)
				check(cook.delivery(archive,int(cook.groups[0].id)).ok,"delivery "+archive.id)
				routes+=1
			else:check(false,"route "+archive.id)
	check(routes==28,"all cuisine routes")
	# Old save contains obsolete board layouts, but completed food and inventory survive.
	var legacy=Old.new()
	legacy.receive_document("species:beef","legacy")
	legacy.receive_document("engineering:beef","legacy")
	legacy.receive_sample("beef","legacy","冷冻标本")
	legacy.scan_sample("beef")
	legacy.receive_sample("salmon","legacy","冷冻标本")
	legacy.researched["m:water"]={"board":["e:O","e:H","e:H"]}
	legacy.researched["f:beef"]={"board":["s:beef","t:muscle"]}
	legacy.research_boards["f:beef"]=["s:beef","t:muscle","m:animal_protein"]
	var data={"version":24,"credits":91,"feedstock":21,"loan":0,"delivered":{},"active_order":"mapo","groups":[],"events":[],"undo_stack":[],"next_id":1,"selected":[],"device":"printer","completed":{},"recipes":{},"best":{},"attempts":{"mapo":1},"questions":{"mapo":[0]},"experiments":{},"sample_collection":legacy.sample_state(),"research":legacy.research_state()}
	var f=FileAccess.open(V24,FileAccess.WRITE)
	var original:String=JSON.stringify(data)
	f.store_string(original)
	f.close()
	var scene=load("res://tests/fixtures/material_workshop.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	check(scene.model.unlocked("beef") and scene.model.sample_pending("salmon") and scene.model.researched.has("f:beef") and scene.model.knowledge.has("engineering:beef"),"V24 migration")
	check(not scene.model.researched.has("m:water") and scene.model.project_board("f:beef").count("")==19 and scene.model.legacy_research.has("boards"),"legacy layouts archived, fresh puzzle")
	check(scene.model.credits==91 and scene.model.feedstock==21 and scene.model.active_order=="mapo" and FileAccess.get_file_as_string(V24)==original,"old save/economy intact")
	scene.open_lab()
	await process_frame
	await process_frame
	check(scene.research_id=="f:rice","default food project")
	check(scene.root.get_combined_minimum_size().x<=1332 and scene.root.get_combined_minimum_size().y<=800,"lab layout "+str(scene.root.get_combined_minimum_size()))
	var buttons=scene.root.find_children("Tile_*","Button",true,false)
	check(buttons.size()==10,"nine modules and current template")
	var tile=scene.root.find_child("Tile_m_protein",true,false)
	check(tile!=null and not tile.disabled and tile.text=="蛋白质","protein palette")
	if tile:tile.pressed.emit()
	scene.change_tile(1,"m:protein")
	check(scene.model.project_board("f:rice")[1]=="m:protein","place")
	scene.move_slot(1,2)
	scene.rotate_selected(1)
	check(scene.model.project_board("f:rice")[2]=="m:protein" and scene.model.orientations("f:rice")[2]==1,"move rotate")
	scene.undo_board()
	check(scene.model.orientations("f:rice")[2]==0,"undo")
	scene.redo_board()
	check(scene.model.orientations("f:rice")[2]==1,"redo")
	scene.on_module_search("纤维")
	check(not tile.visible and scene.root.find_child("Tile_m_fiber",true,false).visible,"search")
	scene.choose_project("f:beef")
	scene.switch_graph()
	await process_frame
	check(scene.root.get_combined_minimum_size().x<=1332,"flow layout")
	scene.switch_graph()
	scene.close_lab()
	scene.queue_free()
	await process_frame
	scene=load("res://tests/fixtures/material_workshop.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	check(scene.model.project_board("f:rice")[2]=="m:protein" and scene.model.orientations("f:rice")[2]==1 and scene.model.legacy_research.has("boards"),"V25 persistence")
	print("V25: ",m.researched.size()," direct food projects, ",routes," cuisine routes; failures: ",failures)
	quit(0 if failures==0 else 1)
