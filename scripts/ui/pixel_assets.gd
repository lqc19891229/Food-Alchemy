extends RefCounted
const Catalog=preload("res://scripts/core/culinary_data.gd")
# Dish and process-state sprites use atlases; ingredient images are standalone files.
const ROOM="res://assets/pixel/workshop.png"
const INGREDIENT_DIRECTORY="res://assets/ingredients/"
const DISHES="res://assets/pixel/dishes.png"
const STATES="res://assets/pixel/states.png"
static var textures:Dictionary={}

static func texture(path:String)->Texture2D:
	if not textures.has(path) and ResourceLoader.exists(path):textures[path]=load(path)
	return textures.get(path,null)

static func region(path:String,bounds:Rect2)->Texture2D:
	var atlas:Texture2D=texture(path)
	if atlas==null:return null
	var out=AtlasTexture.new()
	out.atlas=atlas
	out.region=Rect2(bounds.position*atlas.get_size(),bounds.size*atlas.get_size())
	out.filter_clip=true
	return out

static func cell(path:String,i:int,cols:int,rows:int)->Texture2D:
	if i<0 or i>=cols*rows:return null
	var atlas:Texture2D=texture(path)
	if atlas==null:return null
	# integer crop boundaries prevent bleeding adjacent sprites at nearest sampling
	var x:int=i%cols
	var y:int=i/cols
	var w:float=float(atlas.get_width())/cols
	var h:float=float(atlas.get_height())/rows
	var out=AtlasTexture.new()
	out.atlas=atlas
	out.region=Rect2(roundi(x*w)+1,roundi(y*h)+1,roundi((x+1)*w)-roundi(x*w)-2,roundi((y+1)*h)-roundi(y*h)-2)
	out.filter_clip=true
	return out

# Historical scenes have no managed catalog, so they use the original filenames.
static func default_ingredient(id:String)->Texture2D:
	return texture(INGREDIENT_DIRECTORY+id+".png")

static func ingredient(id:String)->Texture2D:
	id=Catalog.current_id(id)
	if Catalog.managed_items.has(id):
		# The resource is authoritative: clearing its image must stay cleared.
		return Catalog.managed_images.get(id,null)
	return default_ingredient(id)

static func dish(i:int)->Texture2D:
	return cell(DISHES,i,2,5)

static func machine(device:String)->Texture2D:
	match device:
		"printer":return region(ROOM,Rect2(0.225,0.30,0.18,0.50))
		"prep":return region(ROOM,Rect2(0.415,0.30,0.215,0.50))
		"cook":return region(ROOM,Rect2(0.65,0.25,0.20,0.55))
	return null

# Specific previews are used only where the state art describes the actual material.
# Unknown combinations are shown as the real ingredient icons plus the process label.
static func state_index(g:Dictionary)->int:
	var m:Dictionary=Catalog.original_counts(g.get("materials",{}))
	var op:String=g.get("op","未加工")
	match op:
		"切片":return 0 if m.size()==1 and m.has("tofu") else -1
		"切丁":return 1 if m.size()==1 and m.has("tofu") else -1
		"切块":return 2 if m.size()==1 and m.has("tofu") else -1
		"切碎":
			if m.size()==1 and m.has("cabbage"):return 3
			if m.size()==1 and (m.has("pork") or m.has("beef")):return 4
		"研磨":return 5 if m.size()==1 and m.has("chickpea") else -1
		"压延":return 6 if m.has("corn") or m.has("dough") or m.has("flour") else -1
		"揉面":return 7 if m.has("flour") or m.has("dough") else -1
		"裹粉":return 8 if m.has("cod") and m.has("flour") else -1
		"混合":return 9 if m.has("paste") and (m.has("mince") or m.has("beefmince")) else -1
		"蒸煮":return 10 if m.size()==1 and m.has("rice") else -1
		"煎制","炒制":return 11 if m.has("beef") or m.has("mince") or m.has("beefmince") or m.has("pork") or m.has("belly") else -1
		"炖煮":return 12 if m.has("tofu") or m.has("belly") else -1
		"油炸":return 13 if m.has("cod") or m.has("potato") else -1
		"烘焙":return 14 if m.has("flour") or m.has("dough") else -1
		"冷冻":return 15 if m.has("milk") and m.has("cream") else -1
	return -1

static func state(g:Dictionary)->Texture2D:
	return cell(STATES,state_index(g),4,4)
