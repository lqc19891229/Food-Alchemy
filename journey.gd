extends RefCounted
const G=preload("res://train.gd")
const FIELDS=["pair","cards","stars","up","hero","hp","gold","step","total","hard","choices","goods","phase","seed_value","paths"]
const PATHS=["护席","提味","留香"]
const EFFECTS=["份量 +10，配菜 +5","美味 +5，鲜味 +1","辣味 +4，麻味 +2"]
var pair=[]
var cards=[]
var stars=[]
var up=[]
var hero=[0,0,0]
var hp=50
var gold=30
var step=0
var total=0
var hard=false
var choices=[]
var goods=[]
var phase="hero"
var seed_value=0
var paths=[]
var save_path="user://express06.cfg"
var warning=""
func begin(p):
	pair=p.duplicate()
	cards=G.starter(pair)
	save()

func save():
	if save_path.is_empty():return
	var cfg=ConfigFile.new()
	for field in FIELDS:cfg.set_value("route",field,get(field))
	warning="" if cfg.save(save_path)==OK else "存档写入失败"

func restore():
	var cfg=ConfigFile.new()
	if cfg.load(save_path)!=OK:return false
	for field in FIELDS:
		if not cfg.has_section_key("route",field):return false
	for field in FIELDS:set(field,cfg.get_value("route",field))
	return phase!="end" and step in range(6)

func evolve(i):
	if phase!="hero":return
	hero[i]+=1
	phase="map"
	save()

func choose_route(risk):
	if phase!="map":return
	hard=risk
	paths.append("险" if risk else "稳")
	if not hard:hp=mini(50,hp+10)
	enter()

func enter():
	phase="fight"
	seed_value=randi()
	save()

func battle():
	seed(seed_value)
	var g=G.new()
	g.pair=pair.duplicate()
	g.build=cards.duplicate()
	g.relics=stars.duplicate()
	g.hero_levels=hero.duplicate()
	g.trained=up.duplicate()
	g.stage=step>>1
	g.local_service=step%2==0
	g.risky=g.local_service and hard
	g.hp=hp
	g.start()
	return g

func settle(g):
	if phase!="fight" or not g.result:return
	hp=g.hp
	total+=g.count
	if hp<=0 or step==5:
		phase="end"
	elif step%2==0:
		gold+=80 if hard else 45
		var pool=["油炸","红烧","翻炒","添菜","调和","拼盘","焯水","快手"]
		choices=[G.SPEC[pair[0]].pick_random(),G.SPEC[pair[1]].pick_random(),pool.pick_random()]
		phase="draft"
	else:
		choices=g.offer.duplicate()
		phase="relic"
	save()

func draft(i):
	if phase!="draft":return
	if i<0:gold+=15
	else:cards.append(choices[i])
	goods=G.RELICS.keys().filter(func(n):return n not in stars)
	goods.shuffle()
	goods=goods.slice(0,2)
	phase="shop"
	save()

func buy(i):
	if phase!="shop" or gold<65 or i>=goods.size():return
	gold-=65
	stars.append(goods.pop_at(i))
	save()

func service(i,upgrade):
	if phase!="shop" or gold<30:return
	var n=cards[i]
	if upgrade:
		if n not in G.COOK or n in up:return
		up.append(n)
	else:
		if cards.size()<=8:return
		cards.remove_at(i)
	gold-=30
	save()

func heal():
	if phase=="shop" and gold>=20 and hp<50:
		hp=mini(50,hp+12)
		gold-=20
		save()

func depart():
	if phase!="shop":return
	step+=1
	enter()

func relic(i):
	if phase!="relic":return
	stars.append(choices[i])
	step+=1
	phase="hero"
	save()
