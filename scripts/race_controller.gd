extends Node3D

const PBR := preload("res://scripts/pbr_material_factory.gd")
const KitchenPop := preload("res://scripts/kitchen_prop_populator.gd")
const TrackDetailPass := preload("res://scripts/track_detail_pass.gd")

const SCENE_CHECKPOINT := preload("res://scenes/obstacles/checkpoint.tscn")
const SCENE_BOOST_PAD := preload("res://scenes/obstacles/boost_pad.tscn")
const SCENE_SLOW_ZONE := preload("res://scenes/obstacles/slow_zone.tscn")
const SCENE_PENDULUM := preload("res://scenes/obstacles/pendulum_toy.tscn")
const SCENE_ROLLING_BALL := preload("res://scenes/obstacles/rolling_ball.tscn")
const SCENE_BLOCK := preload("res://scenes/obstacles/destructible_block.tscn")
const SCENE_COIN := preload("res://scenes/obstacles/gold_coin.tscn")
const SCENE_CRATE := preload("res://scenes/obstacles/item_crate.tscn")
const SCENE_AI_CAR := preload("res://scenes/vehicle/ai_car.tscn")
const SCENE_PROJ := preload("res://scenes/projectiles/powerup_projectile.tscn")
const SCENE_HAZARD := preload("res://scenes/obstacles/hazard_drop.tscn")

const POWERUP_POOL := [
	{"id": "toy_rocket", "name": "TOY ROCKET", "short": "ROCKET"},
	{"id": "homing_dart", "name": "HOMING DART", "short": "HOMING"},
	{"id": "slime_slick", "name": "SLIME SLICK", "short": "SLIME"},
	{"id": "spring_mine", "name": "SPRING MINE", "short": "SPRING"},
	{"id": "bubble_shield", "name": "BUBBLE SHIELD", "short": "SHIELD"},
	{"id": "windup_nitro", "name": "WIND-UP NITRO", "short": "NITRO"},
	{"id": "emp_shockwave", "name": "EMP SHOCKWAVE", "short": "EMP"},
]

@export var force_track_id: String = ""

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var track_holder: Node3D = $TrackHolder
@onready var dynamic_holder: Node3D = $DynamicHolder
@onready var car: RigidBody3D = $ToyCar
@onready var chase_cam: Camera3D = $ChaseCamera
@onready var hud: CanvasLayer = $HUD
@onready var pause_menu: CanvasLayer = $PauseMenu

var _track_id: String = "bedroom"
var _track_meta: Dictionary = {}
var _waypoints_data: Dictionary = {}
var _ai_cars: Array[Node3D] = []
var _proj_pool: Array[Area3D] = []
var _hazard_pool: Array[Area3D] = []
var _proj_idx: int = 0
var _hazard_idx: int = 0

var _held_powerup: Dictionary = {}
var _session_coins: int = 0
var _current_lap: int = 1
var _next_checkpoint_idx: int = 1
var _total_checkpoints: int = 5
var _race_time: float = 0.0
var _race_active: bool = false
var _race_finished: bool = false
var _lap2_event_triggered: bool = false
var _respawn_pos: Vector3 = Vector3.ZERO
var _respawn_basis: Basis = Basis.IDENTITY
var _emp_ring: MeshInstance3D = null
var _slipstream_cd: float = 0.0
var _shortcut_pts: Array[Vector3] = []
var _shortcut_paths: Array = []
var _air_mission_accum: float = 0.0
var _ghost_node: Node3D = null
var _ghost_playback: Array = []
var _ghost_record: Array = []
var _ghost_sample_timer: float = 0.0
var _finish_sequence_active: bool = false
var _player_crossed_finish: bool = false
var _finish_order: Array[Dictionary] = []
var _finished_ids: Dictionary = {}
var _cutscene_winner_node: Node3D = null
var _cutscene_trophy_holder: Node3D = null
var _cutscene_trophy_mesh: Node3D = null
var _cutscene_confetti: CPUParticles3D = null
var _cutscene_start_msec: int = 0
var _cutscene_duration_sec: float = 3.15
var _cutscene_phase_updated: bool = false


func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	_track_id = force_track_id if force_track_id != "" else GameState.selected_track_id
	_track_meta = GameState.get_track_data(_track_id)
	_configure_platform_gamepad()
	AudioManager.set_paused_ducking(false)
	AudioManager.play_track_music(_track_id, 0.45)

	_setup_pools()
	_build_track_from_data()
	_connect_signals()

	hud.update_lap(_current_lap, GameState.total_laps)
	hud.update_timer(0.0)
	hud.update_coins(_session_coins)
	hud.update_powerup("")
	hud.update_hyper_gauge(0.0, false)
	hud.update_position(1, _ai_cars.size() + 1)
	_start_countdown()


func _configure_platform_gamepad() -> void:
	PillowfortGamepad.set_controls({
		"dpad": "arrows",
		"a": {"label": "DRIFT", "key": "Space"},
		"b": {"label": "FIRE", "key": "E"},
		"x": {"label": "SKILL", "key": "Q"},
	})


func _setup_pools() -> void:
	for i in range(6):
		var pr := SCENE_PROJ.instantiate() as Area3D
		dynamic_holder.add_child(pr)
		_proj_pool.append(pr)
	for i in range(8):
		var hz := SCENE_HAZARD.instantiate() as Area3D
		dynamic_holder.add_child(hz)
		_hazard_pool.append(hz)

	# Expanding EMP shockwave visual ring
	_emp_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.85
	torus.outer_radius = 1.0
	_emp_ring.mesh = torus
	var em := StandardMaterial3D.new()
	em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	em.albedo_color = Color(0.24, 0.90, 1.0)
	em.emission_enabled = true
	em.emission = Color(0.24, 0.90, 1.0)
	em.emission_energy_multiplier = 2.5
	_emp_ring.material_override = em
	_emp_ring.visible = false
	dynamic_holder.add_child(_emp_ring)


var _road_path_pts: Array[Vector3] = []
var _ember_particles: CPUParticles3D = null
var _snow_particles: CPUParticles3D = null
var _pending_road_snaps: Array[Dictionary] = []
var _snaps_done: bool = false
var _offtrack_timer: float = 0.0
var _hud_looking_back: bool = false


func _apply_track_atmosphere() -> void:
	var sun := get_node_or_null("SunLight") as DirectionalLight3D
	if world_env == null:
		return
	var env := Environment.new()
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 0.96
	env.fog_enabled = true
	# Keep sky vibrant instead of being washed out to flat grey by horizon fog
	env.fog_sky_affect = 0.0
	# Subtle realistic bloom/glow for headlights, neon signs, lava, and aurora
	env.glow_enabled = true
	env.glow_intensity = 0.36
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.05
	env.glow_strength = 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

	if sun:
		sun.shadow_enabled = true
		sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
		sun.directional_shadow_blend_splits = false
		sun.directional_shadow_max_distance = 72.0
		sun.shadow_blur = 1.4
		sun.shadow_bias = 0.04
		sun.shadow_normal_bias = 1.0
		sun.shadow_opacity = 0.78

	match _track_id:
		"forest":
			var sky_mat := ProceduralSkyMaterial.new()
			sky_mat.sky_top_color = Color(0.24, 0.44, 0.62)
			sky_mat.sky_horizon_color = Color(0.84, 0.88, 0.78)
			sky_mat.sky_curve = 0.20
			sky_mat.ground_bottom_color = Color(0.08, 0.16, 0.08)
			sky_mat.ground_horizon_color = Color(0.22, 0.34, 0.20)
			var sky := Sky.new()
			sky.sky_material = sky_mat
			env.background_mode = Environment.BG_SKY
			env.sky = sky
			env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
			env.ambient_light_sky_contribution = 0.55
			env.ambient_light_color = Color(0.86, 0.90, 0.78)
			env.ambient_light_energy = 0.44
			env.fog_light_color = Color(0.68, 0.78, 0.68)
			env.fog_density = 0.0011
			if sun:
				sun.light_color = Color(1.0, 0.91, 0.74)
				sun.light_energy = 1.05
		"mountain":
			var sky_mat := ProceduralSkyMaterial.new()
			sky_mat.sky_top_color = Color(0.10, 0.38, 0.84)
			sky_mat.sky_horizon_color = Color(0.74, 0.88, 0.98)
			sky_mat.sky_curve = 0.16
			sky_mat.ground_bottom_color = Color(0.16, 0.22, 0.28)
			sky_mat.ground_horizon_color = Color(0.28, 0.36, 0.46)
			var sky := Sky.new()
			sky.sky_material = sky_mat
			env.background_mode = Environment.BG_SKY
			env.sky = sky
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.82, 0.88, 0.94)
			env.ambient_light_energy = 0.38
			env.tonemap_exposure = 0.86
			env.fog_light_color = Color(0.74, 0.86, 0.96)
			env.fog_density = 0.00072
			if sun:
				sun.light_color = Color(0.98, 0.97, 0.95)
				sun.light_energy = 0.84
		"beach":
			var sky_mat := ProceduralSkyMaterial.new()
			sky_mat.sky_top_color = Color(0.08, 0.54, 0.96)
			sky_mat.sky_horizon_color = Color(0.68, 0.92, 1.0)
			sky_mat.sky_curve = 0.16
			sky_mat.ground_bottom_color = Color(0.06, 0.48, 0.64)
			sky_mat.ground_horizon_color = Color(0.20, 0.76, 0.88)
			var sky := Sky.new()
			sky.sky_material = sky_mat
			env.background_mode = Environment.BG_SKY
			env.sky = sky
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.98, 0.94, 0.84)
			env.ambient_light_energy = 0.42
			env.tonemap_exposure = 0.90
			env.fog_light_color = Color(0.68, 0.90, 0.98)
			env.fog_density = 0.00042
			if sun:
				sun.light_color = Color(1.0, 0.96, 0.82)
				sun.light_energy = 0.94
		"freezer":
			# Crisp misty Arctic valley daylight matching Frostbite Nano Banana reference
			var sky_mat := ProceduralSkyMaterial.new()
			sky_mat.sky_top_color = Color(0.40, 0.54, 0.68)
			sky_mat.sky_horizon_color = Color(0.88, 0.90, 0.88)
			sky_mat.sky_curve = 0.20
			sky_mat.ground_bottom_color = Color(0.28, 0.36, 0.44)
			sky_mat.ground_horizon_color = Color(0.68, 0.76, 0.84)
			var sky := Sky.new()
			sky.sky_material = sky_mat
			env.background_mode = Environment.BG_SKY
			env.sky = sky
			env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
			env.ambient_light_sky_contribution = 0.60
			env.ambient_light_color = Color(0.86, 0.92, 0.98)
			env.ambient_light_energy = 0.52
			env.tonemap_exposure = 0.94
			env.fog_light_color = Color(0.76, 0.82, 0.88)
			env.fog_density = 0.00105
			if sun:
				sun.light_color = Color(1.0, 0.95, 0.86)
				sun.light_energy = 0.95
			_spawn_snowfall()
		"neon":
			# Moody wet midnight metropolis matching Neon City Nano Banana reference
			var sky_mat := ProceduralSkyMaterial.new()
			sky_mat.sky_top_color = Color(0.018, 0.024, 0.045)
			sky_mat.sky_horizon_color = Color(0.08, 0.09, 0.14)
			sky_mat.sky_curve = 0.24
			sky_mat.ground_bottom_color = Color(0.02, 0.025, 0.04)
			sky_mat.ground_horizon_color = Color(0.08, 0.07, 0.12)
			var sky := Sky.new()
			sky.sky_material = sky_mat
			env.background_mode = Environment.BG_SKY
			env.sky = sky
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.44, 0.50, 0.66)
			env.ambient_light_energy = 0.42
			env.tonemap_exposure = 1.0
			env.glow_intensity = 0.62
			env.glow_bloom = 0.16
			env.glow_hdr_threshold = 0.92
			env.fog_light_color = Color(0.07, 0.09, 0.16)
			env.fog_density = 0.0016
			if sun:
				sun.light_color = Color(0.72, 0.80, 0.96)
				sun.light_energy = 0.62
		"volcano":
			# Volcanic subterranean cavern with warm magma bounce lighting so upper ceiling & rock walls read clearly
			var v_sky_mat := ProceduralSkyMaterial.new()
			v_sky_mat.sky_top_color = Color(0.16, 0.065, 0.05)
			v_sky_mat.sky_horizon_color = Color(0.46, 0.16, 0.06)
			v_sky_mat.sky_curve = 0.24
			v_sky_mat.ground_bottom_color = Color(0.90, 0.30, 0.05)
			v_sky_mat.ground_horizon_color = Color(0.56, 0.18, 0.05)
			var v_sky := Sky.new()
			v_sky.sky_material = v_sky_mat
			env.background_mode = Environment.BG_SKY
			env.sky = v_sky
			env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
			env.ambient_light_sky_contribution = 0.45
			env.ambient_light_color = Color(0.95, 0.52, 0.28)
			env.ambient_light_energy = 0.64
			env.tonemap_exposure = 1.04
			env.glow_intensity = 0.58
			env.glow_bloom = 0.16
			env.fog_light_color = Color(0.28, 0.11, 0.055)
			env.fog_density = 0.00125
			env.fog_sky_affect = 0.35
			if sun:
				sun.light_color = Color(1.0, 0.68, 0.38)
				sun.light_energy = 0.78
				sun.shadow_enabled = true
				sun.shadow_opacity = 0.62
			_spawn_lava_embers()
		"kitchen":
			# Warm sunlit morning kitchen window lighting & soft grounded shadows
			var k_sky_mat := ProceduralSkyMaterial.new()
			k_sky_mat.sky_top_color = Color(0.84, 0.90, 0.96)
			k_sky_mat.sky_horizon_color = Color(1.0, 0.95, 0.86)
			k_sky_mat.sky_curve = 0.18
			k_sky_mat.ground_bottom_color = Color(0.45, 0.34, 0.24)
			k_sky_mat.ground_horizon_color = Color(0.82, 0.72, 0.58)
			var k_sky := Sky.new()
			k_sky.sky_material = k_sky_mat
			env.background_mode = Environment.BG_SKY
			env.sky = k_sky
			env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
			env.ambient_light_sky_contribution = 0.55
			env.ambient_light_color = Color(0.98, 0.92, 0.84)
			env.ambient_light_energy = 0.52
			env.tonemap_exposure = 0.96
			env.fog_light_color = Color(0.96, 0.91, 0.84)
			env.fog_density = 0.00048
			if sun:
				sun.light_color = Color(1.0, 0.94, 0.82)
				sun.light_energy = 1.06
				sun.rotation_degrees = Vector3(-42.0, 22.0, 0.0)
				sun.shadow_enabled = true
				sun.shadow_blur = 1.4
				sun.shadow_opacity = 0.78
		_:
			var sky_col := Color.from_string(str(_track_meta.get("sky_color", "#88C8FA")), Color(0.55, 0.78, 0.98))
			var sky_mat := ProceduralSkyMaterial.new()
			sky_mat.sky_top_color = sky_col.darkened(0.22)
			sky_mat.sky_horizon_color = sky_col.lerp(Color.WHITE, 0.42)
			sky_mat.ground_bottom_color = sky_col.darkened(0.35)
			sky_mat.ground_horizon_color = sky_col.lerp(Color.WHITE, 0.25)
			var sky := Sky.new()
			sky.sky_material = sky_mat
			env.background_mode = Environment.BG_SKY
			env.sky = sky
			env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
			env.ambient_light_color = Color(0.95, 0.94, 0.90)
			env.ambient_light_energy = 0.40
			env.fog_light_color = sky_col.lerp(Color.WHITE, 0.30)
			env.fog_density = 0.0007
			if sun:
				sun.light_color = Color(1.0, 0.96, 0.88)
				sun.light_energy = 0.88

	if OS.has_feature("web"):
		env.glow_enabled = false
		env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
		if sun:
			sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
			sun.shadow_blur = 0.0
			sun.directional_shadow_max_distance = 48.0

	world_env.environment = env


static var _cached_ember_mesh: SphereMesh = null
static var _cached_ember_grad: Gradient = null
static var _cached_ember_curve: Curve = null


func _spawn_lava_embers() -> void:
	# Lightweight 100% round 3D SphereMesh glowing embers (capped at 20, cached resources, zero per-frame allocations!)
	if _cached_ember_curve == null:
		_cached_ember_curve = Curve.new()
		_cached_ember_curve.add_point(Vector2(0.0, 0.30))
		_cached_ember_curve.add_point(Vector2(0.25, 1.0))
		_cached_ember_curve.add_point(Vector2(0.75, 0.85))
		_cached_ember_curve.add_point(Vector2(1.0, 0.10))
	if _cached_ember_grad == null:
		_cached_ember_grad = Gradient.new()
		_cached_ember_grad.set_color(0, Color(1.0, 0.76, 0.24, 0.0))
		_cached_ember_grad.add_point(0.18, Color(1.0, 0.86, 0.34, 0.95))
		_cached_ember_grad.add_point(0.65, Color(1.0, 0.46, 0.08, 0.90))
		_cached_ember_grad.set_color(1, Color(1.0, 0.22, 0.02, 0.0))
	if _cached_ember_mesh == null:
		var em_mat := StandardMaterial3D.new()
		em_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		em_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		em_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		em_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		em_mat.vertex_color_use_as_albedo = true
		em_mat.albedo_color = Color(1.0, 0.82, 0.35, 1.0)
		_cached_ember_mesh = SphereMesh.new()
		_cached_ember_mesh.radius = 0.13
		_cached_ember_mesh.height = 0.26
		_cached_ember_mesh.radial_segments = 6
		_cached_ember_mesh.rings = 4
		_cached_ember_mesh.material = em_mat

	_ember_particles = CPUParticles3D.new()
	_ember_particles.amount = 36
	_ember_particles.lifetime = 3.2
	_ember_particles.preprocess = 1.0
	_ember_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_ember_particles.emission_box_extents = Vector3(18.0, 4.0, 24.0)
	_ember_particles.direction = Vector3(0.0, 1.0, 0.0)
	_ember_particles.spread = 35.0
	_ember_particles.initial_velocity_min = 0.8
	_ember_particles.initial_velocity_max = 2.2
	_ember_particles.gravity = Vector3(0.0, 0.35, 0.0)
	_ember_particles.tangential_accel_min = -0.8
	_ember_particles.tangential_accel_max = 0.8
	_ember_particles.scale_amount_min = 0.55
	_ember_particles.scale_amount_max = 1.20
	_ember_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ember_particles.scale_amount_curve = _cached_ember_curve
	_ember_particles.color_ramp = _cached_ember_grad
	_ember_particles.mesh = _cached_ember_mesh
	dynamic_holder.add_child(_ember_particles)


static var _cached_snow_mesh: SphereMesh = null


func _spawn_snowfall() -> void:
	# Gentle round snowfall particles for Frostbite Circuit
	_snow_particles = CPUParticles3D.new()
	_snow_particles.amount = 48
	_snow_particles.lifetime = 3.6
	_snow_particles.preprocess = 2.0
	_snow_particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	_snow_particles.emission_box_extents = Vector3(18.0, 6.0, 24.0)
	_snow_particles.direction = Vector3(0.15, -1.0, 0.05)
	_snow_particles.spread = 22.0
	_snow_particles.initial_velocity_min = 2.0
	_snow_particles.initial_velocity_max = 4.2
	_snow_particles.gravity = Vector3(0.0, -0.6, 0.0)
	_snow_particles.scale_amount_min = 0.55
	_snow_particles.scale_amount_max = 1.25
	_snow_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	if _cached_snow_mesh == null:
		var snow_mat := StandardMaterial3D.new()
		snow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		snow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		snow_mat.albedo_color = Color(0.95, 0.98, 1.0, 0.85)
		_cached_snow_mesh = SphereMesh.new()
		_cached_snow_mesh.radius = 0.10
		_cached_snow_mesh.height = 0.20
		_cached_snow_mesh.radial_segments = 6
		_cached_snow_mesh.rings = 4
		_cached_snow_mesh.material = snow_mat
	_snow_particles.mesh = _cached_snow_mesh
	dynamic_holder.add_child(_snow_particles)


func _build_track_from_data() -> void:
	_apply_track_atmosphere()

	# Load road & environment GLBs
	var road_path := str(_track_meta.get("road_glb", ""))
	if road_path != "" and ResourceLoader.exists(road_path):
		var road_scn := load(road_path) as PackedScene
		if road_scn:
			var road_inst := road_scn.instantiate()
			track_holder.add_child(road_inst)
			_configure_road_collisions(road_inst)
			if _track_id in ["forest", "mountain", "volcano", "beach", "freezer", "neon", "kitchen"]:
				# Hide plain colored toy barrier walls; replaced with themed fences / guardrails / boardwalks / neon barriers / painted curbs
				TrackEnvironmentBuilder.hide_road_rail_visuals(road_inst)
			var road_mesh := road_inst.find_child("TrackRoad*", true, false) as MeshInstance3D
			if road_mesh:
				road_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				var road_tex_path := str(_track_meta.get("road_tex", "res://assets/textures/track_surface.jpg"))
				var road_mat := StandardMaterial3D.new()
				var rtex: Texture2D = null
				if ResourceLoader.exists(road_tex_path):
					var res_tex := ResourceLoader.load(road_tex_path)
					if res_tex is Texture2D:
						rtex = res_tex as Texture2D
				if rtex == null:
					var abs_road_path := ProjectSettings.globalize_path(road_tex_path)
					if FileAccess.file_exists(abs_road_path):
						var rimg := Image.load_from_file(abs_road_path)
						if rimg != null and not rimg.is_empty():
							rimg.generate_mipmaps()
							rtex = ImageTexture.create_from_image(rimg)
				if rtex == null and ResourceLoader.exists("res://assets/textures/track_surface.jpg"):
					rtex = ResourceLoader.load("res://assets/textures/track_surface.jpg") as Texture2D
				if rtex != null:
					road_mat.albedo_texture = rtex
				if _track_id == "kitchen":
					# Hand-painted matte ceramic tile road texture with edge-aligned curbs and square tile ratio
					road_mat.albedo_color = Color.WHITE
					road_mat.metallic = 0.0
					road_mat.roughness = 0.88
					road_mat.clearcoat_enabled = false
					road_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					road_mat.uv1_scale = Vector3(1.0, 1.25, 1.0)
				elif _track_id == "mountain":
					road_mat.albedo_color = Color(0.78, 0.80, 0.84)
					road_mat.roughness = 0.36
					road_mat.roughness_texture = PBR.get_wet_puddle_roughness()
					road_mat.clearcoat_enabled = true
					road_mat.clearcoat = 0.45
					road_mat.normal_enabled = true
					road_mat.normal_texture = PBR.get_asphalt_normal(2.2)
					road_mat.normal_scale = 0.65
				elif _track_id == "neon":
					# Wet reflective midnight city asphalt matching ref_neon.jpg!
					road_mat.albedo_color = Color(0.50, 0.54, 0.63)
					road_mat.roughness = 0.13
					road_mat.roughness_texture = PBR.get_wet_puddle_roughness()
					road_mat.metallic = 0.30
					road_mat.clearcoat_enabled = true
					road_mat.clearcoat = 0.98
					road_mat.clearcoat_roughness = 0.03
					road_mat.normal_enabled = true
					road_mat.normal_texture = PBR.get_asphalt_normal(1.8)
					road_mat.normal_scale = 0.45
				elif _track_id == "freezer":
					road_mat.albedo_color = Color(0.84, 0.88, 0.94)
					road_mat.roughness = 0.20
					road_mat.roughness_texture = PBR.get_wet_puddle_roughness()
					road_mat.clearcoat_enabled = true
					road_mat.clearcoat = 0.62
					road_mat.clearcoat_roughness = 0.08
					road_mat.normal_enabled = true
					road_mat.normal_texture = PBR.get_snow_sparkle_normal()
					road_mat.normal_scale = 0.55
				elif _track_id == "beach":
					road_mat.albedo_color = Color(0.92, 0.86, 0.76)
					road_mat.roughness = 0.42
					road_mat.roughness_texture = PBR.get_wet_puddle_roughness()
					road_mat.clearcoat_enabled = true
					road_mat.clearcoat = 0.28
					road_mat.normal_enabled = true
					road_mat.normal_texture = PBR.get_sand_ripple_normal()
					road_mat.normal_scale = 0.55
				elif _track_id == "volcano":
					road_mat.albedo_color = Color(0.52, 0.46, 0.46)
					road_mat.roughness = 0.26
					road_mat.roughness_texture = PBR.get_wet_puddle_roughness()
					road_mat.metallic = 0.12
					road_mat.clearcoat_enabled = true
					road_mat.clearcoat = 0.68
					road_mat.clearcoat_roughness = 0.07
					road_mat.normal_enabled = true
					road_mat.normal_texture = PBR.get_asphalt_normal(2.5)
					road_mat.normal_scale = 0.78
				else:
					road_mat.albedo_color = Color(0.74, 0.72, 0.68)
					road_mat.roughness = 0.34
					road_mat.roughness_texture = PBR.get_wet_puddle_roughness()
					road_mat.clearcoat_enabled = true
					road_mat.clearcoat = 0.42
					road_mat.normal_enabled = true
					road_mat.normal_texture = PBR.get_asphalt_normal(2.2)
					road_mat.normal_scale = 0.65
				if rtex != null and _track_id != "kitchen" and not OS.has_feature("web"):
					var ao_tex: Texture2D = PBR.get_ao_from_texture(rtex, "road_" + _track_id, 0.45)
					if ao_tex != null:
						road_mat.ao_enabled = true
						road_mat.ao_texture = ao_tex
						road_mat.ao_light_affect = 0.48
				if OS.has_feature("web"):
					road_mat.clearcoat_enabled = false
					road_mat.normal_enabled = false
					road_mat.normal_texture = null
					road_mat.roughness_texture = null
					road_mat.metallic = 0.08 if _track_id == "neon" else 0.0
				road_mesh.set_surface_override_material(0, road_mat)

	var env_inst: Node = null
	var env_path := str(_track_meta.get("env_glb", ""))
	if env_path != "" and ResourceLoader.exists(env_path):
		var env_scn := ResourceLoader.load(env_path) as PackedScene
		if env_scn:
			env_inst = env_scn.instantiate()
			track_holder.add_child(env_inst)
			if _track_id == "bedroom":
				var rug := env_inst.find_child("PlayRug*", true, false) as MeshInstance3D
				if rug:
					var rug_mat := StandardMaterial3D.new()
					if ResourceLoader.exists("res://assets/textures/bedroom_rug.jpg"):
						var rgt := ResourceLoader.load("res://assets/textures/bedroom_rug.jpg")
						if rgt is Texture2D:
							rug_mat.albedo_texture = rgt
					rug_mat.roughness = 0.85
					rug.set_surface_override_material(0, rug_mat)

	# Load waypoints JSON
	var wp_path := str(_track_meta.get("waypoints", ""))
	var f := FileAccess.open(wp_path, FileAccess.READ)
	if f == null:
		push_error("Missing waypoints file: " + wp_path)
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return
	_waypoints_data = parsed as Dictionary

	# Cache road centerline points for off-track direction guidance, wall recovery, safety barriers & rich roadside environments
	_road_path_pts.clear()
	var raw_pts: Array = _waypoints_data.get("ai_path", [])
	if raw_pts.is_empty():
		for cp_d in _waypoints_data.get("checkpoints", []):
			var p: Array = cp_d["pos"]
			_road_path_pts.append(Vector3(float(p[0]), float(p[1]), float(p[2])))
	else:
		for p in raw_pts:
			_road_path_pts.append(Vector3(float(p[0]), float(p[1]), float(p[2])))

	if car and car.has_method("set_road_centerline"):
		car.set_road_centerline(_road_path_pts)

	var sc_data := TrackEnvironmentBuilder.build_track_shortcuts(track_holder, _track_id, _road_path_pts, _waypoints_data.get("checkpoints", []))
	_shortcut_pts.clear()
	for sp in sc_data.get("shortcut_pts", []):
		_shortcut_pts.append(sp)
	_shortcut_paths = sc_data.get("shortcut_paths", [])
	if car and car.has_method("set_shortcut_paths"):
		car.set_shortcut_paths(_shortcut_paths)
	_build_tall_barrier_walls(sc_data.get("skip_segs", {}))
	match _track_id:
		"forest":
			TrackEnvironmentBuilder.build_forest_environment(track_holder, env_inst, _road_path_pts)
		"mountain":
			TrackEnvironmentBuilder.build_mountain_environment(track_holder, env_inst, _road_path_pts)
		"volcano":
			TrackEnvironmentBuilder.build_volcano_environment(track_holder, env_inst, _road_path_pts)
		"beach":
			TrackEnvironmentBuilder.build_beach_environment(track_holder, env_inst, _road_path_pts)
		"freezer":
			TrackEnvironmentBuilder.build_freezer_environment(track_holder, env_inst, _road_path_pts)
		"neon":
			TrackEnvironmentBuilder.build_neon_environment(track_holder, env_inst, _road_path_pts)
		"kitchen":
			KitchenPop.populate_kitchen(track_holder, env_inst, _road_path_pts)
		_:
			_build_themed_backdrop()

	# Phase-2 per-track detail props (visual only, no collision)
	TrackDetailPass.apply(track_holder, _track_id, _road_path_pts)

	# Attach lightweight animated world-life details for all tracks
	var ambient_life := TrackAmbientLife.new()
	ambient_life.name = "TrackAmbientLife"
	track_holder.add_child(ambient_life)
	ambient_life.setup(_track_id, _road_path_pts, car)

	# Position Player Car at spawn
	var sp: Dictionary = _waypoints_data.get("spawn", {})
	if not sp.is_empty():
		var xf := _wp_to_xform(sp, 0.58, 0.0)
		car.global_transform = xf
		_respawn_pos = xf.origin
		_respawn_basis = xf.basis
		chase_cam.snap_to_target()

	# Spawn Checkpoints
	var cps: Array = _waypoints_data.get("checkpoints", [])
	_total_checkpoints = cps.size()
	for i in range(cps.size()):
		var cp := SCENE_CHECKPOINT.instantiate()
		cp.transform = _wp_to_xform(cps[i], 0.0, 0.0)
		cp.checkpoint_index = i
		cp.is_finish_line = (i == 0)
		cp.track_theme = _track_id
		cp.checkpoint_reached.connect(_on_checkpoint_reached)
		if i == 0 and cp.has_signal("ai_checkpoint_reached"):
			cp.ai_checkpoint_reached.connect(_on_ai_checkpoint_reached)
		track_holder.add_child(cp)

	# Spawn linked shortcut checkpoint timing gates for shortcuts spanning 1 intermediate checkpoint
	for ec in sc_data.get("extra_checkpoints", []):
		if not (ec is Dictionary):
			continue
		var cp_sc := SCENE_CHECKPOINT.instantiate()
		var ep: Vector3 = ec["pos"]
		var ef: Vector3 = ec["fwd"]
		var er: Vector3 = ec["right"]
		var ebasis := Basis(er, Vector3.UP, -ef).orthonormalized().scaled_local(Vector3(0.74, 0.85, 0.85))
		cp_sc.transform = Transform3D(ebasis, ep)
		cp_sc.checkpoint_index = int(ec["idx"])
		cp_sc.is_finish_line = false
		cp_sc.track_theme = _track_id
		cp_sc.checkpoint_reached.connect(_on_checkpoint_reached)
		track_holder.add_child(cp_sc)

	# Spawn Boost Pads (flat chevron pads snapped flush onto asphalt via physics raycast on frame 1)
	_pending_road_snaps.clear()
	_snaps_done = false
	for bp_d in _waypoints_data.get("boost_pads", []):
		var bp := SCENE_BOOST_PAD.instantiate()
		var xf := _wp_to_xform(bp_d, 0.015, 0.0)
		bp.transform = xf
		bp.track_theme = _track_id
		track_holder.add_child(bp)
		_pending_road_snaps.append({"node": bp, "pos": xf.origin, "fwd": -xf.basis.z, "y_off": 0.014})

	# Spawn Slow Zones (themed hazards snapped flush onto asphalt)
	var szs: Array = _waypoints_data.get("slow_zones", [])
	for i in range(szs.size()):
		var sz := SCENE_SLOW_ZONE.instantiate()
		var sz_off := 2.5 if i % 2 == 0 else -2.5
		var xf := _wp_to_xform(szs[i], 0.012, sz_off)
		if TrackEnvironmentBuilder.min_shortcut_clearance_xz(xf.origin) < 6.2:
			xf = _wp_to_xform(szs[i], 0.012, -sz_off)
		sz.transform = xf
		sz.track_theme = _track_id
		track_holder.add_child(sz)
		_pending_road_snaps.append({"node": sz, "pos": xf.origin, "fwd": -xf.basis.z, "y_off": 0.012})

	# Spawn Moving Obstacles (skip generic swinging pendulums on Frostbite, Neon & Volcano; skip rolling bomb orbs on Volcano!)
	if not (_track_id in ["freezer", "neon", "volcano"]):
		for pt_d in _waypoints_data.get("pendulums", []):
			var pt := SCENE_PENDULUM.instantiate()
			var xf := _wp_to_xform(pt_d, 0.0, 0.0)
			pt.transform = xf
			pt.track_theme = _track_id
			track_holder.add_child(pt)
			_pending_road_snaps.append({"node": pt, "pos": xf.origin, "fwd": -xf.basis.z, "y_off": 0.0, "keep_upright": true})
	if _track_id != "volcano":
		for rb_d in _waypoints_data.get("rolling_balls", []):
			var rb := SCENE_ROLLING_BALL.instantiate()
			var xf := _wp_to_xform(rb_d, 0.0, 0.0)
			rb.transform = xf
			rb.track_theme = _track_id
			track_holder.add_child(rb)
			_pending_road_snaps.append({"node": rb, "pos": xf.origin, "fwd": -xf.basis.z, "y_off": -0.06})

	# Spawn Theme-Matched In-Road Obstacles along the WHOLE track
	var b_cols := [Color(0.96, 0.24, 0.24), Color(0.20, 0.80, 0.36), Color(1.0, 0.80, 0.14), Color(0.22, 0.62, 0.98)]
	var b_i := 0
	if _track_id in ["forest", "mountain", "volcano", "beach", "freezer", "neon"] and _road_path_pts.size() >= 20:
		# Place 13 readable, fair side-lane themed obstacles evenly around the whole lengthened circuit
		var n_pts := _road_path_pts.size()
		var obs_count := 13
		for oi in range(obs_count):
			var idx: int = int(round((float(oi) + 0.65) * float(n_pts) / float(obs_count))) % n_pts
			if idx < 4 or idx > n_pts - 4:
				continue
			var p0 := _road_path_pts[idx]
			var p1 := _road_path_pts[(idx + 1) % n_pts]
			var seg := Vector3(p1.x - p0.x, 0.0, p1.z - p0.z)
			if seg.length_squared() < 0.01:
				continue
			var fwd := seg.normalized()
			var right := fwd.cross(Vector3.UP).normalized()
			var basis := Basis(right, Vector3.UP, -fwd).orthonormalized()
			var side_sign := 1.0 if (oi % 2 == 0) else -1.0
			# Keep shortcut entrances/exits unobstructed by moving obstacles onto the opposite main-road lane if needed
			if TrackEnvironmentBuilder.is_shortcut_gap_at(idx, side_sign) or TrackEnvironmentBuilder.min_shortcut_clearance_xz(p0 + right * (side_sign * 3.15)) < 6.8:
				side_sign = -side_sign
			# Keep wide clear passing lane (>6.5m) while making themed blockers clearly visible & fun to dodge!
			var pos := p0 + right * (side_sign * 3.15) + Vector3.UP * 0.72
			var blk := SCENE_BLOCK.instantiate()
			blk.transform = Transform3D(basis, pos)
			blk.track_theme = _track_id
			blk.obstacle_variant = oi
			track_holder.add_child(blk)
			_pending_road_snaps.append({"node": blk, "pos": pos, "fwd": fwd, "y_off": 0.72})
			b_i += 1
	else:
		for cl in _waypoints_data.get("block_clusters", []):
			for off in [Vector2(-2.2, 0.85), Vector2(2.2, 0.85)]:
				var blk := SCENE_BLOCK.instantiate()
				blk.transform = _wp_to_xform(cl, off.y, off.x)
				blk.block_color = b_cols[b_i % b_cols.size()]
				track_holder.add_child(blk)
				b_i += 1

	# Spawn Mystery Item Crates (rows of 3 across road, snapped flush to asphalt!)
	var crate_spots: Array = _waypoints_data.get("item_crates", [])
	if crate_spots.is_empty():
		crate_spots = _waypoints_data.get("boost_pads", [])
	for cr_d in crate_spots:
		for roff: float in [-2.1, 0.0, 2.1]:
			var cr := SCENE_CRATE.instantiate()
			var xf := _wp_to_xform(cr_d, 0.0, roff)
			cr.transform = xf
			cr.crate_picked.connect(_on_crate_picked)
			track_holder.add_child(cr)
			_pending_road_snaps.append({"node": cr, "pos": xf.origin, "fwd": -xf.basis.z, "y_off": 0.0, "keep_upright": true})

	# Spawn Collectible Gold Coins along the track (snapped onto asphalt)
	var coin_spots: Array = _waypoints_data.get("coins", [])
	if coin_spots.is_empty():
		coin_spots = _waypoints_data.get("checkpoints", [])
	for c_d in coin_spots:
		for roff: float in [-1.8, 0.0, 1.8]:
			var cn := SCENE_COIN.instantiate()
			var xf := _wp_to_xform(c_d, 0.1, roff)
			cn.transform = xf
			cn.coin_collected.connect(_on_coin_collected)
			track_holder.add_child(cn)
			_pending_road_snaps.append({"node": cn, "pos": xf.origin, "fwd": -xf.basis.z, "y_off": 0.12, "keep_upright": true})

	# Spawn AI Cars (skipped in Time Trial, where we spawn the Saved Ghost instead!)
	if GameState.game_mode == "time_trial":
		_setup_time_trial_ghost()
	else:
		var ai_pts: Array[Vector3] = _road_path_pts.duplicate()
		var raw_ai: Array = _waypoints_data.get("ai_path", [])

		var is_coop := (GameState.game_mode == "race_coop" or GameState.game_mode == "race_2v2")
		var rival_ids: Array[String] = ["spring_bean", "comet_mini", "mud_hopper"]
		var rival_offsets: Array[float] = [-1.8, 1.8, 0.0]
		var rival_speeds: Array[float] = [19.4, 20.4, 21.6]
		var rival_teams: Array[int] = [0 if is_coop else 1, 1, 1]
		var start_wp_base := 1 if raw_ai.is_empty() else 3
		for i in range(3):
			var ai := SCENE_AI_CAR.instantiate()
			track_holder.add_child(ai)
			var start_xf := _wp_to_xform(sp, 0.25, rival_offsets[i])
			start_xf.origin += (-start_xf.basis.z) * (4.0 + float(i) * 3.2)
			ai.global_transform = start_xf
			ai.setup_racer(rival_ids[i], ai_pts, start_wp_base, rival_offsets[i], rival_speeds[i], rival_teams[i])
			if ai.has_signal("finished_race"):
				ai.finished_race.connect(_on_ai_finished_race)
			_ai_cars.append(ai)


func _wp_to_xform(d: Dictionary, y_off: float, r_off: float) -> Transform3D:
	var r: Array = d["right"]
	var u: Array = d["up"]
	var f: Array = d["fwd"]
	var p: Array = d["pos"]
	var rv := Vector3(float(r[0]), float(r[1]), float(r[2])).normalized()
	var uv := Vector3(float(u[0]), float(u[1]), float(u[2])).normalized()
	var fv := Vector3(float(f[0]), float(f[1]), float(f[2])).normalized()
	var pos := Vector3(float(p[0]), float(p[1]), float(p[2])) + uv * y_off + rv * r_off
	return Transform3D(Basis(rv, uv, -fv).orthonormalized(), pos)


func _configure_road_collisions(road_inst: Node) -> void:
	var rail_phys := PhysicsMaterial.new()
	rail_phys.friction = 0.0
	rail_phys.bounce = 0.14
	for child in road_inst.find_children("*", "StaticBody3D", true, false):
		var sb := child as StaticBody3D
		if sb == null:
			continue
		var pname: String = String(sb.get_parent().name) if sb.get_parent() else ""
		if sb.name.begins_with("TrackRails") or pname.begins_with("TrackRails"):
			if _track_id == "bedroom":
				# Bedroom uses TrackRails from its GLB as boundary rails (no generated TallSafetyBarriers)
				sb.collision_layer = 2
				sb.collision_mask = 0
				sb.physics_material_override = rail_phys
			else:
				# Generated TallSafetyBarriers handle layer-2 walls with open shortcut junctions; disable legacy GLB TrackRails wall
				sb.collision_layer = 0
				sb.collision_mask = 0
				for cs in sb.find_children("*", "CollisionShape3D", true, false):
					if cs is CollisionShape3D:
						(cs as CollisionShape3D).disabled = true
		else:
			sb.collision_layer = 1
			sb.collision_mask = 0


func _build_tall_barrier_walls(skip_segs: Dictionary = {}) -> void:
	if _road_path_pts.size() < 12:
		return
	var wall_body := StaticBody3D.new()
	wall_body.name = "TallSafetyBarriers"
	wall_body.collision_layer = 2
	wall_body.collision_mask = 0
	var wall_phys := PhysicsMaterial.new()
	wall_phys.friction = 0.0
	wall_phys.bounce = 0.16
	wall_body.physics_material_override = wall_phys
	track_holder.add_child(wall_body)

	var n := _road_path_pts.size()
	var half_width := 6.30
	var wall_thickness := 0.45
	var wall_height := 6.5

	for i in range(n):
		var p0 := _road_path_pts[i]
		var p1 := _road_path_pts[(i + 1) % n]
		var seg := p1 - p0
		var horiz_seg := Vector3(seg.x, 0.0, seg.z)
		var seg_len := horiz_seg.length()
		if seg_len < 0.25:
			continue
		var fwd := horiz_seg / seg_len
		var right := fwd.cross(Vector3.UP).normalized()
		var mid := (p0 + p1) * 0.5
		var basis := Basis(right, Vector3.UP, -fwd).orthonormalized()
		var box_len := seg_len + 0.85

		for side: float in [-1.0, 1.0]:
			var s_int := 1 if side >= 0.0 else -1
			if skip_segs.has("%d_%d" % [i, s_int]):
				continue
			var cs := CollisionShape3D.new()
			var box := BoxShape3D.new()
			box.size = Vector3(wall_thickness, wall_height, box_len)
			cs.shape = box
			var offset: Vector3 = right * (side * (half_width + wall_thickness * 0.5)) + Vector3.UP * (wall_height * 0.5 - 0.85)
			cs.transform = Transform3D(basis, mid + offset)
			wall_body.add_child(cs)


func _build_themed_backdrop() -> void:
	var backdrop := Node3D.new()
	backdrop.name = "ThemedBackdrop"
	track_holder.add_child(backdrop)
	var center := Vector3(40.0, 0.0, 0.0)

	match _track_id:
		"volcano":
			# Enclosed dark volcanic cavern dome ceiling & outer rock wall so no black void is ever visible
			var dome := MeshInstance3D.new()
			var sp := SphereMesh.new()
			sp.radius = 225.0
			sp.height = 190.0
			sp.radial_segments = 24
			sp.rings = 14
			sp.flip_faces = true
			dome.mesh = sp
			dome.position = center + Vector3(0.0, 12.0, 0.0)
			dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var dome_mat := StandardMaterial3D.new()
			dome_mat.albedo_color = Color(0.14, 0.075, 0.08)
			dome_mat.roughness = 0.94
			dome_mat.emission_enabled = true
			dome_mat.emission = Color(0.32, 0.075, 0.024)
			dome_mat.emission_energy_multiplier = 0.45
			dome.material_override = dome_mat
			backdrop.add_child(dome)

			# Outer jagged dark basalt cavern cliff ring rising directly out of the lava lake
			var cliff_mat := StandardMaterial3D.new()
			cliff_mat.albedo_color = Color(0.17, 0.10, 0.11)
			cliff_mat.roughness = 0.90
			cliff_mat.emission_enabled = true
			cliff_mat.emission = Color(0.28, 0.065, 0.018)
			cliff_mat.emission_energy_multiplier = 0.34
			for i in range(28):
				var ang := (float(i) / 28.0) * TAU
				var dist := 148.0 + (18.0 if i % 2 == 0 else -10.0)
				var h := 92.0 + float((i * 19) % 45)
				var r := 28.0 + float((i * 11) % 16)
				var col := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = r * 0.55
				cm.bottom_radius = r
				cm.height = h
				cm.radial_segments = 7
				col.mesh = cm
				col.material_override = cliff_mat
				col.position = center + Vector3(cos(ang) * dist, h * 0.5 - 3.0, sin(ang) * dist)
				col.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				backdrop.add_child(col)

			# Warm fiery orange-red ember underglow lights spaced around the lava cavern (desktop only on WebGL2)
			if not OS.has_feature("web"):
				var glow_spots := [
					Vector3(0.0, 12.0, -45.0),
					Vector3(96.0, 20.0, -35.0),
					Vector3(82.0, 16.0, 58.0),
					Vector3(-8.0, 11.0, 38.0),
				]
				for gp in glow_spots:
					var ol := OmniLight3D.new()
					ol.position = gp
					ol.light_color = Color(1.0, 0.40, 0.10)
					ol.light_energy = 1.35
					ol.omni_range = 80.0
					ol.omni_attenuation = 1.15
					ol.shadow_enabled = false
					backdrop.add_child(ol)

		"forest":
			# Extended lush grass ground skirt so no grey void appears at horizon
			var skirt := MeshInstance3D.new()
			var disc := CylinderMesh.new()
			disc.top_radius = 340.0
			disc.bottom_radius = 340.0
			disc.height = 1.0
			disc.radial_segments = 24
			skirt.mesh = disc
			skirt.position = center + Vector3(0.0, 1.3, 0.0)
			skirt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var skirt_mat := StandardMaterial3D.new()
			skirt_mat.albedo_color = Color(0.16, 0.44, 0.15)
			skirt_mat.roughness = 0.92
			skirt.material_override = skirt_mat
			backdrop.add_child(skirt)

			# 360-degree layered distant emerald hills and pine silhouettes
			var hill_mat_near := StandardMaterial3D.new()
			hill_mat_near.albedo_color = Color(0.14, 0.42, 0.16)
			hill_mat_near.roughness = 0.92
			var hill_mat_far := StandardMaterial3D.new()
			hill_mat_far.albedo_color = Color(0.16, 0.36, 0.24)
			hill_mat_far.roughness = 0.95
			var pine_far_mat := StandardMaterial3D.new()
			pine_far_mat.albedo_color = Color(0.09, 0.30, 0.14)
			pine_far_mat.roughness = 0.90

			for i in range(26):
				var ang := (float(i) / 26.0) * TAU
				var dist := 175.0 + float((i * 17) % 35)
				var h := 26.0 + float((i * 13) % 24)
				var r := 36.0 + float((i * 11) % 20)
				var hill := MeshInstance3D.new()
				var hm := SphereMesh.new()
				hm.radius = r
				hm.height = h * 1.4
				hm.radial_segments = 10
				hm.rings = 6
				hill.mesh = hm
				hill.material_override = hill_mat_near if i % 2 == 0 else hill_mat_far
				hill.position = center + Vector3(cos(ang) * dist, h * 0.25, sin(ang) * dist)
				hill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				backdrop.add_child(hill)

			for i in range(36):
				var ang := (float(i) / 36.0) * TAU + 0.08
				var dist := 148.0 + float((i * 23) % 28)
				var h := 24.0 + float((i * 7) % 18)
				var pine := MeshInstance3D.new()
				var pm := CylinderMesh.new()
				pm.top_radius = 0.2
				pm.bottom_radius = 6.5 + float(i % 4) * 1.2
				pm.height = h
				pm.radial_segments = 6
				pine.mesh = pm
				pine.material_override = pine_far_mat
				pine.position = center + Vector3(cos(ang) * dist, h * 0.5 + 1.5, sin(ang) * dist)
				pine.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				backdrop.add_child(pine)

			_spawn_sky_clouds(backdrop, center, 68.0, 16)

		"mountain":
			# Extended alpine valley floor so no pale-blue void appears beside the road
			var valley := MeshInstance3D.new()
			var disc := CylinderMesh.new()
			disc.top_radius = 350.0
			disc.bottom_radius = 350.0
			disc.height = 1.0
			disc.radial_segments = 24
			valley.mesh = disc
			valley.position = center + Vector3(0.0, 1.5, 0.0)
			valley.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var val_mat := StandardMaterial3D.new()
			val_mat.albedo_color = Color(0.28, 0.34, 0.34)
			val_mat.roughness = 0.92
			valley.material_override = val_mat
			backdrop.add_child(valley)

			# 360-degree towering snow-capped alpine mountain ring
			var rock_mat_1 := StandardMaterial3D.new()
			rock_mat_1.albedo_color = Color(0.38, 0.43, 0.50)
			rock_mat_1.roughness = 0.88
			var rock_mat_2 := StandardMaterial3D.new()
			rock_mat_2.albedo_color = Color(0.44, 0.50, 0.58)
			rock_mat_2.roughness = 0.90
			var snow_mat := StandardMaterial3D.new()
			snow_mat.albedo_color = Color(0.92, 0.96, 1.0)
			snow_mat.roughness = 0.72

			for i in range(28):
				var ang := (float(i) / 28.0) * TAU
				var outer := (i % 2 == 1)
				var dist := (220.0 if outer else 162.0) + float((i * 13) % 24)
				var h := (95.0 if outer else 62.0) + float((i * 19) % 42)
				var r := (44.0 if outer else 34.0) + float((i * 7) % 16)

				var peak := MeshInstance3D.new()
				var pm := CylinderMesh.new()
				pm.top_radius = 1.2
				pm.bottom_radius = r
				pm.height = h
				pm.radial_segments = 6
				peak.mesh = pm
				peak.material_override = rock_mat_2 if outer else rock_mat_1
				peak.position = center + Vector3(cos(ang) * dist, h * 0.5 - 2.0, sin(ang) * dist)
				peak.rotation.y = float(i) * 0.7
				peak.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				backdrop.add_child(peak)

				# Crisp snow cap on upper 38% of each alpine peak
				var cap := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 1.0
				cm.bottom_radius = r * 0.40
				cm.height = h * 0.38
				cm.radial_segments = 6
				cap.mesh = cm
				cap.material_override = snow_mat
				cap.position = center + Vector3(cos(ang) * dist, h * 0.81 - 1.5, sin(ang) * dist)
				cap.rotation.y = float(i) * 0.7
				cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				backdrop.add_child(cap)

			_spawn_sky_clouds(backdrop, center, 92.0, 16)


func _spawn_sky_clouds(parent: Node3D, center: Vector3, base_y: float, count: int) -> void:
	var cloud_mat := StandardMaterial3D.new()
	cloud_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloud_mat.albedo_color = Color(0.96, 0.98, 1.0)
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 1.05
	sm.radial_segments = 8
	sm.rings = 5
	var xforms: Array[Transform3D] = []
	for i in range(count):
		var ang := (float(i) / float(count)) * TAU + 0.12
		var dist := 115.0 + float((i * 37) % 95)
		var cy := base_y + float((i * 11) % 26)
		var cpos := center + Vector3(cos(ang) * dist, cy, sin(ang) * dist)
		var basis := Basis(Vector3.UP, ang)
		for p_idx in range(3):
			var rad := (11.0 if p_idx == 1 else 7.8) + float(i % 4) * 1.4
			var off := basis * Vector3((float(p_idx) - 1.0) * (rad * 0.95), 1.6 if p_idx == 1 else 0.0, 0.0)
			xforms.append(Transform3D(basis.scaled_local(Vector3.ONE * rad), cpos + off))
	TrackEnvironmentBuilder._add_multimesh(parent, sm, cloud_mat, xforms, false)


func _physics_process(_delta: float) -> void:
	if not _snaps_done and not _pending_road_snaps.is_empty():
		_snaps_done = true
		var space := get_world_3d().direct_space_state
		if space:
			for item in _pending_road_snaps:
				var node := item["node"] as Node3D
				if node == null or not is_instance_valid(node):
					continue
				var base_pos: Vector3 = item["pos"]
				var wp_fwd: Vector3 = item["fwd"]
				var y_off: float = float(item["y_off"])
				var keep_upright: bool = bool(item.get("keep_upright", false))
				var exclude_rids: Array[RID] = []
				if node is CollisionObject3D:
					exclude_rids.append((node as CollisionObject3D).get_rid())
				var hit := _raycast_road(space, base_pos, exclude_rids)
				# Fallback: if a waypoint was slightly off-road, pull it onto the nearest road centerline!
				if hit.is_empty() and not _road_path_pts.is_empty():
					var nearest := _find_nearest_road_pt(base_pos)
					hit = _raycast_road(space, nearest, exclude_rids)
				if not hit.is_empty():
					var hit_pos: Vector3 = hit["position"]
					var hit_n: Vector3 = (hit["normal"] as Vector3).normalized()
					if hit_n.y > 0.60:
						var snapped_xf: Transform3D
						if keep_upright:
							var flat_fwd := Vector3(wp_fwd.x, 0.0, wp_fwd.z)
							if flat_fwd.length_squared() < 0.001:
								flat_fwd = Vector3.FORWARD
							flat_fwd = flat_fwd.normalized()
							var flat_right := flat_fwd.cross(Vector3.UP).normalized()
							snapped_xf = Transform3D(Basis(flat_right, Vector3.UP, -flat_fwd).orthonormalized(), hit_pos + Vector3.UP * y_off)
						else:
							var road_fwd := (wp_fwd - hit_n * wp_fwd.dot(hit_n))
							if road_fwd.length_squared() < 0.001:
								road_fwd = Vector3.FORWARD
							road_fwd = road_fwd.normalized()
							var road_right := road_fwd.cross(hit_n).normalized()
							var road_up := road_right.cross(road_fwd).normalized()
							snapped_xf = Transform3D(Basis(road_right, road_up, -road_fwd).orthonormalized(), hit_pos + road_up * y_off)
						node.global_transform = snapped_xf
						if node.has_method("set_home_transform"):
							node.set_home_transform(snapped_xf)
		_pending_road_snaps.clear()


func _raycast_road(space: PhysicsDirectSpaceState3D, pos: Vector3, exclude: Array[RID] = []) -> Dictionary:
	var q := PhysicsRayQueryParameters3D.create(pos + Vector3.UP * 4.5, pos - Vector3.UP * 6.0, 1)
	q.collide_with_areas = false
	q.collide_with_bodies = true
	if not exclude.is_empty():
		q.exclude = exclude
	return space.intersect_ray(q)


func _find_nearest_road_pt(pos: Vector3) -> Vector3:
	var best_pt := _road_path_pts[0]
	var best_d2 := 9999999.0
	for p in _road_path_pts:
		var dx := pos.x - p.x
		var dz := pos.z - p.z
		var d2 := dx * dx + dz * dz
		if d2 < best_d2:
			best_d2 = d2
			best_pt = p
	return best_pt


func _connect_signals() -> void:
	car.drift_state_changed.connect(func(d, r, t): hud.update_drift_gauge(d, r, t))
	car.hyper_state_changed.connect(func(r, h): hud.update_hyper_gauge(r, h))
	car.boost_triggered.connect(_on_car_boost)
	car.landing_boost_triggered.connect(func(): hud.show_toast("CLEAN LANDING! +BOOST", Color(1.0, 0.88, 0.20)))
	car.fell_off_track.connect(_on_respawn_requested)
	car.ability_used.connect(func(n): hud.show_toast(n, Color(0.45, 1.0, 0.68)))

	hud.pause_requested.connect(_on_pause_requested)
	hud.respawn_requested.connect(_on_respawn_requested)
	hud.powerup_pressed.connect(_on_powerup_pressed)
	hud.ability_pressed.connect(_on_ability_pressed)
	hud.look_back_changed.connect(func(active: bool): _hud_looking_back = active)
	hud.bind_car(car)

	pause_menu.resume_requested.connect(_on_resume_requested)
	pause_menu.restart_requested.connect(_on_restart_requested)
	pause_menu.menu_requested.connect(_on_menu_requested)


func _start_countdown() -> void:
	Engine.time_scale = 1.0
	car.controls_enabled = false
	_race_active = false
	_race_finished = false
	_finish_sequence_active = false
	_player_crossed_finish = false
	_finish_order.clear()
	_finished_ids.clear()
	for ai in _ai_cars:
		ai.race_active = false

	for s in ["3", "2", "1"]:
		if not is_inside_tree():
			return
		hud.show_banner(s, Color(1.0, 0.86, 0.22), 0.72)
		AudioManager.play_sfx("countdown", 1.0, -4.0)
		await get_tree().create_timer(0.72).timeout

	if not is_inside_tree():
		return
	hud.show_banner("GO!", Color(0.28, 0.96, 0.44), 0.95)
	AudioManager.play_sfx("go", 1.0, -3.0)
	car.controls_enabled = true
	_race_active = true
	for ai in _ai_cars:
		ai.race_active = true


func _setup_time_trial_ghost() -> void:
	_ghost_playback = GameState.get_ghost_recording(_track_id)
	if _ghost_playback.is_empty():
		return
	var body_scn := load("res://assets/models/toy_car_body.glb") as PackedScene
	if body_scn == null:
		return
	_ghost_node = body_scn.instantiate() as Node3D
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.24, 0.92, 1.0, 0.42)
	gmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gmat.emission_enabled = true
	gmat.emission = Color(0.20, 0.88, 1.0)
	gmat.emission_energy_multiplier = 0.7
	for m in CarVisuals._all_mesh_children(_ghost_node):
		m.set_surface_override_material(0, gmat)
	dynamic_holder.add_child(_ghost_node)


var _hud_timer_accum: float = 0.0
var _pos_update_accum: float = 0.0
var _last_player_wp_idx: int = 0


func _find_nearest_road_idx(cp_pos: Vector3) -> int:
	var n := _road_path_pts.size()
	if n == 0:
		return 0
	var best_idx := _last_player_wp_idx % n
	var bp := _road_path_pts[best_idx]
	var dx0 := cp_pos.x - bp.x
	var dz0 := cp_pos.z - bp.z
	var best_d2 := dx0 * dx0 + dz0 * dz0
	for off in range(-10, 11):
		var idx := (best_idx + off + n) % n
		var p := _road_path_pts[idx]
		var dx := cp_pos.x - p.x
		var dz := cp_pos.z - p.z
		var d2 := dx * dx + dz * dz
		if d2 < best_d2:
			best_d2 = d2
			best_idx = idx
	if best_d2 > 324.0:
		for i in range(n):
			var p := _road_path_pts[i]
			var dx := cp_pos.x - p.x
			var dz := cp_pos.z - p.z
			var d2 := dx * dx + dz * dz
			if d2 < best_d2:
				best_d2 = d2
				best_idx = i
	_last_player_wp_idx = best_idx
	return best_idx


func _process(delta: float) -> void:
	if chase_cam:
		chase_cam.looking_back = (not _finish_sequence_active) and (_hud_looking_back or Input.is_action_pressed("look_back"))
	if _finish_sequence_active and not _race_finished:
		_race_time += delta
		_process_victory_cutscene()
		if _ember_particles and _cutscene_winner_node and is_instance_valid(_cutscene_winner_node):
			_ember_particles.global_position = _cutscene_winner_node.global_position + Vector3(0.0, 1.5, 0.0)
		if _snow_particles and _cutscene_winner_node and is_instance_valid(_cutscene_winner_node):
			_snow_particles.global_position = _cutscene_winner_node.global_position + Vector3(0.0, 9.0, 0.0)
		return
	if _race_active and not _race_finished:
		_race_time += delta
		_hud_timer_accum += delta
		if _hud_timer_accum >= 0.05:
			_hud_timer_accum = 0.0
			hud.update_timer(_race_time)
		_pos_update_accum += delta
		if _pos_update_accum >= 0.10:
			_pos_update_accum = 0.0
			_update_race_position()

		# Daily Mission: Stay Airborne for 4 Seconds
		if not car.is_grounded:
			_air_mission_accum += delta
			if _air_mission_accum >= 0.5:
				GameState.add_mission_progress("air_time", _air_mission_accum)
				_air_mission_accum = 0.0

		# Co-Op Buddy Slipstream!
		if _slipstream_cd > 0.0:
			_slipstream_cd -= delta
		elif GameState.game_mode == "race_coop" or GameState.game_mode == "race_2v2":
			for ai in _ai_cars:
				if ai.team_id == 0 and car.global_position.distance_squared_to(ai.global_position) < 90.25:
					_slipstream_cd = 4.0
					car.apply_buddy_slipstream()
					ai.apply_buddy_slipstream()
					hud.show_toast("BUDDY SLIPSTREAM! +BOOST", Color(0.24, 0.98, 0.62))
					break

		# Time Trial Ghost recording & playback
		if GameState.game_mode == "time_trial":
			_ghost_sample_timer += delta
			if _ghost_sample_timer >= 0.1:
				_ghost_sample_timer = 0.0
				var p := car.global_position
				_ghost_record.append([snappedf(p.x, 0.05), snappedf(p.y, 0.05), snappedf(p.z, 0.05), snappedf(car.rotation.y, 0.02)])
			if _ghost_node and _ghost_playback.size() > 1:
				var fidx := mini(int(_race_time / 0.1), _ghost_playback.size() - 1)
				var fr: Array = _ghost_playback[fidx]
				if fr.size() >= 4:
					_ghost_node.global_position = _ghost_node.global_position.lerp(Vector3(float(fr[0]), float(fr[1]), float(fr[2])), minf(1.0, delta * 12.0))
					_ghost_node.rotation.y = float(fr[3])

	var kmh := int(round(car.current_speed * 3.6))
	hud.update_speed(kmh, car.boost_timer > 0.0 or car.is_hyper, car.slow_zone_count > 0 or car.emp_slow_timer > 0.0)
	hud.update_ability_cooldown(car.ability_cooldown)
	if _ember_particles and car:
		_ember_particles.global_position = car.global_position + Vector3(0.0, 1.5, 0.0)
	if _snow_particles and car:
		_snow_particles.global_position = car.global_position + Vector3(0.0, 9.0, 0.0)
	_offtrack_timer += delta
	if _offtrack_timer >= 0.1:
		_offtrack_timer = 0.0
		_update_offtrack_guidance()


func _update_offtrack_guidance() -> void:
	if _road_path_pts.size() < 2 or not _race_active or _race_finished:
		if hud.has_method("update_offtrack_guide"):
			hud.update_offtrack_guide(false, "")
		return
	var cp := car.global_position
	var best_idx := _find_nearest_road_idx(cp)
	var nearest := _road_path_pts[best_idx]
	var dx := cp.x - nearest.x
	var dz := cp.z - nearest.z
	var best_dist_sq := dx * dx + dz * dz

	var on_shortcut := false
	for sp in _shortcut_pts:
		var sdx := cp.x - sp.x
		var sdz := cp.z - sp.z
		var sd2 := sdx * sdx + sdz * sdz
		if sd2 < best_dist_sq:
			best_dist_sq = sd2
			if sd2 <= 84.64:
				on_shortcut = true

	var next_pt := _road_path_pts[(best_idx + 2) % _road_path_pts.size()]
	var road_fwd := Vector3(next_pt.x - nearest.x, 0.0, next_pt.z - nearest.z)
	if road_fwd.length_squared() < 0.01:
		return
	road_fwd = road_fwd.normalized()

	var car_fwd := -car.global_transform.basis.z
	car_fwd.y = 0.0
	if car_fwd.length_squared() > 0.01:
		car_fwd = car_fwd.normalized()
	var car_right := car.global_transform.basis.x
	car_right.y = 0.0
	if car_right.length_squared() > 0.01:
		car_right = car_right.normalized()

	if best_dist_sq > 84.64: # 9.2^2
		var to_road := Vector3(nearest.x - cp.x, 0.0, nearest.z - cp.z).normalized()
		var side := car_right.dot(to_road)
		var dir_msg := "◀ ROAD LEFT  (PRESS R TO RESPAWN)" if side < -0.15 else ("ROAD RIGHT ▶  (PRESS R TO RESPAWN)" if side > 0.15 else "▲ ROAD AHEAD  (PRESS R TO RESPAWN)")
		if hud.has_method("update_offtrack_guide"):
			hud.update_offtrack_guide(true, dir_msg)
	elif not on_shortcut and car_fwd.dot(road_fwd) < -0.45 and car.current_speed > 3.5:
		if hud.has_method("update_offtrack_guide"):
			hud.update_offtrack_guide(true, "WRONG WAY — TURN AROUND!")
	else:
		if hud.has_method("update_offtrack_guide"):
			hud.update_offtrack_guide(false, "")


func _compute_player_lap_progress() -> float:
	var completed_cps := (_total_checkpoints - 1) if _next_checkpoint_idx == 0 else maxi(0, _next_checkpoint_idx - 1)
	var base_frac := float(completed_cps) / float(maxi(1, _total_checkpoints))
	if _road_path_pts.size() >= 8 and car:
		var best_idx := _find_nearest_road_idx(car.global_position)
		var wp_frac := float(best_idx) / float(_road_path_pts.size())
		# Guard against wrap-around jump right before start/finish line
		if completed_cps == 0 and wp_frac > 0.75:
			wp_frac = 0.0
		elif completed_cps >= _total_checkpoints - 1 and wp_frac < 0.20:
			wp_frac = 0.99
		return clampf(maxf(base_frac, wp_frac), 0.0, 0.995) * 990.0
	return base_frac * 990.0


func _update_race_position() -> void:
	var player_score := float(_current_lap) * 1000.0 + _compute_player_lap_progress()
	var place := 1
	for ai in _ai_cars:
		if ai.get_progress_score() > player_score:
			place += 1
	hud.update_position(place, _ai_cars.size() + 1)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_game"):
		if get_tree().paused:
			_on_resume_requested()
		else:
			_on_pause_requested()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("respawn") and not get_tree().paused:
		_on_respawn_requested()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("powerup") and not get_tree().paused:
		_on_powerup_pressed()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ability") and not get_tree().paused:
		_on_ability_pressed()
		get_viewport().set_input_as_handled()


func _on_coin_collected(amount: int) -> void:
	_session_coins += amount
	hud.update_coins(_session_coins)


func _on_crate_picked(picker: Node) -> void:
	if picker == car:
		if _held_powerup.is_empty():
			_held_powerup = POWERUP_POOL[randi() % POWERUP_POOL.size()]
			hud.update_powerup(str(_held_powerup["short"]), str(_held_powerup["id"]))
			hud.show_toast("GOT " + str(_held_powerup["name"]) + "!", Color(0.92, 0.56, 1.0))


func _on_powerup_pressed() -> void:
	if not _race_active or _race_finished:
		return
	if _held_powerup.is_empty():
		AudioManager.play_sfx("empty_powerup", 1.0, -4.0)
		hud.show_toast("HIT A ? CRATE!", Color(0.95, 0.65, 1.0))
		return

	var pid := str(_held_powerup["id"])
	var pname := str(_held_powerup["name"])
	_held_powerup = {}
	hud.update_powerup("", "")

	var fwd := -car.global_transform.basis.z
	var fire_backward: bool = (chase_cam != null and bool(chase_cam.get("looking_back"))) or Input.is_action_pressed("look_back") or Input.is_action_pressed("brake")
	var fire_dir := -fwd if fire_backward else fwd
	match pid:
		"toy_rocket":
			var pr := _proj_pool[_proj_idx]
			_proj_idx = (_proj_idx + 1) % _proj_pool.size()
			pr.launch(car.global_position + fire_dir * 2.6 + Vector3.UP * 0.7, fire_dir, car, false, null)
			AudioManager.play_sfx("rocket", 1.0, -3.0)
			if fire_backward:
				pname = "REAR ROCKET"
		"homing_dart":
			var target := _find_nearest_rival(fire_backward)
			var pr := _proj_pool[_proj_idx]
			_proj_idx = (_proj_idx + 1) % _proj_pool.size()
			pr.launch(car.global_position + fire_dir * 2.6 + Vector3.UP * 0.7, fire_dir, car, true, target)
			AudioManager.play_sfx("rocket", 1.25, -3.0)
			if fire_backward:
				pname = "REAR HOMING"
		"slime_slick", "spring_mine":
			var hz := _hazard_pool[_hazard_idx]
			_hazard_idx = (_hazard_idx + 1) % _hazard_pool.size()
			hz.deploy(car.global_position - fwd * 2.6, pid, car)
			AudioManager.play_sfx("splash" if pid == "slime_slick" else "jump", 0.95, -3.0)
		"bubble_shield":
			car.activate_bubble_shield()
		"windup_nitro":
			car.apply_windup_nitro()
		"emp_shockwave":
			_fire_emp_shockwave()

	hud.show_toast(pname + "!", Color(0.32, 0.95, 1.0))


func _find_nearest_rival(rear_only: bool = false) -> Node3D:
	var best: Node3D = null
	var best_dist := 120.0
	var fwd := -car.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() > 0.001:
		fwd = fwd.normalized()
	for ai in _ai_cars:
		var to_ai := ai.global_position - car.global_position
		var d := to_ai.length()
		if d >= best_dist:
			continue
		if rear_only:
			var flat := Vector3(to_ai.x, 0.0, to_ai.z).normalized()
			if fwd.dot(flat) > 0.15:
				continue
		best_dist = d
		best = ai
	return best


func _fire_emp_shockwave() -> void:
	AudioManager.play_sfx("emp", 1.0, -2.0)
	for ai in _ai_cars:
		if car.global_position.distance_to(ai.global_position) < 28.0:
			ai.apply_combat_hit("emp_shockwave", car.global_position)
	if _emp_ring:
		_emp_ring.global_position = car.global_position + Vector3.UP * 0.5
		_emp_ring.scale = Vector3.ONE
		_emp_ring.visible = true
		var tw := create_tween()
		tw.tween_property(_emp_ring, "scale", Vector3(24.0, 2.0, 24.0), 0.45)
		tw.tween_callback(func(): _emp_ring.visible = false)


func _on_ability_pressed() -> void:
	if _race_active and not _race_finished:
		car.trigger_active_ability()


func _on_checkpoint_reached(idx: int, pos: Vector3, basis: Basis) -> void:
	if _race_finished or (not _race_active and not _finish_sequence_active) or _player_crossed_finish:
		return
	if idx == _next_checkpoint_idx:
		_respawn_pos = pos
		_respawn_basis = basis
		if idx == 0:
			if _current_lap >= GameState.total_laps:
				_player_crossed_finish = true
				_record_racer_cross(car, _race_time)
				if not _finish_sequence_active:
					_start_victory_cutscene(car)
			else:
				_current_lap += 1
				_next_checkpoint_idx = 1
				hud.update_lap(_current_lap, GameState.total_laps)
				hud.show_banner("LAP %d / %d" % [_current_lap, GameState.total_laps], Color(0.25, 0.90, 1.0), 1.3)
				AudioManager.play_sfx("checkpoint", 1.15, -3.0)
				if _current_lap == 2 and not _lap2_event_triggered:
					_trigger_lap2_dynamic_event()
		else:
			_next_checkpoint_idx = (idx + 1) % _total_checkpoints
			if not _finish_sequence_active:
				AudioManager.play_sfx("checkpoint", 1.0, -5.0)
				hud.show_toast("CHECKPOINT!", Color(0.35, 0.95, 0.55))


func _trigger_lap2_dynamic_event() -> void:
	_lap2_event_triggered = true
	AudioManager.play_sfx("event", 1.0, -2.0)
	var anchor: Dictionary = _waypoints_data.get("event_anchor", {})
	if anchor.is_empty():
		var cps: Array = _waypoints_data.get("checkpoints", [])
		if cps.size() > 2:
			anchor = cps[2]
	if anchor.is_empty():
		return

	var ev_title := str(_track_meta.get("event_name", "LAP 2 EVENT!"))
	hud.show_toast(ev_title.to_upper(), Color(1.0, 0.48, 0.16), 2.4)

	match _track_id:
		"forest":
			for i in range(3):
				var blk := SCENE_BLOCK.instantiate()
				blk.transform = _wp_to_xform(anchor, 5.5 + float(i) * 1.3, (float(i) - 1.0) * 3.0)
				blk.track_theme = "forest"
				blk.obstacle_variant = i
				dynamic_holder.add_child(blk)
		"mountain":
			for i in range(3):
				var blk := SCENE_BLOCK.instantiate()
				blk.transform = _wp_to_xform(anchor, 7.5 + float(i) * 1.5, (float(i) - 1.0) * 3.0)
				blk.track_theme = "mountain"
				blk.obstacle_variant = i
				dynamic_holder.add_child(blk)
		"beach":
			var sz := SCENE_SLOW_ZONE.instantiate()
			sz.transform = _wp_to_xform(anchor, 0.05, 0.0)
			sz.track_theme = "beach"
			dynamic_holder.add_child(sz)
			for i in range(3):
				var blk := SCENE_BLOCK.instantiate()
				blk.transform = _wp_to_xform(anchor, 4.5 + float(i) * 1.2, (float(i) - 1.0) * 3.0)
				blk.track_theme = "beach"
				blk.obstacle_variant = i
				dynamic_holder.add_child(blk)
		"freezer":
			for i in range(3):
				var blk := SCENE_BLOCK.instantiate()
				blk.transform = _wp_to_xform(anchor, 7.0 + float(i) * 1.5, (float(i) - 1.0) * 2.8)
				blk.track_theme = "freezer"
				blk.obstacle_variant = i
				dynamic_holder.add_child(blk)
		"neon":
			for i in range(3):
				var blk := SCENE_BLOCK.instantiate()
				blk.transform = _wp_to_xform(anchor, 6.0 + float(i) * 1.3, (float(i) - 1.0) * 3.0)
				blk.track_theme = "neon"
				blk.obstacle_variant = i
				dynamic_holder.add_child(blk)
		"volcano":
			for i in range(3):
				var blk := SCENE_BLOCK.instantiate()
				blk.transform = _wp_to_xform(anchor, 0.72, (float(i) - 1.0) * 3.0)
				blk.track_theme = "volcano"
				blk.obstacle_variant = i
				dynamic_holder.add_child(blk)
		_:
			for i in range(3):
				var blk := SCENE_BLOCK.instantiate()
				blk.transform = _wp_to_xform(anchor, 6.5 + float(i) * 1.2, (float(i) - 1.0) * 2.8)
				blk.block_color = Color(1.0, 0.78, 0.14)
				dynamic_holder.add_child(blk)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func _on_ai_checkpoint_reached(idx: int, ai_body: Node3D) -> void:
	if idx != 0 or _race_finished or (not _race_active and not _finish_sequence_active):
		return
	if ai_body == null or not is_instance_valid(ai_body) or not ai_body.has_method("can_cross_finish_lap"):
		return
	if ai_body.can_cross_finish_lap(GameState.total_laps):
		ai_body.has_finished_race = true
		ai_body.current_lap = maxi(int(ai_body.current_lap), GameState.total_laps + 1)
		_on_ai_finished_race(ai_body)


func _on_ai_finished_race(ai_node: Node3D) -> void:
	if _race_finished or (not _race_active and not _finish_sequence_active):
		return
	if ai_node == null or not is_instance_valid(ai_node):
		return
	_record_racer_cross(ai_node, _race_time)
	if not _finish_sequence_active:
		_start_victory_cutscene(ai_node)
	elif ai_node != _cutscene_winner_node:
		ai_node.race_active = false


func _record_racer_cross(racer: Node3D, cross_time: float) -> void:
	if racer == null or not is_instance_valid(racer):
		return
	var rid := racer.get_instance_id()
	if _finished_ids.has(rid):
		return
	_finished_ids[rid] = true
	var is_p := (racer == car)
	var r_name := str(GameState.get_car_data(GameState.selected_car_id).get("name", "Player")) if is_p else str(racer.racer_name)
	var r_car_id := GameState.selected_car_id if is_p else (str(racer.call("get_car_id")) if racer.has_method("get_car_id") else "comet_mini")
	var r_team := 0 if is_p else int(racer.team_id)
	if not is_p:
		racer.finish_time = cross_time
	_finish_order.append({
		"node_id": rid,
		"name": r_name,
		"car_id": r_car_id,
		"is_player": is_p,
		"team_id": r_team,
		"crossed": true,
		"finish_time": cross_time,
		"lap": GameState.total_laps,
		"total_laps": GameState.total_laps,
		"score": float(GameState.total_laps + 1) * 1000.0 + 999.0 - float(_finish_order.size()),
	})


func _start_victory_cutscene(winner_node: Node3D) -> void:
	if _finish_sequence_active or _race_finished:
		return
	_finish_sequence_active = true
	_race_active = false
	_cutscene_winner_node = winner_node
	_cutscene_start_msec = Time.get_ticks_msec()
	_cutscene_phase_updated = false
	car.controls_enabled = false
	AudioManager.stop_vehicle_loops()
	AudioManager.play_sfx("finish_jingle", 1.0, -2.0)
	PillowfortGamepad.clear_controls()

	if winner_node and is_instance_valid(winner_node) and winner_node.has_method("trigger_victory_celebration"):
		winner_node.trigger_victory_celebration()
	for ai in _ai_cars:
		if is_instance_valid(ai) and ai != winner_node and ai.has_method("start_finish_coast"):
			ai.start_finish_coast()

	_spawn_victory_celebration(winner_node)
	if chase_cam and chase_cam.has_method("start_victory_orbit"):
		chase_cam.start_victory_orbit(winner_node)
	if not _finish_order.is_empty():
		hud.show_victory_cutscene(_finish_order[0])
	Engine.time_scale = 0.36


func _spawn_victory_celebration(winner_node: Node3D) -> void:
	if winner_node == null or not is_instance_valid(winner_node):
		return
	if _cutscene_trophy_holder and is_instance_valid(_cutscene_trophy_holder):
		_cutscene_trophy_holder.queue_free()
	if _cutscene_confetti and is_instance_valid(_cutscene_confetti):
		_cutscene_confetti.queue_free()

	_cutscene_trophy_holder = Node3D.new()
	_cutscene_trophy_holder.name = "VictoryTrophyHolder"
	dynamic_holder.add_child(_cutscene_trophy_holder)

	_cutscene_trophy_mesh = Node3D.new()
	_cutscene_trophy_holder.add_child(_cutscene_trophy_mesh)

	var gold_mat := StandardMaterial3D.new()
	gold_mat.albedo_color = Color(1.0, 0.84, 0.16)
	gold_mat.metallic = 0.92
	gold_mat.roughness = 0.16
	gold_mat.emission_enabled = true
	gold_mat.emission = Color(1.0, 0.76, 0.10)
	gold_mat.emission_energy_multiplier = 0.55

	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color(0.10, 0.12, 0.18)
	base_mat.roughness = 0.30
	base_mat.metallic = 0.45

	var gem_mat := StandardMaterial3D.new()
	gem_mat.albedo_color = Color(0.22, 0.96, 1.0)
	gem_mat.emission_enabled = true
	gem_mat.emission = Color(0.22, 0.96, 1.0)
	gem_mat.emission_energy_multiplier = 1.8

	var parts := [
		{"type": "cyl", "r1": 0.42, "r2": 0.48, "h": 0.16, "y": 0.0, "mat": base_mat},
		{"type": "cyl", "r1": 0.14, "r2": 0.24, "h": 0.32, "y": 0.24, "mat": gold_mat},
		{"type": "cyl", "r1": 0.48, "r2": 0.18, "h": 0.50, "y": 0.62, "mat": gold_mat},
		{"type": "torus", "r1": 0.15, "r2": 0.22, "x": -0.44, "y": 0.64, "mat": gold_mat},
		{"type": "torus", "r1": 0.15, "r2": 0.22, "x": 0.44, "y": 0.64, "mat": gold_mat},
		{"type": "star", "r": 0.18, "y": 1.06, "mat": gem_mat},
	]
	for p in parts:
		var mi := MeshInstance3D.new()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.material_override = p["mat"]
		if p["type"] == "cyl":
			var cm := CylinderMesh.new()
			cm.top_radius = p["r1"]
			cm.bottom_radius = p["r2"]
			cm.height = p["h"]
			cm.radial_segments = 14
			mi.mesh = cm
			mi.position = Vector3(0.0, p["y"], 0.0)
		elif p["type"] == "torus":
			var tm := TorusMesh.new()
			tm.inner_radius = p["r1"]
			tm.outer_radius = p["r2"]
			mi.mesh = tm
			mi.position = Vector3(p["x"], p["y"], 0.0)
			mi.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		else:
			var sm := CylinderMesh.new()
			sm.top_radius = 0.01
			sm.bottom_radius = p["r"]
			sm.height = 0.32
			sm.radial_segments = 5
			mi.mesh = sm
			mi.position = Vector3(0.0, p["y"], 0.0)
		_cutscene_trophy_mesh.add_child(mi)

	_cutscene_trophy_holder.scale = Vector3(0.76, 0.76, 0.76)
	_cutscene_trophy_holder.global_position = winner_node.global_position + Vector3.UP * 1.88

	# Confetti fountain erupting around winner car
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.vertex_color_use_as_albedo = true
	cmat.albedo_color = Color.WHITE
	var cmesh := BoxMesh.new()
	cmesh.size = Vector3(0.28, 0.04, 0.16)
	cmesh.material = cmat

	var cgrad := Gradient.new()
	cgrad.set_color(0, Color(1.0, 0.86, 0.14))
	cgrad.add_point(0.25, Color(1.0, 0.24, 0.68))
	cgrad.add_point(0.50, Color(0.18, 0.94, 1.0))
	cgrad.add_point(0.75, Color(0.36, 0.98, 0.42))
	cgrad.set_color(1, Color(1.0, 0.44, 0.16))

	_cutscene_confetti = CPUParticles3D.new()
	_cutscene_confetti.name = "VictoryConfetti"
	_cutscene_confetti.amount = 160
	_cutscene_confetti.lifetime = 2.6
	_cutscene_confetti.preprocess = 0.28
	_cutscene_confetti.explosiveness = 0.25
	_cutscene_confetti.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	_cutscene_confetti.emission_sphere_radius = 1.6
	_cutscene_confetti.direction = Vector3(0.0, 1.0, 0.0)
	_cutscene_confetti.spread = 52.0
	_cutscene_confetti.initial_velocity_min = 6.5
	_cutscene_confetti.initial_velocity_max = 12.0
	_cutscene_confetti.gravity = Vector3(0.0, -7.8, 0.0)
	_cutscene_confetti.angular_velocity_min = -320.0
	_cutscene_confetti.angular_velocity_max = 320.0
	_cutscene_confetti.scale_amount_min = 0.8
	_cutscene_confetti.scale_amount_max = 1.4
	_cutscene_confetti.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cutscene_confetti.color_initial_ramp = cgrad
	_cutscene_confetti.mesh = cmesh
	_cutscene_confetti.emitting = true
	dynamic_holder.add_child(_cutscene_confetti)
	_cutscene_confetti.global_position = winner_node.global_position + Vector3.UP * 1.15


func _process_victory_cutscene() -> void:
	var real_elapsed := float(Time.get_ticks_msec() - _cutscene_start_msec) * 0.001
	if real_elapsed < 1.10:
		Engine.time_scale = 0.36
	elif real_elapsed < 1.85:
		Engine.time_scale = lerpf(0.36, 1.0, (real_elapsed - 1.10) / 0.75)
	else:
		Engine.time_scale = 1.0
		if not _cutscene_phase_updated:
			_cutscene_phase_updated = true
			hud.set_victory_phase_text("STANDINGS NEXT...")

	if _cutscene_winner_node and is_instance_valid(_cutscene_winner_node):
		if _cutscene_trophy_holder and is_instance_valid(_cutscene_trophy_holder):
			_cutscene_trophy_holder.global_position = _cutscene_winner_node.global_position + Vector3.UP * (1.88 + sin(real_elapsed * 4.2) * 0.09)
		if _cutscene_trophy_mesh and is_instance_valid(_cutscene_trophy_mesh):
			_cutscene_trophy_mesh.rotation.y = real_elapsed * 2.1
		if _cutscene_confetti and is_instance_valid(_cutscene_confetti):
			_cutscene_confetti.global_position = _cutscene_winner_node.global_position + Vector3.UP * 1.15

	if real_elapsed >= _cutscene_duration_sec:
		_finalize_race_and_show_results()


func _build_final_standings() -> Array[Dictionary]:
	var standings: Array[Dictionary] = []
	for entry in _finish_order:
		standings.append(entry.duplicate(true))

	var uncrossed: Array[Dictionary] = []
	var pid := car.get_instance_id()
	if not _finished_ids.has(pid):
		var p_score := float(_current_lap) * 1000.0 + _compute_player_lap_progress()
		uncrossed.append({
			"node_id": pid,
			"name": str(GameState.get_car_data(GameState.selected_car_id).get("name", "Player")),
			"car_id": GameState.selected_car_id,
			"is_player": true,
			"team_id": 0,
			"crossed": false,
			"finish_time": _race_time,
			"lap": _current_lap,
			"total_laps": GameState.total_laps,
			"score": p_score,
		})
	for ai in _ai_cars:
		if not is_instance_valid(ai):
			continue
		var aid := ai.get_instance_id()
		if _finished_ids.has(aid):
			continue
		var a_car_id := str(ai.call("get_car_id")) if ai.has_method("get_car_id") else "comet_mini"
		uncrossed.append({
			"node_id": aid,
			"name": str(ai.racer_name),
			"car_id": a_car_id,
			"is_player": false,
			"team_id": int(ai.team_id),
			"crossed": false,
			"finish_time": _race_time,
			"lap": mini(int(ai.current_lap), GameState.total_laps),
			"total_laps": GameState.total_laps,
			"score": float(ai.get_progress_score()),
		})

	uncrossed.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["score"]) > float(b["score"])
	)
	for u in uncrossed:
		standings.append(u)

	var win_time := float(standings[0]["finish_time"]) if not standings.is_empty() else _race_time
	var win_score := float(GameState.total_laps + 1) * 1000.0
	for i in range(standings.size()):
		standings[i]["rank"] = i + 1
		if i == 0:
			standings[i]["gap_sec"] = 0.0
		elif bool(standings[i].get("crossed", false)):
			standings[i]["gap_sec"] = maxf(0.01, float(standings[i]["finish_time"]) - win_time)
		else:
			var sc_diff := maxf(10.0, win_score - float(standings[i]["score"]))
			standings[i]["gap_sec"] = clampf(sc_diff * 0.032, 0.3, 59.9)
	return standings


func _finalize_race_and_show_results() -> void:
	Engine.time_scale = 1.0
	_finish_sequence_active = false
	_race_finished = true
	_race_active = false
	car.controls_enabled = false
	car.celebrating = false
	for ai in _ai_cars:
		if is_instance_valid(ai):
			ai.race_active = false
			ai.celebrating = false
	AudioManager.stop_vehicle_loops()
	PillowfortGamepad.clear_controls()
	hud.hide_victory_cutscene(false)

	var standings := _build_final_standings()
	var place := 1
	var player_time := _race_time
	for entry in standings:
		if bool(entry.get("is_player", false)):
			place = int(entry.get("rank", 1))
			player_time = float(entry.get("finish_time", _race_time))
			break

	var place_rewards: Array[int] = [250, 160, 100, 60]
	var reward: int = place_rewards[clampi(place - 1, 0, 3)]
	var total_earned: int = _session_coins + reward
	GameState.add_coins(total_earned)

	var is_best := false
	if _player_crossed_finish or place == 1:
		is_best = GameState.record_track_time(_track_id, player_time)
		if GameState.game_mode == "time_trial" and (is_best or _ghost_playback.is_empty()):
			GameState.save_ghost_recording(_track_id, _ghost_record)
	if GameState.game_mode == "race_coop" or GameState.game_mode == "race_2v2":
		GameState.add_mission_progress("coop_match", 1.0)
	pause_menu.show_finish_screen(player_time, is_best, place, total_earned, standings)


func _on_respawn_requested() -> void:
	if _race_finished or _finish_sequence_active:
		return
	car.respawn_at(_respawn_pos, _respawn_basis)
	chase_cam.snap_to_target()
	hud.show_toast("RESPAWNED!", Color(1.0, 0.82, 0.24))


func _on_car_boost(boost_type: String) -> void:
	match boost_type:
		"hyper":
			hud.show_banner("HYPER TOY OVERCHARGE!", Color(1.0, 0.88, 0.16), 1.6)
			if chase_cam and chase_cam.has_method("trigger_boost_kick"):
				chase_cam.trigger_boost_kick(1.25)
		"super_drift":
			hud.show_toast("SUPER TURBO!", Color(1.0, 0.58, 0.12))
			if chase_cam and chase_cam.has_method("trigger_boost_kick"):
				chase_cam.trigger_boost_kick(1.15)
		"mini_drift":
			hud.show_toast("MINI TURBO!", Color(0.22, 0.88, 1.0))
			if chase_cam and chase_cam.has_method("trigger_boost_kick"):
				chase_cam.trigger_boost_kick(0.82)
		"pad":
			hud.show_toast("BOOST PAD!", Color(0.28, 1.0, 0.55))
			if chase_cam and chase_cam.has_method("trigger_boost_kick"):
				chase_cam.trigger_boost_kick(0.95)
		"nitro":
			hud.show_toast("WIND-UP NITRO!", Color(1.0, 0.44, 0.18))
			if chase_cam and chase_cam.has_method("trigger_boost_kick"):
				chase_cam.trigger_boost_kick(1.20)
		_:
			if chase_cam and chase_cam.has_method("trigger_boost_kick"):
				chase_cam.trigger_boost_kick(0.75)


func _on_pause_requested() -> void:
	if _race_finished or _finish_sequence_active:
		return
	get_tree().paused = true
	AudioManager.set_paused_ducking(true)
	AudioManager.play_ui_click(0.95)
	PillowfortGamepad.clear_controls()
	pause_menu.show_pause()


func _on_resume_requested() -> void:
	AudioManager.play_ui_click(1.08)
	pause_menu.hide_menu()
	get_tree().paused = false
	AudioManager.set_paused_ducking(false)
	_configure_platform_gamepad()


func _on_restart_requested() -> void:
	Engine.time_scale = 1.0
	AudioManager.play_ui_click(1.0)
	get_tree().paused = false
	AudioManager.set_paused_ducking(false)
	AudioManager.stop_vehicle_loops()
	get_tree().reload_current_scene()


func _on_menu_requested() -> void:
	Engine.time_scale = 1.0
	AudioManager.play_ui_click(0.92)
	get_tree().paused = false
	AudioManager.set_paused_ducking(false)
	AudioManager.play_menu_music()
	PillowfortGamepad.clear_controls()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")
