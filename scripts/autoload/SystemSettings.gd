extends Node

signal lighting_quality_changed(quality: String)
signal reduce_flicker_changed(enabled: bool)
signal settings_changed(snapshot: Dictionary)
signal volume_changed(bus_key: String, linear_value: float)
signal window_mode_changed(mode: String)

var lighting_quality: String = "medium"
var reduce_flicker: bool = false
var storage_path: String = "user://system_settings.json"
var autosave_enabled: bool = true
var apply_display_hw: bool = true
var master_volume: float = 0.8
var sfx_volume: float = 1.0
var window_mode: String = "windowed"
var _config: Dictionary = {}


func _ready() -> void:
	_config = GameConfig.get_section("system_settings")
	_ensure_audio_buses()
	load_settings()


func _ensure_audio_buses() -> void:
	var master: String = String(_config.get("buses", {}).get("master", "Master"))
	# Godot owns bus zero; every effects bus sends to that master bus.
	if AudioServer.get_bus_name(0) != master:
		AudioServer.set_bus_name(0, master)
	var sfx: StringName = get_sfx_bus_name()
	var index: int = AudioServer.get_bus_index(sfx)
	if index < 0:
		index = AudioServer.bus_count
		AudioServer.add_bus(index)
		AudioServer.set_bus_name(index, sfx)
	AudioServer.set_bus_send(index, master)


func get_sfx_bus_name() -> StringName:
	return StringName(_config.get("buses", {}).get("sfx", "SFX"))


func get_master_volume() -> float:
	return master_volume


func get_sfx_volume() -> float:
	return sfx_volume


func get_window_mode() -> String:
	return window_mode


func get_lighting_quality() -> String:
	return lighting_quality


func set_lighting_quality(value: String, persist: bool = true) -> void:
	if value not in ["high","medium","low"]: return
	lighting_quality = value
	lighting_quality_changed.emit(value)
	_changed(persist)


func get_reduce_flicker() -> bool:
	return reduce_flicker


func set_reduce_flicker(enabled: bool, persist: bool = true) -> void:
	reduce_flicker = enabled
	reduce_flicker_changed.emit(enabled)
	_changed(persist)


func get_snapshot() -> Dictionary:
	return {"version": 1, "master_volume": master_volume, "sfx_volume": sfx_volume, "window_mode": window_mode, "lighting_quality": lighting_quality, "reduce_flicker": reduce_flicker}


func _apply_volume(key: String, value: float, persist: bool) -> void:
	_ensure_audio_buses()
	var normalized: float = clampf(value, 0.0, 1.0) if is_finite(value) else 0.0
	if key == "master":
		master_volume = normalized
	else:
		sfx_volume = normalized
	var bus_name: String = String(_config.get("buses", {}).get(key, "Master" if key == "master" else "SFX"))
	var index: int = AudioServer.get_bus_index(bus_name)
	AudioServer.set_bus_mute(index, normalized <= 0.0001)
	AudioServer.set_bus_volume_db(index, -80.0 if normalized <= 0.0001 else linear_to_db(normalized))
	volume_changed.emit(key, normalized)
	_changed(persist)


func set_master_volume(value: float, persist: bool = true) -> void:
	_apply_volume("master", value, persist)


func set_sfx_volume(value: float, persist: bool = true) -> void:
	_apply_volume("sfx", value, persist)


func set_window_mode(mode: String, persist: bool = true) -> void:
	window_mode = "fullscreen" if mode == "fullscreen" else "windowed"
	if apply_display_hw and DisplayServer.get_name() != "headless":
		if window_mode == "fullscreen":
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		else:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			var values: Array = _config.get("defaults", {}).get("windowed_size", [1280, 720])
			var dimensions: Vector2i = Vector2i(int(values[0]), int(values[1]))
			DisplayServer.window_set_size(dimensions)
			var usable: Rect2i = DisplayServer.screen_get_usable_rect(DisplayServer.window_get_current_screen())
			DisplayServer.window_set_position(usable.position + (usable.size - dimensions) / 2)
	window_mode_changed.emit(window_mode)
	_changed(persist)


func _changed(persist: bool) -> void:
	settings_changed.emit(get_snapshot())
	if persist and autosave_enabled:
		save_settings()


func load_settings() -> void:
	var defaults: Dictionary = _config.get("defaults", {})
	var values: Dictionary = defaults.duplicate(true)
	if FileAccess.file_exists(storage_path):
		var parser: JSON = JSON.new()
		if parser.parse(FileAccess.get_file_as_string(storage_path)) == OK and parser.data is Dictionary:
			var stored: Dictionary = parser.data
			if int(stored.get("version", 0)) == 1:
				values.merge(stored, true)
	var master: Variant = values.get("master_volume", 0.8)
	var sfx: Variant = values.get("sfx_volume", 1.0)
	set_master_volume(float(master) if master is float or master is int else float(defaults.get("master_volume", 0.8)), false)
	set_sfx_volume(float(sfx) if sfx is float or sfx is int else float(defaults.get("sfx_volume", 1.0)), false)
	var q: Variant = values.get("lighting_quality")
	set_lighting_quality(q if q is String and q in ["low","medium","high"] else "medium",false)
	set_reduce_flicker(values.get("reduce_flicker")==true if values.get("reduce_flicker") is bool else false,false)
	set_window_mode(String(values.get("window_mode", "windowed")), false)


func save_settings() -> Error:
	var destination: String = ProjectSettings.globalize_path(storage_path)
	var error: Error = DirAccess.make_dir_recursive_absolute(destination.get_base_dir())
	if error != OK:
		return error
	var temp_path: String = destination + ".tmp"
	var file: FileAccess = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(get_snapshot(), "\t"))
	file.flush()
	error = file.get_error()
	file.close()
	if error != OK:
		return error
	# Atomic replace: a failed rename leaves the previous settings file intact.
	return DirAccess.rename_absolute(temp_path, destination)
