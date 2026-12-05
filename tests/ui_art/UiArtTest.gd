extends Control
## UI ART EYE TEST + BLUEPRINT for the Art* controls and UiFeel (Game UI art and game feel).
##
## Run this scene (F6). Both columns hold the same controls:
##   Left  "Theme fallback"  every art slot empty: the project theme look (what ui_core menus show before the art pass)
##   Right "Art filled"      every slot filled with regions (AtlasTexture) of samples/tilemap_packed.png:
##                           normal / hover / pressed / focused (Tab or arrows) / disabled
## How it is wired (open the scene tree to see it):
##   ArtPanel        texture_frame (9-slice) around a column
##   ArtButton       texture_normal/hover/pressed/focused/disabled, keeps its text
##   ArtCheckButton  texture_on/off (+ background states)
##   ArtOptionButton button states, texture_arrow, texture_list_panel/hover (open it)
##   ArtSlider       texture_track/fill/grabber (+ hover)
##   TextureProgressBar (native)  texture_under/progress, nine_patch_stretch
##   UiFeel          one node for the whole scene; its profile adds hover/press scale and UI sounds
## The root has texture_filter = Nearest so the pixel art stays crisp. The sheet has no arrow icon, so the
## dropdown arrow is left empty on purpose: it shows the theme fallback next to filled slots.
## A game fills the same slots in scenes/ui_core and one shared profile: scenes/ui_core/UiFeelProfile.tres.

const HELP := """UI ART EYE TEST   hover / click / Tab + arrows to see every state · open the dropdowns · R reset
Left: empty art slots = theme fallback.   Right: slots filled from samples/tilemap_packed.png.   UiFeel adds scale + sounds to both."""

@onready var _status: Label = %Status
@onready var _art_bar: TextureProgressBar = %ArtProgressBar
@onready var _theme_bar: ProgressBar = %ThemeProgressBar

var _bar_time: float = 0.0

func _ready() -> void:
	%Help.text = HELP
	_status.text = "Hover or focus a control."
	for option: OptionButton in find_children("*", "OptionButton", true, false):
		for item in ["Performance", "Balanced", "Quality"]:
			option.add_item(item)
	for button: BaseButton in find_children("*", "BaseButton", true, false):
		button.pressed.connect(func() -> void: _status.text = "%s pressed" % button.name)
	for slider: Slider in find_children("*", "Slider", true, false):
		slider.value_changed.connect(func(v: float) -> void: _status.text = "%s = %.2f" % [slider.name, v])
	%ArtButton.grab_focus()

func _process(delta: float) -> void:
	_bar_time += delta
	var value := pingpong(_bar_time * 0.4, 1.0)
	_art_bar.value = value
	_theme_bar.value = value

func _unhandled_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == KEY_R:
		get_tree().reload_current_scene()
