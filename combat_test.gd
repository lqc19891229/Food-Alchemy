extends SceneTree
const G=preload("res://train.gd")
func guest(need,bite,boss=false):
	return {"name":"旅人","need":need,"bite":bite,"hot":0,"boss":boss}
func _initialize():
	var g=G.new()
	g.init([1,3])
	g.board[0]=[g.unit("黄瓜")]
	g.guests[0]=[guest(3,7)]
	var p=g.clash(0)
	assert(not p.row and p.line[0].need==3)
	assert(g.board[0][0].qty==7)
	g.board[0][0].quick=true
	p=g.clash(0)
	assert(p.row[0].qty==7 and not p.line)
	g.board[0][0].repeat=1
	g.guests[0].append(guest(3,99))
	assert(not g.clash(0).line)
	g.board[0]=[g.unit("黄瓜"),g.unit("番茄")]
	g.guests[0]=[guest(11,7),guest(9,1)]
	p=g.clash(0)
	assert(p.row.size()==1 and p.row[0].qty==5 and p.line[0].need==7)
	g.board[0]=[g.unit("黄瓜")]
	g.guests[0]=[guest(9,2,true)]
	p=g.clash(0)
	assert(not p.line and p.rounds==3 and p.row[0].qty==1)
	g.guests[2]=[guest(51,5)]
	assert(g.clash(2).loss==15)
	g.advance()
	assert(g.hp==35 and not g.guests[1] and not g.guests[2])
	print("COMBAT PASS")
	quit()
