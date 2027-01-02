extends RefCounted
const Position=preload("res://scripts/research/position_data.gd")
const Catalog=preload("res://scripts/core/culinary_data.gd")
const TableResource=preload("res://scripts/core/recipe_table_resource.gd")
const R=preload("res://scripts/cooking/refinement_data.gd")
const Registry=preload("res://scripts/core/ingredient_registry.gd")
const Storage=preload("res://scripts/tools/ingredient_storage.gd")
const Excel=preload("res://scripts/tools/ingredient_excel.gd")
const SOURCE=Position.TABLE_PATH
const IMAGE_SIZE:int=128
const LEGACY_IMAGE_SIZE:int=126
const IMAGE_DIRECTORY="res://assets/ingredients/"
var rows:Array=[]
var baseline:Array=[]
var ingredients:Dictionary={}
var baseline_ingredients:Dictionary={}
var id_redirects:Dictionary={}
var baseline_redirects:Dictionary={}
var source_path:String=SOURCE
var source_hash:String=""
var registry_path:String=""
var source_fingerprints:Dictionary={}
var last_error:String=""
var undo_stack:Array=[]
var redo_stack:Array=[]

func catalog()->Dictionary:return ingredients
func item_label(id:String)->String:return str(ingredients.get(id,{}).get("name",R.label(id)))
func valid_id(id:String)->bool:
	if id.is_empty() or not id[0] in "abcdefghijklmnopqrstuvwxyz" or R.ALIASES.has(id):return false
	for c in id:
		if not c in "abcdefghijklmnopqrstuvwxyz0123456789_":return false
	return true
func items_snapshot()->Dictionary:return {"rows":rows.duplicate(true),"ingredients":ingredients.duplicate(true),"redirects":id_redirects.duplicate(true)}
func restore_snapshot(state:Dictionary):
	rows=state.rows
	ingredients=state.ingredients
	id_redirects=state.redirects
func create_ingredient(id:String,name:String,category:String,display:String, image:Texture2D=null)->bool:
	if not valid_id(id) or ingredients.has(id) or id_redirects.has(id) or name.strip_edges().is_empty() or category not in Catalog.CATEGORIES.slice(1) or display not in R.CATEGORIES.slice(1):return false
	remember()
	ingredients[id]={"name":name.strip_edges(),"category":category,"display_category":display,"image":image}
	return true
func update_ingredient(id:String,name:String,category:String,display:String,image:Texture2D=null,new_id:String="")->bool:
	if new_id.is_empty():new_id=id
	if not ingredients.has(id) or not valid_id(new_id) or name.strip_edges().is_empty() or category not in Catalog.CATEGORIES.slice(1) or display not in R.CATEGORIES.slice(1):return false
	if new_id!=id and (ingredients.has(new_id) or (id_redirects.has(new_id) and id_redirects[new_id]!=id)):return false
	var item:Dictionary={"name":name.strip_edges(),"category":category,"display_category":display,"image":image}
	if new_id==id and ingredients[id]==item:return true
	remember()
	if new_id!=id:
		ingredients.erase(id)
		for row in rows:
			if row[0]==id:row[0]=new_id
		for old in id_redirects.keys():
			if id_redirects[old]==id:id_redirects[old]=new_id
		id_redirects.erase(new_id)
		id_redirects[id]=new_id
	ingredients[new_id]=item
	return true

# One edit transaction for attributes and the selected synthesis arrangement.
func apply_ingredient(id:String,new_id:String,name:String,category:String,display:String,image:Texture2D,pattern:String,usage:String,slot:int=0,creating:bool=false)->bool:
	if new_id.is_empty() or (pattern!="-------" and not pattern_valid(pattern)):return false
	var before:Dictionary=items_snapshot()
	var undos:Array=undo_stack.duplicate()
	var redos:Array=redo_stack.duplicate()
	if creating:
		if not create_ingredient(new_id,name,category,display,image):return false
	elif not update_ingredient(id,name,category,display,image,new_id):return false
	var i:int=index_for(new_id,slot)
	if i<0:rows.append([new_id,pattern,usage.strip_edges()])
	else:rows[i]=[new_id,pattern,usage.strip_edges()]
	undo_stack=undos
	redo_stack=redos
	if items_snapshot()!=before:
		undo_stack.append(before)
		if undo_stack.size()>40:undo_stack.pop_front()
		redo_stack.clear()
	return true

func original_id(id:String)->String:
	if Position.default_ingredients().has(id):return id
	for old in id_redirects:
		if id_redirects[old]==id and Position.default_ingredients().has(old):return old
	return id
func archives()->Array:
	return Position.remap_archives(Position.source_archives(),id_redirects)
func delete_ingredient(id:String)->bool:
	if not ingredients.has(id):return false
	remember()
	ingredients.erase(id)
	rows=rows.filter(func(r):return r[0]!=id)
	return true
func recipe_indices(id:String)->Array:
	var out:Array=[]
	for i in range(rows.size()):
		if rows[i][0]==id:out.append(i)
	return out
func new_recipe(id:String,pattern:String="-------",usage:String="")->bool:
	if not ingredients.has(id) or (pattern!="-------" and not pattern_valid(pattern)):return false
	remember()
	rows.append([id,pattern,usage])
	return true
func delete_recipe(id:String,slot:int=0)->bool:
	var i:int=index_for(id,slot)
	if i<0:return false
	remember()
	rows.remove_at(i)
	return true
func references(id:String)->Array:
	var out:Array=[]
	for a in archives():
		for v in a.variants:
			var found:bool=id in v.food+v.season+v.optional
			for replacements in v.get("substitutions",{}).values():
				if id in replacements:found=true
			if found:
				out.append(a.name)
				break
	return out
func open(path:String=SOURCE)->bool:
	var initial_fingerprints:Dictionary=Storage.fingerprints(path) if path.get_file()=="ingredient_registry.tres" else {}
	if not initial_fingerprints.is_empty() and DirAccess.dir_exists_absolute(path.get_base_dir().path_join(".ingredient_transaction")):
		last_error="存在未完成的食材保存事务，请检查备份目录："+path.get_base_dir().path_join(".ingredient_transaction")
		return false
	var resource=ResourceLoader.load(path,"",ResourceLoader.CACHE_MODE_IGNORE_DEEP)
	if not resource is TableResource and not resource is Registry:
		last_error="不能读取配方资源："+path
		return false
	if resource is Registry:
		var problem:String=Storage.validate_entries(resource,path)
		if not problem.is_empty():
			last_error=problem
			return false
		if not initial_fingerprints.is_empty() and Storage.fingerprints(path)!=initial_fingerprints:
			last_error="读取过程中检测到外部修改，请重新读取。"
			return false
	source_path=path
	source_hash=FileAccess.get_sha256(path)
	registry_path=path if resource is Registry else ""
	source_fingerprints=Storage.fingerprints(path) if resource is Registry else {}
	rows=resource.recipe_rows() if resource is Registry else resource.recipes.duplicate(true)
	baseline=rows.duplicate(true)
	ingredients=resource.ingredient_map() if resource is Registry else (resource.ingredients if resource.catalog_initialized else Position.default_ingredients()).duplicate(true)
	baseline_ingredients=ingredients.duplicate(true)
	id_redirects=resource.id_redirects.duplicate()
	baseline_redirects=id_redirects.duplicate()
	undo_stack.clear()
	redo_stack.clear()
	last_error=""
	return true

func dirty()->bool:return rows!=baseline or ingredients!=baseline_ingredients or id_redirects!=baseline_redirects
func remember():
	undo_stack.append(items_snapshot())
	if undo_stack.size()>40:undo_stack.pop_front()
	redo_stack.clear()
func undo()->bool:
	if undo_stack.is_empty():return false
	redo_stack.append(items_snapshot())
	restore_snapshot(undo_stack.pop_back())
	return true
func redo()->bool:
	if redo_stack.is_empty():return false
	undo_stack.append(items_snapshot())
	restore_snapshot(redo_stack.pop_back())
	return true
func index_for(id:String,slot:int=0)->int:
	var indices:Array=recipe_indices(id)
	return indices[slot] if slot>=0 and slot<indices.size() else -1
func get_row(id:String,slot:int=0)->Array:
	var i:int=index_for(id,slot)
	return rows[i].duplicate() if i>=0 else []
func slot_for_row(row:Array)->int:
	var indices:Array=recipe_indices(str(row[0]))
	for i in range(indices.size()):
		if is_same(rows[indices[i]],row):return i
	return slot_for(row[0],row[1])
func slot_for(id:String,pattern:String)->int:
	var indices:Array=recipe_indices(id)
	for i in range(indices.size()):
		if rows[indices[i]][1]==pattern:return i
	return 0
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
func update(id:String,pattern:String,usage:String,slot:int=0)->bool:
	var i:int=index_for(id,slot)
	if i<0 or (not pattern_valid(pattern) and pattern!="-------"):return false
	var changed:Array=[id,pattern,usage.strip_edges()]
	if rows[i]==changed:return true
	remember()
	rows[i]=changed
	return true
func swap_patterns(first:String,second:String,first_slot:int=0,second_slot:int=0)->bool:
	var a:int=index_for(first,first_slot)
	var b:int=index_for(second,second_slot)
	if a<0 or b<0 or a==b:return false
	remember()
	var key:String=rows[a][1]
	rows[a][1]=rows[b][1]
	rows[b][1]=key
	return true
func filter_rows(query:String,required:Array,stage:int)->Array:
	var result:Array=[]
	var q:String=query.strip_edges().to_lower()
	var candidates:Array=rows.duplicate()
	for id in ingredients:
		if recipe_indices(id).is_empty():candidates.append([id,"",""])
	for row in candidates:
		var id:String=row[0]
		var key:String=row[1]
		if stage>0 and level(key)!=stage:continue
		if not q.is_empty() and not (id+" "+item_label(id)+" "+key+" "+str(row[2])).to_lower().contains(q):continue
		var includes:bool=true
		for c in Position.CODES:
			if c!="-" and key.count(c)<required.count(c):includes=false
		if includes:result.append(row)
	result.sort_custom(func(a,b):return level(a[1])<level(b[1]) or (level(a[1])==level(b[1]) and str(a[0])<str(b[0])))
	return result

# Artwork checks are advisory only. The game still supports legacy art and
# temporary prototype textures so developers can iterate on recipes independently.
func image_spec_note(texture:Texture2D)->String:
	if texture==null:return "待补图：建议 128×128 独立 PNG。"
	var alerts:Array[String]=[]
	var w:int=texture.get_width()
	var h:int=texture.get_height()
	if w==LEGACY_IMAGE_SIZE and h==LEGACY_IMAGE_SIZE:
		alerts.append("旧规格 126×126 兼容；新图使用 128×128")
	elif w!=IMAGE_SIZE or h!=IMAGE_SIZE:
		alerts.append("当前 %d×%d，建议 128×128"%[w,h])
	if texture is AtlasTexture or texture.resource_path.get_extension().to_lower()!="png":
		alerts.append("建议独立 PNG 文件")
	if not texture.resource_path.begins_with(IMAGE_DIRECTORY):
		alerts.append("建议放在 assets/ingredients/ 下")
	return "；".join(alerts)

## Structural errors block saving. Game balance and progression risks are advisory,
## but require explicit confirmation before saving. Expected late alternatives are notes.
func validate()->Dictionary:
	var errors:Array[String]=[]
	var warnings:Array[String]=[]
	var notes:Array[String]=[]
	var counts:Array=[0,0,0,0,0,0,0]
	var known:Dictionary=catalog()
	for id in known:
		var item=known[id]
		if not valid_id(id) or not item is Dictionary or str(item.get("name","")).strip_edges().is_empty() or item.get("category") not in Catalog.CATEGORIES.slice(1) or item.get("display_category") not in R.CATEGORIES.slice(1):
			errors.append("食材属性无效："+str(id))
		elif item.get("image")!=null and not item.get("image") is Texture2D:errors.append("图片资源无效："+str(id))
		else:
			var art_note:String=image_spec_note(item.get("image"))
			if not art_note.is_empty():notes.append(item_label(id)+"："+art_note)
	for old in id_redirects:
		if not valid_id(old) or not valid_id(str(id_redirects[old])) or known.has(old) or id_redirects.has(id_redirects[old]):errors.append("食材 ID 迁移关系无效："+str(old))
	var keys:Dictionary={}
	var levels:Dictionary={}
	for row in rows:
		if not row is Array or row.size()!=3 or not row[0] is String or not row[1] is String or not row[2] is String:
			errors.append("配方行格式无效。")
			continue
		var id:String=row[0]
		var pattern:String=row[1]
		if not known.has(id):errors.append("未知食材 ID："+id)
		if not pattern_valid(pattern):
			errors.append(item_label(id)+"：必须是七格有效物质，且至少一格非空。")
			continue
		if keys.has(pattern):errors.append("排列冲突："+item_label(id)+" / "+item_label(keys[pattern])+"（"+pattern+"）")
		keys[pattern]=id
		var lv:int=level(pattern)
		levels[id]=mini(int(levels.get(id,8)),lv)
	for id in levels:
		counts[int(levels[id])-1]+=1
		if int(levels[id])>Position.ACTIVE_MAX_LEVEL:
			notes.append(item_label(id)+"：属于后续设计阶段，当前游戏暂不可研发。")
	for id in Position.default_ingredients():
		var current:String=str(id_redirects.get(id,id))
		if not known.has(current) and not references(current).is_empty():warnings.append("已删除被料理引用的食材："+item_label(current)+"（"+"、".join(references(current))+"）")
	for i in range(Position.ACTIVE_MAX_LEVEL-1):
		if counts[i]<Position.TARGETS[i]:warnings.append("Lv.%d 仅有 %d 条配方，升级需要 %d 条。"%[i+1,counts[i],Position.TARGETS[i]])
	for a in archives():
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

func image_equal(a:Variant,b:Variant)->bool:
	if a==b:return true
	if not a is Texture2D or not b is Texture2D:return false
	if a is AtlasTexture and b is AtlasTexture:
		return a.region==b.region and a.margin==b.margin and a.filter_clip==b.filter_clip and image_equal(a.atlas,b.atlas)
	return not a.resource_path.is_empty() and a.resource_path==b.resource_path
func same_ingredients(a:Dictionary,b:Dictionary)->bool:
	if a.size()!=b.size():return false
	for id in a:
		if not b.has(id):return false
		for key in ["name","category","display_category"]:
			if a[id].get(key)!=b[id].get(key):return false
		if not image_equal(a[id].get("image"),b[id].get("image")):return false
	return true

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
	if source_path==registry_path:
		last_error=Storage.save(source_path,ingredients,rows,id_redirects,source_fingerprints)
		if not last_error.is_empty():return false
		var saved:Resource=Storage.load_registry(source_path)
		rows=saved.recipe_rows()
		source_fingerprints=Storage.fingerprints(source_path)
		return finish_save()
	var resource=TableResource.new()
	resource.recipes=rows.duplicate(true)
	resource.catalog_initialized=true
	resource.ingredients=ingredients.duplicate(true)
	resource.id_redirects=id_redirects.duplicate()
	# Write a sibling temp resource first. The original remains intact on write errors.
	var target:String=ProjectSettings.globalize_path(source_path)
	var temp:String=target.get_basename()+".tmp.tres"
	var err:Error=ResourceSaver.save(resource,temp)
	if err!=OK:
		last_error="写入临时资源失败："+error_string(err)
		return false
	var verify=ResourceLoader.load(temp,"",ResourceLoader.CACHE_MODE_IGNORE)
	if not verify is TableResource or verify.recipes!=rows or not verify.catalog_initialized or verify.id_redirects!=id_redirects or not same_ingredients(verify.ingredients,ingredients):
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
	return finish_save()

func finish_save()->bool:
	source_hash=FileAccess.get_sha256(source_path)
	baseline=rows.duplicate(true)
	baseline_ingredients=ingredients.duplicate(true)
	baseline_redirects=id_redirects.duplicate()
	if source_path==SOURCE:
		Position.RECIPES=rows.duplicate(true)
		Position.INGREDIENTS=ingredients.duplicate(true)
		Position.ID_REDIRECTS=id_redirects.duplicate()
		Position.activate_catalog()
	return true

## Export the complete current draft, not just ingredients matching the search.
func export_excel(path:String)->bool:
	var result:Dictionary=Excel.export_file(path,ingredients,rows)
	last_error=str(result.get("error",""))
	return result.ok

## Read an entire workbook into an isolated candidate. Nothing changes until
## apply_excel() is called after the developer reviews the differences.
func preview_excel(path:String)->Dictionary:
	var parsed:Dictionary=Excel.read_file(path)
	if not parsed.ok:return parsed
	var candidate=get_script().new()
	var before:Dictionary=items_snapshot()
	candidate.restore_snapshot(items_snapshot())
	var originals:Dictionary={}
	var ids:Dictionary={}
	var created:Array=[]
	var renamed:Array=[]
	var removed:Array=[]
	var changed:Array=[]
	for entry in parsed.items:
		var cells:Array=entry.cells
		var original:String=cells[0].strip_edges()
		var id:String=cells[1].strip_edges()
		var name:String=cells[2].strip_edges()
		var category:String=cells[3].strip_edges()
		var display:String=cells[4].strip_edges()
		var image_path:String=cells[5].strip_edges()
		var prefix:String="食材表第 %d 行："%entry.line
		if ids.has(id) or (not original.is_empty() and originals.has(original)):return Excel.failure(prefix+"食材 ID 或原 ID 重复。")
		if not original.is_empty() and not ingredients.has(original):return Excel.failure(prefix+"原 ID 不存在；请从当前管理器重新导出，新增食材的原 ID 留空。")
		var image:Texture2D=null
		if not image_path.is_empty():
			if not image_path.begins_with("res://") or ".." in image_path.split("/") or "\\" in image_path or "::" in image_path or not image_path.get_extension().to_lower() in ["png","jpg","jpeg","webp","svg","bmp","tga","tres","res"] or not ResourceLoader.exists(image_path,"Texture2D"):
				return Excel.failure(prefix+"图片资源路径无效："+image_path)
			var old_image:Texture2D=ingredients.get(original,{}).get("image")
			if old_image!=null and old_image.resource_path==image_path:image=old_image
			else:
				var resource=ResourceLoader.load(image_path,"Texture2D")
				if not resource is Texture2D:return Excel.failure(prefix+"不是 Texture2D 图片："+image_path)
				image=resource
		if original.is_empty():
			if not candidate.create_ingredient(id,name,category,display,image):return Excel.failure(prefix+"新增食材属性无效或 ID 已被使用："+id)
			created.append(id)
		else:
			originals[original]=true
			if not candidate.update_ingredient(original,name,category,display,image,id):return Excel.failure(prefix+"食材属性或改名冲突："+id)
			if original!=id:renamed.append(original+" → "+id)
			elif candidate.ingredients[id]!=ingredients[original]:changed.append(id)
		ids[id]=true
	for id in ingredients:
		if not originals.has(id):
			candidate.delete_ingredient(id)
			removed.append(id)
	# Workbook is authoritative for arrangements, including order and alternatives.
	candidate.rows=[]
	for entry in parsed.recipes:
		var cells:Array=entry.cells
		var id:String=cells[0].strip_edges()
		if not ids.has(id):return Excel.failure("合成配方表第 %d 行：未知食材 ID %s；改名后请同步修改此列。"%[entry.line,id])
		candidate.rows.append([id,cells[1].strip_edges(),cells[2].strip_edges()])
	var check:Dictionary=candidate.validate()
	if not check.ok:return Excel.failure("配方校验失败：\n"+"\n".join(check.errors))
	var after:Dictionary=candidate.items_snapshot()
	return {"ok":true,"before":before,"after":after,"added":created,"renamed":renamed,"deleted":removed,"changed":changed,"warnings":check.warnings,"recipe_count":candidate.rows.size(),"ingredient_count":candidate.ingredients.size()}

func apply_excel(preview:Dictionary)->bool:
	if not preview.get("ok",false) or preview.get("before",{})!=items_snapshot():
		last_error="草稿在预览后已变更，请重新载入 Excel。"
		return false
	last_error=""
	if preview.after==items_snapshot():return true
	remember()
	restore_snapshot(preview.after.duplicate(true))
	return true
