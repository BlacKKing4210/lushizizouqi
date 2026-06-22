extends Node

var main_scene := preload("res://scenes/Main.tscn")


func _ready() -> void:
	var result_path := "res://tmp/smoke_test_result.txt"
	var main = main_scene.instantiate()
	add_child(main)
	await get_tree().process_frame
	main.battle_replay_delay = 0.001

	if main.players.is_empty():
		push_error("Smoke test failed: no players created.")
		_write_result(result_path, "FAIL no_players")
		get_tree().quit(1)
		return

	if main.players[0]["shop"].size() > 0:
		main._buy_shop_unit(0, 0)
	if main.players[0]["hand"].size() > 0:
		main._play_hand_unit(0, 0)
	main._on_refresh_pressed()

	for i in range(8):
		if main.reward_panel.visible and not main.reward_choices.is_empty():
			main._choose_reward(str(main.reward_choices[0]))
		main._on_end_turn_pressed()
		while main.battle_playing:
			await get_tree().process_frame
		var check := _check_state(main)
		if check != "OK":
			_write_result(result_path, "FAIL %s" % check)
			get_tree().quit(1)
			return
		if not main.players[0]["alive"]:
			break

	var message := "SMOKE_TEST_PASS round=%d player_alive=%s" % [main.round_num, str(main.players[0]["alive"])]
	print(message)
	_write_result(result_path, message)
	get_tree().quit(0)


func _check_state(main) -> String:
	for player in main.players:
		if int(player["gold"]) < 0:
			push_error("Smoke test failed: negative gold.")
			return "negative_gold"
		if int(player["health"]) < 0:
			push_error("Smoke test failed: negative health.")
			return "negative_health"
		if int(player["armor"]) < 0:
			push_error("Smoke test failed: negative armor.")
			return "negative_armor"
		if player["board"].size() > main.MAX_BOARD:
			push_error("Smoke test failed: board over max.")
			return "board_over_max"
		if player["hand"].size() > main.MAX_HAND:
			push_error("Smoke test failed: hand over max.")
			return "hand_over_max"
	return "OK"


func _write_result(path: String, message: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file != null:
		file.store_string(message)
