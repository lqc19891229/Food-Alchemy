extends "res://scripts/research/structure_model.gd"
const Materials=preload("res://scripts/research/material_data.gd")
var legacy_research:Dictionary={}

func _init():
	research_projects=Materials.projects()
	research_documents=Materials.documents()

func structure_catalog():return Materials
func tile_label(token:String)->String:return Materials.label(token)
func available_token(token:String)->bool:
	if Materials.MODULES.has(token):return true
	return token.begins_with("s:") and research_projects.has("f:"+token.trim_prefix("s:")) and knowledge.has("species:"+token.trim_prefix("s:"))
func allowed_layer(layer:String,token:String)->bool:
	return layer=="食材复原" and (Materials.MODULES.has(token) or (token.begins_with("s:") and research_projects.has("f:"+token.trim_prefix("s:"))))

func complete_research(id:String)->Dictionary:
	var result:Dictionary=super.complete_research(id)
	if not result.ok and research_projects.has(id):result.reason="研发未通过：检查基础物质配比、核心、空间规则与物种资料。"
	return result

func research_state()->Dictionary:
	var state:Dictionary=super.research_state()
	state["schema"]=25
	if not legacy_research.is_empty():state["legacy_archive"]=legacy_research.duplicate(true)
	return state

func load_research_state(state:Dictionary):
	if int(state.get("schema",0))==25:
		super.load_research_state(state)
		if state.get("legacy_archive") is Dictionary:legacy_research=state.legacy_archive.duplicate(true)
		return
	# V23/V24 boards have different counts and obsolete tokens; never treat them
	# as valid new puzzles. Keep the history and completed food records, and keep
	# all unlocked blueprints via the independent sample collection save.
	legacy_research=state.duplicate(true)
	var migrated:Dictionary={"knowledge":state.get("knowledge",{}),"completed":state.get("completed",{})}
	super.load_research_state(migrated)
	for id in researched:
		researched[id]["legacy_layout"]=true
