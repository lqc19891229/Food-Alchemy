extends "res://tests/test_refinement_v20.gd"
const Model24=preload("res://scripts/research/structure_model.gd")
const Model23=preload("res://scripts/research/research_model.gd")
const Lab=preload("res://scripts/research/research_data.gd")
const Space=preload("res://scripts/research/structure_data.gd")
const V23="user://food_alchemy_workshop_v23.json"
const V24="user://food_alchemy_workshop_v24.json"

# Test-only search. Randomly permute tokens over compact connected regions,
# satisfying ports by orientation. No answer generator exists in the player UI.
func solve(m,id:String)->bool:
	var p:Dictionary=m.research_projects[id]
	for doc in Space.hard_docs(p):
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
		for rule in Space.rules(id):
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
		for rule in Space.rules(id):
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
	seed(24)
	var m=Model24.new()
	check(m.research_projects.size()==30 and m.research_documents.size()==34,"retained scope and added optional engineering docs")
	check(not m.available_token("s:beef") and not m.available_token("t:muscle"),"locked species/modules")
	check(m.put_tile("m:water",0,"e:O") and m.put_tile("m:water",1,"e:H"),"place")
	check(m.rotate_tile("m:water",1) and m.orientations("m:water")[1]==1,"orientation")
	check(m.move_tile("m:water",1,2) and m.project_board("m:water")[2]=="e:H" and m.orientations("m:water")[2]==1,"drag move angle")
	check(m.undo_lab("m:water") and m.project_board("m:water")[1]=="e:H" and m.orientations("m:water")[1]==1,"undo move")
	check(m.redo_lab("m:water") and m.project_board("m:water")[2]=="e:H","redo move")
	check(m.clear_board("m:water") and m.undo_lab("m:water") and m.project_board("m:water")[2]=="e:H","clear undo atomic")
	check(m.put_tile("m:water",1,"e:H") and not m.can_redo("m:water"),"new edit clears redo")
	check(m.complete_research("m:water").ok,"water unlock")
	check(m.move_tile("m:water",0,2) and m.project_board("m:water")[0]=="e:H" and m.project_board("m:water")[2]=="e:O" and m.orientations("m:water")[0]==1,"occupied swap orientation")
	check(m.undo_lab("m:water") and m.project_board("m:water")[0]=="e:O" and m.orientations("m:water")[2]==1,"swap undo")
	var count:int=0
	for id in m.research_projects:
		check(solve(m,id),"spatially solvable "+id)
		if m.researched.has(id):count+=1
	check(count==30 and m.unlocked("beef") and m.unlocked("olive") and m.unlocked("pepper"),"30 projects and real blueprints")
	check(not m.knowledge.has("tissue") and not m.knowledge.has("profile:beef") and not m.knowledge.has("engineering:beef"),"optional hints not gates")
	check(m.knowledge.has("species:beef"),"mandatory identity collected")
	var old:Dictionary=m.blueprints.beef.duplicate(true)
	m.knowledge.erase("species:beef")
	var r:Dictionary=m.evaluate_research("f:beef")
	check(not r.ok and "species:beef" in r.documents,"missing species blocked")
	m.receive_document("species:beef","test")
	var acid_slot:int=m.project_board("f:apple").find("m:acid")
	var old_angle:int=m.orientations("f:apple")[acid_slot]
	var p:Dictionary=m.research_projects["f:apple"]
	var coords:Array=Lab.coords(p.radius)
	var bad_angle:int=-1
	for d in range(6):
		var j:int=coords.find(coords[acid_slot]+Lab.NEIGHBORS[d])
		if j<0 or m.project_board("f:apple")[j]!="t:fruit":bad_angle=d;break
	check(bad_angle>=0,"bad direction exists")
	m.orientations("f:apple")[acid_slot]=bad_angle
	r=m.evaluate_research("f:apple")
	check(r.match==100 and r.connected and not r.ok and r.issues.has(acid_slot) and r.issues[acid_slot].level==1 and not r.structure.ports[acid_slot].ok,"real port, per-cell feedback")
	m.rotate_tile("f:apple",acid_slot,old_angle-bad_angle)
	check(m.evaluate_research("f:apple").ok,"rotation fixes port")
	# Rice: force separate grain tiles with correct counts and old adjacency.
	var rb:Array=m.project_board("f:rice")
	var save:Array=rb.duplicate()
	var ring:Array=Lab.coords(1)
	rb.fill("")
	rb[0]="s:rice"
	rb[ring.find(Lab.NEIGHBORS[0])]="t:grain"
	rb[ring.find(Lab.NEIGHBORS[3])]="t:grain"
	rb[ring.find(Lab.NEIGHBORS[1])]="m:starch"
	rb[ring.find(Lab.NEIGHBORS[2])]="m:starch"
	rb[ring.find(Lab.NEIGHBORS[4])]="m:water"
	rb[ring.find(Lab.NEIGHBORS[5])]="m:fiber"
	r=m.evaluate_research("f:rice")
	check(r.match==100 and r.connected and r.pairs.is_empty() and not r.ok and not r.structure.failures.is_empty(),"spatial rule differs from old composition")
	for i in range(rb.size()):rb[i]=save[i]
	check(m.evaluate_research("f:rice").ok,"rice repaired")
	check(m.blueprints.beef==old and m.feedstock==24 and m.credits==120,"no economy changes; provenance retained")
	var routes:int=0
	for archive in R.archives():
		for v in archive.variants:
			var cook=Model24.new()
			cook.load_sample_state(m.sample_state())
			cook.load_research_state(m.research_state())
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
	check(routes==28,"all 28 routes")
	# Real V23 state, including an unfinished board and acquired sample.
	var legacy=Model23.new()
	legacy.put_tile("m:water",0,"e:O")
	legacy.put_tile("m:water",1,"e:H")
	legacy.put_tile("m:water",2,"e:H")
	legacy.complete_research("m:water")
	legacy.receive_sample("salmon","legacy","冷冻标本")
	legacy.receive_sample("beef","old origin","冷冻标本")
	legacy.scan_sample("beef")
	legacy.put_tile("m:sugar",0,"e:C")
	var data={"version":23,"credits":91,"feedstock":21,"loan":0,"delivered":{},"active_order":"mapo","groups":[],"events":[],"undo_stack":[],"next_id":1,"selected":[],"device":"printer","completed":{},"recipes":{},"best":{},"attempts":{"mapo":1},"questions":{"mapo":[0]},"experiments":{},"sample_collection":legacy.sample_state(),"research":legacy.research_state()}
	var f=FileAccess.open(V23,FileAccess.WRITE)
	var original:String=JSON.stringify(data)
	f.store_string(original)
	f.close()
	var scene=load("res://tests/fixtures/structure_workshop.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	check(scene.model.researched.has("m:water") and scene.model.unlocked("beef") and scene.model.sample_pending("salmon") and scene.model.project_board("m:sugar")[0]=="e:C" and scene.model.active_order=="mapo","V23 progress migrated")
	check(FileAccess.get_file_as_string(V23)==original and scene.model.credits==91 and scene.model.feedstock==21,"old save untouched")
	scene.open_lab()
	await process_frame
	scene.choose_project("m:sugar")
	await process_frame
	await process_frame
	check(scene.root.get_combined_minimum_size().x<=1332 and scene.root.get_combined_minimum_size().y<=800,"lab layout "+str(scene.root.get_combined_minimum_size()))
	var tile=scene.root.find_child("Tile_e_H",true,false)
	check(tile!=null and not tile.disabled,"palette")
	if tile:tile.pressed.emit()
	var evt=InputEventMouseButton.new()
	evt.button_index=MOUSE_BUTTON_LEFT
	evt.position=scene.hex_board.center_at(1)
	evt.pressed=true
	scene.hex_board._gui_input(evt)
	evt.pressed=false
	scene.hex_board._gui_input(evt)
	check(scene.model.project_board("m:sugar")[1]=="e:H","board click release")
	scene.hex_board._drop_data(scene.hex_board.center_at(2),{"research_move":1})
	check(scene.model.project_board("m:sugar")[2]=="e:H" and scene.model.project_board("m:sugar")[1]=="","board drag move")
	scene.rotate_selected(1)
	check(scene.model.orientations("m:sugar")[2]==1,"rotate UI")
	scene.copy_selected()
	scene.change_tile(3,scene.chosen_tile)
	check(scene.model.project_board("m:sugar")[3]=="e:H" and scene.model.orientations("m:sugar")[3]==1,"copy rotation")
	scene.undo_board()
	check(scene.model.project_board("m:sugar")[3]=="","undo UI")
	scene.redo_board()
	check(scene.model.project_board("m:sugar")[3]=="e:H","redo UI")
	scene.on_module_search("氧")
	check(not scene.root.find_child("Tile_e_H",true,false).visible and scene.root.find_child("Tile_e_O",true,false).visible,"search palette")
	scene.choose_project("f:beef")
	scene.switch_graph()
	await process_frame
	check(scene.root.get_combined_minimum_size().x<=1332 and scene.root.find_child("Graph_t_muscle",true,false)!=null,"dependency graph layout/node")
	var jump=scene.root.find_child("Graph_t_muscle",true,false)
	if jump:jump.pressed.emit()
	check(scene.research_id=="t:muscle" and not scene.dependency_open,"graph node navigates")
	scene.return_project()
	check(scene.research_id=="f:beef","return to goal")
	var doc=scene.root.find_child("Doc_engineering_beef",true,false)
	check(doc!=null,"optional engineering document button")
	if doc:doc.pressed.emit()
	check(scene.model.knowledge.has("engineering:beef"),"new hint source recorded")
	scene.close_lab()
	scene.queue_free()
	await process_frame
	scene=load("res://tests/fixtures/structure_workshop.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	check(scene.model.project_board("m:sugar")[2]=="e:H" and scene.model.orientations("m:sugar")[2]==1 and scene.model.knowledge.has("engineering:beef") and scene.model.sample_pending("salmon"),"V24 board angles & records persist")
	print("V24: ",count," research projects; ",routes," cuisine routes; spatial, document, editing, graph, UI and migration failures: ",failures)
	quit(0 if failures==0 else 1)
