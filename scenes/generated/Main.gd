class_name MazeMain
extends Node2D

@onready var tilemap_layer: TileMapLayer = $TileMapLayer
@onready var maze_generator: MazeGenerator = $MazeGenerator
@onready var player: Player = $Player
@onready var exit_zone: Area2D = $ExitZone

func _ready() -> void:
	GameState.is_game_active = true
	maze_generator.maze_generated.connect(_on_maze_generated)
	exit_zone.body_entered.connect(_on_exit_body_entered)

func _on_maze_generated(start_world_pos: Vector2, exit_world_pos: Vector2) -> void:
	player.global_position = start_world_pos
	exit_zone.global_position = exit_world_pos

func _on_exit_body_entered(body: Node2D) -> void:
	if body == player:
		GameState.add_score(100 * GameState.current_level)
		SignalBus.level_completed.emit(GameState.current_level)
		# Increase maze size slightly each level and regenerate
		maze_generator.maze_width += 2
		maze_generator.maze_height += 2
		maze_generator.generate_maze()
