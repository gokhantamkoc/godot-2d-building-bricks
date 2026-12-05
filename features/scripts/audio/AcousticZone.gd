class_name AcousticZone
extends Area2D
## Makes a region SOUND like a space: cave echo, hall, muffled (underwater / behind walls).
##
## Uses Godot's built-in Area2D audio bus override: every AudioStreamPlayer2D (SoundComponent,
## AmbienceZone spot sounds...) playing INSIDE this area is re-routed to the preset's bus, which
## carries the effect. Those buses send to "SFX", so the SFX volume slider still applies.
## Add a CollisionShape2D child (left empty for the developer) to draw the region.
##
## Code control (deepen the cave as tension grows):
##   zone.set_effect_amount(0.8, 2.0)   # Cave/Hall: reverb wet, Muffled: 0 = clear .. 1 = very dull

enum Preset {
	CAVE,    ## long, strong echo
	HALL,    ## medium reverb (halls, churches, big rooms)
	MUFFLED, ## low-pass (underwater, behind walls, inside a closet)
	CUSTOM,  ## route to custom_bus (make your own bus in default_bus_layout.tres)
}

const PRESET_BUSES := {
	Preset.CAVE: &"Cave",
	Preset.HALL: &"Hall",
	Preset.MUFFLED: &"Muffled",
}

@export var preset: Preset = Preset.CAVE:
	set(value):
		preset = value
		_apply_preset()
@export var custom_bus: StringName = &"SFX"

func _ready() -> void:
	_apply_preset()

## The bus sounds inside this zone are routed to.
func get_zone_bus() -> StringName:
	return PRESET_BUSES.get(preset, custom_bus)

## 0..1 intensity of the zone's effect, tweened over `duration`. Note: zones sharing a preset share its bus.
func set_effect_amount(amount: float, duration: float = 1.0) -> void:
	amount = clampf(amount, 0.0, 1.0)
	match preset:
		Preset.CAVE, Preset.HALL:
			AudioManager.set_bus_reverb(get_zone_bus(), amount, duration)
		Preset.MUFFLED:
			AudioManager.set_bus_lowpass(get_zone_bus(), 20000.0 * pow(200.0 / 20000.0, amount), duration)
		_:
			push_warning("AcousticZone: set_effect_amount() is not defined for CUSTOM; use AudioManager.tween_bus_effect().")

func _apply_preset() -> void:
	audio_bus_override = true
	audio_bus_name = get_zone_bus()
