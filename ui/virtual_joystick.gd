extends Control

signal steer_changed(value: float)

@export var max_radius: float = 54.0

var _dragging: bool = false
var _touch_index: int = -1
var _knob_offset: Vector2 = Vector2.ZERO
var _steer_value: float = 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(150, 150)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _gui_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed and _touch_index == -1:
			_touch_index = event.index
			_dragging = true
			_update_knob(event.position)
			accept_event()
		elif not event.pressed and event.index == _touch_index:
			_reset_knob()
			accept_event()
	elif event is InputEventScreenDrag and event.index == _touch_index:
		_update_knob(event.position)
		accept_event()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			_update_knob(event.position)
			accept_event()
		else:
			_reset_knob()
			accept_event()
	elif event is InputEventMouseMotion and _dragging and _touch_index == -1:
		_update_knob(event.position)
		accept_event()


func _update_knob(local_pos: Vector2) -> void:
	var center := size * 0.5
	var delta := local_pos - center
	if delta.length() > max_radius:
		delta = delta.normalized() * max_radius
	_knob_offset = delta
	# Right = +1, Left = -1 (toy_car subtracts touch_steer from left-right)
	_steer_value = clampf(delta.x / max_radius, -1.0, 1.0)
	steer_changed.emit(_steer_value)
	queue_redraw()


func _reset_knob() -> void:
	_dragging = false
	_touch_index = -1
	_knob_offset = Vector2.ZERO
	_steer_value = 0.0
	steer_changed.emit(0.0)
	queue_redraw()


func _draw() -> void:
	var center := size * 0.5
	var outer_r := minf(size.x, size.y) * 0.46
	draw_circle(center, outer_r, Color(0.10, 0.14, 0.24, 0.58))
	draw_arc(center, outer_r, 0.0, TAU, 36, Color(1.0, 0.85, 0.24, 0.92), 4.0, true)
	# Inner guide arrows
	draw_circle(center + _knob_offset, outer_r * 0.42, Color(0.96, 0.28, 0.22, 0.92))
	draw_arc(center + _knob_offset, outer_r * 0.42, 0.0, TAU, 24, Color(1.0, 0.95, 0.72, 0.95), 3.0, true)
