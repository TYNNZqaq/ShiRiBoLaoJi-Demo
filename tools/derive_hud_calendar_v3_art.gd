extends SceneTree
## Reproducible normalization of the pinned Seedream four-candidate run.
func _init() -> void:
	var output: Array = []
	var result: int = OS.execute("python", [ProjectSettings.globalize_path("res://tools/derive_hud_calendar_v3_art.py")], output, true)
	for line: Variant in output:
		print(line)
	quit(result)
