extends RefCounted
class_name MatrixRestoration
const Data = preload("res://scripts/v03/matrix_data.gd")
const OPS = ["混合","包裹","分层"]
const PROCESS = ["切分","压延","嫩化","蒸煮","烘焙","煎制","研磨"]
var data = Data.new()
var archives:Array = []
var processes:Dictionary = {}

func _init():
	# Processing creates a distinct item root, preserving inherited flavors and capacity.
	register_process("cut_tofu","b03_veg","切分","豆腐丁","软嫩","切丁")
	register_process("cut_cabbage","b14_veg","切分","碎白菜","水润","切碎")
	register_process("wrapper","b10","压延","薄面皮","薄韧","薄片")
	register_process("tender_pork","b01_mea","嫩化","嫩化瘦猪肉","软嫩","嫩化")
	register_process("cooked_rice","b10_veg","蒸煮","熟米饭","软糯","熟制")
	register_process("sliced_salmon","b02_sea","切分","鲑鱼片","肥嫩","薄片")
	register_process("bun","dough","烘焙","汉堡面包","酥松","烘焙")
	register_process("patty","b03_mea","煎制","肉饼","紧实","煎制")
	register_process("chickpea_paste","chickpeas","研磨","鹰嘴豆泥","顺滑","研磨")
	register_process("taco_shell","corn_dough","烘焙","玉米饼皮","柔韧","烘焙")
	register_process("beef_strips","b04_mea","切分","牛肉条","柔韧","切条")
	archives = [
		{"id":"mapo","name":"麻婆豆腐","code":"F-001","region":"中国","persona":"林小满 · 食品档案志愿者",
		"clue":"白色小方块与细碎肉粒混在一起，红色汁液包裹表面。记录中反复出现「麻」「辣」「鲜」。",
		"hints":["主体由软质蛋白和水合纤维合成，质地软嫩，形态为小方块。","辅料可使用肉糜或菌蛋白块。两者混合成菜。","目标：辣2–3、麻1–2、鲜1–3、香1–3；避免苦味。"],
		"op":"混合","roles":[role("主体",["b03_veg"],["软嫩"],"切丁"),role("辅料",["b03_mea","b03_pou","b01_fun"],["软嫩","紧实"],"")],
		"flavor":{"spi":[2,3],"num":[1,2],"uma":[1,3],"aro":[1,3],"bit":[0,0]},
		"supply":{"pro":3,"sta":3,"veg":2,"mea":2,"fun":1,"spi":3,"num":2,"uma":2,"aro":2,"sal":1},
		"reaction":"舌头在跳舞……原来「麻」不是设备故障！可以再来一口吗？",
		"memory":"第一次认识刺激性风味，旧时代的餐桌开始有了温度。"},
		{"id":"dumpling","name":"饺子","code":"F-002","region":"中国","persona":"阿禾 · 城市档案管理员",
		"clue":"节日前，一家人把薄薄的皮折起，里面藏着肉和切碎的蔬菜。食物呈一只小月牙。",
		"hints":["面皮是淀粉基质的薄片：先合成致密淀粉，再用压延工序。","肉糜放入核心，切碎的白菜作为配料，最后包裹。","目标：咸1–2、鲜1–3、香1–3；避免苦味。"],
		"op":"包裹","roles":[role("外层",["b10"],["薄韧"],"薄片"),role("核心",["b03_mea","b03_pou"],["软嫩"],""),role("配料",["b14_veg"],["水润"],"切碎")],
		"flavor":{"sal":[1,2],"uma":[1,3],"aro":[1,3],"bit":[0,0]},
		"supply":{"sta":4,"pro":2,"mea":2,"pou":1,"fib":2,"aqu":2,"veg":2,"sal":2,"uma":2,"aro":2},
		"reaction":"原来食物可以把另一种食物藏起来。古代人说的团圆，也藏在这里吗？",
		"memory":"一只小小的饺子，唤回了曾经围坐在一起的节日。"},
		{"id":"pork","name":"红烧肉","code":"F-003","region":"中国","persona":"周叔 · 合成食品维修员",
		"clue":"红亮的肉块有相间的瘦层和脂层，记录写着肥而不腻、软糯醇香，带些甜味。",
		"hints":["瘦层需要瘦猪肉，以嫩化工序改良质感。","脂层由脂质纤维和浓缩脂质合成肥肉。采用分层装配。","目标：甜2–3、咸1–2、鲜1–3、香3–4；避免苦味。"],
		"op":"分层","roles":[role("瘦层",["b01_mea"],["软嫩"],"嫩化"),role("脂层",["b08_mea"],["柔润"],"")],
		"flavor":{"swe":[2,3],"sal":[1,2],"uma":[1,3],"aro":[3,4],"bit":[0,0]},
		"supply":{"pro":3,"lip":2,"fib":2,"mea":3,"swe":3,"sal":2,"uma":1,"aro":1},
		"reaction":"我一直以为吃饭就是补充能量。现在好像明白，为什么他们愿意等一道菜那么久。",
		"memory":"味道与等待，重新成为生活的一部分。"}
	]

	archives.append_array([
		{"id":"sushi","name":"鲑鱼寿司","code":"F-004","region":"日本","persona":"遥 · 海洋档案研究员",
		"clue":"软糯米粒托着一片橙色鱼肉，记录提到微酸、鲜美与清爽。",
		"hints":["米粒蒸煮成米饭，鲑鱼切成薄片。","米饭和鲑鱼片分层装配。","目标：酸1–2、鲜1–3、香1–3；避免苦味。"],
		"op":"分层","roles":[role("底层",["b10_veg"],["软糯"],"熟制"),role("上层",["b02_sea"],["肥嫩"],"薄片")],
		"flavor":{"sou":[1,2],"uma":[1,3],"aro":[1,3],"bit":[0,0]},
		"supply":{},"reaction":"原来鲜味不需要浓烈的香气掩盖，海洋仿佛就在餐桌上。","memory":"一小块米饭与鱼肉，复原了海洋与农业的相遇。"},
		{"id":"burger","name":"汉堡","code":"F-005","region":"美国","persona":"艾米 · 街头文化收藏家",
		"clue":"两片蓬松面包夹住焦香肉饼与清脆叶菜，可直接用手拿起。",
		"hints":["小麦面团烘焙为面包，肉糜煎制为肉饼。","面包、肉饼、生菜分层排列。","目标：咸1–2、鲜1–3、香2–4；避免苦味。"],
		"op":"分层","roles":[role("外层",["dough"],["酥松"],"烘焙"),role("核心",["b03_mea"],["紧实"],"煎制"),role("配料",["lettuce"],["水润"],"")],
		"flavor":{"sal":[1,2],"uma":[1,3],"aro":[2,4],"bit":[0,0]},
		"supply":{},"reaction":"竟然可以把一整顿饭拿在手里！每一层都有不一样的口感。","memory":"街头饮食的便捷与层次被重新发现。"},
		{"id":"hummus","name":"鹰嘴豆泥","code":"F-006","region":"中东地区","persona":"努尔 · 家庭餐桌研究者",
		"clue":"一碗细滑的浅色豆泥，芝麻的香气与油润感交融，带着一点酸。",
		"hints":["鹰嘴豆研磨成泥，需要芝麻酱基料和橄榄油。","三种食材使用混合工艺。","目标：酸1–2、咸1–2、香1–3；避免苦味。"],
		"op":"混合","roles":[role("主体",["chickpeas"],["顺滑"],"研磨"),role("制剂",["tahini"],["顺滑"],""),role("油脂",["olive_oil"],["油润"],"")],
		"flavor":{"sou":[1,2],"sal":[1,2],"aro":[1,3],"bit":[0,0]},
		"supply":{},"reaction":"没有肉，也可以如此浓香。原来共享一碗食物本身就是一种记忆。","memory":"温润的豆泥重新连接了不同餐桌的习惯。"},
		{"id":"taco","name":"牛肉塔可","code":"F-007","region":"墨西哥","persona":"索菲亚 · 城市饮食巡访员",
		"clue":"一张玉米薄饼折成开放的弧形，包着肉条与蔬菜，有鲜、辣、酸的味道。",
		"hints":["玉米面团烘焙成饼皮，牛肉切条。","饼皮、牛肉条、生菜采用包裹工艺。","目标：辣1–2、酸1–2、鲜1–3、香1–3；避免苦味。"],
		"op":"包裹","roles":[role("饼皮",["corn_dough"],["柔韧"],"烘焙"),role("核心",["b04_mea"],["柔韧"],"切条"),role("配料",["lettuce"],["水润"],"")],
		"flavor":{"spi":[1,2],"sou":[1,2],"uma":[1,3],"aro":[1,3],"bit":[0,0]},
		"supply":{},"reaction":"酸辣在嘴里一起亮起来了！原来同一种包裹结构也能承载不同文化。","memory":"玉米薄饼与鲜明风味复原了跨代的街头记忆。"}
	])
	# Free baseline raw stock supports sandbox discovery, no codes exist as inventory.
	for a in archives:
		a.supply={}
		for id in Data.STRUCT: a.supply[id]=18
		for id in Data.FLAVOR: a.supply[id]=5
		var clues:Array[String]=[]
		for r in a.roles:
			var id=r.ids[0]
			var item=data.items[id]
			if item.kind=="food" and item.inputs.size()>=2:
				var ns:Array[String]=[]
				for k in item.inputs: ns.append(data.items[k].name)
				clues.append(item.name+"＝"+"＋".join(ns))
		a.hints.append("配方定位："+"；".join(clues))

func role(n:String,ids:Array,textures:Array,form:String)->Dictionary:
	return {"name":n,"ids":ids,"textures":textures,"form":form}

func register_process(id:String,source:String,op:String,n:String,texture:String,form:String):
	var item:Dictionary=data.items[source].duplicate(true)
	item.id=id; item.base_id=id; item.source_id=source; item.name=n
	item.kind="food"; item.texture=texture; item.form=form; item.inputs=[source]
	if id=="wrapper": item.cap=1
	data.items[id]=item
	processes[op+"|"+source]=id

func process(id:String,op:String)->String:
	if not data.items.has(id): return ""
	var m=data.items[id]
	var root=m.base_id
	var result=processes.get(op+"|"+root,"")
	if result=="" or m.mods.is_empty(): return result
	return data.predict([result]+m.mods)

func restore_id(id:String)->bool:
	if data.items.has(id): return true
	var parts=id.split("@")
	if parts.size()!=2 or not data.items.has(parts[0]): return false
	var args:Array=[parts[0]]
	for mod in parts[1].split("."):
		if not data.items.has(mod): return false
		args.append(mod)
	return data.predict(args)==id

func evaluate(index:int,assigned:Array,op:String)->Dictionary:
	var a=archives[index]
	var identity_hits=0
	var texture_hits=0
	var feedback:Array[String]=[]
	var sum:Dictionary={}
	for i in range(a.roles.size()):
		var r=a.roles[i]
		var id=assigned[i] if i<assigned.size() else ""
		if id=="" or not data.items.has(id):
			feedback.append(r.name+"：缺少样品。")
			continue
		var m=data.items[id]
		var source=m.get("source_id",m.base_id)
		var identity_ok=source in r.ids
		if identity_ok: identity_hits+=1
		else: feedback.append(r.name+"：食材类别与档案线索不一致。")
		var texture_ok=m.texture in r.textures and (r.form=="" or m.get("form","")==r.form)
		if texture_ok and identity_ok: texture_hits+=1
		elif identity_ok: feedback.append(r.name+"：质感或形态还需加工。")
		sum=data.sum_flavors(sum,m.flavors)
	var op_ok=op==a.op
	if not op_ok: feedback.append("结构：装配方式与历史描述不一致。")
	var n=a.roles.size()
	var structure=int(round(40.0*(identity_hits+int(op_ok))/(n+1)))
	var texture=int(round(25.0*texture_hits/n))
	var flavor_points=0.0
	var essentials_ok=true
	for k in a.flavor:
		var bounds=a.flavor[k]; var v=int(sum.get(k,0))
		if v<bounds[0] or (bounds[1]==0 and v>0): essentials_ok=false
		if v>=bounds[0] and v<=bounds[1]: flavor_points+=1.0
		elif v<bounds[0]:
			feedback.append(Data.NAMES[k]+"味不足。")
			if bounds[0]>0: flavor_points+=float(v)/bounds[0]
		else:
			feedback.append(Data.NAMES[k]+"味过强。")
			flavor_points+=float(bounds[1])/maxi(v,1)
	var flavor=int(round(35.0*flavor_points/a.flavor.size()))
	var score=structure+texture+flavor
	var complete=identity_hits==n and op_ok and texture_hits==n and essentials_ok and score>=85
	if feedback.is_empty(): feedback.append("档案中的结构、质感与风味全部匹配。")
	return {"score":score,"structure":structure,"texture":texture,"flavor":flavor,"feedback":feedback,"total":sum,"complete":complete}
