extends RefCounted
class_name AlchemyData

const STRUCT = ["pro","lip","sta","fib","aqu"]
const FLAVOR = ["spi","num","swe","sou","sal","uma","aro","bit"]
const CODES = ["mea","pou","sea","veg","fun"]
const NAMES = {"pro":"蛋白质","lip":"脂质","sta":"淀粉","fib":"纤维","aqu":"水分","spi":"辣","num":"麻","swe":"甜","sou":"酸","sal":"咸","uma":"鲜","aro":"香","bit":"苦","mea":"畜肉","pou":"禽肉","sea":"水产","veg":"植物","fun":"菌类"}
const COLORS = {"structure":"b6c5d5","flavor":"e9ad64","code":"b99cde","base":"8db9c4","food":"70d6b0","compound":"efad6d"}
var items: Dictionary = {}
var recipes: Dictionary = {}
var orders: Array = []
var known: Dictionary = {}

func _init():
	for t in STRUCT: add_item(t,NAMES[t],"structure",{},0,[],"",[])
	for t in FLAVOR: add_item(t,NAMES[t]+"味元素","flavor",{t:1},0,[],"",[])
	for t in CODES: add_item(t,NAMES[t]+"编码","code",{},0,[],"",[])
	var bases = [
		["高蛋白块","pro","pro","紧实",{"uma":1},2,["瘦猪肉","鸡腿肉","鱼肉块","豆蛋白块","菌蛋白块"]],
		["肉质基质","pro","lip","肥嫩",{"aro":1},2,["五花肉","鸭肉","鲑鱼肉","",""]],
		["软质基质","pro","sta","软嫩",{},3,["肉糜","鸡肉糜","鱼糜","豆腐",""]],
		["纤维蛋白","pro","fib","柔韧",{},2,["牛肉","鸡胸肉","蟹肉","素肉","鸡腿菇"]],
		["蛋白凝胶","pro","aqu","弹性",{},3,["肉丸","蛋白块","虾仁","植物凝胶",""]],
		["浓缩油脂","lip","lip","油润",{"aro":1},1,["猪油","禽油","鱼油","植物油",""]],
		["酥质基质","lip","sta","酥松",{"aro":1},1,["","","","酥皮坯",""]],
		["脂质纤维","lip","fib","柔润",{"aro":1},2,["肥肉","鸭皮","","",""]],
		["乳化基质","lip","aqu","顺滑",{},3,["牛乳","","","豆乳",""]],
		["淀粉块","sta","sta","紧密",{},2,["","","","米粒",""]],
		["脆质基质","sta","fib","清脆",{},1,["","","","竹笋","木耳"]],
		["糊化基质","sta","aqu","软糯",{"swe":1},3,["","","","年糕",""]],
		["高纤维块","fib","fib","粗韧",{},2,["","","","芹菜","香菇"]],
		["植物基质","fib","aqu","水润",{},2,["","","","白菜","平菇"]],
		["纯水基质","aqu","aqu","流动",{},4,["","","","",""]]]
	var code_flavors = [{"aro":1},{"aro":1},{"uma":1},{"swe":1},{"uma":1,"aro":1}]
	for i in range(bases.size()):
		var b = bases[i]
		var base_id = "b%02d" % (i+1)
		add_item(base_id,b[0],"base",b[4],b[5],[],b[3],[b[1],b[2]])
		for j in range(5):
			if b[6][j] != "":
				add_item(base_id+"_"+CODES[j],"合成"+b[6][j],"food",sum_flavors(b[4],code_flavors[j]),b[5],[CODES[j]],b[3],[base_id,CODES[j]])
	var blends = [["mala","麻辣制剂",["spi","num"]],["tangcu","糖醋制剂",["swe","sou"]],["xianxian","咸鲜制剂",["sal","uma"]],["nongxiang","鲜香制剂",["uma","aro"]],["tianxiang","甜香制剂",["swe","aro"]],["bake","焙烤制剂",["bit","aro"]],["jiang","酱香制剂",["xianxian","aro"]],["yuxiang","鱼香制剂",["tangcu","sal","spi"]],["guai","怪味制剂",["tangcu","mala","xianxian"]],["xiansweet","鲜甜制剂",["uma","swe"]]]
	for b in blends:
		var f = {}
		for id in b[2]: f = sum_flavors(f,items[id].flavors)
		add_item(b[0],b[1],"compound",f,0,[],"",b[2])
	# Exact ingredient identities + total flavor requirements. All game-fiction recipes.
	order("麻辣豆腐",["b03_veg"],{"spi":1,"num":1},1,7,"想吃点真正有味道的豆腐。",["mala"])
	order("鲜香虾仁",["b05_sea"],{"uma":2,"aro":1},1,8,"鲜味不要像营养块一样平淡。",["nongxiang"])
	order("浓鲜鱼肉",["b01_sea"],{"uma":2,"aro":1},1,7,"只想要一份鲜香的鱼。",["aro"])
	order("晶甜年糕",["b12_veg"],{"swe":3},1,7,"旧时代的甜点是什么味道？",["swe"])
	order("香煎牛排",["b04_mea"],{"aro":2,"sal":1},1,8,"肉香浓一点，别太复杂。",["aro","sal"])
	order("鲜香菌菇",["b13_fun"],{"uma":2,"aro":2},1,8,"想试试来自旧时代的菌菇。",["nongxiang"])
	order("麻婆豆腐",["b03_veg","b03_mea"],{"spi":2,"num":1,"uma":1,"aro":1},2,15,"记忆中的麻辣豆腐配肉末。",["mala","spi","uma"])
	order("鱼香素肉",["b04_veg"],{"swe":2,"sou":1,"sal":1,"spi":1},2,12,"请复现鱼香，但不需要鱼。",["yuxiang"])
	order("酱香五花肉",["b02_mea"],{"aro":3,"sal":1,"uma":1},2,12,"我想念小时候的红烧肉。",["jiang"])
	order("糖醋虾仁",["b05_sea"],{"swe":2,"sou":2,"uma":1},2,13,"酸甜都要，不能只有一种味道。",["tangcu","tangcu"])
	order("怪味鸡丁",["b04_pou"],{"spi":1,"num":1,"swe":1,"sou":1,"sal":1,"uma":1},3,18,"六味同时出现，挑战你的制剂。",["guai"])
	order("菌鲜海陆宴",["b05_sea","b04_mea","b11_fun"],{"uma":4,"aro":3,"sal":1},3,24,"最终考核：三种不同结构，一餐完整。",["jiang","nongxiang"])

func add_item(id:String,n:String,kind:String,f:Dictionary,cap:int,tags:Array,texture:String,inputs:Array):
	items[id] = {"id":id,"name":n,"kind":kind,"flavors":f.duplicate(true),"cap":cap,"tags":tags.duplicate(),"texture":texture,"inputs":inputs.duplicate(),"base_id":id,"mods":[]}
	if not inputs.is_empty(): recipes[key_for(inputs)] = id

func key_for(arr:Array)->String:
	var s = arr.duplicate(); s.sort(); return "+".join(s)

func sum_flavors(a:Dictionary,b:Dictionary)->Dictionary:
	var f = a.duplicate()
	for k in b: f[k] = f.get(k,0)+b[k]
	return f

func flavor_text(f:Dictionary)->String:
	var arr: Array[String] = []
	for k in FLAVOR:
		if f.get(k,0)>0: arr.append(NAMES[k]+str(f[k]))
	return " · ".join(arr) if not arr.is_empty() else "无风味"

func order(n:String,foods:Array,req:Dictionary,star:int,pay:int,quote:String,mods:Array):
	var raw:Array = []
	for id in foods+mods: raw.append_array(flatten(id))
	orders.append({"name":n,"foods":foods,"req":req,"star":star,"pay":pay,"quote":quote,"raw":raw,"mods":mods})

func flatten(id:String)->Array:
	if items[id].inputs.is_empty(): return [id]
	var result:Array = []
	for it in items[id].inputs: result.append_array(flatten(it))
	return result

func predict(ids:Array,bonus:int=0)->String:
	if ids.size()<2: return ""
	var exact = recipes.get(key_for(ids),"")
	if exact != "": return exact
	var food_id = ""; var mods:Array = []
	for id in ids:
		if items[id].kind == "food":
			if food_id != "": return ""
			food_id = id
		elif items[id].kind in ["flavor","compound"]: mods.append(id)
		else: return ""
	if food_id == "" or mods.is_empty(): return ""
	var orig = items[food_id]
	var total:Array = orig.mods + mods
	if total.size()>int(orig.cap)+bonus: return ""
	total.sort()
	var root = orig.base_id
	var out = root+"@"+".".join(total)
	if not items.has(out):
		var item:Dictionary = items[root].duplicate(true)
		item.id=out; item.mods=total; item.inputs=[root]+total
		var names:Array = []
		for mod in total:
			item.flavors=sum_flavors(item.flavors,items[mod].flavors)
			names.append(items[mod].name.replace("元素","").replace("制剂",""))
		item.name="·".join(names)+" "+items[root].name.trim_prefix("合成")
		items[out]=item
	return out

func matches(ids:Array,o:Dictionary)->bool:
	if ids.size()!=o.foods.size(): return false
	var identities:Array = []; var f:Dictionary = {}
	for id in ids:
		if not items.has(id) or items[id].kind!="food": return false
		identities.append(items[id].base_id)
		f = sum_flavors(f,items[id].flavors)
	if key_for(identities)!=key_for(o.foods): return false
	for k in o.req:
		if f.get(k,0)<o.req[k]: return false
	return true
