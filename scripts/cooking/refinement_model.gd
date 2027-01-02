extends "res://scripts/commissions/workshop_model.gd"
const Rules=preload("res://scripts/cooking/refinement_data.gd")
const IngredientData=preload("res://scripts/core/culinary_data.gd")
const CUTS=["切片","切丁","切块","切丝","切条","切碎"]

func names(materials:Dictionary)->String:
	var out:Array[String]=[]
	for id in materials:
		out.append(Rules.label(id)+(" ×%d"%int(materials[id]) if int(materials[id])>1 else ""))
	return " + ".join(out)

func print_batch(ids:Array)->Dictionary:
	var canonical:Array=[]
	for id in ids:canonical.append(Rules.canonical(str(id)))
	var r:Dictionary=super.print_batch(canonical)
	if r.ok:
		for id in r.ids:
			var g:Dictionary=get_group(int(id))
			g.name=names(g.materials)
	return r

func preflight(machine:String,op:String,selected:Array)->String:
	if machine!=station or not Workflow.allows(machine,op):return "该工艺不属于当前设备。"
	if selected.is_empty():return "请勾选要加工的样品。"
	if events.size()>=MAX_EVENTS:return "工序已达上限，请撤销或清空。"
	var picked:Array=[]
	var materials:Dictionary={}
	var solid:bool=false
	var protein:bool=false
	for id in selected:
		var g:Dictionary=get_group(int(id))
		if g.is_empty() or g in picked:return "样品不存在或重复选择。"
		picked.append(g)
		if g.op=="装盘":return "已装盘样品不能继续加工。"
		for material in g.materials:
			materials[material]=int(materials.get(material,0))+int(g.materials[material])
			if catalog().has(material):
				var category:String=catalog()[material][1]
				var original:String=IngredientData.original_id(material)
				if (category in Rules.SOLIDS or original=="cheese") and original not in Rules.LIQUIDS and original not in ["flour","breadcrumbs","granola"]:solid=true
				if category in ["肉类","水产"]:protein=true
	materials=IngredientData.original_counts(materials)
	if op in Workflow.SINGLE and picked.size()!=1:return "该工艺每次处理一份独立样品。"
	if op in Workflow.MULTI and picked.size()<2:return "需要至少两份独立样品。"
	if op in CUTS and (not solid or materials.size()!=1):return "切配需要单独的固体食材，不能切液体或混合成品。"
	if op=="嫩化" and (not protein or materials.size()!=1):return "嫩化需要单独的肉类或水产。"
	if op=="研磨" and not solid:return "研磨需要固体样品。"
	if op=="揉面" and not (("flour" in materials and "water" in materials) or "dough" in materials):return "揉面需要面粉与水，或已有面团。"
	if op=="压延" and not ("dough" in materials or "corn" in materials or picked[0].op=="揉面"):return "压延需要面团或揉好的面坯。"
	if op=="裹粉":
		if not solid or ("flour" not in materials and "breadcrumbs" not in materials):return "裹粉需要固体食材与面粉或面包糠。"
		var separate_powder:bool=false
		for g in picked:
			var keys:Dictionary=IngredientData.original_counts(g.materials)
			if keys.size()==1 and ("flour" in keys or "breadcrumbs" in keys):separate_powder=true
		if not separate_powder:return "请为裹粉单独选择一份粉料。"
	if op=="油炸" and (not solid or ("oil" not in materials and "olive" not in materials)):return "油炸需要固体食材与食用油脂。"
	if op=="腌制":
		var seasoning:bool=false
		for id in materials:
			if Rules.category(id) in ["基础调味","特色调味","油脂"]:seasoning=true
		if not solid or not seasoning:return "腌制需要固体食材与调味料。"
	return ""

func apply_at(machine:String,op:String,selected:Array)->Dictionary:
	var reason:String=preflight(machine,op,selected)
	if not reason.is_empty():return {"ok":false,"reason":reason}
	var result:Dictionary=super.apply_at(machine,op,selected)
	if not result.ok:return result
	var g:Dictionary=get_group(int(result.id))
	var m:Dictionary=IngredientData.original_counts(g.materials)
	if op=="切碎" and m.size()==1:
		if "pork" in m or "beef" in m:g.name=names(m)+"糜"
	if op=="揉面":g.name="揉好的小麦面团"
	if op=="压延" and "flour" in m:g.name="薄面皮"
	if op=="烘焙" and "flour" in m and "water" in m:g.name="烤面包"
	if op=="混合" and ("mince" in m or "beefmince" in m or "pork" in m or "beef" in m) and "cabbage" in m:g.name="调味肉菜馅"
	if op=="煎制" and "beef" in m and "lettuce" not in m and "salt" in m:
		# Preserve cut form in event history; this label identifies a pan-cooked beef sample.
		g.name="煎制牛肉"
	result.reason=Workflow.station_name(machine)+"：已生成 "+g.name+"。"
	return result

func role_id(id:String,v:Dictionary)->String:
	for role in v.get("substitutions",{}):
		if id in v.substitutions[role]:return role
	return id

func role_counts(m:Dictionary,v:Dictionary)->Dictionary:
	var out:Dictionary={}
	for id in m:
		var role:String=role_id(id,v)
		out[role]=int(out.get(role,0))+int(m[id])
	return out

func matches_role(e:Dictionary,s:Dictionary,v:Dictionary)->bool:
	var allowed:Array=v.optional+v.get("early_season",{}).get(s.op,[])
	return material_matches({"op":e.op,"station":e.get("station"),"materials":role_counts(e.materials,v)},s,allowed)

func ancestor_map(log:Array)->Dictionary:
	# Transitive ancestry keyed by event output ID, not just timestamps.
	var out:Dictionary={}
	for e in log:
		var lineage:Dictionary={}
		for input_id in e.get("inputs",[]):
			var i:int=int(input_id)
			lineage[i]=true
			for ancestor in out.get(i,{}):lineage[ancestor]=true
		out[int(e.get("output",-1))]=lineage
	return out

func evaluate_variant(v:Dictionary)->Dictionary:
	var raw:Dictionary=counts()
	var actual:Dictionary=role_counts(raw,v)
	var missing_food:Array=[]
	var missing_season:Array=[]
	var extras:Array=[]
	var excess:Array=[]
	var shortages:Array=[]
	var allowed:Array=v.food+v.season+v.optional
	for id in v.food:
		if not actual.has(id):missing_food.append(id)
	for id in v.season:
		if not actual.has(id):missing_season.append(id)
	for id in actual:
		if id not in allowed:extras.append(id)
		elif int(actual[id])>int(v.get("quantity_max",{}).get(id,1)):excess.append(id)
	for id in v.get("quantity_min",{}):
		if actual.has(id) and int(actual[id])<int(v.quantity_min[id]):shortages.append(id)
	var log:Array=events.duplicate()
	if not log.is_empty() and log.back().op=="装盘":log.pop_back()
	var ancestry:Dictionary=ancestor_map(log)
	var needed:Dictionary={}
	var used:Dictionary={}
	var unresolved:Array=[]
	var first_failure:Dictionary={}
	for chain in v.chains:
		var previous:int=-1
		var blocked:bool=false
		for s in chain:
			var sorted_ids:Array=s.ids.duplicate()
			sorted_ids.sort()
			var key:String=str([s.station,s.op,sorted_ids])
			needed[key]=s.duplicate(true)
			if blocked:
				if key not in unresolved:unresolved.append(key)
				continue
			var found:int=-1
			var has_operation:bool=false
			var has_material_match:bool=false
			for j in range(log.size()):
				var e:Dictionary=log[j]
				if e.op==s.op and e.get("station")==s.station:has_operation=true
				if not matches_role(e,s,v):continue
				has_material_match=true
				if previous>=0 and (j<=previous or not ancestry.get(int(e.output),{}).has(int(log[previous].output))):continue
				found=j
				break
			if found>=0:
				used[found]=true
				previous=found
			else:
				blocked=true
				if key not in unresolved:unresolved.append(key)
				if first_failure.is_empty():
					first_failure={"step":s,"kind":"sequence" if has_material_match else ("composition" if has_operation else "missing")}
	# All chains must pass, even if a shared final checkpoint was reached in another chain.
	var failed:int=unresolved.size()
	var valid_final:bool=groups.size()==1 and not log.is_empty() and log.back().op==v.final
	var extra_steps:int=0
	for j in range(log.size()):
		if used.has(j):continue
		var e:Dictionary=log[j]
		var optional_only:bool=e.get("station")==Workflow.PREP and e.op in CUTS+["研磨"]
		var roles:Dictionary=role_counts(e.materials,v)
		for id in roles:
			if id not in v.optional and not (roles.size()==1 and e.op in v.get("aux_prep",{}).get(id,[])):optional_only=false
		if not optional_only:extra_steps+=1
	var food_score:int=roundi(35.0*(v.food.size()-missing_food.size())/maxi(1,v.food.size()))
	var season_score:int=roundi(25.0*(v.season.size()-missing_season.size())/maxi(1,v.season.size())) if not v.season.is_empty() else 25
	var process_score:int=roundi(30.0*(needed.size()-failed)/maxi(1,needed.size()))+(10 if valid_final else 0)
	var score:int=clampi(food_score+season_score+process_score-8*extras.size()-6*excess.size()-6*shortages.size()-4*extra_steps,0,100)
	var complete:bool=missing_food.is_empty() and missing_season.is_empty() and extras.is_empty() and excess.is_empty() and shortages.is_empty() and failed==0 and valid_final and extra_steps==0
	var feedback:Array[String]=[]
	feedback.append("食材：主要食材已匹配。" if missing_food.is_empty() else "食材：还有 %d 种关键食材未识别。"%missing_food.size())
	feedback.append("调味：关键调味已匹配。" if missing_season.is_empty() else "调味：缺少 %d 种关键调味材料。"%missing_season.size())
	for id in raw:
		var role:String=role_id(id,v)
		if role!=id:feedback.append("合理替代："+Rules.label(id)+" 可承担本料理中的 "+Rules.label(role)+" 用途。")
	for id in extras:feedback.append("不符合目标的材料："+Rules.label(id)+"。")
	for id in excess:feedback.append("用量偏多："+Rules.label(id)+"。")
	for id in shortages:feedback.append("用量不足："+Rules.label(id)+"；独立加工需要各自的份量。")
	if not first_failure.is_empty():
		match first_failure.kind:
			"sequence":feedback.append("工艺：操作存在，但前后工序没有连成正确的加工链。")
			"composition":feedback.append("工艺：操作存在，但参与加工的食材组合不正确。")
			_:feedback.append("工艺：缺少关键加工步骤，注意成品要求的形态与口感。")
	if not valid_final:feedback.append("成型：尚未完成最终组合。")
	if extra_steps>0:feedback.append("发现 %d 项不符合目标的额外加工。请检查是否过度处理。"%extra_steps)
	if complete:feedback.append("复原成功！符合一种合理的制作路线。")
	var hint:String=""
	if not missing_food.is_empty():hint="食材线索：尝试 "+Rules.label(missing_food[0])+"。"
	elif not missing_season.is_empty():hint="调味线索：尝试 "+Rules.label(missing_season[0])+"。"
	elif not shortages.is_empty():hint="份量线索：为独立加工的样品分别准备 "+Rules.label(shortages[0])+"。"
	elif not first_failure.is_empty():
		var s:Dictionary=first_failure.step
		var ms:Dictionary={}
		for id in s.ids:ms[id]=1
		hint=Workflow.station_name(s.station)+"：检查 "+names(ms)+" 的「"+s.op+"」及其上游工序。"
	elif not valid_final:hint="成型线索：最后需要「"+v.final+"」。"
	elif not extras.is_empty():hint="尝试去除不符合档案的材料。"
	elif not excess.is_empty():hint="尝试减少用量偏多的材料。"
	elif extra_steps>0:hint="尝试撤销不必要的加工；装盘和合理的辅助切配不扣分。"
	var failed_steps:Array=[]
	for key in unresolved:failed_steps.append(needed[key].duplicate(true))
	return {"score":score,"food":food_score,"season":season_score,"process":process_score,"complete":complete,"feedback":feedback,"hint":hint,"checkpoints":needed.size(),"matched":needed.size()-failed,"extra_steps":extra_steps,
		"diagnostics":{"missing_food":missing_food,"missing_season":missing_season,"extras":extras,"excess":excess,"shortages":shortages,"required_steps":needed.values(),"failed_steps":failed_steps,"first_failure":first_failure,"final_ok":valid_final}}
