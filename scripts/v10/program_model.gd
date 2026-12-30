extends RefCounted
const Chemistry=preload("res://scripts/v06/bond_model.gd")
const MAX_STEPS=128
var chemistry=Chemistry.new()

func empty_graph()->Dictionary:return {"atoms":[],"edges":[]}
func initial(source:String)->Dictionary:
	return chemistry.catalog[source].graph.duplicate(true) if chemistry.catalog.has(source) else empty_graph()

func integer(v)->bool:return (v is int or v is float) and int(v)==v

func valid_partial(g:Dictionary)->bool:
	var used=[];used.resize(g.atoms.size());used.fill(0)
	for e in g.edges:
		used[e[0]]+=e[2];used[e[1]]+=e[2]
	for i in range(used.size()):
		if used[i]>Chemistry.VALENCE[g.atoms[i]]:return false
	return true

# The interpreter permits disconnected intermediate fragments, but never overvalence.
# The returned graph is a new snapshot; a rejected command is atomic.
func apply(g:Dictionary,op)->Dictionary:
	if not op is Array or op.is_empty():return {}
	var next=g.duplicate(true);var a=next.atoms;var edges=next.edges
	match op[0]:
		"add":
			if op.size()!=2 or not Chemistry.VALENCE.has(op[1]) or a.size()>=32:return {}
			a.append(op[1])
		"delete","replace":
			if op.size()!=(2 if op[0]=="delete" else 3) or not integer(op[1]) or int(op[1])<0 or int(op[1])>=a.size():return {}
			var i=int(op[1])
			if op[0]=="replace":
				if not Chemistry.VALENCE.has(op[2]) or a[i]==op[2]:return {}
				a[i]=op[2]
			else:
				a.remove_at(i);var kept=[]
				for e in edges:
					if i not in [e[0],e[1]]:kept.append([e[0]-int(e[0]>i),e[1]-int(e[1]>i),e[2]])
				next.edges=kept
		"bond":
			if op.size()!=4 or not integer(op[1]) or not integer(op[2]) or not integer(op[3]):return {}
			var i=int(op[1]);var j=int(op[2]);var n=int(op[3])
			if i<0 or j<0 or i>=a.size() or j>=a.size() or i==j or n<0 or n>3:return {}
			var k=-1
			for q in range(edges.size()):
				if i in [edges[q][0],edges[q][1]] and j in [edges[q][0],edges[q][1]]:k=q;break
			if k<0:
				if n==0:return {}
				edges.append([i,j,n])
			elif edges[k][2]==n:return {}
			elif n==0:edges.remove_at(k)
			else:edges[k][2]=n
		_:return {}
	return next if valid_partial(next) else {}

func op_text(op:Array)->String:
	match op[0]:
		"add":return "添加 "+str(op[1])
		"delete":return "删除 #"+str(int(op[1])+1)
		"replace":return "替换 #%d 为 %s"%[int(op[1])+1,op[2]]
		"bond":return "#%d—#%d：%s"%[int(op[1])+1,int(op[2])+1,["断键","单键","双键","三键"][int(op[3])]]
	return "未知"

func count_add(d:Dictionary,k:String,n:int=1):
	d[k]=int(d.get(k,0))+n

func replay(source:String,ops:Array)->Dictionary:
	if source!="" and not chemistry.catalog.has(source):return {"ok":false,"reason":"未知前体"}
	if ops.is_empty() or ops.size()>MAX_STEPS:return {"ok":false,"reason":"需要 1–128 条有效操作"}
	var g=initial(source);var added={};var removed={};var steps=[];var energy=0
	var initial_h=0 if source=="" else int(chemistry.molecule_cost(source).get("H",0))-g.atoms.count("H")
	for op in ops:
		var next=apply(g,op)
		if next.is_empty():return {"ok":false,"reason":"第 %d 步无效：检查编号、键位或重复操作"%(steps.size()+1)}
		match op[0]:
			"add":count_add(added,op[1]);energy+=2
			"delete":count_add(removed,g.atoms[int(op[1])]);energy+=3
			"replace":count_add(removed,g.atoms[int(op[1])]);count_add(added,op[2]);energy+=4
			"bond":energy+=1+int(op[3])
		steps.append(op_text(op));g=next
	var target=chemistry.identify(g)
	if target=="":return {"ok":false,"reason":"最终结构必须通过价态检查并匹配已知食品分子"}
	if target==source:return {"ok":false,"reason":"前体与产物相同，不构成新生产路线"}
	# Implicit H is supplied/released at final termination, not at each graph edit.
	var delta=int(chemistry.molecule_cost(target).get("H",0))-g.atoms.count("H")-initial_h
	if delta>0:count_add(added,"H",delta)
	elif delta<0:count_add(removed,"H",-delta)
	return {"ok":true,"target":target,"source":source,"graph":g,"cost":added,"recovered":removed,"consume":{} if source=="" else {source:1},"actions":ops.size(),"steps":steps,"energy":energy,"cycles":maxi(1,ceili(ops.size()/3.0))}

func key_for(source:String,ops:Array,mode:String)->String:
	# JSON roundtrips integers as floats; normalized strings make IDs stable.
	var canonical=[]
	for op in ops:
		var row=[]
		for v in op:row.append(int(v) if integer(v) else v)
		canonical.append(row)
	return "pg_"+JSON.stringify([source,canonical,mode]).sha256_text().substr(0,16)

func plan(b:Dictionary,n:int=1,mode_override:String="")->Dictionary:
	if n<1 or n>100 or not b.get("ops") is Array:return {"ok":false,"reason":"程序或数量无效"}
	var mode=str(b.get("mode","balanced")) if mode_override=="" else mode_override
	if mode not in ["balanced","fast","eco"]:return {"ok":false,"reason":"模式无效"}
	var p=replay(str(b.get("source","")),b.ops)
	if not p.ok:return p
	if p.target!=b.get("target",""):return {"ok":false,"reason":"程序产物与蓝图不一致"}
	p.n=n;p.mode=mode
	p.energy=maxi(1,int(p.energy)+ (int(p.actions) if mode=="fast" else -ceili(p.actions/3.0) if mode=="eco" else 0))*n
	p.cycles=maxi(1,int(p.cycles)+(-1 if mode=="fast" else 1 if mode=="eco" else 0))*n
	for field in ["cost","consume","recovered"]:
		for k in p[field]:p[field][k]*=n
	return p

func starter()->Dictionary:
	var ops=[["add","O"]];var mode="balanced"
	return {key_for("",ops,mode):{"target":"water","source":"","mode":mode,"name":"水 · 教学程序","ops":ops}}
