extends RefCounted
const Position=preload("res://scripts/v27/position_data.gd")
const Catalog=preload("res://scripts/v17/culinary_data.gd")
const TableResource=preload("res://scripts/v27/recipe_table_resource.gd")
const R=preload("res://scripts/v20/refinement_data.gd")
const SOURCE=Position.TABLE_PATH
var rows:Array=[]
var baseline:Array=[]
var source_path:String=SOURCE
var source_hash:String=""
var last_error:String=""
var undo_stack:Array=[]
var redo_stack:Array=[]

func catalog()->Dictionary:
	var all:Dictionary=Catalog.CATALOG.duplicate()
	all.merge(Catalog.EXTRA_CATALOG)
	return all

func open(path:String=SOURCE)->bool:
	var resource=ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE)
	if not resource is TableResource:
		last_error="不能读取配方资源："+path
		return false
	source_path=path
	source_hash=FileAccess.get_sha256(path)
	rows=resource.recipes.duplicate(true)
	baseline=rows.duplicate(true)
	undo_stack.clear()
	redo_stack.clear()
	last_error=""
	return true

func dirty()->bool:return rows!=baseline
func remember():
	undo_stack.append(rows.duplicate(true))
	if undo_stack.size()>40:undo_stack.pop_front()
	redo_stack.clear()
func undo()->bool:
	if undo_stack.is_empty():return false
	redo_stack.append(rows.duplicate(true))
	rows=undo_stack.pop_back()
	return true
func redo()->bool:
	if redo_stack.is_empty():return false
	undo_stack.append(rows.duplicate(true))
	rows=redo_stack.pop_back()
	return true
func index_for(id:String)->int:
	for i in range(rows.size()):
		if rows[i][0]==id:return i
	return -1
func get_row(id:String)->Array:
	var i:int=index_for(id)
	return rows[i].duplicate() if i>=0 else []
func pattern_valid(pattern:String)->bool:
	if pattern.length()!=7 or pattern=="-------":return false
	for c in pattern:
		if not Position.CODES.has(c):return false
	return true
func level(pattern:String)->int:return pattern.rstrip("-").length()
func matches(pattern:String)->Array:
	return rows.filter(func(row):return row[1]==pattern)
func same_materials(pattern:String)->Array:
	if not pattern_valid(pattern):return []
	var result:Array=[]
	for row in rows:
		var same:bool=true
		for c in Position.CODES:
			if str(row[1]).count(c)!=pattern.count(c):same=false
		if same:result.append(row)
	return result
func update(id:String,pattern:String,usage:String)->bool:
	var i:int=index_for(id)
	if i<0 or (not pattern_valid(pattern) and pattern!="-------"):return false
	var changed:Array=[id,pattern,usage.strip_edges()]
	if rows[i]==changed:return true
	remember()
	rows[i]=changed
	return true
func swap_patterns(first:String,second:String)->bool:
	var a:int=index_for(first)
	var b:int=index_for(second)
	if a<0 or b<0 or a==b:return false
	remember()
	var key:String=rows[a][1]
	rows[a][1]=rows[b][1]
	rows[b][1]=key
	return true
func filter_rows(query:String,required:Array,stage:int)->Array:
	var result:Array=[]
	var q:String=query.strip_edges().to_lower()
	for row in rows:
		var id:String=row[0]
		var key:String=row[1]
		if stage>0 and level(key)!=stage:continue
		if not q.is_empty() and not (id+" "+R.label(id)+" "+key+" "+str(row[2])).to_lower().contains(q):continue
		var includes:bool=true
		for c in Position.CODES:
			if c!="-" and key.count(c)<required.count(c):includes=false
		if includes:result.append(row)
	result.sort_custom(func(a,b):return level(a[1])<level(b[1]) or (level(a[1])==level(b[1]) and str(a[0])<str(b[0])))
	return result

## Structural errors block saving. Game balance and progression risks are advisory,
## but require explicit confirmation before saving. Expected late alternatives are notes.
func validate()->Dictionary:
	var errors:Array[String]=[]
	var warnings:Array[String]=[]
	var notes:Array[String]=[]
	var counts:Array=[0,0,0,0,0,0,0]
	var known:Dictionary=catalog()
	var ids:Dictionary={}
	var keys:Dictionary={}
	var levels:Dictionary={}
	for row in rows:
		if not row is Array or row.size()!=3 or not row[0] is String or not row[1] is String or not row[2] is String:
			errors.append("配方行格式无效。")
			continue
		var id:String=row[0]
		var pattern:String=row[1]
		if not known.has(id):errors.append("未知食材 ID："+id)
		if ids.has(id):errors.append("重复食材："+R.label(id))
		ids[id]=true
		if not pattern_valid(pattern):
			errors.append(R.label(id)+"：必须是七格有效物质，且至少一格非空。")
			continue
		if keys.has(pattern):errors.append("排列冲突："+R.label(id)+" / "+R.label(keys[pattern])+"（"+pattern+"）")
		keys[pattern]=id
		var lv:int=level(pattern)
		counts[lv-1]+=1
		levels[id]=lv
	for id in known:
		if not ids.has(id):errors.append("缺少食材："+R.label(id))
	for i in range(6):
		if counts[i]<Position.TARGETS[i]:warnings.append("Lv.%d 仅有 %d 条配方，升级需要 %d 条。"%[i+1,counts[i],Position.TARGETS[i]])
	for a in R.archives()+Position.training_archives():
		var gate:int=Position.order_level(a.id)
		var viable:int=0
		var min_level:int=8
		for v in a.variants:
			var required:int=1
			for id in v.food+v.season:
				# The base role or any explicitly permitted replacement can satisfy it.
				var material_level:int=int(levels.get(id,8))
				for substitute in v.get("substitutions",{}).get(id,[]):
					material_level=mini(material_level,int(levels.get(substitute,8)))
				required=maxi(required,material_level)
			min_level=mini(min_level,required)
			if required<=gate:viable+=1
		if viable==0:warnings.append(a.name+"：委托 Lv.%d 开放，但最早配方需 Lv.%d。"%[gate,min_level])
		elif viable<a.variants.size():notes.append(a.name+"：%d/%d 条路线在 Lv.%d 可用，其余更晚。"%[viable,a.variants.size(),gate])
	return {"ok":errors.is_empty(),"errors":errors,"warnings":warnings,"notes":notes,"counts":counts}

func save(accept_warnings:bool=false)->bool:
	last_error=""
	var check:Dictionary=validate()
	if not check.ok:
		last_error=check.errors[0]
		return false
	if not check.warnings.is_empty() and not accept_warnings:
		last_error="存在游戏进度警告，请确认后保存。未修改原文件。"
		return false
	if not FileAccess.file_exists(source_path) or FileAccess.get_sha256(source_path)!=source_hash:
		last_error="磁盘上的配方已被其他程序修改，请重新读取，未覆盖原文件。"
		return false
	if source_path.begins_with("res://") and not OS.has_feature("editor"):
		last_error="请在 Godot 编辑器中运行管理器，导出游戏不允许改写项目配方。"
		return false
	var resource=TableResource.new()
	resource.recipes=rows.duplicate(true)
	# Write a sibling temp resource first. The original remains intact on write errors.
	var target:String=ProjectSettings.globalize_path(source_path)
	var temp:String=target.get_basename()+".tmp.tres"
	var err:Error=ResourceSaver.save(resource,temp)
	if err!=OK:
		last_error="写入临时资源失败："+error_string(err)
		return false
	var verify=ResourceLoader.load(temp,"",ResourceLoader.CACHE_MODE_IGNORE)
	if not verify is TableResource or verify.recipes!=rows:
		DirAccess.remove_absolute(temp)
		last_error="写入校验失败，原配方未修改。"
		return false
	if FileAccess.get_sha256(source_path)!=source_hash:
		DirAccess.remove_absolute(temp)
		last_error="保存期间检测到外部修改，原配方未覆盖。"
		return false
	err=DirAccess.rename_absolute(temp,target)
	if err!=OK:
		DirAccess.remove_absolute(temp)
		last_error="替换配方资源失败："+error_string(err)
		return false
	source_hash=FileAccess.get_sha256(source_path)
	baseline=rows.duplicate(true)
	if source_path==SOURCE:Position.RECIPES=rows.duplicate(true)
	return true
