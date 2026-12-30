extends "res://scripts/v12/campaign_factory.gd"
var full_devices=false
var guide_devices:Button

func add_top_controls(top:Node):
	super.add_top_controls(top)
	guide_devices=lab.compact_button(top,"全部设备",func():full_devices=not full_devices;refresh())

func refresh_extra():
	super.refresh_extra()
	if not is_instance_valid(guide_devices):return
	var guided=lesson_id=="factory" and lab.stage()=="factory" and lab.target()=="water"
	guide_devices.visible=guided
	guide_devices.text="简化设备" if full_devices else "全部设备"
	for t in palette_buttons:
		palette_buttons[t].visible=not guided or full_devices or t in ["input","belt","bond","output"]
	if not guided or not is_instance_valid(mode_banner):return
	var has_bond=false
	for key in layout:
		if layout[key].type=="bond" and model.recipe(layout[key],context).get("target","")=="water":has_bond=true
	if not runtime.is_empty() and int(runtime.output.get("m:water",0))>0:
		mode_banner.text="3/3 · 已输出 %d U，尚未入库。点击「确认生产入库」，才会计入主线。"%int(runtime.output.get("m:water",0))
	elif layout.is_empty():
		mode_banner.text="1/3 · 点击「主线供料」准备氢、氧供料器和入库机。"
	elif not has_bond:
		mode_banner.text="2/3 · 选择成键器，在入库机左侧空格放置，绑定研发的水蓝图。"
	else:
		mode_banner.text="3/3 · 点击「快速跑完」运行生产线，检查输出后确认入库。"
