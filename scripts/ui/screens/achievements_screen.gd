class_name AchievementsScreen
extends MenuScreen
## Achievements — UI workstream restyle.
## Lists the achievements from data/achievements.json with their
## locked/unlocked state from the save file, each row with a star
## icon (gold when unlocked, dim when locked) and a status badge.
## Unlocks are evaluated by AchievementTracker during play (Main)
## and persisted immediately. The list rebuilds on every show so a
## fresh unlock is visible.

var _rows_box: VBoxContainer


func _init() -> void:
	screen_title = "ACHIEVEMENTS"
	localized_title_key = "achievements"


func _build_content() -> void:
	_rows_box = UIStyle.make_vbox(_content, 8)
	_build_rows()


func _build_rows() -> void:
	for child in _rows_box.get_children():
		child.free()
	var data := load_json("res://data/achievements.json")
	var list: Array = data.get("achievements", [])
	var save: Dictionary = ui.get_save_data()
	var unlocked: Dictionary = save.get("achievements", {})
	if list.is_empty():
		_rows_box.add_child(UIStyle.make_label("No achievements defined yet.", 18, UIStyle.COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
		return
	for achievement in list:
		var id := str(achievement.get("id", ""))
		var is_unlocked := bool(unlocked.get(id, false))
		var row := UIStyle.make_panel()
		_rows_box.add_child(row)
		var head := UIStyle.make_hbox(row, 12)
		var star := UIStyle.make_icon("res://assets/powerups/powerup_star.png", 36.0)
		star.modulate = Color.WHITE if is_unlocked else Color(0.4, 0.4, 0.5, 0.7)
		head.add_child(star)
		var box := UIStyle.make_vbox(head, 2)
		box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var color := UIStyle.COLOR_GOOD if is_unlocked else UIStyle.COLOR_MUTED
		var status := "UNLOCKED" if is_unlocked else "LOCKED"
		box.add_child(UIStyle.make_label("%s   •   %s" % [str(achievement.get("name", "?")), status], 18, color))
		box.add_child(UIStyle.make_label(str(achievement.get("description", "")), 15, UIStyle.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT, true))


func show_screen() -> void:
	super.show_screen()
	_build_rows()
