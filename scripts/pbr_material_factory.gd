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
	var data := PackedByteArray()
	data.resize(w * h * 3)
	var half_s := strength
	var idx := 0
	for y in range(h):
		var ym := y - 1 if y > 0 else h - 1
		var yp := y + 1 if y + 1 < h else 0
		var row := y * w
		var row_m := ym * w
		var row_p := yp * w
		for x in range(w):
			var xm := x - 1 if x > 0 else w - 1
			var xp := x + 1 if x + 1 < w else 0
			var dx := (heights[row + xp] - heights[row + xm]) * half_s
			var dy := (heights[row_p + x] - heights[row_m + x]) * half_s
			var inv_len := 1.0 / sqrt(dx * dx + dy * dy + 1.0)
			data[idx] = clampi(int(((-dx * inv_len) * 0.5 + 0.5) * 255.0), 0, 255)
			data[idx + 1] = clampi(int(((-dy * inv_len) * 0.5 + 0.5) * 255.0), 0, 255)
			data[idx + 2] = clampi(int(((inv_len) * 0.5 + 0.5) * 255.0), 0, 255)
			idx += 3
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGB8, data)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _extract_luminance_heights(tex: Texture2D, max_dim: int) -> Dictionary:
	var src := tex.get_image()
	if src == null or src.is_empty():
		return {}
	var img := src.duplicate() as Image
	if img.is_compressed():
		img.decompress()
	var w := mini(img.get_width(), max_dim)
	var h := mini(img.get_height(), max_dim)
	if img.get_width() != w or img.get_height() != h:
		img.resize(w, h, Image.INTERPOLATE_BILINEAR)
	if img.get_format() != Image.FORMAT_RGB8:
		img.convert(Image.FORMAT_RGB8)
	var raw := img.get_data()
	var total := w * h
	var heights := PackedFloat32Array()
	heights.resize(total)
	var ri := 0
	const INV_255 := 1.0 / 255.0
	for i in range(total):
		heights[i] = (float(raw[ri]) * 0.299 + float(raw[ri + 1]) * 0.587 + float(raw[ri + 2]) * 0.114) * INV_255
		ri += 3
	return {"w": w, "h": h, "heights": heights}


static func get_normal_from_texture(tex: Texture2D, cache_key: String, strength: float = 2.2) -> Texture2D:
	var key := cache_key + "_" + str(snappedf(strength, 0.1))
	if _normal_cache.has(key):
		return _normal_cache[key] as Texture2D
	if tex == null:
		return null
	var ext := _extract_luminance_heights(tex, 128)
	if ext.is_empty():
		return null
	var ntex := _build_normal_from_heights(ext["heights"] as PackedFloat32Array, int(ext["w"]), int(ext["h"]), strength)
	_normal_cache[key] = ntex
	return ntex


static func get_ao_from_texture(tex: Texture2D, cache_key: String, min_ao: float = 0.42) -> Texture2D:
	var key := cache_key + "_ao_" + str(snappedf(min_ao, 0.05))
	if _ao_cache.has(key):
		return _ao_cache[key] as Texture2D
	if tex == null:
		return null
	var ext := _extract_luminance_heights(tex, 128)
	if ext.is_empty():
		return null
	var w := int(ext["w"])
	var h := int(ext["h"])
	var heights := ext["heights"] as PackedFloat32Array
	var total := w * h
	var out_bytes := PackedByteArray()
	out_bytes.resize(total)
	var ao_span := 1.0 - min_ao
	for i in range(total):
		var lum := heights[i]
		# Fast perceptual curve approximation avoiding costly pow() per pixel
		var curved := sqrt(lum) * (0.85 + 0.15 * lum)
		out_bytes[i] = clampi(int((min_ao + ao_span * curved) * 255.0), 0, 255)
	var out := Image.create_from_data(w, h, false, Image.FORMAT_L8, out_bytes)
	out.generate_mipmaps()
	var atex := ImageTexture.create_from_image(out)
	_ao_cache[key] = atex
	return atex


static func get_asphalt_normal(strength: float = 2.6) -> Texture2D:
	var key := "asphalt_norm_" + str(snappedf(strength, 0.1))
	if _proc_tex_cache.has(key):
		return _proc_tex_cache[key] as Texture2D
	var w := 128
	var h := 128
	var heights := PackedFloat32Array()
	heights.resize(w * h)
	for y in range(h):
		var row := y * w
		var yc := y >> 2
		for x in range(w):
			heights[row + x] = _hash2(x >> 2, yc, 11) * 0.45 + _hash2(x, y, 37) * 0.55
	var tex := _build_normal_from_heights(heights, w, h, strength)
	_proc_tex_cache[key] = tex
	return tex


static func get_wet_puddle_roughness() -> Texture2D:
	var key := "wet_puddle_rough"
	if _proc_tex_cache.has(key):
		return _proc_tex_cache[key] as Texture2D
	var w := 128
	var h := 128
	var out_bytes := PackedByteArray()
	out_bytes.resize(w * h)
	var inv_w := TAU / float(w)
	var inv_h := TAU / float(h)
	var idx := 0
	for y in range(h):
		var v := float(y) * inv_h
		var sin_v3 := sin(v * 3.0)
		var cos_v2 := cos(v * 2.0)
		var yh := y >> 1
		for x in range(w):
			var u := float(x) * inv_w
			var wave := 0.5 + 0.25 * sin(u * 2.0 + sin_v3) + 0.25 * (cos_v2 * cos(cos(u * 2.0)) + sin(v * 2.0) * sin(cos(u * 2.0)))
			var grit := _hash2(x >> 1, yh, 71) * 0.14
			var rough := clampf(lerpf(0.06, 0.44, smoothstep(0.32, 0.72, wave)) + grit, 0.04, 0.60)
			out_bytes[idx] = clampi(int(rough * 255.0), 0, 255)
			idx += 1
	var img := Image.create_from_data(w, h, false, Image.FORMAT_L8, out_bytes)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_proc_tex_cache[key] = tex
	return tex


static func get_sand_ripple_normal() -> Texture2D:
	var key := "sand_ripple_norm"
	if _proc_tex_cache.has(key):
		return _proc_tex_cache[key] as Texture2D
	var w := 128
	var h := 128
	var heights := PackedFloat32Array()
	heights.resize(w * h)
	var inv_w := TAU / float(w)
	var inv_h := TAU / float(h)
	for y in range(h):
		var v7 := float(y) * inv_h * 7.0
		var row := y * w
		for x in range(w):
			var u := float(x) * inv_w
			heights[row + x] = 0.5 + 0.35 * sin(v7 + sin(u * 2.0) * 1.4) + _hash2(x, y, 93) * 0.18
	var tex := _build_normal_from_heights(heights, w, h, 2.0)
	_proc_tex_cache[key] = tex
	return tex


static func get_snow_sparkle_normal() -> Texture2D:
	var key := "snow_sparkle_norm"
	if _proc_tex_cache.has(key):
		return _proc_tex_cache[key] as Texture2D
	var w := 128
	var h := 128
	var heights := PackedFloat32Array()
	heights.resize(w * h)
	var inv_w := TAU / float(w)
	var inv_h := TAU / float(h)
	for y in range(h):
		var v := float(y) * inv_h
		var cos_v5 := 0.15 * cos(v * 5.0)
		var v2 := v * 2.0
		var row := y * w
		for x in range(w):
			var u := float(x) * inv_w
			heights[row + x] = 0.5 + 0.30 * sin(u * 3.0 + v2) + cos_v5 + _hash2(x, y, 131) * 0.22
	var tex := _build_normal_from_heights(heights, w, h, 1.8)
	_proc_tex_cache[key] = tex
	return tex


static func get_tire_tread_normal() -> Texture2D:
	var key := "tire_tread_norm"
	if _proc_tex_cache.has(key):
		return _proc_tex_cache[key] as Texture2D
	var w := 96
	var h := 96
	var heights := PackedFloat32Array()
	heights.resize(w * h)
	var inv_w := 1.0 / float(w)
	var inv_h := 1.0 / float(h)
	for y in range(h):
		var yn := float(y) * inv_h * 6.0
		var row := y * w
		for x in range(w):
			var xn := float(x) * inv_w
			var groove_u := absf(sin(xn * PI * 16.0))
			var groove_v := absf(sin((yn + xn * 2.0) * PI))
			heights[row + x] = groove_u * 0.45 + groove_v * 0.45 + _hash2(x, y, 55) * 0.12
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
		var row := y * w
		var y2 := y >> 2
		for x in range(w):
			var checker := ((x >> 2) + y2) & 1
			heights[row + x] = sin(float(x if checker == 0 else y) * 0.785) * 0.45 + 0.5
	var tex := _build_normal_from_heights(heights, w, h, 1.6)
	_proc_tex_cache[key] = tex
	return tex


static func get_contact_ao_texture() -> Texture2D:
	var key := "contact_ao_radial"
	if _proc_tex_cache.has(key):
		return _proc_tex_cache[key] as Texture2D
	var w := 96
	var h := 96
	var out_bytes := PackedByteArray()
	out_bytes.resize(w * h * 4)
	var inv_w := 2.0 / float(w)
	var inv_h := 2.0 / float(h)
	var idx := 0
	for y in range(h):
		var dy := (float(y) + 0.5) * inv_h - 1.0
		var dy2 := dy * dy
		for x in range(w):
			var dx := (float(x) + 0.5) * inv_w - 1.0
			var r := sqrt(dx * dx + dy2)
			var alpha := clampf(1.0 - smoothstep(0.18, 0.96, r), 0.0, 1.0)
			alpha = alpha * sqrt(alpha) * 0.62
			out_bytes[idx] = 5
			out_bytes[idx + 1] = 5
			out_bytes[idx + 2] = 10
			out_bytes[idx + 3] = clampi(int(alpha * 255.0), 0, 255)
			idx += 4
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, out_bytes)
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
