extends RefCounted
const Profiles=preload("res://scripts/v05/element_profiles.gd")
const ELEMENTS=["C","H","O","N","P","S","Na","Cl","K","Ca","Mg","Fe"]
const ELEMENT_NAMES=["碳","氢","氧","氮","磷","硫","钠","氯","钾","钙","镁","铁"]
const MOLECULES=["水分","糖类","淀粉","蛋白质","脂质","纤维","膜质","风味前体"]
const STRUCTURES=["定向纤维","纤维脂质复合","植物细胞","颗粒储能","凝胶网络","乳化分散","多孔结构","层叠薄膜"]
const AROMAS=["中性","氨基鲜香","脂质香","矿物鲜香","乳脂香","糖香","果酸香","草本香","含硫香","坚果香"]
# 1 molecular point costs 10 abstract elemental units. Equal carbohydrate
# costs do not imply equal structures or actual molecular stoichiometry.
const COSTS=[
	[0,2,8,0,0,0],[4,1,5,0,0,0],[4,1,5,0,0,0],
	[4,1,2,2,0,1],[7,2,1,0,0,0],[4,1,5,0,0,0],
	[4,1,3,1,1,0],[4,1,3,1,0,1]
]
const TRACE=[
	[0,0,0,0,0,0],[0,0,1,0,0,1],[0,0,0,0,0,0],
	[1,1,0,0,0,0],[0,0,0,1,0,0],[0,0,1,0,0,0],
	[0,0,1,0,0,0],[0,0,0,0,1,0],[0,0,0,0,0,0],[0,0,0,0,1,0]
]
const SEASON_COST={"spi":{"C":4,"H":2,"O":3,"N":1},"num":{"C":5,"H":2,"O":2,"N":1},"swe":{"C":4,"H":1,"O":5},"sou":{"C":3,"H":2,"O":5},"sal":{"Na":5,"Cl":5},"uma":{"C":4,"H":1,"O":3,"N":2},"aro":{"C":4,"H":2,"O":2,"N":1,"S":1},"bit":{"C":4,"H":2,"O":3,"N":1}}
var data
var profiles:Dictionary={}
var custom:Dictionary={}
var compositions:Dictionary={}
var recovered:Dictionary={}
const STRUCT_PARAMS=[[70,90,10,10,25,65,25],[65,75,10,45,55,55,30],[60,20,15,10,15,40,45],[75,10,5,5,15,35,65],[35,10,15,5,55,75,15],[15,0,5,0,90,10,10],[30,15,75,10,30,35,35],[55,50,15,90,45,45,25]]
const PARAM_NAMES=["密度","纤维定向","孔隙","分层","脂质分散","交联","颗粒"]

func _init(d):
	data=d
	for id in Profiles.PROFILES:
		var r=Profiles.PROFILES[id]
		profiles[id]={"molecules":r[0].duplicate(),"structure":r[1],"aroma":r[2]}
		compositions[id]=r[0].duplicate()
		# The compatibility identity and texture are outputs of identification.
		data.items[id].molecular_profile=profiles[id].duplicate(true)
		data.items[id].profile.water=r[0][0]

func zero()->Dictionary:
	var v={}
	for e in ELEMENTS:v[e]=0
	return v

func element_cost(v:Array,aroma:int)->Dictionary:
	var out=zero()
	for i in range(8):
		for j in range(6):out[ELEMENTS[j]]+=int(v[i])*COSTS[i][j]
	for j in range(6):out[ELEMENTS[j+6]]+=TRACE[aroma][j]*int(v[7])
	return out

func total(v:Array)->int:
	var n=0
	for x in v:n+=int(x)
	return n

func valid(v:Array,s:int,a:int)->bool:
	if v.size()!=8 or s<0 or s>=STRUCTURES.size() or a<0 or a>=AROMAS.size():return false
	for x in v:
		if x<0 or x>100 or int(x)!=x:return false
	if total(v)!=100:return false
	if a!=0 and v[7]<1:return false
	match s:
		0,1:return v[3]>=4 and v[0]+v[4]>=15
		2:return v[0]>=20 and v[5]>=1
		3:return v[2]+v[3]+v[4]+v[5]>=15
		4:return v[0]>=20 and v[2]+v[3]+v[5]>=2
		5:return v[0]+v[4]>=35
		6:return v[2]+v[3]+v[5]>=15 and v[0]>=8
		7:return v[2]+v[3]+v[4]>=15
	return false

func identify(v:Array,s:int,a:int,params:Array=[])->String:
	if not valid(v,s,a):return ""
	if not params.is_empty() and params!=STRUCT_PARAMS[s]:return ""
	# Exact canonical signatures are intentionally unambiguous; unseen but
	# stable mixtures are new synthetic foods rather than forced matches.
	for id in profiles:
		var p=profiles[id]
		if p.structure==s and p.aroma==a and p.molecules==v:return id
	return ""

func flavor_for(v:Array,a:int)->Dictionary:
	var f={}
	if v[1]>=5:f.swe=1
	if v[3]>=15:f.uma=1
	if a in [1,2,3,4,7,8,9]:f.aro=1
	if a==6:f.sou=1
	return f

func make_custom(id:String,v:Array,s:int,a:int,n:String="",form:String="原始",params:Array=[])->Dictionary:
	var texture=["柔韧","肥嫩","水润","紧密","软嫩","顺滑","酥松","薄韧"][s]
	if params.is_empty():params=STRUCT_PARAMS[s].duplicate()
	return {"id":id,"base_id":id,"name":n if n!="" else "合成样品 "+id.substr(4,6),"kind":"food","texture":texture,"form":form,"inputs":[],"mods":[],"cap":2,"tags":["自由合成"],"flavors":flavor_for(v,a),"profile":{"water":int(round(100.0*v[0]/maxi(1,total(v)))),"firmness":roundi((params[0]+params[5])*0.5),"porosity":params[2]},"composition":{},"molecular_profile":{"molecules":v.duplicate(),"structure":s,"aroma":a,"params":params.duplicate()}}

func register_custom(item:Dictionary):
	var id:String=item.id
	custom[id]=item.duplicate(true)
	data.items[id]=item.duplicate(true)
	compositions[id]=item.molecular_profile.molecules.duplicate()

func print_food(v:Array,s:int,a:int,params:Array=[])->String:
	if not valid(v,s,a):return ""
	if params.is_empty():params=STRUCT_PARAMS[s].duplicate()
	if params.size()!=7:return ""
	for x in params:
		if x<0 or x>100 or int(x)!=x:return ""
	var id=identify(v,s,a,params)
	if id!="":return id
	var normalized:Array=[]
	for x in v:normalized.append(int(x))
	var normalized_params:Array=[]
	for x in params:normalized_params.append(int(x))
	id="syn_"+JSON.stringify([normalized,s,a,normalized_params]).sha256_text().substr(0,16)
	if not data.items.has(id):register_custom(make_custom(id,normalized,s,a,"","原始",normalized_params))
	return id

func sum_vectors(a:Array,b:Array)->Array:
	var v=[]
	for i in range(8):v.append(int(a[i])+int(b[i]))
	return v

func get_molecules(id:String)->Array:
	var root:String=data.items[id].base_id
	return compositions.get(root,[0,0,0,0,0,0,0,0]).duplicate()

# Transfer material through existing named reaction routes. The legacy
# five-component accounting remains intact for archive compatibility.
func propagate_reactions(reactor):
	# Repeated topological relaxation handles imported rules declared before
	# their precursors. No new molecular mass is created by named reactions.
	for pass_index in range(8):
		for rule in reactor.all_rules:
			var v=[0,0,0,0,0,0,0,0]
			for id in rule.inputs:v=sum_vectors(v,get_molecules(id))
			if rule.sides.size()==1:
				var side=[0,0,0,0,0,0,0,0]
				var keys=[4] if rule.inputs[0]=="b09_mea" else [2,3,5]
				for k in keys:side[k]=v[k];v[k]=0
				compositions[rule.sides[0]]=side
			var water=0
			if rule.op=="脱水":water=roundi(v[0]*0.4)
			elif rule.op in ["烘焙","煎制"]:water=roundi(v[0]*0.15)
			v[0]-=water
			compositions[rule.primary]=v
			recovered[rule.primary]=water
			for x in rule.variants:
				compositions[x]=v.duplicate()
				recovered[x]=water
	for id in compositions:
		if not data.items.has(id):continue
		var v:Array=compositions[id]
		var item:Dictionary=data.items[id]
		item.profile.water=roundi(100.0*v[0]/maxi(1,total(v)))
		if not item.has("molecular_profile"):
			var source:String=item.get("source_id","")
			var inherited:Dictionary=data.items.get(source,{}).get("molecular_profile",{})
			var st:int=inherited.get("structure",4)
			if item.get("reaction_op","")=="乳化":st=5
			elif item.get("reaction_op","")=="研磨":st=4 if v[0]>20 else 3
			elif item.texture=="酥松":st=6
			item.molecular_profile={"molecules":v.duplicate(),"structure":st,"aroma":inherited.get("aroma",0)}

# Generic processing for stable free-form samples; named paths take
# precedence. Pure preview returns a descriptor; only execution registers it.
func generic_plan(ids:Array,op:String,e:int,c:int,h:int)->Dictionary:
	if ids.size()!=1 or not data.items.has(ids[0]):return {"ok":false,"reason":"通用反应需要单份有效样品。"}
	var src:Dictionary=data.items[ids[0]]
	if not src.has("molecular_profile") or not src.mods.is_empty():return {"ok":false,"reason":"没有适用的通用反应。"}
	var p:Dictionary=src.molecular_profile
	var v:Array=get_molecules(ids[0])
	var s:int=p.structure
	var a:int=p.aroma
	var form:String=""
	var waste=0
	var dose=roundi(float(e)*c/50.0)
	match op:
		"切分":form="薄片"
		"研磨":form="泥状";s=4 if v[0]>20 else 3
		"脱水":
			if dose<25 or dose>95 or h>65 or v[0]<5:return {"ok":false,"reason":"脱水条件或水分不足。"}
			waste=mini(v[0],maxi(1,roundi(v[0]*0.4)));v[0]-=waste;form="干燥"
		"蒸煮":
			if dose<25 or dose>95 or h<25 or v[0]<15 or v[2]+v[3]<5:return {"ok":false,"reason":"需要含水的淀粉或蛋白质及稳定湿热剂量。"}
			form="熟制";s=4
		"乳化":
			if v[0]<15 or v[4]<5 or v[6]<1:return {"ok":false,"reason":"需要水、脂质及膜质。"}
			form="乳化";s=5
		"冷冻":
			if dose<25 or dose>95 or v[0]<10:return {"ok":false,"reason":"水分或反应剂量不合适。"}
			form="冷冻"
		_:return {"ok":false,"reason":"此工艺尚无通用模型，请尝试切分、研磨、蒸煮、乳化、冷冻或脱水。"}
	if form==src.get("form","原始"):return {"ok":false,"reason":"样品已处于该状态。"}
	var params:Array=p.get("params",STRUCT_PARAMS[s]).duplicate() if s==p.structure else STRUCT_PARAMS[s].duplicate()
	if op=="脱水":params[0]=mini(100,params[0]+15)
	var id="syn_"+JSON.stringify([v,s,a,form,params]).sha256_text().substr(0,16)
	var item=make_custom(id,v,s,a,"合成"+form+"样品 "+id.substr(4,6),form,params)
	return {"ok":true,"primary":id,"outputs":{id:1},"reason":"通用结构反应匹配；回收水分 %d U。"%waste,"item":item,"water_recovered":waste}
