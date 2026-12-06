class_name AdvancedHud
extends BasicHud
## BasicHud (level, score, best) plus player stat bars and buff/debuff rows, all fed from SignalBus.
## Lay it out freely in `scenes/ui_core/AdvancedHud.tscn`: drop in HudStatBar instances (one per
## stat: &"health", &"mana", &"energy", custom...) and HudStatusRow containers anywhere below it.
## HudIconBar rows (hearts, lives) are fed the same way as bars.
## Bars that have their own `source` (enemy/boss bars) are left alone.
##   &"health"   <- SignalBus.player_health_changed (HealthComponent on the player)
##   other stats <- SignalBus.player_stat_changed   (StatPoolComponent on the player)
##   status rows <- SignalBus.status_applied / status_removed

var _bars: Array[HudStatBar] = []
var _rows: Array[HudStatusRow] = []
var _icon_bars: Array[HudIconBar] = []
var _stats: Dictionary[StringName, Vector2] = {}  # stat -> (current, max), latest values

func _ready() -> void:
	super()
	SignalBus.player_health_changed.connect(_on_player_health_changed)
	SignalBus.player_stat_changed.connect(_on_player_stat_changed)
	SignalBus.status_applied.connect(_on_status_applied)
	SignalBus.status_removed.connect(_on_status_removed)
	rescan()

## Finds the bars and status rows again; call after adding or removing them at runtime.
func rescan() -> void:
	_bars.clear()
	_rows.clear()
	_icon_bars.clear()
	_collect(self)
	for stat: StringName in _stats:
		_feed(stat, _stats[stat].x, _stats[stat].y)

func get_bars(stat: StringName) -> Array[HudStatBar]:
	var result: Array[HudStatBar] = []
	for bar in _bars:
		if is_instance_valid(bar) and bar.stat == stat:
			result.append(bar)
	return result

func get_status_rows() -> Array[HudStatusRow]:
	return _rows

func _collect(node: Node) -> void:
	for child in node.get_children():
		if child is HudStatBar and child.source == null:
			_bars.append(child)
		elif child is HudIconBar and child.source == null:
			_icon_bars.append(child)
		elif child is HudStatusRow:
			_rows.append(child)
		_collect(child)

func _feed(stat: StringName, current: float, max_value: float) -> void:
	_stats[stat] = Vector2(current, max_value)
	for bar in get_bars(stat):
		bar.set_values(current, max_value)
	for icon_bar in _icon_bars:
		if is_instance_valid(icon_bar) and icon_bar.stat == stat:
			icon_bar.set_values(current, max_value)

func _on_player_health_changed(current: float, max_value: float) -> void:
	_feed(&"health", current, max_value)

func _on_player_stat_changed(stat: StringName, current: float, max_value: float) -> void:
	_feed(stat, current, max_value)

func _on_status_applied(status_id: StringName, display_name: String, icon: Texture2D,
		duration: float, stacks: int, is_debuff: bool) -> void:
	for row in _rows:
		if is_instance_valid(row):
			row.apply_status(status_id, display_name, icon, duration, stacks, is_debuff)

func _on_status_removed(status_id: StringName) -> void:
	for row in _rows:
		if is_instance_valid(row):
			row.remove_status(status_id)
