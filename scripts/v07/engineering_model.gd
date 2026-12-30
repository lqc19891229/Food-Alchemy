extends "res://scripts/v06/bond_model.gd"
# The analyzer describes neutral connectivity, not a quantitative chemistry simulator.
const GROUP_NAMES={"hydroxyl":"羟基（非羧酸）","carboxyl":"羧基","aldehyde":"醛基","ketone":"酮基","amino":"氨基（非酰胺）","ester":"酯基","amide":"酰胺键","peptide":"肽键样连接","alkene":"碳碳双键","alkyne":"碳碳三键","phosphate":"磷酸基","thiol":"巯基","ether":"醚键"}
const PROPERTY_NAMES={"hydrophilic":"亲水倾向","hydrophobic":"疏水倾向","acidity":"酸性特征","flow":"脂质流动性倾向","oxidation":"氧化敏感倾向","assembly":"组装潜力"}
const FATS={"palmitic":"棕榈酸（16:0）","stearic":"硬脂酸（18:0）","oleic":"十八碳一烯酸（18:1）"}
var fat_source:String="palmitic"

func describe(g:Dictionary)->Dictionary:
	var p=analyze(g)
	if not p.ok:return p
	var q=p.graph;var adj=adjacency(q);var a=q.atoms
	var groups={};var sites={};var carbons=0;var branches=0;var carbonyls={};var acid_oxygens={}
	for k in GROUP_NAMES:groups[k]=0;sites[k]=[]
	for i in range(a.size()):
		if a[i]!="C":continue
		carbons+=1
		var cn=0
		for j in adj[i]:
			if a[j]=="C":cn+=1
			if a[j]=="O" and adj[i][j]==2:carbonyls[i]=j
		if cn>=3:branches+=1
	for i in carbonyls:
		var acid=false;var ester=false;var amide=false;var cn=0
		for j in adj[i]:
			if a[j]=="C":cn+=1
			if adj[i][j]!=1:continue
			if a[j]=="O":
				if adj[j].size()==1:
					mark(groups,sites,"carboxyl",[i,carbonyls[i],j]);acid_oxygens[j]=true;acid=true
				elif adj[j].size()==2:
					var other=other_neighbor(adj,j,i)
					if other>=0 and a[other]=="C":
						mark(groups,sites,"ester",[i,carbonyls[i],j,other]);ester=true
			elif a[j]=="N":
				mark(groups,sites,"amide",[i,carbonyls[i],j]);amide=true
				# Peptide-like only if both sides have adjacent amino-acid motifs.
				for left in adj[i]:
					if a[left]!="C" or left==j:continue
					var left_n=false
					for x in adj[left]:
						if a[x]=="N":left_n=true
					if not left_n:continue
					for right in adj[j]:
						if right==i or a[right]!="C":continue
						for x in adj[right]:
							if x!=i and carbonyls.has(x):
								mark(groups,sites,"peptide",[left,i,j,right,x]);break
		if not acid and not ester and not amide:
			if cn>=2:mark(groups,sites,"ketone",[i,carbonyls[i]])
			else:
				var degree=0
				for j in adj[i]:degree+=int(adj[i][j])
				if degree<4:mark(groups,sites,"aldehyde",[i,carbonyls[i]])
	for i in range(a.size()):
		match a[i]:
			"O":
				if adj[i].size()==1 and not acid_oxygens.has(i):
					var j=adj[i].keys()[0]
					if a[j]=="C" and adj[i][j]==1:mark(groups,sites,"hydroxyl",[j,i])
				elif adj[i].size()==2:
					var ns=adj[i].keys()
					if a[ns[0]]=="C" and a[ns[1]]=="C" and not carbonyls.has(ns[0]) and not carbonyls.has(ns[1]) and adj[i][ns[0]]==1 and adj[i][ns[1]]==1:
						mark(groups,sites,"ether",[ns[0],i,ns[1]])
			"N":
				var degree=0;var bound_carbon=false;var acyl=false;var single=true
				for j in adj[i]:
					degree+=int(adj[i][j]);bound_carbon=bound_carbon or a[j]=="C";acyl=acyl or carbonyls.has(j);single=single and adj[i][j]==1
				if bound_carbon and not acyl and single and degree<=3:mark(groups,sites,"amino",[i])
			"P":
				var oxygen=0
				for j in adj[i]:
					if a[j]=="O":oxygen+=1
				if oxygen>=3:mark(groups,sites,"phosphate",[i])
			"S":
				if adj[i].size()==1:
					var j=adj[i].keys()[0]
					if a[j]=="C" and adj[i][j]==1:mark(groups,sites,"thiol",[j,i])
	for e in q.edges:
		if a[e[0]]=="C" and a[e[1]]=="C":
			if e[2]==2:mark(groups,sites,"alkene",[e[0],e[1]])
			elif e[2]==3:mark(groups,sites,"alkyne",[e[0],e[1]])
	var chain=carbon_chain(a,adj)
	var rings=maxi(0,q.edges.size()-a.size()+1)
	var polar=groups.hydroxyl+groups.carboxyl*2+groups.amino*2+groups.phosphate*3+groups.ether+groups.amide+groups.ester+groups.ketone+groups.aldehyde
	var hydro=clampi(roundi(50.0+9.0*polar-3.5*carbons),0,100)
	var values={"hydrophilic":hydro,"hydrophobic":100-hydro,"acidity":clampi(groups.carboxyl*30+groups.phosphate*35,0,100),"flow":clampi(105-chain*4+groups.alkene*20+branches*8-groups.hydroxyl*5,0,100),"oxidation":clampi(10+groups.alkene*24+groups.thiol*10,0,100),"assembly":clampi(groups.hydroxyl*8+groups.carboxyl*16+groups.amino*20+groups.phosphate*25+groups.amide*10+groups.ester*8,0,100)}
	p.merge({"groups":groups,"sites":sites,"carbon_count":carbons,"chain":chain,"branches":branches,"rings":rings,"properties":values,"lipid_relevant":groups.carboxyl>0 and chain>=8},true)
	return p

func mark(groups:Dictionary,sites:Dictionary,k:String,nodes:Array):
	groups[k]+=1;sites[k].append(nodes)

func other_neighbor(adj:Array,i:int,excluded:int)->int:
	for j in adj[i]:
		if j!=excluded:return j
	return -1

# For trees this gives the longest carbon path; on a ring it is a diameter lower bound.
func carbon_chain(a:Array,adj:Array)->int:
	var longest=0
	for i in range(a.size()):
		if a[i]!="C":continue
		var dist={i:0};var queue=[i];var idx=0
		while idx<queue.size():
			var x=queue[idx];idx+=1
			for j in adj[x]:
				if a[j]!="C" or dist.has(j):continue
				dist[j]=int(dist[x])+1;queue.append(j)
		for j in dist:longest=maxi(longest,int(dist[j])+1)
	return longest

func groups_text(p:Dictionary)->String:
	if not p.ok:return "等待完整骨架"
	var parts:Array[String]=[]
	for k in GROUP_NAMES:
		if p.groups[k]>0:parts.append(GROUP_NAMES[k]+" ×"+str(p.groups[k]))
	return "、".join(parts) if not parts.is_empty() else "未识别当前官能团"

func module_inputs(i:int,sugar_source:String)->Dictionary:
	if i==1:return {sugar_source:1}
	if i==4:return {"glycerol":1,fat_source:3}
	return MODULE_INPUTS[i]

func module_plan(need:Array,stock:Dictionary,sugar_source:String="glucose")->Dictionary:
	var req={};var made=need.duplicate();var byproduct=0
	for i in range(1,8):
		add_counts(req,module_inputs(i,sugar_source),int(need[i]))
		byproduct+=MODULE_WATER[i]*int(need[i])
	add_counts(req,{"water":1},maxi(0,int(need[0])-byproduct))
	made[0]=maxi(int(need[0]),byproduct)
	var p=reserve(req,stock);p.output=made;p.water=byproduct;p.request=req
	return p

# Precursor reconfiguration is a fictional printer operation limited to related
# indexed skeletons. It is not a lab reaction or a claim of synthetic feasibility.
func edge_map(g:Dictionary)->Dictionary:
	var result={}
	for e in g.edges:result[Vector2i(mini(e[0],e[1]),maxi(e[0],e[1]))]=int(e[2])
	return result

func precursor_changes(source:String,target:String)->int:
	if source==target or not catalog.has(source) or not catalog.has(target):return -1
	var a=catalog[source].graph;var b=catalog[target].graph
	if a.atoms!=b.atoms:return -1
	var x=edge_map(a);var y=edge_map(b);var keys=x.keys()
	for k in y:
		if not keys.has(k):keys.append(k)
	var changes=0
	for k in keys:changes+=absi(int(x.get(k,0))-int(y.get(k,0)))
	return changes if changes>0 and changes<=4 else -1

func precursors(target:String)->Array:
	var out=[]
	for id in catalog:
		if precursor_changes(id,target)>0:out.append(id)
	return out

func blueprint_plan(target:String,source:String,n:int,mode:String)->Dictionary:
	if not catalog.has(target) or n<1 or n>100 or not mode in ["balanced","fast","eco"]:return {"ok":false,"reason":"无效蓝图参数"}
	var b=catalog[target].graph;var need=molecule_cost(target);var cost={};var recovered={};var consume={}
	var actions=b.atoms.size()+b.edges.size()+1
	if source!="":
		var delta=precursor_changes(source,target)
		if delta<0:return {"ok":false,"reason":"前体与目标骨架不匹配"}
		var have=molecule_cost(source);consume[source]=n;actions=delta+2
		for el in ELEMENTS:
			var diff=int(need.get(el,0))-int(have.get(el,0))
			if diff>0:cost[el]=diff*n
			elif diff<0:recovered[el]=-diff*n
	else:add_counts(cost,need,n)
	var energy=actions*n+4
	var cycles=actions*n+2
	if mode=="fast":energy=ceili(energy*1.5);cycles=ceili(cycles*0.6)
	elif mode=="eco":energy=ceili(energy*0.65);cycles=ceili(cycles*1.5)
	var steps=["装载元素" if source=="" else "装载 "+catalog[source].name,"重组骨架" if source!="" else "构建骨架","价态与连接验证","产物入库"]
	return {"ok":true,"target":target,"source":source,"n":n,"mode":mode,"cost":cost,"recovered":recovered,"consume":consume,"energy":energy,"cycles":cycles,"actions":actions,"steps":steps}
