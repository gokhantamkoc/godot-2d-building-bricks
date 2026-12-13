class_name SaveSlotEntry
extends HBoxContainer
## One row of the SaveSlotPanel (scene: `scenes/ui_core/SaveSlotEntry.tscn`): a button with the slot's
## level, play time and date, and a delete button. Overwriting and deleting ask for a second press.
## Art slots (left empty): those of the two ArtButtons.

signal chosen(slot: int)
signal deleted(slot: int)

@export var slot_button: Button
@export var delete_button: Button

@export_group("Texts")
@export var empty_text: String = "Slot %d   Empty"
## Slot number, level, play time, date.
@export var filled_text: String = "Slot %d   Level %d   %s   %s"
@export var delete_text: String = "Delete"
@export var confirm_overwrite_text: String = "Overwrite slot %d?"
@export var confirm_delete_text: String = "Sure?"

var slot: int = 1
var is_filled: bool = false

var _asks_before_choosing: bool = false
var _is_asking: bool = false
var _is_asking_delete: bool = false

func _ready() -> void:
	slot_button.pressed.connect(_on_slot_pressed)
	slot_button.focus_exited.connect(_reset_questions)
	delete_button.pressed.connect(_on_delete_pressed)
	delete_button.focus_exited.connect(_reset_questions)

## `info` from SaveManager.get_slot_info(). `for_new_game`: empty slots can be chosen, full ones ask first.
func setup(slot_number: int, info: Dictionary, for_new_game: bool) -> void:
	slot = slot_number
	is_filled = not info.is_empty()
	_asks_before_choosing = for_new_game and is_filled
	slot_button.disabled = not is_filled and not for_new_game
	slot_button.focus_mode = Control.FOCUS_NONE if slot_button.disabled else Control.FOCUS_ALL
	delete_button.disabled = not is_filled
	delete_button.focus_mode = Control.FOCUS_ALL if is_filled else Control.FOCUS_NONE
	delete_button.modulate.a = 1.0 if is_filled else 0.0 # keeps the rows equally wide
	if is_filled:
		slot_button.set_meta(&"label", filled_text % [slot, info.get("level", 1),
				format_play_time(info.get("play_time", 0.0)), format_date(info.get("saved_at", 0))])
	else:
		slot_button.set_meta(&"label", empty_text % slot)
	_reset_questions()

func _reset_questions() -> void:
	_is_asking = false
	_is_asking_delete = false
	slot_button.text = slot_button.get_meta(&"label", "")
	delete_button.text = delete_text

func _on_slot_pressed() -> void:
	if _asks_before_choosing and not _is_asking:
		_is_asking = true
		slot_button.text = confirm_overwrite_text % slot
		return
	chosen.emit(slot)

func _on_delete_pressed() -> void:
	if not _is_asking_delete:
		_is_asking_delete = true
		delete_button.text = confirm_delete_text
		return
	deleted.emit(slot)

static func format_play_time(seconds: float) -> String:
	var minutes := int(seconds) / 60
	return "%dh %02dm" % [minutes / 60, minutes % 60] if minutes >= 60 else "%d min" % minutes

## The player's local time.
static func format_date(unix_time: int) -> String:
	var bias: int = Time.get_time_zone_from_system()["bias"] * 60
	return Time.get_datetime_string_from_unix_time(unix_time + bias, true).left(16)
