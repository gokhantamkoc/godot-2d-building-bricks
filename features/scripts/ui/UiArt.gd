@tool
class_name UiArt
extends RefCounted
## Shared helpers for the Art* UI controls (ArtButton, ArtCheckButton, ArtOptionButton, ArtSlider, ArtPanel).
## A texture slot becomes a 9-slice StyleBoxTexture / icon override on the control; an empty slot removes
## the override, so the control falls back to the project theme (scenes/ui_core/UiTheme.tres).

## A 9-slice StyleBoxTexture. `patch_margin` = corner size in texture pixels kept unstretched (0 = stretch all).
## `padding` >= 0 sets the content margin on every side (space between the art and the content).
static func make_style(texture: Texture2D, patch_margin: int, padding: int = -1) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	style.set_texture_margin_all(patch_margin)
	if padding >= 0:
		style.set_content_margin_all(padding)
	return style

## Sets the stylebox override `style_name` from a texture, or clears it when the texture is null.
## `control` is a Control or a Window (e.g. an OptionButton's PopupMenu): both have theme overrides.
static func set_style(control: Object, style_name: StringName, texture: Texture2D, patch_margin: int, padding: int = -1) -> void:
	if texture:
		control.call(&"add_theme_stylebox_override", style_name, make_style(texture, patch_margin, padding))
	else:
		control.call(&"remove_theme_stylebox_override", style_name)

## Sets the icon override `icon_name`, or clears it when the texture is null (Control or Window).
static func set_icon(control: Object, icon_name: StringName, texture: Texture2D) -> void:
	if texture:
		control.call(&"add_theme_icon_override", icon_name, texture)
	else:
		control.call(&"remove_theme_icon_override", icon_name)

## Per-state art for any Button-based control, like TextureButton's slots.
## Missing states reuse others: hover -> normal, pressed -> hover -> normal, disabled -> normal.
## `focused` is drawn on top of the current state (glow, outline, cursor frame).
static func apply_button_states(button: Control, normal: Texture2D, hover: Texture2D, pressed: Texture2D,
		focused: Texture2D, disabled: Texture2D, patch_margin: int) -> void:
	var hover_tex := hover if hover else normal
	var pressed_tex := pressed if pressed else hover_tex
	set_style(button, &"normal", normal, patch_margin)
	set_style(button, &"hover", hover_tex, patch_margin)
	set_style(button, &"pressed", pressed_tex, patch_margin)
	set_style(button, &"hover_pressed", pressed_tex, patch_margin)
	set_style(button, &"disabled", disabled if disabled else normal, patch_margin)
	set_style(button, &"focus", focused, patch_margin)
