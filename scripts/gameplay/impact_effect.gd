extends Node2D
class_name ImpactEffect
## Impact feedback — Phase 6: two expanding rings, a central flash and
## debris shards for big hits. Small hits (bullet impacts, muzzle
## flashes) stay a single ring; radius >= 40 spawns debris shards that
## fly out and spin. Auto-frees at the end of its life when used
## standalone; when pooled (Phase 8) it returns itself to the pool
## instead. Used for bullet hits, muzzle flashes, the bomb shockwave,
## enemy/asteroid deaths and the boss explosion (Main spawns several of
## these for a boss kill).
## Phase 8: pooled through ObjectPool (Main owns the pool, 16 preallocated
## / 48 max). Low quality (GameManager.low_quality) skips the debris
## shards — the rings alone are the cheap path.
## Sprite integration (2026-12-08): explosions (radius >= 40) also show
## a staged atlas fireball (small/medium/large by radius) that grows
## and fades, plus a smoke puff for big blasts (radius >= 90).
## Quality: LOW = rings only; MEDIUM = rings + fireball; HIGH = all
## (fireball + smoke + debris). The quality string is read from the
## save settings (cached, refreshed at most every 2 s) so this works
## with the settings screen's Low/Medium/High without depending on a
## particular accessor.

const FIREBALL_TEXTURES: Dictionary = {
	"small": preload("res://assets/explosions/explosion_small.png"),
	"medium": preload("res://assets/explosions/explosion_med.png"),
	"large": preload("res://assets/explosions/explosion_large.png"),
}
const SMOKE_TEXTURE: Texture2D = preload("res://assets/explosions/explosion_smoke.png")

static var _cached_quality: String = "high"
static var _cached_quality_at: int = -1

var _color: Color = Color.WHITE
var _max_radius: float = 24.0
var _life: float = 0.18
var _age: float = 0.0
var _debris: Array = []
var _pool: ObjectPool = null
var _fireball_base_scale: float = 1.0
var _smoke_base_scale: float = 1.0
var fireball: Sprite2D = null
var smoke: Sprite2D = null


## The Fireball/Smoke sprites live in the .tscn for pooled instances,
## but _spawn_impact's standalone fallback (and the smoke test) create
## ImpactEffect.new() directly — a bare script with no children. So
## the sprites are resolved here, not with @onready (which would log
## "Node not found" errors for standalone instances), and created in
## code when the scene has none.
func _ready() -> void:
	_ensure_sprites()


func _ensure_sprites() -> void:
	if fireball == null:
		fireball = get_node_or_null("Fireball") as Sprite2D
		if fireball == null:
			fireball = Sprite2D.new()
			fireball.name = "Fireball"
			fireball.visible = false
			add_child(fireball)
	if smoke == null:
		smoke = get_node_or_null("Smoke") as Sprite2D
		if smoke == null:
			smoke = Sprite2D.new()
			smoke.name = "Smoke"
			smoke.visible = false
			add_child(smoke)


## 0 = Low, 1 = Medium, 2 = High. GameManager.get_effect_level() is
## the live source of truth (the settings screen drives it); the
## save-file read is the fallback for contexts where the autoload
## is not ready yet.
static func _quality_level() -> int:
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


## Pool contract (see ObjectPool): the pool calls this on every
## instance it creates so the effect knows where to return itself.
func set_pool(pool: ObjectPool) -> void:
	_pool = pool


## Pool contract: (re)activate a pooled instance. Same arguments as
## setup(), plus visibility/processing so a released instance restarts.
func launch(pos: Vector2, color: Color, max_radius: float = 24.0, life: float = 0.18) -> void:
	setup(pos, color, max_radius, life)
	visible = true
	set_process(true)


## Pool contract: hand this instance back to the pool (called by the
## pool itself on release and by _process at end of life).
func deactivate() -> void:
	if _pool != null:
		_pool.release_object(self)


## Debris count — used by the Phase 8 smoke test to prove low quality
## really skips the shards.
func get_debris_count() -> int:
	return _debris.size()


func setup(pos: Vector2, color: Color, max_radius: float = 24.0, life: float = 0.18) -> void:
	# Standalone instances (ImpactEffect.new()) call setup() before
	# they enter the tree, so _ready() has not run yet.
	_ensure_sprites()
	position = pos
	_color = color
	_max_radius = max_radius
	_life = maxf(0.01, life)
	_age = 0.0
	_debris.clear()
	var quality := _quality_level()
	# Staged explosion sprites: fireball for any real explosion
	# (radius >= 40), smoke on top for big blasts (radius >= 90).
	# Small impacts (bullet hits, muzzle flashes) stay rings-only.
	var show_fireball := max_radius >= 40.0 and quality >= 1
	var show_smoke := max_radius >= 90.0 and quality >= 2
	if show_fireball:
		var key := "small" if max_radius < 60.0 else ("large" if max_radius >= 90.0 else "medium")
		var tex := FIREBALL_TEXTURES[key] as Texture2D
		fireball.texture = tex
		_fireball_base_scale = (max_radius * 2.0) / maxf(1.0, float(tex.get_width()))
		fireball.scale = Vector2(_fireball_base_scale * 0.6, _fireball_base_scale * 0.6)
		fireball.modulate = Color(1.0, 1.0, 1.0, 1.0)
		fireball.visible = true
	else:
		fireball.visible = false
	if show_smoke:
		smoke.texture = SMOKE_TEXTURE
		_smoke_base_scale = (max_radius * 2.0) / maxf(1.0, float(SMOKE_TEXTURE.get_width()))
		smoke.scale = Vector2(_smoke_base_scale * 0.5, _smoke_base_scale * 0.5)
		smoke.modulate = Color(1.0, 1.0, 1.0, 0.8)
		smoke.visible = true
	else:
		smoke.visible = false
	# Debris is the most expensive part (per-piece churn + draw calls):
	# LOW skips it entirely; MEDIUM caps it at 4 shards; HIGH is full
	# (8 / 12). The fireball above is the MEDIUM explosion read.
	if max_radius >= 40.0 and quality >= 1:
		var count := 12 if max_radius >= 90.0 else 8
		if quality == 1:
			count = mini(count, 4)
		for i in count:
			var angle := randf() * TAU
			var speed := randf_range(60.0, 260.0)
			_debris.append({
				"pos": Vector2.ZERO,
				"vel": Vector2(cos(angle), sin(angle)) * speed,
				"size": randf_range(2.0, 5.0),
				"spin": randf_range(-6.0, 6.0),
				"rot": randf() * TAU,
			})
	queue_redraw()


func _process(delta: float) -> void:
	_age += delta
	if _age >= _life:
		if _pool != null:
			_pool.release_object(self)
		else:
			queue_free()
		return
	var t := clampf(_age / _life, 0.0, 1.0)
	if fireball != null and fireball.visible:
		var fs := _fireball_base_scale * (0.6 + 0.6 * t)
		fireball.scale = Vector2(fs, fs)
		fireball.modulate = Color(1.0, 1.0, 1.0, 1.0 - t)
	if smoke != null and smoke.visible:
		var ss := _smoke_base_scale * (0.5 + 0.9 * t)
		smoke.scale = Vector2(ss, ss)
		smoke.modulate = Color(1.0, 1.0, 1.0, 0.8 * (1.0 - t))
	for piece in _debris:
		var vel: Vector2 = piece["vel"]
		var p: Vector2 = piece["pos"]
		p += vel * delta
		piece["pos"] = p
		piece["rot"] = float(piece["rot"]) + float(piece["spin"]) * delta
	queue_redraw()
	for piece in _debris:
		var vel: Vector2 = piece["vel"]
		var p: Vector2 = piece["pos"]
		p += vel * delta
		piece["pos"] = p
		piece["rot"] = float(piece["rot"]) + float(piece["spin"]) * delta
	queue_redraw()


func _draw() -> void:
	var t := clampf(_age / _life, 0.0, 1.0)
	var radius := _max_radius * (0.25 + 0.75 * t)
	var alpha := 1.0 - t
	var ring_color := Color(_color.r, _color.g, _color.b, alpha * 0.9)
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32, ring_color, 3.0, true)
	draw_arc(Vector2.ZERO, radius * 0.55, 0.0, TAU, 32, Color(_color.r, _color.g, _color.b, alpha * 0.7), 2.0, true)
	draw_circle(Vector2.ZERO, radius * 0.35, Color(_color.r, _color.g, _color.b, alpha * 0.7))
	draw_circle(Vector2.ZERO, 3.0, Color(1.0, 1.0, 1.0, alpha))
	for piece in _debris:
		var p: Vector2 = piece["pos"]
		var size := float(piece["size"])
		var rot := float(piece["rot"])
		var c := Color(_color.r, _color.g, _color.b, alpha)
		var pts := PackedVector2Array([
			p + Vector2(-size, -size).rotated(rot),
			p + Vector2(size, -size).rotated(rot),
			p + Vector2(size, size).rotated(rot),
			p + Vector2(-size, size).rotated(rot),
		])
		draw_colored_polygon(pts, c)
