extends "res://scripts/v10/program_model.gd"
const Matrix=preload("res://scripts/v13/reaction_matrix.gd")
var matrix=Matrix.new()

func is_spatial(ops:Array)->bool:
	return not ops.is_empty() and ops[0] is Array and ops[0].size()==2 and ops[0][0]=="matrix" and ops[0][1] is String

func replay(source:String,ops:Array)->Dictionary:
	if not is_spatial(ops):return super.replay(source,ops)
	if source!="":return {"ok":false,"reason":"V0.13 反应矩阵使用元素供料"}
	var p=matrix.replay(ops[0][1],ops.slice(1))
	if p.ok:p.erase("snapshots")
	return p
