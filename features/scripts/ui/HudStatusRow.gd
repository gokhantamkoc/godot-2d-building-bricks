class_name HudStatusRow
extends Container
## Shows the player's buffs/debuffs. Attach to any container (HBoxContainer, HFlowContainer,
## VBoxContainer...) inside AdvancedHud; AdvancedHud forwards SignalBus.status_applied /
## status_removed to it. Timed statuses count down here and disappear when they expire.
## Each status is an instance of `entry_scene` (restyle or replace HudStatusEntry.tscn freely).

enum DisplayMode { LABEL, ICON_AND_LABEL, ICON }

## LABEL: name + time. ICON_AND_LABEL: icon with sweep and stacks, name + time beside it.
## ICON: icon with time and stacks on it. A status without an icon is always shown as LABEL.
@export var display_mode: DisplayMode = DisplayMode.ICON_AND_LABEL
@export var entry_scene: PackedScene = preload("res://scenes/ui_core/HudStatusEntry.tscn")
@export var buff_color: Color = Color(0.6, 1.0, 0.6)
@export var debuff_color: Color = Color(1.0, 0.55, 0.5)

var _entries: Dictionary[StringName, HudStatusEntry] = {}

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _process(delta: float) -> void:
	for id: StringName in _entries.keys():
		if not _entries[id].tick(delta):
			remove_status(id)

## Adds a status, or refreshes its timer and stacks if it is already shown.
func apply_status(status_id: StringName, display_name: String, icon: Texture2D, duration: float,
		stacks: int = 1, is_debuff: bool = false) -> void:
	if _entries.has(status_id):
		_entries[status_id].refresh(duration, stacks)
		return
	var entry := entry_scene.instantiate() as HudStatusEntry
	add_child(entry)
	entry.setup(status_id, display_name, icon, duration, stacks, is_debuff, display_mode,
			debuff_color if is_debuff else buff_color)
	_entries[status_id] = entry

func remove_status(status_id: StringName) -> void:
	var entry: HudStatusEntry = _entries.get(status_id)
	if entry:
		_entries.erase(status_id)
		entry.queue_free()

func clear() -> void:
	for id: StringName in _entries.keys():
		remove_status(id)

func has_status(status_id: StringName) -> bool:
	return _entries.has(status_id)
