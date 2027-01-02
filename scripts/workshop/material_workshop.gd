extends "res://scripts/workshop/structure_workshop.gd"
const V25Model=preload("res://scripts/research/material_model.gd")
const V25Board=preload("res://scripts/research/material_board.gd")
const Materials=preload("res://scripts/research/material_data.gd")
const SAVE_V25="user://food_alchemy_workshop_v25.json"

func _init():
	research_id="f:rice"
	research_layer="食材复原"

func new_workshop_model():return V25Model.new()
func workshop_save_path()->String:return SAVE_V25
func workshop_save_version()->int:return 25
func workshop_version_label()->String:return "V0.25"
func workshop_migration_path()->String:return SAVE_V24 if FileAccess.file_exists(SAVE_V24) else super.workshop_migration_path()
func workshop_migration_version()->int:return 24 if FileAccess.file_exists(SAVE_V24) else super.workshop_migration_version()
func lab_catalog():return Materials
func space_catalog():return Materials
func lab_layers()->Array:return []
func palette_tokens(p:Dictionary)->Array:return Materials.MODULES.keys()+[p.core]
func new_lab_board():return V25Board.new()
func lab_nav_label()->String:return "9 种基础物质（预装）  →  六边形食材复原  →  永久打印蓝图"
func graph_label()->String:return "研发流程"
func show_parent_navigation()->bool:return false
func lab_left_hint()->String:return "九种基础物质开局可用。取得物种资料，完成一次复原即可永久打印；旧蓝图仍可练习。"
func palette_heading()->String:return "基础物质（9 种） / 模板"
func validate_label()->String:return "验证食材 / 研发"
func lab_printer_label()->String:return "食材研发 · 九种基础物质"
func palette_tooltip(token:String)->String:
	if Materials.MODULES.has(token):return Materials.label(token)+" · "+Materials.MODULES[token].hint+" · 预装可用"
	return Materials.label(token)+(" · 可用" if model.available_token(token) else " · 需获得物种/来源档案")

func render_network(main:HBoxContainer):
	var p:Dictionary=model.research_projects[research_id]
	var left=section(main,290)
	var middle=section(main,290,true)
	var right=section(main,285)
	make_label(left,"基础物质 · 全部可用",20,GOLD)
	for token in Materials.MODULES:
		make_label(left,Materials.label(token)+" · "+Materials.MODULES[token].hint,14,Materials.family(token).lightened(0.25))
	make_label(middle,"食材复原",21,GOLD)
	art_rect(middle,Art.ingredient(p.material),110,110)
	make_label(middle,p.title,21,INK)
	make_label(middle,"物种资料 + 基础物质 + 空间规则",14,MUTED)
	make_label(middle,"物种模板："+("已取得" if model.available_token(p.core) else "待取得"),15,GREEN if model.available_token(p.core) else GOLD)
	btn(middle,"返回研发棋盘",switch_graph)
	make_label(right,"永久蓝图",21,GOLD)
	make_label(right,"打印状态："+("已解锁" if model.unlocked(p.material) else "未解锁"),16,GREEN if model.unlocked(p.material) else GOLD)
	make_label(right,"研发一次，打印机永久可用。备料和料理流程不变。",14,INK)
