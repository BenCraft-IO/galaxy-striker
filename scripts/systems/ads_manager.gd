extends Node
## AdsManager — the ONE ads interface for Galaxy Striker (2026-12-09).
## The game never talks to an ad network directly: every ad goes
## through here, and networks live behind adapters (see
## scripts/systems/adapters/): FakeAdAdapter for headless tests,
## AdMobAdapter for the real AdMob plugin. A new network joins as a
## new adapter implementing the same four signals + show/load
## methods — that is the mediation-ready design (see PROGRESS.md).
##
## FINAL DESIGN (Ben, voice call 2026-12-09 — "final build";
## ads made PERMANENT by Ben 2026-12-10):
## - Ads are permanently ON. The old developer-only remote switch
##   (ads_enabled in remote_config.json) was removed and hidden
##   under '#' in is_ads_enabled() and _apply_dict() — there is no
##   on/off switch anymore, and no player-facing ads toggle exists.
## - NO forced ads, NO redirects. Rewarded ads show ONLY when the
##   player taps a "WATCH AD" button. Interstitials show ONLY at a
##   natural break (game over) and are capped per day (remote config).
## - Reward granted ONLY after the ad completes (the adapter's
##   rewarded_earned signal). An early close or a failed load grants
##   NOTHING — the pending reward is discarded, never paid.
## - Rewarded uses (all player-initiated, none count against the
##   daily interstitial cap):
##     extra_life — +1 life and RETRY THE LOST LEVEL FROM ITS
##       BEGINNING (never a mid-level continue). Main restarts the
##       level with STARTING_LIVES + 1 lives on reward_granted.
##     coins — banked coins (config rewarded_coins, default 100).
##     unlock — ships/skins/themes by watching ads instead of paying
##       coins: ads_needed = ceil(coin_price / ad_coins_value),
##       ad_coins_value default 1000 (remote config, so Ben's
##       example holds: a 5000-coin ship = 5 x 30 s ads).
## - Affiliate / house-ad slot: SEPARATE remote toggle
##   (affiliate_enabled, default OFF), independent of ads_enabled.
##   Shows Ben's own promos (his games, Kacer Shohor, portfolio, or
##   a future affiliate offer) as in-game cards; taps open the link
##   with OS.shell_open. No affiliate network is integrated.
## - Offline-first: when offline, can_show_rewarded() /
##   can_show_interstitial() are false and the UI hides the ad
##   buttons — the game stays fully playable.
## - Ads bookkeeping lives in its OWN user:// files (cache, daily
##   count, unlock progress) — the player save file
##   (SaveManager.save_data) is never restructured for ads; only the
##   normal coin/unlock writes go through it.
##
## REMOTE CONFIG — file: res://remote_config.json (repo root; the
## live copy is the same file in the GitHub repo). Ben edits it in
## GitHub; the game fetches it from REMOTE_CONFIG_URL at startup.
##   ads_enabled — REMOVED (was the master switch; ads are now
##     permanently ON, see is_ads_enabled()).
##   interstitial_daily_cap (int, default 3, clamped 0..10) — max
##     automatic interstitials per player per day.
##   rewarded_coins (int, default 100) — coins per rewarded ad.
##   ad_coins_value (int, default 1000, clamped 100..10000) — how
##     many coins of unlock value one rewarded ad is worth.
##   affiliate_enabled (bool, default false) — house-ad slot switch.
##   promos (Array of {title, image, link}) — house-ad cards.
##   ad_units {rewarded, interstitial} — REAL AdMob unit IDs, empty
##     until Ben creates his AdMob account; empty means Google TEST IDs.
##
## Registered as an autoload in project.godot (after AudioManager).

signal remote_config_loaded(config: Dictionary)
signal reward_granted(kind: String, payload: Dictionary)
signal rewarded_failed(kind: String, reason: String)
signal interstitial_shown
signal interstitial_blocked(reason: String)

## Live remote config. TO CONFIRM: the game repo is not on GitHub yet
## (no push — blocked until Ben installs the Muse GitHub App), so
## this URL is the EXPECTED raw URL for BenCraft-IO/galaxy-striker
## once it is pushed; verify the owner/repo at push time. Until the
## fetch succeeds, the bundled res://remote_config.json + the local
## cache are used, and a failed fetch is harmless (ads stay off).
const REMOTE_CONFIG_URL := "https://raw.githubusercontent.com/BenCraft-IO/galaxy-striker/main/remote_config.json"
const BUNDLED_CONFIG_PATH := "res://remote_config.json"
const CACHE_PATH := "user://ads_remote_cache.json"
const DAILY_PATH := "user://ads_daily.json"
const UNLOCKS_PATH := "user://ads_unlock_progress.json"

## Google's public TEST ad unit IDs (Android) — verified against
## Google's AdMob docs 2026-12-09. Using a real ID during
## development can get the AdMob account suspended, so TEST IDs are
## used until Ben pastes his real IDs into remote_config.json.
const TEST_APP_ID := "ca-app-pub-3940256099942544~3347511713"
const TEST_REWARDED_AD_UNIT_ID := "ca-app-pub-3940256099942544/5224354917"
const TEST_INTERSTITIAL_AD_UNIT_ID := "ca-app-pub-3940256099942544/1033173712"

const DEFAULT_INTERSTITIAL_DAILY_CAP := 3
const DEFAULT_REWARDED_COINS := 100
const DEFAULT_AD_COINS_VALUE := 1000
const MAX_DAILY_CAP := 10

var _remote: Dictionary = {}
var _online: bool = false
var _adapter: RefCounted = null
var _admob_adapter: AdMobAdapter = null
var _pending_reward: Dictionary = {}
var _daily: Dictionary = {}
var _unlock_progress: Dictionary = {}
var _http: HTTPRequest = null
var _fetch_in_flight: bool = false


func _ready() -> void:
	_remote = _default_config()
	# Bundled defaults first, then the last-known cached fetch over
	# them — so a returning player keeps Ben's last switch position
	# even before the first fetch of this session completes.
	_apply_dict(_load_json_file(BUNDLED_CONFIG_PATH))
	_apply_dict(_load_json_file(CACHE_PATH))
	_daily = _load_json_file(DAILY_PATH)
	_unlock_progress = _load_json_file(UNLOCKS_PATH)
	_http = HTTPRequest.new()
	add_child(_http)
	_http.request_completed.connect(_on_fetch_completed)
	print("[AdsManager] Ready. ads_enabled=%s (bundled/cache), online=%s, adapter=%s." % [str(is_ads_enabled()), str(_online), "none"])


# ------------------------------------------------------------ remote config

func _default_config() -> Dictionary:
	return {
		"ads_enabled": true,
		"interstitial_daily_cap": DEFAULT_INTERSTITIAL_DAILY_CAP,
		"rewarded_coins": DEFAULT_REWARDED_COINS,
		"ad_coins_value": DEFAULT_AD_COINS_VALUE,
		"affiliate_enabled": false,
		"promos": [],
		"ad_units": {"rewarded": "", "interstitial": ""},
	}


## Fetch the live config (called by Main at startup, NOT in smoke
## mode — the smoke test drives the config directly so the suite
## never depends on the network). Async: a failure leaves the
## current (bundled/cached) values untouched and the game plays on.
func fetch_remote_config() -> void:
	if _fetch_in_flight or _http == null:
		return
	_fetch_in_flight = true
	var err := _http.request(REMOTE_CONFIG_URL)
	if err != OK:
		_fetch_in_flight = false
		_online = false
		push_warning("[AdsManager] Remote config request failed to start (err %d)." % err)


func _on_fetch_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	_fetch_in_flight = false
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		# Offline (or repo not pushed yet — the URL 404s until the
		# first push): keep the last-known values, default OFF.
		_online = false
		return
	var json := JSON.new()
	if json.parse(body.get_string_from_utf8()) != OK:
		_online = false
		push_warning("[AdsManager] Remote config is not valid JSON; keeping current values.")
		return
	if not (json.data is Dictionary):
		_online = false
		return
	_online = true
	apply_remote_config_dict(json.data, true)
	remote_config_loaded.emit(_remote.duplicate(true))


## Validate + apply a remote-config dictionary. Unknown keys are
## ignored; bad values fall back to the current/default value instead
## of breaking ads. `persist_cache` writes the accepted config to
## the local cache — the smoke test passes false so a test config
## never leaks into a real launch.
func apply_remote_config_dict(data: Dictionary, persist_cache: bool = false) -> void:
	_apply_dict(data)
	if persist_cache:
		_save_json_file(CACHE_PATH, _remote)
	remote_config_loaded.emit(_remote.duplicate(true))


func _apply_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	# Ads are permanently ON — the remote ads_enabled switch is ignored.
	# if data.has("ads_enabled") and data["ads_enabled"] is bool:
	# 	_remote["ads_enabled"] = bool(data["ads_enabled"])
	if data.has("interstitial_daily_cap"):
		_remote["interstitial_daily_cap"] = clampi(int(data["interstitial_daily_cap"]), 0, MAX_DAILY_CAP)
	if data.has("rewarded_coins"):
		_remote["rewarded_coins"] = clampi(int(data["rewarded_coins"]), 0, 10000)
	if data.has("ad_coins_value"):
		_remote["ad_coins_value"] = clampi(int(data["ad_coins_value"]), 100, 10000)
	if data.has("affiliate_enabled") and data["affiliate_enabled"] is bool:
		_remote["affiliate_enabled"] = bool(data["affiliate_enabled"])
	if data.has("promos") and data["promos"] is Array:
		_remote["promos"] = _validate_promos(data["promos"])
	if data.has("ad_units") and data["ad_units"] is Dictionary:
		var units: Dictionary = _remote.get("ad_units", {})
		var incoming: Dictionary = data["ad_units"]
		for key in ["rewarded", "interstitial"]:
			if incoming.has(key) and incoming[key] is String:
				units[key] = str(incoming[key])
		_remote["ad_units"] = units


func _validate_promos(promos: Array) -> Array:
	var clean: Array = []
	for promo in promos:
		if not (promo is Dictionary):
			continue
		var title := str(promo.get("title", "")).strip_edges()
		var link := str(promo.get("link", "")).strip_edges()
		if title == "" or not link.begins_with("https://"):
			continue
		clean.append({
			"title": title,
			"image": str(promo.get("image", "")),
			"link": link,
		})
	return clean


func get_remote_config() -> Dictionary:
	return _remote.duplicate(true)


func is_ads_enabled() -> bool:
	# Ads are permanently ON (Ben, 2026-12-10). The remote on/off
	# switch is hidden under '#' — do not re-enable it without Ben.
	# return bool(_remote.get("ads_enabled", false))
	return true


func get_interstitial_daily_cap() -> int:
	return int(_remote.get("interstitial_daily_cap", DEFAULT_INTERSTITIAL_DAILY_CAP))


func get_rewarded_coins() -> int:
	return int(_remote.get("rewarded_coins", DEFAULT_REWARDED_COINS))


func get_ad_coins_value() -> int:
	return int(_remote.get("ad_coins_value", DEFAULT_AD_COINS_VALUE))


func is_affiliate_enabled() -> bool:
	return bool(_remote.get("affiliate_enabled", false))


func get_rewarded_ad_unit_id() -> String:
	var real := str((_remote.get("ad_units", {}) as Dictionary).get("rewarded", ""))
	return real if real != "" else TEST_REWARDED_AD_UNIT_ID


func get_interstitial_ad_unit_id() -> String:
	var real := str((_remote.get("ad_units", {}) as Dictionary).get("interstitial", ""))
	return real if real != "" else TEST_INTERSTITIAL_AD_UNIT_ID


## Online = the last remote-config fetch succeeded (or test mode
## forced it). There is no cheaper reliable "is online" check in
## Godot — a failed fetch IS the offline signal, and ads hide.
func is_online() -> bool:
	return _online


# ---------------------------------------------------------------- adapters
# Mediation-ready: the game only ever calls these adapter methods /
# signals. A new network (Unity LevelPlay, AppLovin MAX, ironSource,
# Vungle, Pangle, Mintegral, Chartboost) joins as a new adapter with
# the same interface; AdsManager picks the best available one and
# the game code never changes. AdMob is the first and only adapter
# wired today — the rest are a documented plan, not code.

func _set_adapter(adapter: RefCounted) -> void:
	if _adapter != null and is_instance_valid(_adapter):
		for sig in ["rewarded_earned", "rewarded_closed", "rewarded_failed_to_load", "interstitial_closed"]:
			if _adapter.has_signal(sig):
				var callable := Callable(self, "_on_adapter_" + sig)
				if _adapter.is_connected(sig, callable):
					_adapter.disconnect(sig, callable)
	_adapter = adapter
	if _adapter == null:
		return
	_adapter.connect("rewarded_earned", _on_adapter_rewarded_earned)
	_adapter.connect("rewarded_closed", _on_adapter_rewarded_closed)
	_adapter.connect("rewarded_failed_to_load", _on_adapter_rewarded_failed)
	_adapter.connect("interstitial_closed", _on_adapter_interstitial_closed)


## Headless/test adapter (smoke test). Also the fallback on any
## build with no real plugin: ads are testable, never real.
func enable_test_mode() -> void:
	_set_adapter(FakeAdAdapter.new())
	_online = true
	print("[AdsManager] Test mode on (FakeAdAdapter, online forced).")


func disable_test_mode() -> void:
	_set_adapter(null)
	_online = false


## Bind the real AdMob plugin node (Main calls this when an Admob
## node exists in the Main scene). Returns false when the plugin is
## not installed — ads stay unavailable, game unaffected.
func bind_admob_node(node: Node) -> bool:
	if _admob_adapter == null:
		_admob_adapter = AdMobAdapter.new()
	if not _admob_adapter.bind_node(node):
		return false
	_set_adapter(_admob_adapter)
	return true


func get_adapter() -> RefCounted:
	return _adapter


func _adapter_ready_for(kind: String) -> bool:
	if _adapter == null or not is_instance_valid(_adapter):
		return false
	if not _adapter.has_method("is_available") or not bool(_adapter.call("is_available")):
		return false
	if kind == "rewarded":
		return not _adapter.has_method("is_rewarded_ready") or bool(_adapter.call("is_rewarded_ready"))
	return not _adapter.has_method("is_interstitial_ready") or bool(_adapter.call("is_interstitial_ready"))


# ------------------------------------------------------------ rewarded ads
# Rewarded ads are PLAYER-INITIATED ONLY and NEVER count against the
# daily interstitial cap. A reward is granted only inside
# _on_adapter_rewarded_earned — never on show, never on dismiss.

func can_show_rewarded() -> bool:
	return is_ads_enabled() and _online and _adapter_ready_for("rewarded")


## Ask the adapter to show a rewarded ad for `kind`:
##   "extra_life" {"wave": int} — +1 life, retry that level from start.
##   "coins" {"amount": int} — banked coins.
##   "unlock" {"item_type": "ship"|"skin", "item_id": String,
##     "ads_needed": int} — one ad toward unlocking that item.
## Returns false (and emits rewarded_failed) when ads are unavailable
## — the caller must not assume an ad is showing.
func request_rewarded(kind: String, payload: Dictionary) -> bool:
	if not kind in ["extra_life", "coins", "unlock"]:
		rewarded_failed.emit(kind, "unknown_reward")
		return false
	if not can_show_rewarded():
		rewarded_failed.emit(kind, "unavailable")
		return false
	match kind:
		"extra_life":
			if int(payload.get("wave", 0)) < 1:
				rewarded_failed.emit(kind, "bad_payload")
				return false
		"coins":
			if int(payload.get("amount", 0)) <= 0:
				rewarded_failed.emit(kind, "bad_payload")
				return false
		"unlock":
			if not str(payload.get("item_type", "")) in ["ship", "skin"]:
				rewarded_failed.emit(kind, "bad_payload")
				return false
			if str(payload.get("item_id", "")) == "" or int(payload.get("ads_needed", 0)) < 1:
				rewarded_failed.emit(kind, "bad_payload")
				return false
	_pending_reward = {"kind": kind, "payload": payload.duplicate()}
	_adapter.call("show_rewarded")
	return true


func _on_adapter_rewarded_earned() -> void:
	if _pending_reward.is_empty():
		return
	var kind := str(_pending_reward.get("kind", ""))
	var payload: Dictionary = _pending_reward.get("payload", {})
	_pending_reward = {}
	_grant_reward(kind, payload)


func _on_adapter_rewarded_closed() -> void:
	# Dismissed with no earned signal first = the player closed
	# early: the pending reward is discarded, NOT granted.
	if _pending_reward.is_empty():
		return
	var kind := str(_pending_reward.get("kind", ""))
	_pending_reward = {}
	rewarded_failed.emit(kind, "closed_early")
	print("[AdsManager] Rewarded ad closed early (%s) — no reward granted." % kind)


func _on_adapter_rewarded_failed() -> void:
	if _pending_reward.is_empty():
		return
	var kind := str(_pending_reward.get("kind", ""))
	_pending_reward = {}
	rewarded_failed.emit(kind, "load_failed")
	print("[AdsManager] Rewarded ad failed to load (%s) — no reward granted." % kind)


func _on_adapter_interstitial_closed() -> void:
	pass


## The ONLY place rewards are granted — called exclusively from the
## earned signal. "extra_life" is not applied here: Main owns level
## restarts, so it is handed off via reward_granted.
func _grant_reward(kind: String, payload: Dictionary) -> void:
	match kind:
		"extra_life":
			print("[AdsManager] Reward earned: extra life, retry level %d from the start." % int(payload.get("wave", 1)))
			reward_granted.emit(kind, payload)
		"coins":
			var amount := int(payload.get("amount", 0))
			var total := _grant_banked_coins(amount)
			var out := payload.duplicate()
			out["banked_coins"] = total
			out["message"] = "AD REWARD: +%d COINS" % amount
			print("[AdsManager] Reward earned: +%d coins (banked total %d)." % [amount, total])
			reward_granted.emit(kind, out)
		"unlock":
			var out := _grant_unlock_progress(payload)
			print("[AdsManager] Reward earned: unlock %s %s (%d/%d ads)%s." % [str(payload.get("item_type", "")), str(payload.get("item_id", "")), int(out.get("ads_watched", 0)), int(out.get("ads_needed", 0)), " — UNLOCKED" if bool(out.get("unlocked", false)) else ""])
			reward_granted.emit(kind, out)


func _grant_banked_coins(amount: int) -> int:
	var data := SaveManager.load_data()
	var player: Dictionary = data.get("player", {})
	player["coins"] = maxi(0, int(player.get("coins", 0)) + amount)
	data["player"] = player
	if not SaveManager.save_data(data):
		push_warning("[AdsManager] Failed to bank rewarded coins.")
	return int(player["coins"])


## One completed ad toward an unlock. Progress persists across
## sessions; when ads_watched reaches ads_needed the item unlocks
## for free (no coins spent) and progress resets.
func _grant_unlock_progress(payload: Dictionary) -> Dictionary:
	var item_type := str(payload.get("item_type", ""))
	var item_id := str(payload.get("item_id", ""))
	var needed := int(payload.get("ads_needed", 1))
	var key := "%s:%s" % [item_type, item_id]
	var watched := int(_unlock_progress.get(key, 0)) + 1
	var unlocked := false
	if watched >= needed:
		if item_type == "ship":
			var result := ProgressionManager.unlock_ship_free(item_id)
			unlocked = bool(result.get("ok", false))
		else:
			var result2 := ProgressionManager.unlock_skin_free(item_id)
			unlocked = bool(result2.get("ok", false))
		if unlocked:
			_unlock_progress.erase(key)
		else:
			# Already owned (e.g. bought with coins meanwhile):
			# count it unlocked, don't keep charging ads.
			unlocked = true
			_unlock_progress.erase(key)
	else:
		_unlock_progress[key] = watched
	_save_json_file(UNLOCKS_PATH, _unlock_progress)
	var out := payload.duplicate()
	out["ads_watched"] = watched if not unlocked else needed
	out["unlocked"] = unlocked
	out["message"] = ("UNLOCKED: %s!" % item_id.to_upper()) if unlocked else ("AD %d OF %d — %d MORE TO UNLOCK" % [mini(watched, needed), needed, needed - watched])
	return out


# ------------------------------------------------------------- unlock math

## Ads needed to unlock an item priced at `coin_price` coins.
## 1 ad = ad_coins_value coins of unlock value (default 1000, so
## Ben's example holds: 5000 coins = 5 ads, 12000 = 12 ads).
func ads_needed_for_cost(coin_price: int) -> int:
	if coin_price <= 0:
		return 0
	return int(ceil(float(coin_price) / float(get_ad_coins_value())))


func get_unlock_progress(item_type: String, item_id: String) -> int:
	return int(_unlock_progress.get("%s:%s" % [item_type, item_id], 0))


func ads_remaining_for_unlock(item_type: String, item_id: String, coin_price: int) -> int:
	var needed := ads_needed_for_cost(coin_price)
	return maxi(0, needed - get_unlock_progress(item_type, item_id))


# --------------------------------------------------------- interstitial ads
# Automatic ads, ONLY at a natural break (Main calls
# try_show_interstitial() from the game-over path, never mid-run),
# capped per player per day. Rewarded ads never touch this count.

func get_interstitials_today() -> int:
	_rollover_daily_if_needed()
	return int(_daily.get("interstitials_shown", 0))


func can_show_interstitial() -> bool:
	if not is_ads_enabled() or not _online:
		return false
	if not _adapter_ready_for("interstitial"):
		return false
	return get_interstitials_today() < get_interstitial_daily_cap()


## Attempt one automatic interstitial at a natural break. Returns
## false (and emits interstitial_blocked) when ads are off, offline,
## the adapter is not ready, or the daily cap is reached. The count
## increments when the ad is REQUESTED (shown), not on impression.
func try_show_interstitial() -> bool:
	if not can_show_interstitial():
		var reason := "ads_off"
		if is_ads_enabled() and not _online:
			reason = "offline"
		elif is_ads_enabled() and _online and get_interstitials_today() >= get_interstitial_daily_cap():
			reason = "daily_cap"
		elif is_ads_enabled() and _online:
			reason = "not_ready"
		interstitial_blocked.emit(reason)
		return false
	_rollover_daily_if_needed()
	_daily["interstitials_shown"] = int(_daily.get("interstitials_shown", 0)) + 1
	_daily["date"] = _today_string()
	_save_json_file(DAILY_PATH, _daily)
	_adapter.call("show_interstitial")
	interstitial_shown.emit()
	print("[AdsManager] Interstitial %d/%d today." % [int(_daily["interstitials_shown"]), get_interstitial_daily_cap()])
	return true


func _today_string() -> String:
	return Time.get_date_string_from_system()


func _rollover_daily_if_needed() -> void:
	var today := _today_string()
	if str(_daily.get("date", "")) != today:
		_daily = {"date": today, "interstitials_shown": 0}
		_save_json_file(DAILY_PATH, _daily)


# --------------------------------------------------------- affiliate / promos
# Ben's OWN promo cards — separate from the ad network, controlled
# only by affiliate_enabled. A promo is {title, image, link}:
#   title: card text (required).
#   image: res:// texture path shown on the card, "" for text-only
#     (a remote image URL is NOT fetched — keep cards offline-safe).
#   link: https:// URL opened with OS.shell_open on tap (required).
# Example (Ben fills this in remote_config.json promos):
#   {"title": "KACER SHOHOR — Bangla quotes, every night",
#    "image": "", "link": "https://www.instagram.com/kacershohorofficial"}

func get_promos() -> Array:
	if not is_affiliate_enabled():
		return []
	return (_remote.get("promos", []) as Array).duplicate()


func open_promo(promo: Dictionary) -> bool:
	var link := str(promo.get("link", ""))
	if not link.begins_with("https://"):
		return false
	OS.shell_open(link)
	print("[AdsManager] Promo opened: %s" % link)
	return true


# ------------------------------------------------------------- test hooks
# Smoke-test only. Test mode forces online + the fake adapter; the
# daily hooks let the suite prove the date rollover without waiting
# a day. None of these persist a test config to the cache.

func set_online_for_test(value: bool) -> void:
	_online = value


func set_daily_for_test(date_string: String, count: int) -> void:
	_daily = {"date": date_string, "interstitials_shown": maxi(0, count)}
	_save_json_file(DAILY_PATH, _daily)


func reset_daily_for_test() -> void:
	_daily = {"date": _today_string(), "interstitials_shown": 0}
	_save_json_file(DAILY_PATH, _daily)


func reset_test_state() -> void:
	reset_daily_for_test()
	_unlock_progress = {}
	_save_json_file(UNLOCKS_PATH, _unlock_progress)
	_pending_reward = {}
	_remote = _default_config()


# ------------------------------------------------------------------ storage

func _load_json_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		return {}
	if json.data is Dictionary:
		return json.data
	return {}


func _save_json_file(path: String, data: Dictionary) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_warning("[AdsManager] Could not write %s." % path)
		return
	file.store_string(JSON.stringify(data))
	file.close()
