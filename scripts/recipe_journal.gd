extends RefCounted
## Profile-only progress. No voyage state or recipe unlock gates live here.
const Food = preload("res://scripts/food_data.gd")
const DEFAULT_PATH := "user://recipe_journal.json"
const VERSION := 1

var path: String
var records: Dictionary = {}
var last_error := ""
var read_only := false

func _init(save_path: String = "") -> void:
	path = save_path
	if path!="": load_records()

func has_recipe(id: String) -> bool:
	return records.has(id)

func discovered_count() -> int:
	var count := 0
	for recipe in Food.RECIPES:
		if has_recipe(recipe.id): count += 1
	return count

func load_records() -> bool:
	records.clear()
	last_error = ""
	read_only = false
	if path=="" or not FileAccess.file_exists(path): return true
	var file := FileAccess.open(path,FileAccess.READ)
	if file==null: return _bad_file("无法读取料理图鉴存档")
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary or parsed.get("version",-1)!=VERSION or not parsed.get("recipes") is Dictionary:
		return _bad_file("料理图鉴存档格式无效或版本不兼容")
	var loaded: Dictionary = {}
	for id in parsed.recipes:
		var record: Variant = parsed.recipes[id]
		if not id is String or id.is_empty() or not record is Dictionary:
			return _bad_file("料理图鉴记录无效")
		if not _valid_integer(record.get("cooked"),1,2147483647) or not _valid_integer(record.get("best_points"),0,2147483647):
			return _bad_file("料理图鉴统计无效")
		# Retain IDs removed from the current recipe data, in case they return.
		loaded[id] = {"cooked":int(record.cooked),"best_points":int(record.best_points)}
	records = loaded
	return true

func _valid_integer(value: Variant, low: int, high: int) -> bool:
	if not (value is int or value is float): return false
	return is_finite(float(value)) and float(value)==floor(float(value)) and value>=low and value<=high

func _bad_file(reason: String) -> bool:
	read_only = true
	last_error = reason+"；原文件已保留，本次游戏仅暂存在内存。"
	return false

## Called only upon completed heating, never when a pot is previewed or served.
## Returns true exactly when this registered classic recipe was first discovered.
func record_completed(dish: Dictionary) -> bool:
	var id: String = str(dish.get("recipe_id",""))
	if dish.get("kind","")!="dish" or not dish.get("recognized",false) or id=="" or Food.recipe_by_id(id).is_empty():
		return false
	var first := not has_recipe(id)
	var old: Dictionary = records.get(id,{"cooked":0,"best_points":0})
	records[id] = {"cooked":mini(2147483647,int(old.cooked)+1),"best_points":maxi(int(old.best_points),clampi(int(dish.get("points",0)),0,2147483647))}
	save_records()
	return first

func save_records() -> bool:
	if path=="": return true
	if read_only: return false
	if DirAccess.make_dir_recursive_absolute(path.get_base_dir())!=OK:
		last_error = "无法创建图鉴存档目录；本次记录暂存在内存。"
		return false
	var pending := path+".pending"
	var file := FileAccess.open(pending,FileAccess.WRITE)
	if file==null:
		last_error = "无法写入图鉴存档；本次记录暂存在内存。"
		return false
	file.store_string(JSON.stringify({"version":VERSION,"recipes":records},"\t"))
	file.flush()
	var ok := file.get_error()==OK
	file.close()
	if not ok or DirAccess.rename_absolute(pending,path)!=OK:
		DirAccess.remove_absolute(pending)
		last_error = "保存图鉴失败；原文件已保留，本次记录暂存在内存。"
		return false
	last_error = ""
	return true
