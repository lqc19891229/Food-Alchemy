extends "res://scripts/research/material_model.gd"
const Position=preload("res://scripts/research/position_data.gd")
var printer_level:int=1
var position_board:Array=["","","","","","",""]
var discoveries:Dictionary={}
var position_history:Array=[]
var position_clues:Dictionary={}
var migrated_layout:Dictionary={}

func _init():
	Position.activate_catalog()
	blueprints.clear()
	research_projects.clear()
	research_documents.clear()

func catalog()->Dictionary:
	return Position.catalog()

func orders()->Array:
	return Position.training_orders()+Missions.ORDERS.filter(func(o):return Position.order_level(o.id)>0)

func available(id:String)->bool:
	return Position.order_level(id)>0 and Position.order_level(id)<=printer_level and not delivered.has(id)

func edit_position(slot:int,token:String)->bool:
	if slot<0 or slot>=printer_level or (token!="" and not Materials.MODULES.has(token)):return false
	if position_board[slot]==token:return true
	position_history.append(position_board.duplicate())
	if position_history.size()>24:position_history.pop_front()
	position_board[slot]=token
	return true

func clear_positions():
	if position_board.count("")==7:return
	position_history.append(position_board.duplicate())
	position_board.fill("")

func undo_position()->bool:
	if position_history.is_empty():return false
	position_board=position_history.pop_back()
	return true

func synthesize()->Dictionary:
	for i in range(7):
		if i>=printer_level and position_board[i]!="":return {"ok":false,"reason":"存在尚未开放的槽位。"}
	var id:String=Position.match_board(position_board)
	if id.is_empty():return {"ok":false,"reason":"未发现已知配方，尝试调整物质或位置。"}
	if Position.level_for(id)>printer_level:return {"ok":false,"reason":"需要升级打印机。"}
	var fresh:bool=not discoveries.has(id)
	discoveries[id]=true
	if not unlocked(id):
		blueprints[id]={"origin":"位置合成研发","form":"工程蓝图","sample":"","reference":id}
		pending_samples.erase(id)
	return {"ok":true,"id":id,"fresh":fresh,"reason":("发现新配方：" if fresh else "已知配方：")+Rules.label(id)+" · 永久打印蓝图"}

func discovery_count()->int:
	var n:int=0
	for id in discoveries:
		if Position.level_for(id)==printer_level:n+=1
	return n

func stage_delivery()->bool:
	for id in delivered:
		if Position.order_level(id)==printer_level and (printer_level<=3 or Position.FORMAL.has(id)):return true
	return false

func can_upgrade()->bool:
	return printer_level<Position.ACTIVE_MAX_LEVEL and discovery_count()>=Position.TARGETS[printer_level-1] and stage_delivery()

func upgrade()->bool:
	if not can_upgrade():return false
	printer_level+=1
	position_history.clear()
	return true

func receive_sample(material:String,source:String,form:String,reference:String="")->Dictionary:
	if Position.level_for(Rules.canonical(material))>printer_level:return {"ok":false,"reason":"打印机等级不足，暂不能接收该样本。"}
	return super.receive_sample(material,source,form,reference)

func scan_sample(material:String)->Dictionary:
	var id:String=Rules.canonical(material)
	if Position.level_for(id)>printer_level:return {"ok":false,"reason":"打印机等级不足，暂不能扫描。"}
	var r:Dictionary=super.scan_sample(id)
	if r.ok:discoveries[id]=true
	return r

func research_state()->Dictionary:
	return {"schema":27,"level":printer_level,"board":position_board.duplicate(),"discoveries":discoveries.duplicate(),"clues":position_clues.duplicate(),"legacy_archive":migrated_layout}

func load_research_state(state:Dictionary):
	if int(state.get("schema",0))!=27:
		migrated_layout=state.duplicate(true)
		return
	printer_level=clampi(int(state.get("level",1)),1,Position.ACTIVE_MAX_LEVEL)
	if state.get("board") is Array:
		for i in range(mini(printer_level,state.board.size())):
			var token:String=str(state.board[i])
			if Materials.MODULES.has(token):position_board[i]=token
	if state.get("discoveries") is Dictionary:
		for old in state.discoveries:
			var id:String=Rules.canonical(old)
			if Position.level_for(id)>0 and Position.level_for(id)<=printer_level and unlocked(id):discoveries[id]=true
	if state.get("clues") is Dictionary:position_clues=Position.remap_keys(state.clues,Position.ID_REDIRECTS)
	if state.get("legacy_archive") is Dictionary:migrated_layout=state.legacy_archive.duplicate(true)

func migrate_progress(active:String):
	# Preserve old active commission and completed history; don't require replay.
	for id in delivered.keys()+[active]:
		printer_level=maxi(printer_level,Position.order_level(id))


func load_sample_state(state:Dictionary):
	var migrated:Dictionary=state.duplicate(true)
	for key in ["blueprints","pending_samples"]:
		if migrated.get(key) is Dictionary:migrated[key]=Position.remap_keys(migrated[key],Position.ID_REDIRECTS)
	super.load_sample_state(migrated)
