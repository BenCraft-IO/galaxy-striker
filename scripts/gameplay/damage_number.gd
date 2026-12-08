extends Label
class_name DamageNumber
## Floating damage number — settings wiring (2026-12-08).
## Spawned by Main.spawn_damage_number() on every bullet hit while
## GameManager.show_damage_numbers is on. Rises 40 px and fades over
## 0.6 s, then returns to the pool (or frees itself standalone).
## Pooled via ObjectPool (8 preallocated / 32 max). Gold for heavy
## hits (damage >= 3, upgraded weapons), white otherwise.

const LIFE: float = 0.6
const RISE: float = 40.0

var _age: float = 0.0
var _pool: ObjectPool = null


func set_pool(pool: ObjectPool) -> void:
	_pool = pool


func launch(damage_amount: int, spawn_position: Vector2) -> void:
	text = str(damage_amount)
	if damage_amount >= 3:
		add_theme_color_override("font_color", Color(1.0, 0.8, 0.3))
	else:
		add_theme_color_override("font_color", Color(1.0, 1.0, 1.0))
	position = spawn_position - Vector2(40.0, 18.0)
	_age = 0.0
	modulate = Color(1.0, 1.0, 1.0, 1.0)
	visible = true
	set_process(true)


func deactivate() -> void:
	if _pool != null:
		_pool.release_object(self)
	else:
		queue_free()


func _process(delta: float) -> void:
	_age += delta
	if _age >= LIFE:
		deactivate()
		return
	var t := _age / LIFE
	position.y -= RISE * delta
	modulate = Color(1.0, 1.0, 1.0, 1.0 - t)
