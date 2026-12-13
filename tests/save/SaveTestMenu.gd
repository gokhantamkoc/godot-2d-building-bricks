extends MainMenu
## The normal main menu of `ui_core`, pointed at the save test: three slots, own folder.

func _enter_tree() -> void:
	SaveManager.config = preload("res://tests/save/samples/save_test_config.tres")
	SaveManager.save_dir = "user://saves_test"
