extends "res://scripts/v11/factory_model.gd"
const SpatialProgram=preload("res://scripts/v13/spatial_program.gd")
func _init():
	interpreter=SpatialProgram.new()

func bond_name(id:String,ctx:Dictionary)->String:
	var p=ctx.get("programs",{}).get(id,{})
	if not p.is_empty() and interpreter.is_spatial(p.ops):return p.name+" · 矩阵 %d指令"%(p.ops.size()-1)
	return super.bond_name(id,ctx)
