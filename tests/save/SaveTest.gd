extends Node2D
## SAVE EYE TEST + BLUEPRINT for SaveManager, Saveable, Checkpoint, TimedAutosave and LevelAutosave
## (gd-core-save, gd-world-checkpoint).
##
## Run SaveTestMenu.tscn (F6) to start from the main menu with Continue and three save slots, or run
## SaveTest.tscn to start in level 1. Saves go to user://saves_test as readable JSON.
## Shapes are drawn by this script only (test art). How it is wired:
##   Player, Guard, coins, door, checkpoints, spawner   each has a Saveable
##   Door                  no save code: its Saveable lists "is_open" in `properties`
##   Spawner -> Slime      spawned while playing, so they are created again on load
##   TimedAutosave         every half minute        LevelAutosave   on the way to level 2
##   PauseOverlay          show_save_button on      GameOverOverlay after_death = BOTH
## Try: collect, kill, open the door, save, change more things, then load. Or walk to the other level and back.

const HELP := """SAVE TEST   WASD/arrows move · 1 hit around you · 2 hurt yourself · 3 spend mana · 4 shield · 5 door
F5 save · F9 load · Esc pause menu with Save · R restart from scratch · 6 file format
Green flags = checkpoints. Purple = way to the other level."""
const SHIELD := preload("res://tests/status_effects/samples/shield.tres")
const REACH := 90.0

@export_file("*.tscn") var other_level_path: String = ""
## Level 1 -> 2 counts as completing the level; walking back does not.
@export var portal_completes_level: bool = false

@onready var _player: CharacterBody2D = $Player
@onready var _status: Label = $UILayer/Status

func _enter_tree() -> void:
	SaveManager.config = preload("res://tests/save/samples/save_test_config.tres")
	SaveManager.save_dir = "user://saves_test"

func _ready() -> void:
	$UILayer/Help.text = HELP
	GameState.is_game_active = true
	$Portal.body_entered.connect(_on_portal_entered)
	SignalBus.game_saved.connect(func(slot: int) -> void:
		_status.text = "Saved in slot %d after %.0f s of play" % [slot, SaveManager.play_time])
	SignalBus.game_loaded.connect(func(slot: int) -> void: _status.text = "Loaded slot %d" % slot)

func _process(_delta: float) -> void:
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_1:
			for enemy: Node2D in get_tree().get_nodes_in_group(&"enemy"):
				if enemy.global_position.distance_to(_player.global_position) < REACH:
					(enemy.get_node(^"Components/HealthComponent") as HealthComponent).take_damage(25.0)
		KEY_2:
			($Player/Components/HealthComponent as HealthComponent).take_damage(30.0)
		KEY_3:
			($Player/Components/Mana as StatPoolComponent).spend(20.0)
		KEY_4:
			StatusEffectsComponent.find_on(_player).apply(SHIELD, 20.0)
		KEY_5:
			if has_node(^"Door"):
				$Door.is_open = not $Door.is_open
		KEY_6:
			SaveManager.config.file_format = wrapi(SaveManager.config.file_format + 1, 0, 3) as SaveConfig.FileFormat
			_status.text = "Next save: %s" % SaveConfig.FileFormat.keys()[SaveManager.config.file_format]
		KEY_F5:
			if not SaveManager.save_game():  # THE CORE CALLS
				_status.text = "Cannot save now"
		KEY_F9:
			if not SaveManager.load_game(SaveManager.current_slot):
				_status.text = "Slot %d is empty" % SaveManager.current_slot
		KEY_R:
			SignalBus.restart_requested.emit()

func _on_portal_entered(body: Node2D) -> void:
	if body != _player:
		return
	if portal_completes_level:
		SignalBus.level_completed.emit(1)
	SceneLoader.change_scene(other_level_path)

# --- Test art only ---
func _draw() -> void:
	draw_circle($Portal.position, 26.0, Color(0.6, 0.3, 0.9))
	if has_node(^"Door"):
		var door := Rect2($Door.position - Vector2(10, 50), Vector2(20, 100))
		draw_rect(door, Color(0.55, 0.35, 0.15), not $Door.is_open, -1.0 if not $Door.is_open else 2.0)
	for flag: Checkpoint in get_tree().get_nodes_in_group(Checkpoint.GROUP):
		draw_line(flag.position, flag.position + Vector2(0, -40), Color.WHITE, 3.0)
		draw_rect(Rect2(flag.position + Vector2(0, -40), Vector2(26, 16)),
				Color(0.2, 0.9, 0.3) if flag.is_active else Color(0.35, 0.45, 0.35))
	for enemy: Node2D in get_tree().get_nodes_in_group(&"enemy"):
		var health := enemy.get_node(^"Components/HealthComponent") as HealthComponent
		var radius := 12.0 if enemy.scene_file_path != "" else 20.0
		draw_circle(enemy.global_position, radius, Color(0.3, 0.3, 0.3) if health.is_dead else Color(0.9, 0.3, 0.3))
		draw_rect(Rect2(enemy.global_position + Vector2(-20, -radius - 12), Vector2(40 * health.get_health_ratio(), 5)), Color.GREEN)
	draw_circle(_player.position, 16.0, Color(0.3, 0.6, 1.0))
	if StatusEffectsComponent.find_on(_player).is_invulnerable():
		draw_arc(_player.position, 22.0, 0.0, TAU, 32, Color(0.5, 0.9, 1.0), 3.0)
