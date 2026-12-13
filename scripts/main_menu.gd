extends Node3D

@onready var turntable: Node3D = $CarTurntable
@onready var car_body: Node3D = $CarTurntable/CarBody
@onready var wheels: Array[Node3D] = [
	$CarTurntable/WheelFL,
	$CarTurntable/WheelFR,
	$CarTurntable/WheelRL,
	$CarTurntable/WheelRR,
]
@onready var scenic_props: Node3D = $ScenicProps
@onready var ui_root: Control = $CanvasLayer/MarginContainer
@onready var title_label: Label = $CanvasLayer/MarginContainer/VBox/TopRow/TitleBox/TitleLabel
@onready var subtitle_label: Label = $CanvasLayer/MarginContainer/VBox/TopRow/TitleBox/SubtitleLabel
@onready var coin_label: Label = $CanvasLayer/MarginContainer/VBox/TopRow/TopRightBox/CoinPanel/CoinHBox/CoinLabel
@onready var settings_button: Button = $CanvasLayer/MarginContainer/VBox/TopRow/TopRightBox/SettingsBtn
@onready var car_info_panel: PanelContainer = $CanvasLayer/MarginContainer/VBox/CarInfoPanel
@onready var best_time_label: Label = $CanvasLayer/MarginContainer/VBox/CarInfoPanel/BestTimeLabel
@onready var race_button: Button = $CanvasLayer/MarginContainer/VBox/ButtonRow/PlayButton
@onready var garage_button: Button = $CanvasLayer/MarginContainer/VBox/ButtonRow/GarageButton
@onready var steer_mode_button: Button = $CanvasLayer/MarginContainer/VBox/ButtonRow/SteerModeButton
@onready var controls_panel: PanelContainer = $CanvasLayer/MarginContainer/VBox/ControlsPanel
@onready var controls_hint: Label = $CanvasLayer/MarginContainer/VBox/ControlsPanel/ControlsHint


var _transitioning: bool = false
var _steer_mode_lbl: Label = null
var _settings_modal: ColorRect = null
var _set_music_btn: Button = null
var _set_sfx_btn: Button = null
var _set_music_slider: HSlider = null
var _set_sfx_slider: HSlider = null
var _set_music_pct: Label = null
var _set_sfx_pct: Label = null
var _set_steer_btn: Button = null
var _set_gas_btn: Button = null
var _set_syncing: bool = false
var _idle_t: float = 0.0
var _sway_trees: Array[Dictionary] = []
var _cloud_mm_near: MultiMeshInstance3D = null
var _cloud_mm_far: MultiMeshInstance3D = null


func _setup_bold_menu_button(btn: Button, icon_path: String, label_text: String, icon_px: int, font_px: int = 21) -> Label:
	btn.text = ""
	btn.icon = null
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	btn.add_child(center)
	var hb := HBoxContainer.new()
	hb.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_theme_constant_override("separation", 12)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(hb)
	hb.add_child(UITheme.make_icon_rect(icon_path, Vector2(icon_px, icon_px)))
	var lbl: Label = null
	if label_text != "":
		lbl = Label.new()
		lbl.text = label_text
		lbl.add_theme_font_override("font", UITheme.get_display_font())
		lbl.add_theme_font_size_override("font_size", font_px)
		lbl.add_theme_color_override("font_color", Color(1, 1, 1))
		lbl.add_theme_color_override("font_outline_color", Color(0.05, 0.07, 0.14, 0.94))
		lbl.add_theme_constant_override("outline_size", 5)
		lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hb.add_child(lbl)
	return lbl


func _ready() -> void:
	get_tree().paused = false
	PillowfortGamepad.clear_controls()
	AudioManager.play_menu_music()

	ui_root.theme = UITheme.get_theme()
	title_label.add_theme_font_override("font", UITheme.get_display_font())
	title_label.add_theme_font_size_override("font_size", 54)
	subtitle_label.add_theme_font_override("font", UITheme.get_body_font())
	subtitle_label.add_theme_font_size_override("font_size", 17)
	coin_label.add_theme_font_override("font", UITheme.get_display_font())
	coin_label.add_theme_font_size_override("font_size", 24)
	best_time_label.add_theme_font_override("font", UITheme.get_display_font())
	best_time_label.add_theme_font_size_override("font_size", 19)
	controls_hint.add_theme_font_override("font", UITheme.get_body_font())
	controls_hint.add_theme_font_size_override("font_size", 14)

	car_info_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.07, 0.12, 0.24, 0.88), Color(0.42, 0.84, 1.0, 0.88), 14, 2, 18, 7))
	controls_panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.06, 0.10, 0.18, 0.82), Color(0.38, 0.52, 0.76, 0.62), 12, 2, 16, 5))

	UITheme.apply_button_variant(race_button, "success", 16)
	UITheme.apply_button_variant(garage_button, "blue", 16)
	UITheme.apply_button_variant(steer_mode_button, "slate", 16)
	UITheme.apply_button_variant(settings_button, "slate", 14)

	race_button.custom_minimum_size = Vector2(304, 80)
	_setup_bold_menu_button(race_button, "res://assets/icons/ui/flag_race.png", "RACE TRACKS", 58, 23)

	garage_button.custom_minimum_size = Vector2(316, 80)
	_setup_bold_menu_button(garage_button, "res://assets/icons/ui/garage.png", "GARAGE & SHOP", 58, 23)

	steer_mode_button.custom_minimum_size = Vector2(304, 80)
	_steer_mode_lbl = _setup_bold_menu_button(steer_mode_button, "res://assets/icons/ui/touch_controls.png", "TOUCH: BUTTONS", 58, 21)

	settings_button.custom_minimum_size = Vector2(68, 64)
	_setup_bold_menu_button(settings_button, "res://assets/icons/ui/settings.png", "", 48)

	race_button.pressed.connect(_on_race_pressed)
	garage_button.pressed.connect(_on_garage_pressed)
	steer_mode_button.pressed.connect(_on_steer_mode_pressed)
	settings_button.pressed.connect(_open_settings_modal)
	GameState.profile_changed.connect(_refresh_all)
	_build_settings_modal()
	_refresh_all()

	call_deferred("_build_scenic_backdrop")


const PATH_MENU_TERRAIN := "res://assets/models/menu_backdrop_terrain.glb"
const PATH_TREE_OAK := "res://assets/models/menu_tree_oak.glb"
const PATH_TREE_MAPLE := "res://assets/models/menu_tree_maple.glb"
const PATH_TREE_CEDAR := "res://assets/models/menu_tree_cedar.glb"
const PATH_ROCK_CLUSTER := "res://assets/models/menu_rock_cluster.glb"
const PATH_FLOWER_BUSH := "res://assets/models/menu_flower_bush.glb"
const PATH_TEX_GRASS := "res://assets/textures/ground_forest_grass.png"
const PATH_TEX_CLIFF := "res://assets/textures/cliff_mountain_rock.png"
const PATH_TEX_SNOW_ROCK := "res://assets/textures/ground_mountain_snow_rock.png"


func _safe_load_scene(path: String) -> PackedScene:
	if not ResourceLoader.exists(path):
		return null
	var res := ResourceLoader.load(path)
	return res as PackedScene


func _safe_load_tex(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	var res := ResourceLoader.load(path)
	return res as Texture2D


func _disable_shadows_recursive(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_disable_shadows_recursive(child)


func _build_scenic_backdrop() -> void:
	if scenic_props == null or not is_inside_tree():
		return

	var tex_grass := _safe_load_tex(PATH_TEX_GRASS)
	var tex_cliff := _safe_load_tex(PATH_TEX_CLIFF)
	var tex_snow_rock := _safe_load_tex(PATH_TEX_SNOW_ROCK)

	# 1. Textured lush meadow ground skirt surrounding the stone showroom terrace
	var meadow := MeshInstance3D.new()
	var mdisc := CylinderMesh.new()
	mdisc.top_radius = 120.0
	mdisc.bottom_radius = 120.0
	mdisc.height = 0.3
	mdisc.radial_segments = 40
	meadow.mesh = mdisc
	meadow.position = Vector3(0.0, -0.58, 0.0)
	var meadow_mat := StandardMaterial3D.new()
	if tex_grass:
		meadow_mat.albedo_texture = tex_grass
	meadow_mat.albedo_color = Color(0.86, 0.96, 0.82)
	meadow_mat.roughness = 0.92
	meadow_mat.uv1_scale = Vector3(28.0, 28.0, 1.0)
	meadow.material_override = meadow_mat
	meadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scenic_props.add_child(meadow)

	# Low decorative stone rim edging the circular showroom terrace
	var curb := MeshInstance3D.new()
	var curb_mesh := TorusMesh.new()
	curb_mesh.inner_radius = 11.45
	curb_mesh.outer_radius = 11.95
	curb_mesh.rings = 48
	curb_mesh.ring_segments = 10
	curb.mesh = curb_mesh
	curb.position = Vector3(0.0, -0.32, 0.0)
	curb.scale = Vector3(1.0, 0.55, 1.0)
	var curb_mat := StandardMaterial3D.new()
	if tex_cliff:
		curb_mat.albedo_texture = tex_cliff
	curb_mat.albedo_color = Color(0.76, 0.80, 0.86)
	curb_mat.roughness = 0.82
	curb_mat.uv1_scale = Vector3(18.0, 2.0, 1.0)
	curb.material_override = curb_mat
	curb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	scenic_props.add_child(curb)

	# 2. Multi-layer sculpted terrain: textured near hills, midground ridges, distant rocky mountains + snow caps
	var scn_terrain := _safe_load_scene(PATH_MENU_TERRAIN)
	var terrain_inst := scn_terrain.instantiate() as Node3D if scn_terrain else null
	if terrain_inst:
		scenic_props.add_child(terrain_inst)
		_disable_shadows_recursive(terrain_inst)

		var mat_near := StandardMaterial3D.new()
		if tex_grass:
			mat_near.albedo_texture = tex_grass
		mat_near.albedo_color = Color(0.76, 0.90, 0.70)
		mat_near.roughness = 0.92
		mat_near.uv1_scale = Vector3(3.6, 3.6, 1.0)

		var mat_mid := StandardMaterial3D.new()
		if tex_grass:
			mat_mid.albedo_texture = tex_grass
		mat_mid.albedo_color = Color(0.46, 0.68, 0.54)
		mat_mid.roughness = 0.94
		mat_mid.uv1_scale = Vector3(3.0, 3.0, 1.0)

		var mat_mtn := StandardMaterial3D.new()
		if tex_cliff:
			mat_mtn.albedo_texture = tex_cliff
		mat_mtn.albedo_color = Color(0.50, 0.62, 0.78)
		mat_mtn.roughness = 0.94
		mat_mtn.uv1_scale = Vector3(3.2, 3.2, 1.0)

		var mat_snow := StandardMaterial3D.new()
		if tex_snow_rock:
			mat_snow.albedo_texture = tex_snow_rock
		mat_snow.albedo_color = Color(0.96, 0.98, 1.0)
		mat_snow.roughness = 0.86
		mat_snow.uv1_scale = Vector3(2.0, 2.0, 1.0)

		var near_m := terrain_inst.find_child("NearHills*", true, false) as MeshInstance3D
		if near_m:
			near_m.material_override = mat_near
			near_m.position.y -= 0.45
			near_m.scale.y = 0.68
		var mid_m := terrain_inst.find_child("MidHills*", true, false) as MeshInstance3D
		if mid_m:
			mid_m.material_override = mat_mid
			mid_m.position.y -= 0.35
			mid_m.scale.y = 0.80
		var far_m := terrain_inst.find_child("FarMountains*", true, false) as MeshInstance3D
		if far_m:
			far_m.material_override = mat_mtn
			far_m.scale.y = 1.08
		var snow_m := terrain_inst.find_child("MountainSnowCaps*", true, false) as MeshInstance3D
		if snow_m:
			snow_m.material_override = mat_snow
			snow_m.scale.y = 1.08

	# Rich PBR materials for trees & bushes (avoiding washed-out pastel look under dual directional lights)
	var m_bark_dark := StandardMaterial3D.new()
	m_bark_dark.albedo_color = Color(0.28, 0.17, 0.09)
	m_bark_dark.roughness = 0.92
	var m_bark_warm := StandardMaterial3D.new()
	m_bark_warm.albedo_color = Color(0.36, 0.24, 0.15)
	m_bark_warm.roughness = 0.90
	var m_oak_dark := StandardMaterial3D.new()
	m_oak_dark.albedo_color = Color(0.08, 0.34, 0.12)
	m_oak_dark.roughness = 0.86
	var m_oak_mid := StandardMaterial3D.new()
	m_oak_mid.albedo_color = Color(0.14, 0.48, 0.16)
	m_oak_mid.roughness = 0.82
	var m_oak_sun := StandardMaterial3D.new()
	m_oak_sun.albedo_color = Color(0.28, 0.62, 0.18)
	m_oak_sun.roughness = 0.80
	var m_maple_deep := StandardMaterial3D.new()
	m_maple_deep.albedo_color = Color(0.18, 0.42, 0.12)
	m_maple_deep.roughness = 0.84
	var m_maple_mid := StandardMaterial3D.new()
	m_maple_mid.albedo_color = Color(0.38, 0.56, 0.14)
	m_maple_mid.roughness = 0.80
	var m_maple_gold := StandardMaterial3D.new()
	m_maple_gold.albedo_color = Color(0.76, 0.64, 0.14)
	m_maple_gold.roughness = 0.78
	var m_cedar_dark := StandardMaterial3D.new()
	m_cedar_dark.albedo_color = Color(0.06, 0.26, 0.13)
	m_cedar_dark.roughness = 0.88
	var m_cedar_mid := StandardMaterial3D.new()
	m_cedar_mid.albedo_color = Color(0.10, 0.36, 0.17)
	m_cedar_mid.roughness = 0.84
	var m_cedar_tip := StandardMaterial3D.new()
	m_cedar_tip.albedo_color = Color(0.18, 0.48, 0.22)
	m_cedar_tip.roughness = 0.82
	var tree_mat_map := {
		"OakTrunk": m_bark_dark,
		"OakFoliageDark": m_oak_dark,
		"OakFoliageMid": m_oak_mid,
		"OakFoliageSun": m_oak_sun,
		"MapleTrunk": m_bark_warm,
		"MapleFoliageDeep": m_maple_deep,
		"MapleFoliageMid": m_maple_mid,
		"MapleFoliageGold": m_maple_gold,
		"CedarTrunk": m_bark_dark,
		"CedarBoughsDark": m_cedar_dark,
		"CedarBoughsMid": m_cedar_mid,
		"CedarBoughsTip": m_cedar_tip,
	}

	# 3. Detailed varied trees with trunks, branches & multi-cluster foliage (oak, sunlit maple, cedar)
	# Framing the left, right, and mid-slopes while leaving a scenic alpine mountain & sky vista behind the title
	var tree_scenes: Array[PackedScene] = [
		_safe_load_scene(PATH_TREE_OAK),
		_safe_load_scene(PATH_TREE_MAPLE),
		_safe_load_scene(PATH_TREE_CEDAR),
	]
	var tree_placements := [
		# Near terrace rim & foreground flanks
		[Vector3(-12.2, -0.45, -10.8), 1.05, 0.35, 0],
		[Vector3(-15.5, -0.30, -14.8), 1.22, 1.80, 2],
		[Vector3(-8.8, -0.42, -13.8), 0.92, 2.40, 1],
		[Vector3(4.8, -0.40, -14.2), 0.90, 4.10, 1],
		[Vector3(8.0, -0.42, -12.0), 1.05, 5.20, 0],
		[Vector3(10.8, -0.45, -10.4), 1.16, 1.15, 2],
		# Mid-slope grove on near hills
		[Vector3(-20.0, 0.45, -20.5), 1.38, 0.65, 0],
		[Vector3(-13.8, 0.65, -22.2), 1.24, 2.25, 1],
		[Vector3(-6.2, 0.40, -23.0), 1.12, 3.85, 2],
		[Vector3(0.4, 0.30, -24.0), 1.00, 1.45, 0],
		[Vector3(7.2, 0.55, -22.0), 1.24, 4.75, 2],
		[Vector3(13.2, 0.65, -20.0), 1.30, 0.40, 0],
		# Wooded ridge silhouettes on midground hills
		[Vector3(-26.0, 2.2, -34.0), 1.60, 1.20, 2],
		[Vector3(-17.8, 2.6, -36.5), 1.50, 3.40, 0],
		[Vector3(-9.8, 2.3, -38.0), 1.38, 0.80, 2],
		[Vector3(-2.5, 1.9, -39.5), 1.28, 4.50, 1],
		[Vector3(4.8, 2.2, -38.0), 1.42, 2.10, 0],
		[Vector3(13.0, 2.5, -35.0), 1.52, 5.00, 2],
	]
	for tp in tree_placements:
		var t_scn := tree_scenes[int(tp[3])]
		if t_scn == null:
			continue
		var t_inst := t_scn.instantiate() as Node3D
		if t_inst:
			t_inst.position = tp[0]
			var sc := float(tp[1])
			t_inst.scale = Vector3(sc, sc * (0.94 + fmod(float(tp[2]), 0.16)), sc)
			t_inst.rotation.y = float(tp[2])
			_disable_shadows_recursive(t_inst)
			for mkey in tree_mat_map.keys():
				var tm := t_inst.find_child(mkey + "*", true, false) as MeshInstance3D
				if tm:
					tm.material_override = tree_mat_map[mkey]
			scenic_props.add_child(t_inst)
			if absf(t_inst.position.z) < 25.0:
				_sway_trees.append({"node": t_inst, "base_rot": t_inst.rotation, "phase": float(tp[2]), "freq": 1.1 + fmod(float(tp[2]), 0.5)})

	# 4. Sculpted granite rock clusters with moss & flowering bushes along the terrace edge and hills
	var rock_mat := StandardMaterial3D.new()
	if tex_cliff:
		rock_mat.albedo_texture = tex_cliff
	rock_mat.albedo_color = Color(0.68, 0.70, 0.68)
	rock_mat.roughness = 0.92
	rock_mat.uv1_scale = Vector3(2.0, 2.0, 1.0)
	var moss_mat := StandardMaterial3D.new()
	moss_mat.albedo_color = Color(0.14, 0.44, 0.15)
	moss_mat.roughness = 0.88

	var rock_placements := [
		[Vector3(-9.4, -0.52, -9.8), 1.02, 0.4],
		[Vector3(-5.8, -0.50, -12.4), 0.90, 2.1],
		[Vector3(-1.4, -0.48, -13.2), 0.76, 4.2],
		[Vector3(3.4, -0.50, -12.6), 0.92, 1.3],
		[Vector3(7.6, -0.52, -10.5), 1.08, 3.6],
		[Vector3(-14.0, -0.25, -16.8), 1.40, 5.0],
		[Vector3(11.0, -0.25, -16.2), 1.35, 0.9],
	]
	var scn_rock := _safe_load_scene(PATH_ROCK_CLUSTER)
	if scn_rock:
		for rp in rock_placements:
			var r_inst := scn_rock.instantiate() as Node3D
			if r_inst:
				r_inst.position = rp[0]
				r_inst.scale = Vector3.ONE * float(rp[1])
				r_inst.rotation.y = float(rp[2])
				_disable_shadows_recursive(r_inst)
				for rname in ["RockMain*", "RockSide*"]:
					var rm := r_inst.find_child(rname, true, false) as MeshInstance3D
					if rm:
						rm.material_override = rock_mat
				var mm := r_inst.find_child("RockMossCap*", true, false) as MeshInstance3D
				if mm:
					mm.material_override = moss_mat
				scenic_props.add_child(r_inst)

	var m_fl_y := StandardMaterial3D.new()
	m_fl_y.albedo_color = Color(1.0, 0.86, 0.14)
	m_fl_y.roughness = 0.55
	var m_fl_p := StandardMaterial3D.new()
	m_fl_p.albedo_color = Color(0.98, 0.36, 0.58)
	m_fl_p.roughness = 0.55
	var m_fl_w := StandardMaterial3D.new()
	m_fl_w.albedo_color = Color(0.98, 0.98, 0.95)
	m_fl_w.roughness = 0.55
	var bush_mat_map := {
		"BushBase": m_oak_dark,
		"BushTop": m_oak_mid,
		"FlowersYellow": m_fl_y,
		"FlowersPink": m_fl_p,
		"FlowersWhite": m_fl_w,
	}

	var bush_placements := [
		[Vector3(-10.4, -0.50, -9.2), 0.95, 0.5],
		[Vector3(-7.4, -0.48, -11.4), 0.85, 1.9],
		[Vector3(-3.8, -0.48, -12.6), 0.80, 3.2],
		[Vector3(0.4, -0.48, -12.8), 0.82, 4.7],
		[Vector3(4.9, -0.48, -11.8), 0.90, 0.8],
		[Vector3(8.9, -0.50, -9.5), 1.02, 2.6],
		[Vector3(-12.6, -0.35, -13.5), 1.12, 5.1],
		[Vector3(10.5, -0.38, -13.2), 1.08, 1.4],
		[Vector3(-6.2, -0.05, -17.5), 1.22, 3.9],
		[Vector3(4.2, -0.05, -17.8), 1.18, 2.3],
	]
	var scn_bush := _safe_load_scene(PATH_FLOWER_BUSH)
	if scn_bush:
		for bp in bush_placements:
			var b_inst := scn_bush.instantiate() as Node3D
			if b_inst:
				b_inst.position = bp[0]
				b_inst.scale = Vector3.ONE * float(bp[1])
				b_inst.rotation.y = float(bp[2])
				_disable_shadows_recursive(b_inst)
				for bkey in bush_mat_map.keys():
					var bm := b_inst.find_child(bkey + "*", true, false) as MeshInstance3D
					if bm:
						bm.material_override = bush_mat_map[bkey]
				scenic_props.add_child(b_inst)

	# 5. Soft multi-depth sunlit clouds floating in the upper blue sky above the distant alpine peaks
	var cloud_near_mat := StandardMaterial3D.new()
	cloud_near_mat.albedo_color = Color(0.99, 0.995, 1.0)
	cloud_near_mat.roughness = 0.94
	cloud_near_mat.emission_enabled = true
	cloud_near_mat.emission = Color(0.90, 0.95, 1.0)
	cloud_near_mat.emission_energy_multiplier = 0.42

	var cloud_far_mat := StandardMaterial3D.new()
	cloud_far_mat.albedo_color = Color(0.92, 0.96, 1.0)
	cloud_far_mat.roughness = 0.96
	cloud_far_mat.emission_enabled = true
	cloud_far_mat.emission = Color(0.84, 0.91, 1.0)
	cloud_far_mat.emission_energy_multiplier = 0.36

	var cloud_clusters := [
		[Vector3(-28.0, 12.0, -56.0), 2.10, cloud_near_mat],
		[Vector3(-12.5, 13.5, -62.0), 1.95, cloud_near_mat],
		[Vector3(8.5, 12.8, -58.0), 2.00, cloud_near_mat],
		[Vector3(24.0, 11.5, -52.0), 1.75, cloud_near_mat],
		[Vector3(-40.0, 16.0, -82.0), 2.75, cloud_far_mat],
		[Vector3(-2.0, 16.5, -86.0), 2.55, cloud_far_mat],
		[Vector3(32.0, 15.2, -78.0), 2.45, cloud_far_mat],
	]
	var puff_mesh := SphereMesh.new()
	puff_mesh.radius = 1.0
	puff_mesh.height = 1.85
	puff_mesh.radial_segments = 10
	puff_mesh.rings = 6

	var near_xforms: Array[Transform3D] = []
	var far_xforms: Array[Transform3D] = []
	for cc in cloud_clusters:
		var cpos: Vector3 = cc[0]
		var csc: float = float(cc[1])
		var is_far: bool = (cc[2] == cloud_far_mat)
		for puff_d in [
			[Vector3(0.0, 0.25, 0.0), Vector3(1.65, 0.92, 1.15)],
			[Vector3(-1.55, -0.15, 0.15), Vector3(1.22, 0.74, 0.95)],
			[Vector3(1.58, -0.10, -0.10), Vector3(1.28, 0.78, 0.98)],
			[Vector3(-0.72, 0.50, -0.15), Vector3(1.08, 0.72, 0.90)],
			[Vector3(0.78, 0.42, 0.10), Vector3(1.02, 0.68, 0.88)],
		]:
			var xf := Transform3D(Basis.IDENTITY.scaled_local((puff_d[1] as Vector3) * csc), cpos + (puff_d[0] as Vector3) * csc)
			if is_far:
				far_xforms.append(xf)
			else:
				near_xforms.append(xf)

	_cloud_mm_near = TrackEnvironmentBuilder._add_multimesh(scenic_props, puff_mesh, cloud_near_mat, near_xforms, false)
	_cloud_mm_far = TrackEnvironmentBuilder._add_multimesh(scenic_props, puff_mesh, cloud_far_mat, far_xforms, false)

	# 6. Warm sunlit pollen/dust motes drifting gently in the showroom vista (1 draw call)
	var motes := CPUParticles3D.new()
	motes.name = "ShowroomMotes"
	motes.position = Vector3(0.0, 2.2, -5.0)
	motes.amount = 18
	motes.lifetime = 4.5
	motes.preprocess = 2.0
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(8.5, 2.2, 6.5)
	motes.direction = Vector3(0.3, 0.4, 0.1)
	motes.spread = 140.0
	motes.initial_velocity_min = 0.15
	motes.initial_velocity_max = 0.45
	motes.gravity = Vector3(0.0, 0.04, 0.0)
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m_grad := Gradient.new()
	m_grad.set_color(0, Color(1.0, 0.96, 0.78, 0.0))
	m_grad.add_point(0.35, Color(1.0, 0.96, 0.78, 0.65))
	m_grad.set_color(1, Color(1.0, 0.92, 0.68, 0.0))
	motes.color_ramp = m_grad
	var m_mat := StandardMaterial3D.new()
	m_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m_mat.vertex_color_use_as_albedo = true
	var m_sm := SphereMesh.new()
	m_sm.radius = 0.045
	m_sm.height = 0.09
	m_sm.radial_segments = 6
	m_sm.rings = 4
	m_sm.material = m_mat
	motes.mesh = m_sm
	scenic_props.add_child(motes)


func _process(delta: float) -> void:
	_idle_t += delta
	if turntable:
		turntable.rotate_y(delta * 0.62)
	if car_body:
		# Lively toy-engine idle rumble + subtle breathing bounce & wheel micro-steer
		car_body.position.y = 0.45 + sin(_idle_t * 24.0) * 0.004 + sin(_idle_t * 2.1) * 0.010
		car_body.rotation.z = sin(_idle_t * 17.5) * 0.006
		car_body.rotation.x = sin(_idle_t * 2.1) * 0.008
	if wheels.size() >= 2:
		var steer_wiggle := sin(_idle_t * 1.15) * 0.12
		if is_instance_valid(wheels[0]):
			wheels[0].rotation.y = steer_wiggle
		if is_instance_valid(wheels[1]):
			wheels[1].rotation.y = steer_wiggle
	for st in _sway_trees:
		var tn := st["node"] as Node3D
		if tn != null and is_instance_valid(tn):
			var sw := sin(_idle_t * float(st["freq"]) + float(st["phase"])) * 0.016
			tn.rotation = (st["base_rot"] as Vector3) + Vector3(sw * 0.5, 0.0, sw)
	if _cloud_mm_near:
		_cloud_mm_near.position.x = sin(_idle_t * 0.08) * 3.8
	if _cloud_mm_far:
		_cloud_mm_far.position.x = cos(_idle_t * 0.05) * 5.2


func _refresh_all() -> void:
	var cdata := GameState.get_car_data(GameState.selected_car_id)
	CarVisuals.apply_car_appearance(
		car_body, wheels, cdata,
		GameState.equipped_paint, GameState.equipped_topper, GameState.equipped_trail
	)
	coin_label.text = "%d" % GameState.coins
	if _steer_mode_lbl:
		_steer_mode_lbl.text = "TOUCH: " + GameState.steering_mode.to_upper()
	else:
		steer_mode_button.text = "TOUCH: " + GameState.steering_mode.to_upper()
	best_time_label.text = "CAR: %s (%s)  •  OWNED: %d/30" % [
		str(cdata.get("name", "Turbo Zip")).to_upper(),
		str(cdata.get("archetype", "Speedster")).to_upper(),
		GameState.unlocked_cars.size(),
	]


func _on_race_pressed() -> void:
	if _transitioning or not is_inside_tree():
		return
	_transitioning = true
	AudioManager.play_ui_click(1.08)
	get_tree().change_scene_to_file("res://scenes/track_select.tscn")


func _on_garage_pressed() -> void:
	if _transitioning or not is_inside_tree():
		return
	_transitioning = true
	AudioManager.play_ui_click(1.04)
	get_tree().change_scene_to_file("res://scenes/garage_shop.tscn")


func _on_steer_mode_pressed() -> void:
	GameState.cycle_steering_mode()
	AudioManager.play_ui_click(1.0)
	_refresh_all()


func _build_settings_modal() -> void:
	var canvas := get_node_or_null("CanvasLayer")
	if canvas == null:
		return
	_settings_modal = ColorRect.new()
	_settings_modal.name = "SettingsModal"
	_settings_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_modal.color = Color(0.03, 0.06, 0.14, 0.76)
	_settings_modal.theme = UITheme.get_theme()
	_settings_modal.visible = false
	canvas.add_child(_settings_modal)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_modal.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 0)
	panel.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.07, 0.11, 0.22, 0.96), Color(0.98, 0.84, 0.26, 0.96), 20, 3, 20, 16))
	center.add_child(panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)

	var hdr := HBoxContainer.new()
	hdr.alignment = BoxContainer.ALIGNMENT_CENTER
	hdr.add_theme_constant_override("separation", 10)
	hdr.add_child(UITheme.make_icon_rect("res://assets/icons/ui/settings.png", Vector2(32, 32)))
	var tl := Label.new()
	tl.text = "SETTINGS & AUDIO"
	tl.add_theme_font_override("font", UITheme.get_display_font())
	tl.add_theme_font_size_override("font_size", 32)
	tl.add_theme_color_override("font_color", Color(1.0, 0.88, 0.22))
	tl.add_theme_color_override("font_outline_color", Color(0.05, 0.06, 0.14, 0.95))
	tl.add_theme_constant_override("outline_size", 5)
	hdr.add_child(tl)
	vb.add_child(hdr)

	var audio_box := PanelContainer.new()
	audio_box.add_theme_stylebox_override("panel", UITheme.make_panel_style(Color(0.05, 0.09, 0.18, 0.90), Color(0.42, 0.60, 0.88, 0.65), 14, 2, 12, 10))
	var avb := VBoxContainer.new()
	avb.add_theme_constant_override("separation", 10)
	audio_box.add_child(avb)

	# Music Row
	var m_row := HBoxContainer.new()
	m_row.add_theme_constant_override("separation", 10)
	_set_music_btn = Button.new()
	_set_music_btn.custom_minimum_size = Vector2(148, 40)
	_set_music_btn.icon = UITheme.get_icon("res://assets/icons/ui/music_note.png")
	_set_music_btn.expand_icon = true
	_set_music_btn.add_theme_font_size_override("font_size", 15)
	_set_music_btn.pressed.connect(func():
		AudioManager.play_ui_click(1.0)
		AudioManager.set_music_enabled(not GameState.music_enabled)
		_refresh_settings_modal()
	)
	m_row.add_child(_set_music_btn)

	_set_music_slider = HSlider.new()
	_set_music_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_set_music_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_set_music_slider.max_value = 100.0
	_set_music_slider.step = 1.0
	UITheme.style_slider(_set_music_slider, Color(1.0, 0.84, 0.22))
	_set_music_slider.value_changed.connect(func(v: float):
		if _set_syncing: return
		_set_music_pct.text = "%d%%" % int(round(v))
		AudioManager.set_music_volume(v / 100.0, false)
	)
	_set_music_slider.drag_ended.connect(func(_changed: bool):
		AudioManager.set_music_volume(_set_music_slider.value / 100.0, true)
		AudioManager.play_ui_click(1.1)
	)
	m_row.add_child(_set_music_slider)

	_set_music_pct = Label.new()
	_set_music_pct.custom_minimum_size = Vector2(46, 0)
	_set_music_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_set_music_pct.add_theme_font_override("font", UITheme.get_display_font())
	_set_music_pct.add_theme_font_size_override("font_size", 15)
	_set_music_pct.add_theme_color_override("font_color", Color(1.0, 0.90, 0.42))
	m_row.add_child(_set_music_pct)
	avb.add_child(m_row)

	# SFX Row
	var s_row := HBoxContainer.new()
	s_row.add_theme_constant_override("separation", 10)
	_set_sfx_btn = Button.new()
	_set_sfx_btn.custom_minimum_size = Vector2(148, 40)
	_set_sfx_btn.icon = UITheme.get_icon("res://assets/icons/ui/sfx_speaker.png")
	_set_sfx_btn.expand_icon = true
	_set_sfx_btn.add_theme_font_size_override("font_size", 15)
	_set_sfx_btn.pressed.connect(func():
		AudioManager.set_sfx_enabled(not GameState.sfx_enabled)
		AudioManager.play_ui_click(1.0)
		_refresh_settings_modal()
	)
	s_row.add_child(_set_sfx_btn)

	_set_sfx_slider = HSlider.new()
	_set_sfx_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_set_sfx_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_set_sfx_slider.max_value = 100.0
	_set_sfx_slider.step = 1.0
	UITheme.style_slider(_set_sfx_slider, Color(0.28, 0.88, 1.0))
	_set_sfx_slider.value_changed.connect(func(v: float):
		if _set_syncing: return
		_set_sfx_pct.text = "%d%%" % int(round(v))
		AudioManager.set_sfx_volume(v / 100.0, false)
	)
	_set_sfx_slider.drag_ended.connect(func(_changed: bool):
		AudioManager.set_sfx_volume(_set_sfx_slider.value / 100.0, true)
		AudioManager.play_ui_click(1.0)
	)
	s_row.add_child(_set_sfx_slider)

	_set_sfx_pct = Label.new()
	_set_sfx_pct.custom_minimum_size = Vector2(46, 0)
	_set_sfx_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_set_sfx_pct.add_theme_font_override("font", UITheme.get_display_font())
	_set_sfx_pct.add_theme_font_size_override("font_size", 15)
	_set_sfx_pct.add_theme_color_override("font_color", Color(0.45, 0.92, 1.0))
	s_row.add_child(_set_sfx_pct)
	avb.add_child(s_row)
	vb.add_child(audio_box)

	# Controls Row
	var c_row := HBoxContainer.new()
	c_row.add_theme_constant_override("separation", 10)
	_set_steer_btn = Button.new()
	_set_steer_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_set_steer_btn.custom_minimum_size = Vector2(0, 42)
	_set_steer_btn.add_theme_font_size_override("font_size", 15)
	UITheme.apply_button_variant(_set_steer_btn, "slate", 12)
	_set_steer_btn.pressed.connect(func():
		AudioManager.play_ui_click(1.05)
		GameState.cycle_steering_mode()
		_refresh_all()
		_refresh_settings_modal()
	)
	c_row.add_child(_set_steer_btn)

	_set_gas_btn = Button.new()
	_set_gas_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_set_gas_btn.custom_minimum_size = Vector2(0, 42)
	_set_gas_btn.add_theme_font_size_override("font_size", 15)
	UITheme.apply_button_variant(_set_gas_btn, "slate", 12)
	_set_gas_btn.pressed.connect(func():
		AudioManager.play_ui_click(1.05)
		GameState.set_auto_accelerate(not GameState.auto_accelerate)
		_refresh_settings_modal()
	)
	c_row.add_child(_set_gas_btn)
	vb.add_child(c_row)

	var done_btn := Button.new()
	done_btn.text = "DONE"
	done_btn.icon = UITheme.get_icon("res://assets/icons/ui/check.png")
	done_btn.expand_icon = true
	done_btn.custom_minimum_size = Vector2(200, 46)
	done_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UITheme.apply_button_variant(done_btn, "success", 14)
	done_btn.pressed.connect(func():
		AudioManager.play_ui_click(1.05)
		_settings_modal.visible = false
	)
	vb.add_child(done_btn)


func _open_settings_modal() -> void:
	AudioManager.play_ui_click(1.0)
	_refresh_settings_modal()
	if _settings_modal:
		_settings_modal.visible = true


func _refresh_settings_modal() -> void:
	if _settings_modal == null:
		return
	_set_syncing = true
	_set_music_btn.text = "MUSIC: " + ("ON" if GameState.music_enabled else "OFF")
	_set_sfx_btn.text = "SFX: " + ("ON" if GameState.sfx_enabled else "OFF")
	UITheme.apply_button_variant(_set_music_btn, "gold" if GameState.music_enabled else "slate", 10)
	UITheme.apply_button_variant(_set_sfx_btn, "blue" if GameState.sfx_enabled else "slate", 10)
	var m_pct := int(round(GameState.music_volume * 100.0))
	var s_pct := int(round(GameState.sfx_volume * 100.0))
	_set_music_slider.value = float(m_pct)
	_set_sfx_slider.value = float(s_pct)
	_set_music_pct.text = "%d%%" % m_pct
	_set_sfx_pct.text = "%d%%" % s_pct
	_set_music_slider.editable = GameState.music_enabled
	_set_sfx_slider.editable = GameState.sfx_enabled
	_set_steer_btn.text = "TOUCH: " + GameState.steering_mode.to_upper()
	_set_gas_btn.text = "AUTO-GAS: " + ("ON" if GameState.auto_accelerate else "OFF")
	_set_syncing = false
