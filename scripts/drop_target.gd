extends Panel
var accept_drop: Callable
var perform_drop: Callable
func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("uid") and accept_drop.is_valid() and bool(accept_drop.call(int(data.uid)))
func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if perform_drop.is_valid() and data is Dictionary and data.has("uid"):
		perform_drop.call(int(data.uid))
