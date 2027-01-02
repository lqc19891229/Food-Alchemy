extends Resource
## The authoritative position recipe table, loaded by the actual game.
## Every row: [catalog ID, seven-character position key, culinary usage].
@export var recipes:Array=[]

@export var catalog_initialized:bool=false
@export var ingredients:Dictionary={}
