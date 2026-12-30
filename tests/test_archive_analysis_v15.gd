extends SceneTree
var failures=0
func check(ok:bool,desc:String):
	if not ok:failures+=1;printerr("FAIL: "+desc)
func _initialize():call_deferred("run")
func run():
	root.size=Vector2i(1360,820)
	var g=load("res://scenes/archive_lab.tscn").instantiate();root.add_child(g);await process_frame
	g.reset_progress()
	var a=g.analyzer
	check(a.interval(0)=="未检出" and a.interval(1)=="少量 (1–9 U)" and a.interval(77)=="70–79 U","coarse ranges, not exact recipes")
	check(a.sanitize({"recipe":true,"fake":true,"flavor":false})=={"recipe":true},"filter corrupt evidence")
	check(not g.analyze_remaining(),"first archive can't skip tutorial")
	for archive in g.research.archives:
		var records=a.composition(archive,g.chemistry.profiles,g.data.items)
		var candidate=a.candidates(archive,g.chemistry.profiles,g.data.items,g.bonds)
		check(records.size()>=archive.roles.size(),"source for each role "+archive.id)
		check(candidate.has(a.focus(archive)),"focus supported by candidate evidence "+archive.id)
		for id in candidate:check(id=="salt" or g.bonds.catalog.has(id),"candidate exists in existing material model")
		if archive.id=="fish_chips":
			check(records[0].id=="whitefish" and records[1].id=="potato","processed references trace to base inputs")
		if archive.id=="icecream_cup":
			check(records.size()==3 and records[0].id=="b09_mea" and records[1].id=="cream","composite source traces both milk and cream")
	check(g.run_analysis("molecules") and g.target()=="water" and g.stage()=="analysis","molecular analysis reveals focus but not production authorization")
	check(not g.engineering_ready() and not g.can_print(),"partial scan cannot authorize printing")
	# Verify every tab and first archival UI action.
	g.analysis_buttons["structure"].pressed.emit()
	check(g.analysis_tab=="structure" and not g.analyzed("structure"),"tab selection does not grant evidence")
	check(g.run_analysis("structure"),"record parsed on action")
	check(g.analyzed("structure"),"scan results recorded")
	print("ARCHIVE EVIDENCE TESTS: ",failures," failures");quit(failures)
