extends RefCounted
# Discrete, neutral covalent reaction model; not a physical chemistry simulator.
const Chemistry=preload("res://scripts/v06/bond_model.gd")
const WIDTH=10
const HEIGHT=7
const EXPORT_X=4
const MAX_OPS=192
const TARGETS=["water","glycine","glycerol","glucose"]
var chemistry=Chemistry.new()

func initial(target:String)->Dictionary:
	if target not in TARGETS:return {}
	return {"target":target,"atoms":{},"edges":[],"stock":chemistry.molecule_cost(target).duplicate(),"sealed":false,"exported":false,"cycles":0,"energy":0}

func inside(p:Vector2i)->bool:return p.x>=0 and p.x<WIDTH and p.y>=0 and p.y<HEIGHT
func integer(x)->bool:return (x is int or x is float) and int(x)==x
func coordinate(x,y)->bool:return integer(x) and integer(y) and inside(Vector2i(int(x),int(y)))
func adjacent(a:Vector2i,b:Vector2i)->bool:return absi(a.x-b.x)+absi(a.y-b.y)==1
func fail(reason:String)->Dictionary:return {"ok":false,"reason":reason}
func component(s:Dictionary,p:Vector2i)->Array:
	if not s.atoms.has(p):return []
	var seen={p:true};var queue=[p]
	while not queue.is_empty():
		var a=queue.pop_front()
		for e in s.edges:
			if a not in [e[0],e[1]]:continue
			var b=e[1] if a==e[0] else e[0]
			if not seen.has(b):seen[b]=true;queue.append(b)
	return seen.keys()

func degree(s:Dictionary,p:Vector2i)->int:
	var n=0
	for e in s.edges:
		if p==e[0] or p==e[1]:n+=int(e[2])
	return n

func graph(s:Dictionary)->Dictionary:
	var keys=s.atoms.keys()
	keys.sort_custom(func(a,b):return a.y*WIDTH+a.x<b.y*WIDTH+b.x)
	var g={"atoms":[],"edges":[]}
	for p in keys:g.atoms.append(s.atoms[p])
	for e in s.edges:g.edges.append([keys.find(e[0]),keys.find(e[1]),e[2]])
	return g

func relocate(s:Dictionary,mapping:Dictionary)->bool:
	for p in mapping:
		var dst=mapping[p]
		if not inside(dst) or (s.atoms.has(dst) and not mapping.has(dst)):return false
	var new_atoms=s.atoms.duplicate()
	for p in mapping:new_atoms.erase(p)
	for p in mapping:new_atoms[mapping[p]]=s.atoms[p]
	for e in s.edges:
		e[0]=mapping.get(e[0],e[0]);e[1]=mapping.get(e[1],e[1])
	s.atoms=new_atoms
	return true

func total_stock(s:Dictionary)->int:
	var n=0
	for k in s.stock:n+=int(s.stock[k])
	return n

# All operations are atomic. Invalid operations return no replacement state.
func apply(state:Dictionary,op)->Dictionary:
	if state.is_empty() or not op is Array or op.is_empty() or not op[0] is String:return fail("无效指令")
	if state.exported:return fail("产品已出料，必须开始新批次")
	var s=state.duplicate(true);var kind=op[0];var ticks=1;var energy=1
	if s.sealed and kind!="export":return fail("已封端，仅可出料")
	match kind:
		"feed":
			if op.size()!=4 or not op[1] is String or not coordinate(op[2],op[3]):return fail("供料参数无效")
			var p=Vector2i(int(op[2]),int(op[3]));var el=op[1]
			if p.x!=0 or s.atoms.has(p):return fail("供料只能进入左侧空闲进料格")
			if el=="H" or int(s.stock.get(el,0))<=0:return fail("该元素库存不足；氢由封端指令统一供给")
			s.atoms[p]=el;s.stock[el]-=1;energy=2
		"slide":
			if op.size()!=5 or not coordinate(op[1],op[2]) or not coordinate(op[3],op[4]):return fail("位移坐标无效")
			var a=Vector2i(int(op[1]),int(op[2]));var b=Vector2i(int(op[3]),int(op[4]))
			var d=b-a
			if not s.atoms.has(a) or d==Vector2i.ZERO or (d.x!=0 and d.y!=0):return fail("选择原子，再选择同一行或列中的目标格")
			ticks=absi(d.x)+absi(d.y);var unit=Vector2i(signi(d.x),signi(d.y))
			for i in range(ticks):
				var members=component(s,a+unit*i);var mapping={}
				for p in members:mapping[p]=p+unit
				if not relocate(s,mapping):return fail("位移路径发生碰撞或越界（整条指令未执行）")
			energy=ticks
		"rotate":
			if op.size()!=4 or not coordinate(op[1],op[2]) or not integer(op[3]) or int(op[3]) not in [-1,1]:return fail("旋转参数无效")
			var a=Vector2i(int(op[1]),int(op[2]));var members=component(s,a)
			if members.size()<2:return fail("旋转需要至少两个相连原子")
			var mapping={}
			for p in members:
				var d=p-a;mapping[p]=a+Vector2i(-d.y,d.x)*int(op[3])
			if not relocate(s,mapping):return fail("旋转终点碰撞或越界")
			energy=2
		"bond":
			if op.size()!=6 or not coordinate(op[1],op[2]) or not coordinate(op[3],op[4]) or not integer(op[5]) or int(op[5])<0 or int(op[5])>3:return fail("键级参数无效")
			var a=Vector2i(int(op[1]),int(op[2]));var b=Vector2i(int(op[3]),int(op[4]));var order=int(op[5])
			if not s.atoms.has(a) or not s.atoms.has(b) or not adjacent(a,b):return fail("成键只允许正交相邻的两个原子")
			var idx=-1;var old=0
			for i in range(s.edges.size()):
				var e=s.edges[i]
				if a in [e[0],e[1]] and b in [e[0],e[1]]:idx=i;old=int(e[2]);break
			if old==order:return fail("键级无需改变")
			for p in [a,b]:
				if degree(s,p)-old+order>Chemistry.VALENCE[s.atoms[p]]:return fail("该键级超过简化价态")
			if order==0:s.edges.remove_at(idx)
			elif idx<0:s.edges.append([a,b,order])
			else:s.edges[idx][2]=order
			energy=1+absi(order-old)
		"recycle":
			if op.size()!=3 or not coordinate(op[1],op[2]):return fail("回收参数无效")
			var p=Vector2i(int(op[1]),int(op[2]))
			if p.x!=0 or not s.atoms.has(p) or degree(s,p)!=0:return fail("仅可回收左侧进料格中的游离原子")
			s.stock[s.atoms[p]]+=1;s.atoms.erase(p)
		"seal":
			if op.size()!=1:return fail("封端参数无效")
			var g=graph(s);var p=chemistry.analyze(g)
			if not p.ok or chemistry.identify(g)!=s.target:return fail("骨架尚未匹配目标；检查键级和连接")
			for cell in s.atoms:
				if cell.x<EXPORT_X:return fail("整个分子必须进入右侧反应检测区")
			var h=int(p.counts.get("H",0))
			if h!=int(s.stock.get("H",0)):return fail("氢供给量与目标价态不匹配")
			s.stock.H=0
			if total_stock(s)!=0:return fail("仍有未使用的目标元素")
			s.sealed=true;energy=maxi(1,h)
		"export":
			if op.size()!=1 or not s.sealed:return fail("先封端并通过结构检测")
			s.exported=true
		_:return fail("未知指令")
	s.cycles+=ticks;s.energy+=energy
	return {"ok":true,"state":s,"ticks":ticks}

func describe(op:Array)->String:
	match op[0]:
		"feed":return "供料 %s · (%d,%d)"%[op[1],int(op[2])+1,int(op[3])+1]
		"slide":return "平移 (%d,%d) → (%d,%d)"%[int(op[1])+1,int(op[2])+1,int(op[3])+1,int(op[4])+1]
		"rotate":return "旋转 (%d,%d) %s90°"%[int(op[1])+1,int(op[2])+1,"+" if int(op[3])==1 else "-"]
		"bond":return "%s (%d,%d) — (%d,%d)"%[["断键","单键","双键","三键"][int(op[5])],int(op[1])+1,int(op[2])+1,int(op[3])+1,int(op[4])+1]
		"recycle":return "回收 (%d,%d)"%[int(op[1])+1,int(op[2])+1]
		"seal":return "氢封端 · 结构检测"
		"export":return "出料 · 产品入库"
	return "未知"

func replay(target:String,ops:Array)->Dictionary:
	var s=initial(target)
	if s.is_empty() or ops.is_empty() or ops.size()>MAX_OPS:return fail("目标或指令数量无效")
	var steps=[];var snapshots=[s]
	for i in range(ops.size()):
		var r=apply(s,ops[i])
		if not r.ok:return fail("第 %d 条：%s"%[i+1,r.reason])
		s=r.state;steps.append(describe(ops[i]));snapshots.append(s)
	if not s.exported:return fail("程序需要完成封端和出料")
	return {"ok":true,"target":target,"source":"","graph":graph(s),"cost":chemistry.molecule_cost(target).duplicate(),"consume":{},"recovered":{},"actions":ops.size(),"energy":s.energy,"cycles":s.cycles,"steps":steps,"snapshots":snapshots}
