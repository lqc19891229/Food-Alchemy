extends "res://scripts/v11/ui/factory_workbench.gd"
var mode_banner:Label

func add_top_controls(top:Node):
	super.add_top_controls(top)
	buttons.campaign=lab.compact_button(top,"主线供料",load_campaign_template)
	buttons.campaign.tooltip_text="载入供料与输出模板（可撤销），自行布置成键器并绑定目标蓝图。"
	buttons.mainline=lab.compact_button(top,"转入主线",go_mainline,true,true)
	buttons.mainline.tooltip_text="切换至真实库存生产；已通过的水分子练习可以复制布局并使用实际研究蓝图。"

func add_mode_banner():
	mode_banner=lab.wrap_label(self,"",14,lab.GOLD)

func load_lesson(id:String):
	# Keep the selector and the real context in sync even when using
	# a shortcut rather than manually selecting an item.
	var ids=model.lesson_ids()
	for i in range(ids.size()):
		mode_select.set_item_text(i,"主线 / 自由生产 · 真实库存" if ids[i]=="factory" else "独立练习 · "+model.lesson(ids[i]).title)
	mode_select.select(ids.find(id))
	super.load_lesson(id)

func mainline_program()->String:
	if lab.stage()!="factory":return ""
	var best="";var cycles=1000000
	for key in lab.blueprints:
		var p=lab.plan_blueprint(key,1)
		if p.ok and p.target==lab.target() and p.source=="":
			# For direct transfer, only the target's normal elements
			# are available from the water tutorial feed ports.
			if p.cost!=lab.bonds.molecule_cost(p.target):continue
			if int(p.cycles)<cycles:best=key;cycles=int(p.cycles)
	return best

func default_setting(t:String)->String:
	if t=="bond" and lesson_id=="factory":
		var key=mainline_program()
		if key!="":return key
	return super.default_setting(t)

# Reuse the player's actual solved water layout, never the tutorial's
# output/stock. The copied bond devices must bind a real verified program.
func water_transfer_layout()->Dictionary:
	if lab.stage()!="factory" or lab.target()!="water" or not lab.machine_records.has("water"):return {}
	var key=mainline_program()
	if key=="":return {}
	var original=layout if lesson_id=="water" else lab.machine_layouts.get("water",{})
	if original.is_empty():return {}
	var lesson=model.lesson("water")
	var practice=model.start(original,lesson.supply,lesson.context,lesson.goal)
	model.run(practice)
	if not practice.success:return {}
	var copy=model.clean_layout(original)
	var changed=false
	for k in copy:
		var d=copy[k]
		if d.type=="bond":
			var r=model.recipe(d,lesson.context)
			if r.get("target","")!="water":return {}
			d.setting=key;changed=true
		elif d.type=="input":
			# Limit the new run to the feed quantity used in the solved
			# practice, instead of pulling unlimited real raw materials.
			var runs=int(practice.boxes[k].runs)
			if runs>0:d.max_runs=runs
	return copy if changed else {}

func go_mainline():
	if lab.stage()!="factory":return
	var copied=water_transfer_layout()
	var already_real=lesson_id=="factory"
	if not already_real:load_lesson("factory")
	if not copied.is_empty():
		layout=copied;selected=Vector2i(-1,-1);changed_layout()
		side_tabs.current_tab=2
		status.text="已复制练习布局并绑定真实蓝图；请重新运行，再确认入库。"
	else:
		side_tabs.current_tab=2
		status.text="保存的练习布局未能重现达标结果；请重新完成练习，或使用主线供料。" if already_real else "已进入真实生产；布置设备后运行并确认入库。"

func load_campaign_template():
	if lesson_id!="factory":return
	var template=lab.guide_layout()
	if template.is_empty():return
	layout=template;selected=Vector2i(-1,-1);changed_layout()
	side_tabs.current_tab=2

func lesson_text(lesson:Dictionary,id:String)->String:
	var t=super.lesson_text(lesson,id)
	if id!="factory":
		t="这是独立练习，使用专用教学原料。练习产物不会进入真实库存，也不会增加主线进度。\n\n"+t
		if lab.stage()=="factory":t+="\n\n点击「转入主线」进入真实生产；完成水分子练习后可直接复制布局。"
	elif lab.stage()=="factory":
		t+="\n\n主线目标："+lab.guide().title+"\n"+lab.guide().hint+"\n点击「主线供料」载入供料器、传输带和入库机。将成键器放在第5列第5行（入库机左侧），朝右，选择刚保存的目标程序。可自行改变布局。"
	return t

func refresh_extra():
	super.refresh_extra()
	var in_main=lab.stage()=="factory"
	if buttons.has("campaign"):buttons.campaign.disabled=lesson_id!="factory" or not in_main
	if buttons.has("mainline"):
		var can_reuse=in_main and lab.target()=="water" and lab.machine_records.has("water") and mainline_program()!="" and not lab.machine_layouts.get("water",{}).is_empty()
		buttons.mainline.visible=in_main
		buttons.mainline.disabled=lesson_id=="factory" and not can_reuse
		buttons.mainline.text="复用水练习" if lesson_id=="factory" else "转入主线"
		if lesson_id=="water" and can_reuse:buttons.mainline.text="复制到主线"
	if is_instance_valid(mode_banner):
		if lesson_id!="factory":
			mode_banner.text="独立练习 · 教学输出不会入库，不计入主线。"
			if not runtime.is_empty() and runtime.success:mode_banner.text="练习通过！产物仍为教学模拟；点击转入主线，再运行并确认入库。" if in_main else "练习通过！教学产物不进入真实库存。"
			mode_banner.add_theme_color_override("font_color",lab.GOLD)
		else:
			mode_banner.text="真实库存 · 主线生产：%s" % lab.guide().title if in_main else "真实库存 · 自由生产"
			if not runtime.is_empty() and not runtime.output.is_empty():mode_banner.text+="  |  已输出，尚未入库！点击「确认生产入库」。"
			mode_banner.add_theme_color_override("font_color",lab.ACCENT)
	# Run tab must distinguish a simulated output from committed stock.
	if not runtime.is_empty():
		info.text=info.text.replace("已输出：","练习输出（不入库）：" if lesson_id!="factory" else "待确认入库：")

func commit():
	var id=lab.target()
	var before=int(lab.produced.get(id,0))
	var was_main=lab.stage()=="factory"
	super.commit()
	task_info.text=lesson_text(model.lesson(lesson_id),lesson_id)
	if lesson_id=="factory" and runtime.is_empty() and was_main:
		var after=int(lab.produced.get(id,0))
		if after>before:
			var finished=lab.stage()!="factory"
			status.text="主线入库 +%d U · %d/%d U%s"%[after-before,after,lab.QUOTAS[id]," · 任务完成！" if finished else ""]
			mode_banner.text=status.text+(" 下一步："+lab.guide().title if finished else "")
