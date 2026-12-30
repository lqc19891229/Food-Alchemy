extends RefCounted
# Each rule matches exact unordered input identities. Result items are ordinary
# inventory foods, so they can be inputs to further rules or flavour synthesis.
const OPERATIONS=["切分","压延","嫩化","蒸煮","烘焙","煎制","研磨","发酵","脱水","分离","乳化","冷冻"]
const PARAMETRIC=["蒸煮","烘焙","煎制","发酵","脱水","冷冻"]
const THERMAL=["蒸煮","烘焙","煎制"]
const DEVICES={"切分":"物质重构仪","压延":"物质重构仪","嫩化":"物质重构仪","研磨":"物质重构仪","蒸煮":"热力反应舱","烘焙":"热力反应舱","煎制":"热力反应舱","发酵":"生化反应罐","脱水":"分子分离器","分离":"分子分离器","乳化":"融合反应炉","冷冻":"低温结晶舱"}
var data
var rules:Dictionary={}
var output_rules:Dictionary={}
var derived_ids:Array=[]
var all_rules:Array=[]

func _init(d,old_processes:Dictionary):
	data=d
	for id in data.items:
		var m=data.items[id]
		if m.kind in ["base","food"]: ensure_profile(id)
	# Import the 11 existing products without altering archive conditions.
	for key in old_processes:
		var parts=key.split("|")
		var id=old_processes[key]
		var m=data.items[id]
		register_rule(parts[0],[parts[1]],id,m.name,m.texture,m.form,{},[],true)
	# Explicit multi-stage paths. A side product never receives duplicate seasoning.
	var rows=[
		["potato","切分","potato_sticks","马铃薯条","紧密","切条"],
		["potato","蒸煮","boiled_potato","熟马铃薯","软糯","熟制"],
		["boiled_potato","研磨","mashed_potato","土豆泥","顺滑","泥状"],
		["potato","压延","potato_slices","马铃薯薄片","薄韧","薄片"],
		["mashed_potato","脱水","potato_powder","土豆粉","粉质","粉末"],
		["dough","压延","dough_sheet","麦制面片","薄韧","薄片"],
		["dough_sheet","切分","noodles","生面条","柔韧","条状"],
		["noodles","蒸煮","cooked_noodles","熟面条","软糯","熟制"],
		["dough","发酵","fermented_dough","发酵面团","松软","发酵",{"sou":1}],
		["fermented_dough","烘焙","bread","发酵面包","酥松","烘焙",{"aro":1}],
		["bread","切分","bread_slice","面包片","酥松","薄片"],
		["bread_slice","烘焙","toast","吐司","清脆","烘焙",{"aro":1}],
		["b07_veg","压延","pastry_sheet","酥皮薄片","薄韧","薄片"],
		["b09_mea","发酵","yogurt","酸奶","顺滑","发酵",{"sou":1}],
		["cheese_curd","发酵","cheese","熟成奶酪","柔润","发酵",{"aro":1}],
		["b09_mea","脱水","milk_powder","奶粉","粉质","粉末"],
		["cream","冷冻","frozen_cream","冻奶油","紧密","冷冻"],
		["b09_veg","发酵","soy_yogurt","豆乳酸酪","顺滑","发酵",{"sou":1}],
		["b03_veg","发酵","fermented_tofu","发酵豆腐","软嫩","发酵",{"uma":1}],
		["b14_veg","发酵","pickled_cabbage","发酵白菜","清脆","发酵",{"sou":1}],
		["cut_cabbage","发酵","pickled_shreds","酸白菜丝","清脆","发酵",{"sou":1}],
		["cucumber","发酵","pickled_cucumber","酸黄瓜","清脆","发酵",{"sou":1}],
		["b10_veg","研磨","rice_flour","米粉","粉质","粉末"],
		["rice_flour","蒸煮","rice_cake","米糕","软糯","熟制"],
		["cooked_rice","脱水","dried_rice","脱水米粒","清脆","干燥"],
		["cornmeal","蒸煮","polenta","玉米糊","软糯","熟制"],
		["oats","蒸煮","oat_porridge","燕麦粥","软糯","熟制"],
		["b12_veg","蒸煮","rice_cake_chewy","蒸年糕","软糯","熟制"],
		["flour","发酵","flour_starter","麦粉发酵基料","黏软","发酵",{"sou":1}],
		["b05_mea","蒸煮","meatball","熟肉丸","弹性","熟制"],
		["b03_pou","煎制","chicken_patty","禽肉饼","紧实","煎制",{"aro":1}],
		["b04_mea","烘焙","roast_beef","焙烤牛肉","紧实","烘焙",{"aro":1}],
		["roast_beef","切分","roast_beef_slice","焙烤牛肉片","紧实","薄片"],
		["beef_strips","脱水","beef_jerky","牛肉干","粗韧","干燥",{"aro":1}],
		["b01_mea","切分","pork_slices","猪肉片","紧实","薄片"],
		["pork_slices","煎制","fried_pork","煎猪肉片","紧实","煎制",{"aro":1}],
		["b02_mea","烘焙","roast_pork","烘焙五花肉","肥嫩","烘焙",{"aro":1}],
		["lamb","煎制","lamb_steak","煎羊肉排","柔韧","煎制",{"aro":1}],
		["b01_pou","烘焙","roast_chicken_leg","烤鸡腿","紧实","烘焙",{"aro":1}],
		["b04_pou","切分","chicken_strips","鸡肉条","柔韧","切条"],
		["chicken_strips","脱水","chicken_jerky","鸡肉干","粗韧","干燥"],
		["b02_pou","烘焙","roast_duck","烤鸭肉","肥嫩","烘焙",{"aro":1}],
		["turkey","烘焙","roast_turkey","烤火鸡肉","紧实","烘焙",{"aro":1}],
		["whitefish","切分","fish_fillet","鳕鱼片","软嫩","薄片"],
		["fish_fillet","蒸煮","steamed_fish","蒸鳕鱼片","软嫩","熟制"],
		["b01_sea","研磨","fish_paste","鱼糜","软嫩","泥状"],
		["fish_paste","蒸煮","fish_ball","鱼丸","弹性","熟制"],
		["sliced_salmon","煎制","seared_salmon","煎鲑鱼片","肥嫩","煎制",{"aro":1}],
		["tuna","切分","tuna_slice","金枪鱼片","紧实","薄片"],
		["b05_sea","蒸煮","cooked_shrimp","熟虾仁","弹性","熟制"],
		["b04_sea","蒸煮","cooked_crab","熟蟹肉","柔韧","熟制"],
		["squid","切分","squid_rings","鱿鱼圈","弹性","环状"],
		["clam","蒸煮","cooked_clam","熟贝肉","弹性","熟制"],
		["egg","蒸煮","egg_custard","蛋羹","软嫩","熟制"],
		["egg","煎制","fried_egg","煎蛋","软嫩","煎制",{"aro":1}],
		["egg_white","蒸煮","set_white","凝固蛋白","弹性","熟制"],
		["egg_yolk","蒸煮","set_yolk","熟蛋黄","粉质","熟制"],
		["b01_veg","研磨","bean_protein_powder","豆蛋白粉","粉质","粉末"],
		["blackbeans","蒸煮","cooked_blackbeans","熟黑豆","软糯","熟制"],
		["chickpeas","蒸煮","cooked_chickpeas","熟鹰嘴豆","软糯","熟制"],
		["b04_veg","煎制","seared_veg_meat","煎素肉","柔韧","煎制"],
		["sweetpotato","烘焙","roast_sweetpotato","烤红薯","软糯","烘焙"],
		["carrot","切分","carrot_dice","胡萝卜丁","清脆","切丁"],
		["carrot_dice","蒸煮","cooked_carrot","熟胡萝卜丁","软嫩","熟制"],
		["cassava","蒸煮","cooked_cassava","熟木薯","软糯","熟制"],
		["tomato","切分","tomato_dice","番茄丁","水润","切丁"],
		["tomato","研磨","tomato_puree","番茄泥","顺滑","泥状"],
		["tomato_puree","脱水","tomato_concentrate","浓缩番茄泥","黏软","浓缩"],
		["onion","切分","onion_rings","洋葱圈","清脆","环状"],
		["onion_rings","煎制","seared_onion","煎洋葱","柔润","煎制",{"aro":1}],
		["b11_veg","切分","bamboo_slices","竹笋片","清脆","薄片"],
		["b13_veg","切分","celery_dice","芹菜丁","清脆","切丁"],
		["lettuce","切分","lettuce_shreds","生菜丝","水润","切丝"],
		["apple","切分","apple_slice","苹果片","清脆","薄片"],
		["apple_slice","脱水","dried_apple","苹果干","粗韧","干燥"],
		["mango","研磨","mango_puree","芒果泥","顺滑","泥状"],
		["mango_puree","冷冻","mango_sorbet","芒果雪葩","软糯","冷冻"],
		["grape","脱水","raisins","葡萄干","柔韧","干燥"],
		["lemon","切分","lemon_slice","柠檬片","水润","薄片"],
		["avocado","研磨","avocado_paste","鳄梨泥","顺滑","泥状"],
		["almond","研磨","almond_meal","杏仁粉","粉质","粉末"],
		["almond","烘焙","roast_almond","烤杏仁","清脆","烘焙",{"aro":1}],
		["sesame","烘焙","roast_sesame","烤芝麻","清脆","烘焙",{"aro":1}],
		["peanut","研磨","peanut_paste","花生酱坯","顺滑","泥状"],
		["peanut","烘焙","roast_peanut","烤花生","清脆","烘焙",{"aro":1}],
		["b04_fun","切分","king_oyster_slice","鸡腿菇片","柔韧","薄片"],
		["king_oyster_slice","煎制","seared_mushroom","煎菌菇片","柔润","煎制"],
		["b13_fun","脱水","dried_shiitake","香菇干","粗韧","干燥"],
		["dried_shiitake","研磨","shiitake_powder","香菇粉","粉质","粉末"],
		["b14_fun","蒸煮","cooked_oyster","熟平菇","柔润","熟制"],
		["b11_fun","脱水","dried_wood_ear","木耳干","粗韧","干燥"],
		["butter","冷冻","frozen_butter","结晶黄油","紧密","冷冻"]
	]
	for r in rows:
		register_rule(r[1],[r[0]],r[2],r[3],r[4],r[5],r[6] if r.size()>6 else {})
	# Exact multi-material reactions, including sequential and side products.
	register_rule("煎制",["potato_sticks","b06_veg"],"fries","薯条","清脆","煎制",{"aro":1})
	register_rule("煎制",["potato_slices","b06_veg"],"chips","薯片","清脆","煎制",{"aro":1})
	register_rule("煎制",["fish_fillet","b06_veg"],"fried_fish","煎炸鳕鱼","酥松","煎制",{"aro":1})
	register_rule("乳化",["egg_yolk","b06_veg","sou"],"mayonnaise","蛋黄酱","顺滑","乳化")
	register_rule("乳化",["b09_mea","cream","swe"],"icecream_base","冰淇淋基料","顺滑","乳化")
	register_rule("冷冻",["icecream_base"],"icecream","冰淇淋","软糯","冷冻")
	register_rule("乳化",["avocado_paste","sou"],"guacamole","鳄梨酱","顺滑","乳化")
	register_rule("乳化",["chickpea_paste","tahini","olive_oil"],"hummus_spread","鹰嘴豆泥酱","顺滑","乳化")
	register_rule("发酵",["cut_cabbage","spi","sal"],"kimchi","辣泡菜","清脆","发酵",{"sou":1})
	register_rule("烘焙",["pastry_sheet","butter"],"croissant","夹脂酥卷","酥松","烘焙",{"aro":1})
	register_rule("乳化",["tomato_concentrate","sal","aro"],"tomato_sauce","番茄酱","顺滑","乳化")
	register_rule("乳化",["peanut_paste","b06_veg"],"peanut_butter","花生酱","顺滑","乳化")
	register_rule("分离",["b09_mea"],"skim_milk","低脂乳","顺滑","分离",{},[["milk_fat","乳脂","油润","分离"]])
	register_rule("分离",["b09_veg"],"filtered_soy","过滤豆乳","顺滑","分离",{},[["okara","豆渣","粗韧","分离"]])
	register_rule("分离",["apple"],"apple_juice","苹果汁","流动","分离",{},[["apple_pomace","苹果渣","粗韧","分离"]])
	register_rule("分离",["grape"],"grape_juice","葡萄汁","流动","分离",{},[["grape_pomace","葡萄渣","粗韧","分离"]])
	register_rule("分离",["lemon"],"lemon_juice","柠檬汁","流动","分离",{},[["lemon_peel","柠檬皮渣","粗韧","分离"]])
	register_rule("脱水",["okara"],"okara_powder","豆渣粉","粉质","粉末")
	register_rule("脱水",["apple_pomace"],"apple_fiber","苹果纤维干","粗韧","干燥")
	register_rule("脱水",["grape_pomace"],"grape_fiber","葡萄纤维干","粗韧","干燥")
	register_rule("冷冻",["grape_juice"],"grape_ice","葡萄冰晶","紧密","冷冻")
	# Parameter-dependent beef roast variants (same input/operation).
	var roast=rules[rule_key("烘焙",["b04_mea"])]
	add_variant(roast,"deep_roast_beef","深度焙烤牛肉","紧实","深焙",{"aro":2})
	add_variant(roast,"wet_roast_beef","湿热牛肉","软嫩","湿热",{"aro":1})
	# A failed high-energy heat reaction has no usable source identity.
	data.items["char_sample"]={"id":"char_sample","base_id":"char_sample","name":"焦化残样","kind":"food","texture":"粗韧","form":"焦化","inputs":[],"mods":[],"cap":0,"tags":["实验残样"],"flavors":{"bit":2},"profile":{"water":5,"firmness":95,"porosity":10},"composition":{}}

func ensure_profile(id:String):
	var m=data.items[id]
	if m.has("profile"):return
	var comp={}
	if m.kind=="base" or m.kind=="food":
		for x in m.inputs:
			if not data.items.has(x):continue
			var xitem=data.items[x]
			if xitem.kind=="structure":comp[x]=comp.get(x,0)+1
			elif xitem.kind in ["base","food"]:
				ensure_profile(x)
				for k in xitem.composition:comp[k]=comp.get(k,0)+xitem.composition[k]
	var total=0
	for v in comp.values():total+=v
	m.composition=comp
	m.profile={"water":int(round(100.0*comp.get("aqu",0)/maxi(1,total))),"firmness":texture_firmness(m.texture),"porosity":10}
	if not m.has("form"):m.form="原始"
	# Existing processing records are initialized again from input when registered.

func texture_firmness(t:String)->int:
	return {"紧实":80,"紧密":80,"粗韧":70,"柔韧":60,"清脆":75,"弹性":55,"柔润":35,"肥嫩":45,"软嫩":30,"软糯":25,"顺滑":10,"油润":15,"流动":0,"酥松":40,"粉质":15,"薄韧":40,"松软":20,"黏软":25}.get(t,45)

func rule_key(op:String,inputs:Array)->String:
	var order=inputs.duplicate();order.sort()
	return op+"|"+ "+".join(order)

func make_output(id:String,n:String,texture:String,form:String,inputs:Array,op:String,flavor:Dictionary,cap:int,source:String,side:bool=false):
	var comp={}
	var water=0
	var n_food=0
	var pore_total=0
	for x in inputs:
		var m=data.items[x]
		if m.kind not in ["food","base"]:continue
		ensure_profile(x)
		for k in m.composition:comp[k]=comp.get(k,0)+m.composition[k]
		water+=m.profile.water;pore_total+=m.profile.porosity;n_food+=1
	var porosity=int(round(float(pore_total)/maxi(n_food,1)))
	if op=="蒸煮":water+=20*n_food
	if op in ["烘焙","煎制"]:water-=15*n_food;porosity=40 if texture=="酥松" else 15
	if op=="脱水":water=5*n_food
	if op=="发酵":porosity=35
	if op=="冷冻":porosity=5
	if op=="分离" and side:water=8*n_food
	data.items[id]={"id":id,"base_id":id,"source_id":source,"name":n,"kind":"food","texture":texture,"form":form,"inputs":inputs.duplicate(),"mods":[],"cap":cap,"tags":data.items[source].tags.duplicate(),"flavors":flavor.duplicate(),"composition":comp,"profile":{"water":clampi(int(round(float(water)/maxi(n_food,1))),0,100),"firmness":texture_firmness(texture),"porosity":porosity},"reaction_op":op}
	if not derived_ids.has(id):derived_ids.append(id)

func register_rule(op:String,inputs:Array,id:String,n:String,texture:String,form:String,delta:Dictionary={},sides:Array=[],legacy:bool=false):
	var key=rule_key(op,inputs)
	assert(not rules.has(key),"duplicate reaction "+key)
	var flavor={}
	var src=""
	for x in inputs:
		assert(data.items.has(x),"missing reaction input "+x)
		if src=="" and data.items[x].kind in ["food","base"]:src=x
		flavor=data.sum_flavors(flavor,data.items[x].flavors)
	assert(src!="","reaction needs substrate")
	flavor=data.sum_flavors(flavor,delta)
	var cap=int(data.items[id].cap) if legacy else maxi(2,int(data.items[src].cap))
	if legacy:flavor=data.items[id].flavors.duplicate()
	make_output(id,n,texture,form,inputs,op,flavor,cap,src)
	var side_ids:Array=[]
	for side in sides:
		make_output(side[0],side[1],side[2],side[3],inputs,op,{},2,src,true)
		side_ids.append(side[0])
	# For separation, partition the substrate's structural units between liquid
	# and residual fractions. These are abstract game units, not real mass.
	if op=="分离" and side_ids.size()==1:
		var main_comp=data.items[id].composition.duplicate()
		var side_comp={}
		var solid_keys=["fib","sta","pro"]
		if src=="b09_mea":solid_keys=["lip"]
		for k in solid_keys:
			if main_comp.has(k):
				side_comp[k]=main_comp[k];main_comp.erase(k)
		data.items[id].composition=main_comp
		data.items[side_ids[0]].composition=side_comp
		for output in [id,side_ids[0]]:
			var units=0
			for v in data.items[output].composition.values():units+=v
			data.items[output].profile.water=int(round(100.0*data.items[output].composition.get("aqu",0)/maxi(1,units)))
	var r={"op":op,"inputs":inputs.duplicate(),"primary":id,"sides":side_ids,"variants":[]}
	rules[key]=r;all_rules.append(r);output_rules[id]=r
	for side in side_ids:output_rules[side]=r

func add_variant(r:Dictionary,id:String,n:String,texture:String,form:String,delta:Dictionary):
	var src=r.inputs[0]
	make_output(id,n,texture,form,r.inputs,r.op,data.sum_flavors(data.items[src].flavors,delta),data.items[src].cap,src)
	r.variants.append(id);output_rules[id]=r

func compatible_ops(ids:Array)->Array:
	var roots:Array=[]
	for id in ids:
		if not data.items.has(id):return []
		roots.append(data.items[id].base_id)
	var result:Array=[]
	for op in OPERATIONS:
		if rules.has(rule_key(op,roots)):result.append(op)
	return result

# Parameter values are fictional game units. Preview never spends items.
func plan(ids:Array,op:String,intensity:int=50,cycle:int=50,humidity:int=50)->Dictionary:
	if ids.is_empty():return {"ok":false,"reason":"请放入反应材料。"}
	var roots:Array=[];var mods:Array=[]
	for id in ids:
		if not data.items.has(id):return {"ok":false,"reason":"未知材料。"}
		roots.append(data.items[id].base_id)
		mods.append_array(data.items[id].mods)
	var r=rules.get(rule_key(op,roots),{})
	if r.is_empty():return {"ok":false,"reason":"当前材料与工艺不匹配。"}
	var dose=int(round(float(intensity)*cycle/50.0))
	var product:String=r.primary
	if op in PARAMETRIC:
		if dose<25:return {"ok":false,"reason":"反应剂量不足，调高强度或周期。"}
		if op=="脱水" and humidity>65:return {"ok":false,"reason":"舱内湿度过高，无法脱水。"}
		if op=="蒸煮" and humidity<25:return {"ok":false,"reason":"湿度不足，无法完成湿热反应。"}
		if op in THERMAL and dose>95:return {"ok":true,"outputs":{"char_sample":1},"primary":"char_sample","reason":"能量过量：预计焦化并损失样品。","dose":dose}
		if dose>95:return {"ok":false,"reason":"反应剂量超出稳定区间。"}
		if r.primary=="roast_beef":
			if humidity>=75:product="wet_roast_beef"
			elif dose>=65:product="deep_roast_beef"
	if mods.size()>int(data.items[product].cap):return {"ok":false,"reason":"产物强化容量不足，无法保留当前风味。"}
	if not mods.is_empty():
		product=data.predict([product]+mods)
		if product=="":return {"ok":false,"reason":"当前风味无法转移。"}
	var outputs={product:1}
	for side in r.sides:outputs[side]=int(outputs.get(side,0))+1
	return {"ok":true,"outputs":outputs,"primary":product,"reason":"反应条件匹配。","dose":dose}

func parameters_for(id:String)->Array:
	if id=="deep_roast_beef":return [75,50,50]
	if id=="wet_roast_beef":return [50,50,80]
	if id=="char_sample":return [100,100,50]
	return [50,50,50]
