extends SceneTree
const Main = preload("res://scenes/main.tscn")
var fails := 0
func check(ok: bool, detail: String) -> void:
	if not ok:
		fails += 1
		printerr("FAIL: " + detail)
func contains_label(node: Node, value: String) -> bool:
	if node is Label and node.text.contains(value): return true
	for child in node.get_children():
		if contains_label(child,value): return true
	return false
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var scene = Main.instantiate()
	scene.journal_path = ""
	root.add_child(scene)
	await process_frame
	await process_frame
	check(scene.game==null and scene.find_child("ChooseCuisine_sichuan",true,false)!=null and scene.find_child("ChooseCuisine_cantonese",true,false)!=null and scene.find_child("ChooseCuisine_shandong",true,false)!=null,"three cuisine choices before supply")
	# Validate actual container geometry after deferred minimum-size/layout passes.
	for frame in range(4): await process_frame
	var previous_card := Rect2()
	for id in ["sichuan","cantonese","shandong"]:
		var card: Control = scene.find_child("CuisineCard_"+id,true,false)
		var rect := card.get_global_rect()
		check(rect.size.x>=412 and rect.size.y<=500,"cuisine card fits visible region "+id+" "+str(rect))
		check(not previous_card.intersects(rect),"cuisine cards do not overlap "+id)
		previous_card = rect
		var last_bottom := rect.position.y
		for prefix in ["CuisineDescription_","CuisineSpices_","CuisineFood_","CuisineCount_","ChooseCuisine_"]:
			var control: Control = scene.find_child(prefix+id,true,false)
			var area := control.get_global_rect()
			check(rect.encloses(area),"cuisine field contained: "+prefix+id+" "+str(area))
			check(area.position.y>=last_bottom,"cuisine field does not overlap: "+prefix+id)
			last_bottom = area.end.y
	scene.choose_cuisine("sichuan")
	await process_frame
	await process_frame
	check(is_instance_valid(scene.root_ui),"UI built")
	check(scene.slot_previews.size()==12,"12 reel tiles")
	scene.spin_left = 0.0
	scene.game.reels = [["tofu","beef","egg","chicken"],["mushroom","tomato","onion","potato"],["beanpaste","chili","salt","stock"]]
	scene.open_guide("available")
	await process_frame
	await process_frame
	check(scene.guide_open and scene.guide_mode=="available" and scene.plan_count()>0,"supply recommendation tab")
	check(scene.guide_entries.size()==scene.plan_count(),"available-only list")
	check(contains_label(scene.root_ui,"未知料理") and not contains_label(scene.root_ui,"麻婆豆腐"),"undiscovered title is masked in supply guide")
	scene.show_guide()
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
	check(scene.station_times[1].text.contains("未知经典料理") and not scene.profile.has_recipe("mapo"),"new dish preview masked and undiscovered")
	scene.game.start_station(1)
	scene.game.tick(6.0)
	await process_frame
	await process_frame
	check(scene.game.stations[1].output.name=="麻婆豆腐","wok output displayed")
	check(scene.profile.has_recipe("mapo") and scene.notice_name=="麻婆豆腐","first discovery and toast")
	var dish:int = scene.game.stations[1].output.uid
	check(scene.guest_accept(dish,0),"guest drop accepts dish")
	scene.drop_guest(dish,0)
	check(scene.game.guests[0].status=="served","serve via UI callback")
	scene.show_guide()
	await process_frame
	await process_frame
	check(scene.guide_open,"guide overlay")
	check(scene.guide_mode=="journal" and contains_label(scene.root_ui,"麻婆豆腐"),"discovered name visible in journal")
	check(scene.guide_entries.size()==25,"journal defaults to the current cuisine")
	scene.set_guide_cuisine("all")
	await process_frame
	await process_frame
	check(scene.guide_entries.size()==55,"journal allows all cuisines")
	scene.set_guide_cuisine("cantonese")
	await process_frame
	await process_frame
	check(scene.guide_entries.size()==15,"journal filters exclusive cuisine recipes")
	scene.set_guide_cuisine("current")
	await process_frame
	await process_frame
	var elapsed: float = scene.game.elapsed
	await process_frame
	await process_frame
	check(scene.game.elapsed==elapsed,"journal pauses service clock")
	scene.set_guide_mode("missing")
	await process_frame
	await process_frame
	check(scene.guide_mode=="missing","missing-ingredients tab")
	scene.set_guide_mode("journal")
	await process_frame
	await process_frame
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
	check(scene.profile.has_recipe("mapo"),"discovery persists across days")
	scene.reset_game()
	await process_frame
	await process_frame
	check(scene.profile.has_recipe("mapo") and scene.game==null,"discovery persists across reset and returns to selection")
	scene.choose_cuisine("cantonese")
	await process_frame
	await process_frame
	check(scene.game.cuisine_id=="cantonese" and scene.game.recipe_db.recipe_entries.size()==25 and scene.profile.has_recipe("mapo"),"new cuisine preserves journal")
	print("UI smoke test: %d failures" % fails)
	quit(1 if fails else 0)
