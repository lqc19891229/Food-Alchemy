extends "res://scripts/v01/data.gd"
# V0.3 chemistry: recipes are discovered from quantitative, unordered base mixtures.
var mixture_recipes:Dictionary={}
var ingredient_ids:Array=[]
const BASE_NAMES=["致密蛋白","脂蛋白","软质蛋白","纤维蛋白","蛋白凝胶","浓缩脂质","酥质基质","脂质纤维","乳化基质","致密淀粉","淀粉纤维","水合淀粉","致密纤维","水合纤维","流体基质"]

func _init():
	super()
	# Keep the tested base/compound/flavor recipes, replace V0.2's coded food recipes.
	for id in items.keys():
		if items[id].kind in ["food","code"]:
			items.erase(id)
	recipes.clear()
	orders.clear()
	for id in items:
		var m=items[id]
		if m.kind=="base":
			m.name=BASE_NAMES[int(id.substr(1))-1]
			m.flavors={}
		if not m.inputs.is_empty(): recipes[key_for(m.inputs)]=id
	# IDs are stable across V0.2 and V0.3 where the food is the same; all formulas are fictional.
	# id, name, bases, texture, modifier capacity, innate flavors, family
	var rows=[
		["b01_mea","瘦猪肉",[1,1,2],"紧实",2,{"uma":1,"aro":1},"畜肉"],
		["b02_mea","五花肉",[2,2,2,1],"肥嫩",3,{"aro":2},"畜肉"],
		["b04_mea","牛肉",[4,4,1],"柔韧",2,{"uma":1,"aro":1},"畜肉"],
		["lamb","羊肉",[4,4,2],"柔韧",2,{"aro":2},"畜肉"],
		["b08_mea","肥肉",[8,8,6],"柔润",2,{"aro":2},"畜肉"],
		["b03_mea","肉糜",[3,3,2],"软嫩",3,{"aro":1},"畜肉"],
		["b05_mea","肉丸坯",[5,3,1],"弹性",3,{"aro":1},"畜肉"],
		["b01_pou","鸡腿肉",[1,2,5],"肥嫩",2,{"aro":1},"禽肉"],
		["b04_pou","鸡胸肉",[1,1,4],"紧实",2,{"aro":1},"禽肉"],
		["b03_pou","鸡肉糜",[3,3,5],"软嫩",3,{"aro":1},"禽肉"],
		["b02_pou","鸭肉",[2,2,5],"肥嫩",3,{"aro":2},"禽肉"],
		["turkey","火鸡肉",[1,4,5],"柔韧",2,{"aro":1},"禽肉"],
		["b01_sea","鱼肉",[3,3,5,15],"软嫩",3,{"uma":2},"水产"],
		["whitefish","鳕鱼肉",[3,5],"软嫩",3,{"uma":1},"水产"],
		["b02_sea","鲑鱼肉",[3,3,5,2],"肥嫩",3,{"uma":1,"aro":1},"水产"],
		["tuna","金枪鱼肉",[1,1,5],"紧实",2,{"uma":2},"水产"],
		["b05_sea","虾仁",[5,5,4],"弹性",3,{"uma":1},"水产"],
		["b04_sea","蟹肉",[4,5,14],"柔韧",2,{"uma":2},"水产"],
		["squid","鱿鱼",[4,5,5,5],"弹性",2,{"uma":1},"水产"],
		["clam","贝肉",[1,5,14],"弹性",2,{"uma":2},"水产"],
		["egg","全蛋基料",[5,5,9],"顺滑",3,{"aro":1},"蛋类"],
		["egg_white","蛋清",[5,15],"弹性",2,{},"蛋类"],
		["egg_yolk","蛋黄",[2,9,5],"柔润",2,{"aro":1},"蛋类"],
		["b09_mea","牛乳",[9,9,15],"顺滑",3,{"swe":1},"乳品"],
		["cream","奶油",[9,9,6],"顺滑",3,{"aro":1},"乳品"],
		["cheese_curd","芝士坯",[2,2,9],"柔润",3,{"uma":1,"aro":1},"乳品"],
		["butter","黄油",[6,6,9],"油润",2,{"aro":2},"乳品"],
		["flour","小麦粉",[10,10,4],"粉质",2,{},"谷物"],
		["b10_veg","米粒",[10,10,12],"紧密",2,{},"谷物"],
		["cornmeal","玉米粉",[10,10,11],"粉质",2,{"swe":1},"谷物"],
		["dough","面团",[12,12,4],"柔韧",3,{},"谷物"],
		["corn_dough","玉米面团",[12,12,11],"软糯",2,{"swe":1},"谷物"],
		["oats","燕麦颗粒",[10,11,13],"粗韧",2,{},"谷物"],
		["b12_veg","年糕坯",[12,12,10],"软糯",3,{"swe":1},"谷物"],
		["b03_veg","豆腐",[3,3,14],"软嫩",3,{"swe":1},"豆类"],
		["b01_veg","豆蛋白块",[1,1,14],"紧实",2,{"uma":1},"豆类"],
		["b09_veg","豆乳",[9,14,15],"顺滑",3,{"swe":1},"豆类"],
		["chickpeas","鹰嘴豆",[10,3,11],"紧实",2,{"swe":1},"豆类"],
		["blackbeans","黑豆",[10,3,13],"紧实",2,{"uma":1},"豆类"],
		["b04_veg","素肉",[4,4,14],"柔韧",2,{"uma":1},"豆类"],
		["potato","马铃薯",[11,11,12],"紧密",3,{},"根茎"],
		["sweetpotato","红薯",[11,12,14],"软糯",3,{"swe":2},"根茎"],
		["carrot","胡萝卜",[11,11,14],"清脆",2,{"swe":1},"根茎"],
		["cassava","木薯",[10,11,11],"紧密",2,{},"根茎"],
		["b14_veg","白菜",[14,14,13],"水润",2,{"swe":1},"蔬菜"],
		["tomato","番茄",[14,14,15],"水润",3,{"sou":1,"swe":1},"蔬菜"],
		["lettuce","生菜",[14,13,15],"水润",2,{},"蔬菜"],
		["onion","洋葱",[14,11,13],"清脆",2,{"aro":1},"蔬菜"],
		["b11_veg","竹笋",[11,13,13],"清脆",2,{},"蔬菜"],
		["b13_veg","芹菜",[13,13,14],"粗韧",2,{"aro":1},"蔬菜"],
		["cucumber","黄瓜",[14,15,15],"水润",2,{},"蔬菜"],
		["apple","苹果",[11,14,14],"清脆",2,{"swe":1,"sou":1},"水果"],
		["mango","芒果",[12,14,15],"软嫩",2,{"swe":2},"水果"],
		["grape","葡萄",[12,15,15],"水润",2,{"swe":2,"sou":1},"水果"],
		["lemon","柠檬",[11,14,15],"水润",2,{"sou":2},"水果"],
		["avocado","鳄梨",[8,9,14],"柔润",2,{},"水果"],
		["almond","杏仁",[1,6,11],"清脆",2,{"aro":1},"坚果"],
		["sesame","芝麻",[6,11,13],"清脆",2,{"aro":1},"种子"],
		["peanut","花生",[1,6,13],"清脆",2,{"aro":1},"坚果"],
		["b01_fun","菌蛋白块",[1,1,13],"紧实",2,{"uma":1,"aro":1},"菌类"],
		["b04_fun","鸡腿菇",[4,13,14],"柔韧",2,{"uma":1},"菌类"],
		["b13_fun","香菇",[13,13,3],"粗韧",2,{"uma":2,"aro":1},"菌类"],
		["b14_fun","平菇",[13,14,14,14],"水润",2,{"uma":1},"菌类"],
		["b11_fun","木耳",[11,11,13],"清脆",2,{"uma":1},"菌类"],
		["b06_mea","猪油",[6,6,8],"油润",1,{"aro":1},"油脂"],
		["b06_veg","植物油",[6,6,11],"油润",1,{},"油脂"],
		["olive_oil","橄榄油",[6,6,14],"油润",1,{"aro":1},"油脂"],
		["sesame_oil","芝麻油",[6,6,13],"油润",1,{"aro":2},"油脂"],
		["b07_veg","酥皮坯",[7,7,12],"酥松",2,{"aro":1},"谷物"],
		["tahini","芝麻酱基料",[8,8,13],"顺滑",2,{"aro":1},"种子"]
	]
	# Canonical food formulas are registered only once per relative ratio.
	for r in rows:
		var ids:Array=[]
		for i in r[2]: ids.append("b%02d" % i)
		var ratio=ratio_key(ids)
		assert(not mixture_recipes.has(ratio),"Duplicate mixture "+r[0])
		add_item(r[0],r[1],"food",r[5],r[4],[r[6]],r[3],ids)
		mixture_recipes[ratio]=r[0]
		ingredient_ids.append(r[0])

func gcd_int(a:int,b:int)->int:
	while b!=0:
		var t=a%b
		a=b
		b=t
	return a

func ratio_key(ids:Array)->String:
	var counts={}
	for id in ids: counts[id]=int(counts.get(id,0))+1
	var g=0
	for v in counts.values(): g=gcd_int(g,int(v))
	var keys=counts.keys(); keys.sort()
	var parts:Array[String]=[]
	for id in keys: parts.append(id+":"+str(int(int(counts[id])/maxi(g,1))))
	return "|".join(parts)

func is_mixture(ids:Array)->bool:
	if ids.size()<2: return false
	for id in ids:
		if not items.has(id) or items[id].kind!="base":return false
	return true

func predict(ids:Array,bonus:int=0)->String:
	if is_mixture(ids):
		var id=mixture_recipes.get(ratio_key(ids),"")
		if id!="" and ids.size()%items[id].inputs.size()==0:return id
		return ""
	for id in ids:
		if not items.has(id):return ""
	return super.predict(ids,bonus)

func output_count(ids:Array,id:String)->int:
	if id!="" and is_mixture(ids): return int(ids.size()/items[id].inputs.size())
	return 1

# A non-spoiling research scanner counts recipes that contain the selected bases.
func mixture_candidates(ids:Array,limit:int)->int:
	if ids.is_empty():return 0
	for id in ids:
		if not items.has(id) or items[id].kind!="base":return 0
	var count=0
	for id in ingredient_ids:
		var inputs:Array=items[id].inputs
		if inputs.size()>limit or inputs.size()<ids.size():continue
		var matches=true
		for x in ids:
			if inputs.count(x)<ids.count(x):matches=false;break
		if matches:count+=1
	return count
