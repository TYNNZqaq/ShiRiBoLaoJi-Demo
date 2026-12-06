extends Control


func _ready() -> void:
	UIManager.make_backdrop(self)
	UIManager.make_texture(self, "res://assets/ui/boards/card_note_detail.png", Rect2(535, 125, 850, 810), "ResultCard")
	var result: Dictionary = LoopSaveManager.get_ending_result()
	UIManager.make_label(self, "周目成功" if bool(result["success"]) else "周目结束", Rect2(675, 270, 570, 95), 44)
	UIManager.make_label(self, "%s\n\n本轮金钱：%.2f 元\n磁带播放器：%s\n已收集线索：%d 条\n\n线索、推理与人物档案跨周目保留。\n天数、金钱、好感度与任务重新开始。" % [result["reason"], result["money"], "已购买" if result["has_bought_tape"] else "未购买", result["clues"]], Rect2(670, 390, 580, 350), 27)
	UIManager.make_button(self, "开启新周目", Rect2(780, 775, 360, 110), func() -> void: LoopSaveManager.restart_loop(String(result["reason"])))


func is_mandatory() -> bool:
	return true
