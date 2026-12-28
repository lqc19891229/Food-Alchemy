@tool
extends EditorPlugin
const Importer = preload("res://tools/data_importer.gd")
var result_dialog: AcceptDialog

func _enter_tree() -> void:
	add_tool_menu_item("Wok Express：导入 CSV 游戏数据",_import_data)
	add_tool_menu_item("Wok Express：检查 CSV 游戏数据",_check_data)
	result_dialog = AcceptDialog.new()
	result_dialog.title = "食神号 · CSV 数据"
	get_editor_interface().get_base_control().add_child(result_dialog)

func _exit_tree() -> void:
	remove_tool_menu_item("Wok Express：导入 CSV 游戏数据")
	remove_tool_menu_item("Wok Express：检查 CSV 游戏数据")
	if is_instance_valid(result_dialog): result_dialog.queue_free()

func _import_data() -> void:
	_run(false)

func _check_data() -> void:
	_run(true)

func _run(check_only: bool) -> void:
	var compiler := Importer.new()
	var result: Dictionary = compiler.compile() if check_only else compiler.import_tables()
	if not result.errors.is_empty():
		for problem in result.errors: push_error(problem)
		var lines: Array = result.errors.slice(0,8)
		result_dialog.dialog_text = "校验失败，未修改现有游戏资源。\n" + "\n".join(lines) + ("\n其余错误见 Output。" if result.errors.size()>8 else "")
	else:
		var db: Resource = result.data
		result_dialog.dialog_text = ("校验通过" if check_only else "导入成功；请重新运行游戏") + "\n%d 食材 · %d 菜谱 · %d 食客" % [db.catalog.size(),db.recipes.size(),db.guest_templates.size()]
		if not check_only: get_editor_interface().get_resource_filesystem().scan()
		print(result_dialog.dialog_text)
	result_dialog.popup_centered(Vector2i(650,230))
