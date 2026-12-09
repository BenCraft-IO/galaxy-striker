extends Node2D
## Starfield — Phase 6 background, theme + parallax overhaul 2026-12-08.
## Layered neon stars (violet / magenta / cyan / white) drifting down,
## matching the reference palette: deep purple space, neon glow.
## Phase 6 adds slow-drifting nebula blobs (large, very low alpha) for
## depth behind the stars.
##
## Sprite integration: a dimmed atlas theme background (scale-to-cover,
## slow vertical ping-pong drift, crossfaded on theme change) sits
## behind the stars, and parallax decor drifts down at two depths:
## distant planets / station / galaxy (slow, dim) and foreground
## asteroids (faster, dimmer). Themes follow the wave:
##   waves 1-2  Deep Blue Nebula   3-4 Purple Galaxy
##   waves 5-6  Asteroid Belt      7-8 Frozen Planet (Earth)
##   waves 9-10 Alien Sector       11+ Dark Space Station (horizon)
## Quality: LOW = stars + theme background only (no nebula blobs, no
## decor); MEDIUM = + nebula blobs; HIGH = + decor. The quality string
## is read from the save settings (cached, refreshed at most every 2 s)
## so this works with the settings screen's Low/Medium/High without
## depending on a particular accessor.

@export var star_count: int = 140
@export var scroll_speed: float = 24.0

const PALETTE: Array[Color] = [
	Color(0.85, 0.45, 1.0), # violet
	Color(1.0, 0.35, 0.85), # magenta
	Color(0.35, 0.9, 1.0), # cyan
	Color(1.0, 1.0, 1.0), # white
]

const NEBULA_COLORS: Array[Color] = [
	Color(0.45, 0.2, 0.8, 0.07), # violet haze
	Color(0.8, 0.2, 0.6, 0.06), # magenta haze
	Color(0.15, 0.5, 0.8, 0.06), # cyan haze
]

# Theme index -> atlas background (waves 1-2, 3-4, 5-6, 7-8, 9-10, 11+).
const THEME_TEXTURES: Array[Texture2D] = [
	preload("res://assets/backgrounds/bg_deep_blue.png"),
	preload("res://assets/backgrounds/bg_galaxy.png"),
	preload("res://assets/backgrounds/bg_asteroid_belt.png"),
	preload("res://assets/backgrounds/bg_planet_earth.png"),
	preload("res://assets/backgrounds/bg_purple_nebula.png"),
	preload("res://assets/backgrounds/bg_horizon.png"),
]
const BG_DIM: float = 0.55
const BG_DRIFT_SPEED: float = 6.0
const BG_DRIFT_AMPLITUDE: float = 120.0
const BG_FADE_TIME: float = 1.0

# Distant decor: planets / station / galaxy — slow, dim.
const DISTANT_TEXTURES: Array[Texture2D] = [
	preload("res://assets/tiles/planet_ringed.png"),
	preload("res://assets/tiles/moon.png"),
	preload("res://assets/tiles/planet_purple.png"),
	preload("res://assets/tiles/galaxy_swirl.png"),
	preload("res://assets/tiles/station.png"),
	preload("res://assets/tiles/crystal_cluster.png"),
]
# Foreground decor: asteroids — faster, dimmer, clearly background.
const FOREGROUND_TEXTURES: Array[Texture2D] = [
	preload("res://assets/asteroids/asteroid_large.png"),
	preload("res://assets/asteroids/asteroid_med.png"),
	preload("res://assets/asteroids/asteroid_small.png"),
]
const DISTANT_COUNT: int = 4
const FOREGROUND_COUNT: int = 3

static var _cached_quality: String = "high"
static var _cached_quality_at: int = -1

var _stars: Array = []
var _nebulae: Array = []
var _bg_current: Sprite2D = null
var _bg_next: Sprite2D = null
var _bg_scale: float = 1.0
var _bg_drift: float = 0.0
var _bg_drift_dir: float = 1.0
var _layout_rect := Rect2()
var _theme_index: int = -1
var _fade_t: float = 1.0
var _decor: Array = []


static func _quality_level() -> int:
	# GameManager.get_effect_level() is the live source of truth
	# (0 Low / 1 Medium / 2 High); the save-file read is the fallback
	# for contexts where the autoload is not ready yet.
	if GameManager.has_method("get_effect_level"):
		return GameManager.get_effect_level()
	if GameManager.low_quality:
		return 0
	var now := Time.get_ticks_msec()
	if _cached_quality_at < 0 or now - _cached_quality_at > 2000:
		_cached_quality_at = now
		var settings: Dictionary = SaveManager.load_data().get("settings", {})
		_cached_quality = str(settings.get("quality", "high"))
	match _cached_quality:
		"low":
			return 0
		"medium":
			return 1
		_:
			return 2


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	# Bug fix 2026-12-08: stars/nebulae live in the VISIBLE world rect
	# (camera-centred), not the window size in pixels — the old rect
	# left a starless strip at the screen's left edge and placed a
	# third of the stars off-screen on Ben's 2:1 phone.
	var rect := ViewportUtil.visible_world_rect(get_viewport())
	for i in star_count:
		_stars.append({
			"pos": Vector2(rng.randf_range(rect.position.x, rect.end.x), rng.randf_range(rect.position.y, rect.end.y)),
			"size": rng.randf_range(1.0, 3.0),
			"color": PALETTE[rng.randi_range(0, PALETTE.size() - 1)],
			"speed": rng.randf_range(0.4, 1.6),
		})
	var nebula_rng := RandomNumberGenerator.new()
	nebula_rng.seed = 4242
	for i in 6:
		_nebulae.append({
			"pos": Vector2(nebula_rng.randf_range(rect.position.x, rect.end.x), nebula_rng.randf_range(rect.position.y, rect.end.y)),
			"radius": nebula_rng.randf_range(120.0, 260.0),
			"color": NEBULA_COLORS[nebula_rng.randi_range(0, NEBULA_COLORS.size() - 1)],
			"speed": nebula_rng.randf_range(3.0, 8.0),
		})
	# Theme backgrounds: two sprites for crossfades, behind the stars
	# (negative z_index draws them before this node's own _draw).
	_bg_current = Sprite2D.new()
	_bg_current.z_index = -2
	_bg_current.texture = THEME_TEXTURES[0]
	_bg_current.modulate = Color(1.0, 1.0, 1.0, BG_DIM)
	add_child(_bg_current)
	_bg_next = Sprite2D.new()
	_bg_next.z_index = -2
	_bg_next.texture = THEME_TEXTURES[0]
	_bg_next.modulate = Color(1.0, 1.0, 1.0, 0.0)
	add_child(_bg_next)
	_layout_background()
	_theme_index = _theme_for_wave(GameManager.wave)
	_spawn_decor()
	get_viewport().size_changed.connect(_layout_background)


func _layout_background() -> void:
	# Bug fix 2026-12-08: the theme background is centred on the
	# VISIBLE world rect (camera-centred) and scaled to cover it — the
	# old window-pixel centre left a bare strip at the screen's left
	# edge on wide phones.
	# Bug fix 2026-12-09 (Ben's Wave-12 screenshot: galaxy as a
	# centred rectangle with black bars left AND right on his 2:1
	# phone): this runs in _ready, when the GameCamera is not current
	# yet (Starfield sits BEFORE GameCamera in main.tscn, so _ready
	# runs camera-less) and the visible rect can still be the 1280
	# design size — so the first layout scales the bg for a narrower
	# rect than the phone actually shows, and nothing re-ran it
	# afterwards (no resize after boot). The layout is now
	# self-healing: _process re-runs it whenever the visible rect
	# changes, so the bg always covers the live rect.
	var rect := ViewportUtil.visible_world_rect(get_viewport())
	for bg in [_bg_current, _bg_next]:
		if bg == null or bg.texture == null:
			continue
		var tex: Texture2D = bg.texture
		_bg_scale = maxf(rect.size.x / float(tex.get_width()), rect.size.y / float(tex.get_height()))
		bg.scale = Vector2(_bg_scale, _bg_scale)
		bg.position = Vector2(rect.get_center().x, rect.get_center().y + _bg_drift)
	_layout_rect = rect


func _theme_for_wave(wave: int) -> int:
	return clampi((maxi(1, wave) - 1) / 2, 0, THEME_TEXTURES.size() - 1)


## Smoke-test hooks: the active theme index and its background texture.
func get_theme_index() -> int:
	return _theme_index


func get_theme_texture() -> Texture2D:
	if _bg_current == null:
		return null
	return _bg_current.texture


## Smoke-test hook: the current background sprite's global rect, so
## the suite can assert it covers the visible rect at any aspect.
## (Sprite2D has no get_global_rect — Control only — so the rect is
## built from the texture size x scale, centred on the sprite.)
func get_bg_rect() -> Rect2:
	if _bg_current == null or _bg_current.texture == null:
		return Rect2()
	var size := _bg_current.texture.get_size() * _bg_current.scale
	return Rect2(_bg_current.global_position - size * 0.5, size)


func _spawn_decor() -> void:
	# Distant planets / station / galaxy. Alpha was kept modest while
	# the atlas sprites carried a dark extraction veil (the dimming
	# hid the square edges); the veil was removed 2026-12-08 (A2), so
	# the decor reads at its proper brightness now.
	for i in DISTANT_COUNT:
		_add_decor(DISTANT_TEXTURES, randf_range(8.0, 14.0), randf_range(0.8, 1.4), randf_range(0.65, 0.85), true)
	# Foreground asteroids.
	for i in FOREGROUND_COUNT:
		_add_decor(FOREGROUND_TEXTURES, randf_range(40.0, 70.0), randf_range(0.5, 0.9), randf_range(0.5, 0.65), false)


func _add_decor(textures: Array[Texture2D], speed: float, scale_min_max: float, alpha: float, _distant: bool) -> void:
	var sprite := Sprite2D.new()
	sprite.z_index = -1
	sprite.texture = textures[randi_range(0, textures.size() - 1)]
	sprite.scale = Vector2(scale_min_max, scale_min_max)
	sprite.modulate = Color(1.0, 1.0, 1.0, alpha)
	sprite.rotation = randf() * TAU
	var rect := ViewportUtil.visible_world_rect(get_viewport())
	sprite.position = Vector2(randf_range(rect.position.x, rect.end.x), randf_range(rect.position.y, rect.end.y))
	add_child(sprite)
	_decor.append({"sprite": sprite, "speed": speed, "alpha": alpha})


func _process(delta: float) -> void:
	# Bug fix 2026-12-08: wrap inside the visible world rect (was the
	# window size in pixels — stars/nebulae/decor wrapped at the wrong
	# line on non-16:9 screens).
	var rect := ViewportUtil.visible_world_rect(get_viewport())
	# Self-healing background layout (2026-12-09, Ben's black-bars
	# screenshot): the _ready layout can be stale (camera not current
	# yet, design-size rect), and size_changed never fires again on a
	# phone after boot — so re-lay out whenever the live rect moves.
	if rect != _layout_rect:
		_layout_background()
		rect = _layout_rect
	for star in _stars:
		var p: Vector2 = star["pos"]
		p.y += scroll_speed * float(star["speed"]) * delta
		if p.y > rect.end.y + 4.0:
			p.y = rect.position.y - 4.0
			p.x = randf_range(rect.position.x, rect.end.x)
		star["pos"] = p
	for nebula in _nebulae:
		var np: Vector2 = nebula["pos"]
		np.y += float(nebula["speed"]) * delta
		if np.y - float(nebula["radius"]) > rect.end.y:
			np.y = rect.position.y - float(nebula["radius"])
			np.x = randf_range(rect.position.x, rect.end.x)
		nebula["pos"] = np
	# Theme follows the wave (autonomous — no Main wiring needed).
	var theme := _theme_for_wave(GameManager.wave)
	if theme != _theme_index:
		_theme_index = theme
		_bg_next.texture = THEME_TEXTURES[theme]
		_fade_t = 0.0
	if _fade_t < BG_FADE_TIME:
		_fade_t = minf(BG_FADE_TIME, _fade_t + delta)
		var t := _fade_t / BG_FADE_TIME
		_bg_next.modulate = Color(1.0, 1.0, 1.0, BG_DIM * t)
		_bg_current.modulate = Color(1.0, 1.0, 1.0, BG_DIM * (1.0 - t))
		if _fade_t >= BG_FADE_TIME:
			_bg_current.texture = THEME_TEXTURES[theme]
			_bg_current.modulate = Color(1.0, 1.0, 1.0, BG_DIM)
			_bg_next.modulate = Color(1.0, 1.0, 1.0, 0.0)
	# Slow vertical ping-pong drift of the theme background.
	_bg_drift += BG_DRIFT_SPEED * _bg_drift_dir * delta
	if absf(_bg_drift) >= BG_DRIFT_AMPLITUDE:
		_bg_drift = clampf(_bg_drift, -BG_DRIFT_AMPLITUDE, BG_DRIFT_AMPLITUDE)
		_bg_drift_dir *= -1.0
	if _bg_current != null:
		_bg_current.position.y = rect.get_center().y + _bg_drift
	if _bg_next != null:
		_bg_next.position.y = rect.get_center().y + _bg_drift
	# Parallax decor (HIGH quality only — LOW/MEDIUM keep stars + bg).
	var decor_on := _quality_level() >= 2
	for item in _decor:
		var sprite := item["sprite"] as Sprite2D
		sprite.visible = decor_on
		if not decor_on:
			continue
		sprite.position.y += float(item["speed"]) * delta
		if sprite.position.y - 120.0 > rect.end.y:
			sprite.position.y = rect.position.y - 120.0
			sprite.position.x = randf_range(rect.position.x, rect.end.x)
			sprite.rotation = randf() * TAU
	queue_redraw()


func _draw() -> void:
	# Phase 8 low quality: the 6 large translucent nebula circles are
	# the most expensive background draw (big overdraw areas); skip
	# them and keep the 140 stars. MEDIUM keeps them; only LOW drops them.
	if _quality_level() >= 1:
		for nebula in _nebulae:
			draw_circle(nebula["pos"], float(nebula["radius"]), nebula["color"])
	for star in _stars:
		draw_circle(star["pos"], float(star["size"]), star["color"])
