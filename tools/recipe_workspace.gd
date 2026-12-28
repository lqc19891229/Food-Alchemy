@tool
extends RefCounted
## Editable CSV document. Keeps the header and extra columns; writes only after validation.
const Importer = preload("res://tools/data_importer.gd")
const Store = preload("res://tools/resource_store.gd")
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
	var current := Store.load_index(output)
	if current!=null and current.mapped_signature!="" and current.mapped_signature!=current.mapped_digest():
		load_errors.append("独立 Resource 有未同步的修改，请先执行「将 Resource 回写 CSV」。")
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
	var bytes := FileAccess.get_file_as_bytes(pending_csv)
	DirAccess.remove_absolute(pending_csv)
	var plan := Store.prepare(result.data,output)
	if not plan.errors.is_empty(): return plan
	plan.files[target] = bytes
	for file in baseline_hashes:
		plan.expected[folder.path_join(file)] = baseline_hashes[file]
	var saved := Store.commit(plan)
	if not saved.errors.is_empty(): return saved
	db = Store.load_index(output)
	baseline_hashes = db.source_hashes.duplicate()
	result.data = db
	return result
