@tool
extends RefCounted
## Deterministic CSV -> Resource compiler. Validation is completed before writes.
const Database = preload("res://scripts/data/game_database.gd")
const TABLE_DIR := "res://data/tables"
const OUTPUT := "res://data/generated/game_data.tres"
const RECIPE_HEADERS := ["id","name","station","prerequisite_recipe","ingredient_1","shape_1","ingredient_2","shape_2","ingredient_3","shape_3","ingredient_4","shape_4","bonus_base","bonus_per_spice","bonus_per_extra_heat","notes"]
const BALANCE_KEYS := ["dish_base_points","food_points","spice_points","cut_points","extra_heat_points","base_rerolls","guest_arrival_delay","payment_base","rating_per_coin","points_per_coin"]
var errors: Array[String] = []
var hashes: Dictionary = {}
var id_pattern := RegEx.new()
var color_pattern := RegEx.new()

func _init() -> void:
	id_pattern.compile("^[a-z][a-z0-9_]*$")
	color_pattern.compile("^#?[0-9a-fA-F]{6}$")

func error(row: Dictionary, detail: String) -> void:
	errors.append(str(row.get("_source","数据")) + "： " + detail)

func rows(folder: String, table: String, headers: Array) -> Array:
	var path := folder.path_join(table + ".csv")
	var f := FileAccess.open(path,FileAccess.READ)
	if f == null:
		error({"_source":table+".csv"},"无法读取 UTF-8 CSV")
		return []
	hashes[table+".csv"] = FileAccess.get_sha256(path)
	var header := f.get_csv_line()
	if header.size()>0: header[0] = header[0].trim_prefix("\ufeff")
	for i in range(header.size()): header[i] = header[i].strip_edges()
	var seen: Dictionary = {}
	for field in header:
		if seen.has(field): error({"_source":table+".csv:1"},"重复列名 " + field)
		seen[field] = true
	for field in headers:
		if not header.has(field):
			error({"_source":table+".csv:1"},"缺少列 " + field)
			return []
	var out: Array = []
	var line := 1
	while f.get_position()<f.get_length():
		var cells := f.get_csv_line()
		line += 1
		var nonempty := false
		for value in cells:
			if value.strip_edges()!="": nonempty = true
		if not nonempty: continue
		# Spreadsheet editors may omit trailing empty cells; accept those.
		if cells.size()>header.size():
			error({"_source":"%s.csv:%d" % [table,line]},"列数超过表头，请检查分隔逗号与引号")
			continue
		var row := {"_source":"%s.csv:%d" % [table,line]}
		for i in range(header.size()):
			row[header[i]] = cells[i].strip_edges() if i<cells.size() else ""
		out.append(row)
	return out

func require_text(row: Dictionary, key: String) -> String:
	var value: String = row.get(key,"")
	if value.is_empty(): error(row,"必填列 %s 为空" % key)
	return value

func check_id(row: Dictionary, key: String = "id") -> String:
	var value := require_text(row,key)
	if not value.is_empty() and id_pattern.search(value)==null:
		error(row,key + " 必须为英文小写 ID（字母、数字、下划线）")
	return value

func num(row: Dictionary, key: String, low: float, high: float, integer: bool = false) -> float:
	var value: String = row.get(key,"")
	if not (value.is_valid_int() if integer else value.is_valid_float()):
		error(row,key + " 必须为" + ("整数" if integer else "数字"))
		return low
	var result := float(value)
	if not is_finite(result) or result<low or result>high:
		error(row,"%s 超出范围 %s～%s" % [key,low,high])
		return clampf(result,low,high) if is_finite(result) else low
	return result

func tags(value: String) -> Array:
	var result: Array = []
	for part in value.split("|",false):
		var clean := part.strip_edges()
		if clean!="" and not result.has(clean): result.append(clean)
	return result

func color(row: Dictionary) -> String:
	var value := require_text(row,"color")
	if color_pattern.search(value)==null:
		error(row,"color 需要六位 RGB 十六进制颜色，例如 #E8D6AA")
		return "ffffff"
	return value.trim_prefix("#").to_lower()

func compile(folder: String = TABLE_DIR, recipe_override: Variant = null) -> Dictionary:
	errors.clear()
	hashes.clear()
	var db := Database.new()
	for row in rows(folder,"cut_forms",["id","label","prep_multiplier","wok_multiplier","pot_multiplier"]):
		var id := check_id(row)
		if db.cut_forms.has(id): error(row,"重复切法 ID " + id); continue
		db.cut_forms[id] = {"label":require_text(row,"label"),"prep":num(row,"prep_multiplier",0.1,10),"wok":num(row,"wok_multiplier",0.1,10),"pot":num(row,"pot_multiplier",0.1,10)}
	for row in rows(folder,"ingredients",["id","name","category","tags","color","flavor_prefix","in_supply"]):
		var id := check_id(row)
		if db.catalog.has(id): error(row,"重复食材 ID " + id); continue
		var category: String = row.category
		var group := ["main","side","spice"].find(category)
		if group==-1: error(row,"category 只能是 main、side、spice")
		var item_tags := tags(row.tags)
		if item_tags.is_empty(): error(row,"至少需要一个风味标签")
		db.catalog[id] = {"name":require_text(row,"name"),"kind":category,"cuts":{},"cut_order":[],"tags":item_tags,"color":color(row)}
		if category=="spice": db.spice_names[id] = require_text(row,"flavor_prefix")
		if num(row,"in_supply",0,1,true)==1 and group!=-1: db.pools[group].append(id)
	for row in rows(folder,"ingredient_cuts",["ingredient_id","shape_id","display_name"]):
		var key := check_id(row,"ingredient_id")
		var shape := check_id(row,"shape_id")
		if not db.catalog.has(key): error(row,"不存在的食材 " + key); continue
		if not db.cut_forms.has(shape): error(row,"不存在的切法 " + shape); continue
		if db.catalog[key].cuts.has(shape): error(row,"食材切法重复 " + key + "/" + shape); continue
		db.catalog[key].cuts[shape] = require_text(row,"display_name")
		db.catalog[key].cut_order.append(shape)
	for i in range(3):
		if db.pools[i].size()<4: error({"_source":"ingredients.csv"},"补给分类 %s 至少需要 4 个可抽取食材" % ["main","side","spice"][i])
	var spicy := false
	for key in db.pools[2]:
		if db.catalog[key].tags.has("麻辣"): spicy = true
	if not spicy: error({"_source":"ingredients.csv"},"调料池至少需要一种带有「麻辣」标签的调料")

	for row in rows(folder,"equipment",["id","name","base_seconds","capacity","upgrade_name","upgrade_description","upgrade_base_cost","upgrade_cost_step","max_upgrade","time_multiplier","extra_rerolls"]):
		var id := check_id(row)
		if not id in ["board","wok","pot","supply"]: error(row,"暂仅支持 board/wok/pot/supply 四种设备"); continue
		if db.equipment.has(id): error(row,"重复设备 ID " + id); continue
		var cap := int(num(row,"capacity",0,4,true))
		if id=="board" and cap!=1: error(row,"当前菜板只支持 1 张卡")
		if id in ["wok","pot"] and cap<1: error(row,"锅至少需要 1 个位置")
		if id=="supply" and cap!=0: error(row,"补给机 capacity 必须为 0")
		db.equipment[id] = {"name":require_text(row,"name"),"seconds":num(row,"base_seconds",0 if id=="supply" else 0.8,600),"capacity":cap,"upgrade_name":require_text(row,"upgrade_name"),"upgrade_description":require_text(row,"upgrade_description"),"upgrade_base_cost":int(num(row,"upgrade_base_cost",0,9999,true)),"upgrade_cost_step":int(num(row,"upgrade_cost_step",0,9999,true)),"max_upgrade":int(num(row,"max_upgrade",0,10,true)),"time_multiplier":num(row,"time_multiplier",0.1,1),"extra_rerolls":int(num(row,"extra_rerolls",0,10,true))}
	for id in ["board","wok","pot","supply"]:
		if not db.equipment.has(id): error({"_source":"equipment.csv"},"缺少设备 " + id)

	var recipe_rows: Array = []
	if recipe_override==null:
		recipe_rows = rows(folder,"recipes",RECIPE_HEADERS)
	else:
		hashes["recipes.csv"] = FileAccess.get_sha256(folder.path_join("recipes.csv"))
		for i in range(recipe_override.size()):
			var normalized := {"_source":"recipes.csv:%d" % (i+2)}
			for field in RECIPE_HEADERS:
				normalized[field] = str(recipe_override[i].get(field,"")).strip_edges()
			recipe_rows.append(normalized)
	var recipe_ids: Dictionary = {}
	var recipe_sources: Dictionary = {}
	for row in recipe_rows:
		var id := check_id(row)
		if recipe_ids.has(id): error(row,"重复菜谱 ID " + id); continue
		var station: String = row.station
		if station not in ["wok","pot"]: error(row,"station 只能是 wok 或 pot")
		var need: Array = []
		var shapes: Dictionary = {}
		var previous_shapes: Dictionary = {}
		var fresh_food := false
		for i in range(1,5):
			var key: String = row["ingredient_%d" % i]
			var shape: String = row["shape_%d" % i]
			if key=="":
				if shape!="": error(row,"未填写 ingredient_%d 却指定了切法" % i)
				continue
			if not db.catalog.has(key): error(row,"不存在的食材 " + key); continue
			if shape!="" and not db.catalog[key].cuts.has(shape): error(row,"食材 %s 不支持切法 %s" % [key,shape])
			if previous_shapes.has(key) and previous_shapes[key]!=shape: error(row,"重复食材 %s 必须使用一致切法" % key)
			previous_shapes[key] = shape
			need.append(key)
			if shape!="": shapes[key] = shape
			if db.catalog[key].kind!="spice": fresh_food = true
		var prior: String = row.prerequisite_recipe
		if need.is_empty(): error(row,"至少需要一个新增食材或调料")
		if prior=="" and not fresh_food: error(row,"非复烹菜谱至少需要一个主料或配菜")
		if db.equipment.has(station) and need.size()+int(prior!="")>db.equipment[station].capacity:
			error(row,"菜谱超过 %s 的卡牌位置" % station)
		var recipe := {"id":id,"name":require_text(row,"name"),"station":station,"need":need,"shapes":shapes,"bonus_base":int(num(row,"bonus_base",0,999,true)),"bonus_per_spice":int(num(row,"bonus_per_spice",0,999,true)),"bonus_per_extra_heat":int(num(row,"bonus_per_extra_heat",0,999,true)),"notes":row.notes}
		if prior!="": recipe["from"] = prior
		recipe_ids[id] = recipe
		recipe_sources[id] = row
		db.recipes.append(recipe)
	if db.recipes.is_empty(): error({"_source":"recipes.csv"},"至少需要一道菜谱")
	for recipe in db.recipes:
		if recipe.has("from"):
			if not recipe_ids.has(recipe.from): error(recipe_sources[recipe.id],"不存在的前置菜谱 " + recipe.from)
			else:
				var parent: Dictionary = recipe_ids[recipe.from]
				if parent.has("from") or parent.station==recipe.station or recipe.from==recipe.id:
					error(recipe_sources[recipe.id],"复烹仅能接续一道未复烹菜谱，且必须换锅")
	# Match order is deterministic; reject same-specificity overlapping recipes.
	for i in range(db.recipes.size()):
		var a: Dictionary = db.recipes[i]
		var a_keys: Array = a.need.duplicate()
		a_keys.sort()
		for j in range(i):
			var b: Dictionary = db.recipes[j]
			if a.station!=b.station or a.get("from","")!=b.get("from","") or a.shapes.size()!=b.shapes.size(): continue
			var b_keys: Array = b.need.duplicate(); b_keys.sort()
			if a_keys!=b_keys: continue
			var overlap := true
			for key in a.shapes:
				if b.shapes.has(key) and a.shapes[key]!=b.shapes[key]: overlap=false
			if overlap: error(recipe_sources[a.id],"与 %s 的配方重叠且优先级相同" % b.id)

	var known_tags: Array = ["热汤","香味"]
	for item in db.catalog.values():
		for tag in item.tags:
			if not known_tags.has(tag): known_tags.append(tag)
	var guest_ids: Dictionary = {}
	var seats: Dictionary = {}
	for row in rows(folder,"guests",["id","name","species","needs","avoid","color","portrait","base_patience","patience_loss_per_day","first_day_seat"]):
		var id := check_id(row)
		if guest_ids.has(id): error(row,"重复食客 ID " + id); continue
		guest_ids[id] = true
		var needs := tags(row.needs)
		if needs.is_empty(): error(row,"至少需要一种食客偏好")
		for tag in needs:
			if not known_tags.has(tag): error(row,"未知食客偏好标签 " + tag)
		if row.avoid!="" and not known_tags.has(row.avoid): error(row,"未知忌口标签 " + row.avoid)
		var seat := 0 if row.first_day_seat=="" else int(num(row,"first_day_seat",1,3,true))
		if seat>0:
			if seats.has(seat): error(row,"首站座位重复 %d" % seat)
			seats[seat] = id
		db.guest_templates.append({"id":id,"name":require_text(row,"name"),"species":require_text(row,"species"),"needs":needs,"avoid":row.avoid,"color":color(row),"face":int(num(row,"portrait",0,4,true)),"base_patience":num(row,"base_patience",1,600),"patience_loss_per_day":num(row,"patience_loss_per_day",0,100),"first_day_seat":seat})
	for seat in range(1,4):
		if not seats.has(seat): error({"_source":"guests.csv"},"缺少首站座位 %d" % seat)

	for row in rows(folder,"balance",["key","value","description"]):
		var key := check_id(row,"key")
		if key not in BALANCE_KEYS: error(row,"未知平衡项 " + key); continue
		if db.balance.has(key): error(row,"重复平衡项 " + key); continue
		db.balance[key] = int(num(row,"value",1 if key in ["rating_per_coin","points_per_coin"] else 0,100000,true))
	for key in BALANCE_KEYS:
		if not db.balance.has(key): error({"_source":"balance.csv"},"缺少平衡项 " + key)
	db.source_hashes = hashes.duplicate()
	return {"data":db,"errors":errors.duplicate()}

func import_tables(folder: String = TABLE_DIR, output: String = OUTPUT) -> Dictionary:
	var result := compile(folder)
	if not result.errors.is_empty(): return result
	var status := ResourceSaver.save(result.data,output)
	if status!=OK:
		result.errors.append("无法保存资源 %s（错误码 %d）" % [output,status])
	return result
