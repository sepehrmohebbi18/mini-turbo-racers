class_name PBRMaterialFactory
extends RefCounted
## Generates and caches procedural PBR normal, roughness, and ambient occlusion maps
## from existing textures or procedural patterns, compatible with Godot GL Compatibility.

static var _normal_cache: Dictionary = {}
static var _ao_cache: Dictionary = {}
static var _proc_tex_cache: Dictionary = {}


static func _hash2(x: int, y: int, seed_val: int) -> float:
	var n := (x * 374761393 + y * 668265263 + seed_val * 1442695041) & 0x7fffffff
	n = (n ^ (n >> 13)) * 1274126177
	n = (n ^ (n >> 16)) & 0x7fffffff
	return float(n) / 2147483647.0


static func _build_normal_from_heights(heights: PackedFloat32Array, w: int, h: int, strength: float) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in range(h):
		var ym := (y - 1 + h) % h
		var yp := (y + 1) % h
		for x in range(w):
			var xm := (x - 1 + w) % w
			var xp := (x + 1) % w
			var dx := (heights[y * w + xp] - heights[y * w + xm]) * strength
			var dy := (heights[yp * w + x] - heights[ym * w + x]) * strength
			var n := Vector3(-dx, -dy, 1.0).normalized()
			img.set_pixel(x, y, Color(n.x * 0.5 + 0.5, n.y * 0.5 + 0.5, n.z * 0.5 + 0.5, 1.0))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func get_normal_from_texture(tex: Texture2D, cache_key: String, strength: float = 2.2) -> Texture2D:
	var key := cache_key + "_" + str(snappedf(strength, 0.1))
	if _normal_cache.has(key):
		return _normal_cache[key] as Texture2D
	if tex == null:
		return null
	var src := tex.get_image()
	if src == null or src.is_empty():
		return null
	var img := src.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	var w := mini(img.get_width(), 256)
	var h := mini(img.get_height(), 256)
	if img.get_width() != w or img.get_height() != h:
		img.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var heights := PackedFloat32Array()
	heights.resize(w * h)
	for y in range(h):
		for x in range(w):
			heights[y * w + x] = img.get_pixel(x, y).get_luminance()
	var ntex := _build_normal_from_heights(heights, w, h, strength)
	_normal_cache[key] = ntex
	return ntex


static func get_ao_from_texture(tex: Texture2D, cache_key: String, min_ao: float = 0.42) -> Texture2D:
	var key := cache_key + "_ao_" + str(snappedf(min_ao, 0.05))
	if _ao_cache.has(key):
		return _ao_cache[key] as Texture2D
	if tex == null:
		return null
	var src := tex.get_image()
	if src == null or src.is_empty():
		return null
	var img := src.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	var w := mini(img.get_width(), 256)
	var h := mini(img.get_height(), 256)
	if img.get_width() != w or img.get_height() != h:
		img.resize(w, h, Image.INTERPOLATE_BILINEAR)
	var out := Image.create(w, h, false, Image.FORMAT_L8)
	for y in range(h):
		for x in range(w):
			var lum := img.get_pixel(x, y).get_luminance()
			var ao := clampf(lerpf(min_ao, 1.0, pow(lum, 0.65)), 0.0, 1.0)
			out.set_pixel(x, y, Color(ao, ao, ao, 1.0))
	out.generate_mipmaps()
	var atex := ImageTexture.create_from_image(out)
	_ao_cache[key] = atex
	return atex


static func get_asphalt_normal(strength: float = 2.6) -> Texture2D:
	var key := "asphalt_norm_" + str(snappedf(strength, 0.1))
	if _proc_tex_cache.has(key):
		return _proc_tex_cache[key] as Texture2D
	var w := 256
	var h := 256
	var heights := PackedFloat32Array()
	heights.resize(w * h)
	for y in range(h):
		for x in range(w):
			var coarse := _hash2(x >> 2, y >> 2, 11) * 0.45
			var fine := _hash2(x, y, 37) * 0.55
			heights[y * w + x] = coarse + fine
	var tex := _build_normal_from_heights(heights, w, h, strength)
	_proc_tex_cache[key] = tex
	return tex


static func get_wet_puddle_roughness() -> Texture2D:
	var key := "wet_puddle_rough"
	if _proc_tex_cache.has(key):
		return _proc_tex_cache[key] as Texture2D
	var w := 256
	var h := 256
	var img := Image.create(w, h, false, Image.FORMAT_L8)
	for y in range(h):
		var v := float(y) / float(h) * TAU
		for x in range(w):
			var u := float(x) / float(w) * TAU
			var wave := 0.5 + 0.25 * sin(u * 2.0 + sin(v * 3.0)) + 0.25 * cos(v * 2.0 - cos(u * 2.0))
			var grit := _hash2(x >> 1, y >> 1, 71) * 0.14
			# Wet streaks (dark = glossy 0.08) vs damp asphalt (0.42)
			var rough := clampf(lerpf(0.06, 0.44, smoothstep(0.32, 0.72, wave)) + grit, 0.04, 0.60)
			img.set_pixel(x, y, Color(rough, rough, rough, 1.0))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_proc_tex_cache[key] = tex
	return tex


static func get_sand_ripple_normal() -> Texture2D:
	var key := "sand_ripple_norm"
	if _proc_tex_cache.has(key):
		return _proc_tex_cache[key] as Texture2D
	var w := 256
	var h := 256
	var heights := PackedFloat32Array()
	heights.resize(w * h)
	for y in range(h):
		var v := float(y) / float(h) * TAU
		for x in range(w):
			var u := float(x) / float(w) * TAU
			var ripple := 0.5 + 0.35 * sin(v * 7.0 + sin(u * 2.0) * 1.4)
			var grain := _hash2(x, y, 93) * 0.18
			heights[y * w + x] = ripple + grain
	var tex := _build_normal_from_heights(heights, w, h, 2.0)
	_proc_tex_cache[key] = tex
	return tex


static func get_snow_sparkle_normal() -> Texture2D:
	var key := "snow_sparkle_norm"
	if _proc_tex_cache.has(key):
		return _proc_tex_cache[key] as Texture2D
	var w := 256
	var h := 256
	var heights := PackedFloat32Array()
	heights.resize(w * h)
	for y in range(h):
		var v := float(y) / float(h) * TAU
		for x in range(w):
			var u := float(x) / float(w) * TAU
			var drift := 0.5 + 0.30 * sin(u * 3.0 + v * 2.0) + 0.15 * cos(v * 5.0)
			var crystal := _hash2(x, y, 131) * 0.22
			heights[y * w + x] = drift + crystal
	var tex := _build_normal_from_heights(heights, w, h, 1.8)
	_proc_tex_cache[key] = tex
	return tex


static func get_tire_tread_normal() -> Texture2D:
	var key := "tire_tread_norm"
	if _proc_tex_cache.has(key):
		return _proc_tex_cache[key] as Texture2D
	var w := 128
	var h := 128
	var heights := PackedFloat32Array()
	heights.resize(w * h)
	for y in range(h):
		for x in range(w):
			var groove_u := absf(sin(float(x) / float(w) * PI * 16.0))
			var groove_v := absf(sin((float(y) / float(h) * 6.0 + float(x) / float(w) * 2.0) * PI))
			var rubber := _hash2(x, y, 55) * 0.12
			heights[y * w + x] = groove_u * 0.45 + groove_v * 0.45 + rubber
	var tex := _build_normal_from_heights(heights, w, h, 2.4)
	_proc_tex_cache[key] = tex
	return tex


static func get_carbon_weave_normal() -> Texture2D:
	var key := "carbon_weave_norm"
	if _proc_tex_cache.has(key):
		return _proc_tex_cache[key] as Texture2D
	var w := 64
	var h := 64
	var heights := PackedFloat32Array()
	heights.resize(w * h)
	for y in range(h):
		for x in range(w):
			var checker := ((x >> 2) + (y >> 2)) & 1
			var weave := sin(float(x if checker == 0 else y) * 0.785) * 0.45 + 0.5
			heights[y * w + x] = weave
	var tex := _build_normal_from_heights(heights, w, h, 1.6)
	_proc_tex_cache[key] = tex
	return tex


static func get_contact_ao_texture() -> Texture2D:
	var key := "contact_ao_radial"
	if _proc_tex_cache.has(key):
		return _proc_tex_cache[key] as Texture2D
	var w := 128
	var h := 128
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	for y in range(h):
		var dy := (float(y) + 0.5) / float(h) * 2.0 - 1.0
		for x in range(w):
			var dx := (float(x) + 0.5) / float(w) * 2.0 - 1.0
			var r := sqrt(dx * dx + dy * dy)
			var alpha := clampf(1.0 - smoothstep(0.18, 0.96, r), 0.0, 1.0)
			alpha = pow(alpha, 1.45) * 0.62
			img.set_pixel(x, y, Color(0.02, 0.02, 0.04, alpha))
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_proc_tex_cache[key] = tex
	return tex


static func apply_pbr_detail(
	mat: StandardMaterial3D,
	albedo_tex: Texture2D,
	cache_key: String,
	normal_strength: float = 2.0,
	normal_scale: float = 0.75,
	ao_strength: float = 0.55
) -> void:
	if mat == null or albedo_tex == null:
		return
	var norm := get_normal_from_texture(albedo_tex, cache_key, normal_strength)
	if norm != null:
		mat.normal_enabled = true
		mat.normal_texture = norm
		mat.normal_scale = normal_scale
	var ao := get_ao_from_texture(albedo_tex, cache_key, 0.38)
	if ao != null:
		mat.ao_enabled = true
		mat.ao_texture = ao
		mat.ao_light_affect = ao_strength
