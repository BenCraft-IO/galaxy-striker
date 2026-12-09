class_name EnemyDatabaseScreen
extends MenuScreen
## Enemy Database (2026-12-09, Job 2) + Destruction Guide (2026-12-09).
## One card per enemy, built from EnemyDatabase.get_entries() — the
## same live config the game plays with, measured against the
## player's CURRENT weapon (selected ship + upgrades). Values are
## wave-1 / NORMAL base values; the scaling note states how they
## grow. No encounter tracking exists in the game, so every entry is
## shown (with a note saying so) instead of inventing LOCKED states.
## Bombers / Interceptors / Elite enemies are NOT invented: they
## have no implemented enemy behind them, so the screen says that
## plainly (EnemyDatabase.NOT_IMPLEMENTED_NOTE).
## The list rebuilds on every show, so a weapon upgrade is reflected
## immediately (hits-to-destroy and TTK change with the loadout).
## Destruction Guide: every card also shows HOW to destroy it — the
## hits at no-upgrade / current / maxed laser_damage (all computed
## from ProgressionManager's real weapon math, never guessed), what
## a nova bomb and a ram do to it (real mechanics from Main /
## PlayerShip), and when it first appears. No scripted weakness
## exists for any enemy, so the card says so plainly.

## The entries (with computed hits/TTK) the screen was built from —
## the smoke test reads this and checks it against live config.
var _entries: Array[Dictionary] = []


func _init() -> void:
	screen_title = "ENEMY DATABASE"
	localized_title_key = "enemy_database"


func _build_content() -> void:
	_build_database()


func show_screen() -> void:
	super.show_screen()
	# A weapon upgrade changes hits-to-destroy and TTK — rebuild
	# from live config every time, and start at the top.
	_build_database()
	_scroll.scroll_vertical = 0


func _build_database() -> void:
	for child in _content.get_children():
		child.free()
	_entries = EnemyDatabase.get_entries()
	var weapon: Dictionary = EnemyDatabase.get_player_weapon()
	var dmg := int(weapon.get("damage", 1))
	var interval := float(weapon.get("fire_interval", 0.15))
	var intro := "Every enemy in the game, with its real stats — measured against your current weapon: %s (%d damage per shot, one shot every %.2f s).\n%s\nEvery enemy hit costs 1 life: bullets and rams alike.\nEach card's destruction guide shows the hits at no upgrade, your current laser level and maxed laser damage, plus what a nova bomb and a ram do to it.\nAfter wave 10 the pattern repeats: waves 11+ reuse the toughest mix, and the bosses return in order — Classic again at wave 25, stronger every cycle." % [
		str(weapon.get("ship_name", "?")), dmg, interval, EnemyDatabase.scaling_note(),
	]
	_content.add_child(UIStyle.make_label(intro, 16, UIStyle.COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER, true))
	for category in EnemyDatabase.CATEGORIES:
		var header := UIStyle.make_section_header(category.to_upper())
		_content.add_child(header)
		UIStyle.make_divider(_content)
		for entry in _entries:
			if str(entry.get("category", "")) != category:
				continue
			_build_card(entry, dmg, interval, weapon)
	_content.add_child(UIStyle.make_section_header("NOT IN THIS BUILD"))
	UIStyle.make_divider(_content)
	_content.add_child(UIStyle.make_label(EnemyDatabase.NOT_IMPLEMENTED_NOTE, 15, UIStyle.COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER, true))
	_content.add_child(UIStyle.make_label("Estimates assume a ~500 px fight at your current weapon. Closer is faster, the enemy closes in, and upgrades shorten every time shown. Hits by laser level use your current ship's firepower — switching ships changes every number.", 14, UIStyle.COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER, true))
	refit_panel()


func _build_card(entry: Dictionary, dmg: int, interval: float, weapon: Dictionary) -> void:
	var hp := int(entry.get("hp", 1))
	var hits := EnemyDatabase.hits_to_destroy(hp, dmg)
	var ttk := EnemyDatabase.estimated_ttk(hp, dmg, interval)
	entry["hits"] = hits
	entry["ttk"] = ttk
	# Destruction Guide data (stored on the entry so the smoke test
	# can check the displayed numbers against live config).
	var is_boss := bool(entry.get("boss", false))
	var hits_rows: Array[Dictionary] = EnemyDatabase.hits_by_laser_level(hp)
	entry["hits_by_level"] = hits_rows
	entry["nova_bombs"] = EnemyDatabase.nova_bombs_to_destroy(hp, is_boss)
	entry["ram_damage"] = EnemyDatabase.ram_damage(is_boss)
	var card := UIStyle.make_panel()
	_content.add_child(card)
	var box := UIStyle.make_vbox(card, 6)
	# Head: sprite + name + where it first appears.
	var head := UIStyle.make_hbox(box, 12)
	var sprite_size := 120.0 if bool(entry.get("boss", false)) else 72.0
	head.add_child(_make_sprite(entry.get("sprite") as Texture2D, sprite_size))
	var name_box := UIStyle.make_vbox(head, 2)
	name_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_box.add_child(UIStyle.make_label(str(entry.get("name", "?")), 20, UIStyle.COLOR_VIOLET))
	name_box.add_child(UIStyle.make_label("%s  •  First seen: wave %d  •  Score: %d" % [
		str(entry.get("category", "")), int(entry.get("first_wave", 1)), int(entry.get("score", 0)),
	], 15, UIStyle.COLOR_MUTED))
	# Core stats.
	_add_stat(box, "HP", "%d" % hp)
	_add_stat(box, "Hits to destroy (your weapon)", "%d" % hits)
	_add_stat(box, "Est. time to destroy", "≈ %.1f s *" % ttk)
	_add_stat(box, "Move speed", "%.0f px/s" % float(entry.get("speed", 0.0)))
	_add_stat(box, "Contact damage", "1 life (and the enemy dies too)")
	_add_stat(box, "Projectile damage", "1 life per hit")
	var fire_interval := float(entry.get("fire_interval", -1.0))
	if fire_interval > 0.0:
		var per_10s := 10.0 / fire_interval
		_add_stat(box, "Firing", "every %.1f s — up to %.0f shots per 10 s" % [fire_interval, per_10s])
		if float(entry.get("bullet_speed", -1.0)) > 0.0:
			_add_stat(box, "Bullet speed", "%.0f px/s" % float(entry.get("bullet_speed", 0.0)))
		if float(entry.get("missile_speed", -1.0)) > 0.0:
			if int(entry.get("missile_every", 0)) <= 1:
				_add_stat(box, "Missile", "every shot, %.0f px/s" % float(entry.get("missile_speed", 0.0)))
			else:
				_add_stat(box, "Missile", "every %d shots, %.0f px/s" % [int(entry.get("missile_every", 3)), float(entry.get("missile_speed", 0.0))])
	else:
		_add_stat(box, "Firing", "— (no weapons)")
	if bool(entry.get("boss", false)):
		var boss_extra: Dictionary = entry.get("boss_extra", {})
		if str(boss_extra.get("detail", "")) != "":
			box.add_child(UIStyle.make_label(str(boss_extra.get("detail", "")), 15, UIStyle.COLOR_TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
		else:
			box.add_child(UIStyle.make_label("Boss: %d HP at wave 4, +%d HP per later boss (× difficulty). Phase 1: %d-bullet radial bursts every %.1f s. Phase 2 (below %d%% health): bursts every %.1f s plus a %d-missile aimed spread every %.1f s, with a %.1f s telegraph glow before each burst. Weakness: %s" % [
				hp, int(boss_extra.get("hp_per_index", 20)), int(boss_extra.get("burst_count", 16)),
				float(entry.get("fire_interval", 2.6)), int(float(boss_extra.get("phase2_fraction", 0.5)) * 100.0),
				float(boss_extra.get("burst_interval_p2", 1.8)), int(boss_extra.get("spread_count", 5)),
				float(boss_extra.get("spread_interval", 2.2)), float(boss_extra.get("telegraph", 0.5)),
				str(boss_extra.get("weakness", "None implemented.")),
			], 15, UIStyle.COLOR_TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
	box.add_child(UIStyle.make_label("Abilities: %s" % str(entry.get("special", "")), 15, UIStyle.COLOR_TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
	box.add_child(UIStyle.make_label("Strategy: %s" % str(entry.get("strategy", "")), 15, UIStyle.COLOR_CYAN, HORIZONTAL_ALIGNMENT_LEFT, true))
	# --- HOW TO DESTROY IT (Destruction Guide) ---
	box.add_child(UIStyle.make_section_header("HOW TO DESTROY IT"))
	var current_laser := int(weapon.get("laser_level", 0))
	var max_laser := int(weapon.get("laser_max_level", -1))
	box.add_child(UIStyle.make_label("Hits by laser level (%s): %s" % [
		str(weapon.get("ship_name", "?")), _hits_table_text(hits_rows, current_laser, max_laser),
	], 15, UIStyle.COLOR_TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
	if max_laser < 0:
		box.add_child(UIStyle.make_label("No maxed-laser column: the laser_damage upgrade has no max level in config, so no maxed value is shown.", 14, UIStyle.COLOR_MUTED, HORIZONTAL_ALIGNMENT_LEFT, true))
	var nova_bombs := int(entry.get("nova_bombs", 1))
	if is_boss:
		box.add_child(UIStyle.make_label("Nova bomb: %d damage per bomb — %d bombs to destroy it (within %.0f px of your ship, %.0f s cooldown)." % [
			EnemyDatabase.BOMB_DAMAGE_BOSS, nova_bombs, EnemyDatabase.BOMB_RADIUS_PX, EnemyDatabase.BOMB_COOLDOWN_S,
		], 15, UIStyle.COLOR_TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
		box.add_child(UIStyle.make_label("Ram: dents it for %d damage and costs you 1 life." % EnemyDatabase.RAM_DAMAGE_BOSS, 15, UIStyle.COLOR_TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
	else:
		box.add_child(UIStyle.make_label("Nova bomb: destroys it outright if it is within %.0f px of your ship (%.0f s cooldown). One bomb is enough." % [
			EnemyDatabase.BOMB_RADIUS_PX, EnemyDatabase.BOMB_COOLDOWN_S,
		], 15, UIStyle.COLOR_TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
		box.add_child(UIStyle.make_label("Ram: destroys it on contact, but costs you 1 life.", 15, UIStyle.COLOR_TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
		box.add_child(UIStyle.make_label("Weakness: No scripted weakness — sustained fire wins.", 15, UIStyle.COLOR_TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))
	box.add_child(UIStyle.make_label("First appears: wave %d%s." % [
		int(entry.get("first_wave", 1)), " (boss unlock wave)" if is_boss else "",
	], 15, UIStyle.COLOR_TEXT, HORIZONTAL_ALIGNMENT_LEFT, true))


## One line of the per-level hits table: "Lv 0 (no upgrade): 2 hits
## (1 dmg/shot)  •  Lv 2 (now): 1 hit (3 dmg/shot)  •  Lv 5 (maxed):
## 1 hit (6 dmg/shot)". Rows come from
## EnemyDatabase.hits_by_laser_level — real weapon math only.
func _hits_table_text(rows: Array[Dictionary], current_laser: int, max_laser: int) -> String:
	var parts: PackedStringArray = []
	for row in rows:
		var level := int(row.get("laser_level", 0))
		var tag := "no upgrade"
		if level == current_laser and level == 0:
			tag = "no upgrade, current"
		elif level == current_laser:
			tag = "now"
		elif level == max_laser:
			tag = "maxed"
		var hit_word := "hit" if int(row.get("hits", 0)) == 1 else "hits"
		parts.append("Lv %d (%s): %d %s (%d dmg/shot)" % [level, tag, int(row.get("hits", 0)), hit_word, int(row.get("damage", 0))])
	return "  •  ".join(parts)


func _add_stat(parent: Control, label: String, value: String) -> void:
	parent.add_child(UIStyle.make_label("%s: %s" % [label, value], 16, UIStyle.COLOR_TEXT))


func _make_sprite(tex: Texture2D, size: float) -> TextureRect:
	var rect := TextureRect.new()
	rect.texture = tex
	rect.custom_minimum_size = Vector2(size, size)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return rect
