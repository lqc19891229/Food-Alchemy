extends RefCounted
const Modules=preload("res://scripts/v25/material_data.gd")
const Rules=preload("res://scripts/v20/refinement_data.gd")
const Workflow=preload("res://scripts/v18/workflow_data.gd")
const CODES={"W":"m:water","P":"m:protein","L":"m:lipid","S":"m:starch","G":"m:sugar","F":"m:fiber","M":"m:mineral","A":"m:acid","T":"m:aroma","-":""}
const TABLE_PATH="res://data/position_recipes.tres"
const TABLE=preload("res://data/position_recipes.tres")
static var RECIPES:Array=TABLE.recipes

const STAGES=["启蒙打印","位置探索","主食与基础加工","天然食材","地域食材","动物食材","高级美食"]
const TARGETS=[4,3,5,5,4,3,0]
const FORMAL={"fruit_yogurt":4,"icecream_cup":4,"hummus":5,"sushi":5,"dumpling":6,"pork":6,"fish_chips":6,"mapo":7,"burger":7,"taco":7}
# Training uses the same production stations and judging rules as formal commissions.
const TRAINING=[
	["train_sugar","糖水",1,["water","sugar"],[["cook","混合",["water","sugar"]]]],
	["train_nutrition","标准营养羹",1,["water","protein_block","starch","fiber_block","salt"],[["cook","混合",["water","protein_block","starch","fiber_block","salt"]],["cook","蒸煮",["water","protein_block","starch","fiber_block","salt"]]]],
	["train_drink","酸甜冰饮",2,["water","syrup","ice","vinegar"],[["cook","混合",["water","syrup","ice","vinegar"]]]],
	["train_rice","白米饭",3,["rice","water"],[["cook","蒸煮",["rice","water"]]]],
	["train_noodle","碱水面",3,["flour","water","alkali"],[["prep","揉面",["flour","water","alkali"]],["prep","压延",["flour","water","alkali"]],["cook","蒸煮",["flour","water","alkali"]]]],
	["train_egg","蒸蛋",3,["egg","water","salt"],[["prep","搅拌",["egg","water","salt"]],["cook","蒸煮",["egg","water","salt"]]]],
	["train_mushroom","菌菇汤",4,["mushroom","water","salt"],[["cook","炖煮",["mushroom","water","salt"]]]],
	["train_tofu","豆腐加工",5,["soybean","water","coagulant"],[["cook","混合",["soybean","water","coagulant"]],["cook","蒸煮",["soybean","water","coagulant"]]]],
	["train_chicken","煎鸡肉",6,["chicken","oil","salt"],[["cook","煎制",["chicken","oil","salt"]]]],
	["train_shrimp","盐水虾",6,["shrimp","water","salt"],[["cook","蒸煮",["shrimp","water","salt"]]]]
]
static func label(token:String)->String:
	return "风味物质" if token=="m:aroma" else Modules.label(token)
static func recipe(id:String)->Array:
	for r in RECIPES:
		if r[0]==id:return r
	return []
static func level_for(id:String)->int:
	var r:Array=recipe(id)
	return str(r[1]).rstrip("-").length() if not r.is_empty() else 0
static func board_for(id:String)->Array:
	var r:Array=recipe(id)
	var out:Array=[]
	if not r.is_empty():
		for c in r[1]:out.append(CODES[c])
	return out
static func match_board(board:Array)->String:
	if board.size()!=7:return ""
	for r in RECIPES:
		if board==board_for(r[0]):return r[0]
	return ""
static func order_level(id:String)->int:
	if FORMAL.has(id):return FORMAL[id]
	for t in TRAINING:
		if t[0]==id:return t[2]
	return 0
static func training_orders()->Array:
	var out:Array=[]
	for t in TRAINING:
		out.append({"id":t[0],"title":t[1],"customer":"工坊训练终端","type":"训练委托","dialogue":"根据训练档案制作："+t[1]+"。","reward":40,"rep":0,"unlock":0})
	return out
static func training_archives()->Array:
	var out:Array=[]
	for t in TRAINING:
		var chain:Array=[]
		var details:Array[String]=[]
		for s in t[4]:
			chain.append(Rules.step(s[1],s[2],s[0]))
			details.append(s[1])
		var materials:Array[String]=[]
		for id in t[3]:materials.append(Rules.label(id))
		out.append({"id":t[0],"name":t[1],"region":"工坊训练","training":true,"clue":"食材："+ "、".join(materials)+"\n工序："+" → ".join(details),"memory":"工坊设备训练记录。","variants":[{"food":t[3],"season":[],"optional":[],"chains":[chain],"final":t[4].back()[1]}]})
	return out
