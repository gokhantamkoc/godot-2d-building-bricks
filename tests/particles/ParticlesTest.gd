extends Node2D
## PARTICLES EYE TEST + PLAYGROUND for GenericParticles2D (one-click particle presets).
##
## Run this scene (F6) and flip through the presets with ←/→, then change the quick knobs live.
## In the editor: select `Playground` and edit it in the inspector; presets preview without running.
## How it is wired (open the scene tree to see it):
##   Playground   GenericParticles2D                   the one emitter every key below changes
##   Shapes/Star  Line2D (hidden)                      emission_shape_node: particles follow its outline (N)
##   WorldEnvironment  glow on + use_hdr_2d (below)    makes `glow` bloom (neon, magic, fire)
## Game code does the same: set preset / knobs on the node, call burst(global_pos) for one-shot effects.

const HELP := """PARTICLES PLAYGROUND   ←/→ preset · left click burst at cursor · right drag move emitter · R reset
A/D wind  W/S density  G glow  C tint  T texture (soft dot / empty art slot)  N emit along the star outline
Select `Playground` in the editor to tweak it live in the inspector; switch preset to CUSTOM to edit its material."""

const NOTES := {
	&"RAIN": "Weather. Put the node at the top of the view; area_size = width x fall height. Wind slants it.",
	&"SNOW": "Weather. Flakes fall and sway (directional velocity curve); wind makes them drift.",
	&"WATERFALL": "Sheet falling area_size.y px from a ledge area_size.x wide. Pair with SMOKE tinted white for mist.",
	&"LEAVES": "Flying leaves: tumble, flutter (width wobble) and sway. Give it a leaf texture.",
	&"TORNADO": "Spinning funnel (custom particle shader). Wind leans it. Move it with right drag.",
	&"FIREFLIES": "Illumination: blinking motes inside area_size. Try G (glow) and T (soft dot).",
	&"FIRE": "Illumination: torch / campfire. Wind bends the flames.",
	&"NEON": "Glowing outline: a ring, or any Line2D / Path2D / Polygon2D (press N). Glow makes it bloom.",
	&"MAGIC": "Swirling sparkles on a ring: aura, portal, spell circle. Press N for a rune shape.",
	&"TRAIL": "Leaves particles behind while moving: comet, dash, projectile. It follows the mouse here.",
	&"EXPLOSION": "One-shot: click anywhere. burst() spawns a self-freeing copy, so bursts overlap.",
	&"SPARKS": "One-shot: click anywhere. Hits, mining, welding. Tint + glow turn them into magic shards.",
	&"DUST": "One-shot: click anywhere. Landing, mining, breaking.",
	&"SMOKE": "Continuous: chimney, aftermath, steam (tint white). Wind bends it.",
}
const TINTS: Array[Color] = [Color.WHITE, Color(0.4, 0.9, 1.0), Color(1.0, 0.55, 0.2), Color(0.5, 1.0, 0.4), Color(1.0, 0.4, 0.8)]
const GLOWS: Array[float] = [0.0, 1.0, 3.0]

## Fills the Playground's art slot when T is pressed (test-only art; a game assigns its own texture).
@export var soft_texture: Texture2D

@onready var _playground: GenericParticles2D = $Playground
@onready var _star: Line2D = $Shapes/Star
@onready var _status: Label = %Status

var _tint_index := 0
var _glow_index := 0
var _dragging := false

func _ready() -> void:
	%Help.text = HELP
	get_viewport().use_hdr_2d = true # colours above 1.0 bloom through the WorldEnvironment glow
	RenderingServer.set_default_clear_color(Color(0.07, 0.08, 0.11))
	_select(_playground.preset)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_playground.burst(get_global_mouse_position()) # THE CORE CALL for one-shot effects
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
	elif event is InputEventMouseMotion and _dragging:
		_playground.global_position = get_global_mouse_position()
	elif event is InputEventKey and event.pressed and not event.echo:
		_on_key((event as InputEventKey).keycode)

func _process(_delta: float) -> void:
	if _playground.preset == GenericParticles2D.Preset.TRAIL:
		_playground.global_position = get_global_mouse_position()

func _on_key(key: Key) -> void:
	var count := GenericParticles2D.Preset.size()
	match key:
		KEY_RIGHT: _select(wrapi(_playground.preset + 1, 1, count)) # 0 = CUSTOM is skipped
		KEY_LEFT: _select(wrapi(_playground.preset - 1, 1, count))
		KEY_A: _playground.wind -= 40.0
		KEY_D: _playground.wind += 40.0
		KEY_W: _playground.density = minf(_playground.density + 0.25, 10.0)
		KEY_S: _playground.density = maxf(_playground.density - 0.25, 0.25)
		KEY_G:
			_glow_index = (_glow_index + 1) % GLOWS.size()
			_playground.glow = GLOWS[_glow_index]
		KEY_C:
			_tint_index = (_tint_index + 1) % TINTS.size()
			_playground.tint = TINTS[_tint_index]
		KEY_T: _playground.texture = null if _playground.texture else soft_texture
		KEY_N: _playground.emission_shape_node = null if _playground.emission_shape_node else _star
		KEY_R:
			get_tree().reload_current_scene()
			return
		_: return
	_refresh()

func _select(preset: int) -> void:
	_playground.preset = preset as GenericParticles2D.Preset
	_playground.position = _home_of(_playground.preset)
	_refresh()

func _refresh() -> void:
	_playground.apply() # knobs normally re-apply on the next frame; apply() now so the restart below sees them
	if _playground.preset in GenericParticles2D.ONE_SHOT_PRESETS:
		_playground.emitting = false
	else:
		_playground.restart()
		_playground.emitting = true
	var preset_name: String = GenericParticles2D.Preset.keys()[_playground.preset]
	_status.text = "%s  —  %s\nwind %d · density %.2f · glow %.1f · texture %s · star shape %s" % [
		preset_name, NOTES.get(StringName(preset_name), ""), _playground.wind, _playground.density, _playground.glow,
		"soft dot" if _playground.texture else "empty", "on" if _playground.emission_shape_node else "off"]

## Where each preset reads best in a 1152x648 view.
func _home_of(preset: GenericParticles2D.Preset) -> Vector2:
	match preset:
		GenericParticles2D.Preset.RAIN, GenericParticles2D.Preset.SNOW, GenericParticles2D.Preset.LEAVES:
			return Vector2(576, -20)
		GenericParticles2D.Preset.WATERFALL:
			return Vector2(576, 150)
		GenericParticles2D.Preset.TORNADO:
			return Vector2(576, 560)
		GenericParticles2D.Preset.FIRE, GenericParticles2D.Preset.SMOKE:
			return Vector2(576, 470)
	return Vector2(576, 340)
