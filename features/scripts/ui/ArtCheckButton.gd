@tool
class_name ArtCheckButton
extends CheckButton
## A CheckButton (on/off switch) with art slots for the switch and for the row background per state.
## Empty slots fall back to the project theme. Missing states reuse others (disabled -> enabled art;
## background: hover -> normal, pressed -> hover -> normal). While ON the background uses `texture_pressed`.
## Art previews in the editor. Motion and UI sounds come from a UiFeel node in the menu.

@export_group("Switch Art")
@export var texture_on: Texture2D:
	set(value):
		texture_on = value
		_apply_art()
@export var texture_off: Texture2D:
	set(value):
		texture_off = value
		_apply_art()
@export var texture_on_disabled: Texture2D:
	set(value):
		texture_on_disabled = value
		_apply_art()
@export var texture_off_disabled: Texture2D:
	set(value):
		texture_off_disabled = value
		_apply_art()

@export_group("Background Art")
@export var texture_normal: Texture2D:
	set(value):
		texture_normal = value
		_apply_art()
@export var texture_hover: Texture2D:
	set(value):
		texture_hover = value
		_apply_art()
## Also shown while the switch is ON.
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
## Corner size in texture pixels that never stretches (9-slice) for the background art. 0 = stretch.
@export_range(0, 256) var patch_margin: int = 0:
	set(value):
		patch_margin = value
		_apply_art()

func _apply_art() -> void:
	var on_disabled := texture_on_disabled if texture_on_disabled else texture_on
	var off_disabled := texture_off_disabled if texture_off_disabled else texture_off
	for suffix in ["", "_mirrored"]: # mirrored = right-to-left layouts
		UiArt.set_icon(self, StringName("checked" + suffix), texture_on)
		UiArt.set_icon(self, StringName("unchecked" + suffix), texture_off)
		UiArt.set_icon(self, StringName("checked_disabled" + suffix), on_disabled)
		UiArt.set_icon(self, StringName("unchecked_disabled" + suffix), off_disabled)
	UiArt.apply_button_states(self, texture_normal, texture_hover, texture_pressed, texture_focused, texture_disabled, patch_margin)
