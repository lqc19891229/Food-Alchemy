extends "res://scripts/v22/investigation_model.gd"
const Samples=preload("res://scripts/v23/sample_data.gd")
# Physical samples are not cooking inventory; printing and scanning use different ledgers.
var blueprints:Dictionary={}
var pending_samples:Dictionary={}

func _init():
	for id in Samples.STARTER:
		blueprints[id]={"origin":"基础打印库","form":"预装蓝图","sample":""}

func unlocked(id:String)->bool:
	return blueprints.has(Rules.canonical(id))

func sample_pending(id:String)->bool:
	return pending_samples.has(Rules.canonical(id))

func receive_sample(material:String,source:String,form:String,reference:String="")->Dictionary:
	var id:String=Rules.canonical(material)
	if not Data.CATALOG.has(id) or source.strip_edges().is_empty() or form not in Samples.FORMS:
		return {"ok":false,"reason":"无效的样本记录。"}
	if unlocked(id) or sample_pending(id):
		return {"ok":false,"reason":"已拥有该蓝图或待扫描样本。"}
	pending_samples[id]={"code":Samples.code(id),"source":source,"form":form,"reference":reference}
	return {"ok":true,"reason":"已接收 "+Samples.code(id)+"，等待食品打印机扫描。"}

func scan_sample(material:String)->Dictionary:
	var id:String=Rules.canonical(material)
	if not sample_pending(id) or unlocked(id):
		return {"ok":false,"reason":"没有可扫描的新样本。"}
	var item:Dictionary=pending_samples[id]
	blueprints[id]={"origin":item.source,"form":item.form,"sample":item.code,"reference":item.reference}
	pending_samples.erase(id)
	return {"ok":true,"material":id,"reason":"扫描完成 · "+Rules.label(id)+" 打印蓝图已永久解锁。"}

func print_material(id:String)->bool:
	# Guard the historical single-item entry point too.
	return print_batch([id]).ok

func print_batch(ids:Array)->Dictionary:
	# Validate the entire batch before feedstock or the cooking undo stack changes.
	for value in ids:
		var id:String=Rules.canonical(str(value))
		if not Data.CATALOG.has(id):
			return {"ok":false,"ids":[],"reason":"存在未知材料。"}
		if not unlocked(id):
			return {"ok":false,"ids":[],"reason":Rules.label(id)+" 尚未解锁，请先扫描食材样本或完成食材研发。"}
	return super.print_batch(ids)

func sample_state()->Dictionary:
	return {"blueprints":blueprints.duplicate(true),"pending_samples":pending_samples.duplicate(true)}

func load_sample_state(state:Dictionary):
	# Defaults are recreated on new saves; invalid or obsolete item IDs are ignored.
	if state.get("blueprints") is Dictionary:
		for id in state.blueprints:
			if Data.CATALOG.has(id) and state.blueprints[id] is Dictionary:
				blueprints[id]=state.blueprints[id].duplicate(true)
	if state.get("pending_samples") is Dictionary:
		for id in state.pending_samples:
			var item=state.pending_samples[id]
			if Data.CATALOG.has(id) and not unlocked(id) and item is Dictionary and item.get("form") in Samples.FORMS and not str(item.get("source","")).is_empty():
				pending_samples[id]={"code":Samples.code(id),"source":str(item.source),"form":str(item.form),"reference":str(item.get("reference",""))}

func preserve_legacy_materials(value:Variant):
	# Recover previously used ingredients from recipe, experiment, live/undo inventory.
	# No imaginary scan history; legacy access is explicitly identified.
	if value is Dictionary:
		if value.get("materials") is Dictionary:
			for key in value.materials:
				var id:String=Rules.canonical(str(key))
				if Data.CATALOG.has(id) and not unlocked(id):
					blueprints[id]={"origin":"旧版实验记录","form":"继承蓝图","sample":""}
		for child in value.values():preserve_legacy_materials(child)
	elif value is Array:
		for child in value:preserve_legacy_materials(child)
