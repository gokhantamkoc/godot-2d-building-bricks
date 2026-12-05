extends Node2D
## AUDIO EAR TEST + BLUEPRINT for the sound framework.
##
## Run this scene (F6). Walk with WASD/arrows, dash with Space, Esc = pause/settings.
## How each piece is wired (open the scene tree to see it):
##   Player/Components/SoundComponent  walk (repeated footstep), dash_start, gun_shot   -> entity sounds
##   Bear, CaveBear (SoundComponent, FAR range)                                   -> long-range positional sounds
##   Zones/*  AmbienceZone (background + spot sounds), AcousticZone (Cave/Hall/Muffled), MusicZone (Club)
##   This script: hotkeys calling AudioManager / MusicManager                     -> sound manipulation from code
##
## Footsteps blueprint: the step sample is a single hit. `walk` is an AudioStreamRandomizer (slight pitch /
## volume variation per step) and SoundComponent.repeat_intervals = {walk: 0.45} re-plays it while walking.

const HELP := """AUDIO EAR TEST   (WASD move · Space dash · Esc pause/settings)
R  bear roars (open field, FAR)        C  cave bear roars (echo)
G  gun shot (player)                   U  UI click (non-positional)
V  dialogue line (Dialog bus)
1-4  tension 0.25 / 0.5 / 0.75 / 1.0     0  release tension
T  music: calm <-> tension track        L  layered music (calm + tension stem)
P  music tempo up / normal              O  SFX pitch down / normal
K  SFX distortion on / off              X  reset everything"""

const ZONE_COLORS := {
	"AmbienceZone": Color(0.3, 0.8, 0.4),
	"AcousticZone": Color(0.3, 0.55, 1.0),
	"MusicZone": Color(0.8, 0.4, 0.9),
}

@export_group("Music")
@export var calm_music: AudioStream
@export var tension_music: AudioStream

@export_group("Non-positional")
@export var ui_click: AudioStream
@export var dialogue_line: AudioStream

@onready var player: Player = $Player
@onready var player_sound: SoundComponent = $Player/Components/SoundComponent
@onready var bear_sound: SoundComponent = $Bear/SoundComponent
@onready var cave_bear_sound: SoundComponent = $CaveBear/SoundComponent
@onready var zones: Node2D = $Zones
@onready var help_label: Label = $HudLayer/HelpLabel
@onready var status_label: Label = $HudLayer/StatusLabel
@onready var pause_overlay: PauseOverlay = $UILayer/PauseOverlay

var _layered_music: AudioStreamSynchronized
var _tension_track := false
var _music_fast := false
var _sfx_low := false
var _distorted := false

func _ready() -> void:
	GameState.is_game_active = true # enables Esc pause when the scene is run directly
	pause_overlay.settings_panel.show_dialog_volume = true # optional Dialog slider on

	# Non-positional sounds are registered by name, then requested through SignalBus.
	AudioManager.register_sfx(&"ui_click", ui_click)

	# Layered music: stem 0 = base, stem 1 joins as tension rises (MusicManager does this automatically).
	_layered_music = AudioStreamSynchronized.new()
	_layered_music.stream_count = 2
	_layered_music.set_sync_stream(0, calm_music)
	_layered_music.set_sync_stream(1, tension_music)

	MusicManager.play(calm_music, 2.0)
	help_label.text = HELP

func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key or not key.pressed or key.echo:
		return
	match key.keycode:
		KEY_R:
			bear_sound.play(&"roar")
		KEY_C:
			cave_bear_sound.play(&"roar")
		KEY_G:
			player_sound.play(&"gun_shot")
		KEY_U:
			SignalBus.sfx_requested.emit(&"ui_click")
		KEY_V:
			AudioManager.play_sfx(dialogue_line, 0.0, 1.0, &"Dialog")
		KEY_1, KEY_2, KEY_3, KEY_4:
			AudioManager.set_tension((key.keycode - KEY_0) * 0.25, 2.0)
		KEY_0:
			AudioManager.set_tension(0.0, 3.0)
		KEY_T:
			_tension_track = not _tension_track
			MusicManager.play(tension_music if _tension_track else calm_music, 2.0)
		KEY_L:
			var layered_on := MusicManager.current_stream == _layered_music
			MusicManager.play(calm_music if layered_on else _layered_music, 2.0)
			_tension_track = false
		KEY_P:
			_music_fast = not _music_fast
			MusicManager.set_pitch(1.15 if _music_fast else 1.0, 2.0)
		KEY_O:
			_sfx_low = not _sfx_low
			AudioManager.set_bus_pitch(&"SFX", 0.75 if _sfx_low else 1.0, 1.0)
		KEY_K:
			_distorted = not _distorted
			AudioManager.tween_bus_effect(&"SFX", &"AudioEffectDistortion", &"drive", 0.6 if _distorted else 0.0, 1.0)
		KEY_X:
			AudioManager.reset_all(1.0)
			MusicManager.set_pitch(1.0, 1.0)
			_music_fast = false
			_sfx_low = false
			_distorted = false

func _process(_delta: float) -> void:
	status_label.text = "Tension %.2f   |   Music: %s%s   |   Ambience: %s   |   Acoustics: %s" % [
		AudioManager.tension, _music_name(), "  (fast)" if _music_fast else "",
		_active_ambience(), _player_acoustics()]
	queue_redraw()

func _music_name() -> String:
	var stream := MusicManager.current_stream
	if stream == null:
		return "-"
	if stream == _layered_music:
		return "layered (calm + tension stem)"
	return stream.resource_path.get_file()

func _active_ambience() -> String:
	for zone in zones.get_children():
		if zone is AmbienceZone and zone.is_active():
			return zone.name
	return "-"

func _player_acoustics() -> String:
	for zone in zones.get_children():
		if zone is AcousticZone and zone.overlaps_body(player):
			return "%s (%s bus)" % [zone.name, zone.get_zone_bus()]
	return "open air"

# --- Debug drawing: the template keeps art slots empty, so zones and entities are drawn here ---
func _draw() -> void:
	var font := ThemeDB.fallback_font
	for zone in zones.get_children():
		var shape_node := zone.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if not shape_node or not shape_node.shape:
			continue
		var rect := shape_node.shape.get_rect()
		rect.position += shape_node.global_position
		var color: Color = ZONE_COLORS.get(_brick_name(zone), Color.WHITE)
		draw_rect(rect, Color(color, 0.08))
		draw_rect(rect, Color(color, 0.8), false, 3.0)
		var label_y := rect.position.y + (24.0 if zone is AmbienceZone else rect.size.y - 12.0)
		draw_string(font, Vector2(rect.position.x + 10.0, label_y), "%s  [%s]" % [zone.name, _brick_name(zone)], HORIZONTAL_ALIGNMENT_LEFT, -1, 20, color)
	for entity: Node2D in [$Bear, $CaveBear]:
		draw_circle(entity.global_position, 22.0, Color(0.9, 0.5, 0.2))
		draw_string(font, entity.global_position + Vector2(-30, -32), entity.name, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color(0.9, 0.5, 0.2))
	draw_circle(player.global_position, 12.0, Color.WHITE)

func _brick_name(zone: Node) -> String:
	if zone is AmbienceZone:
		return "AmbienceZone"
	if zone is AcousticZone:
		return "AcousticZone"
	if zone is MusicZone:
		return "MusicZone"
	return zone.get_class()
