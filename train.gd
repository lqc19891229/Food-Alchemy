extends RefCounted
const CLANS=["川","粤","鲁","徽"]
const HERO=["石磨豆腐","东星斑","老母鸡","金华火腿"]
const POOL=[["嫩豆腐","青椒","牛肉","毛肚","熟花生","黄瓜"],["虾仁","鲈鱼","鸡肉","生菜","番茄","鸡蛋"],["白菜","猪骨","肘子","大葱","海参","萝卜"],["冬笋","香菇","土豆","五花肉","老鸭","猪蹄"]]
# 美味、份量、可直接上桌
const FOOD={"石磨豆腐":[6,15,1],"东星斑":[16,9,0],"老母鸡":[7,26,0],"金华火腿":[10,18,0],
"嫩豆腐":[4,12,1],"青椒":[4,6,1],"牛肉":[15,8,0],"毛肚":[9,10,0],"熟花生":[4,5,1],"黄瓜":[3,7,1],
"虾仁":[10,6,0],"鲈鱼":[18,6,0],"鸡肉":[8,12,0],"生菜":[3,9,1],"番茄":[4,6,1],"鸡蛋":[6,6,0],
"白菜":[2,18,0],"猪骨":[1,25,0],"肘子":[12,32,0],"大葱":[3,6,1],"海参":[10,15,0],"萝卜":[4,9,1],
"冬笋":[5,9,0],"香菇":[5,8,0],"土豆":[4,20,0],"五花肉":[10,18,0],"老鸭":[8,20,0],"猪蹄":[6,28,0]}
const SPICES={"盐":"味+3","酱油":"味+5","淀粉":"量+6","高汤":"味+3 量+4","豆瓣":"味+3 辣+2","黄酒":"入味+2","葱油":"味+4","香油":"味+2 量+4","辣椒":"辣+5","花椒":"麻+2","虾皮":"鲜+3","蚝油":"味+6","浓汤":"添菜+3","蒜泥":"配菜+8","八角":"入味+3","冰糖":"味+2 入味+1"}
const COOK={"焯水":[0,"立即熟制"],"清炒":[1,"熟制 味+5"],"爆炒":[1,"×1.5 先手"],"凉拌":[0,"即食 +4 先手"],"清蒸":[1,"2轮 味翻倍"],"炖煮":[1,"3轮 每轮+6"],"红烧":[1,"2轮 +12味量+3"],"油炸":[2,"熟制 回味+1"],"水煮":[0,"1轮 量+5"],"慢炖":[2,"4轮 每轮+10"],"红油":[1,"熟制 辣+5"],"椒麻":[1,"熟制 麻+2"],"白灼":[1,"熟制 鲜+3"],"吊汤":[1,"熟制 添菜+4"],"卤制":[1,"熟制 量+10"],"焖烧":[1,"熟制 入味+4"]}
const OPS={"备料":[0,"补1食材"],"寻味":[0,"补2调料"],"快手":[0,"行动+1"],"翻炒":[0,"味+3"],"收汁":[0,"推进2轮"],"添菜":[0,"恢复10份"],"拼盘":[1,"合并左邻并熟制"],"调和":[1,"抽2张"],"蘸汁":[0,"辣+3"],"复鲜":[1,"回味+1"],"护盘":[0,"配菜+9"],"留香":[1,"入味+3"]}
const SPEC=[["红油","椒麻","蘸汁"],["白灼","清蒸","复鲜"],["吊汤","卤制","护盘"],["焖烧","慢炖","留香"]]
const RELICS={"金勺":"每轮行动+1","茶壶":"每轮口碑+2","菜篮":"每轮食材+1","香料架":"每轮调料+1","菜刀":"部署味+3","大盘":"部署量+6","红锅":"部署辣+2","汤罐":"部署添菜+2","砂锅":"部署入味+2","蒸笼":"部署鲜+2","银筷":"前排味+6","白瓷":"后排味+6","铜炉":"烹饪额外推进1轮","冰鉴":"部署配菜+6","花盏":"每轮多抽1","玉碟":"即食味+5","竹筷":"调味额外味+3","砧板":"拼盘味+12","双耳锅":"镇店回味+1","藤椒罐":"部署麻+1"}
const PEOPLE={"旅人":[22,4],"学童":[16,2],"商人":[30,5],"壮汉":[35,10],"茶客":[26,3],"船夫":[38,6],"戏迷":[42,5],"游侠":[48,8],"大胃王":[86,16],"食评人":[105,6],"镖头":[92,11],"富商":[120,8],"巡味使":[135,9],"御膳官":[205,13],"饕餮王":[295,18]}
var pair=[]
var stage=0
var hp=50
var turn=0
var waves=6
var energy=3
var board=[[],[],[]]
var guests=[[],[],[]]
var stock=[]
var spices=[]
var hand=[]
var discard=[]
var spent=[]
var deck=[]
var build=[]
var relics=[]
var result=""
var report=[]
var count=0
const QUIRKS={"壮汉":"胃口大","食评人":"首尝减半","富商":"挑淡味","巡味使":"首尝减半","御膳官":"挑淡味","饕餮王":"逐车加餐"}
func ability(n):
	return QUIRKS.get(n,"")
func clear_dish(k,j):
	var u=board[k].pop_at(j)
	spent.append_array(u.items)
	note=u.name+" 已撤盘，食材进入废牌堆。"

var offer=[]
var note=""
var reroll=true
var hero_levels=[0,0,0]
var trained=[]
var local_service=false
var risky=false

static func starter(p):
	return ["焯水","清炒","爆炒","凉拌","炖煮","水煮","拼盘","快手","调和","寻味","备料","收汁"]+SPEC[p[0]]+SPEC[p[1]]

func init(p):
	pair=p.duplicate()
	build=starter(p)
	start()

func start():
	board=[[],[],[]]
	guests=[[],[],[]]
	waves=4+stage if local_service else 6+2*stage
	turn=0
	result=""
	stock=[HERO[pair[0]]]
	spices=[]
	hand=[]
	discard=[]
	spent=[]
	report=[]
	deck=build.duplicate()
	deck.shuffle()
	refill()

func draw(num):
	for i in num:
		if hand.size()>=7:return
		if deck.is_empty():
			deck=discard.duplicate()
			discard.clear()
			deck.shuffle()
		if deck.is_empty():return
		hand.append(deck.pop_back())

func supply():
	if stock.size()<6:stock.append(POOL[pair.pick_random()].pick_random())

func spice():
	var pool=SPICES.keys()
	if spices.size()<5:spices.append(pool[randi_range(0,7)] if randf()<0.45 else pool[8+pair.pick_random()*2+randi_range(0,1)])

func refill():
	turn+=1
	energy=3+int("金勺" in relics)
	reroll=true
	if "茶壶" in relics:hp=mini(50,hp+2)
	discard.append_array(hand)
	hand=[]
	draw(5+int("花盏" in relics))
	for i in 3+int("菜篮" in relics):supply()
	for i in 2+int("香料架" in relics):spice()
	if turn<=waves:
		var idx=12+stage if turn==waves else (8+randi()%4 if turn%4==0 else randi()%8)
		if local_service and turn==waves:idx=8+stage
		if risky and turn==2:idx=8+stage
		var name=PEOPLE.keys()[idx]
		guests[0].append({"name":name,"need":PEOPLE[name][0]+stage*15+int(risky)*12+int(idx>=12)*stage*25,"bite":PEOPLE[name][1],"hot":0,"boss":idx>=12})
		if idx<12 and turn>=2 and (turn%2==0 or stage==2):
			var other=PEOPLE.keys()[randi()%6]
			guests[0].append({"name":other,"need":PEOPLE[other][0]+stage*5,"bite":PEOPLE[other][1],"hot":0,"boss":false})
	note="点食材，再点楼层空位。生料可选中后用常驻清煮。"

func unit(n):
	var a=FOOD[n]
	return {"name":n,"items":[n],"atk":a[0]+3*int("菜刀" in relics)+5*a[2]*int("玉碟" in relics),"qty":a[1]+6*int("大盘" in relics),"cap":a[1]+6*int("大盘" in relics),"quick":false,"ready":bool(a[2]),"wait":0,"gain":0,"finish":"","hot":2*int("红锅" in relics),"numb":int("藤椒罐" in relics),"heal":2*int("汤罐" in relics),"age":2*int("砂锅" in relics),"fresh":2*int("蒸笼" in relics),"shield":6*int("冰鉴" in relics),"repeat":int("双耳锅" in relics and n in HERO),"cooked":false}

func deploy(i,k):
	if board[k].size()>=5:return "餐车已满"
	var n=stock[i]
	var cost=int(not FOOD[n][2] and n not in HERO)
	if cost>energy:return "行动不足"
	energy-=cost
	var u=unit(stock.pop_at(i))
	match n:
		"石磨豆腐":u.hot+=2
		"东星斑":u.repeat+=1
		"老母鸡":u.heal+=5
		"金华火腿":u.age+=5
	if n in HERO:
		add_qty(u,10*hero_levels[0])
		u.shield+=5*hero_levels[0]
		u.atk+=5*hero_levels[1]
		u.fresh+=hero_levels[1]
		u.hot+=4*hero_levels[2]
		u.numb+=2*hero_levels[2]
	board[k].append(u)
	return ""

func add_qty(u,v):
	u.cap+=v
	u.qty+=v

func season(i,u):
	var n=spices.pop_at(i)
	spent.append(n)
	for j in 2 if u.name=="石磨豆腐" else 1:
		match n:
			"盐":u.atk+=3
			"酱油":u.atk+=5
			"淀粉":add_qty(u,6)
			"高汤","香油":
				u.atk+=3 if n=="高汤" else 2
				add_qty(u,4)
			"豆瓣":
				u.atk+=3
				u.hot+=2
			"黄酒":u.age+=2
			"葱油":u.atk+=4
			"辣椒":u.hot+=5
			"花椒":u.numb+=2
			"虾皮":u.fresh+=3
			"蚝油":u.atk+=6
			"浓汤":u.heal+=3
			"蒜泥":u.shield+=8
			"八角":u.age+=3
			"冰糖":
				u.atk+=2
				u.age+=1
	if "竹筷" in relics:u.atk+=3

func tick(u):
	if u.wait<=0:return
	u.wait-=1
	u.atk+=u.gain
	if u.wait==0:
		u.ready=true
		if u.finish=="清蒸":u.atk*=2
		if u.finish=="红烧":
			u.atk+=12
			add_qty(u,3)

func play(i,k,j):
	var n="焯水" if i<0 else hand[i]
	var data=COOK.get(n,OPS.get(n))
	var cost=1 if i<0 else data[0]
	if energy<cost:return "行动不足"
	var u=board[k][j] if j>=0 and j<board[k].size() else null
	if n not in ["备料","寻味","快手","调和"]:
		if u==null:return "请先点选桌上的食材"
		if n in COOK:
			if u.cooked:return "已使用烹饪技法，仍可调味"
			if n=="凉拌" and not u.ready:return "生料不能凉拌"
			u.cooked=true
			u.quick=n in ["爆炒","凉拌"]
			if i>=0 and n in trained:u.atk+=5
			u.ready=true
			match n:
				"清炒":u.atk+=5
				"爆炒":u.atk=roundi(u.atk*1.5)
				"凉拌":u.atk+=4
				"油炸":u.repeat+=1
				"红油":u.hot+=5
				"椒麻":u.numb+=2
				"白灼":u.fresh+=3
				"吊汤":u.heal+=4
				"卤制":add_qty(u,10)
				"焖烧":u.age+=4
				"水煮","清蒸","炖煮","慢炖","红烧":
					u.finish=n
					u.ready=false
					u.wait={"水煮":1,"清蒸":2,"炖煮":3,"慢炖":4,"红烧":2}[n]
					u.gain={"炖煮":6,"慢炖":10}.get(n,0)
					if n=="水煮":add_qty(u,5)
		else:
			match n:
				"翻炒":u.atk+=3
				"收汁":
					if not u.wait:return "只对烹饪中的料理生效"
					tick(u)
					tick(u)
				"添菜":u.qty=mini(u.cap,u.qty+10)
				"蘸汁":u.hot+=3
				"复鲜":u.repeat+=1
				"护盘":u.shield+=9
				"留香":u.age+=3
				"拼盘":
					if j+1>=board[k].size():return "左侧需要相邻食材"
					if u.wait or board[k][j+1].wait:return "请等待出锅"
					var v=board[k].pop_at(j+1)
					u.items.append_array(v.items)
					u.quick=u.quick or v.quick
					for prop in ["atk","qty","cap","hot","numb","heal","fresh","age","shield","repeat"]:u[prop]+=v[prop]
					u.ready=true
					u.cooked=true
					u.name="合味拼盘"
					for recipe in [["牛肉","土豆","土豆牛肉"],["番茄","鸡蛋","番茄炒蛋"],["鸡肉","香菇","香菇炖鸡"],["嫩豆腐","牛肉","麻婆豆腐"]]:
						if u.items.size()==2 and recipe[0] in u.items and recipe[1] in u.items:
							u.name=recipe[2]
							u.atk+=8
					if "砧板" in relics:u.atk+=12
	elif (n=="备料" and stock.size()==6) or (n=="寻味" and spices.size()==5):return "库存已满"
	energy-=cost
	if i>=0:hand.pop_at(i)
	match n:
		"快手":energy+=1
		"调和":draw(2)
		"备料":supply()
		"寻味":
			spice()
			spice()
	if i>=0:discard.append(n)
	return ""

const HEARTH=25
var history=[]
var recording=false

# 预测和交锋使用同一个模拟器，输入的两支队伍均为深拷贝。
func frame(p,t):
	if recording:
		history.append({"floor":p.floor,"row":p.row.duplicate(true),"line":p.line.duplicate(true),"text":t})

func front_index(row):
	for j in row.size():
		if row[j].ready:return j
	return -1

func taste(p,fast):
	for j in p.row.size():
		var u=p.row[j]
		if not u.ready or u.quick!=fast:continue
		for hit in 1+u.repeat:
			if p.line.is_empty():return
			var h=p.line[0]
			var front=j==front_index(p.row)
			var dmg=u.atk+6*int(front and "银筷" in relics)+6*int(j==p.row.size()-1 and "白瓷" in relics)
			if ability(h.name)=="首尝减半" and front:dmg=floori(dmg/2.0)
			if ability(h.name)=="挑淡味" and dmg<8:dmg=0
			h.need-=dmg
			h.hot+=u.hot+int(0 in pair)
			var t=("先手" if fast else "出菜")+"  "+u.name+" → "+h.name+"   食欲 −"+str(dmg)
			if h.need<=0:
				t+="   满意离席"
				p.line.pop_front()
			frame(p,t)

func clash(k):
	var p={"floor":k,"row":board[k].duplicate(true),"line":guests[k].duplicate(true),"loss":0,"sold":[],"rounds":0}
	if not p.line:return p
	var boss=p.line[0].boss
	while p.line:
		p.rounds+=1
		var before=p.line[0].need
		var available=0
		for d in p.row:available+=d.qty+d.shield
		taste(p,true)
		for h in p.line:
			var j=front_index(p.row)
			if j<0:break
			var u=p.row[j]
			var numb=0
			for d in p.row:
				if d.ready:numb+=d.numb
			var bite=maxi(0,h.bite-numb+4*k*int(h.name=="饕餮王"))
			var loss=maxi(0,bite-u.shield)
			u.shield=maxi(0,u.shield-bite)
			u.qty-=loss
			var t=h.name+" → "+u.name+"   份量 −"+str(loss)
			if u.qty<=0:
				p.sold.append_array(u.items)
				p.row.remove_at(j)
				t+="   售罄"
			frame(p,t)
		taste(p,false)
		for h in p.line.duplicate():
			if h.hot>0:
				h.need-=h.hot
				var t="辣味   "+h.name+"   食欲 −"+str(h.hot)
				h.hot-=1
				if h.need<=0:
					p.line.erase(h)
					t+="   满意离席"
				frame(p,t)
		if not boss or not p.line or front_index(p.row)<0:break
		if p.line[0].need==before:
			for d in p.row:available-=d.qty+d.shield
			if available==0:break
	if k==2:
		for h in p.line:
			var times=ceili(h.need/float(HEARTH))
			p.loss+=times*(h.bite+8*int(h.name=="饕餮王"))
			frame(p,"炉心迎战 "+h.name+"   %d 次对攻，口碑 −%d"%[times,times*(h.bite+8*int(h.name=="饕餮王"))])
	return p

func advance():
	if result:return
	history=[]
	report=[]
	var incoming=[[],[],[]]
	discard.append_array(hand)
	hand.clear()
	for k in 3:
		if not guests[k]:continue
		var p=clash(k)
		board[k]=p.row
		spent.append_array(p.sold)
		var served_now=guests[k].size()-p.line.size()
		count+=served_now
		if k<2:incoming[k+1]=p.line
		hp=maxi(0,hp-p.loss)
		var t="%d层 "%(k+1)
		if p.loss:t+="口碑−%d"%p.loss
		elif p.line:t+="%d人上楼"%p.line.size()
		else:t+="全部满足"
		report.append(t)
		frame(p,t)
	guests=incoming
	for row in board:
		for u in row:
			tick(u)
			if "铜炉" in relics:tick(u)
			u.atk+=u.age+int(3 in pair)*(1+int(not u.ready))
			if u.ready:u.atk+=u.fresh+int(1 in pair)
			if 2 in pair and u.qty+u.heal+2>u.cap:u.atk+=1
			u.qty=mini(u.cap,u.qty+u.heal+2*int(2 in pair))
	if hp<=0:result="败"
	elif turn>=waves and guests==[[],[],[]]:
		result="胜"
		offer=RELICS.keys().filter(func(n):return n not in relics)
		offer.shuffle()
		offer=offer.slice(0,3)
	else:refill()

