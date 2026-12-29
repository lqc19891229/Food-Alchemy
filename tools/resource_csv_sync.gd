@tool
extends RefCounted
## Inspector -> CSV. Preserve unmapped columns, reject conflicting external edits,
## validate a complete temporary set before committing CSV and Resource files.
const Store = preload("res://tools/resource_store.gd")
const Importer = preload("res://tools/data_importer.gd")
const Recipe = preload("res://scripts/data/recipe_resource.gd")
const TABLES := ["cuisines.csv","ingredients.csv","ingredient_cuts.csv","cut_forms.csv","recipes.csv","equipment.csv","guests.csv","balance.csv"]

static func export_tables(folder: String = Importer.TABLE_DIR, output: String = Importer.OUTPUT) -> Dictionary:
	var current := Store.load_index(output)
	if current==null or current.schema_version!=3:
		return {"errors":["尚未生成独立 Resource，请先导入 CSV。"]}
	for file in TABLES:
		if not current.source_hashes.has(file) or Store.current_hash(folder.path_join(file))!=current.source_hashes[file]:
			return {"errors":["CSV 已被外部修改，不能回写覆盖："+file+"。请先处理冲突。"]}
	var rows := _rows(current)
	if not rows.errors.is_empty(): return rows
	var stage := folder.path_join(".wok_export_%d"%Time.get_ticks_usec())
	if DirAccess.make_dir_recursive_absolute(stage)!=OK: return {"errors":["无法创建 CSV 校验目录"]}
	var changed_files: Dictionary = {}
	for file in TABLES:
		var source := folder.path_join(file)
		var target := stage.path_join(file)
		if rows.tables.has(file):
			var result := _write_table(source,target,rows.tables[file],["ingredient_id","shape_id"] if file=="ingredient_cuts.csv" else ["id"])
			if not result.errors.is_empty():
				Store.remove_tree(stage)
				return result
			changed_files[source] = FileAccess.get_file_as_bytes(target)
		elif DirAccess.copy_absolute(source,target)!=OK:
			Store.remove_tree(stage)
			return {"errors":["无法复制 CSV 校验表："+file]}
	var compiled := Importer.new().compile(stage)
	Store.remove_tree(stage)
	if not compiled.errors.is_empty(): return compiled
	# Only the three requested tables are Inspector-editable. Other index
	# fields continue to be owned by their CSV tables.
	for field in ["cut_forms","equipment","guest_templates","balance"]:
		if current.get(field)!=compiled.data.get(field):
			return {"errors":["索引中的 "+field+" 与 CSV 冲突；该数据请通过表格管理。"]}
	var plan := Store.prepare(compiled.data,output,true)
	if not plan.errors.is_empty(): return plan
	for path in changed_files: plan.files[path] = changed_files[path]
	for file in TABLES: plan.expected[folder.path_join(file)] = current.source_hashes[file]
	var saved := Store.commit(plan)
	if not saved.errors.is_empty(): return saved
	return {"errors":[],"data":Store.load_index(output)}

static func _rows(db: Resource) -> Dictionary:
	var cuisines: Array = []
	var ingredients: Array = []
	var cuts: Array = []
	var recipes: Array = []
	var problems: Array = []
	for entry in db.cuisine_entries:
		if entry==null: problems.append("索引含空菜系 Resource"); continue
		cuisines.append(entry.as_cuisine())
	var ids: Dictionary = {}
	var recipe_ids: Dictionary = {}
	for entry in db.ingredient_entries:
		if entry==null:
			problems.append("索引含空食材 Resource"); continue
		if ids.has(entry.id): problems.append("重复食材 Resource ID："+entry.id)
		ids[entry.id] = entry
		ingredients.append({"id":entry.id,"name":entry.display_name,"category":entry.category,"tags":"|".join(entry.tags),"color":"#"+entry.color.to_html(false),"flavor_prefix":entry.flavor_prefix,"in_supply":"1" if entry.in_supply else "0","cuisine_id":entry.cuisine_id})
		for cut in entry.cuts:
			if cut==null:
				problems.append(entry.id+" 含空切法"); continue
			cuts.append({"ingredient_id":entry.id,"shape_id":cut.shape_id,"display_name":cut.display_name})
	for entry in db.recipe_entries:
		if entry==null:
			problems.append("索引含空菜谱 Resource"); continue
		if recipe_ids.has(entry.id): problems.append("重复菜谱 Resource ID："+entry.id)
		recipe_ids[entry.id] = entry
	for entry in db.recipe_entries:
		if entry==null: continue
		var prior := ""
		if entry.prerequisite!=null:
			if not entry.prerequisite is Recipe:
				problems.append(entry.id+" 前置资源不是菜谱")
			else:
				prior = entry.prerequisite.id
				if not recipe_ids.has(prior) or recipe_ids[prior].resource_path!=entry.prerequisite.resource_path:
					problems.append(entry.id+" 前置菜谱未在索引中注册")
		var row := {"id":entry.id,"name":entry.display_name,"station":entry.station,"prerequisite_recipe":prior,"bonus_base":str(entry.bonus_base),"bonus_per_spice":str(entry.bonus_per_spice),"bonus_per_extra_heat":str(entry.bonus_per_extra_heat),"notes":entry.notes,"cuisine_id":entry.cuisine_id}
		if entry.inputs.size()>4: problems.append(entry.id+" 超过四张新增卡位")
		for i in range(entry.inputs.size()):
			var input: Resource = entry.inputs[i]
			if input==null or input.ingredient==null:
				problems.append(entry.id+" 含空食材 Resource"); continue
			var key: String = input.ingredient.id
			if not ids.has(key) or ids[key].resource_path!=input.ingredient.resource_path:
				problems.append(entry.id+" 引用未注册食材："+key)
			row["ingredient_%d"%(i+1)] = key
			row["shape_%d"%(i+1)] = input.shape_id
		recipes.append(row)
	return {"errors":problems,"tables":{"cuisines.csv":cuisines,"ingredients.csv":ingredients,"ingredient_cuts.csv":cuts,"recipes.csv":recipes}}

static func _key(row: Dictionary, key_fields: Array) -> String:
	var pieces: Array = []
	for field in key_fields: pieces.append(str(row.get(field,"")).strip_edges())
	return "|".join(pieces)

static func _write_table(source: String, target: String, rows: Array, key_fields: Array) -> Dictionary:
	var f := FileAccess.open(source,FileAccess.READ)
	if f==null: return {"errors":["无法读取："+source]}
	var header := f.get_csv_line()
	if header.size()>0: header[0] = header[0].trim_prefix("\ufeff")
	for i in range(header.size()): header[i] = header[i].strip_edges()
	var old_rows: Dictionary = {}
	while f.get_position()<f.get_length():
		var cells := f.get_csv_line()
		var row: Dictionary = {}
		for i in range(header.size()): row[header[i]] = cells[i] if i<cells.size() else ""
		old_rows[_key(row,key_fields)] = row
	f.close()
	f = FileAccess.open(target,FileAccess.WRITE)
	if f==null: return {"errors":["无法生成："+target]}
	f.store_string("\ufeff")
	f.store_csv_line(header)
	for row in rows:
		var prior: Dictionary = old_rows.get(_key(row,key_fields),{})
		var cells := PackedStringArray()
		for field in header:
			# Known positional fields absent from a shorter ingredient list are empty.
			if field in ["ingredient_1","ingredient_2","ingredient_3","ingredient_4","shape_1","shape_2","shape_3","shape_4"]:
				cells.append(str(row.get(field,"")))
			else:
				cells.append(str(row.get(field,prior.get(field,""))))
		f.store_csv_line(cells)
	f.flush()
	var ok := f.get_error()==OK
	f.close()
	return {"errors":[] if ok else ["写入 CSV 失败："+target]}
