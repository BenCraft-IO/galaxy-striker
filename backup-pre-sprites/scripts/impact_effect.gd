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

var _color: Color = Color.WHITE
var _max_radius: float = 24.0
var _life: float = 0.18
var _age: float = 0.0
var _debris: Array = []
var _pool: ObjectPool = null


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
	position = pos
	_color = color
	_max_radius = max_radius
	_life = maxf(0.01, life)
	_age = 0.0
	_debris.clear()
	# Phase 8 low quality: no debris shards (rings only). Debris is the
	# per-piece dictionary churn + extra draw calls; the rings carry the
	# feedback on their own.
	if max_radius >= 40.0 and not GameManager.low_quality:
		var count := 12 if max_radius >= 90.0 else 8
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
