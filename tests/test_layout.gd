extends SceneTree
func _initialize():
	call_deferred("run")
func verify(game:Control,desc:String)->bool:
	for i in range(5): await process_frame
	var min_size=game.view.get_combined_minimum_size()
	print(desc," viewport ",root.size," min ",min_size)
	return min_size.x<=1360 and min_size.y<=820
func run():
	root.size=Vector2i(1360,820)
	var game=load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	if not await verify(game,"Initial UI"): quit(1);return
	game.inv={"b03_veg":1,"guai":1,"yuxiang":1,"jiang":1}
	game.slots=["b03_veg","guai","yuxiang","jiang"]
	game.render()
	if not await verify(game,"Long output preview"): quit(1);return
	game.round_no=10
	game.start_round()
	game.render()
	if not await verify(game,"Final round"): quit(1);return
	print("LAYOUT minimum size PASS")
	quit()
