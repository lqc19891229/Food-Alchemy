extends SceneTree
const Matrix=preload("res://scripts/v13/reaction_matrix.gd")
const Program=preload("res://scripts/v13/spatial_program.gd")
var model=Matrix.new()
var failures=0
func check(ok:bool,desc:String):
	if not ok:failures+=1;printerr("FAIL: "+desc)
func _initialize():call_deferred("run")
static func solution(id:String)->Array:
	var model=Matrix.new();var coords=[]
	match id:
		"water":coords=[Vector2i(4,3)]
		"glycine":coords=[Vector2i(6,3),Vector2i(7,3),Vector2i(7,2),Vector2i(7,4),Vector2i(6,4)]
		"glycerol":coords=[Vector2i(5,3),Vector2i(6,3),Vector2i(7,3),Vector2i(5,2),Vector2i(6,2),Vector2i(7,2)]
		"glucose":
			for y in [3,2]:
				for x in range(4,10):coords.append(Vector2i(x,y))
	var g=model.chemistry.catalog[id].graph
	var indices=range(coords.size())
	indices.sort_custom(func(a,b):return coords[a].x>coords[b].x)
	var ops=[]
	for i in indices:
		var p=coords[i]
		ops.append(["feed",g.atoms[i],0,p.y]);ops.append(["slide",0,p.y,p.x,p.y])
	for e in g.edges:
		var a=coords[e[0]];var b=coords[e[1]]
		ops.append(["bond",a.x,a.y,b.x,b.y,e[2]])
	ops.append(["seal"]);ops.append(["export"]);return ops
func apply_ok(s:Dictionary,op:Array)->Dictionary:
	var r=model.apply(s,op);check(r.ok,model.describe(op)+" "+r.get("reason",""))
	return r.get("state",s)
func run():
	for id in Matrix.TARGETS:
		var ops=solution(id);var p=model.replay(id,ops)
		check(p.ok,"solve "+id+" "+p.get("reason",""))
		if p.ok:
			check(p.cost==model.chemistry.molecule_cost(id),"exact atoms "+id)
			check(p.snapshots[-1].exported and model.total_stock(p.snapshots[-1])==0,"closed inventory "+id)
			check(p.cycles>=ops.size(),"cycles "+id)
			print(id," instructions ",p.actions," cycles ",p.cycles," energy ",p.energy)
		check(not model.replay(id,ops.slice(0,-1)).ok,"must export "+id)
		var prog=Program.new();var marked=[["matrix",id]]+ops
		var b={"source":"","target":id,"mode":"balanced","ops":marked}
		var restored=JSON.parse_string(JSON.stringify(b))
		check(prog.plan(restored,2).ok and prog.key_for("",marked,"balanced")==prog.key_for("",restored.ops,"balanced"),"serialized replay "+id)
	var s=model.initial("glycine")
	check(not model.apply(s,["feed","C",2,2]).ok,"feed only rail")
	s=apply_ok(s,["feed","C",0,2]);s=apply_ok(s,["slide",0,2,3,2])
	s=apply_ok(s,["feed","O",0,2])
	var before=s.duplicate(true)
	check(not model.apply(s,["slide",0,2,5,2]).ok and s==before,"collision atomic")
	check(not model.apply(s,["bond",0,2,3,2,1]).ok,"no remote bonds")
	s=apply_ok(s,["slide",0,2,2,2])
	check(not model.apply(s,["bond",2,2,3,2,3]).ok,"oxygen valence")
	s=apply_ok(s,["bond",2,2,3,2,2])
	s=apply_ok(s,["rotate",3,2,1])
	check(s.atoms.has(Vector2i(3,1)),"rotate connected fragment")
	s=apply_ok(s,["slide",3,2,4,2])
	check(s.atoms.has(Vector2i(4,1)) and s.atoms.has(Vector2i(4,2)),"move entire fragment")
	s=apply_ok(s,["bond",4,2,4,1,0])
	s=apply_ok(s,["slide",4,1,0,1]);s=apply_ok(s,["recycle",0,1])
	check(s.stock.O==2,"recycled atom restored")
	check(not model.apply(s,["seal"]).ok,"wrong skeleton blocked")
	check(not model.apply(s,["slide",4,2,4.5,3]).ok,"invalid coordinates")
	# Alternate water solution has same molecule and different time/cost.
	var a=model.replay("water",solution("water"))
	var b=model.replay("water",[["feed","O",0,0],["slide",0,0,8,0],["seal"],["export"]])
	check(a.ok and b.ok and a.cycles<b.cycles and a.cost==b.cost,"multiple routes with score tradeoffs")
	print("REACTION MATRIX TESTS: ",failures," failures");quit(failures)
