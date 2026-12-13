class_name StatusEffect
extends Resource
## One buff or debuff, given to an actor through its StatusEffectsComponent. Only settings live here,
## so one .tres can be shared by every actor, pickup and spell that uses it.

enum Invulnerability {
	NONE,          ## Does not protect.
	WHILE_ACTIVE,  ## No damage as long as the effect lasts (shield, star power, dodge roll, respawn).
	AFTER_HITS,    ## Takes hits, then no damage for a moment after every `hits_to_trigger` hits.
}

## Unique name. Applying an effect with an id that is already active refreshes it.
@export var id: StringName = &""
@export var display_name: String = ""
@export var icon: Texture2D
@export var is_debuff: bool = false
## Seconds it lasts. 0 = permanent, until removed from code or the actor dies.
@export var duration: float = 0.0
## Applying it again adds a stack up to this many.
@export_range(1, 99) var max_stacks: int = 1
## Show it in the player's HUD. Off for built-in traits such as a short protection after each hit.
@export var show_in_hud: bool = true

@export_group("Invulnerability")
@export var invulnerability: Invulnerability = Invulnerability.NONE
## AFTER_HITS: hits taken before the protection starts (1 = after every hit, 3 = after every third).
@export_range(1, 99) var hits_to_trigger: int = 1
## AFTER_HITS: seconds of protection each time.
@export var trigger_seconds: float = 0.8
