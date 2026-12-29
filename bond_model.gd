extends RefCounted
# Neutral covalent skeletons with implicit hydrogen; ionic ingredients are separate.
const VALENCE={"H":1,"C":4,"N":3,"O":2,"P":5,"S":2}
const ATOMS=["H","C","N","O","P","S"]
const ELEMENTS=["C","H","O","N","P","S","Na","Cl","K","Ca","Mg","Fe"]
const FLAVOR_NAMES=["鲜味前体","脂质前体","盐类","乳酸","糖类","果酸","植物香前体","含硫前体","烘烤香前体"]
const FLAVOR_IDS=["glutamic","oleic","salt","lactic","glucose","citric","hexanal","methionine","pyrazine"]
# Per flavor-carrier unit, quantities of actual representative molecules.
const FLAVOR_PROFILES=[
	[0,0,0,0,0,0,0,0,0],
	[2,0,0,0,0,0,0,0,0],
	[0,2,0,0,0,0,0,0,0],
	[1,0,1,0,0,0,0,0,0],
	[0,1,0,1,0,0,0,0,0],
	[0,0,0,0,2,0,0,0,0],
	[0,0,0,0,1,1,0,0,0],
	[0,0,0,0,0,0,2,0,0],
	[0,0,0,0,0,0,0,2,0],
	[0,1,0,0,0,0,0,0,1]]
# One game U is one representative molecule / assembly block, not one gram.
# Net condensation equations account for removed water; no real synthesis conditions.
const MODULE_NAMES=["水分","糖类","淀粉（α连接）","蛋白质（肽键）","脂质（酯键）","纤维（β连接）","膜质（磷脂模型）","风味载体"]
const MODULE_INPUTS=[{"water":1},{"glucose":1},{"glucose":2},{"glycine":1,"alanine":1},{"glycerol":1,"palmitic":3},{"glucose":2},{"glycerol":1,"palmitic":2,"phosphate":1},{"glycerol":1}]
const MODULE_WATER=[0,0,1,1,3,1,3,0]
var catalog:Dictionary={}
func graph(a:Array,b:Array)->Dictionary:return {"atoms":a,"edges":b}
func add(id:String,n:String,a:Array,b:Array,comment:String=""):
	catalog[id]={"name":n,"graph":graph(a,b),"description":comment}
func acid(n:int,double_at:int=-1)->Dictionary:
	var a:Array=[];var b:Array=[]
	for i in range(n):
		a.append("C")
		if i>0:b.append([i-1,i,2 if i-1==double_at else 1])
	a.append_array(["O","O"]);b.append_array([[0,n,2],[0,n+1,1]])
	return graph(a,b)
func add_acid(id:String,n:String,count:int,double_at:int=-1):
	var g=acid(count,double_at);add(id,n,g.atoms,g.edges)
func sugar(n:int,ketone:bool)->Dictionary:
	var a:Array=[];var b:Array=[]
	for i in range(n):
		a.append("C")
		if i>0:b.append([i-1,i,1])
	for i in range(n):
		a.append("O");b.append([i,n+i,2 if i==(1 if ketone else 0) else 1])
	return graph(a,b)
func _init():
	add("water","水",["O"],[],"自动补齐两个氢。")
	var g=sugar(6,false);add("glucose","葡萄糖（开链骨架）",g.atoms,g.edges,"末端羰基；构建糖类及葡萄糖聚合物。")
	g=sugar(6,true);add("fructose","果糖（开链骨架）",g.atoms,g.edges,"内部羰基；可作为糖类，但不能直接作淀粉单体。")
	add("glycine","甘氨酸",["C","C","O","O","N"],[[0,1,1],[1,2,2],[1,3,1],[0,4,1]])
	add("alanine","丙氨酸",["C","C","C","O","O","N"],[[0,1,1],[1,2,1],[2,3,2],[2,4,1],[1,5,1]])
	add("glutamic","谷氨酸（骨架）",["C","C","C","C","C","O","O","O","O","N"],[[0,1,1],[1,2,1],[2,3,1],[3,4,1],[0,5,2],[0,6,1],[4,7,2],[4,8,1],[1,9,1]])
	add("glycerol","甘油",["C","C","C","O","O","O"],[[0,1,1],[1,2,1],[0,3,1],[1,4,1],[2,5,1]])
	add_acid("palmitic","棕榈酸",16)
	add_acid("oleic","十八碳一烯酸骨架",18,8)
	add("phosphate","磷酸（中性骨架）",["P","O","O","O","O"],[[0,1,2],[0,2,1],[0,3,1],[0,4,1]])
	add("lactic","乳酸（骨架）",["C","C","C","O","O","O"],[[0,1,1],[1,2,1],[0,3,2],[0,4,1],[1,5,1]])
	add("citric","柠檬酸",["C","C","C","C","C","C","O","O","O","O","O","O","O"],[[0,1,1],[1,2,1],[2,3,1],[3,4,1],[2,5,1],[0,6,2],[0,7,1],[4,8,2],[4,9,1],[5,10,2],[5,11,1],[2,12,1]])
	add_acid("acetic","乙酸",2)
	add("methionine","蛋氨酸（骨架）",["C","C","C","C","S","C","N","O","O"],[[0,1,1],[1,2,1],[2,3,1],[3,4,1],[4,5,1],[1,6,1],[0,7,2],[0,8,1]])
	add("hexanal","己醛",["C","C","C","C","C","C","O"],[[0,1,1],[1,2,1],[2,3,1],[3,4,1],[4,5,1],[0,6,2]])
	add("pyrazine","吡嗪（研究骨架）",["N","C","C","N","C","C"],[[0,1,2],[1,2,1],[2,3,2],[3,4,1],[4,5,2],[5,0,1]])
	add("acetaldehyde","乙醛（研究）",["C","C","O"],[[0,1,1],[0,2,2]])
	add("acetone","丙酮（研究）",["C","C","C","O"],[[0,1,1],[1,2,1],[1,3,2]])
	add_acid("formic","甲酸（研究）",1)
	add("succinic","琥珀酸",["C","C","C","C","O","O","O","O"],[[0,1,1],[1,2,1],[2,3,1],[0,4,2],[0,5,1],[3,6,2],[3,7,1]])
	add("malic","苹果酸（骨架）",["C","C","C","C","O","O","O","O","O"],[[0,1,1],[1,2,1],[2,3,1],[0,4,2],[0,5,1],[3,6,2],[3,7,1],[1,8,1]])
	g=sugar(5,false);add("ribose","戊醛糖（开链骨架）",g.atoms,g.edges)
	add_acid("propionic","丙酸",3)
	add_acid("butyric","丁酸",4)
	add_acid("caproic","己酸",6)
	add_acid("caprylic","辛酸",8)
	add_acid("stearic","硬脂酸",18)
	add("aspartic","天冬氨酸（骨架）",["C","C","C","C","O","O","O","O","N"],[[0,1,1],[1,2,1],[2,3,1],[0,4,2],[0,5,1],[3,6,2],[3,7,1],[1,8,1]])
	add("serine","丝氨酸（骨架）",["C","C","C","O","O","O","N"],[[0,1,1],[1,2,1],[0,3,2],[0,4,1],[2,5,1],[1,6,1]])
	add("cysteine","半胱氨酸（骨架）",["C","C","C","O","O","S","N"],[[0,1,1],[1,2,1],[0,3,2],[0,4,1],[2,5,1],[1,6,1]])

func analyze(g:Dictionary)->Dictionary:
	var a:Array=g.get("atoms",[]);var edges:Array=g.get("edges",[])
	if a.is_empty() or a.size()>32:return {"ok":false,"reason":"请放入1–32个原子。"}
	var degree:Array=[];var adj:Array=[]
	for el in a:
		if not VALENCE.has(el):return {"ok":false,"reason":"此元素不支持中性共价编辑。"}
		degree.append(0);adj.append({})
	for e in edges:
		if not e is Array or e.size()!=3:return {"ok":false,"reason":"无效连接。"}
		for v in e:
			if not (v is int or v is float) or int(v)!=v:return {"ok":false,"reason":"键索引和键级必须为整数。"}
		var x=int(e[0]);var y=int(e[1]);var order=int(e[2])
		if x<0 or y<0 or x>=a.size() or y>=a.size() or x==y or order<1 or order>3 or adj[x].has(y):return {"ok":false,"reason":"重复、自连接或无效键级。"}
		adj[x][y]=order;adj[y][x]=order;degree[x]+=order;degree[y]+=order
	var seen={0:true};var todo=[0]
	while not todo.is_empty():
		var i=todo.pop_back()
		for j in adj[i]:
			if not seen.has(j):seen[j]=true;todo.append(j)
	if seen.size()!=a.size():return {"ok":false,"reason":"存在未连接原子。"}
	var counts={};var implicit=[];var heavy=[];var map={}
	for i in range(a.size()):
		var el=a[i];var remaining=int(VALENCE[el])-int(degree[i])
		if remaining<0 or (el=="H" and remaining!=0):return {"ok":false,"reason":"原子 %d (%s) 超出或未满足简化化合价。"%[i+1,el]}
		counts[el]=int(counts.get(el,0))+1
		if el!="H":
			counts["H"]=int(counts.get("H",0))+remaining;map[i]=heavy.size();heavy.append(el)
		implicit.append(remaining if el!="H" else 0)
	if heavy.is_empty():return {"ok":false,"reason":"此实验台需要至少一个非氢原子。"}
	var normalized=[]
	for e in edges:
		if map.has(int(e[0])) and map.has(int(e[1])):normalized.append([map[int(e[0])],map[int(e[1])],int(e[2])])
	return {"ok":true,"reason":"简化价态通过；仅研究库认可的骨架可进入合成。","counts":counts,"implicit":implicit,"graph":graph(heavy,normalized)}

func formula(counts:Dictionary)->String:
	var out=""
	var order=counts.keys();order.sort()
	if counts.has("C"):
		order.erase("C");order.erase("H");order.push_front("H");order.push_front("C")
	for k in order:
		var n=int(counts.get(k,0))
		if n>0:out+=k+(str(n) if n>1 else "")
	return out

func adjacency(g:Dictionary)->Array:
	var a=[]
	for i in g.atoms:a.append({})
	for e in g.edges:a[int(e[0])][int(e[1])]=int(e[2]);a[int(e[1])][int(e[0])]=int(e[2])
	return a
func local_signature(g:Dictionary,a:Array,i:int)->String:
	var neighbors:Array[String]=[]
	for j in a[i]:neighbors.append(str(a[i][j])+g.atoms[j])
	neighbors.sort()
	return g.atoms[i]+":"+",".join(neighbors)
func isomorphic(g:Dictionary,h:Dictionary)->bool:
	if g.atoms.size()!=h.atoms.size() or g.edges.size()!=h.edges.size():return false
	var a=adjacency(g);var b=adjacency(h);var candidates=[];var order=[]
	for i in range(g.atoms.size()):
		var options=[];var sig=local_signature(g,a,i)
		for j in range(h.atoms.size()):
			if sig==local_signature(h,b,j):options.append(j)
		if options.is_empty():return false
		candidates.append(options);order.append(i)
	order.sort_custom(func(x,y):return candidates[x].size()<candidates[y].size())
	return match_nodes(0,order,candidates,a,b,{},{})
func match_nodes(p:int,order:Array,candidates:Array,a:Array,b:Array,mapping:Dictionary,used:Dictionary)->bool:
	if p==order.size():return true
	var i=order[p]
	for j in candidates[i]:
		if used.has(j):continue
		var ok=true
		for x in mapping:
			if a[i].get(x,0)!=b[j].get(mapping[x],0):ok=false;break
		if not ok:continue
		mapping[i]=j;used[j]=true
		if match_nodes(p+1,order,candidates,a,b,mapping,used):return true
		mapping.erase(i);used.erase(j)
	return false
func identify(g:Dictionary)->String:
	var p=analyze(g)
	if not p.ok:return ""
	for id in catalog:
		var q=analyze(catalog[id].graph)
		if formula(p.counts)==formula(q.counts) and isomorphic(p.graph,q.graph):return id
	return ""

func molecule_cost(id:String)->Dictionary:
	if id=="salt":return {"Na":1,"Cl":1}
	if not catalog.has(id):return {}
	return analyze(catalog[id].graph).counts
func add_counts(to:Dictionary,from:Dictionary,n:int=1):
	for k in from:to[k]=int(to.get(k,0))+int(from[k])*n
func reserve(request:Dictionary,stock:Dictionary)->Dictionary:
	var cost={};var consume={};var make={}
	for id in request:
		var n=int(request[id])
		if n<=0:continue
		var have=mini(n,int(stock.get(id,0)))
		if have>0:consume[id]=have
		var missing=n-have
		if missing>0:
			make[id]=missing
			add_counts(cost,molecule_cost(id),missing)
	return {"cost":cost,"consume":consume,"make":make}
func module_plan(need:Array,stock:Dictionary,sugar_source:String="glucose")->Dictionary:
	var req={};var made=need.duplicate();var byproduct=0
	for i in range(1,8):
		var inputs=MODULE_INPUTS[i]
		if i==1:inputs={sugar_source:1}
		add_counts(req,inputs,int(need[i]))
		byproduct+=MODULE_WATER[i]*int(need[i])
	# Reuse the water coproduct locally instead of synthesizing it twice.
	add_counts(req,{"water":1},maxi(0,int(need[0])-byproduct))
	made[0]=maxi(int(need[0]),byproduct)
	var p=reserve(req,stock)
	p["output"]=made;p["water"]=byproduct;p["request"]=req
	return p
func flavor_plan(v:Array,units:int,stock:Dictionary)->Dictionary:
	var req={}
	for i in range(FLAVOR_IDS.size()):
		if v[i]>0:req[FLAVOR_IDS[i]]=int(v[i])*units
	return reserve(req,stock)
func flavor_index(v:Array)->int:
	for i in range(FLAVOR_PROFILES.size()):
		if v==FLAVOR_PROFILES[i]:return i
	return -1
func flavor_text(v:Array)->String:
	var parts:Array[String]=[]
	for i in range(FLAVOR_NAMES.size()):
		if int(v[i])>0:parts.append(FLAVOR_NAMES[i]+str(v[i]))
	return "、".join(parts) if not parts.is_empty() else "中性"
