extends RefCounted
# Reconstructed, fictional archive evidence; never a real analytical instrument.
const ORDER=["recipe","composition","molecules","structure","flavor"]
const LABELS={"recipe":"残缺菜谱","composition":"成分分析","molecules":"分子分析","structure":"组织分析","flavor":"感官记录"}
const SOURCES={"recipe":"旧时代文字记录","composition":"保存的样本成分记录","molecules":"历史谱图解释 · 代表分子","structure":"历史组织截面记录","flavor":"感官评价档案"}
const FOCUS={"mapo":"water","dumpling":"glycine","pork":"glycerol","sushi":"glucose","burger":"glycine","hummus":"glycerol","taco":"glucose","fish_chips":"glycerol","fruit_yogurt":"glycine","icecream_cup":"glucose"}
const PURPOSE={"water":"含水基质","glycine":"蛋白质链的代表单体","glycerol":"脂质与膜质的骨架","glucose":"糖类、淀粉与纤维的代表单体"}
const UNITS=["水分","糖类","淀粉","蛋白质","脂质","膳食纤维","膜质","风味载体"]
# Resolve processed or composite role IDs through their actual registered inputs.
# Each role uses its first accepted, resolvable reference; variants remain valid.
func resolve_refs(id:String,profiles:Dictionary,items:Dictionary,depth:int=0)->Array:
	if profiles.has(id):return [id]
	if depth>=8 or not items.has(id):return []
	var out=[]
	for source in items[id].get("inputs",[]):
		for base in resolve_refs(source,profiles,items,depth+1):
			if not base in out:out.append(base)
	return out

func role_refs(archive:Dictionary,profiles:Dictionary,items:Dictionary)->Array:
	var out=[]
	for role in archive.roles:
		for id in role.ids:
			var refs=resolve_refs(id,profiles,items)
			if not refs.is_empty():
				out.append({"role":role.name,"ids":refs})
				break
	return out

func focus(archive:Dictionary)->String:return str(FOCUS.get(archive.id,""))

func sanitize(raw)->Dictionary:
	var out={}
	if raw is Dictionary:
		for key in ORDER:
			if raw.get(key,false)==true:out[key]=true
	return out

func count(raw)->int:return sanitize(raw).size()
func complete(raw)->bool:return count(raw)==ORDER.size()
func full()->Dictionary:
	var out={}
	for key in ORDER:out[key]=true
	return out

func interval(n:int)->String:
	if n==0:return "未检出"
	if n<10:return "少量 (1–9 U)"
	var lo=int(n/10)*10
	return "%d–%d U"%[lo,mini(100,lo+9)]

func composition(archive:Dictionary,profiles:Dictionary,items:Dictionary)->Array:
	var out=[]
	for role in role_refs(archive,profiles,items):
		# First accepted reference represents the historical sample, not a unique solution.
		# Multiple precursor inputs of a complex base each get their own record.
		for id in role.ids:
			var p=profiles[id]
			var bands=[]
			for i in range(UNITS.size()):
				if int(p.molecules[i])>0:bands.append({"name":UNITS[i],"band":interval(int(p.molecules[i])),"low":int(p.molecules[i]/10)*10})
			out.append({"role":role.role,"id":id,"bands":bands})
	return out

func candidates(archive:Dictionary,profiles:Dictionary,items:Dictionary,bonds)->Dictionary:
	var result={}
	for record in composition(archive,profiles,items):
		var p=profiles[record.id]
		for i in range(UNITS.size()):
			if int(p.molecules[i])<=0:continue
			for id in bonds.MODULE_INPUTS[i]:
				if not result.has(id):result[id]=[]
				var reason=UNITS[i]
				if reason not in result[id]:result[id].append(reason)
		# Existing aroma model supplies representative molecules, not new compounds.
		var aroma=bonds.FLAVOR_PROFILES[int(p.aroma)]
		for i in range(aroma.size()):
			if int(aroma[i])>0:
				var id=bonds.FLAVOR_IDS[i]
				if not result.has(id):result[id]=[]
				if "风味前体" not in result[id]:result[id].append("风味前体")
	return result

func recipe_lines(archive:Dictionary)->Array:
	var out=[]
	for hint in archive.hints:
		if not hint.begins_with("目标：") and not hint.begins_with("分子档案参考"):out.append(hint)
	return out
