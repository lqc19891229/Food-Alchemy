extends Control
const Game=preload("res://train.gd")
const INK="173934"
const PAPER="fff3da"
const GOLD="f5c677"
const JADE="9bdebd"
const MUTED="aac2b8"
var game=Game.new()

func _ready():
	var font=SystemFont.new()
	font.font_names=PackedStringArray(["Microsoft YaHei","PingFang SC","Noto Sans CJK SC","WenQuanYi Micro Hei"])
	theme=Theme.new()
	theme.default_font=font
	can_resume=run.restore()
	render()

func style(c):
	var s=StyleBoxFlat.new()
	s.bg_color=Color(c)
	s.set_corner_radius_all(10)
	return s

func box(x,y,w,h,c):
	var p=Panel.new()
	p.position=Vector2(x,y)
	p.size=Vector2(w,h)
	p.add_theme_stylebox_override("panel",style(c))
	add_child(p)

func label(x,y,t,sz=18,c=PAPER):
	var l=Label.new()
	l.position=Vector2(x,y)
	l.text=t
	l.add_theme_font_size_override("font_size",sz)
	l.add_theme_color_override("font_color",Color(c))
	add_child(l)

func button(x,y,w,h,t,c,action,off=false,sz=17):
	var b=Button.new()
	b.position=Vector2(x,y)
	b.size=Vector2(w,h)
	b.text=t
	b.disabled=off
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size",sz)
	for state in ["normal","hover","pressed","disabled"]:
		var s=style(c)
		if state=="hover":s.bg_color=s.bg_color.lightened(0.18)
		if state=="pressed":s.bg_color=s.bg_color.darkened(0.1)
		if state=="disabled":s.bg_color=Color("31514c")
		b.add_theme_stylebox_override(state,s)
		b.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",Color(MUTED if state=="disabled" else INK))
	b.pressed.connect(func():
		action.call()
		render())
	add_child(b)
	return b

const PEACH="ffac82"
const SKY="afd9ee"
const COLORS=[PEACH,SKY,JADE,GOLD]
const PASSIVE=["每道可供餐料理附加 1 辣","熟食每轮美味 +1","回 2 份，溢出加 1 味","每轮美味 +1，生料翻倍"]
const TRAIT=["调味翻倍，初始辣 2","额外结算一次美味","每轮额外恢复 5 份","每轮额外成长 5 味"]
const STOPS=["蜀道晨市","江南夜渡","京城御宴"]
var pair=[]
var page="home"
var selected=-1
var car=0
var pending=-1
var panel_open=false
var swap=false
var last_deal=-1
var last_game

func _draw():
	draw_rect(Rect2(0,0,1440,900),Color("102928"))
	if page!="battle" or game.result:
		draw_circle(Vector2(1210,191),96,Color("da7855"))
		for j in 3:
			var pts=PackedVector2Array([Vector2(0,900)])
			for i in 145:
				pts.append(Vector2(i*10,291+96*j+sin(i*.065+j)*65+sin(i*.2)*16))
			pts.append(Vector2(1440,900))
			draw_colored_polygon(pts,Color(["335754","25413d","132f30"][j]))
	else:
		for j in 4:
			draw_line(Vector2(25,105+j*119),Vector2(1414,105+j*119),Color("a88958"),2)

func choose(i):
	if i in pair:pair.erase(i)
	elif pair.size()<2:pair.append(i)

func home():
	page="home"
	confirm_new=false
	can_resume=run.restore()
	pair.clear()
	panel_open=false

func reset_target():
	pending_card=-1
	selected=-1
	pending=-1
	swap=false
	car=0

const Journey=preload("res://journey.gd")
var run=Journey.new()
var mode=""
var can_resume=false
var confirm_new=false

func start():
	if can_resume and not confirm_new:
		confirm_new=true
		return
	var dest=run.save_path
	run=Journey.new()
	run.save_path=dest
	run.begin(pair)
	confirm_new=false
	open_phase()

func resume():
	if run.restore():
		pair=run.pair.duplicate()
		confirm_new=false
		open_phase()

func open_phase():
	mode=""
	page=run.phase
	if page=="fight":
		game=run.battle()
		page="battle"
		reset_target()
		last_deal=-1
	elif page=="end":can_resume=false
	else:can_resume=true

func decide(fn):
	fn.call()
	open_phase()

func option(x,y,w,h,t,c,fn,off=false):
	button(x,y,w,h,t,c,decide.bind(fn),off,19)

func edit(value):
	mode=value

func heading(title,sub):
	var k=run.step>>1
	label(68,36,"食 神 号    /    "+STOPS[k]+"     ·     "+Game.CLANS[pair[0]]+"主   "+Game.CLANS[pair[1]]+"副",21,GOLD)
	label(635,36,"口碑 %d / 50       铜钱 %d       卡组 %d       满足 %d 人"%[run.hp,run.gold,run.cards.size(),run.total],19,JADE)
	button(1180,26,190,49,"返回主菜单",MUTED,home)
	label(66,110,title,42)
	label(69,186,sub,20,PAPER)
	if run.warning:label(69,856,run.warning,17,PEACH)

func line(x,y,x2,y2):
	var v=Vector2(x2-x,y2-y)
	var l=Line2D.new()
	l.points=PackedVector2Array([Vector2(x,y),Vector2(x,y)+v])
	l.width=5
	l.default_color=Color("c4a971")
	add_child(l)

func route_map():
	var s=run.step>>1
	heading("第 %d 段   ·   选一条线路"%(s+1),"先迎客，再选牌和整备。两条线路都通往本段首领，口碑和构筑延续至下一站。")
	for i in 3:
		box(69+i*441,260,419,75,"36665b" if i==s else "102929")
		label(91+i*441,281,"0%d    %s    ·    %s"%[i+1,STOPS[i],("已过 "+run.paths[i]+"线" if i<s else "本站" if i==s else "未抵达")],20,GOLD if i==s else MUTED)
	for y in [465,655]:
		line(236,560,363,y)
		line(774,y,942,560)
	line(942,560,1211,560)
	box(75,504,188,112,INK)
	label(98,526,"列车启程\n%d 波食客"%(4+s),22)
	option(335,397,480,134,"河岸稳线   ·   补 10 口碑\n胜利得 45 铜钱",JADE,run.choose_route.bind(false))
	option(335,589,480,134,"山道险线   ·   第二波固定精英\n全员食欲 +12，胜利得 80 铜钱",PEACH,run.choose_route.bind(true))
	box(879,505,186,112,INK)
	label(902,527,"站台茶铺\n选牌 · 改造",21)
	box(1120,485,249,150,INK)
	label(1144,503,"首领  "+Game.PEOPLE.keys()[12+s]+"\n%d 波 · 必须满足\n%s"%[6+2*s,Game.QUIRKS[Game.PEOPLE.keys()[12+s]]],20,GOLD)
	label(75,797,"镇店食材    "+Game.HERO[pair[0]]+"     /     护席 %d    提味 %d    留香 %d"%run.hero+"         神器    "+("、".join(run.stars) if run.stars else "暂无"),18,JADE)

func choices():
	var title=""
	var sub=""
	match page:
		"hero":
			title="镇店培养   ·   "+Game.HERO[pair[0]]
			sub=TRAIT[pair[0]]+"。选一项永久强化本次旅程中的镇店食材，可重复选择。"
		"draft":
			title="支线到站   ·   选一张手牌"
			sub="胜利奖励已到账。主副菜系各提供一张专属牌，也可以选通用牌或跳过。"
		"relic":
			title="首领满意离席   ·   挑选神器"
			sub="神器在本次旅程持续生效，下一段可以再次培养镇店食材。"
	heading(title,sub)
	for i in 3:
		var x=68+i*441
		var n=""
		var desc=""
		var tip=""
		var fn
		if page=="hero":
			n=Journey.PATHS[i]
			desc=Journey.EFFECTS[i]
			tip="等级 %d → %d"%[run.hero[i],run.hero[i]+1]
			fn=run.evolve.bind(i)
		elif page=="draft":
			n=run.choices[i]
			var data=Game.COOK.get(n,Game.OPS.get(n))
			desc=data[1]+(" · 味+5" if n in run.up else "")
			tip=(Game.CLANS[pair[i]]+"菜" if i<2 else "通用")+"   ·   %d 费"%data[0]
			fn=run.draft.bind(i)
		else:
			n=run.choices[i]
			desc=Game.RELICS[n]
			tip="传世厨具"
			fn=run.relic.bind(i)
		box(x,318,416,353,"102929")
		label(x+27,350,tip,18,JADE)
		label(x+27,406,n,35,GOLD)
		label(x+27,492,desc,19)
		option(x+26,571,363,65,"选定 "+n,JADE,fn)
	if page=="draft":option(69,741,300,55,"跳过   +15 铜钱",PAPER,run.draft.bind(-1))

func shop():
	heading("站台茶铺    /    "+STOPS[run.step>>1],"口碑和铜钱跨站保留。升级作用于本次旅程中所有同名烹饪技法，最多升一次。")
	if mode:
		label(68,248,mode+"   ·   点牌立即花费 30 铜钱，灰色不可操作",19,GOLD)
		for i in run.cards.size():
			var n=run.cards[i]
			var locked=(n not in Game.COOK or n in run.up) if mode=="升级" else run.cards.size()<=8
			var d=Game.COOK.get(n,Game.OPS.get(n))
			button(68+i%5*264,310+floori(i/5.0)*108,250,96,n+("＋" if n in run.up else "")+"  %d费\n"%d[0]+d[1],PAPER,decide.bind(run.service.bind(i,mode=="升级")),locked or run.gold<30,16)
		button(69,779,221,58,"返回茶铺",JADE,edit.bind(""))
		return
	for i in run.goods.size():
		var n=run.goods[i]
		option(68+i*435,297,412,132,"买入 "+n+"    65 钱\n"+Game.RELICS[n],GOLD,run.buy.bind(i),run.gold<65)
	option(938,297,414,132,"休整    20 钱\n恢复 12 口碑",JADE,run.heal,run.gold<20 or run.hp==50)
	button(68,465,412,101,"技法升级   ·   美味 +5    30 钱",PEACH,edit.bind("升级"))
	button(503,465,412,101,"精简牌组   ·   删一张    30 钱",SKY,edit.bind("删牌"))
	label(70,640,"随身神器    "+("、".join(run.stars) if run.stars else "暂无"),20)
	label(70,694,"已升级    "+("、".join(run.up) if run.up else "暂无"),18,JADE)
	option(934,704,418,84,"挑战首领   →   "+Game.PEOPLE.keys()[12+(run.step>>1)],GOLD,run.depart)

func finish():
	heading("满载美誉，顺利到京" if run.hp else "列车停驶，口碑耗尽","本次共满足 %d 位食客    ·    途经 %s    ·    完成 %d 场"%[run.total," / ".join(run.paths),run.step+int(run.hp>0)])
	label(72,355,"镇店食材    "+Game.HERO[pair[0]]+"     /     护席 %d    提味 %d    留香 %d"%run.hero,23)
	label(72,441,"神器    "+"、".join(run.stars),20,JADE)
	label(72,527,"末轮    "+"   ".join(game.report),18)
	button(72,680,307,80,"再开一趟",GOLD,home)
func intro():
	label(68,51,"食 神 号    /    美 食 专 列                               01    蜀道晨市      ─      02    江南夜渡      ─      03    京城御宴",19,GOLD)
	label(64,115,"选两门手艺，开一列餐车",48)
	label(69,201,"先选主菜系，获得每站必来的镇店食材。再选副菜系，两家的被动、补给与技法一起生效。",21,JADE)
	for i in 4:
		var x=66+331*i
		var c=COLORS[i]
		box(x,290,309,377,"28514b" if i in pair else "102a2c")
		label(x+24,310,Game.CLANS[i],61,c)
		label(x+115,347,["麻辣留香","清鲜回味","高汤滋补","文火入味"][i],22)
		label(x+23,424,PASSIVE[i],18,c)
		label(x+23,481,"镇店  ·  "+Game.HERO[i],20)
		label(x+23,522,TRAIT[i],17,MUTED)
		button(x+20,586,269,56,["主菜系  ·  取消","副菜系  ·  取消"][pair.find(i)] if i in pair else "选入",c,choose.bind(i),pair.size()==2 and i not in pair)
	label(68,731,"从底层迎客，顶层守住炉心。首领在同层连续交锋，直到满意或熟食售罄。",20)
	label(68,780,"初次推荐粤菜＋鲁菜。清煮东星斑，给它调味，再用高份量食材挡在前面。",17,MUTED)
	button(1060,714,307,86,"确认覆盖旧旅程" if confirm_new else "发车    %d / 2"%pair.size(),GOLD,start,pair.size()!=2,24)

	if can_resume:button(67,831,550,49,"继续旅程   ·   战斗中离开将从本场开头继续",JADE,resume)

func stock(i):
	pending_card=-1
	pending=i if pending!=i else -1
	swap=false
	game.note="点任意楼层的空格，追加到队尾。" if pending>=0 else "取消部署"

func target(k,j):
	var g=game
	if pending_card>=0:
		if j>=g.board[k].size():
			g.note="请点已有食材，再次点击手牌可取消。"
			return
		car=k
		selected=j
		var chosen=pending_card
		pending_card=-1
		cast(chosen)
		return
	if pending>=0:
		var why=g.deploy(pending,k)
		if why:
			g.note=why
			return
		pending=-1
		selected=g.board[k].size()-1
		car=k
		g.note="已选中 "+g.board[k][selected].name+"，点调料或技法强化。"
	elif j<g.board[k].size():
		if swap and selected>=0:
			var u=g.board[car][selected]
			g.board[car][selected]=g.board[k][j]
			g.board[k][j]=u
		car=k
		selected=j
		swap=false
	elif swap and selected>=0 and k!=car:
		g.board[k].append(g.board[car].pop_at(selected))
		car=k
		selected=g.board[k].size()-1
		swap=false
	else:g.note="请先选择下方食材。"

func moving():
	pending_card=-1
	pending=-1
	swap=not swap
	game.note="点另一道菜交换位置，或点其他层空格移到队尾。" if swap else "取消换位"

func front():
	var row=game.board[car]
	row.push_front(row.pop_at(selected))
	selected=0
	swap=false
	pending=-1

func season(i):
	pending_card=-1
	if selected<0:
		game.note="请先选中桌上的食材。"
		return
	var u=game.board[car][selected]
	game.note=u.name+"  +  "+game.spices[i]
	game.season(i,u)
	pending=-1

func cast(i):
	var g=game
	var title=g.hand[i] if i>=0 else "清煮"
	if i>=0 and title not in ["备料","寻味","快手","调和"] and selected<0:
		pending=-1
		pending_card=-1 if pending_card==i else i
		g.note="请点餐桌上的目标  ·  "+title if pending_card>=0 else "取消出牌"
		return
	pending_card=-1
	var why=g.play(i,car,selected)
	g.note=why if why else "已打出  ·  "+title
	pending=-1
	swap=false

func replace(i):
	pending_card=-1
	var g=game
	if not g.reroll:
		g.note="本轮已换过牌。"
		return
	var n=g.hand.pop_at(i)
	g.draw(1)
	g.discard.append(n)
	g.reroll=false
	g.note="换掉 "+n+"，抽到 "+g.hand.back()

var replay=[]
var timeline=0
var viewing=false
var delay=0.0
var rapid=false
var actual
var current_floor=-1
var effect=""
var pending_card=-1

func next():
	if viewing:return
	var snapshot=Game.new()
	for key in ["guests","board","stock","spices","deck","hand","spent","discard","pair","relics","report","trained"]:
		snapshot.set(key,game.get(key).duplicate(true))
	for key in ["stage","turn","waves","count","hp","local_service","energy"]:
		snapshot.set(key,game.get(key))
	game.recording=true
	game.advance()
	game.recording=false
	reset_target()
	pending_card=-1
	replay=game.history
	if replay:
		actual=game
		game=snapshot
		viewing=true
		timeline=0
		delay=0
		step_replay()

func step_replay():
	if timeline>=replay.size():
		close_replay()
		return
	var f=replay[timeline]
	current_floor=f.floor
	game.board[f.floor]=f.row
	game.guests[f.floor]=f.line
	effect=f.text
	timeline+=1
	delay=.09 if rapid else .36

func close_replay():
	game=actual
	actual=null
	viewing=false
	current_floor=-1
	replay=[]

func speed():
	rapid=not rapid

func _process(delta):
	if viewing:
		delay-=delta
		if delay<=0:
			step_replay()
			render()

func info():
	panel_open=not panel_open

func train_car(k):
	var g=game
	var y=109+(2-k)*119
	var row=g.board[k]
	var line_up=g.guests[k]
	var active=current_floor==k
	var col=[JADE,SKY,GOLD][k]
	box(22,y,1394,112,"735334" if active else "214540" if k!=1 else "1c3b3b")
	box(25,y+2,6,108,col)
	label(42,y+12,["一层","二层","三层"][k],23,col)
	label(42,y+51,["迎客","百味","压轴"][k],17,PAPER)
	label(42,y+80,"席 %d/5"%row.size(),14,MUTED)
	var first=g.front_index(row)
	for j in 5:
		var x=641-132*j
		if j>=row.size():
			var lit=pending>=0 or swap
			drop_slot(button(x,y+10,123,92,"＋" if lit else "空席",GOLD if lit else "58796e",target.bind(k,j),false,17),k,j)
			continue
		var u=row[j]
		var state="熟" if u.ready else ("%d轮"%u.wait if u.wait else "生")
		if j==first:state="前"
		var color=GOLD if selected==j and car==k else (JADE if u.ready else SKY if u.wait else PEACH)
		var t=u.name+"  "+state+"\n味%d  量%d"%[u.atk,u.qty]
		var tags=[]
		if u.quick:tags.append("先")
		if u.repeat:tags.append("回"+str(u.repeat))
		if u.shield:tags.append("盾"+str(u.shield))
		if u.hot:tags.append("辣"+str(u.hot))
		t+="\n"+(" ".join(tags.slice(0,3)) if tags else ("待烹饪" if not u.ready and not u.wait else "席位 "+str(j+1)))
		drop_slot(button(x,y+10,123,92,t,color,target.bind(k,j),false,15),k,j)
	label(774,y+38,"对席",16,GOLD)
	for i in 2:
		var x=821+148*i
		if i>=line_up.size():
			box(x,y+10,140,92,"173332")
			label(x+37,y+42,"候客",16,MUTED)
		else:
			var h=line_up[i]
			box(x,y+10,140,92,"793e2d" if h.boss else "49372f")
			label(x+9,y+14,h.name+(" · 首领" if h.boss else ""),16,PEACH)
			label(x+9,y+42,"欲%d   量%d"%[h.need,h.bite],16)
			label(x+9,y+70,g.ability(h.name)+" 辣"+str(h.hot),14,GOLD)
	if viewing:
		label(1134,y+34,"交锋中" if active else "等待结算",19,col)
	elif line_up:
		var p=g.clash(k)
		var t="全部满足"
		if p.loss:t="炉心口碑 −%d"%p.loss
		elif p.line:t="%d 人升至 %d 层"%[p.line.size(),k+2]
		label(1130,y+12,t,19,PEACH if p.loss else JADE)
		label(1130,y+45,"交锋 %d 次   售罄 %d 席"%[p.rounds,row.size()-p.row.size()],16,PAPER)
		label(1130,y+73,"剩余食欲  "+(" / ".join(p.line.map(func(h):return str(h.need))) if p.line else "0"),15,MUTED)
	else:label(1130,y+40,"可提前备餐",18,MUTED)
func battle():
	var g=game
	label(24,13,("支线" if g.local_service else "首领战"),30,GOLD)
	label(156,24,STOPS[g.stage]+"  /  "+Game.CLANS[pair[0]]+"＋"+Game.CLANS[pair[1]],19)
	label(405,24,"%d 轮    登车 %d/%d    满足 %d"%[g.turn,mini(g.turn,g.waves),g.waves,g.count],18)
	label(770,20,"口碑 %d    行动 %d"%[g.hp,g.energy],23,JADE)
	button(1030,15,180,46,"规则与牌堆",PAPER,info)
	button(1226,15,189,46,"回主菜单",MUTED,home)
	label(25,73,"上轮   "+("  ·  ".join(g.report) if g.report else "暂无用餐记录"),16,MUTED)
	label(880,72,"炉心 25   /   末波  "+Game.PEOPLE.keys()[(8 if g.local_service else 12)+g.stage]+"    /    神器 %d    铜钱 %d"%[g.relics.size(),run.gold],17,GOLD)
	for k in 3:train_car(k)
	if selected>=0:
		var u=g.board[car][selected]
		label(24,481,"%s   味%d  量%d/%d   辣%d 麻%d 鲜%d 入味%d 添菜%d 配菜%d 回味%d"%[u.name,u.atk,u.qty,u.cap,u.hot,u.numb,u.fresh,u.age,u.heal,u.shield,u.repeat],17,JADE)
	else:label(24,481,"拖食材至空位，拖调料或技法至单位。各层右侧为前排。",18,JADE)
	button(901,476,150,41,"清煮 · 1费",PEACH,cast.bind(-1),selected<0)
	button(1062,476,151,41,"移到前排",MUTED,front,selected<0)
	button(1224,476,189,41,"取消换位" if swap else "换位 / 换层",GOLD,moving,selected<0)
	label(25,530,"食材     美味 / 份量     ·     费用为部署成本",16,MUTED)
	label(754,530,"调料     选中桌上单位后使用   ·   0 费",16,GOLD)
	for i in g.stock.size():
		var n=g.stock[i]
		var a=Game.FOOD[n]
		var t=n+"\n%d / %d\n%s · %d费"%[a[0],a[1],"即食" if a[2] else "生料",int(not a[2] and n not in Game.HERO)]
		draggable(button(23+i*119,560,111,92,t,GOLD if pending==i else JADE if a[2] else PEACH,stock.bind(i),false,16),"food",i)
	for i in g.spices.size():
		var n=g.spices[i]
		draggable(button(754+i*134,560,126,92,n+"\n"+Game.SPICES[n],PAPER,season.bind(i),false,15),"spice",i)
	label(25,662,g.note,17,GOLD)
	label(835,663,"右键换牌  %d/1    ·    数字 1–7 出牌"%int(g.reroll),16,MUTED)
	button(1219,659,193,36,"撤下选中料理",MUTED,remove_dish,selected<0,15)
	for i in g.hand.size():
		var n=g.hand[i]
		var a=Game.COOK.get(n,Game.OPS.get(n))
		var t="%s   %d费\n%s\n%s"%["技法" if n in Game.COOK else "操作",a[0],n+("＋" if n in g.trained else ""),a[1]]
		var b=button(24+i*170,702,161,169,t,GOLD if pending_card==i else PEACH if n in Game.COOK else SKY,cast.bind(i),false,16)
		draggable(b,"hand",i)
		b.gui_input.connect(right_click.bind(i))
		b.pivot_offset=Vector2(80,150)
		b.mouse_entered.connect(focus_card.bind(b,true))
		b.mouse_exited.connect(focus_card.bind(b,false))
		if g.turn!=last_deal or g!=last_game:
			var end=b.position
			b.position.y+=185
			b.create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT).tween_property(b,"position",end,.2).set_delay(.04*i)
	last_game=g
	last_deal=g.turn
	label(1226,713,"抽牌 %d   弃牌 %d\n废牌 %d"%[g.deck.size(),g.discard.size(),g.spent.size()],16,MUTED)
	button(1221,788,191,82,"结束回合",GOLD,next,false,23)

func remove_dish():
	game.clear_dish(car,selected)
	reset_target()

func right_click(e,i):
	if e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_RIGHT:
		replace(i)
		render()

func _unhandled_key_input(e):
	if viewing:
		if e.pressed and e.keycode==KEY_SPACE:
			close_replay()
			render()
		return
	if page!="battle" or game.result or not e.pressed or e.echo:return
	if e.keycode==KEY_ESCAPE:
		panel_open=false
		reset_target()
	elif not panel_open and e.keycode==KEY_SPACE:next()
	elif not panel_open and e.keycode>=KEY_1 and e.keycode<KEY_1+game.hand.size():cast(e.keycode-KEY_1)
	else:return
	render()

func rules():
	box(0,0,1440,900,"0c2324fa")
	label(60,42,"随车手册",35,GOLD)
	button(1150,41,210,56,"继续备餐",JADE,info)
	var g=game
	var lines=["首尝减半：前排美味减半。挑淡味：忽略美味低于 8 的料理。逐层加餐：每上升一层食量 +4。","从一层到三层交锋。先手料理 → 食客 → 存活普通料理 → 辣味。双方前排先行动，售罄单位无法出手。","每轮上移一层。首领同层连续交锋直到没有熟食或满意。突破顶层后炉心每次消除 25 食欲，同时损失其食量的口碑。","生料与烹饪中的菜不参与用餐。开餐后推进烹饪。每单位只能熟制或凉拌一次，调料可叠加。拼盘合并目标和左邻。","辣在每车结算时额外消耗食欲，随后减一。麻抵消食量，配菜先于份量扣减。回味每层多结算一次基础美味。","鲜与入味每轮增加美味，鲜只作用于可吃单位。添菜每轮恢复份量。食材售罄、调料使用后进废牌堆。","手牌＋表示同名技法美味 +5。每轮基础行动 3，换手 5 张，技法与操作弃置后洗回。食材及调料跨轮保留，最多 6 和 5 张。","主系  "+Game.CLANS[pair[0]]+" · "+PASSIVE[pair[0]]+"    镇店 "+Game.HERO[pair[0]]+" · "+TRAIT[pair[0]],"副系  "+Game.CLANS[pair[1]]+" · "+PASSIVE[pair[1]],"抽牌堆（右端先抽）  "+"  ".join(g.deck),"弃牌堆   "+"  ".join(g.discard),"最近消耗   "+"  ".join(g.spent.slice(-10)),"神器   "+"   ".join(g.relics.map(func(r):return r+" · "+Game.RELICS[r]))]
	for i in lines.size():label(61,139+i*56,lines[i],17,JADE if i in [6,7] else PAPER)

func render():
	if page=="battle" and game.result:
		run.settle(game)
		open_phase()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	queue_redraw()
	if page=="home":intro()
	elif page=="map":route_map()
	elif page=="shop":shop()
	elif page=="end":finish()
	elif page in ["hero","draft","relic"]:choices()
	else:
		battle()
		if viewing:
			box(0,0,1440,900,"00000001")
			box(20,472,1400,55,"16302e")
			label(37,482,"%d 层   /   %s"%[current_floor+1,effect],20,GOLD)
			button(1068,478,154,43,"正常速度" if rapid else "加速",JADE,speed)
			button(1234,478,164,43,"跳过演示",PAPER,close_replay)
		elif panel_open:rules()

func focus_card(b,on):
	if not is_instance_valid(b) or not b.is_inside_tree():return
	b.z_index=2 if on else 0
	b.create_tween().tween_property(b,"scale",Vector2.ONE*(1.1 if on else 1.0),.09)

func draggable(b,source,i):
	b.set_drag_forwarding(drag_start.bind(b,source,i),Callable(),Callable())

func drag_start(_p,b,source,i):
	if viewing or panel_open:return null
	var ghost=Button.new()
	ghost.text=b.text
	ghost.theme=theme
	ghost.size=b.size
	ghost.add_theme_stylebox_override("normal",style(INK))
	ghost.modulate.a=.9
	b.set_drag_preview(ghost)
	return [source,i]

func drop_slot(b,k,j):
	b.set_drag_forwarding(Callable(),accept_drop.bind(k,j),apply_drop.bind(k,j))

func accept_drop(_p,d,k,j):
	if viewing or panel_open or not d is Array or d.size()!=2:return false
	return (d[0]=="food")== (j>=game.board[k].size())

func apply_drop(p,d,k,j):
	if not accept_drop(p,d,k,j):return
	reset_target()
	if d[0]=="food":
		pending=d[1]
		target(k,j)
	else:
		car=k
		selected=j
		if d[0]=="spice":season(d[1])
		else:cast(d[1])
	render()
