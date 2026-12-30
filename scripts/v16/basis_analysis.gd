extends RefCounted
# Archive information comes from the actual V0.4 structural mixture and reaction model.
const ORDER=["recipe","composition","structure","flavor"]
const LABELS={"recipe":"残缺菜谱","composition":"基质分析","structure":"组织分析","flavor":"感官记录"}
const SOURCES={"recipe":"历史烹饪记录","composition":"结构基质档案","structure":"历史组织记录","flavor":"历史感官评价"}
func sanitize(raw)->Dictionary:
	var out={}
	if raw is Dictionary:
		for key in ORDER:
			if raw.get(key,false)==true:out[key]=true
	return out
func full()->Dictionary:
	var out={}
	for key in ORDER:out[key]=true
	return out
func resolve(id:String,data,depth:int=0)->Array:
	if depth>=8 or not data.items.has(id):return []
	if id in data.ingredient_ids or data.items[id].kind=="base":return [id]
	var out=[]
	for source in data.items[id].inputs:
		for ref in resolve(source,data,depth+1):
			if not ref in out:out.append(ref)
	return out
func references(archive:Dictionary,data)->Array:
	var out=[]
	for role in archive.roles:
		var chosen=""
		for id in role.ids:
			if not data.items.has(id):continue
			chosen=id
			# Follow the actual processed role when possible; includes required oil, etc.
			if role.form!="":
				for item_id in data.items:
					var m=data.items[item_id]
					if m.get("source_id","")==id and m.get("form","")==role.form and m.texture in role.textures:
						chosen=item_id;break
			if not resolve(chosen,data).is_empty():break
		for id in resolve(chosen,data):
			out.append({"role":role.name,"id":id,"bases":[id] if data.items[id].kind=="base" else data.items[id].inputs.duplicate()})
	return out
func ratio_text(ids:Array,data)->String:
	var counts={}
	for id in ids:counts[id]=int(counts.get(id,0))+1
	var parts=[]
	for id in counts:parts.append(data.items[id].name+" ×"+str(counts[id]))
	return " + ".join(parts)
