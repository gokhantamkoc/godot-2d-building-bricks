@tool
class_name ArtSlider
extends HSlider
## An HSlider (volume, sensitivity...) with art slots for the track, the filled part and the grabber.
## Empty slots fall back to the project theme. The track and fill are drawn as tall as the track texture.
## Missing states reuse others: fill_hover -> fill, grabber_hover / grabber_disabled -> grabber.
## Art previews in the editor. Motion and UI sounds come from a UiFeel node in the menu.

@export_group("Art")
## The empty bar.
@export var texture_track: Texture2D:
	set(value):
		texture_track = value
		_apply_art()
## The part of the bar left of the grabber (the current value).
@export var texture_fill: Texture2D:
	set(value):
		texture_fill = value
		_apply_art()
## The filled part while hovered or dragged.
@export var texture_fill_hover: Texture2D:
	set(value):
		texture_fill_hover = value
		_apply_art()
@export var texture_grabber: Texture2D:
	set(value):
		texture_grabber = value
		_apply_art()
@export var texture_grabber_hover: Texture2D:
	set(value):
		texture_grabber_hover = value
		_apply_art()
@export var texture_grabber_disabled: Texture2D:
	set(value):
		texture_grabber_disabled = value
		_apply_art()
## Tick mark (shown when `tick_count` > 0).
@export var texture_tick: Texture2D:
	set(value):
		texture_tick = value
		_apply_art()
## Corner size in texture pixels that never stretches (9-slice) for the track and fill. 0 = stretch.
@export_range(0, 256) var patch_margin: int = 0:
	set(value):
		patch_margin = value
		_apply_art()

func _apply_art() -> void:
	# Slider uses the track style's minimum height as the bar height: make it the track texture's height.
	var bar_height := texture_track.get_height() if texture_track else (texture_fill.get_height() if texture_fill else 0)
	_set_bar_style(&"slider", texture_track, bar_height)
	_set_bar_style(&"grabber_area", texture_fill, bar_height)
	_set_bar_style(&"grabber_area_highlight", texture_fill_hover if texture_fill_hover else texture_fill, bar_height)
	UiArt.set_icon(self, &"grabber", texture_grabber)
	UiArt.set_icon(self, &"grabber_highlight", texture_grabber_hover if texture_grabber_hover else texture_grabber)
	UiArt.set_icon(self, &"grabber_disabled", texture_grabber_disabled if texture_grabber_disabled else texture_grabber)
	UiArt.set_icon(self, &"tick", texture_tick)

func _set_bar_style(style_name: StringName, texture: Texture2D, bar_height: int) -> void:
	if texture == null:
		remove_theme_stylebox_override(style_name)
		return
	var style := UiArt.make_style(texture, patch_margin)
	style.content_margin_top = bar_height / 2.0
	style.content_margin_bottom = bar_height / 2.0
	add_theme_stylebox_override(style_name, style)
