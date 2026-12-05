class_name UiFeelProfile
extends Resource
## Motion and sound settings for UiFeel. One shared profile (scenes/ui_core/UiFeelProfile.tres) drives every
## ui_core menu, so filling it once changes them all. Everything is off by default: scales 1.0, no sounds.

@export_group("Motion")
## Scale while hovered or focused (keyboard/gamepad). 1.0 = off; 1.05 = grow 5 %.
@export_range(0.5, 2.0, 0.01) var hover_scale: float = 1.0
## Scale while held down (buttons) or dragged (sliders). 1.0 = off; 0.95 = squash 5 %.
@export_range(0.5, 2.0, 0.01) var press_scale: float = 1.0
## Seconds to reach the target scale.
@export_range(0.0, 1.0, 0.01) var tween_time: float = 0.08
@export var tween_transition: Tween.TransitionType = Tween.TRANS_BACK
@export var tween_ease: Tween.EaseType = Tween.EASE_OUT

@export_group("Sounds")
## Mouse enters a control, or keyboard/gamepad navigation moves focus to it.
@export var hover_sound: AudioStream
## Button pressed.
@export var press_sound: AudioStream
## Check button switched on/off. Empty = press_sound.
@export var toggle_sound: AudioStream
## Slider value changed by the player (throttled by slide_sound_interval).
@export var slide_sound: AudioStream
@export_range(0.0, 1.0, 0.01) var slide_sound_interval: float = 0.06
## Volume of every UI sound (played on the SFX bus through AudioManager).
@export_range(-40.0, 12.0, 0.5) var volume_db: float = 0.0
