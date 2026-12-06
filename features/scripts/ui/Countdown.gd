class_name Countdown
extends Control
## Pre-start countdown ("3, 2, 1, GO!") shown over the game, optionally after a "press to start"
## prompt. While it runs the SceneTree is paused (`pause_tree`), so gameplay waits without knowing
## about it; this overlay keeps running. Instanced from `scenes/ui_core/CountdownOverlay.tscn`.
## Restart reloads the scene, so the countdown plays again on every run.

signal step_shown(index: int, text: String)
signal finished

## One entry per step; the last one is the "go" step.
@export var steps: PackedStringArray = PackedStringArray(["3", "2", "1", "GO!"])
## Seconds each step stays on screen.
@export var step_time: float = 1.0
## Start by itself when the scene is ready (else call start()).
@export var autostart: bool = true
## Pause the SceneTree until the countdown is done.
@export var pause_tree: bool = true

@export_group("Press To Start")
## Show `prompt_text` and wait for `start_action` before counting.
@export var wait_for_start: bool = false
@export var start_action: StringName = &"ui_accept"
@export var prompt_text: String = "Press Start"

@export_group("Feel")
## Each step pops in from this scale (1 = no pop).
@export var pop_scale: float = 1.8
## SignalBus.sfx_requested per step and for the last step (AudioManager.register_sfx names; empty = none).
@export var step_sfx: StringName = &"countdown_step"
@export var go_sfx: StringName = &"countdown_go"

@export_group("Nodes")
@export var step_label: Label
@export var prompt_label: Label

var is_running: bool = false
var _waiting: bool = false
var _tween: Tween

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	hide()
	if autostart:
		start.call_deferred()  # after Main._ready, which may mark the game active

## Shows the prompt (if enabled) and runs the steps.
func start() -> void:
	if is_running:
		return
	is_running = true
	GameState.is_game_active = false  # no pause menu during the countdown
	if pause_tree:
		get_tree().paused = true
	show()
	if step_label:
		step_label.text = ""
	if wait_for_start:
		_waiting = true
		if prompt_label:
			prompt_label.text = prompt_text
			prompt_label.show()
			_pulse_prompt()
	else:
		_run_steps()

func _unhandled_input(event: InputEvent) -> void:
	if _waiting and event.is_action_pressed(start_action):
		get_viewport().set_input_as_handled()
		_waiting = false
		if _tween:
			_tween.kill()
		if prompt_label:
			prompt_label.hide()
		_run_steps()

func _run_steps() -> void:
	for i in steps.size():
		_show_step(i)
		await get_tree().create_timer(step_time, true, false, true).timeout
	_finish()

func _show_step(index: int) -> void:
	var text := steps[index]
	var is_go := index == steps.size() - 1
	var sfx := go_sfx if is_go else step_sfx
	if sfx != &"":
		SignalBus.sfx_requested.emit(sfx)
	step_shown.emit(index, text)
	if not step_label:
		return
	step_label.text = text
	step_label.pivot_offset = step_label.size / 2.0
	step_label.scale = Vector2.ONE * pop_scale
	step_label.modulate.a = 1.0
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel()
	_tween.tween_property(step_label, ^"scale", Vector2.ONE, step_time * 0.35) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_tween.tween_property(step_label, ^"modulate:a", 0.0, step_time * 0.3).set_delay(step_time * 0.7)

func _finish() -> void:
	is_running = false
	hide()
	if pause_tree:
		get_tree().paused = false
	GameState.is_game_active = true
	SignalBus.countdown_finished.emit()
	finished.emit()

func _pulse_prompt() -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_loops()
	_tween.tween_property(prompt_label, ^"modulate:a", 0.35, 0.6)
	_tween.tween_property(prompt_label, ^"modulate:a", 1.0, 0.6)
