class_name PilotGuideScreen
extends MenuScreen
## First-launch Pilot Guide (2026-12-09, Job 2).
## 7 illustrated pages, shown automatically on first launch (see
## UIManager.maybe_show_first_launch_guide) and replayable from the
## main menu. Navigation: PREVIOUS / NEXT / SKIP / START GAME buttons
## plus a horizontal swipe (left = next page, right = previous).
## Every fact on these pages comes from the real game: the floating
## joystick, FIRE + auto-fire, the nova bomb (320 px radius, 8 s
## cooldown, 10 damage to a boss), 5 lives (up to 7 with life
## power-ups) with a 0.9 s respawn and 2 s of invulnerability, coins / XP / levels / ships / Hangar.
## Page bodies stay English (the project's content convention —
## ship / upgrade / achievement text is English source data; only
## the chrome — titles and nav buttons — is localised).

const ARROW_LEFT_PATH := "res://assets/ui/icons/icon_arrow_left.png"
const ARROW_RIGHT_PATH := "res://assets/ui/icons/icon_arrow_right.png"
const PLAY_ICON_PATH := "res://assets/ui/icons/icon_play.png"

const PAGES := [
	{
		"title": "WELCOME, PILOT",
		"body": "Welcome to Galaxy Striker. You are humanity's last line of defense against hostile space forces.\n\nThis guide teaches the controls in 7 quick pages. Swipe left or tap NEXT to continue — you can replay it any time from PILOT GUIDE in the main menu.",
		"art": ["res://assets/ui/logo_galaxy_striker.png"],
		"art_wide": true,
	},
	{
		"title": "MOVEMENT",
		"body": "Touch the playfield and a floating joystick appears where your finger lands. Drag it to steer your ship in any direction — release to let go.\n\nYour ship is fast, and engine upgrades make it faster. It can never leave the screen.",
		"art": ["res://assets/ships/player/player_hero.png"],
		"art_size": 130.0,
	},
	{
		"title": "WEAPONS",
		"body": "Hold FIRE to shoot. Turn on auto-fire in Settings and your ship shoots on its own.\n\nEvery shot's damage comes from your loadout: laser upgrades in the Hangar plus your ship's firepower. Stronger lasers and a faster fire rate mean more damage every second.",
		"art": ["res://assets/projectiles/laser_cyan.png"],
		"art_size": 130.0,
	},
	{
		"title": "NOVA BOMB",
		"body": "Tap BOMB to detonate a nova bomb.\n\nIt destroys every normal enemy and asteroid within 320 px of your ship, deals heavy damage to a boss caught in the blast, and clears every enemy bullet on screen.\n\nCooldown: 8 seconds. The HUD shows when it is ready.",
		"art": ["res://assets/explosions/starburst_purple.png"],
		"art_size": 130.0,
	},
	{
		"title": "SURVIVAL",
		"body": "You have 5 lives. Every enemy bullet and every collision costs 1 life — there are no grazing hits.\n\nA shield charge absorbs one hit completely — grab a shield power-up and the next hit breaks the shield instead of costing a life.\n\nA life power-up adds an extra life, up to 7 total.\n\nWhen you lose a life, your ship explodes and respawns after a short moment with 2 seconds of invulnerability, flashing so you can see it.\n\nLose all your lives and it is Game Over — RETRY starts a fresh run.",
		"art": ["res://assets/ui/icons/icon_heart.png", "res://assets/ui/icons/icon_heart.png", "res://assets/ui/icons/icon_heart.png", "res://assets/ui/icons/icon_heart.png", "res://assets/ui/icons/icon_heart.png"],
		"art_size": 44.0,
	},
	{
		"title": "PROGRESSION",
		"body": "Destroyed enemies drop coins and XP.\n\nCoins buy new ships in SHIPS and upgrades in the HANGAR — stronger hulls, lasers, fire rate and engines. XP raises your level and pays bonus coins.\n\nClear waves to unlock harder levels in LEVELS. Boss waves come every 3rd wave from wave 4.",
		"art": ["res://assets/powerups/powerup_coin.png", "res://assets/powerups/powerup_gem.png", "res://assets/powerups/powerup_star.png"],
		"art_size": 72.0,
	},
	{
		"title": "READY, PILOT",
		"body": "Pilot, your mission begins now!\n\nGood hunting — and when you want to know what you are up against, the ENEMY DATABASE in the main menu lists every ship, its health, its weapons and how to beat it.",
		"art": ["res://assets/ships/bosses/boss_a2.png"],
		"art_size": 150.0,
	},
]

var _page_index: int = 0
var _illustration_box: HBoxContainer
var _page_title: Label
var _page_body: Label
var _prev_button: Button
var _skip_button: Button
var _next_button: Button
var _page_label: Label
var _icon_arrow_left: Texture2D
var _icon_arrow_right: Texture2D
var _icon_play: Texture2D


func _init() -> void:
	screen_title = "PILOT GUIDE"
	localized_title_key = "pilot_guide"
	has_footer = true


func _build_content() -> void:
	_illustration_box = UIStyle.make_hbox(_content, 12)
	_illustration_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_page_title = UIStyle.make_label("", 24, UIStyle.COLOR_VIOLET, HORIZONTAL_ALIGNMENT_CENTER)
	_content.add_child(_page_title)
	_page_body = UIStyle.make_label("", 18, UIStyle.COLOR_TEXT, HORIZONTAL_ALIGNMENT_CENTER, true)
	_page_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content.add_child(_page_body)


func _build_footer() -> void:
	_icon_arrow_left = load(ARROW_LEFT_PATH) as Texture2D
	_icon_arrow_right = load(ARROW_RIGHT_PATH) as Texture2D
	_icon_play = load(PLAY_ICON_PATH) as Texture2D
	_prev_button = UIStyle.make_button("PREVIOUS", 18, UIStyle.COLOR_CYAN, Vector2(132, 56))
	_prev_button.icon = _icon_arrow_left
	_prev_button.expand_icon = true
	_prev_button.pressed.connect(_on_prev_pressed)
	_footer.add_child(_prev_button)
	_skip_button = UIStyle.make_button("SKIP", 18, UIStyle.COLOR_MUTED, Vector2(104, 56))
	_skip_button.pressed.connect(_on_skip_pressed)
	_footer.add_child(_skip_button)
	_page_label = UIStyle.make_label("", 20, UIStyle.COLOR_MUTED, HORIZONTAL_ALIGNMENT_CENTER)
	_page_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_footer.add_child(_page_label)
	_next_button = UIStyle.make_button("NEXT", 18, UIStyle.COLOR_CYAN, Vector2(132, 56))
	_next_button.icon = _icon_arrow_right
	_next_button.expand_icon = true
	_next_button.pressed.connect(_on_next_pressed)
	_footer.add_child(_next_button)
	_show_page(0)


func show_screen() -> void:
	super.show_screen()
	# Replay always starts on page 1.
	_show_page(0)


func refresh_localized_texts() -> void:
	super.refresh_localized_texts()
	if _prev_button != null:
		_show_page(_page_index)


func _on_horizontal_swipe(direction: int) -> void:
	# Swipe left (finger moves left) = next page, like turning a
	# book page; swipe right = previous page.
	if direction < 0:
		_on_next_pressed()
	elif direction > 0:
		_on_prev_pressed()


## The guide turns pages on a horizontal swipe even when the
## current page fits without scrolling (see MenuScreen).
func _handles_horizontal_swipe() -> bool:
	return true


func _on_prev_pressed() -> void:
	_show_page(_page_index - 1)


func _on_next_pressed() -> void:
	if _page_index >= PAGES.size() - 1:
		_finish_and_play()
	else:
		_show_page(_page_index + 1)


func _on_skip_pressed() -> void:
	_mark_seen()
	ui.go_back()


func _finish_and_play() -> void:
	_mark_seen()
	ui.request_play(1)


func _mark_seen() -> void:
	if ui != null:
		ui.set_player_value("pilot_guide_seen", true)
		# Double-show hardening (2026-12-09): verify the flag
		# actually reached disk — if the write failed the guide
		# would show again next launch. Retry once, loudly.
		if not bool(SaveManager.load_data().get("player", {}).get("pilot_guide_seen", false)):
			push_error("[PilotGuide] pilot_guide_seen did not persist; retrying once.")
			ui.set_player_value("pilot_guide_seen", true)


func _show_page(index: int) -> void:
	_page_index = clampi(index, 0, PAGES.size() - 1)
	var page: Dictionary = PAGES[_page_index]
	# Illustration: one TextureRect per art entry (a row of hearts
	# on the SURVIVAL page, coin + gem + star on PROGRESSION).
	for child in _illustration_box.get_children():
		child.free()
	var art: Array = page.get("art", [])
	var art_size := float(page.get("art_size", 120.0))
	for path in art:
		var icon := UIStyle.make_icon(str(path), art_size)
		if bool(page.get("art_wide", false)):
			icon.custom_minimum_size = Vector2(320, 110)
		_illustration_box.add_child(icon)
	_page_title.text = str(page.get("title", ""))
	_page_body.text = str(page.get("body", ""))
	_page_label.text = "%d / %d" % [_page_index + 1, PAGES.size()]
	_prev_button.disabled = _page_index == 0
	_prev_button.text = Localization.translate("previous", GameManager.language)
	_skip_button.text = Localization.translate("skip", GameManager.language)
	if _page_index >= PAGES.size() - 1:
		_next_button.text = Localization.translate("start_game", GameManager.language)
		_next_button.icon = _icon_play
		UIStyle.button_styles(_next_button, UIStyle.COLOR_MAGENTA)
		_next_button.custom_minimum_size = Vector2(190, 56)
	else:
		_next_button.text = Localization.translate("next", GameManager.language)
		_next_button.icon = _icon_arrow_right
		UIStyle.button_styles(_next_button, UIStyle.COLOR_CYAN)
		_next_button.custom_minimum_size = Vector2(132, 56)
