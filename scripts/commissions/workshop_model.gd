extends "res://scripts/cooking/workflow_model.gd"
const Missions=preload("res://scripts/commissions/workshop_data.gd")
const PACK_SIZE=12
const PACK_PRICE=30
var credits:int=120
var feedstock:int=24
var reputation:int=0
var loan:int=0
var active_order:String=""
var delivered:Dictionary={}

func orders()->Array:return Missions.ORDERS
func order_info(id:String)->Dictionary:
	for order in orders():
		if order.id==id:return order
	return {}

func available(id:String)->bool:
	var o:Dictionary=order_info(id)
	return not o.is_empty() and not delivered.has(id) and reputation>=int(o.unlock)

func accept(id:String)->bool:
	if not active_order.is_empty() or not available(id):return false
	active_order=id
	reset()
	select_station(Workflow.PRINTER)
	return true

func abandon():
	reset()
	active_order=""

func print_batch(ids:Array)->Dictionary:
	if active_order.is_empty():return {"ok":false,"ids":[],"reason":"请先接取一份私人委托。"}
	if ids.size()>feedstock:return {"ok":false,"ids":[],"reason":"打印原料不足。请回工坊补给。"}
	var result:Dictionary=super.print_batch(ids)
	if result.ok:
		feedstock-=ids.size()
		undo_stack.back()["refund"]=ids.size()
	return result

func undo()->bool:
	if undo_stack.is_empty():return false
	var refund:int=int(undo_stack.back().get("refund",0))
	if not super.undo():return false
	feedstock+=refund
	return true

func buy_pack()->bool:
	if credits<PACK_PRICE:return false
	credits-=PACK_PRICE
	feedstock+=PACK_SIZE
	return true

func emergency_pack()->bool:
	# No permanent soft lock: when unable to buy supplies, a co-op lends a small pack.
	if credits>=PACK_PRICE or feedstock>=PACK_SIZE:return false
	feedstock+=PACK_SIZE
	loan+=PACK_PRICE
	return true

func delivery(archive:Dictionary,sample_id:int)->Dictionary:
	if active_order.is_empty() or archive.get("id")!=active_order or delivered.has(active_order):
		return {"ok":false,"reason":"该样品不对应当前委托。"}
	var r:Dictionary=evaluate_sample(archive,sample_id)
	if r.is_empty() or not r.complete:return {"ok":false,"reason":"尚未达到委托的复原要求，请继续研究。"}
	var o:Dictionary=order_info(active_order)
	var recipe:Dictionary=sample_recipe(sample_id)
	var paid:int=mini(loan,int(o.reward))
	loan-=paid
	credits+=int(o.reward)-paid
	reputation+=int(o.rep)
	delivered[active_order]={"score":r.score,"reward":int(o.reward),"repaid":paid}
	active_order=""
	reset() # Remaining experimental samples are discarded, never resold.
	select_station(Workflow.PRINTER)
	return {"ok":true,"recipe":recipe,"score":r.score,"reward":int(o.reward),"repaid":paid,"reason":"委托已交付："+str(archive.name)+" · 收入 %d 信用点"%int(o.reward)+("（偿还补给欠款 %d）"%paid if paid>0 else "")}
