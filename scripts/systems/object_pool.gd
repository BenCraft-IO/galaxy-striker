extends Node
class_name ObjectPool
## Generic reusable object pool — Phase 3.
## Preallocates N instances of a PackedScene, hands them out on demand and
## reclaims them on release. Auto-expands up to max_size; returns null when
## the cap is hit. Used for projectiles now, reusable for effects and
## power-ups later (Phase 6/7).
##
## Pooled objects must expose:
##   set_pool(pool: ObjectPool) — optional; called on every instance.
##   launch(...)                — object-specific activation (called by the user
##                                after get_object(); the pool does not know it).
##   deactivate()               — object returns itself via
##                                _pool.release_object(self).
## The pool only handles generic state: visibility, processing and monitoring.

var _scene: PackedScene = null
var _max_size: int = 64
var _free: Array[Node] = []
var _active: Array[Node] = []


func setup(scene: PackedScene, initial_size: int, max_size: int = 64) -> void:
	_scene = scene
	_max_size = maxi(1, max_size)
	for i in initial_size:
		var obj := _make_instance()
		if obj != null:
			_deactivate(obj)
			_free.append(obj)


func get_object() -> Node:
	if not _free.is_empty():
		var obj: Node = _free.pop_back()
		_active.append(obj)
		return obj
	if _active.size() + _free.size() < _max_size:
		var obj := _make_instance()
		if obj != null:
			_active.append(obj)
			return obj
	return null


func release_object(obj: Node) -> void:
	if obj == null or not (obj in _active):
		return
	_active.erase(obj)
	_deactivate(obj)
	_free.append(obj)


func release_all() -> void:
	for obj in _active.duplicate():
		release_object(obj)


func active_count() -> int:
	return _active.size()


func free_count() -> int:
	return _free.size()


func get_active_objects() -> Array[Node]:
	return _active.duplicate()


func _make_instance() -> Node:
	if _scene == null:
		return null
	var obj: Node = _scene.instantiate()
	add_child(obj)
	if obj.has_method("set_pool"):
		obj.set_pool(self)
	return obj


func _deactivate(obj: Node) -> void:
	obj.visible = false
	obj.set_process(false)
	obj.set_physics_process(false)
	if obj is Area2D:
		(obj as Area2D).set_deferred("monitoring", false)
		(obj as Area2D).set_deferred("monitorable", false)
	obj.position = Vector2(-9999.0, -9999.0)
