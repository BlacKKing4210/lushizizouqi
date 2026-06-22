extends Control

const CardButton := preload("res://scripts/card_button.gd")
const DropZone := preload("res://scripts/drop_zone.gd")
const PLAYER_COUNT := 8
const MAX_BOARD := 7
const MAX_HAND := 10
const BUY_COST := 3
const SELL_VALUE := 1
const REFRESH_COST := 1
const START_HEALTH := 30
const START_ARMOR := 10
const DAMAGE_CAP := 15
const SHOP_SIZES := {1: 3, 2: 4, 3: 4, 4: 5, 5: 5, 6: 6}
const UPGRADE_BASE := {1: 5, 2: 7, 3: 8, 4: 11, 5: 10}
const POOL_BY_TIER := {1: 16, 2: 15, 3: 13, 4: 11, 5: 9, 6: 7}

var rng := RandomNumberGenerator.new()
var players: Array = []
var unit_defs := {}
var pool := {}
var round_num := 1
var next_uid := 1
var selected_board_index := -1
var selected_player_index := 0
var reward_choices: Array = []
var reward_for_player := -1
var first_elimination_seen := false

var top_label: Label
var players_box: VBoxContainer
var shop_box: HBoxContainer
var board_box: HBoxContainer
var hand_box: HBoxContainer
var log_view: RichTextLabel
var selected_label: Label
var reward_panel: PanelContainer
var reward_box: HBoxContainer
var end_turn_button: Button
var freeze_button: Button
var upgrade_button: Button
var sell_zone: Button
var battle_panel: PanelContainer
var battle_title: Label
var battle_enemy_header: Label
var battle_player_header: Label
var battle_status: Label
var battle_result_label: Label
var battle_enemy_box: HBoxContainer
var battle_player_box: HBoxContainer
var battle_playing := false
var battle_replay_delay := 0.42

var tribe_colors := {
	"Seed": Color.html("#83c95b"),
	"Gear": Color.html("#8ab4d6"),
	"Bubble": Color.html("#6dd8d2"),
	"Ember": Color.html("#f58a5c"),
	"Coin": Color.html("#e7c857"),
	"Echo": Color.html("#b89de8"),
	"Neutral": Color.html("#d9d2c3")
}


func _ready() -> void:
	rng.randomize()
	_define_units()
	_build_ui()
	_new_game()


func _define_units() -> void:
	unit_defs = {
		"seed_runner": _def("Seed Runner", 1, 2, 2, "Seed", [], "End turn: gains +1 Health.", [{"trigger": "end_turn", "type": "buff_self", "attack": 0, "health": 1}]),
		"tin_guard": _def("Tin Guard", 1, 1, 4, "Gear", ["guard"], "Guard.", []),
		"bubble_wisp": _def("Bubble Wisp", 1, 2, 1, "Bubble", ["shield"], "Shield.", []),
		"ember_nibbler": _def("Ember Nibbler", 1, 3, 1, "Ember", [], "Battlecry: give a friendly unit +1 Attack.", [{"trigger": "battlecry", "type": "buff_random_friendly", "attack": 1, "health": 0}]),
		"coin_totem": _def("Coin Totem", 1, 1, 2, "Coin", [], "When you buy a unit, give a random friendly unit +1/+1.", [{"trigger": "after_buy", "type": "buff_random_friendly", "attack": 1, "health": 1}]),
		"echo_pebble": _def("Echo Pebble", 1, 1, 1, "Echo", [], "Death: summon a 1/1 Echo Shard.", [{"trigger": "deathrattle", "type": "summon", "unit": "echo_shard", "count": 1}]),
		"echo_shard": _def("Echo Shard", 1, 1, 1, "Echo", [], "Token.", [], true),
		"sprout_drummer": _def("Sprout Drummer", 2, 2, 3, "Seed", [], "Start combat: your Seed units gain +1/+1.", [{"trigger": "start_combat", "type": "buff_all", "tribe": "Seed", "attack": 1, "health": 1}]),
		"gear_magnet": _def("Gear Magnet", 2, 3, 2, "Gear", [], "Battlecry: give your Gear units +0/+2.", [{"trigger": "battlecry", "type": "buff_all", "tribe": "Gear", "attack": 0, "health": 2}]),
		"bubble_weaver": _def("Bubble Weaver", 2, 2, 4, "Bubble", [], "Battlecry: give a random friendly unit Shield.", [{"trigger": "battlecry", "type": "give_random_shield"}]),
		"ember_lancer": _def("Ember Lancer", 2, 5, 2, "Ember", [], "Start combat: gains +2 Attack.", [{"trigger": "start_combat", "type": "buff_self", "attack": 2, "health": 0}]),
		"coin_clerk": _def("Coin Clerk", 2, 2, 2, "Coin", [], "Start turn: gain 1 Gold.", [{"trigger": "start_turn", "type": "gain_gold", "amount": 1}]),
		"echo_caller": _def("Echo Caller", 2, 2, 2, "Echo", [], "Death: summon two Echo Shards.", [{"trigger": "deathrattle", "type": "summon", "unit": "echo_shard", "count": 2}]),
		"bloom_captain": _def("Bloom Captain", 3, 3, 5, "Seed", [], "When you buy a Seed, give your Seed units +1/+1.", [{"trigger": "after_buy_tribe", "tribe": "Seed", "type": "buff_all", "attack": 1, "health": 1}]),
		"bronze_bulwark": _def("Bronze Bulwark", 3, 3, 6, "Gear", ["guard", "shield"], "Guard. Shield.", []),
		"market_engine": _def("Market Engine", 3, 3, 4, "Coin", [], "After you refresh, gain 1 Gold.", [{"trigger": "after_refresh", "type": "gain_gold", "amount": 1}]),
		"flame_mentor": _def("Flame Mentor", 3, 4, 3, "Ember", [], "Battlecry: give a friendly unit +2/+2.", [{"trigger": "battlecry", "type": "buff_random_friendly", "attack": 2, "health": 2}]),
		"replica_cube": _def("Replica Cube", 3, 2, 5, "Echo", [], "Battlecry: add a plain copy of a friendly unit to your hand.", [{"trigger": "battlecry", "type": "copy_random_friendly_to_hand"}]),
		"shell_nursery": _def("Shell Nursery", 3, 2, 6, "Bubble", [], "Death: summon a 2/2 Guard Bubble Shell.", [{"trigger": "deathrattle", "type": "summon", "unit": "bubble_shell", "count": 1}]),
		"bubble_shell": _def("Bubble Shell", 2, 2, 2, "Bubble", ["guard"], "Token Guard.", [], true),
		"garden_colossus": _def("Garden Colossus", 4, 6, 6, "Seed", [], "End turn: give your board +1/+1.", [{"trigger": "end_turn", "type": "buff_all", "attack": 1, "health": 1}]),
		"arc_generator": _def("Arc Generator", 4, 4, 5, "Gear", [], "Start combat: your Gear units gain Shield.", [{"trigger": "start_combat", "type": "give_all_shield", "tribe": "Gear"}]),
		"gold_siphon": _def("Gold Siphon", 4, 5, 4, "Coin", [], "After you sell a unit, gain 1 Gold.", [{"trigger": "after_sell", "type": "gain_gold", "amount": 1}]),
		"echo_monarch": _def("Echo Monarch", 4, 4, 4, "Echo", [], "Death: summon a 4/4 Echo Guard.", [{"trigger": "deathrattle", "type": "summon", "unit": "echo_guard", "count": 1}]),
		"echo_guard": _def("Echo Guard", 4, 4, 4, "Echo", ["guard"], "Token Guard.", [], true),
		"blaze_oracle": _def("Blaze Oracle", 4, 6, 3, "Ember", [], "Start combat: deal 2 damage to a random enemy.", [{"trigger": "start_combat", "type": "deal_random_enemy", "amount": 2}]),
		"prism_keeper": _def("Prism Keeper", 5, 5, 8, "Bubble", ["shield"], "Shield. End turn: give a random friendly unit Shield.", [{"trigger": "end_turn", "type": "give_random_shield"}]),
		"foundry_core": _def("Foundry Core", 5, 7, 7, "Gear", [], "Your Gear units gain +2/+2 at start of combat.", [{"trigger": "start_combat", "type": "buff_all", "tribe": "Gear", "attack": 2, "health": 2}]),
		"vault_sage": _def("Vault Sage", 5, 4, 8, "Coin", [], "Start turn: gain 2 Gold.", [{"trigger": "start_turn", "type": "gain_gold", "amount": 2}]),
		"wildfire_core": _def("Wildfire Core", 5, 8, 5, "Ember", [], "Start combat: your Ember units gain +3 Attack.", [{"trigger": "start_combat", "type": "buff_all", "tribe": "Ember", "attack": 3, "health": 0}]),
		"world_seed": _def("World Seed", 6, 8, 12, "Seed", [], "End turn: give your board +2/+2.", [{"trigger": "end_turn", "type": "buff_all", "attack": 2, "health": 2}]),
		"mirror_sun": _def("Mirror Sun", 6, 6, 9, "Echo", [], "Start combat: summon a copy of your left-most unit.", [{"trigger": "start_combat", "type": "summon_copy_left"}]),
		"crown_of_bubbles": _def("Crown of Bubbles", 6, 7, 10, "Bubble", ["shield"], "Shield. Start combat: give all friendly units +1/+3.", [{"trigger": "start_combat", "type": "buff_all", "attack": 1, "health": 3}])
	}


func _def(unit_name: String, tier: int, attack: int, health: int, tribe: String, keywords: Array, text: String, effects: Array, token := false) -> Dictionary:
	return {
		"name": unit_name,
		"tier": tier,
		"attack": attack,
		"health": health,
		"tribe": tribe,
		"keywords": keywords,
		"text": text,
		"effects": effects,
		"token": token
	}


func _build_ui() -> void:
	var root := MarginContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("margin_left", 14)
	root.add_theme_constant_override("margin_right", 14)
	root.add_theme_constant_override("margin_top", 12)
	root.add_theme_constant_override("margin_bottom", 12)
	add_child(root)

	var main := VBoxContainer.new()
	main.add_theme_constant_override("separation", 10)
	root.add_child(main)

	top_label = Label.new()
	top_label.custom_minimum_size = Vector2(0, 46)
	top_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_label.add_theme_font_size_override("font_size", 19)
	top_label.add_theme_color_override("font_color", Color.html("#172033"))
	top_label.add_theme_stylebox_override("normal", _style(Color.html("#f7f1d5"), Color.html("#263238"), 3, 8))
	main.add_child(top_label)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	main.add_child(body)

	var center := VBoxContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.add_theme_constant_override("separation", 10)
	body.add_child(center)

	var board_title := _section_label("Your Board", "7 slots. Drag shop or hand cards here.")
	center.add_child(board_title)

	board_box = HBoxContainer.new()
	board_box.alignment = BoxContainer.ALIGNMENT_CENTER
	board_box.add_theme_constant_override("separation", 6)
	center.add_child(board_box)

	var shop_header := HBoxContainer.new()
	shop_header.add_theme_constant_override("separation", 8)
	center.add_child(shop_header)
	shop_header.add_child(_section_label("Shop", "Drag to board to buy and play. Drag to hand to keep."))

	var actions := HBoxContainer.new()
	actions.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.alignment = BoxContainer.ALIGNMENT_END
	actions.add_theme_constant_override("separation", 8)
	shop_header.add_child(actions)
	actions.add_child(_action_button("Refresh -1", _on_refresh_pressed))
	freeze_button = _action_button("Freeze", _on_freeze_pressed)
	actions.add_child(freeze_button)
	upgrade_button = _action_button("Upgrade", _on_upgrade_pressed)
	actions.add_child(upgrade_button)
	end_turn_button = _action_button("Fight", _on_end_turn_pressed)
	end_turn_button.custom_minimum_size = Vector2(132, 48)
	end_turn_button.add_theme_stylebox_override("normal", _style(Color.html("#ffb84d"), Color.html("#5f3300"), 3, 8))
	end_turn_button.add_theme_stylebox_override("hover", _style(Color.html("#ffc766"), Color.html("#5f3300"), 3, 8))
	actions.add_child(end_turn_button)

	shop_box = HBoxContainer.new()
	shop_box.alignment = BoxContainer.ALIGNMENT_CENTER
	shop_box.add_theme_constant_override("separation", 7)
	center.add_child(shop_box)

	var hand_title := _section_label("Hand", "Drop shop cards here to buy without playing.")
	center.add_child(hand_title)

	hand_box = HBoxContainer.new()
	hand_box.alignment = BoxContainer.ALIGNMENT_CENTER
	hand_box.add_theme_constant_override("separation", 6)
	center.add_child(hand_box)

	sell_zone = DropZone.new()
	sell_zone.main = self
	sell_zone.drop_kind = "sell"
	sell_zone.text = "SELL ZONE: drag a board unit here for +1 Gold"
	sell_zone.custom_minimum_size = Vector2(0, 44)
	sell_zone.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sell_zone.add_theme_font_size_override("font_size", 15)
	_apply_button_text_theme(sell_zone)
	sell_zone.add_theme_stylebox_override("normal", _style(Color.html("#ffd099"), Color.html("#8a3a12"), 3, 8))
	sell_zone.add_theme_stylebox_override("hover", _style(Color.html("#ffb86d"), Color.html("#8a3a12"), 4, 8))
	center.add_child(sell_zone)

	selected_label = Label.new()
	selected_label.custom_minimum_size = Vector2(0, 34)
	selected_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	selected_label.add_theme_font_size_override("font_size", 14)
	selected_label.add_theme_color_override("font_color", Color.html("#263238"))
	center.add_child(selected_label)

	var side := VBoxContainer.new()
	side.custom_minimum_size = Vector2(230, 0)
	side.size_flags_vertical = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 8)
	body.add_child(side)

	players_box = VBoxContainer.new()
	players_box.add_theme_constant_override("separation", 5)
	side.add_child(players_box)

	var log_title := _section_label("Round Log", "Combat and economy events.")
	side.add_child(log_title)

	log_view = RichTextLabel.new()
	log_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	log_view.fit_content = false
	log_view.scroll_following = true
	log_view.bbcode_enabled = false
	log_view.add_theme_font_size_override("normal_font_size", 12)
	log_view.add_theme_color_override("default_color", Color.html("#1f2933"))
	log_view.add_theme_stylebox_override("normal", _style(Color.html("#f7fbff"), Color.html("#9db2bd"), 2, 8))
	side.add_child(log_view)

	_build_reward_panel()
	_build_battle_panel()


func _section_label(title: String, hint: String) -> Label:
	var label := Label.new()
	label.text = "%s  -  %s" % [title, hint]
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("font_size", 15)
	label.add_theme_color_override("font_color", Color.html("#24313a"))
	return label


func _build_reward_panel() -> void:
	reward_panel = PanelContainer.new()
	reward_panel.visible = false
	reward_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	reward_panel.custom_minimum_size = Vector2(720, 280)
	reward_panel.add_theme_stylebox_override("panel", _style(Color.html("#fff4bd"), Color.html("#3d2a16"), 4, 8))
	add_child(reward_panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	reward_panel.add_child(outer)

	var title := Label.new()
	title.text = "Triple Reward"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color.html("#172033"))
	outer.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Choose one higher-tier unit for your hand."
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 14)
	subtitle.add_theme_color_override("font_color", Color.html("#3d4a4f"))
	outer.add_child(subtitle)

	reward_box = HBoxContainer.new()
	reward_box.add_theme_constant_override("separation", 10)
	reward_box.alignment = BoxContainer.ALIGNMENT_CENTER
	outer.add_child(reward_box)


func _build_battle_panel() -> void:
	battle_panel = PanelContainer.new()
	battle_panel.visible = false
	battle_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	battle_panel.add_theme_stylebox_override("panel", _style(Color.html("#f3f8ec"), Color.html("#1f3a4a"), 4, 10))
	add_child(battle_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	battle_panel.add_child(margin)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 8)
	margin.add_child(outer)

	battle_title = Label.new()
	battle_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	battle_title.add_theme_font_size_override("font_size", 23)
	battle_title.add_theme_color_override("font_color", Color.html("#102027"))
	outer.add_child(battle_title)

	battle_enemy_header = _battle_header_label("Opponent")
	outer.add_child(battle_enemy_header)

	battle_enemy_box = HBoxContainer.new()
	battle_enemy_box.alignment = BoxContainer.ALIGNMENT_CENTER
	battle_enemy_box.add_theme_constant_override("separation", 7)
	outer.add_child(battle_enemy_box)

	battle_status = Label.new()
	battle_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	battle_status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	battle_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	battle_status.add_theme_font_size_override("font_size", 17)
	battle_status.add_theme_color_override("font_color", Color.html("#111827"))
	battle_status.custom_minimum_size = Vector2(0, 58)
	battle_status.add_theme_stylebox_override("normal", _style(Color.html("#fff5cc"), Color.html("#5f4b00"), 3, 8))
	outer.add_child(battle_status)

	battle_player_header = _battle_header_label("Your Board")
	outer.add_child(battle_player_header)

	battle_player_box = HBoxContainer.new()
	battle_player_box.alignment = BoxContainer.ALIGNMENT_CENTER
	battle_player_box.add_theme_constant_override("separation", 7)
	outer.add_child(battle_player_box)

	battle_result_label = Label.new()
	battle_result_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	battle_result_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	battle_result_label.add_theme_font_size_override("font_size", 16)
	battle_result_label.add_theme_color_override("font_color", Color.html("#172033"))
	battle_result_label.custom_minimum_size = Vector2(0, 38)
	outer.add_child(battle_result_label)


func _battle_header_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.custom_minimum_size = Vector2(0, 34)
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color.html("#172033"))
	label.add_theme_stylebox_override("normal", _style(Color.html("#dcecf4"), Color.html("#42606f"), 2, 8))
	return label


func _action_button(label: String, callback: Callable) -> Button:
	var button := Button.new()
	button.text = label
	button.custom_minimum_size = Vector2(118, 46)
	button.add_theme_font_size_override("font_size", 15)
	_apply_button_text_theme(button)
	button.add_theme_stylebox_override("normal", _style(Color.html("#ffe082"), Color.html("#6b4d00"), 2, 8))
	button.add_theme_stylebox_override("hover", _style(Color.html("#ffd45a"), Color.html("#6b4d00"), 2, 8))
	button.pressed.connect(callback)
	return button


func _apply_button_text_theme(button: Button) -> void:
	button.add_theme_color_override("font_color", Color.html("#172033"))
	button.add_theme_color_override("font_hover_color", Color.html("#111827"))
	button.add_theme_color_override("font_pressed_color", Color.html("#111827"))
	button.add_theme_color_override("font_focus_color", Color.html("#111827"))
	button.add_theme_color_override("font_disabled_color", Color.html("#5f6b73"))


func _new_game() -> void:
	round_num = 1
	next_uid = 1
	selected_board_index = -1
	reward_panel.visible = false
	first_elimination_seen = false
	players.clear()
	_reset_pool()

	for i in range(PLAYER_COUNT):
		var player := {
			"name": "You" if i == 0 else "AI %d" % i,
			"human": i == 0,
			"health": START_HEALTH,
			"armor": START_ARMOR,
			"tier": 1,
			"upgrade_cost": UPGRADE_BASE[1],
			"gold": 0,
			"board": [],
			"hand": [],
			"shop": [],
			"frozen": false,
			"alive": true,
			"rank": 0,
			"last_opponent": -1
		}
		players.append(player)

	for i in range(PLAYER_COUNT):
		_start_recruit(i)

	_log("New game started. Build a board, then press Fight.")
	_update_ui()


func _reset_pool() -> void:
	pool.clear()
	for id in unit_defs.keys():
		var def: Dictionary = unit_defs[id]
		if def.get("token", false):
			continue
		pool[id] = POOL_BY_TIER.get(def["tier"], 7)


func _start_recruit(player_index: int) -> void:
	var player: Dictionary = players[player_index]
	if not player["alive"]:
		return
	player["gold"] = min(10, round_num + 2)
	if round_num > 1 and player["tier"] < 6:
		player["upgrade_cost"] = max(0, int(player["upgrade_cost"]) - 1)
	_apply_board_trigger(player_index, "start_turn", {})
	if not player["frozen"] or player["shop"].is_empty():
		_refresh_shop(player_index, true)
	else:
		player["frozen"] = false


func _refresh_shop(player_index: int, free := false) -> bool:
	var player: Dictionary = players[player_index]
	if not free:
		if player["gold"] < REFRESH_COST:
			_log("Not enough Gold to refresh.")
			return false
		player["gold"] -= REFRESH_COST

	var shop_size: int = SHOP_SIZES[player["tier"]]
	player["shop"] = []
	for i in range(shop_size):
		var picked := _pick_shop_unit(player["tier"])
		if picked != "":
			player["shop"].append(picked)
	_apply_board_trigger(player_index, "after_refresh", {})
	return true


func _pick_shop_unit(tier: int) -> String:
	var candidates := []
	for id in pool.keys():
		var def: Dictionary = unit_defs[id]
		if def["tier"] <= tier and int(pool[id]) > 0:
			for i in range(int(pool[id])):
				candidates.append(id)
	if candidates.is_empty():
		return ""
	return candidates[rng.randi_range(0, candidates.size() - 1)]


func _buy_shop_unit(player_index: int, shop_index: int) -> void:
	var player: Dictionary = players[player_index]
	if not player["alive"] or reward_panel.visible:
		return
	if shop_index < 0 or shop_index >= player["shop"].size():
		return
	if player["gold"] < BUY_COST:
		_log("Not enough Gold to buy.")
		return
	if player["hand"].size() >= MAX_HAND:
		_log("Your hand is full.")
		return

	var unit_id: String = player["shop"][shop_index]
	if pool.get(unit_id, 0) <= 0:
		_log("That unit is no longer in the shared pool.")
		player["shop"].remove_at(shop_index)
		_update_ui()
		return

	player["gold"] -= BUY_COST
	pool[unit_id] -= 1
	player["shop"].remove_at(shop_index)
	player["hand"].append(_make_unit(unit_id))
	_log("%s bought %s." % [player["name"], unit_defs[unit_id]["name"]])
	_apply_board_trigger(player_index, "after_buy", {"bought_id": unit_id, "tribe": unit_defs[unit_id]["tribe"]})
	_check_triples(player_index)
	_update_ui()


func _play_hand_unit(player_index: int, hand_index: int, target_index := -1) -> void:
	var player: Dictionary = players[player_index]
	if not player["alive"] or reward_panel.visible:
		return
	if hand_index < 0 or hand_index >= player["hand"].size():
		return
	if player["board"].size() >= MAX_BOARD:
		_log("Your board is full.")
		return

	var unit: Dictionary = player["hand"][hand_index]
	player["hand"].remove_at(hand_index)
	if target_index >= 0 and target_index <= player["board"].size():
		player["board"].insert(target_index, unit)
	else:
		player["board"].append(unit)
	_log("%s played %s." % [player["name"], _unit_title(unit)])
	_apply_unit_trigger(player_index, unit, "battlecry", {})
	_apply_board_trigger(player_index, "after_play", {"played_id": unit["def_id"], "tribe": unit_defs[unit["def_id"]]["tribe"]})
	if unit.get("reward_pending", false):
		unit["reward_pending"] = false
		_start_reward(player_index)
	_check_triples(player_index)
	_update_ui()


func _move_board_unit(player_index: int, from_index: int, to_index: int) -> void:
	var player: Dictionary = players[player_index]
	var board: Array = player["board"]
	if from_index < 0 or from_index >= board.size():
		return
	to_index = clamp(to_index, 0, max(0, board.size() - 1))
	if from_index == to_index:
		return
	var unit: Dictionary = board[from_index]
	board.remove_at(from_index)
	if from_index < to_index:
		to_index -= 1
	board.insert(to_index, unit)
	selected_board_index = to_index
	_log("Moved %s to slot %d." % [_unit_title(unit), to_index + 1])
	_update_ui()


func _sell_board_unit(player_index: int, board_index: int) -> void:
	var player: Dictionary = players[player_index]
	if not player["alive"] or board_index < 0 or board_index >= player["board"].size():
		return
	var unit: Dictionary = player["board"][board_index]
	player["board"].remove_at(board_index)
	player["gold"] = min(10, int(player["gold"]) + SELL_VALUE)
	_return_to_pool(unit)
	selected_board_index = -1
	_log("%s sold %s." % [player["name"], _unit_title(unit)])
	_apply_board_trigger(player_index, "after_sell", {"sold_id": unit["def_id"], "tribe": unit_defs[unit["def_id"]]["tribe"]})
	_update_ui()


func _return_to_pool(unit: Dictionary) -> void:
	var id: String = unit["def_id"]
	if unit_defs[id].get("token", false):
		return
	if not pool.has(id):
		pool[id] = 0
	pool[id] += 3 if unit.get("golden", false) else 1


func _make_unit(def_id: String, golden := false) -> Dictionary:
	var def: Dictionary = unit_defs[def_id]
	var unit := {
		"uid": next_uid,
		"def_id": def_id,
		"attack": int(def["attack"]) * (2 if golden else 1),
		"health": int(def["health"]) * (2 if golden else 1),
		"keywords": def.get("keywords", []).duplicate(),
		"golden": golden,
		"reward_pending": golden,
		"temp": false
	}
	next_uid += 1
	return unit


func _unit_title(unit: Dictionary) -> String:
	return ("%s%s" % [unit_defs[unit["def_id"]]["name"], " +" if unit.get("golden", false) else ""])


func _unit_text(unit: Dictionary, context := "") -> String:
	var def: Dictionary = unit_defs[unit["def_id"]]
	var keywords: Array = unit.get("keywords", [])
	var key_text := ""
	if not keywords.is_empty():
		key_text = "\n%s" % " | ".join(keywords)
	var golden := " GOLD" if unit.get("golden", false) else ""
	var suffix := "\n%s" % context if context != "" else ""
	return "%s%s\nT%d %s\nATK %d  HP %d%s\n%s%s" % [
		def["name"],
		golden,
		def["tier"],
		def["tribe"],
		unit["attack"],
		unit["health"],
		key_text,
		_short_effect_text(str(def["text"])),
		suffix
	]


func _short_effect_text(text: String) -> String:
	var compact := text.replace("Battlecry:", "Play:").replace("Start combat:", "Start:").replace("End turn:", "End:")
	compact = compact.replace("random friendly unit", "random ally")
	compact = compact.replace("friendly units", "allies")
	if compact.length() > 42:
		compact = compact.substr(0, 39) + "..."
	return compact


func _check_triples(player_index: int) -> void:
	var player: Dictionary = players[player_index]
	var by_id := {}
	for area in ["board", "hand"]:
		for i in range(player[area].size()):
			var unit: Dictionary = player[area][i]
			if unit.get("golden", false):
				continue
			if unit_defs[unit["def_id"]].get("token", false):
				continue
			if not by_id.has(unit["def_id"]):
				by_id[unit["def_id"]] = []
			by_id[unit["def_id"]].append({"area": area, "index": i, "unit": unit})

	for id in by_id.keys():
		var matches: Array = by_id[id]
		if matches.size() >= 3 and player["hand"].size() < MAX_HAND:
			matches = matches.slice(0, 3)
			var best_attack := 0
			var best_health := 0
			for item in matches:
				best_attack = max(best_attack, int(item["unit"]["attack"]))
				best_health = max(best_health, int(item["unit"]["health"]))
			for area in ["board", "hand"]:
				var indices := []
				for item in matches:
					if item["area"] == area:
						indices.append(item["index"])
				indices.sort()
				indices.reverse()
				for idx in indices:
					player[area].remove_at(idx)
			var golden := _make_unit(id, true)
			golden["attack"] = max(golden["attack"], best_attack * 2)
			golden["health"] = max(golden["health"], best_health * 2)
			player["hand"].append(golden)
			_log("Triple! %s created a golden %s." % [player["name"], unit_defs[id]["name"]])
			_pulse_ui()
			break


func _start_reward(player_index: int) -> void:
	var player: Dictionary = players[player_index]
	var tier: int = min(6, int(player["tier"]) + 1)
	var choices := []
	var attempts := 0
	while choices.size() < 3 and attempts < 80:
		attempts += 1
		var id := _pick_shop_unit(tier)
		if id != "" and not choices.has(id):
			choices.append(id)
	if choices.is_empty():
		return
	if player["human"]:
		reward_for_player = player_index
		reward_choices = choices
		_show_reward_panel()
	else:
		var best: String = str(choices[0])
		for id in choices:
			var candidate: String = str(id)
			if _unit_score(candidate, player_index) > _unit_score(best, player_index):
				best = candidate
		player["hand"].append(_make_unit(best))
		_log("%s discovered %s." % [player["name"], unit_defs[best]["name"]])


func _show_reward_panel() -> void:
	for child in reward_box.get_children():
		child.queue_free()
	for i in range(reward_choices.size()):
		var id: String = reward_choices[i]
		var button := Button.new()
		button.custom_minimum_size = Vector2(210, 170)
		button.text = _unit_text(_make_preview_unit(id), "Choose")
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.add_theme_font_size_override("font_size", 12)
		_apply_button_text_theme(button)
		button.add_theme_stylebox_override("normal", _card_style(id, false))
		button.add_theme_stylebox_override("hover", _card_style(id, true))
		button.pressed.connect(func(): _choose_reward(id))
		reward_box.add_child(button)
	reward_panel.visible = true


func _choose_reward(id: String) -> void:
	var player: Dictionary = players[reward_for_player]
	if player["hand"].size() < MAX_HAND:
		player["hand"].append(_make_unit(id))
		_log("Reward chosen: %s." % unit_defs[id]["name"])
	reward_panel.visible = false
	reward_choices.clear()
	reward_for_player = -1
	_update_ui()


func _make_preview_unit(def_id: String) -> Dictionary:
	var def: Dictionary = unit_defs[def_id]
	return {"def_id": def_id, "attack": def["attack"], "health": def["health"], "keywords": def.get("keywords", []), "golden": false}


func _apply_board_trigger(player_index: int, trigger: String, context: Dictionary) -> void:
	var player: Dictionary = players[player_index]
	var snapshot: Array = player["board"].duplicate()
	for unit in snapshot:
		_apply_unit_trigger(player_index, unit, trigger, context)


func _apply_unit_trigger(player_index: int, unit: Dictionary, trigger: String, context: Dictionary) -> void:
	var def: Dictionary = unit_defs[unit["def_id"]]
	for effect in def.get("effects", []):
		if effect.get("trigger", "") == trigger:
			_apply_recruit_effect(player_index, unit, effect, context)
		elif trigger == "after_buy" and effect.get("trigger", "") == "after_buy_tribe" and context.get("tribe", "") == effect.get("tribe", ""):
			_apply_recruit_effect(player_index, unit, effect, context)


func _apply_recruit_effect(player_index: int, source_unit: Dictionary, effect: Dictionary, _context: Dictionary) -> void:
	var player: Dictionary = players[player_index]
	var amount_scale: int = 2 if source_unit.get("golden", false) else 1
	match effect.get("type", ""):
		"buff_self":
			_buff_unit(source_unit, int(effect.get("attack", 0)) * amount_scale, int(effect.get("health", 0)) * amount_scale)
		"buff_all":
			for unit in player["board"]:
				if _matches_tribe(unit, effect.get("tribe", "")):
					_buff_unit(unit, int(effect.get("attack", 0)) * amount_scale, int(effect.get("health", 0)) * amount_scale)
		"buff_random_friendly":
			var target: Dictionary = _random_friendly(player)
			if not target.is_empty():
				_buff_unit(target, int(effect.get("attack", 0)) * amount_scale, int(effect.get("health", 0)) * amount_scale)
		"gain_gold":
			player["gold"] = min(10, int(player["gold"]) + int(effect.get("amount", 0)) * amount_scale)
		"give_random_shield":
			var shield_target: Dictionary = _random_friendly(player)
			if not shield_target.is_empty() and not shield_target["keywords"].has("shield"):
				shield_target["keywords"].append("shield")
		"copy_random_friendly_to_hand":
			if player["hand"].size() < MAX_HAND:
				var copy_target: Dictionary = _random_friendly(player)
				if not copy_target.is_empty():
					var copy: Dictionary = _make_unit(copy_target["def_id"])
					copy["attack"] = unit_defs[copy["def_id"]]["attack"]
					copy["health"] = unit_defs[copy["def_id"]]["health"]
					player["hand"].append(copy)


func _random_friendly(player: Dictionary) -> Dictionary:
	if player["board"].is_empty():
		return {}
	return player["board"][rng.randi_range(0, player["board"].size() - 1)]


func _matches_tribe(unit: Dictionary, tribe: String) -> bool:
	return tribe == "" or unit_defs[unit["def_id"]]["tribe"] == tribe


func _buff_unit(unit: Dictionary, attack: int, health: int) -> void:
	unit["attack"] = int(unit["attack"]) + attack
	unit["health"] = max(1, int(unit["health"]) + health)


func _on_refresh_pressed() -> void:
	_refresh_shop(0)
	_update_ui()


func can_drop_card(data: Dictionary, drop_kind: String, drop_index: int) -> bool:
	if reward_panel.visible or battle_playing:
		return false
	var source: String = data.get("source", "")
	if drop_kind == "sell":
		return source == "board"
	if drop_kind == "board":
		if source == "hand":
			return players[0]["board"].size() < MAX_BOARD
		if source == "shop":
			return players[0]["gold"] >= BUY_COST and players[0]["board"].size() < MAX_BOARD and players[0]["hand"].size() < MAX_HAND
		if source == "board":
			return drop_index >= 0
	if drop_kind == "hand":
		return source == "shop" and players[0]["gold"] >= BUY_COST and players[0]["hand"].size() < MAX_HAND
	return false


func handle_card_drop(data: Dictionary, drop_kind: String, drop_index: int) -> void:
	var source: String = data.get("source", "")
	var source_index: int = int(data.get("index", -1))
	if drop_kind == "sell" and source == "board":
		_sell_board_unit(0, source_index)
	elif drop_kind == "board" and source == "hand":
		_play_hand_unit(0, source_index, drop_index)
	elif drop_kind == "board" and source == "board":
		_move_board_unit(0, source_index, drop_index)
	elif drop_kind == "board" and source == "shop":
		var before_hand: int = players[0]["hand"].size()
		_buy_shop_unit(0, source_index)
		if players[0]["hand"].size() > before_hand and players[0]["board"].size() < MAX_BOARD:
			_play_hand_unit(0, players[0]["hand"].size() - 1, drop_index)
	elif drop_kind == "hand" and source == "shop":
		_buy_shop_unit(0, source_index)


func _on_freeze_pressed() -> void:
	var player: Dictionary = players[0]
	player["frozen"] = not bool(player["frozen"])
	_log("Shop frozen." if player["frozen"] else "Shop unfrozen.")
	_update_ui()


func _on_upgrade_pressed() -> void:
	var player: Dictionary = players[0]
	if player["tier"] >= 6:
		_log("Already at max Tavern Tier.")
		return
	if player["gold"] < player["upgrade_cost"]:
		_log("Not enough Gold to upgrade.")
		return
	player["gold"] -= player["upgrade_cost"]
	player["tier"] += 1
	if player["tier"] < 6:
		player["upgrade_cost"] = UPGRADE_BASE[player["tier"]]
	_log("Upgraded to Tavern Tier %d." % player["tier"])
	_update_ui()


func _on_sell_selected_pressed() -> void:
	_sell_board_unit(0, selected_board_index)


func _on_move_left_pressed() -> void:
	var board: Array = players[0]["board"]
	if selected_board_index > 0 and selected_board_index < board.size():
		var unit = board[selected_board_index]
		board.remove_at(selected_board_index)
		selected_board_index -= 1
		board.insert(selected_board_index, unit)
		_update_ui()


func _on_move_right_pressed() -> void:
	var board: Array = players[0]["board"]
	if selected_board_index >= 0 and selected_board_index < board.size() - 1:
		var unit = board[selected_board_index]
		board.remove_at(selected_board_index)
		selected_board_index += 1
		board.insert(selected_board_index, unit)
		_update_ui()


func _on_end_turn_pressed() -> void:
	if reward_panel.visible:
		return
	if battle_playing:
		return
	battle_playing = true
	end_turn_button.disabled = true
	for i in range(1, PLAYER_COUNT):
		_ai_take_turn(i)
	for i in range(PLAYER_COUNT):
		if players[i]["alive"]:
			_apply_board_trigger(i, "end_turn", {})
	var player_battle: Dictionary = _run_combat_round()
	if not player_battle.is_empty():
		await _play_battle_replay(player_battle)
	round_num += 1
	selected_board_index = -1
	for i in range(PLAYER_COUNT):
		if players[i]["alive"]:
			_start_recruit(i)
	battle_playing = false
	_update_ui()


func _ai_take_turn(player_index: int) -> void:
	var player: Dictionary = players[player_index]
	if not player["alive"]:
		return
	if player["tier"] < 6 and player["gold"] >= player["upgrade_cost"] and (round_num in [3, 5, 7] or player["health"] + player["armor"] > 24 and round_num > 4):
		player["gold"] -= player["upgrade_cost"]
		player["tier"] += 1
		if player["tier"] < 6:
			player["upgrade_cost"] = UPGRADE_BASE[player["tier"]]
		_refresh_shop(player_index, true)

	var safety := 0
	while player["gold"] >= BUY_COST and safety < 8:
		safety += 1
		if player["shop"].is_empty():
			_refresh_shop(player_index, true)
		var best_index := _best_shop_index(player_index)
		if best_index == -1:
			break
		if player["hand"].size() >= MAX_HAND and player["board"].size() >= MAX_BOARD:
			break
		_buy_shop_unit(player_index, best_index)
		_ai_play_hand(player_index)
		if player["gold"] >= REFRESH_COST and player["shop"].size() <= 1:
			_refresh_shop(player_index)
	_ai_play_hand(player_index)
	_ai_trim_board(player_index)


func _ai_play_hand(player_index: int) -> void:
	var player: Dictionary = players[player_index]
	var guard := 0
	while player["hand"].size() > 0 and player["board"].size() < MAX_BOARD and guard < 12:
		guard += 1
		var best := 0
		for i in range(player["hand"].size()):
			if _instance_score(player["hand"][i]) > _instance_score(player["hand"][best]):
				best = i
		_play_hand_unit(player_index, best)


func _ai_trim_board(player_index: int) -> void:
	var player: Dictionary = players[player_index]
	while player["board"].size() > MAX_BOARD:
		var worst := 0
		for i in range(player["board"].size()):
			if _instance_score(player["board"][i]) < _instance_score(player["board"][worst]):
				worst = i
		_sell_board_unit(player_index, worst)


func _best_shop_index(player_index: int) -> int:
	var player: Dictionary = players[player_index]
	var best := -1
	var best_score := -99999.0
	for i in range(player["shop"].size()):
		var id: String = player["shop"][i]
		var score := _unit_score(id, player_index)
		if score > best_score:
			best = i
			best_score = score
	return best


func _unit_score(id: String, player_index: int) -> float:
	var def: Dictionary = unit_defs[id]
	var score := float(def["attack"] + def["health"]) + float(def["tier"]) * 2.5
	var player: Dictionary = players[player_index]
	for unit in player["board"]:
		if unit["def_id"] == id:
			score += 5.0
		if unit_defs[unit["def_id"]]["tribe"] == def["tribe"]:
			score += 1.2
	return score


func _instance_score(unit: Dictionary) -> float:
	var def: Dictionary = unit_defs[unit["def_id"]]
	var score := float(unit["attack"] + unit["health"]) + float(def["tier"]) * 2.0
	if unit.get("keywords", []).has("shield"):
		score += 2.0
	if unit.get("keywords", []).has("guard"):
		score += 1.5
	if unit.get("golden", false):
		score += 5.0
	return score


func _run_combat_round() -> Dictionary:
	var alive: Array = []
	for i in range(PLAYER_COUNT):
		if players[i]["alive"]:
			alive.append(i)
	if alive.size() <= 1:
		return {}

	alive.shuffle()
	var pairs: Array = []
	var ghost: int = -1
	if alive.size() % 2 == 1:
		ghost = _latest_eliminated_player()
		alive.pop_back()
	for i in range(0, alive.size(), 2):
		pairs.append([alive[i], alive[i + 1]])
	if ghost != -1 and not alive.is_empty():
		pairs.append([alive[0], ghost])

	var player_battle := {}
	for pair in pairs:
		var a: int = pair[0]
		var b: int = pair[1]
		var result: Dictionary = _simulate_battle(a, b, a == 0 or b == 0)
		if a == 0 or b == 0:
			player_battle = result
		_apply_battle_result(a, b, result)
	_assign_ranks()
	return player_battle


func _latest_eliminated_player() -> int:
	var candidate: int = -1
	var lowest_rank: int = 999
	for i in range(PLAYER_COUNT):
		if not players[i]["alive"] and players[i]["rank"] < lowest_rank:
			lowest_rank = players[i]["rank"]
			candidate = i
	return candidate


func _simulate_battle(a_index: int, b_index: int, show_log: bool) -> Dictionary:
	var local_rng := RandomNumberGenerator.new()
	local_rng.seed = int(round_num * 10000 + a_index * 101 + b_index * 17)
	var a_board: Array = _battle_copy(players[a_index]["board"])
	var b_board: Array = _battle_copy(players[b_index]["board"])
	var log_lines: Array = []
	var frames: Array = []
	if show_log:
		log_lines.append("Round %d: %s vs %s" % [round_num, players[a_index]["name"], players[b_index]["name"]])
		_record_battle_frame(frames, "Combat begins", a_board, b_board)

	_apply_start_combat(a_board, b_board, local_rng, log_lines, show_log, players[a_index]["name"])
	_apply_start_combat(b_board, a_board, local_rng, log_lines, show_log, players[b_index]["name"])
	if show_log:
		_record_battle_frame(frames, "Start of combat effects resolve", a_board, b_board)

	var turn: int = 0
	if b_board.size() > a_board.size():
		turn = 1
	elif b_board.size() == a_board.size():
		turn = local_rng.randi_range(0, 1)

	var attack_index: Array = [0, 0]
	var no_attack_streak: int = 0
	var steps: int = 0
	while steps < 120 and not a_board.is_empty() and not b_board.is_empty():
		steps += 1
		var attackers: Array = a_board if turn == 0 else b_board
		var defenders: Array = b_board if turn == 0 else a_board
		var attacker_idx: int = _next_attacker_index(attackers, attack_index[turn])
		if attacker_idx == -1:
			no_attack_streak += 1
			if no_attack_streak >= 2:
				break
			turn = 1 - turn
			continue
		no_attack_streak = 0
		attack_index[turn] = attacker_idx + 1
		var target_idx: int = _pick_target_index(defenders, local_rng)
		var attacker: Dictionary = attackers[attacker_idx]
		var defender: Dictionary = defenders[target_idx]
		if show_log:
			log_lines.append("%s attacks %s." % [unit_defs[attacker["def_id"]]["name"], unit_defs[defender["def_id"]]["name"]])
		_deal_damage(defender, int(attacker["attack"]), log_lines, show_log)
		_deal_damage(attacker, int(defender["attack"]), log_lines, show_log)
		_resolve_deaths(a_board, b_board, local_rng, log_lines, show_log)
		if show_log:
			var attacker_uid: int = int(attacker.get("uid", -1))
			var defender_uid: int = int(defender.get("uid", -1))
			_record_battle_frame(frames, "%s attacks %s" % [unit_defs[attacker["def_id"]]["name"], unit_defs[defender["def_id"]]["name"]], a_board, b_board, attacker_uid, defender_uid)
		turn = 1 - turn

	var winner: int = -1
	if not a_board.is_empty() and b_board.is_empty():
		winner = a_index
	elif not b_board.is_empty() and a_board.is_empty():
		winner = b_index
	var win_board: Array = a_board if winner == a_index else b_board
	if winner == -1:
		win_board = []
	if show_log:
		if winner == -1:
			log_lines.append("Combat ended in a draw.")
		else:
			log_lines.append("%s wins with %d units alive." % [players[winner]["name"], win_board.size()])
		_record_battle_frame(frames, "Combat ends", a_board, b_board)
	return {"winner": winner, "a_remaining": a_board, "b_remaining": b_board, "log": log_lines, "frames": frames, "a_index": a_index, "b_index": b_index}


func _record_battle_frame(frames: Array, message: String, a_board: Array, b_board: Array, attacker_uid := -1, target_uid := -1) -> void:
	frames.append({
		"message": message,
		"a_board": _copy_frame_board(a_board),
		"b_board": _copy_frame_board(b_board),
		"attacker_uid": attacker_uid,
		"target_uid": target_uid
	})


func _copy_frame_board(board: Array) -> Array:
	var copy: Array = []
	for unit in board:
		copy.append(unit.duplicate(true))
	return copy


func _battle_copy(board: Array) -> Array:
	var copy: Array = []
	for unit in board:
		var battle_unit: Dictionary = unit.duplicate(true)
		battle_unit["current_health"] = int(unit["health"])
		battle_unit["temp_shield"] = unit.get("keywords", []).has("shield")
		copy.append(battle_unit)
	return copy


func _apply_start_combat(board: Array, enemy_board: Array, local_rng: RandomNumberGenerator, log_lines: Array, show_log: bool, owner_name: String) -> void:
	var snapshot: Array = board.duplicate()
	for unit in snapshot:
		if not board.has(unit):
			continue
		var def: Dictionary = unit_defs[unit["def_id"]]
		for effect in def.get("effects", []):
			if effect.get("trigger", "") == "start_combat":
				_apply_combat_effect(board, enemy_board, unit, effect, local_rng, log_lines, show_log, owner_name)


func _apply_combat_effect(board: Array, enemy_board: Array, source: Dictionary, effect: Dictionary, local_rng: RandomNumberGenerator, log_lines: Array, show_log: bool, owner_name: String) -> void:
	var effect_scale: int = 2 if source.get("golden", false) else 1
	match effect.get("type", ""):
		"buff_self":
			_combat_buff(source, int(effect.get("attack", 0)) * effect_scale, int(effect.get("health", 0)) * effect_scale)
		"buff_all":
			for unit in board:
				if _matches_tribe(unit, effect.get("tribe", "")):
					_combat_buff(unit, int(effect.get("attack", 0)) * effect_scale, int(effect.get("health", 0)) * effect_scale)
		"give_all_shield":
			for unit in board:
				if _matches_tribe(unit, effect.get("tribe", "")):
					unit["temp_shield"] = true
		"deal_random_enemy":
			if not enemy_board.is_empty():
				var target: Dictionary = enemy_board[local_rng.randi_range(0, enemy_board.size() - 1)]
				_deal_damage(target, int(effect.get("amount", 0)) * effect_scale, log_lines, show_log)
		"summon_copy_left":
			if not board.is_empty() and board.size() < MAX_BOARD:
				var copy: Dictionary = board[0].duplicate(true)
				copy["uid"] = next_uid
				next_uid += 1
				copy["temp"] = true
				board.append(copy)
				if show_log:
					log_lines.append("%s summons a copy." % owner_name)


func _combat_buff(unit: Dictionary, attack: int, health: int) -> void:
	unit["attack"] = int(unit["attack"]) + attack
	unit["current_health"] = int(unit["current_health"]) + health


func _next_attacker_index(board: Array, start: int) -> int:
	if board.is_empty():
		return -1
	for offset in range(board.size()):
		var idx: int = (start + offset) % board.size()
		if int(board[idx]["attack"]) > 0:
			return idx
	return -1


func _pick_target_index(board: Array, local_rng: RandomNumberGenerator) -> int:
	var guards: Array = []
	for i in range(board.size()):
		if board[i].get("keywords", []).has("guard"):
			guards.append(i)
	if not guards.is_empty():
		return guards[local_rng.randi_range(0, guards.size() - 1)]
	return local_rng.randi_range(0, board.size() - 1)


func _deal_damage(unit: Dictionary, amount: int, log_lines: Array, show_log: bool) -> void:
	if amount <= 0:
		return
	if unit.get("temp_shield", false):
		unit["temp_shield"] = false
		if show_log:
			log_lines.append("%s loses Shield." % unit_defs[unit["def_id"]]["name"])
		return
	unit["current_health"] = int(unit["current_health"]) - amount
	if show_log:
		log_lines.append("%s takes %d." % [unit_defs[unit["def_id"]]["name"], amount])


func _resolve_deaths(a_board: Array, b_board: Array, local_rng: RandomNumberGenerator, log_lines: Array, show_log: bool) -> void:
	_resolve_board_deaths(a_board, b_board, local_rng, log_lines, show_log)
	_resolve_board_deaths(b_board, a_board, local_rng, log_lines, show_log)


func _resolve_board_deaths(board: Array, _enemy_board: Array, local_rng: RandomNumberGenerator, log_lines: Array, show_log: bool) -> void:
	var dead: Array = []
	for i in range(board.size()):
		if int(board[i]["current_health"]) <= 0:
			dead.append(i)
	dead.reverse()
	for idx in dead:
		if idx < 0 or idx >= board.size():
			continue
		var unit: Dictionary = board[idx]
		board.remove_at(idx)
		if show_log:
			log_lines.append("%s dies." % unit_defs[unit["def_id"]]["name"])
		_apply_deathrattle(unit, board, local_rng, log_lines, show_log)


func _apply_deathrattle(unit: Dictionary, board: Array, _local_rng: RandomNumberGenerator, log_lines: Array, show_log: bool) -> void:
	var def: Dictionary = unit_defs[unit["def_id"]]
	var effect_scale: int = 2 if unit.get("golden", false) else 1
	for effect in def.get("effects", []):
		if effect.get("trigger", "") != "deathrattle":
			continue
		if effect.get("type", "") == "summon":
			var count: int = int(effect.get("count", 1)) * effect_scale
			for i in range(count):
				if board.size() >= MAX_BOARD:
					return
				var summoned: Dictionary = _make_unit(effect["unit"])
				summoned["temp"] = true
				summoned["current_health"] = summoned["health"]
				summoned["temp_shield"] = summoned.get("keywords", []).has("shield")
				board.append(summoned)
				if show_log:
					log_lines.append("Death summons %s." % unit_defs[effect["unit"]]["name"])


func _apply_battle_result(a: int, b: int, result: Dictionary) -> void:
	result["damage"] = 0
	result["loser"] = -1
	if a == 0 or b == 0:
		for line in result["log"]:
			_log(line)
	var winner: int = result["winner"]
	if winner == -1:
		return
	var loser: int = b if winner == a else a
	if not players[loser]["alive"]:
		return
	var remaining: Array = result["a_remaining"] if winner == a else result["b_remaining"]
	var damage: int = int(players[winner]["tier"])
	for unit in remaining:
		damage += int(unit_defs[unit["def_id"]]["tier"])
	if not first_elimination_seen:
		damage = min(DAMAGE_CAP, damage)
	result["damage"] = damage
	result["loser"] = loser
	result["loser_health_before"] = players[loser]["health"]
	result["loser_armor_before"] = players[loser]["armor"]
	_damage_player(loser, damage, winner)
	result["loser_health_after"] = players[loser]["health"]
	result["loser_armor_after"] = players[loser]["armor"]


func _play_battle_replay(result: Dictionary) -> void:
	var frames: Array = result.get("frames", [])
	if frames.is_empty():
		return
	battle_panel.visible = true
	battle_result_label.text = ""
	var a_index: int = int(result.get("a_index", 0))
	var b_index: int = int(result.get("b_index", 0))
	var player_is_a := a_index == 0
	var enemy_index := b_index if player_is_a else a_index
	battle_title.text = "Combat  -  You vs %s" % players[enemy_index]["name"]
	battle_enemy_header.text = _combat_header(enemy_index, "Opponent")
	battle_player_header.text = _combat_header(0, "You")
	for frame in frames:
		_render_battle_frame(frame, player_is_a)
		await get_tree().create_timer(battle_replay_delay).timeout
	battle_status.text = _battle_result_text(result)
	battle_result_label.text = "Returning to recruit after this result."
	await get_tree().create_timer(1.25).timeout
	battle_panel.visible = false


func _render_battle_frame(frame: Dictionary, player_is_a: bool) -> void:
	var player_board: Array = frame["a_board"] if player_is_a else frame["b_board"]
	var enemy_board: Array = frame["b_board"] if player_is_a else frame["a_board"]
	var message := str(frame.get("message", ""))
	if player_board.is_empty():
		message += "  |  Your board has no combat units."
	if enemy_board.is_empty():
		message += "  |  Opponent board has no combat units."
	battle_status.text = message
	_fill_battle_box(battle_player_box, player_board, int(frame.get("attacker_uid", -1)), int(frame.get("target_uid", -1)))
	_fill_battle_box(battle_enemy_box, enemy_board, int(frame.get("attacker_uid", -1)), int(frame.get("target_uid", -1)))


func _fill_battle_box(box: HBoxContainer, board: Array, attacker_uid: int, target_uid: int) -> void:
	for child in box.get_children():
		child.queue_free()
	for i in range(MAX_BOARD):
		if i < board.size():
			var unit: Dictionary = board[i]
			var label := Label.new()
			label.custom_minimum_size = Vector2(112, 126)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			label.add_theme_font_size_override("font_size", 11)
			label.add_theme_color_override("font_color", Color.html("#172033"))
			label.text = _battle_unit_text(unit)
			var border := Color.html("#263238")
			var width := 2
			if int(unit.get("uid", -99)) == attacker_uid:
				border = Color.html("#f9a825")
				width = 5
			elif int(unit.get("uid", -99)) == target_uid:
				border = Color.html("#d84315")
				width = 5
			label.add_theme_stylebox_override("normal", _style(tribe_colors.get(unit_defs[unit["def_id"]]["tribe"], tribe_colors["Neutral"]), border, width, 8))
			box.add_child(label)
		else:
			var empty := Label.new()
			empty.custom_minimum_size = Vector2(112, 126)
			empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			empty.add_theme_font_size_override("font_size", 12)
			empty.add_theme_color_override("font_color", Color.html("#6b7a80"))
			empty.text = "Empty\nSlot"
			empty.add_theme_stylebox_override("normal", _style(Color.html("#e7efe6"), Color.html("#aab8a6"), 2, 8))
			box.add_child(empty)


func _battle_unit_text(unit: Dictionary) -> String:
	var def: Dictionary = unit_defs[unit["def_id"]]
	var tags := []
	if unit.get("temp_shield", false):
		tags.append("Shield")
	if unit.get("keywords", []).has("guard"):
		tags.append("Guard")
	var tag_text := " | ".join(tags) if not tags.is_empty() else " "
	return "%s\nT%d %s\nATK %d  HP %d\n%s" % [
		def["name"],
		def["tier"],
		def["tribe"],
		int(unit["attack"]),
		int(unit.get("current_health", unit.get("health", 1))),
		tag_text
	]


func _combat_header(player_index: int, prefix: String) -> String:
	var player: Dictionary = players[player_index]
	return "%s: %s  |  HP %d  Armor %d  Tavern %d" % [
		prefix,
		player["name"],
		int(player["health"]),
		int(player["armor"]),
		int(player["tier"])
	]


func _battle_result_text(result: Dictionary) -> String:
	var winner: int = int(result.get("winner", -1))
	if winner == -1:
		return "Draw. No damage."
	var loser: int = int(result.get("loser", -1))
	var damage: int = int(result.get("damage", 0))
	if loser < 0 or loser >= players.size():
		return "%s wins. No damage target was available." % players[winner]["name"]
	if winner == 0:
		return "Victory. You deal %d damage to %s." % [damage, players[loser]["name"]]
	if loser == 0:
		return "Defeat. You take %d damage. HP %d/%d, Armor %d/%d." % [
			damage,
			int(result.get("loser_health_after", players[0]["health"])),
			int(result.get("loser_health_before", players[0]["health"])),
			int(result.get("loser_armor_after", players[0]["armor"])),
			int(result.get("loser_armor_before", players[0]["armor"]))
		]
	return "%s wins and deals %d damage." % [players[winner]["name"], damage]


func _damage_player(player_index: int, damage: int, source_index: int) -> void:
	var player: Dictionary = players[player_index]
	var armor_damage: int = min(int(player["armor"]), damage)
	player["armor"] -= armor_damage
	damage -= armor_damage
	player["health"] = max(0, int(player["health"]) - damage)
	_log("%s takes %d damage from %s. Health %d, Armor %d." % [player["name"], armor_damage + damage, players[source_index]["name"], player["health"], player["armor"]])
	if player["health"] <= 0 and player["alive"]:
		player["alive"] = false
		first_elimination_seen = true
		_log("%s is knocked out." % player["name"])


func _assign_ranks() -> void:
	var alive_count: int = 0
	for player in players:
		if player["alive"]:
			alive_count += 1
	for i in range(players.size()):
		var player: Dictionary = players[i]
		if not player["alive"] and player["rank"] == 0:
			player["rank"] = alive_count + 1
	if alive_count == 1:
		for player in players:
			if player["alive"] and player["rank"] == 0:
				player["rank"] = 1
				_log("%s wins the demo match!" % player["name"])


func _update_ui() -> void:
	var player: Dictionary = players[0]
	top_label.text = "You  HP %d  Armor %d     Round %d: Recruit     Gold %d/10     Tavern %d     Upgrade %s" % [
		player["health"],
		player["armor"],
		round_num,
		player["gold"],
		player["tier"],
		str(player["upgrade_cost"]) if player["tier"] < 6 else "MAX"
	]
	freeze_button.text = "Frozen" if player["frozen"] else "Freeze"
	upgrade_button.text = "Upgrade %s" % (str(player["upgrade_cost"]) if player["tier"] < 6 else "MAX")
	end_turn_button.disabled = reward_panel.visible or not player["alive"] or battle_playing
	freeze_button.disabled = battle_playing
	upgrade_button.disabled = battle_playing
	sell_zone.disabled = battle_playing
	_update_players_ui()
	_update_shop_ui()
	_update_board_ui()
	_update_hand_ui()
	if selected_board_index >= 0 and selected_board_index < player["board"].size():
		selected_label.text = "Selected: %s. Drag it to another board slot to reorder, or to SELL ZONE for +1 Gold." % _unit_title(player["board"][selected_board_index])
	else:
		selected_label.text = "Drag shop or hand cards to board slots. Drag shop cards to hand if you want to keep them for later."


func _update_players_ui() -> void:
	for child in players_box.get_children():
		child.queue_free()
	var title := Label.new()
	title.text = "Players"
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color.html("#172033"))
	players_box.add_child(title)
	for i in range(players.size()):
		var player: Dictionary = players[i]
		var label := Label.new()
		var status: String = "OUT #%d" % player["rank"] if not player["alive"] else "HP %d A %d T%d" % [player["health"], player["armor"], player["tier"]]
		label.text = "%s\n%s" % [player["name"], status]
		label.custom_minimum_size = Vector2(0, 42)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 13)
		label.add_theme_color_override("font_color", Color.html("#263238") if player["alive"] else Color.html("#888888"))
		var bg := Color.html("#fff7d6") if i == 0 else Color.html("#edf5f9")
		var border := Color.html("#f59f00") if i == 0 else Color.html("#9db2bd")
		if not player["alive"]:
			bg = Color.html("#e1e4e6")
			border = Color.html("#a0a7ac")
		label.add_theme_stylebox_override("normal", _style(bg, border, 2, 8))
		players_box.add_child(label)


func _update_shop_ui() -> void:
	for child in shop_box.get_children():
		child.queue_free()
	var player: Dictionary = players[0]
	for i in range(player["shop"].size()):
		var idx := i
		var id: String = player["shop"][i]
		var button := _card_button(_unit_text(_make_preview_unit(id), "Cost 3"), id)
		button.set("payload", {"source": "shop", "index": idx})
		button.disabled = player["gold"] < BUY_COST or player["hand"].size() >= MAX_HAND
		button.pressed.connect(func(): _buy_shop_unit(0, idx))
		shop_box.add_child(button)


func _update_board_ui() -> void:
	for child in board_box.get_children():
		child.queue_free()
	var board: Array = players[0]["board"]
	for i in range(MAX_BOARD):
		if i < board.size():
			var idx := i
			var unit: Dictionary = board[i]
			var button := _card_button(_unit_text(unit, "Slot %d" % (i + 1)), unit["def_id"])
			button.set("payload", {"source": "board", "index": idx})
			button.set("drop_kind", "board")
			button.set("drop_index", idx)
			if i == selected_board_index:
				button.add_theme_stylebox_override("normal", _style(Color.html("#fff7c7"), Color.html("#f57f17"), 4, 8))
			button.pressed.connect(func(): selected_board_index = idx; _update_ui())
			board_box.add_child(button)
		else:
			var empty := DropZone.new()
			empty.main = self
			empty.drop_kind = "board"
			empty.drop_index = i
			empty.text = "Empty Slot\nDrop to play"
			empty.custom_minimum_size = Vector2(104, 136)
			empty.add_theme_font_size_override("font_size", 13)
			_apply_button_text_theme(empty)
			empty.add_theme_stylebox_override("normal", _style(Color.html("#e9efe8"), Color.html("#b0b7ad"), 2, 8))
			empty.add_theme_stylebox_override("hover", _style(Color.html("#dff0dc"), Color.html("#78927d"), 3, 8))
			board_box.add_child(empty)


func _update_hand_ui() -> void:
	for child in hand_box.get_children():
		child.queue_free()
	var hand: Array = players[0]["hand"]
	for i in range(hand.size()):
		var idx := i
		var unit: Dictionary = hand[i]
		var button := _card_button(_unit_text(unit, "Drag to board"), unit["def_id"])
		button.set("payload", {"source": "hand", "index": idx})
		button.disabled = players[0]["board"].size() >= MAX_BOARD
		button.pressed.connect(func(): _play_hand_unit(0, idx))
		hand_box.add_child(button)
	var open_hand_slots: int = min(3, MAX_HAND - hand.size())
	for i in range(open_hand_slots):
		var empty := DropZone.new()
		empty.main = self
		empty.drop_kind = "hand"
		empty.drop_index = hand.size() + i
		empty.text = "Buy to\nHand"
		empty.custom_minimum_size = Vector2(104, 116)
		empty.add_theme_font_size_override("font_size", 13)
		_apply_button_text_theme(empty)
		empty.add_theme_stylebox_override("normal", _style(Color.html("#eef4fa"), Color.html("#9db2bd"), 2, 8))
		empty.add_theme_stylebox_override("hover", _style(Color.html("#dff2ff"), Color.html("#4d8096"), 3, 8))
		hand_box.add_child(empty)


func _card_button(text: String, def_id: String) -> Button:
	var button := CardButton.new()
	button.main = self
	button.custom_minimum_size = Vector2(104, 136)
	button.text = text
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.add_theme_font_size_override("font_size", 11)
	_apply_button_text_theme(button)
	button.add_theme_stylebox_override("normal", _card_style(def_id, false))
	button.add_theme_stylebox_override("hover", _card_style(def_id, true))
	button.add_theme_stylebox_override("disabled", _style(Color.html("#cfd8dc"), Color.html("#90a4ae"), 2, 8))
	return button


func _card_style(def_id: String, hover: bool) -> StyleBoxFlat:
	var tribe: String = unit_defs[def_id].get("tribe", "Neutral")
	var base: Color = tribe_colors.get(tribe, tribe_colors["Neutral"])
	if hover:
		base = base.lightened(0.16)
	return _style(base, Color.html("#263238"), 2, 8)


func _style(bg: Color, border: Color, border_width: int, radius: int) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(border_width)
	style.set_corner_radius_all(radius)
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 6
	style.content_margin_bottom = 6
	return style


func _pulse_ui() -> void:
	var tween := create_tween()
	tween.tween_property(self, "scale", Vector2(1.01, 1.01), 0.08)
	tween.tween_property(self, "scale", Vector2.ONE, 0.12)


func _log(message: String) -> void:
	if log_view == null:
		return
	log_view.append_text(message + "\n")
