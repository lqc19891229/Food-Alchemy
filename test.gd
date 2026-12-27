extends SceneTree
const G=preload("res://train.gd")
func _initialize():
	seed(426)
	var g=G.new()
	g.init([0,2])
	g.board[0]=[g.unit("牛肉"),g.unit("黄瓜"),g.unit("番茄")]
	var h=g.guests[0][0]
	h.need=100
	h.bite=9
	assert(g.clash(0).line[0].need==95)
	g.advance()
	assert(g.guests[1][0].need==95 and not g.guests[2])
	assert(g.board[0].size()==2 and g.spent==["黄瓜"])
	g.board[2]=[g.unit("牛肉"),g.unit("土豆")]
	g.hand=["拼盘"]
	assert(g.play(0,2,0)=="")
	assert(g.board[2][0].name=="土豆牛肉")
	for n in G.SPICES:
		g.spices=[n]
		g.season(0,g.board[2][0])
	for n in G.COOK.keys()+G.OPS.keys():
		g.hand=[n]
		g.energy=3
		g.board[0]=[g.unit("黄瓜"),g.unit("番茄")]
		g.play(0,0,0)
	for a in 4:
		for b in 4:
			if a==b:continue
			var wins=0
			for run in 40:
				var journey=preload("res://journey.gd").new()
				journey.save_path=""
				journey.begin([a,b])
				for stage in 3:
					journey.evolve(run%3)
					journey.choose_route(run%2==1)
					for leg in 2:
						g=journey.battle()
						while not g.result:
							auto(g)
							g.advance()
							assert(g.turn<=g.waves+2)
						journey.settle(g)
						if journey.phase=="end":break
						if leg==0:
							journey.draft(run%3)
							if journey.hp<35:journey.heal()
							if journey.gold>=65:journey.buy(0)
							journey.depart()
						else:journey.relic(run%3)
					if journey.phase=="end":break
				if journey.hp>0:wins+=1
			print(a,b," wins ",wins)
	print("RULES PASS")
	quit()
func auto(g):
	for j in 3:
		var k=(g.turn-1+j)%3
		if g.stock.is_empty() or g.board[k].size()==5:continue
		if g.deploy(0,k)!="":continue
		var ix=g.board[k].size()-1
		var u=g.board[k][ix]
		if g.spices.size():g.season(0,u)
		for n in ["焯水","爆炒","清炒","水煮","白灼","红油","焖烧","吊汤","清蒸","炖煮"]:
			if not u.ready and g.hand.has(n) and g.play(g.hand.find(n),k,ix)=="":break
		if not u.ready and not u.wait:g.play(-1,k,ix)
	for k in 3:
		for j in g.board[k].size():
			var u=g.board[k][j]
			if not u.ready and not u.wait:g.play(-1,k,j)
