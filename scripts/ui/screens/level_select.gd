class_name LevelSelectScreen
extends MenuScreen
## Level selection — UI workstream restyle.
## Wave == level (Phase 5 mapping). Unlocked levels run 1 through
## best_campaign_stage + 1 (min 1, capped at the 100-level campaign
## target; the grid scrolls — cap raised from 30 on 2026-12-17,
## Ben had cleared ~56 and levels 31+ were missing). Completed
## levels (<= best) show a green check; the next unlocked level
## is amber NEXT. Boss waves (4, 7, 10, ...) are marked BOSS in
## magenta; locked levels are shown disabled. Locked preview
## (2026-12-09, Ben's request):
## levels 2-5 always show as LOCKED when only level 1 is open, so
## the player sees five levels to work toward; once level 5 is
## open, just the next one shows locked, as before.

const CAMPAIGN_LEVELS := 100


func _init() -> void:
	screen_title = "SELECT LEVEL"
	localized_title_key = "select_level"
	wide_panel = true


func _build_content() -> void:
	var save: Dictionary = ui.get_save_data()
	var stats: Dictionary = save.get("stats", {})
	var best := int(stats.get("best_campaign_stage", 0))
	var unlocked := clampi(best + 1, 1, CAMPAIGN_LEVELS)
	_content.add_child(UIStyle.make_label("Best stage reached: %d" % best, 16, UIStyle.COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER))
	_content.add_child(UIStyle.make_label("✓ = completed, NEXT = your next level. Boss waves are marked BOSS.", 15, UIStyle.COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER, true))
	var grid := GridContainer.new()
	# Device-feedback fix: 5 columns of 104 px buttons need 560 px —
	# wider than narrow panels. Drop to 4 columns when the panel is
	# under 660 px wide so the grid never overflows.
	var panel_w := clampf(get_viewport().get_visible_rect().size.x * 0.44, 460.0, 780.0)
	grid.columns = 5 if panel_w >= 660.0 else 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_content.add_child(grid)
	for level in range(1, unlocked + 1):
		var label := "LVL %d" % level
		var accent := UIStyle.COLOR_CYAN
		var is_boss := Spawner.is_boss_wave(level)
		if level <= best:
			label += "\n✓ BOSS" if is_boss else "\n✓"
			accent = UIStyle.COLOR_GOOD
		elif is_boss:
			label += "\nBOSS"
			accent = UIStyle.COLOR_MAGENTA
		else:
			# The next unlocked level (best + 1) stands out.
			label += "\nNEXT"
			accent = UIStyle.COLOR_AMBER
		var button := UIStyle.make_button(label, 18, accent, Vector2(104, 62))
		button.pressed.connect(func() -> void: ui.request_play(level))
		grid.add_child(button)
	if unlocked < CAMPAIGN_LEVELS:
		# Locked preview: always show the road ahead — levels 2-5
		# as LOCKED when only level 1 is open. Once level 5 is
		# open, just the next one shows locked, as before.
		var last_locked := mini(maxi(unlocked + 1, 5), CAMPAIGN_LEVELS)
		for level in range(unlocked + 1, last_locked + 1):
			var locked := UIStyle.make_button("LVL %d\nLOCKED" % level, 18, UIStyle.COLOR_MUTED, Vector2(104, 62))
			locked.disabled = true
			grid.add_child(locked)


## Rebuild on every show (2026-12-17): content was built once in
## _ready, so newly cleared levels never appeared in the same
## session. Same pattern as Hangar/ShipSelect show_screen.
func show_screen() -> void:
	super.show_screen()
	for child in _content.get_children():
		child.free()
	_build_content()
	refit_panel()
