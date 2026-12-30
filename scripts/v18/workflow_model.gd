extends "res://scripts/v17/culinary_model.gd"
const Workflow=preload("res://scripts/v18/workflow_data.gd")
var station:String=Workflow.PRINTER

func select_station(value:String)->bool:
	if value not in Workflow.STATIONS:return false
	station=value
	return true

func print_material(id:String)->bool:
	if station!=Workflow.PRINTER:return false
	if not super.print_material(id):return false
	groups.back()["name"]=Data.CATALOG[id][0]
	groups.back()["station"]=Workflow.PRINTER
	groups.back()["history"]=[]
	return true

func apply(op:String, selected:Array)->Dictionary:
	return apply_at(station,op,selected)

func apply_at(machine:String, op:String, selected:Array)->Dictionary:
	if machine!=station or not Workflow.allows(machine,op):
		return {"ok":false,"reason":"该工艺不属于当前设备。请切换对应工作台。"}
	if selected.is_empty():return {"ok":false,"reason":"请从共享库存勾选食材。"}
	if events.size()>=MAX_EVENTS:return {"ok":false,"reason":"已达工序上限，请撤销或清空。"}
	var chosen:Array=[]
	var materials:Dictionary={}
	var input_names:Array=[]
	var history:Array=[]
	for id in selected:
		var g:Dictionary=get_group(int(id))
		if g.is_empty() or g in chosen:return {"ok":false,"reason":"所选样品已不存在或重复。"}
		chosen.append(g)
		input_names.append(g.get("name",names(g.materials)))
		for event_index in g.get("history",[]):
			if event_index not in history:history.append(event_index)
		for k in g.materials:materials[k]=int(materials.get(k,0))+int(g.materials[k])
	if op in Workflow.SINGLE and chosen.size()!=1:return {"ok":false,"reason":"该工艺每次只能处理一份独立样品。"}
	if op in Workflow.MULTI and chosen.size()<2:return {"ok":false,"reason":"该工艺至少需要两份独立样品。"}
	if op=="装盘" and chosen[0].get("op")=="装盘":return {"ok":false,"reason":"该样品已经装盘。"}
	if op!="装盘":
		for g in chosen:
			if g.get("op")=="装盘":return {"ok":false,"reason":"已装盘样品不能继续加工，请先撤销装盘。"}
	snapshot()
	for g in chosen:groups.erase(g)
	var name:String=Workflow.group_name(materials,op,input_names,names(materials))
	var event:Dictionary={"op":op,"station":machine,"materials":materials.duplicate(true),"inputs":chosen.map(func(g):return g.id),"output":next_id}
	history.append(events.size())
	var result:Dictionary={"id":next_id,"materials":materials,"op":op,"station":machine,"name":name,"history":history}
	next_id+=1
	groups.append(result)
	events.append(event)
	return {"ok":true,"id":result.id,"reason":Workflow.station_name(machine)+"：已生成 "+name+"，返回共享库存。"}

func material_matches(event:Dictionary, step:Dictionary, optional:Array)->bool:
	if event.get("station")!=step.get("station"):return false
	return super.material_matches(event,step,optional)

func evaluate_variant(v:Dictionary)->Dictionary:
	# Plating a single finished dish is optional presentation, not another required recipe operation.
	var plated:bool=groups.size()==1 and not events.is_empty() and events.back().op=="装盘"
	if not plated:return super.evaluate_variant(v)
	var plate:Dictionary=events.pop_back()
	var r:Dictionary=super.evaluate_variant(v)
	events.append(plate)
	return r
