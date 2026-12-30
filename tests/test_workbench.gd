extends SceneTree
var failures=0
func check(ok:bool,desc:String):
	if not ok:failures+=1;printerr("FAIL: "+desc)
func _initialize():call_deferred("run")
func settle():
	for i in range(5):await process_frame
func fits(control:Control,bounds:Vector2,desc:String):
	var m=control.get_combined_minimum_size()
	print(desc," min=",m," available=",bounds," actual=",control.size)
	check(m.x<=bounds.x+1 and m.y<=bounds.y+1,desc+" fits")
func screenshot(name:String):
	if DisplayServer.get_name()=="headless":return
	await RenderingServer.frame_post_draw
	var viewport=root
	if name!="main" and name!="reaction" and name!="assembly":
		var game=root.get_child(0)
		if is_instance_valid(game.popup):viewport=game.popup
	viewport.get_texture().get_image().save_png("/tmp/fa-ui-"+name+".png")
func run():
	root.size=Vector2i(1360,820)
	var game=load("res://scenes/workbench.tscn").instantiate()
	root.add_child(game);await settle()
	game.reset_progress();await settle()
	fits(game.view,Vector2(1360,820),"print view")
	await screenshot("main")
	# Numeric and slider editing use the same underlying draft and do not change gameplay.
	game.mix_inputs[0].value=55
	check(game.mixture[0]==55,"numeric composition edit")
	game.load_profile("b09_mea");await settle()
	check(game.can_print() or game.build_missing(),"archive quick assembly")
	check(game.execute_print(),"print from redesigned UI")
	game.select_mode("reaction");await settle();fits(game.view,Vector2(1360,820),"reaction view")
	game.stock_query="b09";game.render();await settle()
	check(is_instance_valid(game.stock_grid) and game.stock_grid.get_child_count()>0,"inventory search")
	await screenshot("reaction")
	game.select_mode("assembly");await settle();fits(game.view,Vector2(1360,820),"assembly view")
	await screenshot("assembly")
	game.navigate("season");await settle();fits(game.view,Vector2(1360,820),"seasoning view")
	game.navigate("print");await settle()
	game.open_machine();await settle()
	var sc=game.popup.get_child(0);var editor=sc.get_child(0)
	print("factory popup ",game.popup.size," min ",game.popup.min_size," pos ",game.popup.position," sc ",sc.size)
	check(game.popup.size.x<=1360 and game.popup.size.y<=820,"factory popup inside viewport")
	fits(editor,sc.size,"factory workbench")
	check(editor.board.size.x>=440 and editor.board.size.y>=440,"factory large canvas")
	editor.load_lesson("recovery");editor.buttons.example.pressed.emit();await settle()
	check(editor.layout.has("3,4"),"example loaded")
	editor.select_tool("gate");editor.on_cell(Vector2i(9,9),false);await settle()
	check(editor.layout.has("9,9") and editor.side_tabs.current_tab==0,"placement and inspector")
	fits(editor,sc.size,"factory gate inspector")
	await screenshot("factory")
	editor.undo_layout();check(not editor.layout.has("9,9"),"layout undo")
	editor.redo_layout();check(editor.layout.has("9,9"),"layout redo")
	editor.undo_layout()
	for t in editor.model.device_names():
		editor.select_tool(t);editor.on_cell(Vector2i(9,9),false);await settle()
		var inspector_sc=editor.inspector.get_parent()
		check(editor.inspector.get_combined_minimum_size().x<=inspector_sc.size.x+1,"inspector width "+t)
		check(editor.board.size.y>=400,"canvas remains visible "+t)
		editor.undo_layout()
	editor.buttons.fast.pressed.emit();await settle()
	check(editor.runtime.success and editor.side_tabs.current_tab==1,"simulation and run tab")
	fits(editor,sc.size,"factory simulation")
	await screenshot("factory-run")
	game.open_bond_editor();await settle()
	sc=game.popup.get_child(0);var mol=sc.get_child(0)
	print("molecule popup ",game.popup.size," min ",game.popup.min_size," pos ",game.popup.position," sc ",sc.size)
	check(game.popup.size.x<=1360 and game.popup.size.y<=820,"molecule popup inside viewport")
	fits(mol,sc.size,"molecule workbench")
	print("molecule canvas ",mol.canvas.size);
	check(mol.canvas.size.x>=480 and mol.canvas.size.y>=400,"molecule large canvas")
	mol.canvas.set_atom("O")
	var ev=InputEventMouseButton.new();ev.button_index=MOUSE_BUTTON_LEFT;ev.pressed=true;ev.position=Vector2(220,140);mol.canvas._gui_input(ev)
	check(mol.canvas.operations.size()==1 and not mol.blueprint_button.disabled,"molecule program recorded")
	await settle();await screenshot("molecule")
	mol.side_tabs.current_tab=1
	var reference_panel=mol.side_tabs.get_child(1).get_child(0)
	var refs=reference_panel.get_child(0)
	refs.select(mol.lab.bonds.catalog.keys().find("oleic")+1);refs.item_selected.emit(refs.selected);await settle()
	check(reference_panel.get_child(1).molecule.atoms.size()>10,"read-only reference visible")
	check(mol.canvas.operations.size()==1,"reference does not alter draft")
	fits(mol,sc.size,"long molecular reference")
	game.popup.hide();game.open_bond_editor();await settle()
	mol=game.popup.get_child(0).get_child(0)
	check(mol.canvas.operations.size()==1 and not mol.blueprint_button.disabled,"draft survives leaving workbench")
	mol.canvas.undo();check(mol.canvas.operations.is_empty(),"draft undo after reopen")
	mol.canvas.redo();check(mol.canvas.operations.size()==1,"draft redo after reopen")
	print("WORKBENCH TESTS: ",failures," failures")
	quit(failures)
