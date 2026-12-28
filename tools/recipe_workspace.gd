@tool
extends RefCounted
## Editable CSV document. Keeps the header and extra columns; writes only after validation.
const Importer = preload("res://tools/data_importer.gd")
var folder := Importer.TABLE_DIR
var output := Importer.OUTPUT
var headers: Array = []
var rows: Array = []
var baseline_hashes: Dictionary = {}
var db: Resource
var load_errors: Array = []

func load_document(source_folder: String = Importer.TABLE_DIR, resource_path: String = Importer.OUTPUT) -> bool:
	folder = source_folder
	output = resource_path
	var result := Importer.new().compile(folder)
	load_errors = result.errors
	if not load_errors.is_empty(): return false
	var file := FileAccess.open(folder.path_join("recipes.csv"),FileAccess.READ)
	if file==null:
		load_errors = ["无法打开 recipes.csv"]
		return false
	var source_headers := Array(file.get_csv_line())
	if not source_headers.is_empty(): source_headers[0] = source_headers[0].trim_prefix("\ufeff")
	for i in range(source_headers.size()): source_headers[i] = source_headers[i].strip_edges()
	var source_rows: Array = []
	while file.get_position()<file.get_length():
		var cells := file.get_csv_line()
		var nonempty := false
		for cell in cells:
			if cell.strip_edges()!="": nonempty = true
		if not nonempty: continue
		var row: Dictionary = {}
		for i in range(source_headers.size()): row[source_headers[i]] = cells[i] if i<cells.size() else ""
		# Stable IDs are normalized by the compiler.
		row.id = row.id.strip_edges()
		source_rows.append(row)
	headers = source_headers
	rows = source_rows
	db = result.data
	baseline_hashes = db.source_hashes.duplicate()
	return true

func blank_row(id: String) -> Dictionary:
	var row: Dictionary = {}
	for field in headers: row[field] = ""
	row.merge({"id":id,"name":"新菜谱","station":"wok","bonus_base":"8","bonus_per_spice":"4","bonus_per_extra_heat":"6"},true)
	return row

func unique_id(base: String) -> String:
	var result := base
	var i := 2
	var ids: Array = []
	for row in rows: ids.append(str(row.id).strip_edges())
	while ids.has(result):
		result = base+"_"+str(i)
		i += 1
	return result

func validate() -> Dictionary:
	return Importer.new().compile(folder,rows)

func external_changes() -> Array:
	var changed: Array = []
	for file in baseline_hashes:
		if FileAccess.get_sha256(folder.path_join(file))!=baseline_hashes[file]: changed.append(file)
	return changed

func save() -> Dictionary:
	var changed := external_changes()
	if not changed.is_empty(): return {"errors":["外部表格已发生修改，请先重新载入后再编辑："+", ".join(changed)]}
	var result := validate()
	if not result.errors.is_empty(): return result
	var target := folder.path_join("recipes.csv")
	var pending_csv := folder.path_join(".recipes_pending_%d.csv" % Time.get_ticks_usec())
	var pending_resource := output.get_base_dir().path_join(".recipe_pending_%d.tres" % Time.get_ticks_usec())
	var previous := FileAccess.get_file_as_bytes(target)
	var f := FileAccess.open(pending_csv,FileAccess.WRITE)
	if f==null: return {"errors":["无法写入临时菜谱表，请检查权限"]}
	f.store_string("\ufeff")
	f.store_csv_line(PackedStringArray(headers))
	for row in rows:
		var cells := PackedStringArray()
		for field in headers: cells.append(str(row.get(field,"")))
		f.store_csv_line(cells)
	f.flush()
	var write_status := f.get_error()
	f.close()
	if write_status!=OK:
		DirAccess.remove_absolute(pending_csv)
		return {"errors":["临时菜谱表写入失败"]}
	result.data.source_hashes["recipes.csv"] = FileAccess.get_sha256(pending_csv)
	var status := ResourceSaver.save(result.data,pending_resource)
	if status!=OK:
		DirAccess.remove_absolute(pending_csv)
		DirAccess.remove_absolute(pending_resource)
		return {"errors":["生成临时资源失败（%d），原数据未修改" % status]}
	changed = external_changes()
	if not changed.is_empty():
		DirAccess.remove_absolute(pending_csv); DirAccess.remove_absolute(pending_resource)
		return {"errors":["保存期间外部表格发生修改，已取消保存："+", ".join(changed)]}
	status = DirAccess.rename_absolute(pending_csv,target)
	if status!=OK:
		DirAccess.remove_absolute(pending_csv); DirAccess.remove_absolute(pending_resource)
		return {"errors":["替换 CSV 失败（%d），请关闭占用表格的软件" % status]}
	status = DirAccess.rename_absolute(pending_resource,output)
	if status!=OK:
		# The old resource is untouched if rename fails; restore the old CSV.
		DirAccess.remove_absolute(pending_resource)
		var restore := FileAccess.open(pending_csv,FileAccess.WRITE)
		if restore!=null:
			restore.store_buffer(previous)
			restore.close()
			if DirAccess.rename_absolute(pending_csv,target)==OK: return {"errors":["替换资源失败（%d），已恢复原 CSV" % status]}
		return {"errors":["替换资源失败且 CSV 恢复失败，请使用版本控制恢复："+target]}
	db = result.data
	baseline_hashes = db.source_hashes.duplicate()
	return result
