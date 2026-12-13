extends CanvasLayer
## Global Landscape Orientation Guard for phones & narrow portrait viewports.
## Shows a clean "Rotate to Landscape" prompt whenever viewport height > width,
## pausing gameplay cleanly until the device is rotated back to landscape.

var _overlay: ColorRect
var _is_portrait_blocked: bool = false
var _was_paused_before_portrait: bool = false
var _last_size: Vector2 = Vector2.ZERO


class RotatePhoneGraphic extends Control:
	var _t: float = 0.0

	func _ready() -> void:
		custom_minimum_size = Vector2(160, 110)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(delta: float) -> void:
		if is_visible_in_tree():
			_t += delta
			queue_redraw()

	func _draw() -> void:
		var c := size * 0.5
		# Animated rotation between portrait (0 rad) and landscape (-PI/2 rad)
		var phase := fmod(_t, 2.4)
		var ang := 0.0
		if phase < 1.0:
			var s := clampf(phase / 0.85, 0.0, 1.0)
			s = s * s * (3.0 - 2.0 * s)
			ang = -PI * 0.5 * s
		elif phase < 1.8:
			ang = -PI * 0.5
		else:
			var s := clampf((phase - 1.8) / 0.6, 0.0, 1.0)
			ang = -PI * 0.5 * (1.0 - s)

		# Subtle circular guide arc
		draw_arc(c, 48.0, -PI * 0.85, -PI * 0.15, 24, Color(0.24, 0.88, 1.0, 0.55), 3.0, true)
		# Arrowhead at left end of arc
		var tip := c + Vector2(cos(-PI * 0.85), sin(-PI * 0.85)) * 48.0
		draw_circle(tip, 4.5, Color(0.24, 0.92, 1.0, 0.92))

		# Draw rotating phone outline
		var pw := 34.0
		var ph := 60.0
		var corners := [
			Vector2(-pw * 0.5, -ph * 0.5),
			Vector2(pw * 0.5, -ph * 0.5),
			Vector2(pw * 0.5, ph * 0.5),
			Vector2(-pw * 0.5, ph * 0.5),
		]
		var pts := PackedVector2Array()
		for p in corners:
			pts.append(c + p.rotated(ang))
		draw_colored_polygon(pts, Color(0.10, 0.17, 0.30, 0.96))
		var closed := PackedVector2Array(pts)
		closed.append(pts[0])
		draw_polyline(closed, Color(1.0, 0.86, 0.24, 1.0), 3.5, true)

		# Inner screen rectangle
		var sw := 26.0
		var sh := 44.0
		var spts := PackedVector2Array()
		for p in [
			Vector2(-sw * 0.5, -sh * 0.5),
			Vector2(sw * 0.5, -sh * 0.5),
			Vector2(sw * 0.5, sh * 0.5),
			Vector2(-sw * 0.5, sh * 0.5),
		]:
			spts.append(c + p.rotated(ang))
		draw_colored_polygon(spts, Color(0.16, 0.42, 0.72, 0.92))

		# Home bar indicator
		var bar_a := c + Vector2(-7.0, ph * 0.38).rotated(ang)
		var bar_b := c + Vector2(7.0, ph * 0.38).rotated(ang)
		draw_line(bar_a, bar_b, Color(0.85, 0.92, 1.0, 0.85), 2.5, true)


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_overlay()
	get_viewport().size_changed.connect(_check_orientation)
	_check_orientation()


func _process(_delta: float) -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var sz := vp.get_visible_rect().size
	if sz != _last_size:
		_check_orientation()


func _build_overlay() -> void:
	_overlay = ColorRect.new()
	_overlay.name = "RotateOverlay"
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_overlay.color = Color(0.04, 0.07, 0.15, 0.99)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_overlay.visible = false
	add_child(_overlay)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 40)
	margin.add_theme_constant_override("margin_right", 40)
	margin.add_theme_constant_override("margin_top", 40)
	margin.add_theme_constant_override("margin_bottom", 40)
	_overlay.add_child(margin)

	var center := CenterContainer.new()
	margin.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(680, 0)
	card.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.09, 0.14, 0.27, 0.98),
		Color(1.0, 0.86, 0.26, 0.95),
		28, 4, 42, 42
	))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 22)
	vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	card.add_child(vbox)

	var icon_wrap := CenterContainer.new()
	vbox.add_child(icon_wrap)
	var graphic := RotatePhoneGraphic.new()
	graphic.custom_minimum_size = Vector2(200, 140)
	icon_wrap.add_child(graphic)

	var title := Label.new()
	title.text = "ROTATE TO LANDSCAPE"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_font_override("font", UITheme.get_display_font())
	title.add_theme_font_size_override("font_size", 46)
	title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.22))
	title.add_theme_color_override("font_outline_color", Color(0.04, 0.06, 0.14, 0.95))
	title.add_theme_constant_override("outline_size", 8)
	vbox.add_child(title)

	var desc := Label.new()
	desc.text = "Turn your phone sideways to race in widescreen landscape with two-thumb controls."
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	desc.add_theme_font_override("font", UITheme.get_body_font())
	desc.add_theme_font_size_override("font_size", 26)
	desc.add_theme_color_override("font_color", Color(0.92, 0.96, 1.0))
	vbox.add_child(desc)

	var badge := PanelContainer.new()
	badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	badge.add_theme_stylebox_override("panel", UITheme.make_panel_style(
		Color(0.12, 0.24, 0.42, 0.95),
		Color(0.24, 0.88, 1.0, 0.85),
		14, 2, 22, 10
	))
	vbox.add_child(badge)

	var badge_lbl := Label.new()
	badge_lbl.text = "LEFT STEER  •  RIGHT DRIFT & BOOST"
	badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_lbl.add_theme_font_override("font", UITheme.get_body_font())
	badge_lbl.add_theme_font_size_override("font_size", 22)
	badge_lbl.add_theme_color_override("font_color", Color(0.55, 0.94, 1.0))
	badge.add_child(badge_lbl)


func _check_orientation() -> void:
	var vp := get_viewport()
	if vp == null:
		return
	var sz := vp.get_visible_rect().size
	_last_size = sz
	if sz.x <= 0.0 or sz.y <= 0.0:
		return

	var is_portrait := (sz.y > sz.x * 1.04)
	if is_portrait and not _is_portrait_blocked:
		_is_portrait_blocked = true
		_was_paused_before_portrait = get_tree().paused
		get_tree().paused = true
		PillowfortGamepad.clear_controls()
		_overlay.visible = true
	elif not is_portrait and _is_portrait_blocked:
		_is_portrait_blocked = false
		_overlay.visible = false
		get_tree().paused = _was_paused_before_portrait
		var cur := get_tree().current_scene
		if cur != null and not get_tree().paused and cur.has_method("_configure_platform_gamepad"):
			cur.call("_configure_platform_gamepad")
