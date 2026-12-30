extends SceneTree
const P=preload("res://scripts/v10/program_model.gd")
const M=preload("res://scripts/v10/program_machine.gd")
const C=preload("res://scripts/v10/program_canvas.gd")
const Editor=preload("res://scripts/v10/program_editor.gd")
var failures=0
func check(ok:bool,desc:String):
	if not ok:failures+=1;printerr("FAIL: "+desc)
func _initialize():call_deferred("run")

func direct(g:Dictionary)->Array:
	var ops=[]
	for el in g.atoms:ops.append(["add",el])
	for e in g.edges:ops.append(["bond",e[0],e[1],e[2]])
	return ops

func ledger(model,s:Dictionary)->Dictionary:
	var final=s.supply.duplicate();model.add_counts(final,s.output);model.add_counts(final,model.recovery(s))
	var counts={}
	for k in final:
		var parts=k.split(":");var c={parts[1]:1} if parts[0]=="e" else model.chemistry.molecule_cost(parts[1])
		model.add_counts(counts,c,final[k])
	return counts

func click(c,pos:Vector2):
	var event=InputEventMouseButton.new();event.button_index=MOUSE_BUTTON_LEFT;event.pressed=true;event.position=pos
	c._gui_input(event)

func run():
	root.size=Vector2i(1360,820)
	var p=P.new();var m=M.new()
	for id in p.chemistry.catalog:
		var ops=direct(p.chemistry.catalog[id].graph);var r=p.replay("",ops)
		check(r.ok and r.get("target","")==id,"direct program "+id)
		if r.ok:check(r.cost==p.chemistry.molecule_cost(id) and r.recovered.is_empty(),"direct element balance "+id)
	check(not p.replay("",[["add","O"],["add","C"],["bond",0,1,3]]).ok,"overvalence rejected")
	check(not p.replay("",[["add","O"],["add","O"]]).ok,"disconnected final rejected")
	check(not p.replay("",[["add","O"],["bond",0,0,1]]).ok,"self bond rejected")
	var transform=[["bond",0,6,1],["bond",1,7,2]]
	var r=p.replay("glucose",transform)
	check(r.ok and r.target=="fructose" and r.cost.is_empty() and r.recovered.is_empty(),"two-step isomer program")
	var b={"target":"fructose","source":"glucose","ops":transform,"mode":"balanced","name":"异构化"}
	var key=p.key_for(b.source,b.ops,b.mode)
	check(key==p.key_for(b.source,JSON.parse_string(JSON.stringify(transform)),b.mode),"stable after JSON")
	check(not p.plan({"target":"water","source":"glucose","ops":transform,"mode":"balanced"}).ok,"target spoof rejected")
	var ctx=m.default_context();ctx.programs={key:b}
	check(m.recipe(m.device("bond",0,"fructose"),ctx).is_empty(),"catalog shortcut blocked")
	var layout={"1,1":m.device("input",0,"m:glucose"),"2,1":m.device("bond",0,key),"3,1":m.device("output")}
	var s=m.start(layout,{"m:glucose":3},ctx,{"m:fructose":3});m.run(s)
	check(s.success and ledger(m,s)=={"C":18,"H":36,"O":18},"real factory isomer conservation")
	var waste_ops=[["add","O"],["add","C"],["delete",1]]
	r=p.replay("",waste_ops)
	check(r.ok and r.cost=={"O":1,"C":1,"H":2} and r.recovered=={"C":1},"waste atom recovered, not free")
	var w=p.starter().values()[0];check(p.plan(w).energy< p.replay("",waste_ops).energy,"inefficient program costs more")
	for id in ["water","starch","fat","gel"]:
		var l=m.lesson(id);s=m.start(m.example(id),l.supply,l.context,l.goal);m.run(s)
		check(s.success,"lesson "+id)
	# Actual canvas mouse events, undo/redo, and rejected edit.
	var c=C.new();root.add_child(c);c.size=Vector2(500,300);await process_frame
	c.start_source("");c.set_atom("O");click(c,Vector2(70,70));c.set_atom("C");click(c,Vector2(180,70));c.set_bond(3);click(c,Vector2(70,70));click(c,Vector2(180,70))
	check(c.operations.size()==2 and c.edges.is_empty(),"invalid canvas command atomic")
	c.set_bond(2);click(c,Vector2(70,70));click(c,Vector2(180,70))
	check(c.operations.size()==3 and c.edges.size()==1,"record actual bond")
	c.undo();check(c.operations.size()==2 and c.edges.is_empty(),"undo recorded command")
	c.redo();check(c.operations.size()==3 and c.edges.size()==1,"redo recorded command")
	c.set_tool("delete");click(c,Vector2(180,70));check(c.operations.size()==4 and c.atoms==["O"],"delete records reindex")
	check(p.replay("",c.operations).ok,"canvas replay")
	c.queue_free()
	var game=load("res://scenes/program.tscn").instantiate();root.add_child(game);await process_frame
	game.reset_progress()
	check(game.blueprints.size()==1 and game.research_targets.has("water"),"starter after reset")
	check(game.save_program("glucose",transform,"balanced")=="","unresearched precursor blocked")
	var sugar=direct(p.chemistry.catalog.glucose.graph);var sugar_key=game.save_program("",sugar,"balanced")
	check(sugar_key!="" and game.research_targets.has("glucose"),"verified research unlock")
	var iso=game.save_program("glucose",transform,"balanced")
	check(iso==key,"save executable precursor")
	game.refill(false)
	check(game.execute_jobs([{"key":sugar_key,"count":2},{"key":iso,"count":1}]),"transactional queue")
	check(game.small.get("fructose",0)==1 and game.program_records.has(iso),"queue executes and records")
	var before=game.machine_supply();s=game.machine.start(layout,before,game.machine_context(),{});game.machine.run(s)
	check(game.machine_supply()==before and game.commit_machine(s),"preview then real commit")
	check(game.small.get("fructose",0)>=2 and not game.discovered.has(iso),"machine yields molecules not program IDs")
	check(not game.commit_machine(s),"no duplicate commit")
	game.save_state()
	var game2=load("res://scenes/program.tscn").instantiate();root.add_child(game2);await process_frame
	check(game2.blueprints.has(iso) and game2.plan_blueprint(iso,1).ok and game2.research_targets.has("fructose"),"load verified program")
	game2.open_bond_editor();await process_frame;await process_frame
	check(game2.popup.visible,"editor opened")
	var sc=game2.popup.get_child(game2.popup.get_child_count()-1)
	for child in game2.popup.get_children():
		if child is ScrollContainer:sc=child;break
	check(sc is ScrollContainer and sc.get_child(0).get_combined_minimum_size().x<=sc.size.x,"program editor fits popup width")
	game2.open_machine();await process_frame;await process_frame
	check(game2.popup.visible,"machine opened")
	print("PROGRAM TESTS: ",failures," failures")
	quit(failures)
