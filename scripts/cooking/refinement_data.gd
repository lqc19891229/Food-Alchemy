extends RefCounted
const Workflow=preload("res://scripts/cooking/workflow_data.gd")
const Base=preload("res://scripts/core/culinary_data.gd")
# Synonyms are searchable aliases, not separate printed objects. Distinct signature
# seasonings keep their own IDs; equivalence is a recipe decision, never global.
const ALIASES={
	"花生油":"oil","大豆油":"oil","豆油":"oil","菜籽油":"oil","葵花籽油":"oil","玉米油":"oil","普通植物油":"oil",
	"peanut_oil":"oil","soybean_oil":"oil","canola_oil":"oil","sunflower_oil":"oil","corn_oil":"oil",
	"海盐":"salt","岩盐":"salt","精盐":"salt","sea_salt":"salt","rock_salt":"salt",
	"白砂糖":"sugar","砂糖":"sugar","绵白糖":"sugar","冰糖":"sugar","white_sugar":"sugar",
	"普通面粉":"flour","小麦粉":"flour","普通大米":"rice","米醋":"vinegar","普通醋":"vinegar",
}
const READY=["dough","wrapper","corn","mince","beefmince","yogurt","granola","breadcrumbs"]
const FATS=["oil","olive"]
const BASIC=["salt","sugar","vinegar","water","soy","broth","wine","yeast"]
const CATEGORIES=["全部","谷物","肉类","水产","豆类","蛋乳","蔬菜","水果","油脂","基础调味","特色调味","便捷半成品"]
const SOLIDS=["谷物","肉类","水产","豆类","蔬菜","水果"]
const LIQUIDS=["water","oil","olive","vinegar","soy","darksoy","wine","broth","milk","cream","yeast","salt","sugar","tahini","paste","ketchup","mustard","tartar","blackpepper","pepper"]

static func canonical(id:String)->String:
	return Base.current_id(ALIASES.get(id,ALIASES.get(id.to_lower(),id)))

static func label(id:String)->String:
	id=Base.current_id(id)
	if Base.managed_items.has(id):return Base.managed_items[id][0]
	if id=="vinegar":return "醋"
	return Base.item(id)[0]

static func category(id:String)->String:
	id=Base.current_id(id)
	if Base.managed_categories.has(id):return Base.managed_categories[id]
	if id in READY:return "便捷半成品"
	if id in FATS:return "油脂"
	if id in BASIC:return "基础调味"
	if Base.item(id)[1]=="调味料" or id=="tahini":return "特色调味"
	return Base.item(id)[1]

static func matches_search(id:String,q:String)->bool:
	if q.is_empty() or label(id).contains(q) or id.contains(q.to_lower()):return true
	for alias in ALIASES:
		if canonical(ALIASES[alias])==id and str(alias).to_lower().contains(q.to_lower()):return true
	return false

static func step(op:String,ids:Array,station:String)->Dictionary:
	return {"op":op,"ids":ids,"station":station}

static func replace_ids(ids:Array, old:String, replacement:Array)->Array:
	var out:Array=[]
	for id in ids:
		if id==old:
			for new_id in replacement:
				if new_id not in out:out.append(new_id)
		elif id not in out:out.append(id)
	return out

static func from_scratch(v:Dictionary,old:String,replacement:Array,prefix:Array,season_add:Array=[])->Dictionary:
	# Material IDs remain actual printed ingredients. Intermediates are operations,
	# not extra inventory elements; the new chains start with their production.
	var out:Dictionary=v.duplicate(true)
	out.food=replace_ids(out.food,old,replacement)
	for id in season_add:
		out.food.erase(id)
		if id not in out.season:out.season.append(id)
	var dependencies:Array=[]
	for chain in out.chains:
		var first:int=-1
		for i in range(chain.size()):
			var s:Dictionary=chain[i]
			if old in s.ids and first<0:first=i
			s.ids=replace_ids(s.ids,old,replacement)
		if first>=0:
			dependencies.append(prefix.duplicate(true)+chain.slice(first).duplicate(true))
	out.chains=dependencies+out.chains
	return out

static func archives()->Array:
	var all:Array=Workflow.archives()
	for a in all:
		for v in a.variants:
			v["substitutions"]={"oil":["olive"]} if "oil" in v.season or "oil" in v.optional else {}
			# Ordinary oil may be replaced for cooking, but olive oil is a
			# signature ingredient in this hummus archive and is not interchangeable.
			v["quantity_max"]={"oil":2} if a.id=="fish_chips" else {}
			# Optional handling of garnishes or core ingredients whose shape is not prescribed.
			v["aux_prep"]={}
			if a.id=="taco":v.aux_prep={"onion":["切片","切丁","切碎"],"lime":["切片","切块"]}
			if a.id=="burger":v.aux_prep={"lettuce":["切条","切碎"],"cheese":["切片"]}
			if a.id=="fruit_yogurt":v.aux_prep={"berry":["切片","切丁"]}
			if a.id=="fish_chips":
				v["quantity_min"]={"oil":2}
				v["early_season"]={"裹粉":["salt"],"油炸":["salt"]}
				# Both independent frying branches must feed the final assembly.
				for chain in v.chains.slice(0,2):chain.append(v.chains[2][0].duplicate(true))
			if a.id=="mapo":
				# Diced tofu must actually reach the final stew after preparation.
				v.chains[0].append(v.chains[1].back().duplicate(true))
		var original:Array=a.variants.duplicate(true)
		match a.id:
			"mapo","dumpling":
				for v in original:
					var meat:String="mince" if "mince" in v.food else "beefmince"
					var whole:String="pork" if meat=="mince" else "beef"
					a.variants.append(from_scratch(v,meat,[whole],[step("切碎",[whole],Workflow.PREP)]))
				if a.id=="dumpling":
					# Combine homemade wrapper with either ready or hand-minced filling.
					for v in a.variants.duplicate(true):
						a.variants.append(from_scratch(v,"wrapper",["flour","water"],[step("揉面",["flour","water"],Workflow.PREP),step("压延",["flour","water"],Workflow.PREP)],["water"]))
				else:
					# A valid alternate heating approach, not an arbitrary oil-flavor swap.
					for v in a.variants.duplicate(true):
						for chain in v.chains:
							for s in chain:
								if s.op=="煎制":s.op="炒制"
						a.variants.append(v)
			"burger":
				for v in original:
					a.variants.append(from_scratch(v,"dough",["flour","water"],[step("揉面",["flour","water"],Workflow.PREP)],["water"]))
					a.variants.append(from_scratch(v,"beefmince",["beef"],[step("切碎",["beef"],Workflow.PREP)]))
					a.variants.append(from_scratch(a.variants.back(),"dough",["flour","water"],[step("揉面",["flour","water"],Workflow.PREP)],["water"]))
	return all
