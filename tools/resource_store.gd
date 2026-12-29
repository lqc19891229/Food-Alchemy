@tool
extends RefCounted
## Serialize every record to a real external resource; prepare all files before publishing.
const Database = preload("res://scripts/data/game_database.gd")
const MANAGED_DIRS := ["ingredients","seasonings","recipes","cuisines"]

static func root_for(output: String) -> String:
	var parent := output.get_base_dir()
	return parent.get_base_dir() if parent.get_file()=="generated" else parent

static func load_index(output: String) -> Resource:
	if not FileAccess.file_exists(output): return null
	return ResourceLoader.load(output,"",ResourceLoader.CACHE_MODE_IGNORE_DEEP)

static func resource_path(root: String, entry: Resource, recipe: bool = false) -> String:
	var group := "cuisines" if entry is WokCuisineResource else "recipes" if recipe else ("seasonings" if entry.category=="spice" else "ingredients")
	return root.path_join(group).path_join(entry.id+".tres")

static func is_managed(path: String, root: String) -> bool:
	if path.get_extension()!="tres": return false
	for group in MANAGED_DIRS:
		if path.get_base_dir()==root.path_join(group): return true
	return false

static func link_errors(db: Resource, output: String) -> Array:
	var problems: Array = []
	var root := root_for(output)
	for entry in db.cuisine_entries:
		if entry==null or entry.resource_path!=resource_path(root,entry): problems.append("菜系不是独立 Resource")
	for entry in db.ingredient_entries:
		if entry==null:
			problems.append("索引含空食材"); continue
		if entry.resource_path!=resource_path(root,entry):
			problems.append("食材不是独立 Resource："+entry.id)
	for entry in db.recipe_entries:
		if entry==null:
			problems.append("索引含空菜谱"); continue
		if entry.resource_path!=resource_path(root,entry,true):
			problems.append("菜谱不是独立 Resource："+entry.id)
		for input in entry.inputs:
			if input==null or input.ingredient==null:
				problems.append("菜谱含空食材："+entry.id); continue
			var indexed: Resource = db.ingredient_by_id(input.ingredient.id)
			if indexed==null or indexed.resource_path!=input.ingredient.resource_path or indexed.resource_path!=resource_path(root,indexed):
				problems.append("菜谱没有引用索引中的食材 Resource："+entry.id)
		if entry.prerequisite!=null:
			var indexed: Resource = db.recipe_by_id(str(entry.prerequisite.get("id")))
			if indexed==null or indexed.resource_path!=entry.prerequisite.resource_path or indexed.resource_path!=resource_path(root,indexed,true):
				problems.append("菜谱没有引用索引中的前置 Resource："+entry.id)
	return problems

static func current_hash(path: String) -> String:
	return FileAccess.get_sha256(path) if FileAccess.file_exists(path) else ""

static func prepare(db: Resource, output: String, overwrite_resources: bool = false) -> Dictionary:
	var root := root_for(output)
	var stage := root.path_join(".wok_stage_%d"%Time.get_ticks_usec())
	var files: Dictionary = {}
	var expected: Dictionary = {output:current_hash(output)}
	var old_paths: Array = []
	var old: Resource
	# The previous schema had no independently stored entries.
	if FileAccess.file_exists(output) and FileAccess.get_file_as_string(output).contains("ingredient_entries ="):
		old = load_index(output)
		if old==null: return {"errors":["无法读取当前 Resource 索引，停止覆盖："+output]}
		if (old.mapped_signature!=old.mapped_digest() or not link_errors(old,output).is_empty()) and not overwrite_resources:
			return {"errors":["独立 Resource 已修改，不能直接覆盖。先执行「将 Resource 回写 CSV」，或明确选择以 CSV 覆盖。"]}
		for entry in old.ingredient_entries+old.recipe_entries+old.cuisine_entries:
			if entry!=null and is_managed(entry.resource_path,root):
				old_paths.append(entry.resource_path)
				expected[entry.resource_path] = current_hash(entry.resource_path)
		for entry in db.ingredient_entries:
			var previous: Resource = old.ingredient_by_id(entry.id)
			if previous!=null: entry.icon = previous.icon
		for entry in db.recipe_entries:
			var previous: Resource = old.recipe_by_id(entry.id)
			if previous!=null: entry.icon = previous.icon
	var paths: Array = []
	var records: Array = []
	for entry in db.cuisine_entries:
		records.append({"entry":entry,"path":resource_path(root,entry),"previous":old.cuisine_by_id(entry.id) if old!=null else null,"kind":"cuisine"})
	for entry in db.ingredient_entries:
		records.append({"entry":entry,"path":resource_path(root,entry),"previous":old.ingredient_by_id(entry.id) if old!=null else null,"kind":"ingredient"})
	# A prerequisite must be external before its dependent is saved.
	for entry in db.recipe_entries:
		if entry.prerequisite==null: records.append({"entry":entry,"path":resource_path(root,entry,true),"previous":old.recipe_by_id(entry.id) if old!=null else null,"kind":"recipe"})
	for entry in db.recipe_entries:
		if entry.prerequisite!=null: records.append({"entry":entry,"path":resource_path(root,entry,true),"previous":old.recipe_by_id(entry.id) if old!=null else null,"kind":"recipe"})
	records.append({"entry":db,"path":output,"previous":old,"kind":"index"})
	for record in records:
		var path: String = record.path
		if paths.has(path): return {"errors":["重复 Resource 路径 "+path]}
		paths.append(path)
		if path!=output and FileAccess.file_exists(path) and not old_paths.has(path):
			return {"errors":["未在现有索引注册的 Resource 文件已存在，停止覆盖："+path]}
		expected[path] = current_hash(path)
		var staged := stage.path_join(path.trim_prefix(root+"/"))
		var status := DirAccess.make_dir_recursive_absolute(staged.get_base_dir())
		if status!=OK:
			remove_tree(stage)
			return {"errors":["无法创建资源暂存目录："+staged]}
		status = ResourceSaver.save(record.entry,staged,ResourceSaver.FLAG_CHANGE_PATH)
		if status!=OK:
			remove_tree(stage)
			return {"errors":["生成资源失败（%d）：%s"%[status,path]]}
		record.entry.take_over_path(staged)
		var content := FileAccess.get_file_as_string(staged)
		# Godot's resource saver emits real ext_resource links. Rewrite only
		# their temporary path prefix, keeping script/image paths unchanged.
		var lines := content.split("\n")
		var uid_pattern := RegEx.new()
		uid_pattern.compile(' uid="uid://[^"]+"')
		for i in range(lines.size()):
			if lines[i].begins_with("[ext_resource ") and lines[i].contains('path="'+stage+"/"):
				lines[i] = uid_pattern.sub(lines[i].replace('path="'+stage+"/",'path="'+root+"/"),"")
		var serialized := "\n".join(lines)
		if serialized.contains('path="'+stage+"/"):
			remove_tree(stage)
			return {"errors":["资源含未解析的暂存路径："+path]}
		var previous: Resource = record.previous
		if previous!=null and previous.resource_path==path and FileAccess.file_exists(path) and _unchanged_record(previous,record.entry,record.kind,root):
			files[path] = FileAccess.get_file_as_bytes(path)
		else:
			var old_path := previous.resource_path if previous!=null else path
			serialized = _preserve_uid(serialized,old_path)
			files[path] = serialized.to_utf8_buffer()
	remove_tree(stage)
	var removed: Array = []
	for path in old_paths:
		if not paths.has(path): removed.append(path)
	return {"errors":[],"files":files,"remove":removed,"expected":expected}

static func _unchanged_record(previous: Resource, next: Resource, kind: String, root: String) -> bool:
	if kind=="cuisine": return previous.as_cuisine()==next.as_cuisine()
	if kind=="ingredient":
		return previous.as_catalog_entry()==next.as_catalog_entry() and previous.in_supply==next.in_supply and previous.flavor_prefix==next.flavor_prefix
	if kind=="recipe":
		if previous.as_recipe()!=next.as_recipe() or previous.inputs.size()!=next.inputs.size(): return false
		for i in range(next.inputs.size()):
			if previous.inputs[i]==null or previous.inputs[i].ingredient==null or previous.inputs[i].ingredient.resource_path!=resource_path(root,next.inputs[i].ingredient): return false
		if next.prerequisite!=null and (previous.prerequisite==null or previous.prerequisite.resource_path!=resource_path(root,next.prerequisite,true)): return false
		return true
	# Keep the index byte-identical only when references and source hashes agree.
	if previous.mapped_signature!=next.mapped_signature or previous.source_hashes!=next.source_hashes: return false
	for i in range(next.ingredient_entries.size()):
		if i>=previous.ingredient_entries.size() or previous.ingredient_entries[i].resource_path!=resource_path(root,next.ingredient_entries[i]): return false
	for i in range(next.recipe_entries.size()):
		if i>=previous.recipe_entries.size() or previous.recipe_entries[i].resource_path!=resource_path(root,next.recipe_entries[i],true): return false
	for i in range(next.cuisine_entries.size()):
		if i>=previous.cuisine_entries.size() or previous.cuisine_entries[i].resource_path!=resource_path(root,next.cuisine_entries[i]): return false
	return previous.cuisine_entries.size()==next.cuisine_entries.size() and previous.ingredient_entries.size()==next.ingredient_entries.size() and previous.recipe_entries.size()==next.recipe_entries.size()

static func _preserve_uid(text: String, old_path: String) -> String:
	if not FileAccess.file_exists(old_path): return text
	var previous_header := FileAccess.get_file_as_string(old_path).get_slice("\n",0)
	var uid_pattern := RegEx.new()
	uid_pattern.compile(' uid="uid://[^"]+"')
	var old_uid := uid_pattern.search(previous_header)
	if old_uid==null: return text
	var end := text.find("\n")
	if end<0: return text
	var header := uid_pattern.sub(text.substr(0,end),"")
	header = header.trim_suffix("]")+old_uid.get_string()+"]"
	return header+text.substr(end)

static func commit(plan: Dictionary) -> Dictionary:
	if not plan.errors.is_empty(): return plan
	var files: Dictionary = plan.files
	var removed: Array = plan.remove
	var expected: Dictionary = plan.expected
	var original: Dictionary = {}
	var pending: Dictionary = {}
	var suffix := ".wok_pending_%d.tmp"%Time.get_ticks_usec()
	# Check every target and prepare replacement bytes before changing any.
	for path in expected:
		if current_hash(path)!=expected[path]:
			return {"errors":["保存期间文件被外部修改："+path]}
	for path in files:
		var status := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
		if status!=OK:
			_cleanup(pending)
			return {"errors":["无法创建目录："+path.get_base_dir()]}
		original[path] = FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else null
		# Avoid rewriting byte-identical files.
		if original[path]!=null and original[path]==files[path]: continue
		var temp: String = path+suffix
		pending[path] = temp
		if not write_bytes(temp,files[path]):
			_cleanup(pending)
			return {"errors":["无法写入暂存文件："+temp]}
	for path in removed:
		original[path] = FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else null
	for path in expected:
		if current_hash(path)!=expected[path]:
			_cleanup(pending)
			return {"errors":["保存期间文件被外部修改："+path]}
	var changed: Array = []
	for path in pending:
		if DirAccess.rename_absolute(pending[path],path)!=OK:
			var rollback := _rollback(changed,original,suffix)
			_cleanup(pending)
			return {"errors":["替换文件失败："+path+rollback]}
		changed.append(path)
	for path in removed:
		if FileAccess.file_exists(path):
			if DirAccess.remove_absolute(path)!=OK:
				var rollback := _rollback(changed,original,suffix)
				_cleanup(pending)
				return {"errors":["删除旧资源失败："+path+rollback]}
			changed.append(path)
	return {"errors":[]}

static func write_bytes(path: String, bytes: PackedByteArray) -> bool:
	var file := FileAccess.open(path,FileAccess.WRITE)
	if file==null: return false
	file.store_buffer(bytes)
	file.flush()
	var ok := file.get_error()==OK
	file.close()
	return ok

static func _cleanup(pending: Dictionary) -> void:
	for path in pending.values():
		if FileAccess.file_exists(path): DirAccess.remove_absolute(path)

static func _rollback(changed: Array, original: Dictionary, suffix: String) -> String:
	var failures: Array = []
	changed.reverse()
	for path in changed:
		if original[path]==null:
			if DirAccess.remove_absolute(path)!=OK: failures.append(path)
		else:
			var temp: String = path+suffix+".restore"
			if not write_bytes(temp,original[path]) or DirAccess.rename_absolute(temp,path)!=OK: failures.append(path)
	return "；已恢复旧版本" if failures.is_empty() else "；恢复失败，请用版本控制恢复："+", ".join(failures)

static func remove_tree(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir==null: return
	for file in dir.get_files():
		DirAccess.remove_absolute(path.path_join(file))
	for child in dir.get_directories():
		remove_tree(path.path_join(child))
	DirAccess.remove_absolute(path)
