@tool
class_name GenericParticles2D
extends GPUParticles2D
## A GPUParticles2D with one-click effect presets: weather, waterfall, leaves, tornado, fire, fireflies,
## neon, magic, trails, explosions, sparks, dust, smoke. Pick a `preset` in the inspector and it previews
## live in the editor; the quick knobs (area, size, tint, glow, density, wind) adapt it to the scene.
## Need more control? Switch `preset` to CUSTOM: the generated material stays and is yours to edit natively.
##
## Art slot: `texture` stays empty for the developer (particles draw as small squares until then). Sizes are
## in pixels whatever the texture size, so assigning a texture later keeps the effect's scale.
##
## One-shot effects (EXPLOSION, SPARKS, DUST) do not fire on their own. Call burst(global_pos): it spawns an
## independent copy that plays once and frees itself, so bursts can overlap and survive the entity being
## freed (e.g. a rock removed by ShatterComponent.free_after_shatter).
##
## Wiring like SoundComponent: siblings' (and the parent's) signals drive the emitter by name.
##   action_triggered(&"shatter")  -> burst() if &"shatter" is in burst_actions
##   state_changed(&"dash")        -> emitting while the state is in emit_states (dash trail, walk dust)

enum Preset {
	CUSTOM,    ## do not touch the material: edit the native GPUParticles2D / ParticleProcessMaterial yourself
	RAIN,      ## weather: streaks falling area_size.y px across area_size.x (put the node at the top of the view)
	SNOW,      ## weather: slow flakes drifting area_size.y px down across area_size.x
	WATERFALL, ## water sheet falling area_size.y px from a ledge area_size.x wide
	LEAVES,    ## flying / falling leaves that tumble and flutter (area like SNOW)
	TORNADO,   ## spinning funnel area_size.y tall, area_size.x wide at the top (side view)
	FIREFLIES, ## illumination: blinking glow motes wandering inside area_size
	FIRE,      ## illumination: torch / campfire flames rising from a circle area_size.x wide
	NEON,      ## glowing outline: a ring area_size.x wide, or the shape of emission_shape_node
	MAGIC,     ## swirling twinkling sparkles on a ring (aura, portal, spell circle)
	TRAIL,     ## leaves particles behind while the node moves (comet, dash, projectile)
	EXPLOSION, ## one-shot fireball burst (call burst())
	SPARKS,    ## one-shot bright streaks with gravity: hits, mining, welding (call burst())
	DUST,      ## one-shot soft puff: landing, mining, breaking (call burst())
	SMOKE,     ## continuous rising, growing smoke: chimney, aftermath, steam (tint white)
}

const ONE_SHOT_PRESETS: Array[Preset] = [Preset.EXPLOSION, Preset.SPARKS, Preset.DUST]

## The effect recipe. Changing it regenerates the material (CUSTOM leaves everything as it is).
@export var preset: Preset = Preset.CUSTOM:
	set(value):
		preset = value
		_queue_apply()

@export_group("Shape")
## Emission size in px; 0 on an axis = the preset's default. Width for weather / waterfall / fire / rings,
## fall height for weather / waterfall, height for the tornado, the full box for fireflies.
@export var area_size: Vector2 = Vector2.ZERO:
	set(value):
		area_size = value
		_queue_apply()
## Optional Line2D, Path2D or Polygon2D: particles are emitted along its outline instead of the preset's
## shape (neon signs, magic runes, glowing edges). Call apply() if the shape changes at runtime.
@export var emission_shape_node: Node2D:
	set(value):
		emission_shape_node = value
		_queue_apply()

@export_group("Look")
## Particle size in px. 0 = the preset's default.
@export_range(0.0, 128.0, 0.5, "or_greater", "suffix:px") var particle_size: float = 0.0:
	set(value):
		particle_size = value
		_queue_apply()
## Multiplies the preset's colours (alpha included).
@export var tint: Color = Color.WHITE:
	set(value):
		tint = value
		_queue_apply()
## HDR brightness boost: colours are multiplied by 1 + glow. With a WorldEnvironment glow and
## rendering/viewport/hdr_2d (or Viewport.use_hdr_2d) the particles bloom; without it they just get brighter.
@export_range(0.0, 8.0, 0.1) var glow: float = 0.0:
	set(value):
		glow = value
		_queue_apply()

@export_group("Motion")
## Multiplies the preset's particle count (changing it restarts the emitter; tween amount_ratio for smooth changes).
@export_range(0.1, 10.0, 0.1) var density: float = 1.0:
	set(value):
		density = value
		_queue_apply()
## Sideways wind, negative = to the left. Rain, snow and leaves drift at about this speed (px/s);
## fire and smoke bend with it (px/s²); the tornado leans by half of it (px at the top).
@export var wind: float = 0.0:
	set(value):
		wind = value
		_queue_apply()

@export_group("Triggers")
## Sibling / parent action_triggered names that call burst() (e.g. &"shatter", &"land", &"hit").
@export var burst_actions: Array[StringName] = []
## Sibling / parent state_changed names during which the emitter runs (e.g. &"dash", &"walk").
## Empty = the emitter is not driven by states.
@export var emit_states: Array[StringName] = []
## Where burst() copies are added. Empty = the current scene.
@export var burst_parent: Node

const TORNADO_SHADER := """
shader_type particles;
uniform float height = 300.0;
uniform float bottom_radius = 6.0;
uniform float top_radius = 110.0;
uniform float spin = 6.0;
uniform float lean = 0.0;
uniform float size = 4.0;
uniform vec4 color : source_color = vec4(1.0);

float hash(uint n) {
	n = (n << 13u) ^ n;
	n = n * (n * n * 15731u + 789221u) + 1376312589u;
	return float(n & 0x7fffffffu) / 2147483647.0;
}

void start() {
	if (RESTART_CUSTOM) {
		uint seed = NUMBER * 747796405u + RANDOM_SEED;
		CUSTOM = vec4(hash(seed) * 6.2832, 0.0, mix(0.6, 1.4, hash(seed + 1u)), mix(-1.0, 1.0, hash(seed + 2u)));
	}
	if (RESTART_COLOR) {
		COLOR = vec4(0.0);
	}
}

void process() {
	CUSTOM.y += DELTA / LIFETIME;
	float t = clamp(CUSTOM.y, 0.0, 1.0);
	CUSTOM.x += DELTA * spin * mix(1.6, 0.7, t);
	float r = mix(bottom_radius, top_radius, pow(t, 1.6)) * (1.0 + CUSTOM.w * 0.12);
	float a = CUSTOM.x;
	float bend = lean * t * t + sin(TIME * 1.3 + t * 3.0) * 6.0 * t;
	vec2 p = vec2(cos(a) * r + bend, -t * height + sin(a) * r * 0.18);
	float s = size * CUSTOM.z * mix(0.8, 1.6, t);
	TRANSFORM = mat4(vec4(s, 0.0, 0.0, 0.0), vec4(0.0, s, 0.0, 0.0), vec4(0.0, 0.0, 1.0, 0.0), vec4(p, 0.0, 1.0));
	float front = sin(a) * 0.5 + 0.5;
	float fade = smoothstep(0.0, 0.08, t) * (1.0 - smoothstep(0.8, 1.0, t));
	COLOR = vec4(color.rgb * mix(0.55, 1.0, front), color.a * fade);
	if (CUSTOM.y >= 1.0) {
		ACTIVE = false;
	}
}
"""

static var _tornado_shader: Shader
var _apply_queued := false
var _texture_seen: Texture2D

func _ready() -> void:
	_texture_seen = texture
	apply()
	set_process(Engine.is_editor_hint()) # texture watch is an editor convenience; in game code call apply()
	if Engine.is_editor_hint():
		return
	if preset in ONE_SHOT_PRESETS or not emit_states.is_empty():
		emitting = false
	_connect_signals(get_parent())
	if get_parent():
		for sibling in get_parent().get_children():
			if sibling != self:
				_connect_signals(sibling)

func _process(_delta: float) -> void:
	# Sizes are normalised by the texture size: re-apply when the developer assigns a texture in the editor.
	if texture != _texture_seen:
		_texture_seen = texture
		apply()

## Spawns an independent one-shot copy at `at_global` (default: here) that plays once and frees itself.
## Works with any preset (a continuous one emits one cycle). Returns the copy.
func burst(at_global: Vector2 = Vector2.INF) -> GPUParticles2D:
	var copy := duplicate() as GPUParticles2D
	copy.set_script(null) # a plain GPUParticles2D: no triggers, no re-applying
	copy.one_shot = true
	copy.finished.connect(copy.queue_free)
	var parent := burst_parent if burst_parent else get_tree().current_scene
	parent.add_child(copy)
	copy.global_transform = global_transform
	if at_global != Vector2.INF:
		copy.global_position = at_global
	copy.emitting = true
	return copy

## Regenerates the material from the preset and knobs (no-op for CUSTOM).
func apply() -> void:
	_apply_queued = false
	if preset == Preset.CUSTOM:
		return
	_texture_seen = texture
	# Defaults shared by every preset; each recipe below overrides what it needs.
	one_shot = preset in ONE_SHOT_PRESETS
	explosiveness = 0.0
	randomness = 0.0
	local_coords = false
	preprocess = 0.0
	speed_scale = 1.0
	draw_order = DRAW_ORDER_INDEX
	fixed_fps = 30
	if preset == Preset.TORNADO:
		_apply_tornado()
		return
	var m := ParticleProcessMaterial.new()
	m.particle_flag_disable_z = true
	m.gravity = Vector3.ZERO
	m.spread = 0.0
	m.direction = Vector3(0, 1, 0)
	var area := area_size
	var size := particle_size
	var additive := false
	var color := Color.WHITE
	match preset:
		Preset.RAIN:
			area = _or(area, Vector2(1400, 720))
			size = _orf(size, 16.0)
			_set_amount(500)
			lifetime = area.y / 850.0 # falls the full area height
			preprocess = lifetime
			_box(m, Vector2(area.x * 0.5, 1))
			m.direction = Vector3(wind / 850.0, 1, 0)
			m.initial_velocity_min = 750.0
			m.initial_velocity_max = 950.0
			m.gravity = Vector3(0, 400, 0)
			m.particle_flag_align_y = true
			m.scale_curve = _curve_xyz([0.12, 0.12], [1.0, 1.0])
			_scale(m, size, 0.7, 1.0)
			color = Color(0.7, 0.8, 1.0, 0.5)
			visibility_rect = Rect2(-area.x * 0.5 - 300, -50, area.x + 600, area.y + 100)
		Preset.SNOW:
			area = _or(area, Vector2(1400, 720))
			size = _orf(size, 5.0)
			_set_amount(300)
			lifetime = area.y / 45.0
			preprocess = lifetime
			_box(m, Vector2(area.x * 0.5, 1))
			_sway_fall(m, 35.0, 65.0, 0.5, 3)
			_scale(m, size, 0.4, 1.0)
			m.color_ramp = _gradient([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)], [0.0, 0.05, 0.9, 1.0])
			color = Color(1, 1, 1, 0.9)
			visibility_rect = Rect2(-area.x * 0.5 - 400, -50, area.x + 800, area.y + 100)
		Preset.WATERFALL:
			area = _or(area, Vector2(120, 320))
			size = _orf(size, 10.0)
			_set_amount(600)
			var v0 := 60.0
			lifetime = (-v0 + sqrt(v0 * v0 + 2.0 * 980.0 * area.y)) / 980.0 # reaches the bottom, then dies
			preprocess = lifetime
			_box(m, Vector2(area.x * 0.5, 2))
			m.direction = Vector3(0.25, 1, 0)
			m.spread = 4.0
			m.initial_velocity_min = v0 * 0.8
			m.initial_velocity_max = v0 * 1.2
			m.gravity = Vector3(wind, 980, 0)
			m.particle_flag_align_y = true
			m.scale_curve = _curve_xyz([0.35, 0.35], [0.6, 1.0])
			_scale(m, size, 0.7, 1.0)
			m.color_ramp = _gradient([Color(1, 1, 1, 0.9), Color(0.6, 0.8, 1.0, 0.7), Color(0.8, 0.9, 1.0, 0.0)], [0.0, 0.7, 1.0])
			color = Color(0.85, 0.95, 1.0, 1.0)
			visibility_rect = Rect2(-area.x * 0.5 - 100, -20, area.x + 200, area.y + 60)
		Preset.LEAVES:
			area = _or(area, Vector2(1400, 720))
			size = _orf(size, 12.0)
			_set_amount(40)
			lifetime = area.y / 50.0
			preprocess = lifetime
			_box(m, Vector2(area.x * 0.5, 1))
			_sway_fall(m, 40.0, 75.0, 1.0, 4)
			m.angle_min = 0.0
			m.angle_max = 360.0
			m.angular_velocity_min = -160.0
			m.angular_velocity_max = 160.0
			# Width wobbles over the lifetime: the leaf seems to flip as it tumbles.
			m.scale_curve = _curve_xyz([1.0, 0.15, 1.0, 0.2, 1.0, 0.15, 1.0, 0.25, 1.0], [0.55, 0.55])
			_scale(m, size, 0.7, 1.0)
			m.color_initial_ramp = _gradient([Color(0.35, 0.6, 0.2), Color(0.75, 0.7, 0.2), Color(0.9, 0.5, 0.15), Color(0.7, 0.25, 0.1)], [0.0, 0.35, 0.7, 1.0])
			m.color_ramp = _gradient([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)], [0.0, 0.04, 0.9, 1.0])
			visibility_rect = Rect2(-area.x * 0.5 - 600, -50, area.x + 1200, area.y + 100)
		Preset.FIREFLIES:
			area = _or(area, Vector2(400, 200))
			size = _orf(size, 8.0)
			_set_amount(30)
			lifetime = 7.0
			preprocess = lifetime
			_box(m, Vector2(area.x * 0.5, area.y * 0.5))
			m.spread = 180.0
			m.initial_velocity_min = 4.0
			m.initial_velocity_max = 14.0
			_turbulence(m, 0.6, 1.5)
			_scale(m, size, 0.7, 1.0)
			m.color_ramp = _gradient([Color(1, 1, 1, 0), Color(1, 1, 1, 1), Color(1, 1, 1, 0.15), Color(1, 1, 1, 1), Color(1, 1, 1, 0.1), Color(1, 1, 1, 1), Color(1, 1, 1, 0)], [0.0, 0.15, 0.3, 0.45, 0.65, 0.8, 1.0])
			color = Color(0.85, 1.0, 0.35)
			additive = true
			visibility_rect = Rect2(-area * 0.5 - Vector2(120, 120), area + Vector2(240, 240))
		Preset.FIRE:
			area = _or(area, Vector2(28, 0))
			size = _orf(size, 22.0)
			_set_amount(70)
			lifetime = 0.9
			preprocess = lifetime
			randomness = 0.3
			_sphere(m, area.x * 0.5)
			m.direction = Vector3(0, -1, 0)
			m.spread = 12.0
			m.initial_velocity_min = 30.0
			m.initial_velocity_max = 70.0
			m.gravity = Vector3(wind, -70, 0)
			m.angle_min = 0.0
			m.angle_max = 360.0
			m.scale_curve = _curve([Vector2(0, 0.6), Vector2(0.25, 1.0), Vector2(1, 0.1)])
			_scale(m, size, 0.6, 1.0)
			m.color_ramp = _gradient([Color(1, 0.95, 0.7, 1), Color(1, 0.6, 0.15, 0.9), Color(0.85, 0.2, 0.05, 0.6), Color(0.2, 0.05, 0.02, 0)], [0.0, 0.3, 0.65, 1.0])
			additive = true
			visibility_rect = Rect2(-150, -250, 300, 300)
		Preset.NEON:
			area = _or(area, Vector2(160, 0))
			size = _orf(size, 5.0)
			_set_amount(400)
			lifetime = 0.7
			preprocess = lifetime
			_ring(m, area.x * 0.5, area.x * 0.5)
			m.spread = 180.0
			m.initial_velocity_min = 0.0
			m.initial_velocity_max = 6.0
			m.scale_curve = _curve([Vector2(0, 1), Vector2(1, 0.2)])
			_scale(m, size, 0.7, 1.0)
			m.color_ramp = _gradient([Color(1, 1, 1, 1), Color(1, 1, 1, 0)], [0.6, 1.0])
			color = Color(1.0, 0.25, 0.85) * 1.6
			additive = true
			visibility_rect = Rect2(-area.x * 0.5 - 60, -area.x * 0.5 - 60, area.x + 120, area.x + 120)
		Preset.MAGIC:
			area = _or(area, Vector2(120, 0))
			size = _orf(size, 8.0)
			_set_amount(160)
			lifetime = 1.8
			preprocess = lifetime
			_ring(m, area.x * 0.5, area.x * 0.35)
			m.spread = 180.0
			m.initial_velocity_min = 0.0
			m.initial_velocity_max = 10.0
			m.orbit_velocity_min = 0.15
			m.orbit_velocity_max = 0.35
			m.radial_velocity_min = -12.0
			m.radial_velocity_max = 6.0
			m.gravity = Vector3(0, -12, 0)
			m.angle_min = 0.0
			m.angle_max = 360.0
			m.angular_velocity_min = -200.0
			m.angular_velocity_max = 200.0
			m.hue_variation_min = -0.08
			m.hue_variation_max = 0.08
			m.scale_curve = _curve([Vector2(0, 0), Vector2(0.15, 1), Vector2(0.5, 0.4), Vector2(0.7, 0.9), Vector2(1, 0)])
			_scale(m, size, 0.5, 1.0)
			m.color_ramp = _gradient([Color(0.75, 0.45, 1.0), Color(0.4, 0.85, 1.0), Color(1, 1, 1, 0)], [0.0, 0.6, 1.0])
			color = Color(1, 1, 1) * 1.3
			additive = true
			visibility_rect = Rect2(-area.x * 0.5 - 80, -area.x * 0.5 - 100, area.x + 160, area.x + 180)
		Preset.TRAIL:
			area = _or(area, Vector2(8, 0))
			size = _orf(size, 10.0)
			_set_amount(150)
			lifetime = 0.6
			fixed_fps = 0
			_sphere(m, area.x * 0.5)
			m.spread = 180.0
			m.initial_velocity_min = 0.0
			m.initial_velocity_max = 12.0
			m.scale_curve = _curve([Vector2(0, 1), Vector2(1, 0)])
			_scale(m, size, 0.7, 1.0)
			m.color_ramp = _gradient([Color(1, 1, 1, 1), Color(0.6, 0.8, 1.0, 0.6), Color(0.3, 0.4, 1.0, 0)], [0.0, 0.4, 1.0])
			additive = true
			visibility_rect = Rect2(-2000, -2000, 4000, 4000) # particles stay where they were left
		Preset.EXPLOSION:
			area = _or(area, Vector2(16, 0))
			size = _orf(size, 26.0)
			_set_amount(90)
			lifetime = 0.9
			explosiveness = 1.0
			randomness = 0.4
			_sphere(m, area.x * 0.5)
			m.spread = 180.0
			m.initial_velocity_min = 120.0
			m.initial_velocity_max = 360.0
			m.damping_min = 300.0
			m.damping_max = 500.0
			m.angle_min = 0.0
			m.angle_max = 360.0
			m.scale_curve = _curve([Vector2(0, 0.4), Vector2(0.2, 1.0), Vector2(1, 0.3)])
			_scale(m, size, 0.4, 1.0)
			m.color_ramp = _gradient([Color(1, 1, 0.9, 1), Color(1, 0.75, 0.2, 1), Color(0.9, 0.3, 0.05, 0.8), Color(0.25, 0.2, 0.2, 0.5), Color(0.2, 0.2, 0.2, 0)], [0.0, 0.15, 0.4, 0.7, 1.0])
			additive = true
			visibility_rect = Rect2(-400, -400, 800, 800)
		Preset.SPARKS:
			area = _or(area, Vector2(4, 0))
			size = _orf(size, 12.0)
			_set_amount(36)
			lifetime = 0.6
			fixed_fps = 0
			explosiveness = 0.95
			randomness = 0.5
			_sphere(m, area.x * 0.5)
			m.direction = Vector3(0, -1, 0)
			m.spread = 180.0
			m.initial_velocity_min = 180.0
			m.initial_velocity_max = 460.0
			m.gravity = Vector3(0, 700, 0)
			m.damping_min = 40.0
			m.damping_max = 80.0
			m.particle_flag_align_y = true
			m.scale_curve = _curve_xyz([0.2, 0.2], [1.0, 0.3])
			_scale(m, size, 0.6, 1.0)
			m.color_ramp = _gradient([Color(1, 1, 0.85, 1), Color(1, 0.7, 0.2, 1), Color(1, 0.3, 0.05, 0)], [0.0, 0.5, 1.0])
			additive = true
			visibility_rect = Rect2(-400, -400, 800, 800)
		Preset.DUST:
			area = _or(area, Vector2(32, 0))
			size = _orf(size, 30.0)
			_set_amount(28)
			lifetime = 1.0
			explosiveness = 0.9
			randomness = 0.4
			_sphere(m, area.x * 0.5)
			m.spread = 180.0
			m.initial_velocity_min = 60.0
			m.initial_velocity_max = 140.0
			m.damping_min = 120.0
			m.damping_max = 200.0
			m.gravity = Vector3(0, -12, 0)
			m.angle_min = 0.0
			m.angle_max = 360.0
			m.scale_curve = _curve([Vector2(0, 0.35), Vector2(1, 1)])
			_scale(m, size, 0.6, 1.0)
			m.color_ramp = _gradient([Color(1, 1, 1, 0.85), Color(1, 1, 1, 0.5), Color(1, 1, 1, 0)], [0.0, 0.5, 1.0])
			color = Color(0.78, 0.7, 0.6)
			visibility_rect = Rect2(-250, -250, 500, 500)
		Preset.SMOKE:
			area = _or(area, Vector2(16, 0))
			size = _orf(size, 32.0)
			_set_amount(40)
			lifetime = 3.5
			preprocess = lifetime
			_sphere(m, area.x * 0.5)
			m.direction = Vector3(0, -1, 0)
			m.spread = 12.0
			m.initial_velocity_min = 20.0
			m.initial_velocity_max = 40.0
			m.gravity = Vector3(wind, -12, 0)
			m.damping_min = 4.0
			m.damping_max = 8.0
			m.angle_min = 0.0
			m.angle_max = 360.0
			m.angular_velocity_min = -30.0
			m.angular_velocity_max = 30.0
			m.scale_curve = _curve([Vector2(0, 0.25), Vector2(1, 1)])
			_scale(m, size, 0.7, 1.0)
			m.color_ramp = _gradient([Color(1, 1, 1, 0), Color(1, 1, 1, 0.6), Color(1, 1, 1, 0)], [0.0, 0.15, 1.0])
			color = Color(0.7, 0.7, 0.72)
			visibility_rect = Rect2(-300, -500, 600, 560)
	if emission_shape_node:
		_emit_along_shape(m)
	m.color = _boosted(color)
	process_material = m
	_set_blend(additive)

func _apply_tornado() -> void:
	var area := _or(area_size, Vector2(220, 320))
	var size := _orf(particle_size, 5.0)
	if _tornado_shader == null:
		_tornado_shader = Shader.new()
		_tornado_shader.code = TORNADO_SHADER
	var m := ShaderMaterial.new()
	m.shader = _tornado_shader
	m.set_shader_parameter(&"height", area.y)
	m.set_shader_parameter(&"top_radius", area.x * 0.5)
	m.set_shader_parameter(&"bottom_radius", area.x * 0.03)
	m.set_shader_parameter(&"lean", wind * 0.5)
	m.set_shader_parameter(&"size", size / _texture_px())
	m.set_shader_parameter(&"color", _boosted(Color(0.85, 0.8, 0.7, 0.8)))
	_set_amount(700)
	lifetime = 3.0
	preprocess = lifetime
	local_coords = true # the funnel travels with the node
	process_material = m
	_set_blend(false)
	visibility_rect = Rect2(-area.x - 200, -area.y - 100, area.x * 2 + 400, area.y + 200)

# --- helpers -----------------------------------------------------------------------------------------

func _queue_apply() -> void:
	# Setters run while a scene loads, before _ready: apply once there instead of per property.
	if is_node_ready() and not _apply_queued:
		_apply_queued = true
		_flush_apply.call_deferred()

func _flush_apply() -> void:
	if _apply_queued: # an explicit apply() in the meantime already did the work
		apply()

func _connect_signals(node: Node) -> void:
	if node == null:
		return
	if not burst_actions.is_empty() and node.has_signal(&"action_triggered"):
		node.connect(&"action_triggered", _on_action_triggered)
	if not emit_states.is_empty() and node.has_signal(&"state_changed"):
		node.connect(&"state_changed", _on_state_changed)

func _on_action_triggered(action: StringName) -> void:
	if action in burst_actions:
		burst()

func _on_state_changed(state: StringName) -> void:
	emitting = state in emit_states

func _set_amount(base: int) -> void:
	amount = maxi(1, roundi(base * density))

func _texture_px() -> float:
	return float(texture.get_width()) if texture else 1.0 # no texture: particles are 1 px quads

func _scale(m: ParticleProcessMaterial, size_px: float, min_ratio: float, max_ratio: float) -> void:
	var s := size_px / _texture_px()
	m.scale_min = s * min_ratio
	m.scale_max = s * max_ratio

func _boosted(color: Color) -> Color:
	var c := color * tint
	var boost := 1.0 + glow
	return Color(c.r * boost, c.g * boost, c.b * boost, c.a)

func _set_blend(additive: bool) -> void:
	var cim := CanvasItemMaterial.new()
	cim.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD if additive else CanvasItemMaterial.BLEND_MODE_MIX
	material = cim

static func _or(value: Vector2, fallback: Vector2) -> Vector2:
	return fallback if value == Vector2.ZERO else Vector2(value.x if value.x > 0.0 else fallback.x, value.y if value.y > 0.0 else fallback.y)

static func _orf(value: float, fallback: float) -> float:
	return value if value > 0.0 else fallback

static func _box(m: ParticleProcessMaterial, half: Vector2) -> void:
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = Vector3(half.x, half.y, 0)

static func _sphere(m: ParticleProcessMaterial, radius: float) -> void:
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = maxf(radius, 0.01)

static func _ring(m: ParticleProcessMaterial, radius: float, inner: float) -> void:
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	m.emission_ring_axis = Vector3(0, 0, 1)
	m.emission_ring_radius = radius
	m.emission_ring_inner_radius = inner
	m.emission_ring_height = 0.0

## Falls at speed_min..max px/s while swaying sideways (sway = fraction of the fall speed, cycles per
## lifetime), drifting with `wind` px/s. Turbulence cannot do this: it redirects the whole velocity.
func _sway_fall(m: ParticleProcessMaterial, speed_min: float, speed_max: float, sway: float, cycles: int) -> void:
	m.directional_velocity_min = speed_min
	m.directional_velocity_max = speed_max
	var cx := Curve.new()
	cx.min_value = -1.0
	var steps := cycles * 4
	for i in steps + 1:
		cx.add_point(Vector2(float(i) / steps, sway * [0.0, 1.0, 0.0, -1.0][i % 4]))
	var tex := CurveXYZTexture.new()
	tex.curve_x = cx
	tex.curve_y = _make_curve([Vector2(0, 1), Vector2(1, 1)])
	tex.curve_z = _make_curve([Vector2(0, 0), Vector2(1, 0)])
	m.directional_velocity_curve = tex
	m.direction = Vector3(signf(wind), 0, 0)
	m.initial_velocity_min = absf(wind)
	m.initial_velocity_max = absf(wind)

static func _turbulence(m: ParticleProcessMaterial, influence: float, noise_scale: float) -> void:
	m.turbulence_enabled = true
	m.turbulence_influence_min = influence * 0.5
	m.turbulence_influence_max = influence
	m.turbulence_noise_scale = noise_scale
	m.turbulence_noise_speed_random = 0.4

static func _gradient(colors: Array[Color], offsets: Array[float]) -> GradientTexture1D:
	var g := Gradient.new()
	g.colors = PackedColorArray(colors)
	g.offsets = PackedFloat32Array(offsets)
	var tex := GradientTexture1D.new()
	tex.gradient = g
	return tex

static func _make_curve(points: Array[Vector2]) -> Curve:
	var c := Curve.new()
	for p in points:
		c.add_point(p)
	return c

static func _curve(points: Array[Vector2]) -> CurveTexture:
	var tex := CurveTexture.new()
	tex.curve = _make_curve(points)
	return tex

## Per-axis scale curves from evenly spaced values (0..1) over the lifetime.
static func _curve_xyz(x_values: Array[float], y_values: Array[float]) -> CurveXYZTexture:
	var tex := CurveXYZTexture.new()
	tex.curve_x = _make_curve(_spread_values(x_values))
	tex.curve_y = _make_curve(_spread_values(y_values))
	tex.curve_z = _make_curve([Vector2(0, 1), Vector2(1, 1)])
	return tex

static func _spread_values(values: Array[float]) -> Array[Vector2]:
	var points: Array[Vector2] = []
	for i in values.size():
		points.append(Vector2(float(i) / maxf(values.size() - 1, 1), values[i]))
	return points

## Emission points sampled every ~2 px along the outline of emission_shape_node, in this node's space.
func _emit_along_shape(m: ParticleProcessMaterial) -> void:
	var node := emission_shape_node
	var points := PackedVector2Array()
	var closed := false
	if node is Line2D:
		points = (node as Line2D).points
		closed = (node as Line2D).closed
	elif node is Path2D and (node as Path2D).curve:
		points = (node as Path2D).curve.get_baked_points()
	elif node is Polygon2D:
		points = (node as Polygon2D).polygon
		closed = true
	if points.size() < 2 or not node.is_inside_tree() or not is_inside_tree():
		return
	var to_local := global_transform.affine_inverse() * node.global_transform
	if closed:
		points.append(points[0])
	var samples := PackedFloat32Array()
	for i in points.size() - 1:
		var a := to_local * points[i]
		var b := to_local * points[i + 1]
		var steps := maxi(1, ceili(a.distance_to(b) / 2.0))
		for k in steps:
			var p := a.lerp(b, float(k) / steps)
			samples.append(p.x)
			samples.append(p.y)
	var count := mini(samples.size() / 2, 16384)
	samples.resize(count * 2)
	var img := Image.create_from_data(count, 1, false, Image.FORMAT_RGF, samples.to_byte_array())
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_POINTS
	m.emission_point_texture = ImageTexture.create_from_image(img)
	m.emission_point_count = count
