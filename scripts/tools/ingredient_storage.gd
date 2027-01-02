extends RefCounted
const Ingredient=preload("res://scripts/core/ingredient_resource.gd")
const Registry=preload("res://scripts/core/ingredient_registry.gd")

static func directory(path:String)->String:
	return path.get_base_dir().path_join("ingredients")

static func ingredient_path(path:String,id:String)->String:
	return directory(path).path_join(id+".tres")

# Include the registry and all independent files, even unregistered ones, in the
# external-edit check. Unregistered resources are never overwritten or deleted.
static func fingerprints(path:String)->Dictionary:
	var result:Dictionary={path:FileAccess.get_sha256(path)}
	if DirAccess.dir_exists_absolute(directory(path)):
		for file in DirAccess.get_files_at(directory(path)):
			if file.ends_with(".tres"):
				var full:String=directory(path).path_join(file)
				result[full]=FileAccess.get_sha256(full)
	return result

static func same_entry(entry:Resource,item:Dictionary,arrangements:Array)->bool:
	if entry==null or entry.arrangements!=arrangements:return false
	var previous:Dictionary=entry.metadata()
	for key in ["name","category","display_category"]:
		if previous[key]!=item[key]:return false
	var a:Texture2D=previous.image
	var b:Texture2D=item.get("image")
	return a==b or (a!=null and b!=null and not a.resource_path.is_empty() and a.resource_path==b.resource_path)

static func registry_text(path:String,ids:Array,redirects:Dictionary)->String:
	# IDs have already passed the manager's ASCII identifier validation.
	# Explicit external resource references let Godot package the entire catalog.
	var lines:Array[String]=["[gd_resource type=\"Resource\" format=3]","","[ext_resource type=\"Script\" path=\"res://scripts/core/ingredient_registry.gd\" id=\"registry\"]"]
	var refs:Array[String]=[]
	for id in ids:
		var ref:String="item_"+str(id)
		lines.append("[ext_resource type=\"Resource\" path="+JSON.stringify(ingredient_path(path,id))+" id="+JSON.stringify(ref)+"]")
		refs.append("ExtResource("+JSON.stringify(ref)+")")
	lines.append_array(["","[resource]","script = ExtResource(\"registry\")","entries = Array[Resource](["+ ", ".join(refs)+"])","id_redirects = "+JSON.stringify(redirects),""])
	return "\n".join(lines)

static func load_registry(path:String)->Resource:
	return ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE_DEEP)

static func validate_entries(registry:Resource,path:String)->String:
	var seen:Dictionary={}
	for entry in registry.entries:
		if not entry is Ingredient:return "无效或缺失的独立食材资源。"
		if seen.has(entry.id) or entry.resource_path!=ingredient_path(path,entry.id):
			return "食材资源 ID、路径重复或不匹配："+str(entry.id)
		seen[entry.id]=true
		for arrangement in entry.arrangements:
			if not arrangement is Array or arrangement.size()!=2:return "食材排列格式无效："+str(entry.id)
	return ""

static func cleanup(stage:String):
	for file in DirAccess.get_files_at(stage):
		DirAccess.remove_absolute(stage.path_join(file))
	DirAccess.remove_absolute(stage)

# Staging and backups are kept on the same filesystem. The registry is replaced
# last, with a rollback of modified/created/deleted files if any operation fails.
static func save(path:String,items:Dictionary,rows:Array,redirects:Dictionary,expected:Dictionary)->String:
	if fingerprints(path)!=expected:return "磁盘上的食材资源已被其他程序修改，请重新读取，未覆盖原文件。"
	var old:Resource=load_registry(path)
	if not old is Registry:return "无法读取食材注册资源。"
	var invalid:String=validate_entries(old,path)
	if not invalid.is_empty():return invalid
	var old_entries:Dictionary={}
	for entry in old.entries:old_entries[entry.id]=entry
	var grouped:Dictionary={}
	var ids:Array=[]
	for row in rows:
		if not grouped.has(row[0]):
			grouped[row[0]]=[]
			ids.append(row[0])
		grouped[row[0]].append([row[1],row[2]])
	for id in items:
		if not grouped.has(id):
			grouped[id]=[]
			ids.append(id)
	var stage:String=path.get_base_dir().path_join(".ingredient_transaction")
	if DirAccess.make_dir_absolute(stage)!=OK:return "存在未完成的保存事务或另一个管理器正在保存："+stage
	var changes:Dictionary={}
	var problem:String=""
	for id in ids:
		var target:String=ingredient_path(path,id)
		if old_entries.has(id) and same_entry(old_entries[id],items[id],grouped[id]):continue
		if not old_entries.has(id) and FileAccess.file_exists(target):
			problem="存在未注册的同名文件："+target
			break
		var item:Dictionary=items[id]
		var resource=Ingredient.new()
		resource.id=id
		resource.display_name=item.name
		resource.category=item.category
		resource.display_category=item.display_category
		resource.image=item.get("image")
		resource.arrangements=grouped[id]
		var temp:String=stage.path_join(id+".tres")
		if ResourceSaver.save(resource,temp)!=OK:
			problem="无法写入食材临时资源："+id
			break
		var verify:Resource=ResourceLoader.load(temp,"",ResourceLoader.CACHE_MODE_IGNORE)
		if not verify is Ingredient or verify.id!=id or not same_entry(verify,item,grouped[id]):
			problem="食材临时资源校验失败："+id
			break
		changes[target]=temp
	if problem.is_empty():
		for id in old_entries:
			if not items.has(id):changes[ingredient_path(path,id)]=""
		var new_registry:String=registry_text(path,ids,redirects)
		if new_registry!=FileAccess.get_file_as_string(path):
			var temp:String=stage.path_join("index.tmp.tres")
			var file:=FileAccess.open(temp,FileAccess.WRITE)
			if file==null:problem="无法写入食材注册资源。"
			else:
				file.store_string(new_registry)
				file.close()
				changes[path]=temp
	if problem.is_empty() and fingerprints(path)!=expected:problem="保存期间检测到外部修改，未覆盖原文件。"
	var backups:Dictionary={}
	if problem.is_empty():
		for target in changes:
			if FileAccess.file_exists(target):
				var backup:String=stage.path_join("backup."+str(backups.size())+".tres")
				if DirAccess.copy_absolute(target,backup)!=OK:
					problem="备份资源失败："+target
					break
				backups[target]=backup
	if problem.is_empty() and fingerprints(path)!=expected:problem="备份期间检测到外部修改，未覆盖原文件。"
	var applied:Array=[]
	if problem.is_empty():
		for target in changes:
			var temp:String=changes[target]
			var err:Error=DirAccess.remove_absolute(target) if temp.is_empty() else DirAccess.rename_absolute(temp,target)
			if err!=OK:
				problem="无法替换食材资源："+target
				break
			applied.append(target)
	if problem.is_empty():
		var verify:Resource=load_registry(path)
		if not verify is Registry or not validate_entries(verify,path).is_empty() or verify.id_redirects!=redirects or verify.entries.size()!=items.size():
			problem="保存后的注册资源校验失败。"
		else:
			for entry in verify.entries:
				if not items.has(entry.id) or not same_entry(entry,items[entry.id],grouped[entry.id]):
					problem="保存后的食材资源校验失败："+str(entry.id)
					break
	if not problem.is_empty():
		applied.reverse()
		for target in applied:
			var err:Error=DirAccess.rename_absolute(backups[target],target) if backups.has(target) else DirAccess.remove_absolute(target)
			if err!=OK:return problem+"；回滚未完成，备份保留于 "+stage
	cleanup(stage)
	return problem
