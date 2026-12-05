extends SceneTree

## Headless CI test runner for FATEHEX Godot 4 project.
## Usage: godot --headless --path godot --script res://scripts/core/RunTestsHeadless.gd


func _init() -> void:
	var loader: DataLoader = DataLoader.new()
	if not loader.load_all("res://data/game_data.json"):
		push_error("RunTestsHeadless: Failed to load res://data/game_data.json")
		quit(1)
		return

	var ok: bool = CombatTests.run_all(50.0, loader)
	if ok:
		print("RunTestsHeadless: ALL TESTS PASSED")
		quit(0)
	else:
		push_error("RunTestsHeadless: TESTS FAILED")
		quit(1)
