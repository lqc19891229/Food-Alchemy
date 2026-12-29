@tool
class_name WokIngredientResource
extends Resource
## One ingredient or seasoning, editable in the Inspector.
const Cut = preload("res://scripts/data/ingredient_cut_resource.gd")
@export var id: String = ""
@export var display_name: String = ""
## Empty means available to all cuisines.
@export var cuisine_id: String = ""
@export_enum("main","side","spice") var category: String = "main"
@export var tags: PackedStringArray = []
@export_color_no_alpha var color: Color = Color.WHITE
@export var flavor_prefix: String = ""
@export var in_supply: bool = true
@export var cuts: Array[Cut] = []
## Optional illustration, not managed by the CSV importer.
@export var icon: Texture2D

func as_catalog_entry() -> Dictionary:
	var forms: Dictionary = {}
	var order: Array = []
	for cut in cuts:
		if cut==null: continue
		forms[cut.shape_id] = cut.display_name
		order.append(cut.shape_id)
	return {"name":display_name,"cuisine_id":cuisine_id,"kind":category,"tags":Array(tags),"color":color.to_html(false),"cuts":forms,"cut_order":order}
