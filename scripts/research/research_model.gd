extends "res://scripts/research/sample_model.gd"
const Research=preload("res://scripts/research/research_data.gd")
var research_projects:Dictionary=Research.projects()
var research_documents:Dictionary=Research.documents()
var knowledge:Dictionary={"chem":"工坊预装教材"}
var researched:Dictionary={}
var research_boards:Dictionary={}

func receive_document(id:String,source:String)->bool:
	if not research_documents.has(id) or knowledge.has(id) or source.strip_edges().is_empty():return false
	knowledge[id]=source
	return true

func available_token(token:String)->bool:
	if Research.ELEMENTS.has(token):return true
	if token.begins_with("s:"):return knowledge.has("species:"+token.trim_prefix("s:"))
	return (token.begins_with("m:") or token.begins_with("t:")) and researched.has(token)

func project_board(id:String)->Array:
	if not research_projects.has(id):return []
	var n:int=Research.coords(research_projects[id].radius).size()
	if not research_boards.has(id):
		var b:Array=[]
		b.resize(n)
		b.fill("")
		research_boards[id]=b
	return research_boards[id]

func put_tile(id:String,slot:int,token:String)->bool:
	var p:Dictionary=research_projects.get(id,{})
	if p.is_empty():return false
	var b:Array=project_board(id)
	if slot<0 or slot>=b.size():return false
	if not token.is_empty() and (not available_token(token) or not allowed_layer(p.layer,token)):return false
	b[slot]=token
	return true

func allowed_layer(layer:String,token:String)->bool:
	if layer=="化学工程":return Research.ELEMENTS.has(token)
	if layer=="生物工程":return token.begins_with("m:")
	return token.begins_with("m:") or token.begins_with("t:") or token.begins_with("s:")

func adjacent(a:Vector2i,b:Vector2i)->bool:
	return b-a in Research.NEIGHBORS

func evaluate_research(id:String)->Dictionary:
	var p:Dictionary=research_projects.get(id,{})
	if p.is_empty():return {"ok":false,"reason":"未知研发目标"}
	var b:Array=project_board(id)
	var coordinates:Array=Research.coords(p.radius)
	var counts:Dictionary={}
	var missing_docs:Array=[]
	var missing:Array=[]
	var excess:Array=[]
	var wrong_pairs:Array=[]
	var locked:Array=[]
	for doc in p.docs:
		if not knowledge.has(doc):missing_docs.append(doc)
	for token in b:
		if token=="":continue
		counts[token]=int(counts.get(token,0))+1
		if (not available_token(token) or not allowed_layer(p.layer,token)) and token not in locked:locked.append(token)
	var matched:int=0
	var total:int=0
	for token in p.tiles:
		var need:int=int(p.tiles[token])
		total+=need
		matched+=mini(need,int(counts.get(token,0)))
		if int(counts.get(token,0))<need:missing.append(token)
	for token in counts:
		if counts[token]>int(p.tiles.get(token,0)):excess.append(token)
	var seen:Dictionary={}
	var queue:Array=[]
	if b[0]!="":
		seen[0]=true
		queue.append(0)
	while not queue.is_empty():
		var i:int=queue.pop_front()
		for j in range(b.size()):
			if b[j]!="" and not seen.has(j) and adjacent(coordinates[i],coordinates[j]):
				seen[j]=true
				queue.append(j)
	var occupied:int=b.size()-b.count("")
	var connected:bool=occupied>0 and seen.size()==occupied
	for pair in p.pairs:
		var found:bool=false
		for i in range(b.size()):
			if b[i]!=pair[0]:continue
			for j in range(b.size()):
				if b[j]==pair[1] and adjacent(coordinates[i],coordinates[j]):found=true
		if not found:wrong_pairs.append(pair)
	var core_ok:bool=b[0]==p.core
	var valid:bool=missing.is_empty() and excess.is_empty() and connected and core_ok and wrong_pairs.is_empty() and missing_docs.is_empty() and locked.is_empty()
	return {"ok":valid,"match":roundi(float(matched)*100/maxi(1,total)),"core":core_ok,"connected":connected,"missing":missing,"excess":excess,"pairs":wrong_pairs,"documents":missing_docs,"locked":locked}

func complete_research(id:String)->Dictionary:
	var result:Dictionary=evaluate_research(id)
	if not result.ok:
		result["reason"]="研发未通过：请检查资料、成分、核心与组织连接。"
		return result
	if researched.has(id):
		result["reason"]="已完成的研发，可再次验证但不会重复解锁。"
		return result
	var p:Dictionary=research_projects[id]
	researched[id]={"board":project_board(id).duplicate(),"documents":p.docs.duplicate()}
	if p.layer=="食材复原" and not unlocked(p.material):
		var old:Dictionary=pending_samples.get(p.material,{})
		blueprints[p.material]={"origin":"六边形食材研发","form":"工程蓝图","sample":old.get("code",""),"reference":id,"archived_sample":old.duplicate(true)}
		pending_samples.erase(p.material)
	result["reason"]="研发成功："+p.title+(" · 食材蓝图可永久打印" if p.layer=="食材复原" else " · 模块已解锁，可重复使用")
	return result

func research_state()->Dictionary:
	return {"knowledge":knowledge.duplicate(true),"completed":researched.duplicate(true),"boards":research_boards.duplicate(true)}

func load_research_state(state:Dictionary):
	if state.get("knowledge") is Dictionary:
		for id in state.knowledge:
			if research_documents.has(id) and str(state.knowledge[id])!="":knowledge[id]=str(state.knowledge[id])
	if state.get("completed") is Dictionary:
		for id in state.completed:
			if research_projects.has(id) and state.completed[id] is Dictionary:researched[id]=state.completed[id].duplicate(true)
	if state.get("boards") is Dictionary:
		for id in state.boards:
			if not research_projects.has(id) or not state.boards[id] is Array:continue
			var b:Array=project_board(id)
			for i in range(mini(b.size(),state.boards[id].size())):
				var token:String=str(state.boards[id][i])
				if token!="" and available_token(token) and allowed_layer(research_projects[id].layer,token):b[i]=token
