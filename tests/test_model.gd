extends SceneTree
const Model = preload("res://scripts/kitchen_model.gd")
const Food = preload("res://scripts/food_data.gd")
var failures := 0
var checks := 0

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + message)

func food(g: RefCounted,key: String) -> int:
	for item in g.pantry:
		if item.key == key: return item.uid
	return -1

func _initialize() -> void:
	var g = Model.new(25)
	check(g.phase == "supply", "initial state")
	for column in g.reels:
		check(column.size() == 4, "four supplies per reel")
	var before: Array = g.reels[0].duplicate()
	g.lock_reel(0)
	check(g.reroll(), "reroll succeeds")
	check(g.reels[0] == before and g.rerolls == 1, "lock and budget")
	g.lock_reel(1); g.lock_reel(2)
	check(not g.reroll() and g.rerolls == 1, "locked reels do not consume roll")
	# Deterministic recipe fixtures, not required for the normal randomized game.
	g.reels = [["tofu","beef","egg","chicken"],["mushroom","tomato","onion","potato"],["beanpaste","chili","salt","stock"]]
	g.start_service()
	check(g.pantry.size()==12, "confirmed supply")
	var tofu := food(g,"tofu")
	check(not g.place(tofu,1), "raw tofu blocked from cooking")
	check(g.find_item(tofu).uid == tofu,"invalid drop does not consume card")
	check(g.place(tofu,0), "load raw tofu")
	check(g.stations[0].state=="loading","loading does not start automatically")
	check(not g.start_station(0),"must select shape")
	check(not g.select_cut(0,"strip"),"unsupported tofu shape rejected")
	check(g.select_cut(0,"slice"),"select tofu slices")
	check(g.stations[0].duration>g.stations[0].base_duration,"slice choice changes preview")
	check(g.select_cut(0,"block"),"change cut selection before starting")
	check(g.start_station(0),"explicit start cutting")
	check(not g.select_cut(0,"slice"),"cannot change shape while cutting")
	var salt := food(g,"salt")
	check(g.place(salt,2), "seasoning can enter pot")
	check(not g.start_station(2), "only spice cannot be cooked")
	g.unload(2)
	check(not g.find_item(salt).is_empty(), "unload returns original card")
	g.toggle_pause()
	g.tick(10.0)
	check(g.stations[0].state == "working" and g.elapsed == 0.0,"pause freezes timers")
	g.toggle_pause()
	g.tick(3.0)
	check(g.stations[0].state == "ready" and g.stations[0].output.state == "cut", "cut produces new item")
	check(g.stations[0].output.shape=="block" and g.stations[0].output.name=="豆腐块","selected form persists")
	check(not Food.can_cut(g.stations[0].output),"cut item cannot be cut repeatedly")
	var cut_tofu: int = g.stations[0].output.uid
	check(g.place(cut_tofu,1),"output moves directly to another station")
	check(g.stations[0].state == "empty" and g.find_item(cut_tofu).is_empty(),"transfer consumes once")
	check(g.place(food(g,"beanpaste"),1),"add seasoning")
	check(g.start_station(1),"start wok")
	check(g.place(food(g,"mushroom"),0),"parallel chopping")
	check(g.select_cut(0,"slice") and g.start_station(0),"mushroom sliced")
	g.tick(3.0)
	check(g.stations[0].state == "ready" and g.stations[1].state == "working", "stations tick independently")
	var cut_mushroom: int = g.stations[0].output.uid
	check(g.place(cut_mushroom,2), "mushroom into pot")
	check(g.place(food(g,"stock"),2),"stock into pot")
	check(g.stations[2].duration<g.stations[2].base_duration,"sliced food cooks faster")
	check(g.start_station(2),"start pot")
	g.tick(3.0)
	check(g.stations[1].output.name == "麻婆豆腐", "Mapo Tofu recipe detected")
	var dish: Dictionary = g.stations[1].output
	check(dish.ingredient_details[0].shape=="block" and dish.ingredient_details[0].name=="豆腐块","dish records cut form")
	check(dish.tags.has("麻辣") and not dish.tags.has("清淡"),"spicy dish is not mild")
	check(Food.score(dish,g.guests[0]) >= 70,"guest preferences score")
	check(g.serve(dish.uid,0),"serve from station output")
	check(g.total_happy == 1 and g.coins > 0 and g.stations[1].state=="empty" and g.day_points>0 and g.total_points==g.day_points, "service rewards and points once")
	check(not g.serve(dish.uid,0),"cannot serve same dish twice")
	g.tick(6.0)
	check(g.stations[2].state=="ready", "soup finished")
	check(g.guests[2].status == "waiting", "third guest arrives")
	var soup: Dictionary = g.stations[2].output
	check(soup.name.contains("蘑菇") and soup.name.contains("高汤") and soup.tags.has("热汤") and not soup.recognized, "creative recipe name follows ingredients")
	check(g.serve(soup.uid,2),"serve generic soup")
	check(g.total_happy == 2,"second customer satisfied")
	g.finish_early()
	check(g.phase=="results" and g.reputation==3 and g.day_missed==1,"early close penalizes pending customers")
	check(g.buy_upgrade("wok"), "buy equipment")
	g.next_day()
	check(g.day==2 and g.phase=="supply" and g.stations[1].duration < 5.0, "upgrade survives next day")
	check(g.pantry.is_empty(), "per-day supplies reset")
	var forms = Model.new(123)
	forms.reels = [["pork","beef","tofu","egg"],["potato","onion","tomato","mushroom"],["beanpaste","chili","salt","stock"]]
	forms.start_service()
	var beef := food(forms,"beef")
	check(Food.cut_options(forms.find_item(beef)).size()==4,"beef supports four cutting forms")
	check(forms.place(beef,0) and forms.select_cut(0,"strip"),"choose beef strips")
	var strip_time: float = forms.stations[0].duration
	forms.unload(0)
	check(forms.stations[0].cut_shape=="" and forms.stations[0].duration==forms.stations[0].base_duration,"cancel resets board")
	check(forms.find_item(beef).uid==beef,"cancel returns same raw card")
	check(forms.place(beef,0) and forms.select_cut(0,"mince"),"choose minced beef")
	check(forms.stations[0].duration > strip_time,"mince needs more prep")
	forms.start_station(0)
	forms.tick(4.0)
	var minced: Dictionary = forms.stations[0].output
	check(minced.shape=="mince" and minced.name=="牛肉末","mince output correctly named")
	check(forms.place(minced.uid,1) and forms.stations[1].duration<forms.stations[1].base_duration,"mince speeds up stir frying")
	check(forms.stations[0].cut_shape=="" and forms.stations[0].state=="empty","board resets after transfer")
	check(not Food.can_cut(forms.find_item(food(forms,"egg"))),"egg bypasses chopping")
	var expired = Model.new(9)
	expired.start_service()
	expired.tick(120.0)
	check(expired.phase=="results" and expired.day_missed==3 and expired.reputation==1,"timeouts resolve all guests")
	# All phases can be completed over multiple days using valid dish cards.
	var run = Model.new(99)
	for d in range(1,4):
		run.start_service()
		run.tick(15.0)
		for i in range(3):
			var guest: Dictionary = run.guests[i]
			var id: int = run.uid()
			var matching := {"uid":id,"key":"dish","name":"测试料理","kind":"dish","state":"dish","tags":guest.needs.duplicate(),"quality":4,"color":"e0b776"}
			run.pantry.append(matching)
			check(run.serve(id,i),"serve fixture dish on day %d" % d)
		if d<3:
			check(run.phase=="results", "intermediate day results")
			run.next_day()
	check(run.phase=="won" and run.total_happy==9, "three-day victory")
	print("Model checks: %d passed, %d failed" % [checks-failures,failures])
	quit(1 if failures else 0)
