extends RefCounted
# Game portions and representative regional recipes, not literal cooking instructions.
const CATALOG = {
	"rice":["大米","谷物"],"flour":["面粉","谷物"],"dough":["小麦面团","谷物"],"wrapper":["饺子皮","谷物"],"corn":["玉米面团","谷物"],"breadcrumbs":["面包糠","谷物"],"granola":["烘焙燕麦","谷物"],
	"pork":["猪肉","肉类"],"mince":["猪肉糜","肉类"],"beef":["牛肉","肉类"],"beefmince":["牛肉糜","肉类"],"chicken":["鸡肉","肉类"],"belly":["五花肉","肉类"],
	"salmon":["鲑鱼","水产"],"cod":["鳕鱼","水产"],"shrimp":["虾仁","水产"],
	"tofu":["豆腐","豆类"],"chickpea":["鹰嘴豆","豆类"],"tahini":["芝麻酱","豆类"],"egg":["鸡蛋","蛋乳"],"milk":["牛奶","蛋乳"],"cream":["奶油","蛋乳"],"cheese":["芝士","蛋乳"],"yogurt":["原味酸奶","蛋乳"],
	"cabbage":["白菜","蔬菜"],"lettuce":["生菜","蔬菜"],"potato":["马铃薯","蔬菜"],"onion":["洋葱","蔬菜"],"garlic":["大蒜","蔬菜"],"scallion":["葱","蔬菜"],"tomato":["番茄","蔬菜"],"ginger":["姜","蔬菜"],"mushroom":["香菇","蔬菜"],
	"apple":["苹果","水果"],"mango":["芒果","水果"],"berry":["莓果","水果"],"lemon":["柠檬","水果"],"lime":["青柠","水果"],
	"salt":["盐","调味料"],"sugar":["糖","调味料"],"soy":["酱油","调味料"],"darksoy":["老抽","调味料"],"vinegar":["米醋","调味料"],"oil":["食用油","调味料"],"olive":["橄榄油","调味料"],"chili":["辣椒","调味料"],"pepper":["花椒","调味料"],"paste":["豆瓣酱","调味料"],"wine":["料酒","调味料"],"broth":["高汤","调味料"],"water":["水","调味料"],"mustard":["芥末","调味料"],"ketchup":["番茄酱","调味料"],"tartar":["塔塔酱","调味料"],"blackpepper":["黑胡椒","调味料"],"yeast":["发酵菌种","调味料"]
}
const EXTRA_CATALOG={
	"protein_block":["蛋白质块","豆类"],"starch":["淀粉粉末","谷物"],"fiber_block":["纤维块","蔬菜"],
	"ice":["冰","调味料"],"alkali":["食用碱","调味料"],"syrup":["糖浆","调味料"],
	"coagulant":["食用凝固剂","调味料"],"msg":["味精","调味料"],"citric":["柠檬酸","调味料"],"soybean":["大豆","豆类"]
}
# Only the current workshop activates these overrides. Historical scenes retain defaults.
static var managed_items:Dictionary={}
static var managed_categories:Dictionary={}
static var managed_images:Dictionary={}
static var managed_id_redirects:Dictionary={}
static func current_id(id:String)->String:
	return str(managed_id_redirects.get(id,id))
static func original_id(id:String)->String:
	# A restored catalog ID keeps its own cooking semantics.
	if CATALOG.has(id) or EXTRA_CATALOG.has(id):return id
	for old in managed_id_redirects:
		if managed_id_redirects[old]==id and (CATALOG.has(old) or EXTRA_CATALOG.has(old)):return old
	return id
static func original_counts(counts:Dictionary)->Dictionary:
	var out:Dictionary={}
	for id in counts:out[original_id(id)]=counts[id]
	return out
static func item(id:String)->Array:return managed_items.get(current_id(id),CATALOG.get(id,EXTRA_CATALOG.get(id,[id,"调味料"])))
const CATEGORIES=["全部","谷物","肉类","水产","豆类","蛋乳","蔬菜","水果","调味料"]
const OPS=["切分","研磨","压延","搅拌","混合","包裹","分层","蒸煮","煎制","油炸","炖煮","烘焙","发酵","冷冻"]
const SINGLE=["切分","研磨","压延"]
const COMBINE=["搅拌","混合","包裹","分层"]
# Each chain imposes only its own order. Independent preparation chains can be interleaved.
# An event must contain exactly the prescribed material set, not merely an operation name.
static func step(op:String, ids:Array)->Dictionary:
	return {"op":op,"ids":ids}
static func variant(food:Array, season:Array, optional:Array, chains:Array, final:String)->Dictionary:
	return {"food":food,"season":season,"optional":optional,"chains":chains,"final":final}
static func archive(id:String, n:String, region:String, clue:String, memory:String, variants:Array)->Dictionary:
	return {"id":id,"name":n,"region":region,"clue":clue,"memory":memory,"variants":variants}
static func archives()->Array:
	var out:Array=[]
	var mapo:Array=[]
	for meat in ["mince","beefmince"]:
		mapo.append(variant(["tofu",meat],["oil","paste","pepper"],["scallion","chili","garlic","soy","broth"],[
			[step("切分",["tofu"])],
			[step("煎制",[meat,"oil","paste"]),step("炖煮",["tofu",meat,"oil","paste","pepper"])]
		],"炖煮"))
	out.append(archive("mapo","麻婆豆腐","中国 · 四川","白色小方块与细碎肉粒，红色汁液包裹表面。感官记录：麻、辣、鲜香。","四川饮食以丰富的复合味型闻名，麻婆豆腐是其中具有代表性的家常料理。",mapo))
	var dumplings:Array=[]
	for meat in ["mince","beefmince"]:
		dumplings.append(variant(["wrapper",meat,"cabbage"],["soy"],["scallion","ginger","salt","oil"],[
			[step("切分",["cabbage"]),step("混合",[meat,"cabbage","soy"]),step("包裹",["wrapper",meat,"cabbage","soy"]),step("蒸煮",["wrapper",meat,"cabbage","soy"])]
		],"蒸煮"))
	out.append(archive("dumpling","饺子","中国","月牙状薄皮，内藏肉菜馅。柔韧外层与鲜咸内馅形成反差。","饺子常与家庭团聚和节庆联系在一起，馅料和烹制方法有许多地区版本。",dumplings))
	out.append(archive("pork","红烧肉","中国","红亮的肉块，肥瘦相间，入口软糯，咸中带甜。","红烧料理通过酱色、糖和慢火烹制形成浓郁风味，各地有不同做法。",[
		variant(["belly"],["soy","sugar","oil"],["darksoy","wine","ginger","water","scallion"],[
			[step("切分",["belly"]),step("煎制",["belly","oil","sugar"]),step("炖煮",["belly","oil","sugar","soy"])]
		],"炖煮")]))
	out.append(archive("sushi","鲑鱼寿司","日本","橙色鱼片托在白色颗粒上。清爽鲜美，米粒略有酸味。","握寿司以调味米饭和鱼片等配料组合，突出食材本身。",[
		variant(["rice","salmon"],["vinegar"],["salt","sugar","mustard"],[
			[step("蒸煮",["rice"]),step("混合",["rice","vinegar"]),step("分层",["rice","vinegar","salmon"])],
			[step("切分",["salmon"]),step("分层",["rice","vinegar","salmon"])]
		],"分层")]))
	out.append(archive("burger","汉堡","美国","蓬松的面包夹着焦香肉饼和清脆绿叶，适合手持。","汉堡有许多地区变体，常见形式是面包、肉饼和蔬菜的层叠组合。",[
		variant(["dough","beefmince","lettuce","cheese"],["salt","oil"],["tomato","ketchup","onion","blackpepper"],[
			[step("烘焙",["dough"]),step("分层",["dough","beefmince","lettuce","cheese","salt","oil"])],
			[step("煎制",["beefmince","salt","oil"]),step("分层",["dough","beefmince","lettuce","cheese","salt","oil"])]
		],"分层")]))
	out.append(archive("hummus","鹰嘴豆泥","中东地区","浅色的细滑豆泥，油润，芝麻香气与轻微酸味。","鹰嘴豆泥常作为蘸酱或共享餐桌的一部分，在中东各地存在多种版本。",[
		variant(["chickpea","tahini","lemon"],["olive","salt"],["garlic"],[
			[step("蒸煮",["chickpea"]),step("研磨",["chickpea"]),step("混合",["chickpea","tahini","lemon","olive","salt"])]
		],"混合")]))
	out.append(archive("taco","牛肉塔可","墨西哥","开放弧形的薄饼，包着肉与蔬菜。鲜辣伴随酸香。","塔可常以玉米或小麦饼搭配多样馅料，是墨西哥饮食的代表之一。",[
		variant(["corn","beef","onion","lime"],["oil","chili","salt"],["lettuce","tomato"],[
			[step("压延",["corn"]),step("煎制",["corn"]),step("包裹",["corn","beef","onion","lime","oil","chili","salt"])],
			[step("切分",["beef"]),step("煎制",["beef","oil","chili","salt"]),step("包裹",["corn","beef","onion","lime","oil","chili","salt"])]
		],"包裹")]))
	out.append(archive("fish_chips","炸鱼薯条","英国","金黄鱼片外层酥脆，旁边是条状薯块。鲜咸、油香。","炸鱼薯条是英国常见的外带食品，通常以鱼和炸薯条搭配。",[
		variant(["cod","potato","flour"],["oil","salt"],["lemon","vinegar","water","tartar"],[
			[step("切分",["cod"]),step("包裹",["cod","flour"]),step("油炸",["cod","flour","oil"])],
			[step("切分",["potato"]),step("油炸",["potato","oil"])],
			[step("混合",["cod","flour","potato","oil","salt"])]
		],"混合")]))
	out.append(archive("fruit_yogurt","水果酸奶杯","跨地区饮食","透明杯中柔滑白色凝乳与鲜亮果肉分层，酸甜清爽。","酸奶与水果可以按季节和地域改变搭配，是常见的冷食组合。",[
		variant(["yogurt","apple","berry"],[],["sugar","granola"],[[step("切分",["apple"]),step("分层",["yogurt","apple","berry"])]],"分层"),
		variant(["milk","apple","berry"],["yeast"],["sugar","granola"],[
			[step("发酵",["milk","yeast"]),step("分层",["milk","yeast","apple","berry"])],
			[step("切分",["apple"]),step("分层",["milk","yeast","apple","berry"])]
		],"分层")]))
	out.append(archive("icecream_cup","芒果冰淇淋杯","跨地区饮食","冷冻乳脂食品与金色果块搭配，甜味明显、质地绵密。","冷冻乳制甜品可以搭配不同水果，形成多样的地方和季节风味。",[
		variant(["milk","cream","mango"],["sugar"],[],[
			[step("搅拌",["milk","cream","sugar"]),step("冷冻",["milk","cream","sugar"]),step("分层",["milk","cream","sugar","mango"])],
			[step("切分",["mango"]),step("分层",["milk","cream","sugar","mango"])]
		],"分层")]))
	return out
