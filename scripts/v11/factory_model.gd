extends "res://scripts/v10/program_machine.gd"

const EXTRA={"buffer":"缓冲仓","router":"分流器","gate":"条件闸","recycle":"回收站"}
const EXTRA_SHORT={"buffer":"仓","router":"流","gate":"闸","recycle":"回"}
const CHALLENGES=["dispatch","recovery","reserve"]
const BUDGETS={
	"dispatch":{"ticks":24,"energy":45,"area":12,"input":8},
	"recovery":{"ticks":45,"energy":75,"area":16,"input":19},
	"reserve":{"ticks":45,"energy":65,"area":18,"input":10}
}

func lesson_ids()->Array:return ["water","starch","fat","gel","dispatch","recovery","reserve","factory"]
func device_names()->Dictionary:
	var d=super.device_names();d.merge(EXTRA);return d
func device_short(t:String)->String:return EXTRA_SHORT.get(t,super.device_short(t))
func side_port(t:String)->bool:return t in ["split","router","gate"]
func sink_device(t:String)->bool:return t in ["output","recycle"]

func device(type:String,dir:int=0,setting:String="",amount:int=1,mode:String="balanced",interval:int=1)->Dictionary:
	var d=super.device(type,dir,setting,amount,mode,interval)
	d.phase=0;d.max_runs=0;d.capacity=80;d.threshold=3;d.policy="alternate"
	return d

func clean_layout(layout:Dictionary)->Dictionary:
	var out={}
	for k in layout:
		if not k is String or not inside(pos(k)) or key(pos(k))!=k:continue
		var raw=layout[k]
		if not raw is Dictionary or not device_names().has(raw.get("type","")):continue
		var d=device(raw.type,int(raw.get("dir",0)),str(raw.get("setting","")),int(raw.get("amount",1)),str(raw.get("mode","balanced")),int(raw.get("interval",1)))
		d.phase=clampi(int(raw.get("phase",0)),0,d.interval-1)
		d.max_runs=clampi(int(raw.get("max_runs",0)),0,100)
		d.capacity=clampi(int(raw.get("capacity",80)),20,240)
		d.threshold=clampi(int(raw.get("threshold",3)),1,240)
		d.policy=str(raw.get("policy","alternate")) if raw.get("policy","") in ["alternate","priority"] else "alternate"
		out[k]=d
	return out

func operating_energy(d:Dictionary)->int:
	if EXTRA.has(d.type):return 1
	return super.operating_energy(d)

func recovery_blueprint()->Dictionary:
	var ops=[["add","O"],["add","C"],["delete",1]]
	var b={"target":"water","source":"","ops":ops,"mode":"balanced","name":"水 · 碳周转练习"}
	return {interpreter.key_for("",ops,"balanced"):b}

func lesson(id:String)->Dictionary:
	if id not in CHALLENGES:return super.lesson(id)
	var c=default_context();c.programs=interpreter.starter()
	var l={"id":id,"context":c,"goal":{},"supply":{},"title":"","hint":""}
	match id:
		"dispatch":
			l.title="05 · 双线共享供料";l.hint="同一仓库只有8份葡萄糖。用分流器轮流把每包2份送入糖类和淀粉组装线；也可自行布置其他有效方案。"
			l.supply={"m:glucose":8};l.goal={unit_key(1,c):4,unit_key(2,c):2}
		"recovery":
			l.title="06 · 闭环原子回收";l.hint="限定练习程序：每份水需借用1个C，构建后返还C。只有1个C；分离后送回回收站，再由共享供料器领取。"
			c.programs=recovery_blueprint()
			l.supply={"e:H":12,"e:O":6,"e:C":1};l.goal={"m:water":6}
		"reserve":
			l.title="07 · 条件库存与余量";l.hint="10份葡萄糖制成5份淀粉。用条件闸在共享仓水分不足3份时送往回收站，否则入库；同时满足订单与仓库储备。"
			c.reserve={"u:0":3};l.supply={"m:glucose":10};l.goal={unit_key(2,c):5,"u:0":2}
	return l

func example(id:String)->Dictionary:
	match id:
		"dispatch":
			return {"1,3":device("input",0,"m:glucose",2),"2,3":device("router",0),"3,3":device("polymer",0,"1"),"4,3":device("output"),"2,4":device("polymer",1,"2"),"2,5":device("output")}
		"recovery":
			return {"1,3":device("input",0,"e:H",2),"2,2":device("input",1,"e:O"),"2,4":device("input",3,"e:C"),"2,3":device("bond",0,recovery_blueprint().keys()[0]),"3,3":device("split",0,"e:C"),"3,4":device("recycle"),"4,3":device("output")}
		"reserve":
			var gate=device("gate",0,"u:0");gate.threshold=3
			return {"1,3":device("input",0,"m:glucose",2),"2,3":device("polymer",0,"2"),"3,3":device("split",0,"u:0"),"4,3":device("output"),"3,4":gate,"4,4":device("output"),"3,5":device("recycle")}
	return super.example(id)

func start(layout:Dictionary,supply:Dictionary,ctx:Dictionary,goal:Dictionary)->Dictionary:
	var s=super.start(layout,supply,ctx,goal)
	s.returned_stock={};s.fresh_input=0;s.gross_draw=0;s.reused=0;s.returned=0;s.delayed=0
	for k in s.boxes:
		s.boxes[k].route=0;s.boxes[k].last_route=-1;s.boxes[k].observed_pool=-1
	return s

func accepts(s:Dictionary,k:String,from_key:String,packet:Dictionary)->bool:
	if not s.layout.has(k):return false
	var d=s.layout[k];var box=s.boxes[k]
	if d.type not in EXTRA:return super.accepts(s,k,from_key,packet)
	if not sink_device(d.type):
		var origin=pos(from_key)-pos(k)
		if origin==DIRS[d.dir] or (side_port(d.type) and origin==DIRS[posmod(d.dir+1,4)]):return false
	if d.type=="recycle":
		for material in packet:
			if material.begins_with("f:"):return false
	if d.type in ["router","gate"] and not box.in.is_empty():return false
	return total(box.in)+total(packet)<= (int(d.capacity) if d.type=="buffer" else 1024)

func due(d:Dictionary,t:int)->bool:return posmod(t-1-d.phase,d.interval)==0
func capped(d:Dictionary,box:Dictionary)->bool:return d.max_runs>0 and box.runs>=d.max_runs

func withdraw(s:Dictionary,d:Dictionary,n:int):
	var recycled=mini(n,int(s.returned_stock.get(d.setting,0)))
	if recycled>0:add_counts(s.returned_stock,{d.setting:recycled},-1)
	s.reused+=recycled;s.fresh_input+=n-recycled;s.gross_draw+=n
	add_counts(s.supply,{d.setting:n},-1)

func take_packet(stock:Dictionary,limit:int)->Dictionary:
	var packet={};var keys=stock.keys();keys.sort()
	for material in keys:
		var n=mini(limit,int(stock[material]))
		if n>0:packet[material]=n;add_counts(stock,{material:n},-1);limit-=n
		if limit<=0:break
	return packet

func ready(s:Dictionary,k:String)->bool:
	var d=s.layout[k];var box=s.boxes[k]
	if d.type=="input":return int(s.supply.get(d.setting,0))>0
	if d.type in ["bond","polymer","tissue"]:
		var r=s.recipes.get(k,{})
		return not r.is_empty() and has_counts(box.in,r.req)
	return not box.in.is_empty()

func tick(s:Dictionary)->bool:
	if s.finished:return false
	var active=false;s.ticks+=1
	var order=s.order.duplicate()
	# Rotating deterministic priority avoids the same grid cell always winning contention.
	if not order.is_empty():
		var offset=posmod(int(s.ticks)-1,order.size())
		order=order.slice(offset)+order.slice(0,offset)
	# Drain only packets produced in previous ticks.
	for k in order:
		var d=s.layout[k];var box=s.boxes[k]
		if box.delay>0:
			box.delay-=1;active=true
			if box.delay>0:continue
		if side_port(d.type) and send(s,k,"side",posmod(d.dir+1,4)):active=true
		if send(s,k,"out",d.dir):active=true
	var pending_returns={}
	# All conditional routing observes the same pool snapshot (before this tick's withdrawals).
	var snapshot=s.supply.duplicate()
	for k in order:
		var d=s.layout[k];var box=s.boxes[k]
		if d.type=="output":
			if not box.in.is_empty():
				add_counts(s.output,box.in);box.in.clear();box.runs+=1;s.energy+=1;box.status="入库";active=true
			else:box.status="等待输入"
			continue
		if not box.out.is_empty() or not box.side.is_empty() or box.delay>0:
			if box.delay>0:box.status="处理中"
			continue
		if capped(d,box):box.status="达到运行次数";continue
		if not ready(s,k):
			box.status="原料已用完" if d.type=="input" else "等待输入 / 配方"
			continue
		if not due(d,s.ticks):box.status="等待时序";s.delayed+=1;active=true;continue
		match d.type:
			"input":
				var n=mini(int(d.amount),int(s.supply.get(d.setting,0)))
				if n<=0:continue
				box.out[d.setting]=n;withdraw(s,d,n)
			"belt":
				box.out=box.in.duplicate();box.in.clear()
			"buffer":
				box.out=take_packet(box.in,d.amount)
			"split":
				for material in box.in:
					if material==d.setting:box.side[material]=box.in[material]
					else:box.out[material]=box.in[material]
				box.in.clear()
			"router":
				var side=box.route==1
				if d.policy=="priority":
					var dst=key(pos(k)+DIRS[d.dir])
					var alt=key(pos(k)+DIRS[posmod(d.dir+1,4)])
					side=not accepts(s,dst,k,box.in) and accepts(s,alt,k,box.in)
				else:box.route=1-box.route
				box.last_route=int(side)
				box["side" if side else "out"]=box.in.duplicate();box.in.clear()
			"gate":
				box.observed_pool=int(snapshot.get(d.setting,0))
				var side=box.observed_pool<d.threshold
				box.last_route=int(side)
				box["side" if side else "out"]=box.in.duplicate();box.in.clear()
			"recycle":
				add_counts(pending_returns,box.in);box.in.clear()
			"break":
				for material in box.in:
					var counts=chemistry.molecule_cost(material.substr(2))
					for e in counts:add_counts(box.out,{"e:"+e:int(counts[e])},int(box.in[material]))
				box.in.clear();box.delay=2
			"bond","polymer","tissue":
				var r=s.recipes[k];add_counts(box.in,r.req,-1);box.out=r.out.duplicate();box.delay=r.duration
			_:continue
		box.runs+=1;s.energy+=int(s.recipes.get(k,{}).get("energy",operating_energy(d)));box.status="处理中" if box.delay>0 else ("已回收至共享仓" if d.type=="recycle" else "就绪");active=true
	# Recycled material becomes available only next tick; it cannot duplicate or be consumed twice.
	add_counts(s.supply,pending_returns);add_counts(s.returned_stock,pending_returns);s.returned+=total(pending_returns)
	s.idle=0 if active else int(s.idle)+1
	if not s.goal.is_empty() and has_counts(s.output,s.goal) and has_counts(s.supply,s.context.get("reserve",{})):
		s.finished=true;s.success=true;s.reason="订单完成"
	elif s.ticks>=LIMIT:s.finished=true;s.reason="达到周期上限"
	elif s.idle>=3:s.finished=true;s.reason="无进一步流动：检查端口、时序和库存"
	return active

func metrics(s:Dictionary)->Dictionary:
	var m=super.metrics(s);m.input=s.fresh_input;m.gross_draw=s.gross_draw;m.reused=s.reused;m.returned=s.returned;m.delayed=s.delayed
	var reserve=s.context.get("reserve",{})
	if not reserve.is_empty():
		var hit=0;var need=0
		for k in s.goal:need+=int(s.goal[k]);hit+=mini(int(s.goal[k]),int(s.output.get(k,0)))
		for k in reserve:need+=int(reserve[k]);hit+=mini(int(reserve[k]),int(s.supply.get(k,0)))
		m.quality=roundi(100.0*hit/maxi(1,need))
	return m

func rating(id:String,m:Dictionary)->int:
	if not BUDGETS.has(id) or int(m.get("quality",0))<100:return 0
	var b=BUDGETS[id];var passed=0
	for k in b:
		if int(m[k])<=int(b[k]):passed+=1
	return 3 if passed==4 else 2 if passed>=2 else 1
