extends Button

var main: Node
var drop_kind := ""
var drop_index := -1


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return main != null and data is Dictionary and main.can_drop_card(data, drop_kind, drop_index)


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if main != null and data is Dictionary:
		main.handle_card_drop(data, drop_kind, drop_index)
