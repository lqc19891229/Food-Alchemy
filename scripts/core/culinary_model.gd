extends RefCounted
const Data=preload("res://scripts/core/culinary_data.gd")
const MAX_PORTIONS=32
const MAX_EVENTS=80
var groups:Array=[]
var events:Array=[]
var undo_stack:Array=[]
var next_id:int=1

func catalog()->Dictionary:return Data.CATALOG

func reset():
	groups.clear()
	events.clear()
	undo_stack.clear()
	next_id=1

func snapshot():
	undo_stack.append({"groups":groups.duplicate(true),"events":events.duplicate(true),"next_id":next_id})

func undo()->bool:
	if undo_stack.is_empty():return false
	var state:Dictionary=undo_stack.pop_back()
	groups=state.groups
	events=state.events
	next_id=state.next_id
	return true

func counts()->Dictionary:
	var out:Dictionary={}
	for g in groups:
		for id in g.materials:out[id]=int(out.get(id,0))+int(g.materials[id])
	return out

func total()->int:
	var n:int=0
	for q in counts().values():n+=int(q)
	return n

func print_material(id:String)->bool:
	if not Data.CATALOG.has(id) or total()>=MAX_PORTIONS:return false
	snapshot()
	groups.append({"id":next_id,"materials":{id:1},"op":"未加工"})
	next_id+=1
	return true

func get_group(id:int)->Dictionary:
	for g in groups:
		if g.id==id:return g
	return {}

func names(materials:Dictionary)->String:
	var out:Array[String]=[]
	for id in materials:
		if Data.CATALOG.has(id):
			out.append(Data.CATALOG[id][0]+(" ×%d"%int(materials[id]) if int(materials[id])>1 else ""))
	return " + ".join(out)

func apply(op:String, selected:Array)->Dictionary:
	if not Data.OPS.has(op):return {"ok":false,"reason":"未知加工方式。"}
	if selected.is_empty():return {"ok":false,"reason":"请勾选需要加工的食材或组合。"}
	if events.size()>=MAX_EVENTS:return {"ok":false,"reason":"流程已达上限，请撤销或重新实验。"}
	var chosen:Array=[]
	var materials:Dictionary={}
	for id in selected:
		var g:Dictionary=get_group(int(id))
		if g.is_empty() or g in chosen:return {"ok":false,"reason":"所选样品已不存在或重复选择。"}
		chosen.append(g)
		for k in g.materials:materials[k]=int(materials.get(k,0))+int(g.materials[k])
	if op in Data.SINGLE and chosen.size()!=1:return {"ok":false,"reason":"切分、研磨、压延一次处理一份样品。"}
	if op in Data.COMBINE and chosen.size()<2:return {"ok":false,"reason":"此组合需要至少两份独立样品。"}
	snapshot()
	for g in chosen:groups.erase(g)
	var result:Dictionary={"id":next_id,"materials":materials,"op":op}
	next_id+=1
	groups.append(result)
	events.append({"op":op,"materials":materials.duplicate(true)})
	return {"ok":true,"id":result.id,"reason":op+"完成："+names(materials)}

func material_matches(event:Dictionary, step:Dictionary, optional:Array)->bool:
	if event.op!=step.op:return false
	for id in step.ids:
		if not event.materials.has(id):return false
	for id in event.materials:
		if id not in step.ids and id not in optional:return false
	return true

func evaluate_variant(v:Dictionary)->Dictionary:
	var actual:Dictionary=counts()
	var missing_food:Array=[]
	var missing_season:Array=[]
	var extras:Array=[]
	var excess:Array=[]
	for id in v.food:
		if not actual.has(id):missing_food.append(id)
	for id in v.season:
		if not actual.has(id):missing_season.append(id)
	var allowed:Array=v.food+v.season+v.optional
	for id in actual:
		if id not in allowed:extras.append(id)
		elif int(actual[id])>(2 if id=="oil" else 1):excess.append(id)
	var food_score:int=roundi(35.0*(v.food.size()-missing_food.size())/maxi(1,v.food.size()))
	var season_score:int=roundi(25.0*(v.season.size()-missing_season.size())/maxi(1,v.season.size())) if not v.season.is_empty() else 25
	var steps_total:int=0
	var steps_hit:int=0
	var failed:Array=[]
	var valid_events:Dictionary={}
	for chain in v.chains:
		var cursor:int=0
		for step in chain:
			steps_total+=1
			var found:int=-1
			for j in range(cursor,events.size()):
				if material_matches(events[j],step,v.optional):
					found=j
					break
			if found>=0:
				steps_hit+=1
				valid_events[found]=true
				cursor=found+1
			else:
				failed.append(step)
				# Later dependencies cannot be credited without this predecessor.
				cursor=events.size()
	var final_ok:bool=groups.size()==1 and not events.is_empty() and events.back().op==v.final
	var process_score:int=roundi(30.0*steps_hit/maxi(1,steps_total))+(10 if final_ok else 0)
	# Optional seasonings can be incorporated in valid operations; unknown extra transformations
	# reduce confidence without giving credit for simply repeating a correct operation.
	var unrelated:int=events.size()-valid_events.size()
	var score:int=clampi(food_score+season_score+process_score-8*extras.size()-6*excess.size()-4*unrelated,0,100)
	var report:Array[String]=[]
	if missing_food.size()>0:report.append("食材：还有 %d 种关键食材未识别。"%missing_food.size())
	else:report.append("食材：主要食材已匹配。")
	if missing_season.size()>0:report.append("调味：缺少 %d 种关键调味材料。"%missing_season.size())
	else:report.append("调味：基本风味材料已匹配。")
	for id in extras:report.append("可能不符合这份档案的材料："+Data.CATALOG[id][0]+"。")
	for id in excess:report.append("用量可能过多："+Data.CATALOG[id][0]+"。")
	if not failed.is_empty():
		report.append("工艺：%d 项关键加工条件未达成，留意材料组合和先后顺序。"%failed.size())
	if not final_ok:report.append("成型：尚未形成目标料理的完整组合。")
	if unrelated>0:report.append("有 %d 项额外工艺可能改变目标外观或口感。"%unrelated)
	var complete:bool=missing_food.is_empty() and missing_season.is_empty() and extras.is_empty() and excess.is_empty() and failed.is_empty() and final_ok and unrelated<=1 and score>=85
	if complete:report.append("复原成功！已识别此料理。")
	var hint:String=""
	if not missing_food.is_empty():hint="线索：尝试寻找 "+Data.CATALOG[missing_food[0]][0]+"。"
	elif not missing_season.is_empty():hint="线索：复查 "+Data.CATALOG[missing_season[0]][0]+" 的作用。"
	elif not failed.is_empty():
		var ms:Dictionary={}
		for id in failed[0].ids:ms[id]=1
		hint="工艺线索：尝试对 "+names(ms)+" 进行「"+failed[0].op+"」，并检查此前的处理。"
	elif not final_ok:hint="成型线索：最终需要「"+v.final+"」。"
	elif not extras.is_empty():hint="线索：尝试减少不符合原始档案的材料。"
	elif not excess.is_empty():hint="线索：减少用量过多的材料。"
	elif unrelated>1:hint="线索：尝试撤销不必要的额外加工。"
	return {"score":score,"food":food_score,"season":season_score,"process":process_score,"complete":complete,"feedback":report,"hint":hint}

func evaluate(archive:Dictionary)->Dictionary:
	var best:Dictionary={}
	for v in archive.variants:
		var r:Dictionary=evaluate_variant(v)
		if best.is_empty() or (r.complete and not best.complete) or (r.complete==best.complete and r.score>best.score):best=r
	return best
