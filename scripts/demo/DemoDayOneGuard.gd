extends Node
## Demo 特供模块（后期正式版可直接移除本文件及 project.godot 中的 DemoDayOneGuard Autoload）：
## 限制 Demo 仅开放第 1 天（D1_1 ~ D1_7），第 1 天全部时段结束时阻断进入第 2 天并直接进入死亡结局。

signal day_one_death_triggered(ending_id: String, completed_c_tasks: int)

var _lock_override: Variant = null


func _ready() -> void:
	TimeSystem.day_rollover_interceptor = _on_day_rollover_attempted


func set_lock_override(enabled: bool) -> void:
	_lock_override = enabled


func clear_lock_override() -> void:
	_lock_override = null


func get_max_playable_day() -> int:
	return maxi(1, int(GameConfig.get_demo_config().get("max_playable_day", 1)))


func is_day_one_lock_active() -> bool:
	if not GameConfig.is_demo_mode():
		return false
	if _lock_override != null:
		return bool(_lock_override)
	return bool(GameConfig.get_demo_config().get("lock_to_day_one", true))


func _on_day_rollover_attempted(from_day: int) -> bool:
	if not is_day_one_lock_active() or from_day < get_max_playable_day():
		return false
	# 若第 6 个 C 类任务恰好在 D1_7 完成，TaskManager 已置好 demo_death_settled 并将在返回后发信号，此处仅拦住跨天即可。
	if bool(LoopSaveManager.get_flag("demo_death_settled", false)):
		TimeSystem.mark_demo_settlement_reached()
		return true
	var ending_id: String = String(GameConfig.get_demo_config().get("day_one_death_ending_id", "DEMO_DEATH_DAY1_END"))
	LoopSaveManager.set_flag("demo_death_settled", true)
	LoopSaveManager.set_flag("demo_ending_id", ending_id)
	LoopSaveManager.set_flag("murdered", true)
	TimeSystem.mark_demo_settlement_reached()
	day_one_death_triggered.emit(ending_id, TaskManager.demo_completed_c_tasks_count)
	call_deferred("_present_day_one_death_sequence", ending_id)
	return true


func _present_day_one_death_sequence(ending_id: String) -> void:
	if not is_day_one_lock_active() or not bool(LoopSaveManager.get_flag("demo_death_settled", false)):
		return
	if is_instance_valid(UIManager.notice_banner):
		UIManager.notice_banner.queue_free()
		UIManager.notice_banner = null
	if UIManager.main == null:
		return
	UIManager.show_death_ending({
		"variant": "DEMO_DEATH_6_TASKS",
		"ending_id": ending_id,
	})
