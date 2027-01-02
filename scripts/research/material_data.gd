extends RefCounted
const Lab=preload("res://scripts/research/research_data.gd")
const Rules=preload("res://scripts/cooking/refinement_data.gd")
const MODULES={
	"m:water":{"name":"水分","color":"#549dd9","hint":"含水特征"},
	"m:protein":{"name":"蛋白质","color":"#c77370","hint":"肌肉、胶原与植物蛋白"},
	"m:lipid":{"name":"脂质","color":"#d5a344","hint":"动物脂肪与植物油脂"},
	"m:starch":{"name":"淀粉","color":"#c7ab76","hint":"谷物及薯类储能"},
	"m:sugar":{"name":"糖类","color":"#cf83b9","hint":"糖分与甜味"},
	"m:fiber":{"name":"纤维","color":"#69a66b","hint":"结构多糖：植物、菌类及海藻支撑，不含肌肉纤维"},
	"m:mineral":{"name":"矿物质","color":"#939eae","hint":"无机成分"},
	"m:acid":{"name":"有机酸","color":"#97b34d","hint":"酸味特征"},
	"m:aroma":{"name":"香气物质","color":"#a58ace","hint":"通用香气数据，具体香气由物种模板决定"}
}
# Game signatures, not real nutritional ratios or biochemical procedures.
# The core requires a species/source record; all nine other tokens are preinstalled.
const FOODS=[
	["rice",1,{"m:starch":3,"m:water":1,"m:protein":1,"m:fiber":1},[["m:starch","m:protein"]],[["cluster","m:starch"]],"谷物种子以淀粉为主；少量水分、蛋白质和结构纤维保持种粒。"],
	["beef",2,{"m:protein":4,"m:lipid":3,"m:water":2,"m:mineral":1},[["m:protein","m:lipid"]],[["cluster","m:protein"],["near","m:protein"],["port","m:mineral","m:protein"]],"牛肉的肌肉由蛋白质形成，脂质分布在肌肉周围；矿物接口连接蛋白质。"],
	["chicken",1,{"m:protein":3,"m:water":2,"m:lipid":1},[["m:protein","m:lipid"]],[["cluster","m:protein"]],"鸡肉以蛋白质为主，保留水分及少量脂质。"],
	["salmon",2,{"m:protein":3,"m:lipid":4,"m:water":3,"m:mineral":1},[["m:protein","m:lipid"]],[["cluster","m:lipid"],["near","m:protein"]],"鲑鱼具有富油肌肉；脂质连成区域，蛋白质靠近核心。颜色由物种档案决定。"],
	["tomato",1,{"m:water":3,"m:sugar":1,"m:acid":1,"m:fiber":1},[["m:water","m:fiber"]],[["port","m:acid","m:water"]],"成熟番茄多汁，带有糖酸特征，少量纤维支撑果实。"],
	["apple",1,{"m:water":2,"m:sugar":2,"m:fiber":1,"m:acid":1},[["m:sugar","m:water"]],[["cluster","m:sugar"],["port","m:acid","m:water"]],"苹果具有清脆组织与甜酸特征，糖类区域连续。"],
	["chickpea",1,{"m:protein":3,"m:starch":2,"m:fiber":1},[["m:protein","m:starch"]],[["cluster","m:protein"]],"鹰嘴豆种子富含蛋白质及淀粉，少量纤维构成外皮。"],
	["mushroom",1,{"m:water":2,"m:protein":1,"m:fiber":2,"m:aroma":1},[["m:fiber","m:protein"]],[["cluster","m:fiber"],["port","m:aroma","m:fiber"]],"香菇的菌类支撑结构使用纤维（结构多糖），香气接口与之相邻。"],
	["pepper",1,{"m:aroma":3,"m:fiber":2,"m:lipid":1},[["m:aroma","m:lipid"]],[["interleave","m:aroma","m:fiber"],["port","m:lipid","m:aroma"]],"花椒果皮具有辛香特征；具体麻感保存在物种模板中。"],
	["olive",1,{"m:lipid":5,"m:aroma":1},[["m:lipid","m:aroma"]],[["cluster","m:lipid"],["port","m:aroma","m:lipid"]],"橄榄油是植物脂质为主的特色调料，少量香气数据表现来源特征。"]
]

static func projects()->Dictionary:
	var out:Dictionary={}
	for f in FOODS:
		var id:String=f[0]
		var tiles:Dictionary=f[2].duplicate()
		tiles["s:"+id]=1
		out["f:"+id]=Lab.project("f:"+id,Rules.label(id),"食材复原",f[1],"s:"+id,tiles,f[3].duplicate(true),["profile:"+id,"species:"+id],f[5],id)
	return out

static func coords(radius:int)->Array:return Lab.coords(radius)
static func label(token:String)->String:
	if MODULES.has(token):return MODULES[token].name
	return Lab.label(token)
static func family(token:String)->Color:
	if MODULES.has(token):return Color(MODULES[token].color)
	return Lab.family(token)
static func engineering_id(p:Dictionary)->String:return "engineering:"+p.material
static func hard_docs(p:Dictionary)->Array:return ["species:"+p.material]
static func display_docs(p:Dictionary)->Array:return p.docs+ [engineering_id(p)]
static func rules(id:String)->Array:
	for f in FOODS:
		if "f:"+f[0]==id:return f[4]
	return []
static func description(rule:Array)->String:
	var a:String=label(rule[1])
	match rule[0]:
		"cluster":return a+"必须连成一个连续区域"
		"near":return a+"全部紧邻中央核心"
		"rim":return a+"必须位于最外环"
		"interleave":return a+"与"+label(rule[2])+"交错：两类每格均需紧邻另一类"
		"port":return a+"的箭头接口必须指向相邻的"+label(rule[2])
	return ""
static func documents()->Dictionary:
	var out:Dictionary={"chem":{"book":"基础物质手册","title":"九种基础物质","text":"九种基础物质由工坊预装，可直接使用。纤维代表植物、菌类和海藻的结构多糖；肌肉纤维归为蛋白质。维生素、色素及具体风味保存在物种资料中，不作为独立合成模块。工程数量是游戏标记，并非真实营养比例。"}}
	for p in projects().values():
		var id:String=p.material
		out["profile:"+id]={"book":"古地球饮食与生物百科","title":p.title+" · 食用特征残页","text":p.clue}
		out["species:"+id]={"book":"古代生物资源登记册","title":p.title+" · 特征记录","text":"恢复 "+p.title+" 专属物种/来源模板，决定食材身份、固有风味和颜色。"}
		out[engineering_id(p)]={"book":"食品复原工程档案","title":p.title+" · 完整工程标注","text":"恢复九种基础物质的数量及空间要求。"}
	return out
