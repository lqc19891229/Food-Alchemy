extends SceneTree

var failures:int=0
func check(ok:bool,message:String):
	if not ok:
		failures+=1
		push_error(message)

func _initialize():
	call_deferred("run")

func run():
	var ui=load("res://tests/fixtures/navigation_workshop.tscn").instantiate()
	root.add_child(ui)
	await process_frame
	await process_frame
	check(ui.root.name=="WorkshopHome","home view")
	var nav=ui.root.find_child("WorkshopNavigation",true,false)
	check(nav!=null and ui.scroll_views.size()==2,"only nav and scene columns")
	for name in ["NavResearch","NavPrinter","NavPrep","NavCook","NavCommissions"]:
		check(nav.find_child(name,true,false)!=null,"nav "+name)
	check(ui.commission_window==null and not ui.commission_open,"no popup at startup")
	if ui.get_viewport_rect().size==Vector2(1360,820):
		check(ui.scroll_views[1].get_child(0).size.y<=ui.scroll_views[1].size.y,"home art and supply fit reference viewport")
	nav.find_child("NavCommissions",true,false).pressed.emit()
	await process_frame
	await process_frame
	check(is_instance_valid(ui.commission_window) and ui.commission_window.visible,"commission opens")
	check(ui.commission_window.exclusive and ui.order_buttons.size()==10,"modal includes all orders")
	check(ui.commission_window.size.x>600 and ui.commission_window.size.y>500,"modal sized for readable columns")
	var order:String=ui.inspected
	var second:String=ui.Missions.ORDERS[1].id
	ui.order_buttons[second].pressed.emit()
	await process_frame
	check(ui.inspected==second and ui.commission_window.visible,"select order in place")
	ui.order_buttons[order].pressed.emit()
	var notebook=ui.commission_detail.find_child("CommissionNotebook",true,false)
	check(notebook!=null,"notebook accessible")
	notebook.pressed.emit()
	await process_frame
	check(ui.notebook_id==order and ui.commission_window==null,"notebook opens from popup")
	ui.close_notebook()
	await process_frame
	check(ui.commission_open and is_instance_valid(ui.commission_window),"notebook returns to commission")
	var esc=InputEventAction.new()
	esc.action="ui_cancel"
	esc.pressed=true
	ui.commission_window.window_input.emit(esc)
	check(ui.commission_window==null and not ui.commission_open and ui.root.name=="WorkshopHome","close returns home")
	ui.root.find_child("NavResearch",true,false).pressed.emit()
	await process_frame
	check(ui.research_open,"research nav works outside order")
	ui.close_lab()
	await process_frame
	check(ui.root.name=="WorkshopHome","research returns home")
	ui.root.find_child("NavPrinter",true,false).pressed.emit()
	await process_frame
	check(ui.commission_open and is_instance_valid(ui.commission_window),"printer directs to orders if none")
	ui.inspect_order(order)
	var accept=ui.commission_detail.find_child("AcceptCommission",true,false)
	check(accept!=null and not accept.disabled,"accept button available")
	accept.pressed.emit()
	await process_frame
	check(ui.model.active_order==order and not ui.in_workshop and ui.device==ui.Workflow.PRINTER and ui.commission_window==null,"accept enters printer")
	ui.commit_print(["rice"])
	await process_frame
	var feedstock:int=ui.model.feedstock
	var groups:Array=ui.model.groups.duplicate(true)
	ui.open_workshop()
	await process_frame
	ui.root.find_child("NavPrep",true,false).pressed.emit()
	await process_frame
	check(ui.device==ui.Workflow.PREP and ui.model.groups==groups,"prep inherits inventory")
	ui.open_workshop()
	await process_frame
	ui.root.find_child("NavCook",true,false).pressed.emit()
	await process_frame
	check(ui.device==ui.Workflow.COOK and ui.model.feedstock==feedstock,"cook continues with same resources")
	ui.open_workshop()
	await process_frame
	ui.open_commissions()
	ui.inspect_order(second)
	await process_frame
	var blocked=ui.commission_detail.find_child("AcceptCommission",true,false)
	if blocked!=null:check(blocked.disabled,"second commission disabled during active commission")
	ui.inspect_order(order)
	await process_frame
	check(ui.commission_detail.find_child("ContinueCommission",true,false)!=null,"active commission continue")
	check(ui.commission_detail.find_child("AbandonCommission",true,false)!=null,"active commission abandon")
	ui.commission_detail.find_child("AbandonCommission",true,false).pressed.emit()
	await process_frame
	var confirmation:ConfirmationDialog
	for child in ui.commission_window.get_children():
		if child is ConfirmationDialog:confirmation=child
	check(is_instance_valid(confirmation) and confirmation.visible,"abandon confirmation opens over modal")
	if is_instance_valid(confirmation):confirmation.canceled.emit()
	await process_frame
	check(ui.model.active_order==order and ui.commission_window.visible,"cancel abandon preserves order")
	ui.close_commissions()
	ui.show_atlas()
	await process_frame
	ui.choose_archive(0)
	await process_frame
	check(ui.commission_open and not ui.viewing_atlas,"atlas related commission opens window")
	ui.close_commissions()
	check(ui.workshop_save_version()==25 and ui.workshop_save_path()==ui.SAVE_V25,"existing save retained")
	var restored=load("res://tests/fixtures/navigation_workshop.tscn").instantiate()
	root.add_child(restored)
	await process_frame
	check(restored.model.active_order==order and restored.model.feedstock==feedstock and restored.model.groups==groups,"V25 save survives UI update and reload")
	restored.queue_free()
	print("V0.26 UI navigation checks: ", "PASS" if failures==0 else str(failures)+" failures")
	ui.queue_free()
	await process_frame
	quit(0 if failures==0 else 1)
