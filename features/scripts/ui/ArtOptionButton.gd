@tool
class_name ArtOptionButton
extends OptionButton
## An OptionButton (dropdown) with art slots per state, for its arrow, and for the list that opens.
## Empty slots fall back to the project theme. Missing states reuse others: hover -> normal,
## pressed -> hover -> normal, disabled -> normal. Art previews in the editor.
## Motion and UI sounds come from a UiFeel node in the menu.

@export_group("Art")
@export var texture_normal: Texture2D:
	set(value):
		texture_normal = value
		_apply_art()
@export var texture_hover: Texture2D:
	set(value):
		texture_hover = value
		_apply_art()
## Also shown while the list is open.
@export var texture_pressed: Texture2D:
	set(value):
		texture_pressed = value
		_apply_art()
@export var texture_focused: Texture2D:
	set(value):
		texture_focused = value
		_apply_art()
@export var texture_disabled: Texture2D:
	set(value):
		texture_disabled = value
		_apply_art()
@export var texture_arrow: Texture2D:
	set(value):
		texture_arrow = value
		_apply_art()
## Corner size in texture pixels that never stretches (9-slice) for the button and list art. 0 = stretch.
@export_range(0, 256) var patch_margin: int = 0:
	set(value):
		patch_margin = value
		_apply_art()

@export_group("List Art")
## Background of the list that opens (PopupMenu panel).
@export var texture_list_panel: Texture2D:
	set(value):
		texture_list_panel = value
		_apply_art()
## Highlight behind the hovered / focused item in the list.
@export var texture_list_hover: Texture2D:
	set(value):
		texture_list_hover = value
		_apply_art()

func _apply_art() -> void:
	UiArt.apply_button_states(self, texture_normal, texture_hover, texture_pressed, texture_focused, texture_disabled, patch_margin)
	UiArt.set_icon(self, &"arrow", texture_arrow)
	var popup := get_popup()
	UiArt.set_style(popup, &"panel", texture_list_panel, patch_margin)
	UiArt.set_style(popup, &"hover", texture_list_hover, patch_margin)
