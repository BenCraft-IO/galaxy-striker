class_name AdMobAdapter
extends RefCounted
## AdMobAdapter — the REAL network adapter behind the AdsManager
## interface. It wraps the Godot AdMob plugin's `Admob` node and
## translates its signals into the four signals AdsManager listens
## for (rewarded_earned / rewarded_closed / rewarded_failed_to_load /
## interstitial_closed), so the game never talks to the plugin
## directly and swapping networks later means swapping this adapter.
##
## PLUGIN (verified 2026-12-09, see PROGRESS.md — Ads section):
##   godot-sdk-integrations/godot-admob (successor of the archived
##   cengiz-pz/godot-android-admob-plugin), MIT, AssetLib "Admob".
##   Rewarded ads: load_rewarded_ad() / show_rewarded_ad(ad_id),
##   reward signal rewarded_ad_user_earned_reward.
##   Godot 4.3 line: the ARCHIVED cengiz-pz releases that state
##   "tested against and supports Godot version 4.3" (addon interface
##   v1) — the current godot-admob releases target Godot 4.5/4.6/4.7,
##   so do NOT install latest on this 4.3 project.
##   NOT INSTALLED YET: no addons/admob exists in this repo and no
##   Admob node is in main.tscn, so this adapter reports unavailable
##   until Ben (or a later build step) installs the 4.3 plugin.
##
## INSTALL (Ben / build step — NOT done headlessly, it changes the
## Android export): install the 4.3 plugin from AssetLib, enable it
## in Project Settings > Plugins, add an `Admob` node as a child of
## the Main scene, set its debug ad unit IDs to Google's TEST IDs
## (AdsManager.TEST_REWARDED_AD_UNIT_ID / TEST_INTERSTITIAL_AD_UNIT_ID),
## leave is_real = false, then Main binds it with
## AdsManager.bind_admob_node($Admob). VERIFY at install time that
## the method/signal names below still match the installed 4.3
## plugin release — the new godot-admob releases renamed signals to
## carry AdInfo objects, and the archived 4.3 line may differ in
## detail. If a name differs, fix it HERE only; AdsManager and the
## game never change.
##
## TEST ad unit IDs only (Google's public test IDs — using a real ID
## during development can get the AdMob account suspended):
##   rewarded:     ca-app-pub-3940256099942544/5224354917
##   interstitial: ca-app-pub-3940256099942544/1033173712
## Real IDs go in remote_config.json ad_units (Ben pastes them there
## after creating his AdMob account) — never in this file.

signal rewarded_earned
signal rewarded_closed
signal rewarded_failed_to_load
signal interstitial_closed

var _node: Node = null
var _rewarded_ready: bool = false
var _interstitial_ready: bool = false
var _rewarded_ad_id: String = ""
var _interstitial_ad_id: String = ""


## Bind the plugin's Admob node (Main calls this when the node
## exists). Returns false when the node is missing or is not the
## plugin node — the adapter stays unavailable and the game plays
## with no ads, never crashing on a missing plugin.
func bind_node(node: Node) -> bool:
	if node == null:
		return false
	if not node.has_method("initialize") or not node.has_method("load_rewarded_ad"):
		return false
	_unbind_node()
	_node = node
	if _node.has_signal("initialization_completed"):
		_node.connect("initialization_completed", _on_node_initialized)
	if _node.has_signal("rewarded_ad_loaded"):
		_node.connect("rewarded_ad_loaded", _on_node_rewarded_loaded)
	if _node.has_signal("rewarded_ad_failed_to_load"):
		_node.connect("rewarded_ad_failed_to_load", _on_node_rewarded_failed)
	if _node.has_signal("rewarded_ad_user_earned_reward"):
		_node.connect("rewarded_ad_user_earned_reward", _on_node_rewarded_earned)
	if _node.has_signal("rewarded_ad_dismissed_full_screen_content"):
		_node.connect("rewarded_ad_dismissed_full_screen_content", _on_node_rewarded_closed)
	if _node.has_signal("interstitial_ad_loaded"):
		_node.connect("interstitial_ad_loaded", _on_node_interstitial_loaded)
	if _node.has_signal("interstitial_ad_dismissed_full_screen_content"):
		_node.connect("interstitial_ad_dismissed_full_screen_content", _on_node_interstitial_closed)
	if _node.has_method("initialize"):
		_node.call("initialize")
	return true


func _unbind_node() -> void:
	if _node == null:
		return
	# Disconnect by callable: each handler is a method on this object.
	var handlers := {
		"initialization_completed": _on_node_initialized,
		"rewarded_ad_loaded": _on_node_rewarded_loaded,
		"rewarded_ad_failed_to_load": _on_node_rewarded_failed,
		"rewarded_ad_user_earned_reward": _on_node_rewarded_earned,
		"rewarded_ad_dismissed_full_screen_content": _on_node_rewarded_closed,
		"interstitial_ad_loaded": _on_node_interstitial_loaded,
		"interstitial_ad_dismissed_full_screen_content": _on_node_interstitial_closed,
	}
	for sig in handlers:
		if _node.has_signal(sig) and _node.is_connected(sig, handlers[sig]):
			_node.disconnect(sig, handlers[sig])
	_node = null
	_rewarded_ready = false
	_interstitial_ready = false


func is_available() -> bool:
	return _node != null and is_instance_valid(_node)


func is_rewarded_ready() -> bool:
	return is_available() and _rewarded_ready


func is_interstitial_ready() -> bool:
	return is_available() and _interstitial_ready


func load_rewarded() -> void:
	if not is_available():
		return
	# New godot-admob API: load_rewarded_ad(LoadAdRequest). The
	# ad unit ID itself lives on the Admob node (Inspector), set to
	# the TEST id until Ben pastes his real one into remote_config.
	if _node.has_method("load_rewarded_ad"):
		_node.call("load_rewarded_ad")


func load_interstitial() -> void:
	if not is_available():
		return
	if _node.has_method("load_interstitial_ad"):
		_node.call("load_interstitial_ad")


func show_rewarded() -> void:
	if not is_rewarded_ready():
		rewarded_failed_to_load.emit()
		return
	if _node.has_method("show_rewarded_ad"):
		_node.call("show_rewarded_ad", _rewarded_ad_id)


func show_interstitial() -> void:
	if not is_interstitial_ready():
		return
	if _node.has_method("show_interstitial_ad"):
		_node.call("show_interstitial_ad", _interstitial_ad_id)


# ------------------------------------------------------- plugin callbacks
# The new plugin passes AdInfo objects; the archived 4.3 line passed
# plain ad_id strings — both arrive here positionally, and only the
# ad id (first argument, when present) is read.

func _on_node_initialized(_status) -> void:
	load_rewarded()
	load_interstitial()


func _on_node_rewarded_loaded(ad_info, _response_info = null) -> void:
	_rewarded_ready = true
	_rewarded_ad_id = _ad_id_of(ad_info)


func _on_node_rewarded_failed(_ad_info, _error = null) -> void:
	_rewarded_ready = false
	rewarded_failed_to_load.emit()


func _on_node_rewarded_earned(_ad_info, _reward = null) -> void:
	rewarded_earned.emit()


func _on_node_rewarded_closed(_ad_info = null) -> void:
	_rewarded_ready = false
	rewarded_closed.emit()
	load_rewarded()


func _on_node_interstitial_loaded(ad_info, _response_info = null) -> void:
	_interstitial_ready = true
	_interstitial_ad_id = _ad_id_of(ad_info)


func _on_node_interstitial_closed(_ad_info = null) -> void:
	_interstitial_ready = false
	interstitial_closed.emit()
	load_interstitial()


func _ad_id_of(ad_info: Variant) -> String:
	if ad_info == null:
		return ""
	if ad_info is String:
		return ad_info
	if ad_info is Object and ad_info.has_method("get_ad_id"):
		return str(ad_info.call("get_ad_id"))
	return ""
