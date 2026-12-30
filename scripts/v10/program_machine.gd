extends "res://scripts/v09/machine_model.gd"
const Program=preload("res://scripts/v10/program_model.gd")
var interpreter=Program.new()

func lesson(id:String)->Dictionary:
	var l=super.lesson(id);l.context.programs=interpreter.starter()
	if id=="water":l.hint="氢、氧供料接入成键器，绑定水的教学程序。每份 H×2、O×1；输出3份水分子。自由生产可在实验台研究更多程序。"
	return l

func example(id:String)->Dictionary:
	var a=super.example(id)
	if id=="water":a["3,4"].setting=interpreter.starter().keys()[0]
	return a

func bond_options(ctx:Dictionary)->Array:return ctx.get("programs",{}).keys()

func bond_name(id:String,ctx:Dictionary)->String:
	var b=ctx.get("programs",{}).get(id,{})
	return b.get("name","未绑定 / 已删除程序")+" · "+str(b.get("ops",[]).size())+"步"

func default_bond(ctx:Dictionary)->String:
	var options=bond_options(ctx)
	return str(options[0]) if not options.is_empty() else ""

func recipe(d:Dictionary,ctx:Dictionary)->Dictionary:
	if d.type!="bond":return super.recipe(d,ctx)
	var b=ctx.get("programs",{}).get(d.setting,{})
	if b.is_empty():return {}
	var p=interpreter.plan(b,1,d.mode)
	if not p.ok or interpreter.key_for(b.source,b.ops,b.mode)!=d.setting:return {}
	var req={};var out={"m:"+p.target:1}
	for el in p.cost:req["e:"+el]=p.cost[el]
	for id in p.consume:req["m:"+id]=p.consume[id]
	for el in p.recovered:out["e:"+el]=p.recovered[el]
	return {"req":req,"out":out,"duration":p.cycles,"energy":p.energy,"target":p.target,"source":p.source,"actions":p.actions,"mode":p.mode,"steps":p.steps}
