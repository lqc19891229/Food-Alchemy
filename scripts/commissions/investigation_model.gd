extends "res://scripts/cooking/refinement_model.gd"
const Evidence=preload("res://scripts/commissions/investigation_data.gd")
const AXES=["外观","食材构成","风味","口感"]
const SHAPE_OPS=["切片","切丁","切块","切丝","切条","切碎","压延","包裹","分层","裹粉","装盘"]

# Preserve the actual V20 evaluation. The four sensory dimensions are estimates
# derived from its rule diagnostics, not independent physics or delivery gates.
func evaluate_variant(v:Dictionary)->Dictionary:
	var r:Dictionary=super.evaluate_variant(v)
	var d:Dictionary=r.diagnostics
	var shapes:int=0
	var shapes_failed:int=0
	for s in d.required_steps:
		if s.op in SHAPE_OPS:shapes+=1
	for s in d.failed_steps:
		if s.op in SHAPE_OPS:shapes_failed+=1
	var food:float=100.0*float(r.food)/35.0
	var season:float=100.0*float(r.season)/25.0
	var process:float=100.0*float(r.process)/40.0
	var shape:float=100.0*float(shapes-shapes_failed)/maxi(1,shapes) if shapes>0 else process
	var extra:int=d.extras.size()
	var quantity:int=d.excess.size()+d.shortages.size()
	var flavor_missing:int=0
	for id in d.missing_food:
		if Evidence.TASTE.has(id):flavor_missing+=1
	var sensory:Dictionary={
		"外观":clampi(roundi(food*0.35+shape*0.45+(20.0 if d.final_ok else 0.0)-extra*7),0,100),
		"食材构成":clampi(roundi(food-extra*15-quantity*10),0,100),
		"风味":clampi(roundi(season*0.8+food*0.2-extra*10-quantity*7-flavor_missing*10),0,100),
		"口感":clampi(roundi(process*0.8+food*0.2-r.extra_steps*8-quantity*5),0,100)
	}
	if r.complete:
		for axis in AXES:sensory[axis]=100
	var findings:Array[String]=[]
	findings.append("主要食材的构成与记录相符。" if d.missing_food.is_empty() else "主体构成不完整，仍有 %d 类关键食材尚未匹配。"%d.missing_food.size())
	var taste_notes:Array[String]=[]
	for id in d.missing_season+d.missing_food:
		if Evidence.TASTE.has(id) and Evidence.TASTE[id] not in taste_notes:taste_notes.append(Evidence.TASTE[id])
	if d.missing_season.is_empty() and taste_notes.is_empty():
		findings.append("关键调味材料已匹配；仍需结合加工判断。")
	else:
		for note in taste_notes:findings.append(note)
		if taste_notes.is_empty():findings.append("关键调味材料不完整，风味仍有差距。")
	if not d.extras.is_empty():findings.append("存在与目标不符的材料："+names(as_counts(d.extras))+"。")
	if not d.excess.is_empty():findings.append("用量偏多："+names(as_counts(d.excess))+"。")
	if not d.shortages.is_empty():findings.append("独立加工所需的材料份量不足："+names(as_counts(d.shortages))+"。")
	if shapes_failed>0:findings.append("形态或组合方式与影像有差距，检查切配与成型。")
	if not d.first_failure.is_empty():
		var s:Dictionary=d.first_failure.step
		var kind:String=d.first_failure.kind
		if kind=="sequence":findings.append("加工痕迹存在，但独立产物没有按正确的顺序汇合。")
		elif kind=="composition":findings.append("已尝试相关加工，但参与该工序的材料不匹配。")
		elif s.op not in SHAPE_OPS:findings.append("还有影响口感或成熟状态的关键工艺未完成。")
	if not d.final_ok:findings.append("样品尚未达到目标成品的组合状态。")
	if r.extra_steps>0:findings.append("有额外加工痕迹，可能偏离目标口感。")
	if r.complete:findings=["食材、调味与加工链均符合一种合理的复原路线。","目标的外观与感官记录已匹配，可以交付。"]
	r["sensory"]=sensory
	r["findings"]=findings
	return r

func as_counts(ids:Array)->Dictionary:
	var out:Dictionary={}
	for id in ids:out[id]=1
	return out

func experiment_snapshot(report:Dictionary,sample_id:int,number:int)->Dictionary:
	var recipe:Dictionary=sample_recipe(sample_id)
	if recipe.is_empty() or report.is_empty():return {}
	return {"number":number,"score":int(report.score),"complete":report.complete,"materials":recipe.materials.duplicate(true),"events":recipe.events.duplicate(true),"sensory":report.sensory.duplicate(true),"findings":report.findings.duplicate(true)}

static func differences(a:Dictionary,b:Dictionary)->Dictionary:
	var delta:Dictionary={}
	var left:Dictionary=a.get("materials",{})
	var right:Dictionary=b.get("materials",{})
	for id in left.keys()+right.keys():
		var change:int=int(right.get(id,0))-int(left.get(id,0))
		if change!=0:delta[id]=change
	var before:Array=a.get("events",[])
	var after:Array=b.get("events",[])
	# Only compare actual operation, device and materials; output IDs are ephemeral.
	var first:int=0
	while first<mini(before.size(),after.size()):
		var x:Dictionary=before[first]
		var y:Dictionary=after[first]
		if x.op!=y.op or x.get("station")!=y.get("station") or x.materials!=y.materials:break
		first+=1
	return {"score":int(b.score)-int(a.score),"materials":delta,"first_changed":first,"before_steps":before.size(),"after_steps":after.size()}
