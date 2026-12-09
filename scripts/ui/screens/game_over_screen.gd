class_name GameOverScreen
extends MenuScreen
## Game over screen — UI workstream restyle.
## Final score, best score (from the save — updated on game over),
## coins earned and wave reached, shown as a summary panel with an
## explosion icon and a NEW BEST badge when the run set a record.
## RETRY starts a fresh run at wave 1. No back button — Android back
## goes to the main menu (Main handles it).
##
## Ads (2026-12-09, final design — developer remote switch only, no
## player toggle): when AdsManager.can_show_rewarded() is true the
## screen shows two player-initiated buttons, hidden otherwise
## (ads off / offline / no ad network = the player just sees RETRY
## and MAIN MENU, nothing else changes):
##   WATCH AD: +1 LIFE & RETRY LEVEL N — reward: Main restarts the
##     LOST level from its beginning with +1 life (never mid-level).
##   WATCH AD: +N COINS — reward: coins banked to the save.
## Rewards are granted ONLY after the ad completes (AdsManager);
## an early close shows "Ad closed — no reward" and grants nothing.

var _summary_label: Label
var _best_badge: Label
var _retry_button: Button
var _menu_button: Button
var _ad_life_button: Button
var _ad_coins_button: Button
var _ad_status_label: Label


func _init() -> void:
	screen_title = "GAME OVER"
	localized_title_key = "game_over"
	show_back_button = false


func _build_content() -> void:
	_content.add_child(UIStyle.make_icon("res://assets/explosions/explosion_med.png", 72.0))
	_best_badge = UIStyle.make_label("", 22, UIStyle.COLOR_AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	_best_badge.visible = false
	_content.add_child(_best_badge)
	_summary_label = UIStyle.make_label("", 20, UIStyle.COLOR_TEXT, HORIZONTAL_ALIGNMENT_CENTER)
	_content.add_child(_summary_label)
	var retry := UIStyle.make_button("RETRY", 26, UIStyle.COLOR_MAGENTA, Vector2(320, 64))
	_retry_button = retry
	retry.pressed.connect(func() -> void: ui.request_restart())
	_content.add_child(retry)
	_ad_life_button = UIStyle.make_button("WATCH AD: +1 LIFE & RETRY LEVEL", 20, UIStyle.COLOR_CYAN, Vector2(320, 58))
	_ad_life_button.pressed.connect(_on_watch_ad_for_life)
	_content.add_child(_ad_life_button)
	_ad_coins_button = UIStyle.make_button("WATCH AD: +100 COINS", 20, UIStyle.COLOR_AMBER, Vector2(320, 58))
	_ad_coins_button.pressed.connect(_on_watch_ad_for_coins)
	_content.add_child(_ad_coins_button)
	_ad_status_label = UIStyle.make_label("", 16, UIStyle.COLOR_AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	_content.add_child(_ad_status_label)
	var menu := UIStyle.make_button("MAIN MENU", 22, UIStyle.COLOR_MUTED)
	_menu_button = menu
	menu.pressed.connect(func() -> void: ui.request_quit_to_menu())
	_content.add_child(menu)
	AdsManager.reward_granted.connect(_on_ads_reward_granted)
	AdsManager.rewarded_failed.connect(_on_ads_reward_failed)


## Ad buttons are visible only when a rewarded ad can actually be
## shown (remote switch ON + online + network ready). Called from
## set_results() every time the screen is shown.
func refresh_ad_buttons() -> void:
	var show := AdsManager.can_show_rewarded()
	_ad_life_button.visible = show
	_ad_coins_button.visible = show
	if show:
		_ad_life_button.text = "WATCH AD: +1 LIFE & RETRY LEVEL %d" % GameManager.wave
		_ad_coins_button.text = "WATCH AD: +%d COINS" % AdsManager.get_rewarded_coins()
	_ad_status_label.text = ""


func _on_watch_ad_for_life() -> void:
	_ad_status_label.text = "Loading ad…"
	AdsManager.request_rewarded("extra_life", {"wave": GameManager.wave})


func _on_watch_ad_for_coins() -> void:
	_ad_status_label.text = "Loading ad…"
	AdsManager.request_rewarded("coins", {"amount": AdsManager.get_rewarded_coins()})


func _on_ads_reward_granted(kind: String, payload: Dictionary) -> void:
	if not visible:
		return
	match kind:
		"coins":
			_ad_status_label.text = "+%d COINS BANKED!" % int(payload.get("amount", 0))
			_ad_status_label.add_theme_color_override("font_color", UIStyle.COLOR_GOOD)
		"extra_life":
			# Main restarts the level on this signal; the screen
			# hides with it, so there is nothing to update here.
			pass
		_:
			pass


func _on_ads_reward_failed(kind: String, reason: String) -> void:
	if not visible:
		return
	if kind in ["extra_life", "coins"]:
		if reason == "closed_early":
			_ad_status_label.text = "Ad closed early — no reward."
		else:
			_ad_status_label.text = "Ad not available — try again."
		_ad_status_label.add_theme_color_override("font_color", UIStyle.COLOR_DANGER)


func refresh_localized_texts() -> void:
	super.refresh_localized_texts()
	if _retry_button != null:
		_retry_button.text = Localization.translate("retry", GameManager.language)
	if _menu_button != null:
		_menu_button.text = Localization.translate("main_menu", GameManager.language)


func set_results(score: int, best: int, coins: int, wave: int, kills: int = 0) -> void:
	var is_new_best := score >= best and score > 0
	_best_badge.visible = is_new_best
	if is_new_best:
		_best_badge.text = Localization.translate("new_best", GameManager.language)
	_summary_label.text = "Score:  %d\nBest:  %d\nCoins earned:  %d\nWave reached:  %d\nEnemies destroyed:  %d" % [score, best, coins, wave, kills]
	refresh_ad_buttons()
