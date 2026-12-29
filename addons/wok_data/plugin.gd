@tool
extends EditorPlugin
const Importer = preload("res://tools/data_importer.gd")
const Sync = preload("res://tools/resource_csv_sync.gd")
const RecipeEditor = preload("res://addons/wok_data/recipe_editor.gd")
var recipe_editor: Control
var result_dialog: AcceptDialog

func _enter_tree() -> void:
	recipe_editor = RecipeEditor.new()
	recipe_editor.ui_scale = get_editor_interface().get_editor_scale()
	recipe_editor.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	recipe_editor.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var main_screen := get_editor_interface().get_editor_main_screen()
	main_screen.add_child(recipe_editor)
	if not main_screen is Container:
		recipe_editor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	recipe_editor.hide()
	recipe_editor.data_saved.connect(func(): get_editor_interface().get_resource_filesystem().scan())
	recipe_editor.inspect_resource.connect(func(path):
		var resource := ResourceLoader.load(path)
		if resource!=null: get_editor_interface().edit_resource(resource))
	add_tool_menu_item("Wok Express：打开菜谱编辑器",func(): get_editor_interface().set_main_screen_editor(_get_plugin_name()))
	add_tool_menu_item("Wok Express：导入 CSV 游戏数据",_import_data)
	add_tool_menu_item("Wok Express：检查 CSV 游戏数据",_check_data)
	add_tool_menu_item("Wok Express：将 Resource 回写 CSV",_export_resources)
	result_dialog = AcceptDialog.new()
	result_dialog.title = "食神号 · CSV 数据"
	get_editor_interface().get_base_control().add_child(result_dialog)

func _exit_tree() -> void:
	remove_tool_menu_item("Wok Express：打开菜谱编辑器")
	if is_instance_valid(recipe_editor): recipe_editor.free()
	remove_tool_menu_item("Wok Express：导入 CSV 游戏数据")
	remove_tool_menu_item("Wok Express：检查 CSV 游戏数据")
	remove_tool_menu_item("Wok Express：将 Resource 回写 CSV")
	if is_instance_valid(result_dialog): result_dialog.free()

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

func _has_main_screen() -> bool:
	return true

func _get_plugin_name() -> String:
	return "菜谱"

func _get_plugin_icon() -> Texture2D:
	return get_editor_interface().get_base_control().get_theme_icon("FileAccess","EditorIcons")

func _make_visible(visible: bool) -> void:
	if is_instance_valid(recipe_editor):
		recipe_editor.visible = visible
		if visible and recipe_editor.is_node_ready(): recipe_editor._refresh_preview()

func _get_unsaved_status(for_scene: String) -> String:
	if for_scene=="" and is_instance_valid(recipe_editor) and recipe_editor.dirty:
		return "菜谱编辑器仍有未保存的 CSV 草稿，请回到「菜谱」页保存或重新载入。"
	return ""

func _save_external_data() -> void:
	if is_instance_valid(recipe_editor) and recipe_editor.dirty:
		recipe_editor._save()

func _export_resources() -> void:
	if is_instance_valid(recipe_editor) and recipe_editor.dirty:
		result_dialog.dialog_text = "菜谱编辑器有未保存的草稿，请先保存或重新载入，再回写 Resource。"
	else:
		var result := Sync.export_tables()
		if result.errors.is_empty():
			result_dialog.dialog_text = "独立食材、调料和菜谱 Resource 已回写 CSV 并同步索引。"
			get_editor_interface().get_resource_filesystem().scan()
			recipe_editor._reload()
		else:
			for problem in result.errors: push_error(problem)
			result_dialog.dialog_text = "回写失败：\n"+"\n".join(result.errors.slice(0,8))
	result_dialog.popup_centered(Vector2i(650,230))
