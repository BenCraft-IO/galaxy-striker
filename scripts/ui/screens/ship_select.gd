class_name ShipSelectScreen
extends MenuScreen
## Ship selection — UI workstream redesign.
## Large preview of the currently selected ship on top, then one card
## per ship with its own extracted sprite preview (6 ships in
## assets/ships/<id>/), stat bars and BUY / SELECT / SELECTED.
## Real purchases through ProgressionManager.purchase_ship(); cards
## rebuild on every show and after every buy/select. Two-column grid
## (device-feedback fix) so cards fit any viewport width.

var _ships: Array = []
var _cards_grid: GridContainer = null
var _coins_label: Label
var _status_label: Label
var _selected_preview: TextureRect
var _selected_name_label: Label


func _init() -> void:
	screen_title = "SELECT SHIP"
	localized_title_key = "select_ship"
	wide_panel = true


func _build_content() -> void:
	var data := load_json("res://data/ships.json")
	_ships = data.get("ships", [])
	var save: Dictionary = ui.get_save_data()
	var player: Dictionary = save.get("player", {})
	_coins_label = UIStyle.make_label("COINS  %d" % int(player.get("coins", 0)), 20, UIStyle.COLOR_AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	_content.add_child(_coins_label)
	_selected_preview = UIStyle.make_ship_preview(str(player.get("selected_ship", "aurora")), 130.0)
	_content.add_child(_selected_preview)
	_selected_name_label = UIStyle.make_label("", 18, UIStyle.COLOR_VIOLET, HORIZONTAL_ALIGNMENT_CENTER)
	_content.add_child(_selected_name_label)
	_status_label = UIStyle.make_label("", 16, UIStyle.COLOR_AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	_content.add_child(_status_label)
	_build_cards()
	AdsManager.reward_granted.connect(_on_ads_reward_granted)
	AdsManager.rewarded_failed.connect(_on_ads_reward_failed)


func _build_cards() -> void:
	# free() is safe here: this runs from show_screen or deferred
	# after a buy/select (never inside the pressed button's own signal).
	if _cards_grid != null and is_instance_valid(_cards_grid):
		_cards_grid.free()
	# Device-feedback fix: the old 4-cards-in-one-HBox row needed
	# ~970 px and overflowed every phone panel. A 2-column grid fits
	# any viewport width (each card ~240-370 px).
	_cards_grid = GridContainer.new()
	_cards_grid.columns = 2
	_cards_grid.add_theme_constant_override("h_separation", 16)
	_cards_grid.add_theme_constant_override("v_separation", 16)
	_content.add_child(_cards_grid)
	var save: Dictionary = ui.get_save_data()
	var player: Dictionary = save.get("player", {})
	var selected: String = str(player.get("selected_ship", "aurora"))
	var unlocked: Array = player.get("unlocked_ships", ["aurora"])
	var coins := int(player.get("coins", 0))
	for ship in _ships:
		var card := UIStyle.make_panel()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_cards_grid.add_child(card)
		var box := UIStyle.make_vbox(card, 8)
		var id := str(ship.get("id", ""))
		box.add_child(UIStyle.make_ship_preview(id, 84.0))
		box.add_child(UIStyle.make_label(str(ship.get("name", "?")), 20, UIStyle.COLOR_VIOLET, HORIZONTAL_ALIGNMENT_CENTER))
		box.add_child(UIStyle.make_label("SPD  " + UIStyle.stat_bar(int(ship.get("speed", 3)), 5), 16, UIStyle.COLOR_TEXT))
		box.add_child(UIStyle.make_label("PWR  " + UIStyle.stat_bar(int(ship.get("firepower", 3)), 5), 16, UIStyle.COLOR_TEXT))
		box.add_child(UIStyle.make_label("HULL " + UIStyle.stat_bar(int(ship.get("hull", 3)), 5), 16, UIStyle.COLOR_TEXT))
		box.add_child(UIStyle.make_label("RTE  " + UIStyle.stat_bar(int(ship.get("fire_rate", 3)), 5), 16, UIStyle.COLOR_TEXT))
		var special := str(ship.get("special", ""))
		if special != "":
			box.add_child(UIStyle.make_label("✦  " + special, 15, UIStyle.COLOR_AMBER, HORIZONTAL_ALIGNMENT_CENTER))
		box.add_child(UIStyle.make_label(str(ship.get("description", "")), 15, UIStyle.COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER, true))
		if id in unlocked:
			if id == selected:
				var selected_button := UIStyle.make_button("SELECTED", 18, UIStyle.COLOR_GOOD, Vector2(200, 48))
				selected_button.disabled = true
				box.add_child(selected_button)
			else:
				var select_button := UIStyle.make_button("SELECT", 18, UIStyle.COLOR_CYAN, Vector2(200, 48))
				select_button.pressed.connect(_on_select_ship.bind(id))
				box.add_child(select_button)
		else:
			var cost := int(ship.get("cost", 0))
			var buy_button := UIStyle.make_button("BUY  •  %d COINS" % cost, 18, UIStyle.COLOR_AMBER, Vector2(200, 48))
			buy_button.disabled = coins < cost
			buy_button.pressed.connect(_on_buy_ship.bind(id))
			box.add_child(buy_button)
			# Ads unlock (2026-12-09, final design): watch ads INSTEAD
			# of paying coins — ads_needed scales with the coin price
			# (1 ad = 1000 coins of value, so 5000 coins = 5 ads).
			# Shown only when a rewarded ad can actually be shown
			# (remote switch ON + online + network ready); when ads
			# are off the BUY button above is the only path, and the
			# card looks exactly as it did before this change.
			if AdsManager.can_show_rewarded():
				var needed := AdsManager.ads_needed_for_cost(cost)
				var remaining := AdsManager.ads_remaining_for_unlock("ship", id, cost)
				var ads_button := UIStyle.make_button("UNLOCK WITH ADS  •  %d LEFT" % remaining, 18, UIStyle.COLOR_CYAN, Vector2(200, 48))
				ads_button.pressed.connect(_on_unlock_with_ads.bind(id, cost))
				box.add_child(ads_button)
				if remaining < needed:
					box.add_child(UIStyle.make_label("Watched %d of %d ads for this ship." % [needed - remaining, needed], 14, UIStyle.COLOR_AMBER, HORIZONTAL_ALIGNMENT_CENTER))
			box.add_child(UIStyle.make_label(str(ship.get("unlock_text", "")), 14, UIStyle.COLOR_AMBER, HORIZONTAL_ALIGNMENT_CENTER))


func _on_buy_ship(ship_id: String) -> void:
	var result := ProgressionManager.purchase_ship(ship_id)
	if bool(result.get("ok", false)):
		_status_label.text = "SHIP UNLOCKED! Select it to fly it."
		_status_label.add_theme_color_override("font_color", UIStyle.COLOR_GOOD)
		ui.reload_save_data()
		_build_cards.call_deferred()
		_refresh_coins_label()
	else:
		match str(result.get("error", "")):
			"not_enough_coins":
				_status_label.text = "Not enough coins for that ship."
			"already_owned":
				_status_label.text = "You already own that ship."
			"save_failed":
				_status_label.text = "Could not save — try again."
			_:
				_status_label.text = "Purchase failed."
		_status_label.add_theme_color_override("font_color", UIStyle.COLOR_DANGER)
		_build_cards.call_deferred()
		_refresh_coins_label()


## One rewarded ad toward unlocking this ship (AdsManager grants the
## progress only after the ad completes; the reward_granted handler
## below rebuilds the cards and reports progress / unlock).
func _on_unlock_with_ads(ship_id: String, cost: int) -> void:
	var needed := AdsManager.ads_needed_for_cost(cost)
	if not AdsManager.request_rewarded("unlock", {"item_type": "ship", "item_id": ship_id, "ads_needed": needed}):
		_status_label.text = "Ad not available — try again."
		_status_label.add_theme_color_override("font_color", UIStyle.COLOR_DANGER)


func _on_ads_reward_granted(kind: String, payload: Dictionary) -> void:
	if kind != "unlock" or not visible:
		return
	_status_label.text = str(payload.get("message", ""))
	_status_label.add_theme_color_override("font_color", UIStyle.COLOR_GOOD if bool(payload.get("unlocked", false)) else UIStyle.COLOR_AMBER)
	ui.reload_save_data()
	_build_cards.call_deferred()
	_refresh_coins_label()


func _on_ads_reward_failed(kind: String, reason: String) -> void:
	if kind != "unlock" or not visible:
		return
	if reason == "closed_early":
		_status_label.text = "Ad closed early — no progress."
	else:
		_status_label.text = "Ad not available — try again."
	_status_label.add_theme_color_override("font_color", UIStyle.COLOR_DANGER)


func _on_select_ship(ship_id: String) -> void:
	ui.set_selected_ship(ship_id)
	_status_label.text = "Ship selected."
	_status_label.add_theme_color_override("font_color", UIStyle.COLOR_GOOD)
	# Deferred: the pressed button lives inside the cards being rebuilt.
	_build_cards.call_deferred()
	_refresh_selected_preview()


func _refresh_coins_label() -> void:
	var save: Dictionary = ui.get_save_data()
	var player: Dictionary = save.get("player", {})
	_coins_label.text = "COINS  %d" % int(player.get("coins", 0))


func _refresh_selected_preview() -> void:
	var ship_id := ProgressionManager.get_selected_ship_id()
	var ship_def := ProgressionManager.get_ship_def(ship_id)
	if _selected_preview != null:
		_selected_preview.texture = UIStyle.ship_texture(ship_id)
	if _selected_name_label != null:
		_selected_name_label.text = "%s  •  %s" % [Localization.translate("selected_ship", GameManager.language), str(ship_def.get("name", "?"))]


func show_screen() -> void:
	super.show_screen()
	_status_label.text = ""
	_build_cards()
	_refresh_coins_label()
	_refresh_selected_preview()


func refresh_localized_texts() -> void:
	super.refresh_localized_texts()
	_refresh_selected_preview()
