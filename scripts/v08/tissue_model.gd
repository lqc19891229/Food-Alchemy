extends "res://scripts/v07/engineering_model.gd"
# Ordered, integer-only settings make the assembly signature stable across saves.
const CONTROL_KEYS=["protein_length","starch_length","starch_branch","fiber_length","network","alignment","dispersion","aeration","layering"]
const CONTROL_NAMES={"protein_length":"蛋白质链长","starch_length":"淀粉链长","starch_branch":"淀粉支链","fiber_length":"纤维链长","network":"网络缔合","alignment":"定向铺设","dispersion":"脂质分散","aeration":"引入孔隙","layering":"分层铺设"}
const STRUCTURE_NAMES=["定向纤维","纤维脂质复合","植物细胞样","颗粒储能","凝胶网络","流体 / 分散","多孔结构","层叠薄膜"]
const TEXTURES=["柔韧","肥嫩","水润","紧密","软嫩","顺滑","酥松","薄韧"]
const METRICS={"water":"含水","firmness":"紧实度","elasticity":"弹性","viscosity":"黏稠度","porosity":"孔隙率倾向","dispersion":"分散程度","alignment":"纤维定向","layering":"分层程度"}
const POLYMERS=[2,3,5]
var config:Dictionary=default_config()

static func default_config()->Dictionary:
	return {"protein_length":2,"starch_length":2,"starch_branch":0,"fiber_length":2,"network":1,"alignment":1,"dispersion":1,"aeration":0,"layering":0}

func sanitize(c:Dictionary)->Dictionary:
	var out=default_config()
	for k in CONTROL_KEYS:
		var n=int(c.get(k,out[k]))
		if k.ends_with("_length"):out[k]=2+2*clampi(roundi((n-2)/2.0),0,2)
		else:out[k]=clampi(n,0,2)
	out.starch_branch=mini(int(out.starch_branch),(int(out.starch_length)-2)/2)
	return out

# Archive references describe manufacturing settings, not a forced output type.
func reference_config(s:int)->Dictionary:
	var c=default_config()
	for k in ["network","alignment","dispersion","aeration","layering"]:c[k]=0
	match s:
		0:c.alignment=2;c.network=1
		1:c.alignment=2;c.network=1;c.dispersion=1
		4:c.network=2
		5:c.dispersion=2
		6:c.aeration=2;c.network=1
		7:c.layering=2
	return c

# Unused controls cannot create hollow variants or consume nonexistent material.
func signature(v:Array,c:Dictionary)->Array:
	var a=sanitize(c);var defaults=default_config()
	if v[3]==0:a.protein_length=defaults.protein_length
	if v[2]==0:a.starch_length=defaults.starch_length;a.starch_branch=0
	if v[5]==0:a.fiber_length=defaults.fiber_length
	if v[2]+v[3]+v[5]==0:a.network=0;a.aeration=0
	if v[3]+v[5]==0:a.alignment=0
	if v[4]==0:a.dispersion=0
	if v[2]+v[3]+v[4]==0:a.layering=0
	var out:Array=[]
	for k in CONTROL_KEYS:out.append(int(a[k]))
	return out

func material_key(i:int,c:Dictionary)->String:
	var a=sanitize(c)
	match i:
		2:return "2:%d:%d"%[a.starch_length,a.starch_branch]
		3:return "3:%d"%a.protein_length
		5:return "5:%d"%a.fiber_length
	return ""

func material_name(i:int,c:Dictionary)->String:
	var a=sanitize(c)
	match i:
		2:return "α链 %d · 支链 %d"%[a.starch_length,a.starch_branch]
		3:return "肽链 %d"%a.protein_length
		5:return "β链 %d"%a.fiber_length
	return ""

func valid_stock_key(i:int,key:String)->bool:
	var c=default_config()
	for length in [2,4,6]:
		for branch in range(3):
			c.protein_length=length;c.starch_length=length;c.fiber_length=length;c.starch_branch=branch
			if material_key(i,c)==key:return true
	return false

# Representative topology at the monomer level. These are symbolic linkage
# types, not atom-resolution polymer structures or real synthesis conditions.
func polymer_topology(i:int,c:Dictionary)->Dictionary:
	var a=sanitize(c)
	var nodes:Array=[];var links:Array=[]
	var length=0;var branch=0;var linkage=""
	match i:
		2:length=int(a.starch_length);branch=int(a.starch_branch);linkage="α(1→4)"
		3:length=int(a.protein_length);linkage="肽键"
		5:length=int(a.fiber_length);linkage="β(1→4)"
		_:return {"nodes":nodes,"links":links}
	for n in range(length):
		nodes.append(("glycine" if n%2==0 else "alanine") if i==3 else "glucose")
	var trunk=length-branch
	for n in range(1,trunk):links.append([n-1,n,linkage])
	for n in range(branch):links.append([n+1,trunk+n,"α(1→6)"])
	return {"nodes":nodes,"links":links}

func topology_text(i:int,c:Dictionary)->String:
	var p=polymer_topology(i,c)
	var counts={}
	for link in p.links:counts[link[2]]=int(counts.get(link[2],0))+1
	var text:Array[String]=[]
	for key in counts:text.append(key+" ×"+str(counts[key]))
	return "%d 单体 · %s · 净回收水 %d"%[p.nodes.size()," / ".join(text),p.links.size()]

func module_inputs(i:int,sugar_source:String)->Dictionary:
	if i in POLYMERS:
		var req={}
		for id in polymer_topology(i,config).nodes:req[id]=int(req.get(id,0))+1
		return req
	return super.module_inputs(i,sugar_source)

func module_water(i:int)->int:
	return polymer_topology(i,config).links.size() if i in POLYMERS else MODULE_WATER[i]

func module_plan(need:Array,stock:Dictionary,sugar_source:String="glucose")->Dictionary:
	var req={};var made=need.duplicate();var water=0
	for i in range(1,8):
		add_counts(req,module_inputs(i,sugar_source),int(need[i]))
		water+=module_water(i)*int(need[i])
	add_counts(req,{"water":1},maxi(0,int(need[0])-water))
	made[0]=maxi(int(need[0]),water)
	var p=reserve(req,stock);p.output=made;p.water=water;p.request=req
	return p

func score(n:float)->int:return clampi(roundi(n),0,100)

func derive(v:Array,c:Dictionary,fat:String="palmitic")->Dictionary:
	var a=sanitize(c)
	var total=0.0
	for n in v:total+=float(n)
	total=maxf(1,total)
	var water=100.0*float(v[0])/total;var sugar=100.0*float(v[1])/total
	var starch=100.0*float(v[2])/total;var protein=100.0*float(v[3])/total
	var lipid=100.0*float(v[4])/total;var fiber=100.0*float(v[5])/total;var membrane=100.0*float(v[6])/total
	var polymer=starch+protein+fiber;var solid=polymer+lipid
	var pp=(float(a.protein_length)-2)/4.0;var sp=(float(a.starch_length)-2)/4.0;var fp=(float(a.fiber_length)-2)/4.0
	var branch=float(a.starch_branch)/2.0;var network=float(a.network)/2.0
	var orientation=float(a.alignment)/2.0;var dispersal=float(a.dispersion)/2.0;var pore=float(a.aeration)/2.0;var lay=float(a.layering)/2.0
	var fat_flow=describe(catalog[fat if FATS.has(fat) else "palmitic"].graph).properties.flow
	var fat_hard=(100.0-float(fat_flow))/100.0
	var linked=(protein*(0.45+0.45*pp)+starch*(0.35+0.35*sp)*(1.0-0.30*branch)+fiber*(0.65+0.35*fp))*network*2.1
	var directional=(protein*(0.5+0.5*pp)+fiber*(0.7+0.3*fp))*orientation*3.0
	var holes=polymer*pore*(0.8+0.45*network)+water*pore*0.15 if polymer>=15 and water>=8 else 0.0
	var layers=solid*lay*1.5 if starch+protein+lipid>=15 else 0.0
	var dispersed=(lipid*0.8+water*0.35+membrane*3.0)*dispersal if lipid>0 else 0.0
	var density=score(12+solid*0.78+linked*0.16-holes*0.50)
	var firmness=score(15+starch*(0.50+0.28*sp)*(1-0.25*branch)+protein*(0.60+0.23*pp)+fiber*(0.85+0.2*fp)+lipid*fat_hard*0.42+linked*0.33-water*0.16-holes*0.20)
	var elasticity=score(protein*(0.55+pp*0.55)+fiber*0.25+linked*0.62+directional*0.22-lipid*0.1)
	var viscosity=score(starch*(0.55+0.4*sp+0.45*branch)+sugar*0.28+protein*0.20+linked*0.38+dispersed*0.22-water*0.08+lipid*0.17)
	var grain=score(starch*(1.0-0.55*network)*(1.0-0.25*branch)+fiber*0.32+protein*0.22)
	var s=5
	# Rules are based on material capability plus printer settings. The order
	# resolves competing layouts; no food ID or chosen tissue class is involved.
	if a.layering==2 and starch+protein+lipid>=15:s=7
	elif a.aeration==2 and polymer>=15 and water>=8:s=6
	elif a.dispersion==2 and lipid>0 and water+lipid>=35:s=5
	elif a.alignment==2 and protein>=4 and water+lipid>=15:
		s=1 if a.dispersion>0 and lipid>0 else 0
	elif a.network==2 and water>=20 and polymer>=2:s=4
	elif water>=20 and fiber>=1:s=2
	elif a.network>=1 and water>=20 and polymer>=8 and protein+starch>=8:s=4
	elif a.alignment>=1 and protein>=4 and water+lipid>=15:s=1 if lipid>=10 else 0
	elif solid>=15:s=3
	elif water+lipid>=35:s=5
	var params=[density,score(directional),score(holes),score(layers),score(dispersed),score(linked),grain]
	var metrics={"water":score(water),"firmness":firmness,"elasticity":elasticity,"viscosity":viscosity,"porosity":params[2],"dispersion":params[4],"alignment":params[1],"layering":params[3]}
	var texture=TEXTURES[s]
	# Within one organization type, chain properties can change the descriptor.
	if s==4:
		if firmness>=68:texture="紧密"
		elif viscosity>=55:texture="黏稠"
	elif s==5 and viscosity>=55:texture="黏稠"
	elif s==0 and elasticity<25:texture="软嫩"
	elif s==2 and firmness>=60:texture="爽脆"
	return {"structure":s,"name":STRUCTURE_NAMES[s],"texture":texture,"params":params,"metrics":metrics,"config":a}

func process_config(c:Dictionary,op:String)->Dictionary:
	var a=sanitize(c)
	match op:
		"研磨":a.alignment=0;a.layering=0;a.aeration=0
		"蒸煮":a.network=2;a.alignment=0;a.aeration=0
		"乳化":a.dispersion=2;a.layering=0;a.alignment=0;a.aeration=0;a.network=0
	return a
