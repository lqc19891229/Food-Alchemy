extends Button
const Art = preload("res://scripts/art.gd")
const Food = preload("res://scripts/food_data.gd")
var item: Dictionary = {}
var drag_enabled := true

func setup(p_item: Dictionary, can_drag: bool, chosen: bool, font: Font, compact: bool = false) -> void:
	item = p_item
	drag_enabled = can_drag
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var tint := Color(p_item.get("color","efc27d"))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("252f36")
	normal.border_color = tint if chosen else tint.darkened(0.45)
	normal.set_border_width_all(3 if chosen else 1)
	normal.set_corner_radius_all(9)
	add_theme_stylebox_override("normal",normal)
	var hot: StyleBoxFlat = normal.duplicate()
	hot.bg_color = Color("3a474e")
	hot.border_color = tint
	add_theme_stylebox_override("hover",hot)
	add_theme_stylebox_override("pressed",hot)
	var artwork := Food.illustration(item)
	var image: Control
	if artwork!=null:
		var texture := TextureRect.new()
		texture.texture = artwork
		texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
		image = texture
	else:
		var art := Art.new()
		art.setup(item.key,tint,"food",0,item.get("shape",""))
		image = art
	image.position = Vector2(7,5)
	image.size = Vector2(size.x-14, size.y-45 if not compact else size.y-36)
	add_child(image)
	var name_label := Label.new()
	name_label.position = Vector2(3,size.y-41 if not compact else size.y-32)
	name_label.size = Vector2(size.x-6,21)
	name_label.text = item.name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_font_override("font",font)
	name_label.add_theme_font_size_override("font_size",16 if not compact else 14)
	name_label.add_theme_color_override("font_color",Color("f4eee0"))
	name_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	add_child(name_label)
	var sub := Label.new()
	sub.position = Vector2(2,size.y-20 if not compact else size.y-15)
	sub.size = Vector2(size.x-4,17)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.text = "%d分 · %d星" % [item.get("points",10),item.get("quality",1)] if item.kind == "dish" else ("待切配" if item.state == "raw" else ("已切配" if item.state == "cut" else ("调料" if item.kind == "spice" else "可烹饪")))
	sub.add_theme_font_override("font",font)
	sub.add_theme_font_size_override("font_size",12 if not compact else 10)
	sub.add_theme_color_override("font_color",tint)
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sub)
	tooltip_text = "%s\n风味：%s" % [item.name," / ".join(item.tags)]
	if item.kind == "dish" and item.has("ingredient_details"):
		var prepared: Array = []
		for detail in item.ingredient_details: prepared.append(detail.name)
		tooltip_text += "\n食材：" + " + ".join(prepared)
		tooltip_text += "\n%d 分 · %d次热加工 · %s" % [item.get("points",10),item.get("heat_steps",1),"经典菜谱" if item.get("recognized",false) else "创意料理"]

func _get_drag_data(_at_position: Vector2) -> Variant:
	if not drag_enabled or item.is_empty(): return null
	var preview := Label.new()
	preview.text = "▣  " + str(item.name)
	preview.add_theme_font_size_override("font_size",22)
	preview.add_theme_color_override("font_color",Color("fbe1a2"))
	preview.add_theme_color_override("font_outline_color",Color("14202a"))
	preview.add_theme_constant_override("outline_size",8)
	set_drag_preview(preview)
	return {"uid":item.uid}
