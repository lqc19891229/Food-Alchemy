extends Resource
## The index is the only entry point for the current catalog.
## Explicit resource references also include ingredients in exported games.
const Ingredient=preload("res://scripts/core/ingredient_resource.gd")
@export var entries:Array[Resource]=[]
@export var id_redirects:Dictionary={}

func ingredient_map()->Dictionary:
	var result:Dictionary={}
	for entry in entries:
		if entry is Ingredient:result[entry.id]=entry.metadata()
	return result

func recipe_rows()->Array:
	var result:Array=[]
	for entry in entries:
		if entry is Ingredient:
			for arrangement in entry.arrangements:
				result.append([entry.id,arrangement[0],arrangement[1]])
	return result
