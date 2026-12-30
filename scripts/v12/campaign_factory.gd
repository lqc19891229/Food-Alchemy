extends "res://scripts/v11/ui/factory_workbench.gd"

func add_top_controls(top:Node):
	super.add_top_controls(top)
	buttons.campaign=lab.compact_button(top,"主线供料",load_campaign_template)
	buttons.campaign.tooltip_text="载入供料与输出模板（可撤销），自行布置成键器并绑定目标蓝图。"

func load_campaign_template():
	if lesson_id!="factory":return
	var template=lab.guide_layout()
	if template.is_empty():return
	layout=template;selected=Vector2i(-1,-1);changed_layout()
	side_tabs.current_tab=2

func lesson_text(lesson:Dictionary,id:String)->String:
	var t=super.lesson_text(lesson,id)
	if id=="factory" and lab.stage()=="factory":
		t+="\n\n主线目标："+lab.guide().title+"\n"+lab.guide().hint+"\n点击「主线供料」载入供料器、传输带和入库机。将成键器放在第5列第5行（入库机左侧），朝右，选择刚保存的目标程序。可自行改变布局。"
	return t

func refresh_extra():
	super.refresh_extra()
	if buttons.has("campaign"):
		buttons.campaign.disabled=lesson_id!="factory" or lab.stage()!="factory"

func commit():
	super.commit()
	task_info.text=lesson_text(model.lesson(lesson_id),lesson_id)
