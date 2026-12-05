@tool
class_name ArtButton
extends Button
## A Button with TextureButton-style art slots per state that keeps its text, focus and keyboard/gamepad
## navigation. Empty slots fall back to the project theme, so it works before the art pass.
## Missing states reuse others: hover -> normal, pressed -> hover -> normal, disabled -> normal.
## Art previews in the editor. Motion and UI sounds come from a UiFeel node in the menu.

@export_group("Art")
@export var texture_normal: Texture2D:
	set(value):
		texture_normal = value
		_apply_art()
@export var texture_hover: Texture2D:
	set(value):
		texture_hover = value
		_apply_art()
@export var texture_pressed: Texture2D:
	set(value):
		texture_pressed = value
		_apply_art()
## Drawn on top of the current state while focused (keyboard/gamepad): glow, outline, cursor frame.
@export var texture_focused: Texture2D:
	set(value):
		texture_focused = value
		_apply_art()
@export var texture_disabled: Texture2D:
	set(value):
		texture_disabled = value
		_apply_art()
## Corner size in texture pixels that never stretches (9-slice, like NinePatchRect). 0 = stretch the whole texture.
@export_range(0, 256) var patch_margin: int = 0:
	set(value):
		patch_margin = value
		_apply_art()

func _apply_art() -> void:
	UiArt.apply_button_states(self, texture_normal, texture_hover, texture_pressed, texture_focused, texture_disabled, patch_margin)
