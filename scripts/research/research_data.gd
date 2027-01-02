extends RefCounted
const ELEMENTS={"e:C":"碳","e:H":"氢","e:O":"氧","e:N":"氮","e:P":"磷","e:S":"硫","e:Na":"钠","e:Cl":"氯","e:K":"钾","e:Ca":"钙","e:Mg":"镁","e:Fe":"铁"}
const NEIGHBORS=[Vector2i(1,0),Vector2i(1,-1),Vector2i(0,-1),Vector2i(-1,0),Vector2i(-1,1),Vector2i(0,1)]
const RULES=preload("res://scripts/cooking/refinement_data.gd")

static func project(id:String,title:String,layer:String,radius:int,core:String,tiles:Dictionary,pairs:Array,docs:Array,clue:String,material:String="")->Dictionary:
	return {"id":id,"title":title,"layer":layer,"radius":radius,"core":core,"tiles":tiles,"pairs":pairs,"docs":docs,"clue":clue,"material":material}

# Tile counts are abstract data signatures, NOT real chemical formulae or synthesis instructions.
static func projects()->Dictionary:
	var list:Array=[
		project("m:water","水分","化学工程",1,"e:O",{"e:O":1,"e:H":2},[["e:O","e:H"]],["chem"],"氧与氢形成基础水分模块。"),
		project("m:salt","无机盐","化学工程",1,"e:Na",{"e:Na":1,"e:Cl":1},[["e:Na","e:Cl"]],["chem"],"钠与氯是本无机盐模块的特征元素。"),
		project("m:sugar","糖类","化学工程",1,"e:C",{"e:C":2,"e:H":2,"e:O":2},[["e:C","e:O"]],["chem"],"以碳、氢、氧表现糖类数据。"),
		project("m:starch","淀粉","化学工程",1,"e:C",{"e:C":3,"e:H":2,"e:O":2},[["e:C","e:C"]],["chem"],"谷物储能模块；碳骨架需要相连。"),
		project("m:plant_protein","植物蛋白","化学工程",1,"e:N",{"e:N":1,"e:C":2,"e:H":2,"e:O":1,"e:S":1},[["e:N","e:C"]],["chem"],"模拟含氮的植物蛋白数据。"),
		project("m:animal_protein","动物蛋白","化学工程",1,"e:N",{"e:N":2,"e:C":2,"e:H":1,"e:O":1,"e:S":1},[["e:N","e:N"]],["chem"],"模拟富含蛋白质组织的特征数据。"),
		project("m:lipid","脂质","化学工程",1,"e:C",{"e:C":3,"e:H":3,"e:O":1},[["e:C","e:H"]],["chem"],"脂质的抽象碳氢特征。"),
		project("m:fiber","植物纤维","化学工程",1,"e:C",{"e:C":2,"e:H":1,"e:O":3},[["e:O","e:O"]],["chem"],"植物支撑组织的重复单元。"),
		project("m:mineral","矿物质","化学工程",1,"e:Ca",{"e:Ca":1,"e:K":1,"e:Mg":1,"e:P":1,"e:Fe":1},[["e:Ca","e:P"]],["chem"],"矿物特征的抽象组合，不代表一种化合物。"),
		project("m:acid","有机酸","化学工程",1,"e:C",{"e:C":1,"e:H":1,"e:O":3},[["e:C","e:O"]],["chem"],"水果及植物中的酸味特征。"),
		project("m:pigment","色素数据","化学工程",1,"e:C",{"e:C":2,"e:H":1,"e:O":1,"e:N":1},[["e:C","e:N"]],["chem"],"仅表示可复用色素数据，不是实际化学配方。"),
		project("m:aroma","香气数据","化学工程",1,"e:C",{"e:C":2,"e:H":3,"e:S":1},[["e:C","e:S"]],["chem"],"香气数据的抽象标记，并不代表硫化物实际配方。"),
		project("t:grain","谷物种子组织","生物工程",1,"m:starch",{"m:starch":3,"m:water":1,"m:plant_protein":1,"m:fiber":1,"m:mineral":1},[["m:starch","m:plant_protein"]],["tissue"],"淀粉储能组织，兼有植物蛋白、纤维和矿物。"),
		project("t:legume","豆类种子组织","生物工程",1,"m:plant_protein",{"m:plant_protein":3,"m:starch":1,"m:water":1,"m:fiber":1,"m:mineral":1},[["m:plant_protein","m:starch"]],["tissue"],"蛋白质占主要组织，淀粉与纤维辅助。"),
		project("t:muscle","动物肌肉组织","生物工程",1,"m:animal_protein",{"m:animal_protein":3,"m:lipid":2,"m:water":1,"m:mineral":1},[["m:animal_protein","m:lipid"]],["tissue"],"蛋白组织与脂质相接，保留水分。"),
		project("t:fish","水产肌肉组织","生物工程",1,"m:animal_protein",{"m:animal_protein":2,"m:water":3,"m:lipid":1,"m:mineral":1},[["m:water","m:animal_protein"]],["tissue"],"含水量较高的肌肉模板。"),
		project("t:fruit","果实组织","生物工程",1,"m:water",{"m:water":3,"m:sugar":1,"m:acid":1,"m:fiber":1,"m:pigment":1},[["m:water","m:fiber"]],["tissue"],"以水分为主体，含糖、酸与支撑纤维。"),
		project("t:fungus","菌类组织","生物工程",1,"m:water",{"m:water":3,"m:plant_protein":1,"m:fiber":2,"m:aroma":1},[["m:fiber","m:fiber"]],["tissue"],"通用非动物蛋白及支撑数据；本模块不等同植物细胞。"),
		project("t:spice","辛香果实组织","生物工程",1,"m:aroma",{"m:aroma":2,"m:fiber":2,"m:water":1,"m:lipid":1,"m:pigment":1},[["m:aroma","m:lipid"]],["tissue"],"辛香特征与纤维支撑相结合。"),
		project("t:oilfruit","含油果实组织","生物工程",1,"m:lipid",{"m:lipid":3,"m:water":1,"m:fiber":1,"m:aroma":1,"m:pigment":1},[["m:lipid","m:aroma"]],["tissue"],"富油果实的可复用组织模板。")
	]
	var foods=[
		["rice","谷物种子","t:grain",1,{"t:grain":2,"m:starch":2,"m:water":1,"m:fiber":1},[["t:grain","m:starch"]],"水稻成熟种子，淀粉储能组织占主导。"],
		["beef","反刍动物肌肉","t:muscle",2,{"t:muscle":4,"m:animal_protein":3,"m:lipid":3,"m:water":2,"m:mineral":1},[["t:muscle","m:lipid"],["m:lipid","m:lipid"]],"牛的肌肉组织，脂质与肌肉组织相邻。"],
		["chicken","家禽肌肉","t:muscle",1,{"t:muscle":2,"m:animal_protein":2,"m:water":1,"m:lipid":1},[["t:muscle","m:animal_protein"]],"家鸡肌肉，蛋白组织占优势；需独立的物种模板。"],
		["salmon","富油水产肌肉","t:fish",2,{"t:fish":4,"m:water":3,"m:lipid":3,"m:animal_protein":2,"m:pigment":1},[["t:fish","m:lipid"],["m:lipid","m:lipid"]],"鲑鱼的水产肌肉与脂质、色素特征。"],
		["tomato","多汁果实","t:fruit",1,{"t:fruit":2,"m:water":2,"m:acid":1,"m:pigment":1},[["t:fruit","m:water"]],"番茄成熟果实多汁、酸甜，具有红色色素特征。"],
		["apple","脆质果实","t:fruit",1,{"t:fruit":2,"m:fiber":2,"m:sugar":1,"m:acid":1},[["t:fruit","m:fiber"]],"苹果果肉富含水分，纤维及糖酸特征鲜明。"],
		["chickpea","豆类种子","t:legume",1,{"t:legume":2,"m:plant_protein":2,"m:starch":1,"m:fiber":1},[["t:legume","m:plant_protein"]],"鹰嘴豆的种子富含植物蛋白及淀粉。"],
		["mushroom","菌类子实体","t:fungus",1,{"t:fungus":2,"m:water":2,"m:fiber":1,"m:aroma":1},[["t:fungus","m:aroma"]],"香菇子实体，富含水分并具有独特的菌类香气。"],
		["pepper","辛香果皮","t:spice",1,{"t:spice":2,"m:aroma":2,"m:fiber":1,"m:lipid":1},[["t:spice","m:aroma"]],"花椒果皮的辛香及麻感须由物种特征确定。"],
		["olive","橄榄来源油脂","t:oilfruit",2,{"t:oilfruit":3,"m:lipid":6,"m:aroma":2,"m:pigment":1},[["t:oilfruit","m:lipid"],["m:lipid","m:lipid"]],"橄榄果实油脂及历史榨油数据，共同恢复特色调料。"]
	]
	for f in foods:
		var id:String=f[0]
		var tiles:Dictionary=f[4].duplicate()
		tiles["s:"+id]=1
		list.append(project("f:"+id,RULES.label(id),"食材复原",f[3],"s:"+id,tiles,f[5],["profile:"+id,"species:"+id],f[6],id))
	var out:Dictionary={}
	for p in list:out[p.id]=p
	return out

static func documents()->Dictionary:
	var out:Dictionary={
		"chem":{"book":"古地球食品成分手册","title":"基础物质工程页","text":"残存的物质数据以元素标记表示，工程配比是游戏数据签名，不能解释为真实分子式。"},
		"tissue":{"book":"生物组织工程手册","title":"通用组织篇","text":"可复用的物质模块组成组织模板。连接相邻格，并保证全部模块与核心相连。"}
	}
	for p in projects().values():
		if p.layer!="食材复原":continue
		var id:String=p.material
		out["profile:"+id]={"book":"古地球饮食与生物百科","title":p.title+" · 食用特征残页","text":p.clue}
		out["species:"+id]={"book":"古代生物资源登记册","title":p.title+" · 特征记录","text":"恢复 "+p.title+" 专属物种/来源模板。组织配方不能代替该身份数据。"}
	return out

static func coords(radius:int)->Array:
	var out:Array=[Vector2i.ZERO]
	for y in range(-radius,radius+1):
		for x in range(-radius,radius+1):
			if (x!=0 or y!=0) and maxi(absi(x),maxi(absi(y),absi(x+y)))<=radius:out.append(Vector2i(x,y))
	return out

static func label(token:String)->String:
	if ELEMENTS.has(token):return ELEMENTS[token]+" "+token.trim_prefix("e:")
	if token.begins_with("s:"):return RULES.label(token.trim_prefix("s:"))+"模板"
	var p:Dictionary=projects().get(token,{})
	return p.get("title",token)

static func family(token:String)->Color:
	if token.begins_with("e:"):return Color("#648f99")
	if token.begins_with("m:"):return Color("#548c7c")
	if token.begins_with("t:"):return Color("#a78a58")
	return Color("#b87760")
