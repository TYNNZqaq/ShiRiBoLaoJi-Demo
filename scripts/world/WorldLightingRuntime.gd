extends RefCounted
# Compatibility API for scripted previews. Persistent changes belong to the settings panel.
static var listeners: Array[Callable] = []

static func _settings() -> Node:
	return Engine.get_main_loop().root.get_node("SystemSettings")

static func attach(callback: Callable, _defaults: Dictionary) -> void:
	if listeners.is_empty():
		_settings().lighting_quality_changed.connect(_notify)
		_settings().reduce_flicker_changed.connect(_notify)
	listeners.append(callback)
	callback.call(_settings().get_lighting_quality(),_settings().get_reduce_flicker())

static func detach(callback: Callable) -> void:
	listeners.erase(callback)
	if listeners.is_empty() and _settings().lighting_quality_changed.is_connected(_notify):
		_settings().lighting_quality_changed.disconnect(_notify)
		_settings().reduce_flicker_changed.disconnect(_notify)

static func _notify(_value: Variant) -> void:
	for callback in listeners.duplicate():
		if callback.is_valid():
			callback.call(_settings().get_lighting_quality(),_settings().get_reduce_flicker())
		else: detach(callback)

static func set_quality(value: String) -> void:
	_settings().set_lighting_quality(value,false)

static func set_reduce_flicker(value: bool) -> void:
	_settings().set_reduce_flicker(value,false)
