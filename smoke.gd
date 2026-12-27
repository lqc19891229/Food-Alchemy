extends SceneTree
var ui
func _initialize():call_deferred("run")
func click(t):
	for b in ui.get_children():
		if b is Button and b.text.contains(t) and not b.disabled:
			b.pressed.emit()
			return
	assert(false,"missing "+t)
func run():
	ui=load("res://Table.tscn").instantiate()
	ui.run.save_path="user://test-route.cfg"
	root.add_child(ui)
	ui.can_resume=false
	click("选入")
	click("选入")
	click("发车")
	for stage in 3:
		click("选定 提味")
		click("河岸稳线" if stage!=1 else "山道险线")
		var h=ui.game.hand.duplicate()
		click("回主菜单")
		click("继续旅程")
		assert(ui.game.hand==h)
		click("石磨豆腐")
		click("＋")
		assert(ui.game.board[0][0].atk==6+(stage+1)*5+3*int("菜刀" in ui.game.relics)+5*int("玉碟" in ui.game.relics))
		ui.apply_drop(Vector2.ZERO,["spice",0],0,0)
		assert(ui.game.spent.size()==1)
		ui.apply_drop(Vector2.ZERO,["food",0],2,0)
		assert(ui.game.board[2].size()==1)
		click("规则与牌堆")
		click("继续备餐")
		click("结束回合")
		assert(ui.viewing)
		click("跳过演示")
		assert(ui.game.turn==2 and not ui.viewing)
		for phase in 2:
			var g=ui.game
			while not g.result:
				for k in 3:
					for guest in g.guests[k]:guest.need=1
					g.board[k]=[g.unit("石磨豆腐")]
					g.board[k][0].quick=true
					g.board[k][0].repeat=2
					g.board[k][0].atk=30
				g.advance()
			assert(g.result=="胜")
			ui.render()
			await process_frame
			if phase==0:
				click("选定")
				if stage==0:
					click("技法升级")
					click("清炒")
					click("精简牌组")
					click("收汁")
				else:click("买入")
				click("挑战首领")
				assert("清炒" in ui.game.trained)
			elif stage<2:click("选定")
	assert(ui.page=="end")
	click("再开一趟")
	assert(not ui.can_resume)
	print("UI PASS")
	quit()
