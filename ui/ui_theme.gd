class_name UITheme
extends RefCounted

static var _cached_theme: Theme
static var _display_font: FontVariation
static var _body_font: FontVariation
static var _tex_cache: Dictionary = {}
static var _grabber_tex: ImageTexture = null
static var _grabber_hl_tex: ImageTexture = null


static func _safe_load_font(path: String) -> Font:
	if ResourceLoader.exists(path):
		var res := ResourceLoader.load(path)
		if res is Font:
			return res as Font
	return null


static func get_display_font() -> FontVariation:
	if _display_font == null:
		_display_font = FontVariation.new()
		var base := _safe_load_font("res://assets/fonts/LilitaOne-Regular.ttf")
		if base:
			_display_font.base_font = base
		var fbs: Array[Font] = []
		for p in ["res://assets/fonts/NotoSansSymbols2-Regular.ttf", "res://assets/fonts/NotoEmoji-Regular.ttf"]:
			var f := _safe_load_font(p)
			if f:
				fbs.append(f)
		if not fbs.is_empty():
			_display_font.fallbacks = fbs
	return _display_font


static func get_body_font() -> FontVariation:
	if _body_font == null:
		_body_font = FontVariation.new()
		var base := _safe_load_font("res://assets/fonts/VarelaRound-Regular.ttf")
		if base:
			_body_font.base_font = base
		var fbs: Array[Font] = []
		for p in ["res://assets/fonts/NotoSansSymbols2-Regular.ttf", "res://assets/fonts/NotoEmoji-Regular.ttf"]:
			var f := _safe_load_font(p)
			if f:
				fbs.append(f)
		if not fbs.is_empty():
			_body_font.fallbacks = fbs
	return _body_font


static func get_icon(path: String) -> Texture2D:
	if not _tex_cache.has(path):
		var loaded: Texture2D = null
		if ResourceLoader.exists(path):
			var res := ResourceLoader.load(path)
			if res is Texture2D:
				loaded = res as Texture2D
		if loaded == null:
			var abs_path := ProjectSettings.globalize_path(path)
			if FileAccess.file_exists(abs_path):
				var img := Image.load_from_file(abs_path)
				if img != null and not img.is_empty():
					loaded = ImageTexture.create_from_image(img)
		_tex_cache[path] = loaded
	return _tex_cache[path] as Texture2D


static func get_car_thumb(car_id: String) -> Texture2D:
	return get_icon("res://assets/icons/cars/%s.png" % car_id)


static func get_track_preview(track_id: String) -> Texture2D:
	var nb_path := "res://assets/textures/nano_banana/ref_%s.jpg" % track_id
	var nb_tex := get_icon(nb_path)
	if nb_tex != null:
		return nb_tex
	return get_icon("res://assets/icons/tracks/track_%s.jpg" % track_id)


static func make_icon_rect(path: String, size_px: Vector2 = Vector2(24, 24)) -> TextureRect:
	var tr := TextureRect.new()
	tr.texture = get_icon(path)
	tr.custom_minimum_size = size_px
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return tr


## Icon inside a consistent rounded badge (dark glass + bright rim),
## used across menu/garage/track UI so every icon reads the same way.
static func make_icon_badge(path: String, icon_px: int = 40, bg: Color = Color(0.06, 0.10, 0.22, 0.88), rim: Color = Color(1.0, 0.88, 0.42, 0.95)) -> PanelContainer:
	var frame := PanelContainer.new()
	var pad := maxi(4, int(icon_px * 0.14))
	frame.add_theme_stylebox_override("panel", make_badge_style(bg, rim, int(icon_px * 0.34), pad, pad))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var tr := make_icon_rect(path, Vector2(icon_px, icon_px))
	frame.add_child(tr)
	return frame


static func make_panel_style(bg_color: Color, border_color: Color, radius: int = 16, border_w: int = 3, pad_h: int = 14, pad_v: int = 10, shadow_col: Color = Color(0.0, 0.0, 0.0, 0.42)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(border_w)
	sb.border_width_bottom = border_w + 1
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.shadow_color = shadow_col
	sb.shadow_size = 9
	sb.shadow_offset = Vector2(0, 4)
	sb.anti_aliasing = true
	return sb


static func make_badge_style(bg_color: Color, border_color: Color, radius: int = 8, pad_h: int = 8, pad_v: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_color
	sb.border_color = border_color
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.anti_aliasing = true
	return sb


static func make_button_style(bg: Color, border: Color, radius: int = 14, pad_h: int = 16, pad_v: int = 9, pressed: bool = false, glow: Color = Color(0.0, 0.0, 0.0, 0.40)) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.border_width_top = 2
	sb.border_width_bottom = 2 if pressed else 5
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v + (2 if pressed else 0)
	sb.content_margin_bottom = max(4, pad_v - (1 if pressed else 0))
	sb.shadow_color = glow
	sb.shadow_size = 5 if pressed else 9
	sb.shadow_offset = Vector2(0, 2 if pressed else 4)
	sb.anti_aliasing = true
	return sb


static func apply_button_variant(btn: Button, variant: String = "primary", radius: int = 14) -> void:
	var n_bg: Color
	var n_bd: Color
	var h_bg: Color
	var h_bd: Color
	var p_bg: Color
	var glow := Color(0.0, 0.0, 0.0, 0.42)
	match variant:
		"success":
			n_bg = Color(0.12, 0.72, 0.36)
			n_bd = Color(0.72, 1.0, 0.56)
			h_bg = Color(0.18, 0.84, 0.44)
			h_bd = Color(0.90, 1.0, 0.78)
			p_bg = Color(0.09, 0.54, 0.28)
			glow = Color(0.16, 0.92, 0.44, 0.35)
		"blue":
			n_bg = Color(0.14, 0.48, 0.90)
			n_bd = Color(0.62, 0.92, 1.0)
			h_bg = Color(0.22, 0.60, 1.0)
			h_bd = Color(0.86, 0.97, 1.0)
			p_bg = Color(0.10, 0.36, 0.72)
			glow = Color(0.20, 0.66, 1.0, 0.32)
		"gold":
			n_bg = Color(0.95, 0.62, 0.08)
			n_bd = Color(1.0, 0.94, 0.56)
			h_bg = Color(1.0, 0.74, 0.16)
			h_bd = Color(1.0, 0.98, 0.80)
			p_bg = Color(0.76, 0.46, 0.05)
			glow = Color(1.0, 0.78, 0.16, 0.36)
		"slate":
			n_bg = Color(0.16, 0.23, 0.38, 0.95)
			n_bd = Color(0.50, 0.66, 0.88, 0.90)
			h_bg = Color(0.24, 0.34, 0.54, 0.98)
			h_bd = Color(0.82, 0.92, 1.0, 1.0)
			p_bg = Color(0.11, 0.17, 0.30, 0.96)
		"purple":
			n_bg = Color(0.54, 0.22, 0.86)
			n_bd = Color(0.92, 0.74, 1.0)
			h_bg = Color(0.66, 0.32, 0.96)
			h_bd = Color(1.0, 0.90, 1.0)
			p_bg = Color(0.40, 0.15, 0.68)
			glow = Color(0.72, 0.34, 1.0, 0.34)
		"danger":
			n_bg = Color(0.74, 0.16, 0.22)
			n_bd = Color(1.0, 0.62, 0.64)
			h_bg = Color(0.88, 0.22, 0.28)
			h_bd = Color(1.0, 0.80, 0.82)
			p_bg = Color(0.56, 0.10, 0.16)
		_: # "primary" crimson/gold toy arcade red
			n_bg = Color(0.92, 0.20, 0.24)
			n_bd = Color(1.0, 0.86, 0.28)
			h_bg = Color(1.0, 0.30, 0.28)
			h_bd = Color(1.0, 0.96, 0.60)
			p_bg = Color(0.72, 0.13, 0.18)
			glow = Color(1.0, 0.36, 0.24, 0.34)

	btn.add_theme_stylebox_override("normal", make_button_style(n_bg, n_bd, radius, 14, 8, false))
	btn.add_theme_stylebox_override("hover", make_button_style(h_bg, h_bd, radius, 14, 8, false, glow))
	btn.add_theme_stylebox_override("pressed", make_button_style(p_bg, n_bd, radius, 14, 8, true))
	btn.add_theme_stylebox_override("disabled", make_button_style(Color(0.24, 0.27, 0.35, 0.86), Color(0.42, 0.46, 0.56, 0.72), radius, 14, 8, true))
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func _make_circle_tex(radius_px: int, fill_col: Color, rim_col: Color) -> ImageTexture:
	var d := radius_px * 2
	var img := Image.create(d, d, false, Image.FORMAT_RGBA8)
	var c := Vector2(radius_px - 0.5, radius_px - 0.5)
	for y in range(d):
		for x in range(d):
			var dist := Vector2(x, y).distance_to(c)
			if dist <= float(radius_px) - 2.2:
				var hi := clampf(1.0 - Vector2(x, y).distance_to(c - Vector2(3, 3)) / float(radius_px), 0.0, 1.0)
				img.set_pixel(x, y, fill_col.lerp(Color.WHITE, hi * 0.32))
			elif dist <= float(radius_px) - 0.4:
				img.set_pixel(x, y, rim_col)
			else:
				img.set_pixel(x, y, Color(0, 0, 0, 0))
	return ImageTexture.create_from_image(img)


static func style_slider(slider: HSlider, fill_color: Color = Color(1.0, 0.84, 0.20)) -> void:
	if _grabber_tex == null:
		_grabber_tex = _make_circle_tex(11, Color(1.0, 0.90, 0.30), Color(0.08, 0.12, 0.24))
		_grabber_hl_tex = _make_circle_tex(12, Color(0.32, 0.96, 1.0), Color(1.0, 1.0, 1.0))

	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.07, 0.11, 0.20, 0.96)
	track.border_color = Color(0.40, 0.56, 0.80, 0.70)
	track.set_border_width_all(2)
	track.set_corner_radius_all(6)
	track.content_margin_top = 5
	track.content_margin_bottom = 5

	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.set_corner_radius_all(5)
	fill.content_margin_top = 5
	fill.content_margin_bottom = 5

	var fill_hl := fill.duplicate() as StyleBoxFlat
	fill_hl.bg_color = fill_color.lightened(0.18)

	slider.add_theme_stylebox_override("slider", track)
	slider.add_theme_stylebox_override("grabber_area", fill)
	slider.add_theme_stylebox_override("grabber_area_highlight", fill_hl)
	slider.add_theme_icon_override("grabber", _grabber_tex)
	slider.add_theme_icon_override("grabber_highlight", _grabber_hl_tex)
	slider.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


static func get_theme() -> Theme:
	if _cached_theme != null:
		return _cached_theme
	var t := Theme.new()
	var disp := get_display_font()
	var body := get_body_font()

	t.default_font = body
	t.default_font_size = 16

	t.set_font("font", "Button", disp)
	t.set_font_size("font_size", "Button", 19)
	t.set_color("font_color", "Button", Color(1, 1, 1))
	t.set_color("font_hover_color", "Button", Color(1, 1, 0.94))
	t.set_color("font_pressed_color", "Button", Color(0.92, 0.94, 0.98))
	t.set_color("font_disabled_color", "Button", Color(0.72, 0.76, 0.86, 0.85))
	t.set_color("font_outline_color", "Button", Color(0.05, 0.07, 0.14, 0.94))
	t.set_constant("outline_size", "Button", 4)
	t.set_constant("h_separation", "Button", 8)
	t.set_constant("icon_max_width", "Button", 24)

	t.set_stylebox("normal", "Button", make_button_style(Color(0.92, 0.20, 0.24), Color(1.0, 0.86, 0.28)))
	t.set_stylebox("hover", "Button", make_button_style(Color(1.0, 0.30, 0.28), Color(1.0, 0.96, 0.60), 14, 16, 9, false, Color(1.0, 0.36, 0.24, 0.35)))
	t.set_stylebox("pressed", "Button", make_button_style(Color(0.72, 0.13, 0.18), Color(1.0, 0.78, 0.15), 14, 16, 9, true))
	t.set_stylebox("disabled", "Button", make_button_style(Color(0.24, 0.27, 0.35, 0.86), Color(0.42, 0.46, 0.56, 0.72), 14, 16, 9, true))

	t.set_stylebox("panel", "PanelContainer", make_panel_style(Color(0.08, 0.13, 0.25, 0.92), Color(0.98, 0.84, 0.28, 0.92), 16, 3, 14, 10))

	var pb_bg := StyleBoxFlat.new()
	pb_bg.bg_color = Color(0.06, 0.09, 0.17, 0.92)
	pb_bg.border_color = Color(0.55, 0.72, 0.96, 0.58)
	pb_bg.set_border_width_all(2)
	pb_bg.set_corner_radius_all(8)
	t.set_stylebox("background", "ProgressBar", pb_bg)

	var pb_fill := StyleBoxFlat.new()
	pb_fill.bg_color = Color(0.18, 0.86, 1.0)
	pb_fill.set_corner_radius_all(6)
	t.set_stylebox("fill", "ProgressBar", pb_fill)

	_cached_theme = t
	return t
