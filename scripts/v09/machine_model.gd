extends RefCounted
const Tissue=preload("res://scripts/v08/tissue_model.gd")
const SIZE=10
const LIMIT=120
const DIRS=[Vector2i(1,0),Vector2i(0,1),Vector2i(-1,0),Vector2i(0,-1)]
const DEVICE_NAMES={"input":"供料器","belt":"传输器","bond":"成键器","break":"解键器","polymer":"组装器","split":"分离器","tissue":"组织构建器","output":"入库 / 打印机"}
const SHORT={"input":"供","belt":"传","bond":"键","break":"解","polymer":"组","split":"分","tissue":"织","output":"出"}
const ENERGY={"input":1,"belt":1,"bond":3,"break":3,"polymer":4,"split":1,"tissue":5,"output":1}
const LESSONS=["water","starch","fat","gel","factory"]
var chemistry=Tissue.new()

func lesson_ids()->Array:return LESSONS.duplicate()
func device_names()->Dictionary:return DEVICE_NAMES.duplicate()
func device_short(t:String)->String:return SHORT.get(t,"?")
func side_port(t:String)->bool:return t=="split"
func sink_device(t:String)->bool:return t=="output"


func key(pos:Vector2i)->String:return "%d,%d"%[pos.x,pos.y]
func pos(k:String)->Vector2i:
	var a=k.split(",")
	if a.size()!=2 or not a[0].is_valid_int() or not a[1].is_valid_int():return Vector2i(-1,-1)
	return Vector2i(int(a[0]),int(a[1]))
func inside(p:Vector2i)->bool:return p.x>=0 and p.y>=0 and p.x<SIZE and p.y<SIZE
func unit_key(i:int,ctx:Dictionary)->String:
	if i in Tissue.POLYMERS:return "u:"+chemistry.material_key(i,ctx.assembly)
	if i==1:return "u:1:"+ctx.sugar
	if i==4:return "u:4:"+ctx.fat
	return "u:"+str(i)
func default_context()->Dictionary:return {"assembly":Tissue.default_config(),"sugar":"glucose","fat":"palmitic","mixture":[60,0,0,40,0,0,0,0],"flavor":[0,0,0,0,0,0,0,0,0],"food":"lesson_gel","food_valid":true}

func lesson(id:String)->Dictionary:
	var c=default_context()
	var supply={};var goal={};var title="";var hint=""
	match id:
		"water":
			title="01 · 水分子构建";hint="氢、氧供料接入成键器，选择水。每份需要H×2、O×1。输出3份水分子。"
			supply={"e:H":12,"e:O":6};goal={"m:water":3}
		"starch":
			title="02 · 淀粉链与回收";hint="葡萄糖送入组装器（淀粉）；用分离器将水从右侧端口送往另一个入库机。输出3份淀粉与至少3份回收水。"
			supply={"m:glucose":12};goal={unit_key(2,c):3,"u:0":3}
		"fat":
			title="03 · 脂质生产";hint="甘油与棕榈酸共同进入脂质组装器；1:3配比。收集2份脂质与副产水。"
			supply={"m:glycerol":4,"m:palmitic":12};goal={unit_key(4,c):2}
		"gel":
			title="04 · 凝胶打印";hint="水分与蛋白质代表单元送进组织构建器（60:40 U），再接入打印机。无需逐个绘制蛋白质。"
			c.assembly=chemistry.reference_config(4)
			supply={"u:0":120,unit_key(3,c):80};goal={"f:lesson_gel":1}
		_:title="自由生产 · 实验室";hint="使用当前打印草稿及真实游戏库存的副本试运行，确认入库才扣料。未输出物料原样回收。"
	return {"id":id,"title":title,"hint":hint,"supply":supply,"goal":goal,"context":c}

func device(type:String,dir:int=0,setting:String="",amount:int=1,mode:String="balanced",interval:int=1)->Dictionary:
	return {"type":type,"dir":posmod(dir,4),"setting":setting,"amount":clampi(amount,1,20),"mode":mode if mode in ["balanced","fast","eco"] else "balanced","interval":clampi(interval,1,4)}

func operating_energy(d:Dictionary)->int:
	var base=int(ENERGY[d.type])
	if d.type in ["bond","polymer","tissue"]:
		if d.mode=="fast":return base+2
		if d.mode=="eco":return maxi(1,base-1)
	return base

func example(id:String)->Dictionary:
	var a={}
	match id:
		"water":
			a["2,4"]=device("input",0,"e:H",2)
			a["3,3"]=device("input",1,"e:O",1)
			a["3,4"]=device("bond",0,"water")
			a["4,4"]=device("belt",0)
			a["5,4"]=device("output")
		"starch":
			a["2,4"]=device("input",0,"m:glucose",2)
			a["3,4"]=device("polymer",0,"2")
			a["4,4"]=device("split",0,"u:0")
			a["5,4"]=device("output")
			a["4,5"]=device("output")
		"fat":
			a["2,4"]=device("input",0,"m:glycerol",1)
			a["3,3"]=device("input",1,"m:palmitic",3)
			a["3,4"]=device("polymer",0,"4")
			a["4,4"]=device("output")
		"gel":
			a["2,4"]=device("input",0,"u:0",20)
			a["3,3"]=device("input",1,unit_key(3,default_context()),20)
			a["3,4"]=device("tissue",0)
			a["4,4"]=device("output")
	return a

func starter(id:String)->Dictionary:
	var a=example(id)
	for k in a.keys():
		if not a[k].type in ["input","output"]:a.erase(k)
	return a

func add_counts(to:Dictionary,from:Dictionary,n:int=1):
	for k in from:
		var count=int(to.get(k,0))+int(from[k])*n
		if count==0:to.erase(k)
		else:to[k]=count

func total(a:Dictionary)->int:
	var n=0
	for k in a:n+=int(a[k])
	return n

func has_counts(stock:Dictionary,required:Dictionary)->bool:
	for k in required:
		if int(stock.get(k,0))<int(required[k]):return false
	return true

func material_name(k:String)->String:
	var a=k.split(":")
	if a.size()<2:return k
	match a[0]:
		"e":return a[1]+" 元素"
		"m":return chemistry.catalog.get(a[1],{"name":"盐（离子计数）" if a[1]=="salt" else a[1]}).name
		"u":
			var i=int(a[1]);var name=chemistry.MODULE_NAMES[i] if i>=0 and i<8 else k
			if a.size()>2:
				if i==1:name+=" · "+("果糖" if a[2]=="fructose" else "葡萄糖")
				elif i==4:name+=" · "+chemistry.FATS.get(a[2],a[2])
				elif i==2 and a.size()>3:name+=" · "+a[2]+"链 / "+a[3]+"支"
				else:name+=" · "+a[2]+"链"
			return name
		"f":return "凝胶样品" if a[1]=="lesson_gel" else "打印食材"
	return k

func describe_counts(a:Dictionary,max_entries:int=8)->String:
	var text:Array[String]=[]
	for k in a:
		if int(a[k])>0:text.append(material_name(k)+" ×"+str(a[k]))
	if text.size()>max_entries:return "、".join(text.slice(0,max_entries))+" 等"+str(text.size())+"类"
	return "、".join(text) if not text.is_empty() else "空"

func all_feed_keys(ctx:Dictionary)->Array:
	var out=[]
	for e in chemistry.ELEMENTS:out.append("e:"+e)
	for id in chemistry.catalog:out.append("m:"+id)
	out.append("m:salt")
	for i in range(8):out.append(unit_key(i,ctx))
	return out

func bond_options(_ctx:Dictionary)->Array:
	var options=chemistry.catalog.keys();options.append("salt");return options

func bond_name(id:String,_ctx:Dictionary)->String:return material_name("m:"+id)
func default_bond(ctx:Dictionary)->String:return "water" if "water" in bond_options(ctx) else ""

func recipe(d:Dictionary,ctx:Dictionary)->Dictionary:
	var req={};var out={};var duration=1
	match d.type:
		"bond":
			var target=str(d.setting)
			if not chemistry.catalog.has(target) and target!="salt":return {}
			var counts=chemistry.molecule_cost(target)
			for e in counts:req["e:"+e]=int(counts[e])
			out["m:"+target]=1;duration=2
		"polymer":
			if not str(d.setting).is_valid_int():return {}
			var i=int(d.setting)
			if i<0 or i>=8:return {}
			chemistry.config=ctx.assembly;chemistry.fat_source=ctx.fat
			var counts=chemistry.module_inputs(i,ctx.sugar)
			for id in counts:req["m:"+id]=int(counts[id])
			out[unit_key(i,ctx)]=1
			var w=chemistry.module_water(i)
			if w>0:out["u:0"]=int(out.get("u:0",0))+w
			duration=3
		"tissue":
			if not ctx.food_valid:return {}
			for i in range(8):
				if int(ctx.mixture[i])>0:req[unit_key(i,ctx)]=int(ctx.mixture[i])
			for i in range(9):
				var n=int(ctx.flavor[i])*int(ctx.mixture[7])
				if n>0:req["m:"+chemistry.FLAVOR_IDS[i]]=n
			if req.is_empty():return {}
			out["f:"+ctx.food]=1;duration=4
		_:return {}
	if d.get("mode","balanced")=="fast":duration=maxi(1,duration-1)
	elif d.get("mode","balanced")=="eco":duration+=1
	return {"req":req,"out":out,"duration":duration}

func clean_layout(layout:Dictionary)->Dictionary:
	var out={}
	for k in layout:
		if not k is String or not inside(pos(k)) or key(pos(k))!=k:continue
		var d=layout[k]
		if not d is Dictionary or not DEVICE_NAMES.has(d.get("type","")):continue
		out[k]=device(d.type,int(d.get("dir",0)),str(d.get("setting","")),int(d.get("amount",1)),str(d.get("mode","balanced")),int(d.get("interval",1)))
	return out

func start(layout:Dictionary,supply:Dictionary,ctx:Dictionary,goal:Dictionary)->Dictionary:
	var tiles=clean_layout(layout);var boxes={};var recipes={};var order=tiles.keys();order.sort()
	for k in order:
		boxes[k]={"in":{},"out":{},"side":{},"delay":0,"runs":0,"status":"待机"}
		if tiles[k].type in ["bond","polymer","tissue"]:recipes[k]=recipe(tiles[k],ctx)
	var stock={}
	for k in supply:
		if int(supply[k])>0:stock[k]=int(supply[k])
	return {"layout":tiles,"order":order,"boxes":boxes,"recipes":recipes,"initial":stock.duplicate(),"supply":stock,"context":ctx.duplicate(true),"goal":goal.duplicate(),"output":{},"ticks":0,"energy":0,"moves":0,"idle":0,"finished":false,"success":false,"reason":""}

# Port rule: the forward cell is output, splitter also outputs to its right.
# Inputs cannot receive from their own outputs. Other three faces are inputs.
func accepts(s:Dictionary,k:String,from_key:String,packet:Dictionary)->bool:
	if not s.layout.has(k):return false
	var d=s.layout[k];var box=s.boxes[k]
	if d.type=="input":return false
	var origin=pos(from_key)-pos(k)
	if d.type!="output" and origin==DIRS[d.dir]:return false
	if d.type=="split" and origin==DIRS[posmod(d.dir+1,4)]:return false
	if d.type=="output":return true
	if d.type in ["belt","split","break"] and not box.in.is_empty():return false
	if d.type=="break":
		for material in packet:
			if not material.begins_with("m:") or chemistry.molecule_cost(material.substr(2)).is_empty():return false
	elif d.type in ["bond","polymer","tissue"]:
		var r=s.recipes.get(k,{})
		if r.is_empty():return false
		for material in packet:
			if not r.req.has(material):return false
			# Bounded per-species backpressure: leave enough room for two batches.
			if int(box.in.get(material,0))+int(packet[material])>maxi(20,int(r.req[material])*2):return false
	return total(box.in)+total(packet)<=1024

func send(s:Dictionary,k:String,port:String,dir:int)->bool:
	var box=s.boxes[k]
	if box[port].is_empty() or int(box.delay)>0:return false
	var dst=key(pos(k)+DIRS[dir])
	if not accepts(s,dst,k,box[port]):
		box.status="出口阻塞";return false
	add_counts(s.boxes[dst].in,box[port]);box[port].clear();s.moves+=1
	return true

func tick(s:Dictionary)->bool:
	if s.finished:return false
	var active=false;s.ticks+=1
	# Transfer stage uses only packets already produced by previous ticks.
	for k in s.order:
		var d=s.layout[k];var box=s.boxes[k]
		if int(box.delay)>0:
			box.delay=int(box.delay)-1;active=true
			if box.delay>0:continue
		if d.type=="split" and send(s,k,"side",posmod(d.dir+1,4)):active=true
		if send(s,k,"out",d.dir):active=true
	# Processing stage: newly made packets cannot hop until a later tick.
	for k in s.order:
		var d=s.layout[k];var box=s.boxes[k]
		if d.type=="output":
			if not box.in.is_empty():
				add_counts(s.output,box.in);box.in.clear();box.runs+=1;s.energy+=ENERGY.output;box.status="入库";active=true
			else:box.status="等待输入"
			continue
		if not box.out.is_empty() or not box.side.is_empty() or int(box.delay)>0:
			if box.delay>0:box.status="处理中"
			continue
		match d.type:
			"input":
				var n=mini(int(d.amount),int(s.supply.get(d.setting,0)))
				if n<=0:box.status="原料已用完";continue
				if (int(s.ticks)-1)%int(d.interval)!=0:box.status="等待供料周期";active=true;continue
				box.out[d.setting]=n;add_counts(s.supply,{d.setting:n},-1)
			"belt":
				if box.in.is_empty():box.status="等待输入";continue
				box.out=box.in.duplicate();box.in.clear()
			"split":
				if box.in.is_empty():box.status="等待输入";continue
				for material in box.in:
					if material==d.setting:box.side[material]=box.in[material]
					else:box.out[material]=box.in[material]
				box.in.clear()
			"break":
				if box.in.is_empty():box.status="等待分子";continue
				for material in box.in:
					var counts=chemistry.molecule_cost(material.substr(2))
					for e in counts:add_counts(box.out,{"e:"+e:int(counts[e])},int(box.in[material]))
				box.in.clear();box.delay=2
			"bond","polymer","tissue":
				var r=s.recipes.get(k,{})
				if r.is_empty():box.status="配方无效";continue
				if not has_counts(box.in,r.req):box.status="等待所需原料";continue
				add_counts(box.in,r.req,-1);box.out=r.out.duplicate();box.delay=r.duration
			_:continue
		box.runs+=1;s.energy+=int(s.recipes.get(k,{}).get("energy",operating_energy(d)));box.status="处理中" if box.delay>0 else "就绪";active=true
	s.idle=0 if active else int(s.idle)+1
	if not s.goal.is_empty() and has_counts(s.output,s.goal):
		s.finished=true;s.success=true;s.reason="订单完成"
	elif s.ticks>=LIMIT:
		s.finished=true;s.reason="达到周期上限"
	elif s.idle>=3:
		s.finished=true;s.reason="无进一步流动：检查端口、配方与供料"
	return active

func run(s:Dictionary,n:int=LIMIT):
	for i in range(clampi(n,0,LIMIT)):
		if s.finished:break
		tick(s)

func recovery(s:Dictionary)->Dictionary:
	var out={}
	for k in s.boxes:
		for port in ["in","out","side"]:add_counts(out,s.boxes[k][port])
	return out

func area(layout:Dictionary)->int:
	if layout.is_empty():return 0
	var low=Vector2i(SIZE,SIZE);var high=Vector2i.ZERO
	for k in layout:
		low=low.min(pos(k));high=high.max(pos(k))
	return (high.x-low.x+1)*(high.y-low.y+1)

func metrics(s:Dictionary)->Dictionary:
	var consumed=s.initial.duplicate();add_counts(consumed,s.supply,-1)
	# Already-emitted output and recoverable residue are physically separate.
	var quality=-1
	if not s.goal.is_empty():
		var hit=0;var needed=total(s.goal)
		for k in s.goal:hit+=mini(int(s.goal[k]),int(s.output.get(k,0)))
		quality=roundi(100.0*hit/maxi(1,needed))
	return {"ticks":s.ticks,"energy":s.energy,"devices":s.layout.size(),"area":area(s.layout),"input":total(consumed),"moves":s.moves,"quality":quality,"output":s.output.duplicate(),"recovery":recovery(s)}
