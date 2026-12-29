@tool
class_name WokCuisineResource
extends Resource
## Stable cuisine ID referenced by ingredient and recipe Resources.
@export var id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""

func as_cuisine() -> Dictionary:
	return {"id":id,"name":display_name,"description":description}
