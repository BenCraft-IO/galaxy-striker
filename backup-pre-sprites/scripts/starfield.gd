extends Node2D
## Starfield — Phase 6 background.
## Layered neon stars (violet / magenta / cyan / white) drifting down,
## matching the reference palette: deep purple space, neon glow.
## Phase 6 adds slow-drifting nebula blobs (large, very low alpha) for
## depth behind the stars.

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

var _stars: Array = []
var _nebulae: Array = []


func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1337
	var size := get_viewport_rect().size
	for i in star_count:
		_stars.append({
			"pos": Vector2(rng.randf_range(0.0, size.x), rng.randf_range(0.0, size.y)),
			"size": rng.randf_range(1.0, 3.0),
			"color": PALETTE[rng.randi_range(0, PALETTE.size() - 1)],
			"speed": rng.randf_range(0.4, 1.6),
		})
	var nebula_rng := RandomNumberGenerator.new()
	nebula_rng.seed = 4242
	for i in 6:
		_nebulae.append({
			"pos": Vector2(nebula_rng.randf_range(0.0, size.x), nebula_rng.randf_range(0.0, size.y)),
			"radius": nebula_rng.randf_range(120.0, 260.0),
			"color": NEBULA_COLORS[nebula_rng.randi_range(0, NEBULA_COLORS.size() - 1)],
			"speed": nebula_rng.randf_range(3.0, 8.0),
		})


func _process(delta: float) -> void:
	var height := get_viewport_rect().size.y
	var width := get_viewport_rect().size.x
	for star in _stars:
		var p: Vector2 = star["pos"]
		p.y += scroll_speed * float(star["speed"]) * delta
		if p.y > height + 4.0:
			p.y = -4.0
			p.x = randf_range(0.0, width)
		star["pos"] = p
	for nebula in _nebulae:
		var np: Vector2 = nebula["pos"]
		np.y += float(nebula["speed"]) * delta
		if np.y - float(nebula["radius"]) > height:
			np.y = -float(nebula["radius"])
			np.x = randf_range(0.0, width)
		nebula["pos"] = np
	queue_redraw()


func _draw() -> void:
	# Phase 8 low quality: the 6 large translucent nebula circles are
	# the most expensive background draw (big overdraw areas); skip
	# them and keep the 140 stars.
	if not GameManager.low_quality:
		for nebula in _nebulae:
			draw_circle(nebula["pos"], float(nebula["radius"]), nebula["color"])
	for star in _stars:
		draw_circle(star["pos"], float(star["size"]), star["color"])
