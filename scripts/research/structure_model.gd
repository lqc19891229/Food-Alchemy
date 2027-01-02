extends "res://scripts/research/research_model.gd"
const Structure=preload("res://scripts/research/structure_data.gd")
var rotations:Dictionary={}
var history_back:Dictionary={}
var history_forward:Dictionary={}
const HISTORY_LIMIT=24

func _init():
	research_documents=structure_catalog().documents()

func structure_catalog():return Structure
func tile_label(token:String)->String:return Research.label(token)

func orientations(id:String)->Array:
	if not research_projects.has(id):return []
	if not rotations.has(id):
		var a:Array=[]
		a.resize(project_board(id).size())
		a.fill(0)
		rotations[id]=a
	return rotations[id]

func snapshot_lab(id:String)->Dictionary:
	return {"board":project_board(id).duplicate(),"angles":orientations(id).duplicate()}

func push_history(store:Dictionary,id:String,state:Dictionary):
	if not store.has(id):store[id]=[]
	store[id].append(state)
	if store[id].size()>HISTORY_LIMIT:store[id].pop_front()

func remember_edit(id:String):
	push_history(history_back,id,snapshot_lab(id))
	history_forward.erase(id)

func restore_edit(id:String,state:Dictionary):
	var b:Array=project_board(id)
	var a:Array=orientations(id)
	for i in range(b.size()):
		b[i]=state.board[i]
		a[i]=int(state.angles[i])

func put_tile(id:String,slot:int,token:String,angle:int=0)->bool:
	if not research_projects.has(id):return false
	var b:Array=project_board(id)
	if slot<0 or slot>=b.size():return false
	if token!="" and (not available_token(token) or not allowed_layer(research_projects[id].layer,token)):return false
	var a:Array=orientations(id)
	var normalized:int=posmod(angle,6) if token!="" else 0
	if b[slot]==token and a[slot]==normalized:return true
	remember_edit(id)
	b[slot]=token
	a[slot]=normalized
	return true

func rotate_tile(id:String,slot:int,delta:int=1)->bool:
	var b:Array=project_board(id)
	if slot<0 or slot>=b.size() or b[slot]=="":return false
	remember_edit(id)
	var a:Array=orientations(id)
	a[slot]=posmod(int(a[slot])+delta,6)
	return true

func move_tile(id:String,from:int,to:int)->bool:
	var b:Array=project_board(id)
	if from<0 or from>=b.size() or to<0 or to>=b.size() or from==to or b[from]=="":return false
	remember_edit(id)
	var a:Array=orientations(id)
	var token:String=b[to]
	var angle:int=int(a[to])
	b[to]=b[from]
	a[to]=a[from]
	b[from]=token
	a[from]=angle
	return true

func clear_board(id:String)->bool:
	var b:Array=project_board(id)
	if b.is_empty() or b.count("")==b.size():return false
	remember_edit(id)
	b.fill("")
	orientations(id).fill(0)
	return true

func can_undo(id:String)->bool:return not history_back.get(id,[]).is_empty()
func can_redo(id:String)->bool:return not history_forward.get(id,[]).is_empty()
func undo_lab(id:String)->bool:
	if not can_undo(id):return false
	push_history(history_forward,id,snapshot_lab(id))
	restore_edit(id,history_back[id].pop_back())
	return true
func redo_lab(id:String)->bool:
	if not can_redo(id):return false
	push_history(history_back,id,snapshot_lab(id))
	restore_edit(id,history_forward[id].pop_back())
	return true

func slots_for(b:Array,t:String)->Array:
	var out:Array=[]
	for i in range(b.size()):
		if b[i]==t:out.append(i)
	return out

func flood(coords:Array,allowed:Array,start:int)->Array:
	if start not in allowed:return []
	var seen:Array=[start]
	var queue:Array=[start]
	while not queue.is_empty():
		var i:int=queue.pop_front()
		for j in allowed:
			if j not in seen and adjacent(coords[i],coords[j]):
				seen.append(j)
				queue.append(j)
	return seen

func mark(issues:Dictionary,slot:int,severity:int,message:String):
	if not issues.has(slot):issues[slot]={"level":severity,"messages":[]}
	issues[slot].level=maxi(int(issues[slot].level),severity)
	if message not in issues[slot].messages:issues[slot].messages.append(message)

func spatial_diagnostics(id:String,issues:Dictionary)->Dictionary:
	var p:Dictionary=research_projects[id]
	var b:Array=project_board(id)
	var a:Array=orientations(id)
	var coords:Array=Research.coords(p.radius)
	var failures:Array=[]
	var port_slots:Dictionary={}
	var checked:int=0
	for rule in structure_catalog().rules(id):
		var first:Array=slots_for(b,rule[1])
		var bad:Array=[]
		var satisfied:bool=true
		match rule[0]:
			"cluster":
				if first.size()!=int(p.tiles[rule[1]]):satisfied=false
				if not first.is_empty():
					var linked:Array=flood(coords,first,first[0])
					if linked.size()!=first.size():
						satisfied=false
						bad=first
			"near","rim":
				if first.size()!=int(p.tiles[rule[1]]):satisfied=false
				for i in first:
					var v:Vector2i=coords[i]
					var distance:int=maxi(absi(v.x),maxi(absi(v.y),absi(v.x+v.y)))
					if distance!=(1 if rule[0]=="near" else int(p.radius)):bad.append(i)
			"interleave":
				var second:Array=slots_for(b,rule[2])
				if first.size()!=int(p.tiles[rule[1]]) or second.size()!=int(p.tiles[rule[2]]):satisfied=false
				for source_slot in first+second:
					var other:Array=second if source_slot in first else first
					if not other.any(func(j):return adjacent(coords[source_slot],coords[j])):bad.append(source_slot)
			"port":
				if first.size()!=int(p.tiles[rule[1]]):satisfied=false
				for i in first:
					var direction:int=int(a[i])
					var j:int=coords.find(coords[i]+Research.NEIGHBORS[direction])
					var valid:bool=j>=0 and b[j]==rule[2]
					port_slots[i]={"direction":direction,"target":j,"ok":valid}
					if not valid:bad.append(i)
		satisfied=satisfied and bad.is_empty()
		if satisfied:checked+=1
		else:
			var message:String=structure_catalog().description(rule)
			failures.append(message)
			for i in bad:mark(issues,i,1,message)
	return {"failures":failures,"passed":checked,"total":structure_catalog().rules(id).size(),"ports":port_slots}

func evaluate_research(id:String)->Dictionary:
	var r:Dictionary=super.evaluate_research(id)
	if not research_projects.has(id):return r
	var p:Dictionary=research_projects[id]
	var b:Array=project_board(id)
	var c:Array=Research.coords(p.radius)
	var issues:Dictionary={}
	var occupied:Array=[]
	var counts:Dictionary={}
	for i in range(b.size()):
		if b[i]=="":continue
		occupied.append(i)
		counts[b[i]]=int(counts.get(b[i],0))+1
		if counts[b[i]]>int(p.tiles.get(b[i],0)):mark(issues,i,2,"此模块超出目标配比或类型不符")
		if b[i] in r.locked:mark(issues,i,2,"模块尚未解锁或层级不匹配")
	if not r.core:mark(issues,0,2,"中央核心缺失或类型不匹配")
	var linked:Array=flood(c,occupied,0)
	for i in occupied:
		if i not in linked:mark(issues,i,2,"未与中央核心连通")
	for pair in r.pairs:
		for i in slots_for(b,pair[0])+slots_for(b,pair[1]):
			mark(issues,i,1,"缺少必要邻接："+tile_label(pair[0])+" / "+tile_label(pair[1]))
	var space:Dictionary=spatial_diagnostics(id,issues)
	# V24 clues are optional; a biological identity still requires its source record.
	r.documents=structure_catalog().hard_docs(p).filter(func(doc):return not knowledge.has(doc))
	r["optional_docs"]=structure_catalog().display_docs(p).filter(func(doc):return doc not in structure_catalog().hard_docs(p) and not knowledge.has(doc))
	r["structure"]=space
	r["issues"]=issues
	r["linked"]=linked
	r["ok"]=r.missing.is_empty() and r.excess.is_empty() and r.connected and r.core and r.pairs.is_empty() and r.documents.is_empty() and r.locked.is_empty() and space.failures.is_empty()
	r["structure_score"]=roundi(100.0*space.passed/maxi(1,space.total)) if space.total>0 else 100
	return r

func complete_research(id:String)->Dictionary:
	var already:bool=researched.has(id)
	var r:Dictionary=super.complete_research(id)
	if r.ok and not already:
		researched[id]["angles"]=orientations(id).duplicate()
		researched[id]["documents"]=structure_catalog().display_docs(research_projects[id]).filter(func(doc):return knowledge.has(doc))
	if not r.ok and research_projects.has(id):r.reason="研发未通过：检查核心、连接、组织规则与必要资料。"
	return r

func research_state()->Dictionary:
	var state:Dictionary=super.research_state()
	state["angles"]=rotations.duplicate(true)
	return state

func load_research_state(state:Dictionary):
	super.load_research_state(state)
	if state.get("angles") is Dictionary:
		for id in state.angles:
			if not research_projects.has(id) or not state.angles[id] is Array:continue
			var a:Array=orientations(id)
			var b:Array=project_board(id)
			for i in range(mini(a.size(),state.angles[id].size())):
				a[i]=posmod(int(state.angles[id][i]),6) if b[i]!="" else 0
