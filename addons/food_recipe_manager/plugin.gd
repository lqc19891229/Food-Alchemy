@tool
extends EditorPlugin

const MENU_TITLE="食物炼金术：食材与配方管理器"

func _enter_tree():
	add_tool_menu_item(MENU_TITLE,open_manager)

func _exit_tree():
	remove_tool_menu_item(MENU_TITLE)

func open_manager():
	EditorInterface.play_custom_scene("res://scenes/recipe_manager.tscn")
