extends "res://scripts/v13/matrix_workbench.gd"
var guide_label:Label
var full_tools=false
var guide_toggle:Button

func setup(owner_lab):
	super.setup(owner_lab)
	var bar=lab.row(self,5);move_child(bar,1)
	guide_label=lab.wrap_label(bar,"",14,lab.GOLD);guide_label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	guide_toggle=lab.compact_button(bar,"完整工具",func():full_tools=not full_tools;refresh())
	refresh()

func water_step()->String:
	if product_id!="water" or lab.stage()!="research" or lab.target()!="water":return ""
	if draft.exported:return "save" if tested else "verify"
	if draft.sealed:return "export"
	if draft.atoms.is_empty():return "feed"
	for p in draft.atoms:
		if p.x<model.EXPORT_X:return "slide"
	return "seal"

func refresh():
	super.refresh()
	if not is_instance_valid(guide_label) or draft.is_empty():return
	var step=water_step()
	var hints={
		"feed":"1/6 · 供料：点击「供 O」，再点蓝色第1列的任意空格。",
		"slide":"2/6 · 移动：点击「平移分子」，点 O，再点同一行的绿色第5列。",
		"seal":"3/6 · 氢封端：扣除储备的两个 H，使氧成为水分子。",
		"export":"4/6 · 出料：确认目标分子，形成完整制造程序。",
		"verify":"5/6 · 运行验证：点击「快速验证」或播放，检查整条程序。",
		"save":"6/6 · 保存反应蓝图：工厂将使用你的程序生产真实水分子。"}
	guide_label.text=hints.get(step,"目标：用有限元素构建右侧参考骨架，封端、出料并验证。工厂使用保存的蓝图。")
	guide_toggle.visible=step!=""
	guide_toggle.text="简化引导" if full_tools else "完整工具"
	# Keep only the required next tool available in the first water lesson.
	# Playback/undo/target switching remain usable so players can experiment.
	for k in tools:
		tools[k].visible=step=="" or full_tools or k in ["feed:O","slide"]
		if step!="" and not full_tools:tools[k].disabled=not ((step=="feed" and k=="feed:O") or (step=="slide" and k=="slide"))
	if step!="" and not full_tools:
		actions.seal.disabled=step!="seal";actions.export.disabled=step!="export"
