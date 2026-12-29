@tool
class_name WokGameDatabase
extends Resource
## Runtime index. The ingredient and recipe values live in separate .tres files.
const Ingredient = preload("res://scripts/data/ingredient_resource.gd")
const Recipe = preload("res://scripts/data/recipe_resource.gd")
const Cuisine = preload("res://scripts/data/cuisine_resource.gd")
@export var schema_version: int = 3
@export var cuisine_entries: Array[Cuisine] = []
## Runtime-only. Empty denotes full catalog used by tooling.
var active_cuisine_id := ""
@export var ingredient_entries: Array[Ingredient] = []
@export var recipe_entries: Array[Recipe] = []
@export var cut_forms: Dictionary = {}
@export var equipment: Dictionary = {}
@export var guest_templates: Array = []
@export var balance: Dictionary = {}
@export var source_hashes: Dictionary = {}
## Checksum of the table-managed fields as they were last synchronized.
@export var mapped_signature: String = ""

# The existing culinary logic consumes these read-only dictionary views.
# They are derived from the individual resources, never serialized a second time.
var catalog: Dictionary:
	get:
		var result: Dictionary = {}
		for ingredient in ingredient_entries:
			if ingredient!=null: result[ingredient.id] = ingredient.as_catalog_entry()
		return result

var pools: Array:
	get:
		var result: Array = [[],[],[]]
		for ingredient in ingredient_entries:
			if ingredient==null or not ingredient.in_supply: continue
			var group := ["main","side","spice"].find(ingredient.category)
			if group>=0: result[group].append(ingredient.id)
		return result

var spice_names: Dictionary:
	get:
		var result: Dictionary = {}
		for ingredient in ingredient_entries:
			if ingredient!=null and ingredient.category=="spice": result[ingredient.id] = ingredient.flavor_prefix
		return result

var recipes: Array:
	get:
		var result: Array = []
		for recipe in recipe_entries:
			if recipe!=null: result.append(recipe.as_recipe())
		return result

func ingredient_by_id(id: String) -> Ingredient:
	for entry in ingredient_entries:
		if entry!=null and entry.id==id: return entry
	return null

func recipe_by_id(id: String) -> Recipe:
	for entry in recipe_entries:
		if entry!=null and entry.id==id: return entry
	return null

func mapped_digest() -> String:
	# Include all declared slot/cut rows as well as the flattened runtime view:
	# a manually added blank/duplicate row must not silently disappear.
	var cuisine_rows: Array = []
	for entry in cuisine_entries:
		cuisine_rows.append(entry.as_cuisine() if entry!=null else null)
	var ingredient_rows: Array = []
	var recipe_rows: Array = []
	for entry in ingredient_entries:
		if entry==null:
			ingredient_rows.append(null)
			continue
		var cuts: Array = []
		for cut in entry.cuts:
			cuts.append([cut.shape_id,cut.display_name] if cut!=null else null)
		ingredient_rows.append([entry.id,entry.display_name,entry.category,Array(entry.tags),entry.color.to_html(false),entry.flavor_prefix,entry.in_supply,cuts,entry.cuisine_id])
	for entry in recipe_entries:
		if entry==null:
			recipe_rows.append(null)
			continue
		var inputs: Array = []
		for input in entry.inputs:
			inputs.append([input.ingredient.id if input.ingredient!=null else null,input.shape_id] if input!=null else null)
		recipe_rows.append([entry.id,entry.display_name,entry.station,str(entry.prerequisite.get("id")) if entry.prerequisite!=null else "",inputs,entry.bonus_base,entry.bonus_per_spice,entry.bonus_per_extra_heat,entry.notes,entry.cuisine_id])
	return JSON.stringify([ingredient_rows,recipe_rows,cut_forms,equipment,guest_templates,balance,cuisine_rows]).sha256_text()

var cuisines: Array:
	get:
		var result: Array = []
		for entry in cuisine_entries:
			if entry!=null: result.append(entry.as_cuisine())
		return result

func cuisine_by_id(id: String) -> Cuisine:
	for entry in cuisine_entries:
		if entry!=null and entry.id==id: return entry
	return null

## Build a run-local index; original resources and profile remain shared/read-only.
func for_cuisine(id: String) -> WokGameDatabase:
	if cuisine_by_id(id)==null: return null
	var scope := WokGameDatabase.new()
	scope.active_cuisine_id = id
	scope.cuisine_entries = cuisine_entries.duplicate()
	scope.cut_forms = cut_forms
	scope.equipment = equipment
	scope.guest_templates = guest_templates
	scope.balance = balance
	for entry in ingredient_entries:
		if entry!=null and (entry.cuisine_id=="" or entry.cuisine_id==id):
			scope.ingredient_entries.append(entry)
	for entry in recipe_entries:
		if entry!=null and (entry.cuisine_id=="" or entry.cuisine_id==id):
			scope.recipe_entries.append(entry)
	return scope
