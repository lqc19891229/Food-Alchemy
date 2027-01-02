extends RefCounted
const Base=preload("res://scripts/core/culinary_data.gd")
const PRINTER="printer"
const PREP="prep"
const COOK="cook"
const STATIONS=[PRINTER,PREP,COOK]
const PREP_OPS=["切片","切丁","切块","切丝","切条","切碎","研磨","压延","嫩化","搅拌","揉面","腌制","混合","裹粉","包裹"]
const COOK_OPS=["蒸煮","煎制","炒制","油炸","焯水","炖煮","烘焙","发酵","冷冻","混合","包裹","分层","装盘"]
const SINGLE=["切片","切丁","切块","切丝","切条","切碎","研磨","压延","嫩化","装盘"]
const MULTI=["混合","包裹","分层","裹粉","腌制"]

static func station_name(station:String)->String:
	match station:
		PRINTER:return "食品打印机"
		PREP:return "备料机"
		COOK:return "料理机"
	return "未知设备"

static func allows(station:String, op:String)->bool:
	return (station==PREP and op in PREP_OPS) or (station==COOK and op in COOK_OPS)

static func ops(station:String)->Array:
	if station==PREP:return PREP_OPS
	if station==COOK:return COOK_OPS
	return []

static func cut_for(id:String)->String:
	match Base.original_id(id):
		"tofu","mango":return "切丁"
		"belly":return "切块"
		"cabbage":return "切碎"
		"beef","potato":return "切条"
		"salmon","cod","apple":return "切片"
	return "切片"

static func archives()->Array:
	# Reuse visuals, clues, ingredients and variants; add station and precise preparation requirements.
	var all:Array=Base.archives()
	for a in all:
		for v in a.variants:
			# A small amount of added salt is a reasonable optional seasoning for this dish.
			if a.id=="mapo" and "salt" not in v.optional:v.optional.append("salt")
			for chain in v.chains:
				for s in chain:
					if s.op=="切分":s.op=cut_for(s.ids[0])
					if s.op=="包裹" and a.id=="fish_chips":s.op="裹粉"
					var final_step:bool=s.op==v.final and s.ids.size()==v.food.size()+v.season.size()
					s.station=COOK if final_step or s.op not in PREP_OPS else PREP
	return all

static func group_name(materials:Dictionary, op:String, input_names:Array, fallback:String)->String:
	# Names describe the intermediate product without granting recipe completion.
	var ids:Array=Base.original_counts(materials).keys()
	if ids.size()==1:
		var id:String=ids[0]
		var n:String=Base.item(id)[0]
		match op:
			"切片":return n+"片"
			"切丁":return n+"丁"
			"切块":return n+"块"
			"切丝":return n+"丝"
			"切条":return n+"条"
			"切碎":return "碎"+n
			"研磨":return n+"泥"
			"嫩化":return "嫩化"+n
			"搅拌":
				if id=="egg":return "蛋液"
			"蒸煮":
				if id=="rice":return "米饭"
				if id=="chickpea":return "熟鹰嘴豆"
			"烘焙":
				if id=="dough":return "面包"
			"压延":
				if id=="corn":return "玉米饼坯"
			"煎制":
				if id=="corn":return "玉米饼"
	if op=="装盘" and input_names.size()==1:return "已装盘 · "+str(input_names[0])
	if op=="油炸" and "potato" in ids and ids.size()==2:return "炸薯条"
	if op=="油炸" and "cod" in ids:return "炸鱼"
	if op=="裹粉" and "cod" in ids:return "裹粉鱼片"
	if op=="煎制" and "beefmince" in ids:return "煎肉饼"
	if op=="冷冻" and "milk" in ids and "cream" in ids:return "冷冻乳脂基料"
	if op=="发酵" and "milk" in ids and "yeast" in ids:return "发酵酸乳"
	return op+" · "+fallback
