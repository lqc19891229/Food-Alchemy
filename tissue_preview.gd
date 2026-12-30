extends Control
var values:Array=[]
var layout:Dictionary={}
const WATER=Color("#294a60")
const FAT=Color("#d3af67")
const PROTEIN=Color("#d68b83")
const STARCH=Color("#e3d4ad")
const FIBER=Color("#74b99a")
const PORE=Color("#0d202b")

func _ready():
	custom_minimum_size=Vector2(260,126);mouse_filter=Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)

func set_sample(v:Array,p:Dictionary):
	values=v.duplicate();layout=p.duplicate(true);queue_redraw()

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("#11242d"))
	if values.size()!=8 or layout.is_empty():return
	var total=0.0
	for n in values:total+=float(n)
	if total<=0:return
	var r=Rect2(Vector2(5,5),size-Vector2(10,10))
	var a=layout.metrics
	draw_rect(r,WATER.lerp(Color("#465052"),1.0-float(a.water)/100.0))
	var rng=RandomNumberGenerator.new();rng.seed=hash(values)
	var w=maxf(1,r.size.x);var h=maxf(1,r.size.y)
	# Conceptual cross-section: each motif's count is proportional to recipe share.
	if a.layering>5:
		for j in range(1,5):
			draw_line(Vector2(r.position.x,r.position.y+h*j/5.0),Vector2(r.end.x,r.position.y+h*j/5.0),Color("#b5cbd0",0.25),2)
	for i in range(maxi(0,roundi(values[2]*0.38))):
		var p=r.position+Vector2(rng.randf_range(8,maxf(8,w-8)),rng.randf_range(8,maxf(8,h-8)))
		draw_circle(p,2.5+float(layout.config.starch_length)*0.55,STARCH.darkened(rng.randf_range(0,0.2)))
		if layout.config.starch_branch>0:draw_line(p,p+Vector2(4,-3),STARCH,1.5)
	for i in range(maxi(0,roundi(values[4]*0.42))):
		var d=clampf(7-float(a.dispersion)*0.045,2.5,7)
		var p=r.position+Vector2(rng.randf_range(8,maxf(8,w-8)),rng.randf_range(8,maxf(8,h-8)))
		draw_circle(p,d,FAT)
		if values[6]>0:draw_arc(p,d+1,0,TAU,16,FIBER,1,true)
	for k in [3,5]:
		for i in range(maxi(0,roundi(values[k]*0.55))):
			var length=8+float(layout.config.protein_length if k==3 else layout.config.fiber_length)*2.1
			var p=r.position+Vector2(rng.randf_range(16,maxf(16,w-16)),rng.randf_range(16,maxf(16,h-16)))
			var theta=rng.randf_range(-PI,PI)*(1.0-float(a.alignment)/105.0)
			var d=Vector2(cos(theta),sin(theta))*length
			var endpoint=p+d;endpoint.x=clampf(endpoint.x,r.position.x,r.end.x);endpoint.y=clampf(endpoint.y,r.position.y,r.end.y)
			draw_line(p,endpoint,PROTEIN if k==3 else FIBER,2.5,true)
	for i in range(roundi(float(a.porosity)*0.18)):
		var p=r.position+Vector2(rng.randf_range(9,maxf(9,w-9)),rng.randf_range(9,maxf(9,h-9)))
		draw_circle(p,3+rng.randf()*4,PORE);draw_arc(p,5,0,TAU,20,Color("#7095a0"),1.0,true)
	draw_rect(r,Color("#78919a"),false,1)
