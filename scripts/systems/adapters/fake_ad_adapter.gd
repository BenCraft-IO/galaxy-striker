class_name FakeAdAdapter
extends RefCounted
## FakeAdAdapter — test/stand-in ad network behind the AdsManager
## interface. Used headlessly (Linux smoke test) and on any build
## where no real ad plugin is installed. It never shows a real ad:
## show_rewarded() completes synchronously as if the player watched
## the whole ad, unless a test flag says otherwise.
##
## Signals mirror the real AdMob adapter so AdsManager treats both
## identically:
##   rewarded_earned — the player watched the ad to the end.
##   rewarded_closed — the full-screen ad was dismissed. Fires AFTER
##     rewarded_earned on a completed view, and ALONE when the player
##     closes early — that is how AdsManager tells the two apart.
##   rewarded_failed_to_load — the ad could not be shown at all.
##   interstitial_closed — an interstitial was dismissed.
##
## Test flags (smoke test only): set close_without_reward_next to
## prove no reward is granted on an early close, or fail_next to
## prove a failed load grants nothing.

signal rewarded_earned
signal rewarded_closed
signal rewarded_failed_to_load
signal interstitial_closed

var close_without_reward_next: bool = false
var fail_next: bool = false
var show_rewarded_calls: int = 0
var show_interstitial_calls: int = 0


func is_available() -> bool:
	return true


func is_rewarded_ready() -> bool:
	return true


func is_interstitial_ready() -> bool:
	return true


func load_rewarded() -> void:
	pass


func load_interstitial() -> void:
	pass


func show_rewarded() -> void:
	show_rewarded_calls += 1
	if fail_next:
		fail_next = false
		rewarded_failed_to_load.emit()
		return
	if close_without_reward_next:
		close_without_reward_next = false
		# Early close: dismissed with NO earned signal first.
		rewarded_closed.emit()
		return
	# Completed view: earned first, then dismissed — same order as
	# the real AdMob SDK (onUserEarnedReward, then onAdDismissed).
	rewarded_earned.emit()
	rewarded_closed.emit()


func show_interstitial() -> void:
	show_interstitial_calls += 1
	interstitial_closed.emit()
