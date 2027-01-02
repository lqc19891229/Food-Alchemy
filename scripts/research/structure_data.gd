extends RefCounted
const Lab=preload("res://scripts/research/research_data.gd")

# Spatial rules are fictional data structures; the same tokens keep their V23 identity.
# A port uses one of the six axial directions, rotated by the player.
const SPATIAL={
	"m:fiber":[["cluster","e:O"]],
	"m:aroma":[["port","e:S","e:C"]],
	"m:plant_protein":[["port","e:S","e:C"]],
	"t:grain":[["port","m:fiber","m:starch"]],
	"t:legume":[["port","m:starch","m:plant_protein"]],
	"t:muscle":[["cluster","m:lipid"]],
	"t:fish":[["cluster","m:water"]],
	"t:fruit":[["port","m:fiber","m:water"]],
	"t:fungus":[["cluster","m:fiber"]],
	"t:spice":[["cluster","m:fiber"],["port","m:lipid","m:aroma"]],
	"t:oilfruit":[["port","m:aroma","m:lipid"]],
	"f:rice":[["cluster","t:grain"],["cluster","m:starch"]],
	"f:beef":[["cluster","t:muscle"],["cluster","m:lipid"],["near","t:muscle"],["port","m:mineral","t:muscle"]],
	"f:chicken":[["interleave","t:muscle","m:animal_protein"]],
	"f:salmon":[["cluster","t:fish"],["cluster","m:lipid"],["rim","m:pigment"]],
	"f:tomato":[["interleave","t:fruit","m:water"],["port","m:pigment","t:fruit"]],
	"f:apple":[["cluster","m:fiber"],["port","m:acid","t:fruit"]],
	"f:chickpea":[["cluster","t:legume"],["port","m:fiber","t:legume"]],
	"f:mushroom":[["cluster","t:fungus"],["port","m:aroma","t:fungus"]],
	"f:pepper":[["interleave","t:spice","m:aroma"],["port","m:lipid","m:aroma"]],
	"f:olive":[["near","t:oilfruit"],["cluster","m:lipid"],["rim","m:pigment"]]
}
static func rules(id:String)->Array:return SPATIAL.get(id,[])
static func description(rule:Array)->String:
	var a:String=Lab.label(rule[1])
	match rule[0]:
		"cluster":return a+"必须连成一个连续区域"
		"near":return a+"全部紧邻中央核心"
		"rim":return a+"必须位于最外环"
		"interleave":return a+"与"+Lab.label(rule[2])+"交错：两类每格均需紧邻另一类"
		"port":return a+"的箭头接口必须指向相邻的"+Lab.label(rule[2])
	return ""

static func engineering_id(p:Dictionary)->String:
	return "engineering:"+p.material if p.layer=="食材复原" else ("engineering:chem" if p.layer=="化学工程" else "engineering:tissue")
static func documents()->Dictionary:
	var out:Dictionary=Lab.documents()
	out["engineering:chem"]={"book":"基础物质工程残卷","title":"元素结构标注","text":"恢复各通用物质的工程标记数量、核心及连接要求。"}
	out["engineering:tissue"]={"book":"生物组织工程手册","title":"组织区域标注","text":"恢复组织构建的数量和空间接口说明。"}
	for p in Lab.projects().values():
		if p.layer=="食材复原":
			out[engineering_id(p)]={"book":"食品复原工程档案","title":p.title+" · 完整工程标注","text":"恢复该食材的精确工程数量和组织拓扑。"}
	return out
static func hard_docs(p:Dictionary)->Array:
	return ["species:"+p.material] if p.layer=="食材复原" else []
static func display_docs(p:Dictionary)->Array:
	var out:Array=p.docs.duplicate()
	out.append(engineering_id(p))
	return out
