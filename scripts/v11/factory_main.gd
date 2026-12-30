extends "res://scripts/v10/program_main.gd"
const Factory=preload("res://scripts/v11/factory_model.gd")
const FactoryEditor=preload("res://scripts/v11/factory_editor.gd")
const SAVE_V11="user://food_alchemy_factory_v11.json"

func make_machine():return Factory.new()
func make_machine_editor():return FactoryEditor.new()
func machine_window_title()->String:return "炼金工厂 · 调度与效率"
func version_label()->String:return "V0.11 炼金工厂"
func save_path()->String:return SAVE_V11
func save_version()->int:return 11

func record_machine(id:String,m:Dictionary):
	if not machine.BUDGETS.has(id):super.record_machine(id,m);return
	var rating=machine.rating(id,m)
	if rating<=0:return
	var old=machine_records.get(id,{})
	var record={"rating":rating,"ticks":m.ticks,"energy":m.energy,"area":m.area,"input":m.input,"reused":m.reused,"returned":m.returned}
	# Store one attainable solution, not a misleading mixture of independent best values.
	if m.get("layout") is Dictionary:record.layout=machine.clean_layout(m.layout)
	var score=0.0;var old_score=0.0
	for k in machine.BUDGETS[id]:
		score+=float(record[k])/float(machine.BUDGETS[id][k])
		old_score+=float(old.get(k,99999))/float(machine.BUDGETS[id][k])
	if rating>int(old.get("rating",0)) or (rating==int(old.get("rating",0)) and (score<old_score or (is_equal_approx(score,old_score) and record.has("layout") and not old.has("layout")))):
		machine_records[id]=record
		save_state()

func confirm_reset():
	var d=ConfirmationDialog.new();d.title="重置炼金工厂";d.dialog_text="清空 V0.11 工厂布局、挑战评级、分子研发、库存和料理进度？旧版本不受影响。";add_child(d)
	d.confirmed.connect(func():reset_progress();d.queue_free());d.canceled.connect(d.queue_free);d.popup_centered()

func open_help():
	var c=dialog("V0.11 炼金工厂手册")
	for line in ["分子工程仍是自由生产成键器的研发入口：从空白或已研究前体录制合法操作，验证并保存程序后才可绑定。教学程序仅供各自练习。","工厂新增缓冲仓（容量与出包量）、分流器（轮流或主口优先）、条件闸（共享库存阈值决定方向）和回收站（物料返回共享仓）。所有供料器使用同一个库存，相同原料不会重复领取。","除入库机以外，可设置运行间隔、相位及运行次数上限。相位0在首周期、相位1在第二周期触发；后续按间隔循环。满足时序才加工，设备已经产出的包仍正常运输。","回收在周期末入共享仓，下一周期可再次领取。优先领取回收存量，新投入、总领取、回收与再利用独立记账。条件闸检查加工阶段开始时的库存快照，不保证多个闸门同时动作时的精确上限。","4个旧教学和3个新挑战均使用隔离物料。挑战以完整订单和储备达标为前提，比较周期、能耗、占地和新投入；三星要求同一次运行全部达标。自由生产先模拟再确认结算，120周期上限，未入库物料仍回收。","食品与化学均为简化游戏模型，保留旧料理档案快捷组装。V0.11 使用独立存档。"]:wrap_label(c,line,16,INK)
