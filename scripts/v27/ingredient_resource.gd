extends Resource
## One ingredient and all of its synthesis arrangements.
@export var id:String=""
@export var display_name:String=""
@export var category:String=""
@export var display_category:String=""
@export var image:Texture2D
## Each row: [seven-position pattern, culinary usage].
@export var arrangements:Array=[]

func metadata()->Dictionary:
	return {"name":display_name,"category":category,"display_category":display_category,"image":image}
