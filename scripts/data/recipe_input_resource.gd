@tool
class_name WokRecipeInput
extends Resource
## One fresh card requirement in a recipe.
const Ingredient = preload("res://scripts/data/ingredient_resource.gd")
@export var ingredient: Ingredient
## Empty means any legal cut; spices and other ready foods need none.
@export var shape_id: String = ""
