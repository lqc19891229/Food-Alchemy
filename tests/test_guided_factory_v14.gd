extends SceneTree
var failures=0
func check(ok:bool,desc:String):
	if not ok:failures+=1;printerr("FAIL: "+desc)
func _initialize():call_deferred("run")
func settle():
	for i in range(4):await process_frame
func check_toolbar(parent:Node):
	for child in parent.get_children():
		if child is Button and not child is OptionButton and child.visible:
			var w=child.get_theme_font("font").get_string_size(child.text,HORIZONTAL_ALIGNMENT_LEFT,-1,child.get_theme_font_size("font_size")).x
			check(child.size.x>=w,"button text visible: "+child.text)
		check_toolbar(child)
func run():
	root.size=Vector2i(1360,820)
	var game=load("res://scenes/culinary.tscn").instantiate();root.add_child(game);await settle()
	game.reset_progress()
	var key=game.save_spatial("water",[["feed","O",0,1],["slide",0,1,4,1],["seal"],["export"]])
	check(key!="","verified real program")
	game.open_machine();await settle()
	var editor=game.popup.get_child(0).get_child(0)
	check(editor.lesson_id=="factory" and "真实库存" in editor.mode_select.get_item_text(editor.mode_select.selected),"default mainline real mode")
	check(editor.default_setting("bond")==key,"default actual blueprint")
	check(not editor.palette_buttons["recycle"].visible and editor.palette_buttons["bond"].visible,"simplified equipment")
	editor.guide_devices.pressed.emit();check(editor.palette_buttons["recycle"].visible,"advanced equipment remains available")
	editor.guide_devices.pressed.emit()
	check(editor.get_combined_minimum_size().x<=1200 and editor.get_combined_minimum_size().y<=730,"factory fits")
	check_toolbar(editor.get_child(0))
	var original=game.machine_supply()
	editor.load_lesson("water");editor.buttons.example.pressed.emit();editor.buttons.fast.pressed.emit();await settle()
	check(editor.runtime.success and editor.runtime.output.get("m:water",0)==3,"reproduce screenshot tutorial output")
	check(editor.buttons.commit.disabled and game.stage()=="factory" and game.produced.get("water",0)==0,"practice output never credits mainline")
	check("练习通过" in editor.mode_banner.text and "不入库" in editor.info.text,"clear tutorial completion feedback")
	check(game.machine_supply()==original,"practice leaves stock intact")
	var tutorial=editor.layout.duplicate(true)
	# A previous real layout must be available via undo after explicit copy.
	game.machine_layouts.factory={"0,0":game.machine.device("output")}
	var previous=game.machine_layouts.factory.duplicate(true)
	editor.buttons.mainline.pressed.emit();await settle()
	check(editor.lesson_id=="factory" and editor.runtime.is_empty(),"handoff starts new real simulation")
	check(editor.layout["3,4"].setting==key,"rebound to researched spatial blueprint")
	check(game.machine_layouts.water==tutorial and game.machine_supply()==original,"only layout copied")
	editor.undo_layout();check(editor.layout==previous,"undo restores prior real layout")
	editor.redo_layout();check(editor.layout["3,4"].setting==key,"redo copy")
	editor.buttons.fast.pressed.emit();await settle()
	check(editor.runtime.output.get("m:water",0)>=3 and not editor.buttons.commit.disabled,"real simulation outputs at least quota")
	check(game.produced.get("water",0)==0 and "尚未入库" in editor.mode_banner.text,"simulation still pending")
	editor.buttons.commit.pressed.emit();await settle()
	check(game.produced.get("water",0)==3 and game.stage()=="print","mainline completed after actual commit")
	check("任务完成" in editor.status.text and "下一步" in editor.mode_banner.text,"completion feedback")
	check(game.machine_supply()!=original,"real stock actually changed")
	# A user who completed practice in the previous version can copy their
	# stored layout after reopening the default real factory, without replaying manually.
	game.reset_progress()
	key=game.save_spatial("water",[["feed","O",0,1],["slide",0,1,4,1],["seal"],["export"]])
	game.open_machine();await settle();editor=game.popup.get_child(0).get_child(0)
	editor.load_lesson("water");editor.buttons.example.pressed.emit();editor.buttons.fast.pressed.emit()
	game.popup.hide();game.save_state();root.remove_child(game);game.queue_free();await settle()
	game=load("res://scenes/culinary.tscn").instantiate();root.add_child(game);await settle()
	game.open_machine();await settle();editor=game.popup.get_child(0).get_child(0)
	check(editor.lesson_id=="factory" and not editor.buttons.mainline.disabled and editor.buttons.mainline.text=="复用水练习","saved tutorial reuse available")
	editor.buttons.mainline.pressed.emit()
	check(editor.layout["3,4"].setting==key and editor.runtime.is_empty(),"saved tutorial converted")
	print("V14 GUIDED FACTORY HANDOFF TESTS: ",failures," failures");quit(failures)
