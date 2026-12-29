extends SceneTree
const Main = preload("res://scenes/main.tscn")
const ItemCard = preload("res://scripts/item_card.gd")
const Target = preload("res://scripts/drop_target.gd")
var failures := 0
func _initialize() -> void:
	call_deferred("run")
func find_card(node: Node, uid: int) -> Control:
	if node.get_script() == ItemCard and node.item.uid == uid: return node
	for c in node.get_children():
		var found := find_card(c,uid)
		if found != null: return found
	return null
func find_button(node: Node, prefix: String) -> Button:
	if node is Button and node.text.begins_with(prefix): return node
	for c in node.get_children():
		var found := find_button(c,prefix)
		if found != null: return found
	return null
func click_button(button: Button) -> void:
	if button == null or button.disabled:
		failures += 1
		printerr("Expected enabled cut button")
		return
	var pos := button.get_global_rect().get_center()
	motion(pos,pos,false)
	click_at(pos,true)
	click_at(pos,false)
	await process_frame
	await process_frame
func motion(pos: Vector2, last: Vector2, down: bool) -> void:
	var event := InputEventMouseMotion.new()
	event.position = pos
	event.global_position = pos
	event.relative = pos-last
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(event,true)
func click_at(pos: Vector2, down: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = pos
	event.global_position = pos
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	event.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	root.push_input(event,true)
func drag(from: Vector2,to: Vector2) -> void:
	motion(from,from,false)
	click_at(from,true)
	motion(from+Vector2(40,-20),from,true)
	await process_frame
	motion(to,from+Vector2(40,-20),true)
	await process_frame
	if not root.gui_is_dragging():
		failures += 1
		printerr("Native drag did not start")
	click_at(to,false)
	await process_frame
	await process_frame
func run() -> void:
	var scene = Main.instantiate()
	scene.journal_path = ""
	root.add_child(scene)
	await process_frame
	await process_frame
	await click_button(find_button(scene,"选择川菜"))
	await process_frame
	if scene.game==null:
		printerr("Native cuisine selection failed")
		quit(1)
		return
	scene.spin_left=0.0
	scene.game.reels = [["tofu","beef","egg","chicken"],["mushroom","tomato","onion","potato"],["beanpaste","chili","salt","stock"]]
	scene.mark_refresh()
	await process_frame
	await process_frame
	await click_button(find_button(scene,"可制作"))
	if not scene.guide_open or scene.guide_mode!="available":
		failures += 1
		printerr("Native supply recipe query did not open")
	else:
		await click_button(find_button(scene,"料理图鉴"))
		if scene.guide_mode!="journal":
			failures += 1
			printerr("Native journal tab did not open")
		var target := scene.find_child("RecipeEntry_mapo_sichuan",true,false) as Button
		await click_button(target)
		if scene.guide_selected_id!="mapo_sichuan":
			failures += 1
			printerr("Native recipe selection did not change detail")
		await click_button(find_button(scene,"关闭"))
		if scene.guide_open:
			failures += 1
			printerr("Native journal close did not return to supplies")
	scene.game.start_service()
	await process_frame
	await process_frame
	var uid: int = scene.game.pantry[0].uid
	var card := find_card(scene,uid)
	if card == null:
		printerr("No card to drag")
		quit(1)
		return
	await drag(card.get_global_rect().get_center(),Vector2(246,465))
	if scene.game.stations[0].state != "loading":
		failures += 1
		printerr("Drag did not place tofu on board")
	else:
		var start_button := find_button(scene,"开始切配")
		if start_button == null or not start_button.disabled:
			failures+=1
			printerr("Start should be disabled before selecting cut")
		await click_button(find_button(scene,"切块"))
		if scene.game.stations[0].cut_shape!="block":
			failures+=1
			printerr("Native cut option did not select block")
		await click_button(find_button(scene,"开始切配"))
		if scene.game.stations[0].state!="working":
			failures+=1
			printerr("Native start did not begin cutting")
			quit(1)
			return
		scene.game.tick(3.0)
		await process_frame
		await process_frame
		var cut: int = scene.game.stations[0].output.uid
		var output := find_card(scene,cut)
		if output == null:
			failures += 1
		else:
			await drag(output.get_global_rect().get_center(),Vector2(711,465))
			if scene.game.stations[1].state != "loading" or scene.game.stations[1].inputs.size()!=1:
				failures+=1
				printerr("Drag did not transfer output to wok")
			else:
				var spice := -1
				for item in scene.game.pantry:
					if item.key=="beanpaste": spice=item.uid
				var seasoning := find_card(scene,spice)
				await drag(seasoning.get_global_rect().get_center(),Vector2(711,465))
				scene.game.start_station(1)
				scene.game.tick(6.0)
				await process_frame
				await process_frame
				if scene.game.stations[1].state != "ready":
					failures+=1
					printerr("Cooking did not finish")
				else:
					var dish := find_card(scene,int(scene.game.stations[1].output.uid))
					await drag(dish.get_global_rect().get_center(),Vector2(1180,465))
					if scene.game.stations[2].state != "loading":
						failures+=1
						printerr("Native drag did not transfer completed dish to pot")
						quit(1)
						return
					var stock_uid := -1
					for item in scene.game.pantry:
						if item.key=="stock": stock_uid=item.uid
					var stock_card := find_card(scene,stock_uid)
					await drag(stock_card.get_global_rect().get_center(),Vector2(1180,465))
					if not scene.game.start_station(2):
						failures+=1
						printerr("Recook could not start")
						quit(1)
						return
					scene.game.tick(9.0)
					await process_frame
					await process_frame
					if scene.game.stations[2].state!="ready" or scene.game.stations[2].output.heat_steps!=2:
						failures+=1
						printerr("Second cooking stage did not finish")
						quit(1)
						return
					var final_card := find_card(scene,int(scene.game.stations[2].output.uid))
					await drag(final_card.get_global_rect().get_center(),Vector2(245,200))
					if scene.game.guests[0].status != "served":
						failures+=1
						printerr("Native drag did not serve guest")
	print("Native drag test: %d failures" % failures)
	quit(1 if failures else 0)
