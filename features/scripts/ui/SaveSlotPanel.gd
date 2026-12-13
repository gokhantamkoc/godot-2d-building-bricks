class_name SaveSlotPanel
extends Control
## The list of save slots (scene: `scenes/ui_core/SaveSlotPanel.tscn`), one SaveSlotEntry per slot of
## SaveConfig.tres. MainMenu opens it when the game has more than one slot: to load a game, or to choose
## the slot of a new one.

signal closed
## A slot was chosen for a new game (an existing save in it was confirmed to be overwritten).
signal new_game_requested(slot: int)

@export var entry_scene: PackedScene
@export var title_label: Label
@export var slot_list: Container
@export var close_button: Button

@export_group("Texts")
@export var load_title: String = "Load Game"
@export var new_game_title: String = "New Game"

var _for_new_game: bool = false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	close_button.pressed.connect(_close)

func open(for_new_game: bool) -> void:
	_for_new_game = for_new_game
	title_label.text = new_game_title if for_new_game else load_title
	show()
	_rebuild()

func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()

func _rebuild() -> void:
	for child in slot_list.get_children():
		slot_list.remove_child(child)
		child.queue_free()
	var first: Control = close_button
	for slot in range(1, SaveManager.config.slot_count + 1):
		var entry := entry_scene.instantiate() as SaveSlotEntry
		slot_list.add_child(entry)
		entry.setup(slot, SaveManager.get_slot_info(slot), _for_new_game)
		entry.chosen.connect(_on_slot_chosen)
		entry.deleted.connect(_on_slot_deleted)
		if first == close_button and not entry.slot_button.disabled:
			first = entry.slot_button
	first.grab_focus()

func _on_slot_chosen(slot: int) -> void:
	if _for_new_game:
		new_game_requested.emit(slot)
	else:
		SaveManager.load_game(slot)

func _on_slot_deleted(slot: int) -> void:
	SaveManager.delete_save(slot)
	_rebuild.call_deferred() # not while the pressed button is still reporting

func _close() -> void:
	hide()
	closed.emit()
