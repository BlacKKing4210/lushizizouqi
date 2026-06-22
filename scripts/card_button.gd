extends Button

var main: Node
var payload := {}
var drop_kind := ""
var drop_index := -1


func _get_drag_data(_at_position: Vector2) -> Variant:
	if payload.is_empty():
		return null
	var preview := Label.new()
	preview.text = text
	preview.custom_minimum_size = Vector2(116, 142)
	preview.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	preview.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	preview.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	preview.add_theme_font_size_override("font_size", 12)
	preview.add_theme_color_override("font_color", Color.html("#1f2933"))
	var box := StyleBoxFlat.new()
	box.bg_color = Color.html("#fff4bd")
	box.border_color = Color.html("#263238")
	box.set_border_width_all(3)
	box.set_corner_radius_all(8)
	preview.add_theme_stylebox_override("normal", box)
	set_drag_preview(preview)
	return payload


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return main != null and drop_kind != "" and data is Dictionary and main.can_drop_card(data, drop_kind, drop_index)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if main != null and data is Dictionary:
		main.handle_card_drop(data, drop_kind, drop_index)
