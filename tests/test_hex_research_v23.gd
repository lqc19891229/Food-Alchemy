extends "res://tests/test_refinement_v20.gd"
const ResearchModel=preload("res://scripts/research/research_model.gd")
const Lab=preload("res://scripts/research/research_data.gd")
const SavePath="user://food_alchemy_workshop_v23.json"

# Build a connected compact layout, then shuffle only token placement until
# spatial requirements pass. Used only by tests, never by the game UI.
func solve(m,id:String)->bool:
	var p:Dictionary=m.research_projects[id]
	for doc in p.docs:
		if not m.knowledge.has(doc):m.receive_document(doc,"test archive")
	var coords:Array=Lab.coords(p.radius)
	var required:Array=[]
	for token in p.tiles:
		for n in range(int(p.tiles[token])-(1 if token==p.core else 0)):
			required.append(token)
	var slots:Array=[]
	for i in range(1,coords.size()):slots.append(i)
	slots.sort_custom(func(a,b):
		var x:Vector2i=coords[a]
		var y:Vector2i=coords[b]
		return maxi(absi(x.x),maxi(absi(x.y),absi(x.x+x.y)))<maxi(absi(y.x),maxi(absi(y.y),absi(y.x+y.y))))
	for step in range(1500):
		required.shuffle()
		for i in range(coords.size()):m.put_tile(id,i,"")
		m.put_tile(id,0,p.core)
		for i in range(required.size()):m.put_tile(id,slots[i],required[i])
		if m.evaluate_research(id).ok:return m.complete_research(id).ok
	return false

func run():
	seed(23)
	var m=ResearchModel.new()
	check(Lab.ELEMENTS.size()==12 and Lab.coords(1).size()==7 and Lab.coords(2).size()==19,"element and board counts")
	check(m.research_projects.size()==30 and m.research_documents.size()==22,"project/document counts")
	check(not m.unlocked("beef") and not m.available_token("t:muscle") and not m.available_token("s:beef"),"locked progression")
	check(not m.put_tile("f:beef",0,"s:beef") and not m.put_tile("m:water",-1,"e:O"),"locked token and invalid slot")
	check(not m.put_tile("t:grain",0,"e:C"),"layer restrictions")
	check(m.put_tile("m:water",0,"e:O") and m.put_tile("m:water",1,"e:H"),"place two tiles")
	check(not m.complete_research("m:water").ok and not m.available_token("m:water"),"incorrect composition does not unlock")
	check(m.put_tile("m:water",2,"e:H") and m.complete_research("m:water").ok,"water research")
	check(m.complete_research("m:water").ok and m.researched.size()==1,"repeat no duplicate")
	check(m.receive_sample("beef","test relic","冷冻标本","old sample").ok,"pending sample before research")
	var count:int=0
	for id in m.research_projects:
		check(solve(m,id),"solvable project "+id)
		if m.researched.has(id):count+=1
	check(count==30 and m.unlocked("beef") and m.unlocked("olive") and m.unlocked("pepper"),"all projects completed")
	check(m.blueprints.beef.origin=="六边形食材研发" and not m.sample_pending("beef") and m.blueprints.beef.archived_sample.reference=="old sample","real blueprint and pending sample archived")
	check(m.blueprints.rice.origin=="基础打印库","existing provenance retained")
	check(m.credits==120 and m.feedstock==24 and m.groups.is_empty(),"research independent from economics and cooking")
	# Preserve quantities and connectivity but violate the oxygen adjacency requirement.
	var fiber:Array=m.project_board("m:fiber").duplicate()
	var ring:Array=Lab.coords(1)
	for j in range(ring.size()):m.put_tile("m:fiber",j,"")
	m.put_tile("m:fiber",0,"e:C")
	for k in [0,2,4]:m.put_tile("m:fiber",ring.find(Lab.NEIGHBORS[k]),"e:O")
	m.put_tile("m:fiber",ring.find(Lab.NEIGHBORS[1]),"e:C")
	m.put_tile("m:fiber",ring.find(Lab.NEIGHBORS[3]),"e:H")
	var wrong:Dictionary=m.evaluate_research("m:fiber")
	check(wrong.match==100 and wrong.connected and not wrong.pairs.is_empty() and not wrong.ok,"same composition no required adjacency")
	for j in range(fiber.size()):m.put_tile("m:fiber",j,fiber[j])
	m.knowledge.erase("tissue")
	check(not m.evaluate_research("t:grain").ok,"missing document blocks correct board")
	m.receive_document("tissue","test archive")
	# Prove species and spatial validation matter, not merely tile counts.
	var b:Array=m.project_board("f:beef").duplicate()
	var i:int=b.find("m:lipid")
	m.put_tile("f:beef",0,"s:chicken")
	check(not m.evaluate_research("f:beef").ok,"wrong species rejected")
	m.put_tile("f:beef",0,"s:beef")
	m.put_tile("f:beef",i,"")
	check(not m.evaluate_research("f:beef").ok,"missing tile rejected")
	m.put_tile("f:beef",i,"m:lipid")
	check(m.evaluate_research("f:beef").ok,"repair")
	# Same counts but disconnected board; place two neighbors at outer edge in 19-grid.
	var p:Dictionary=m.research_projects["f:olive"]
	var old_board:Array=m.project_board(p.id).duplicate()
	for j in range(old_board.size()):m.put_tile(p.id,j,"")
	var co:Array=Lab.coords(2)
	var occupied:Array=[]
	for j in range(co.size()):
		if j==0 or not (co[j]-Vector2i.ZERO in Lab.NEIGHBORS):occupied.append(j)
	# center plus all 12 outer cells = exact count for olive; ring disconnected from core
	var outside:Array=[]
	for token in p.tiles:
		for n in range(p.tiles[token]-(1 if token==p.core else 0)):outside.append(token)
	m.put_tile(p.id,0,p.core)
	for j in range(outside.size()):m.put_tile(p.id,occupied[j+1],outside[j])
	var detached:Dictionary=m.evaluate_research(p.id)
	check(detached.match==100 and not detached.connected and not detached.ok,"same composition disconnected")
	for j in range(old_board.size()):m.put_tile(p.id,j,old_board[j])
	# Validate all 28 cuisine routes with research-derived blueprints where applicable,
	# scan remaining ingredients through the independent sample path.
	var routes:int=0
	for a in R.archives():
		for v in a.variants:
			var cook=ResearchModel.new()
			cook.load_sample_state(m.sample_state())
			cook.load_research_state(m.research_state())
			cook.reputation=10
			check(cook.accept(a.id),"accept "+a.id)
			for id in v.food+v.season:
				if not cook.unlocked(id):
					cook.receive_sample(id,"test","数字档案")
					cook.scan_sample(id)
			if route(cook,v):
				check(cook.evaluate_sample(a,int(cook.groups[0].id)).complete,"recipe "+a.id)
				check(cook.delivery(a,int(cook.groups[0].id)).ok,"delivery "+a.id)
				routes+=1
			else:check(false,"route "+a.id)
	check(routes==28,"all 28 routes")
	# Existing V23 save data without research is intentionally compatible.
	var f=FileAccess.open(SavePath,FileAccess.WRITE)
	f.store_string(JSON.stringify({"version":23,"credits":99,"feedstock":20,"loan":0,"delivered":{},"active_order":"","completed":{},"best":{},"attempts":{},"recipes":{},"questions":{},"experiments":{},"sample_collection":{"blueprints":{"salmon":{"origin":"old sample","form":"冷冻标本","sample":"S-014"}},"pending_samples":{"pepper":{"code":"S-047","source":"old archive","form":"古生物遗存"}}}}))
	f.close()
	var scene=load("res://tests/fixtures/sample_workshop.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	check(scene.model.unlocked("salmon") and scene.model.sample_pending("pepper") and scene.model.credits==99 and scene.model.researched.is_empty(),"previous V23 save preserved")
	scene.open_lab()
	await process_frame
	await process_frame
	check(scene.root.get_combined_minimum_size().x<=1332 and scene.root.get_combined_minimum_size().y<=800,"lab layout "+str(scene.root.get_combined_minimum_size()))
	check(scene.hex_board.coordinates.size()==7 and scene.hex_board.hit(scene.hex_board.center_at(0))==0,"actual hex board center hit")
	var oxygen=scene.root.find_child("Tile_e_O",true,false)
	check(oxygen!=null and not oxygen.disabled,"oxygen UI")
	if oxygen:oxygen.pressed.emit()
	var evt=InputEventMouseButton.new()
	evt.button_index=MOUSE_BUTTON_LEFT
	evt.pressed=true
	evt.position=scene.hex_board.center_at(0)
	scene.hex_board._gui_input(evt)
	check(scene.model.project_board("m:water")[0]=="e:O","actual board input")
	check(scene.hex_board._can_drop_data(scene.hex_board.center_at(1),{"research_tile":"e:H"}),"drag target")
	scene.hex_board._drop_data(scene.hex_board.center_at(1),{"research_tile":"e:H"})
	scene.hex_board._drop_data(scene.hex_board.center_at(2),{"research_tile":"e:H"})
	var validate=scene.root.find_child("ValidateResearch",true,false)
	check(validate!=null,"validate button")
	if validate:validate.pressed.emit()
	check(scene.model.researched.has("m:water"),"UI research unlock")
	scene.choose_project("f:beef")
	await process_frame
	check(scene.hex_board.coordinates.size()==19,"19 cell board")
	var document=scene.root.find_child("Doc_species_beef",true,false)
	check(document!=null,"document intake")
	if document:document.pressed.emit()
	check(scene.model.knowledge.has("species:beef"),"document collected")
	scene.select_tile("s:beef")
	scene.change_tile(0,"s:beef")
	check(scene.model.project_board("f:beef")[0]=="s:beef","unlocked species UI")
	scene.close_lab()
	scene.queue_free()
	await process_frame
	scene=load("res://tests/fixtures/sample_workshop.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	check(scene.model.researched.has("m:water") and scene.model.knowledge.has("species:beef") and scene.model.project_board("f:beef")[0]=="s:beef","saved unfinished research")
	check(scene.model.unlocked("salmon") and scene.model.sample_pending("pepper"),"saved scans unaffected")
	scene.model.load_research_state(m.research_state())
	scene.model.load_sample_state(m.sample_state())
	scene.save_state()
	check(scene.model.unlocked("beef"),"research merge retained blueprints")
	print("V23 hex: ",count," projects, ",routes," restoration routes, failures: ",failures)
	quit(0 if failures==0 else 1)
