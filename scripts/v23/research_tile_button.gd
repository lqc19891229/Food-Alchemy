extends Button
var token:String=""
func _get_drag_data(_at_position:Vector2)->Variant:
	if disabled or token.is_empty():return null
	var preview=Label.new()
	preview.text=text
	preview.add_theme_color_override("font_color",Color("#e5c58b"))
	set_drag_preview(preview)
	return {"research_tile":token}
