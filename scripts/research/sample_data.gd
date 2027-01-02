extends RefCounted
const Catalog=preload("res://scripts/core/culinary_data.gd")
const Rules=preload("res://scripts/cooking/refinement_data.gd")
# Starting collection is provisional balance, independent of commissioned recipes.
const STARTER=["rice","flour","water","salt","sugar","oil","egg","milk","pork","cabbage","potato","soy","onion","tofu"]
const FORMS=["鲜活样本","冷冻标本","古生物遗存","数字档案"]
const SOURCES=["古代农业设施","生物资源库","古地球遗址","食品工业档案","星际商人","私人委托"]
static func code(id:String)->String:
	var idx:int=(Catalog.CATALOG.keys()+Catalog.EXTRA_CATALOG.keys()).find(Catalog.original_id(id))
	return "S-"+id if idx<0 else "S-%03d"%(idx+1)

# Only a provisional source suggestion, never an exploration requirement or loot table.
static func suggested(id:String)->Dictionary:
	var cat:String=Rules.category(id)
	id=Catalog.original_id(id)
	if cat in ["肉类","水产","蛋乳"] and id not in ["cheese","yogurt","cream"]:
		return {"source":SOURCES[1],"form":FORMS[1]}
	if cat in ["蔬菜","水果","豆类","谷物"] and id not in ["flour","tofu","tahini"]:
		return {"source":SOURCES[0],"form":FORMS[0]}
	if id in ["pepper","blackpepper","chili","mustard"]:
		return {"source":SOURCES[2],"form":FORMS[2]}
	return {"source":SOURCES[3],"form":FORMS[3]}
