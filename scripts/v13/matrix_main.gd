extends "res://scripts/v12/campaign_main.gd"
const MatrixModel=preload("res://scripts/v13/reaction_matrix.gd")
const SpatialProgram=preload("res://scripts/v13/spatial_program.gd")
const SpatialFactory=preload("res://scripts/v13/spatial_factory.gd")
const MatrixWorkbench=preload("res://scripts/v13/matrix_workbench.gd")
const SAVE_V13="user://food_alchemy_matrix_v13.json"
var matrix_drafts:Dictionary={}

func _ready():
	interpreter=SpatialProgram.new()
	super._ready()

func make_machine():return SpatialFactory.new()
func save_path()->String:return SAVE_V13
func save_version()->int:return 13
func version_label()->String:return "V0.13.1 反应矩阵"
func reset_programs():
	# Legacy water program remains available only in isolated machine lessons.
	blueprints={};research_targets={};program_records.clear()

func open_bond_editor():
	var editor=MatrixWorkbench.new()
	var window=open_workbench("分子研发 · 反应矩阵",editor)
	window.visibility_changed.connect(func():if is_instance_valid(window) and not window.visible and is_instance_valid(editor.timer):editor.timer.stop())

func open_legacy_editor():
	var editor=WorkbenchMolecule.new()
	open_workbench("旧式分子研发 · 其他分子兼容入口",editor)

func valid_saved_blueprint(b:Dictionary)->bool:
	if b.get("target","") in MatrixModel.TARGETS and (not b.get("ops") is Array or not interpreter.is_spatial(b.ops)):return false
	return super.valid_saved_blueprint(b)

func sample_plan(source:String,ops:Array,n:int)->Dictionary:
	var p=super.sample_plan(source,ops,n)
	if p.ok and p.target in MatrixModel.TARGETS and not interpreter.is_spatial(ops):
		return {"ok":false,"reason":"该分子已升级为反应矩阵，请录制空间指令后验证。"}
	return p

func save_program(source:String,ops:Array,mode:String,name:String="")->String:
	var p=sample_plan(source,ops,1)
	if not p.ok:return ""
	if p.target in MatrixModel.TARGETS and not interpreter.is_spatial(ops):return ""
	return super.save_program(source,ops,mode,name)

func save_spatial(id:String,ops:Array)->String:
	var program=[["matrix",id]]
	program.append_array(ops.duplicate(true))
	var p=interpreter.replay("",program)
	if not p.ok:return ""
	return save_program("",program,"balanced","%s · %d周期/%d能"%[bonds.catalog[id].name,p.cycles,p.energy])

func production_intro()->String:return "反应矩阵蓝图逐条重放，核算真实元素、指令周期和能耗；现有工厂可绑定蓝图。其他分子暂兼容旧式程序。"
func production_empty_hint()->String:return "进入分子反应矩阵，录制、验证并保存生产蓝图。"

func guide()->Dictionary:
	var g=super.guide()
	if stage()=="research":
		g.hint="在反应矩阵从左侧供料，用平移和化学键构建目标；进入绿色区，封端、出料、验证并保存。"
		if target()=="water":g.hint="供 O → 平移至绿色区 → 氢封端 → 出料 → 快速验证 → 保存蓝图。"
		g.action="打开反应矩阵"
	return g

func reset_progress():
	matrix_drafts.clear();super.reset_progress()

func confirm_reset():
	var d=ConfirmationDialog.new();d.title="重置 V0.13";d.dialog_text="清空反应矩阵主线、库存、程序和工厂布局？V0.12 与旧存档不受影响。";add_child(d)
	d.confirmed.connect(func():reset_progress();d.queue_free());d.canceled.connect(d.queue_free);d.popup_centered()

func extra_header_actions(head:Node):
	compact_button(head,"V0.14",func():save_state();get_tree().change_scene_to_file("res://scenes/culinary.tscn"))
	compact_button(head,"V0.12",func():save_state();get_tree().change_scene_to_file("res://scenes/campaign.tscn"))
	super.extra_header_actions(head)

func open_help():
	var c=dialog("反应矩阵 · V0.13")
	for line in ["反应矩阵是新的分子研发入口：水、甘氨酸、甘油、葡萄糖必须用实际空间指令录制生产蓝图。其他分子暂时通过旧式研发入口兼容。","蓝色第一列为供料/回收口。选择元素点击空格，再平移原子；相连结构整体移动。旋转检查终点，平移检查逐格碰撞；只有正交相邻原子才能改变键级。","绿色区域是产品检测区；所有原子进入后执行氢封端，实际扣除氢并识别骨架。出料后单周期、播放或快速验证，成功才可保存。","蓝图经过完整空间指令重放验证；现有工厂可绑定它并按实际元素成本及模拟周期结算。暂不在工厂内实时绘制原子。","主线仍独立保存；旧版存档不受影响。化学为简化游戏规则，不是实际食品制造工艺。"]:wrap_label(c,line,15,INK)
