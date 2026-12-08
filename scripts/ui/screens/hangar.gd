class_name HangarScreen
extends MenuScreen
## Hangar and upgrades — UI workstream redesign.
## LARGE preview of the selected ship on top with HULL / WEAPON /
## SHIELD summary chips, then the five upgrade tracks grouped under
## clear section headers so the hull, weapon and shield tracks are
## unmistakable (the brief's "Ship Upgrade" and "Weapon Upgrade" are
## these Hangar tracks — no separate screens were invented):
##   HULL & DEFENCE — HULL PLATING, SHIELD CAPACITY
##   WEAPONS        — LASER DAMAGE, FIRE RATE
##   ENGINE         — ENGINE BOOST
## Every row has an extracted-sprite icon, a no-wrap name label (the
## HULL PLATING one-letter-per-line bug must never return), level
## pips, a cost button and a locked/maxed indicator. Real purchases
## through ProgressionManager.purchase_upgrade(); rows rebuild on
## every show and after every purchase.

const TRACK_GROUPS := [
	{"header": "hull_defence", "ids": ["hull_plating", "shield_capacity"]},
	{"header": "weapons", "ids": ["laser_damage", "fire_rate"]},
	{"header": "engine", "ids": ["engine_boost"]},
]

var _coins_label: Label
var _status_label: Label
var _rows_box: VBoxContainer
var _title_labels: Array[Label] = []
var _ship_preview: TextureRect
var _ship_name_label: Label
var _hull_chip: PanelContainer
var _weapon_chip: PanelContainer
var _shield_chip: PanelContainer


func _init() -> void:
	screen_title = "HANGAR"
	wide_panel = true


func _build_content() -> void:
	var save: Dictionary = ui.get_save_data()
	var player: Dictionary = save.get("player", {})
	_coins_label = UIStyle.make_label("COINS  %d" % int(player.get("coins", 0)), 20, UIStyle.COLOR_AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	_content.add_child(_coins_label)
	_ship_preview = UIStyle.make_ship_preview(str(player.get("selected_ship", "striker_mk1")), 170.0)
	_content.add_child(_ship_preview)
	_ship_name_label = UIStyle.make_label("", 18, UIStyle.COLOR_VIOLET, HORIZONTAL_ALIGNMENT_CENTER)
	_content.add_child(_ship_name_label)
	var chips := UIStyle.make_hbox(_content, 10)
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	_hull_chip = UIStyle.make_stat_chip("HULL", "LVL 0", UIStyle.COLOR_CYAN)
	chips.add_child(_hull_chip)
	_weapon_chip = UIStyle.make_stat_chip("WEAPON", "LVL 0", UIStyle.COLOR_MAGENTA)
	chips.add_child(_weapon_chip)
	_shield_chip = UIStyle.make_stat_chip("SHIELD", "LVL 0", UIStyle.COLOR_GOOD)
	chips.add_child(_shield_chip)
	_status_label = UIStyle.make_label("", 16, UIStyle.COLOR_AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	_content.add_child(_status_label)
	_rows_box = UIStyle.make_vbox(_content, 8)
	_build_rows()


func _build_rows() -> void:
	# free() is safe here: this runs from show_screen or deferred
	# after a purchase (never inside the pressed button's own signal).
	for child in _rows_box.get_children():
		child.free()
	_title_labels.clear()
	var save: Dictionary = ui.get_save_data()
	var player: Dictionary = save.get("player", {})
	var coins := int(player.get("coins", 0))
	var data := load_json("res://data/upgrades.json")
	var upgrades: Array = data.get("upgrades", [])
	var by_id := {}
	for upgrade in upgrades:
		by_id[str(upgrade.get("id", ""))] = upgrade
	var levels: Dictionary = player.get("weapon_levels", {})
	for group in TRACK_GROUPS:
		_rows_box.add_child(UIStyle.make_section_header(Localization.translate(str(group["header"]), GameManager.language)))
		UIStyle.make_divider(_rows_box)
		for upgrade_id in group["ids"]:
			var upgrade: Dictionary = by_id.get(upgrade_id, {})
			if upgrade.is_empty():
				continue
			_build_row(upgrade, int(levels.get(upgrade_id, 0)), coins)
	_refresh_summary_chips(levels)


func _build_row(upgrade: Dictionary, level: int, coins: int) -> void:
	var id := str(upgrade.get("id", ""))
	var max_level := int(upgrade.get("max_level", 5))
	var cost: int = int(upgrade.get("base_cost", 0)) + int(upgrade.get("cost_per_level", 0)) * level
	var row := UIStyle.make_panel()
	_rows_box.add_child(row)
	var box := UIStyle.make_vbox(row, 4)
	var head := UIStyle.make_hbox(box, 12)
	var icon_path := str(UIStyle.UPGRADE_ICONS.get(id, "res://assets/powerups/powerup_star.png"))
	head.add_child(UIStyle.make_icon(icon_path, 44.0))
	# Device-feedback fix: the name label must NEVER wrap — the
	# old autowrapped label was squeezed to ~1 character wide by
	# the EXPAND_FILL level label next to it, so "HULL PLATING"
	# stacked one letter per line. No-wrap labels report their
	# real text width, so the HBox gives them room.
	var name_label := UIStyle.make_label(str(upgrade.get("name", "?")), 20, UIStyle.COLOR_VIOLET)
	head.add_child(name_label)
	_title_labels.append(name_label)
	var pips := UIStyle.stat_bar(level, max_level)
	var level_label := UIStyle.make_label("LVL %d / %d   %s" % [level, max_level, pips], 18, UIStyle.COLOR_CYAN, HORIZONTAL_ALIGNMENT_RIGHT)
	level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(level_label)
	box.add_child(UIStyle.make_label(str(upgrade.get("description", "")), 16, UIStyle.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT, true))
	var buy: Button
	if level >= max_level:
		buy = UIStyle.make_button("MAX LEVEL  •  UNLOCKED", 16, UIStyle.COLOR_GOOD, Vector2(340, 44))
		buy.disabled = true
	else:
		buy = UIStyle.make_button("UPGRADE  •  %d COINS" % cost, 16, UIStyle.COLOR_CYAN, Vector2(340, 44))
		buy.disabled = coins < cost
		buy.pressed.connect(_on_buy_pressed.bind(id))
	box.add_child(buy)


func _refresh_summary_chips(levels: Dictionary) -> void:
	var ship_id := ProgressionManager.get_selected_ship_id()
	var ship_def := ProgressionManager.get_ship_def(ship_id)
	if _ship_preview != null:
		_ship_preview.texture = UIStyle.ship_texture(ship_id)
	if _ship_name_label != null:
		_ship_name_label.text = str(ship_def.get("name", "?"))
	if _hull_chip != null:
		UIStyle.set_chip_value(_hull_chip, "LVL %d" % int(levels.get("hull_plating", 0)))
	if _weapon_chip != null:
		UIStyle.set_chip_value(_weapon_chip, "LVL %d" % int(levels.get("laser_damage", 0)))
	if _shield_chip != null:
		UIStyle.set_chip_value(_shield_chip, "LVL %d" % int(levels.get("shield_capacity", 0)))


func _on_buy_pressed(upgrade_id: String) -> void:
	var result := ProgressionManager.purchase_upgrade(upgrade_id)
	if bool(result.get("ok", false)):
		_status_label.text = "UPGRADED!  %s is now LVL %d." % [upgrade_id.to_upper(), int(result.get("level", 0))]
		_status_label.add_theme_color_override("font_color", UIStyle.COLOR_GOOD)
		ui.reload_save_data()
		# Deferred: the pressed button lives inside the rows being
		# rebuilt, so the rebuild must wait until the signal returns.
		_build_rows.call_deferred()
		_refresh_coins_label()
	else:
		match str(result.get("error", "")):
			"not_enough_coins":
				_status_label.text = "Not enough coins for that upgrade."
			"max_level":
				_status_label.text = "That upgrade is already at max level."
			"save_failed":
				_status_label.text = "Could not save — try again."
			_:
				_status_label.text = "Purchase failed."
		_status_label.add_theme_color_override("font_color", UIStyle.COLOR_DANGER)
		_build_rows.call_deferred()
		_refresh_coins_label()


func _refresh_coins_label() -> void:
	var save: Dictionary = ui.get_save_data()
	var player: Dictionary = save.get("player", {})
	_coins_label.text = "COINS  %d" % int(player.get("coins", 0))


func show_screen() -> void:
	super.show_screen()
	_status_label.text = ""
	_build_rows()
	_refresh_coins_label()


func refresh_localized_texts() -> void:
	super.refresh_localized_texts()
	# Section headers are rebuilt from the dictionary on the next
	# _build_rows() (show_screen); refresh the summary now.
	var save: Dictionary = ui.get_save_data()
	_refresh_summary_chips((save.get("player", {}) as Dictionary).get("weapon_levels", {}))


## Smoke-test hook: the upgrade title labels, for the one-line check.
func get_upgrade_title_labels() -> Array[Label]:
	return _title_labels
