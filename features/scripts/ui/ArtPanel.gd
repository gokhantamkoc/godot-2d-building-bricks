@tool
class_name ArtPanel
extends PanelContainer
## A PanelContainer (menu window, dialog box, shop frame) with a 9-slice frame art slot.
## Empty slot = the theme look (ui_core menus use the `MenuPanel` theme variation). Art previews in the editor.

@export_group("Art")
@export var texture_frame: Texture2D:
	set(value):
		texture_frame = value
		_apply_art()
## Corner size in texture pixels that never stretches (9-slice, like NinePatchRect). 0 = stretch the whole texture.
@export_range(0, 256) var patch_margin: int = 0:
	set(value):
		patch_margin = value
		_apply_art()
## Space between the frame art and the content, used while `texture_frame` is set.
@export_range(0, 256) var padding: int = 16:
	set(value):
		padding = value
		_apply_art()

func _apply_art() -> void:
	UiArt.set_style(self, &"panel", texture_frame, patch_margin, padding)
