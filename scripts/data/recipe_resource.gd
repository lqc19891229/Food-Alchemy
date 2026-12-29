@tool
class_name WokRecipeResource
extends Resource
## One independently saved recipe. Each entry references an ingredient .tres.
const Requirement = preload("res://scripts/data/recipe_input_resource.gd")
@export var id: String = ""
@export var display_name: String = ""
## Empty means available to all cuisines.
@export var cuisine_id: String = ""
@export_enum("wok","pot") var station: String = "wok"
## Must be another recipe resource (optional, consumes one slot).
@export var prerequisite: WokRecipeResource
@export var inputs: Array[Requirement] = []
@export_range(0,999,1) var bonus_base: int = 8
@export_range(0,999,1) var bonus_per_spice: int = 4
@export_range(0,999,1) var bonus_per_extra_heat: int = 6
@export_multiline var notes: String = ""
## Optional illustration, not managed by the CSV importer.
@export var icon: Texture2D

func as_recipe() -> Dictionary:
	var need: Array = []
	var shapes: Dictionary = {}
	for input in inputs:
		if input==null or input.ingredient==null: continue
		need.append(input.ingredient.id)
		if input.shape_id!="": shapes[input.ingredient.id] = input.shape_id
	var result := {"id":id,"name":display_name,"cuisine_id":cuisine_id,"station":station,"need":need,"shapes":shapes,"bonus_base":bonus_base,"bonus_per_spice":bonus_per_spice,"bonus_per_extra_heat":bonus_per_extra_heat,"notes":notes}
	if prerequisite!=null: result["from"] = str(prerequisite.get("id"))
	return result
