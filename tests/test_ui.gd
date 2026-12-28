extends SceneTree
const Main = preload("res://scenes/main.tscn")
var fails := 0
func check(ok: bool, detail: String) -> void:
	if not ok:
		fails += 1
		printerr("FAIL: " + detail)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var scene = Main.instantiate()
	root.add_child(scene)
	await process_frame
	await process_frame
	check(is_instance_valid(scene.root_ui),"UI built")
	check(scene.slot_previews.size()==12,"12 reel tiles")
	scene.spin_left = 0.0
	scene.game.reels = [["tofu","beef","egg","chicken"],["mushroom","tomato","onion","potato"],["beanpaste","chili","salt","stock"]]
	scene.game.start_service()
	await process_frame
	await process_frame
	check(scene.station_bars.size()==3,"three station controls")
	var tofu: int = scene.game.pantry[0].uid
	scene.select_item(tofu)
	scene.selected_to_station(0)
	check(scene.game.stations[0].state=="loading","click-select fallback")
	scene.game.select_cut(0,"block")
	scene.game.start_station(0)
	check(scene.game.stations[0].state=="working","start after cut selection")
	scene.game.tick(3.0)
	await process_frame
	await process_frame
	check(scene.game.stations[0].output.state=="cut","station output displayed")
	var cut: int = scene.game.stations[0].output.uid
	check(scene.station_accept(cut,1),"drop validation")
	scene.drop_station(cut,1)
	var spice := -1
	for item in scene.game.pantry:
		if item.key=="beanpaste": spice=item.uid
	scene.drop_station(spice,1)
	await process_frame
	await process_frame
	check(not scene.station_previews[1].is_empty() and scene.station_previews[1].name=="麻婆豆腐","recipe preview before cooking")
	check(scene.station_times[1].text.contains("分"),"preview shows recipe points")
	scene.game.start_station(1)
	scene.game.tick(6.0)
	await process_frame
	await process_frame
	check(scene.game.stations[1].output.name=="麻婆豆腐","wok output displayed")
	var dish:int = scene.game.stations[1].output.uid
	check(scene.guest_accept(dish,0),"guest drop accepts dish")
	scene.drop_guest(dish,0)
	check(scene.game.guests[0].status=="served","serve via UI callback")
	scene.show_guide()
	await process_frame
	await process_frame
	check(scene.guide_open,"guide overlay")
	scene.change_guide_page(1)
	await process_frame
	await process_frame
	check(scene.guide_page==1,"recipe guide pagination")
	scene.show_guide()
	scene.game.finish_early()
	await process_frame
	await process_frame
	check(scene.game.phase=="results","results overlay")
	# Rebuilding while changing phases must not strand old controls.
	scene.game.next_day()
	await process_frame
	await process_frame
	check(scene.game.day==2 and scene.slot_previews.size()==12,"next day scene ready")
	print("UI smoke test: %d failures" % fails)
	quit(1 if fails else 0)
