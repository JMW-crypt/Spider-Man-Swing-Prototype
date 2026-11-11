extends Control

# On-screen controller overlay for recordings: a PS2-style pad that lights up
# whatever is physically pressed on the first connected controller, plus a
# short log of recent presses translated to their Ultimate Spider-Man meaning.
# Reads raw joypad state (not the InputMap), so it shows exactly what was hit.

const TRIGGER_THRESHOLD := 0.5
const STICK_DEADZONE := 0.15
const LOG_SIZE := 5
const LOG_LIFETIME := 4.0
const PANEL_SIZE := Vector2(300.0, 218.0)
const MARGIN := 14.0

const COLOR_PANEL := Color(0.03, 0.02, 0.08, 0.62)
const COLOR_IDLE := Color(1.0, 1.0, 1.0, 0.28)
const COLOR_LIT := Color(1.0, 1.0, 1.0, 1.0)
const COLOR_TEXT := Color(1.0, 1.0, 1.0, 0.9)
const COLOR_CROSS := Color(0.45, 0.65, 1.0)
const COLOR_CIRCLE := Color(1.0, 0.35, 0.38)
const COLOR_SQUARE := Color(1.0, 0.5, 0.85)
const COLOR_TRIANGLE := Color(0.35, 0.95, 0.6)

# What each button means in the PS2 USM layout (see tests/test_controller_layout.gd).
const BUTTON_NAMES := {
	JOY_BUTTON_A: "X",
	JOY_BUTTON_B: "O",
	JOY_BUTTON_X: "SQUARE",
	JOY_BUTTON_Y: "TRIANGLE",
	JOY_BUTTON_LEFT_SHOULDER: "L1",
	JOY_BUTTON_RIGHT_SHOULDER: "R1",
	JOY_BUTTON_BACK: "SELECT",
	JOY_BUTTON_START: "START",
	JOY_BUTTON_LEFT_STICK: "L3",
	JOY_BUTTON_RIGHT_STICK: "R3",
	JOY_BUTTON_DPAD_UP: "UP",
	JOY_BUTTON_DPAD_DOWN: "DOWN",
	JOY_BUTTON_DPAD_LEFT: "LEFT",
	JOY_BUTTON_DPAD_RIGHT: "RIGHT",
}
const BUTTON_MEANINGS := {
	JOY_BUTTON_A: "JUMP",
	JOY_BUTTON_B: "WALL / GRAB",
	JOY_BUTTON_X: "PUNCH / BOOST",
	JOY_BUTTON_Y: "KICK / CLIMB WEB",
	JOY_BUTTON_LEFT_SHOULDER: "WEB BEHIND (w/ R2)",
	JOY_BUTTON_RIGHT_SHOULDER: "DODGE",
	JOY_BUTTON_START: "PAUSE",
	JOY_BUTTON_BACK: "SELECT",
	JOY_BUTTON_RIGHT_STICK: "RECENTRE CAMERA",
}
const L2_MEANINGS := {
	JOY_BUTTON_X: "YANK & BASH",
	JOY_BUTTON_Y: "YANK & KICK",
	JOY_BUTTON_B: "WEB DIVE",
}

var device := -1
var buttons_down: Dictionary = {}
var left_stick := Vector2.ZERO
var right_stick := Vector2.ZERO
var l2 := 0.0
var r2 := 0.0
var l2_was_down := false
var r2_was_down := false
var press_log: Array = []  # [{"text": String, "time": float}]
var clock := 0.0
var last_state_key := ""

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = PANEL_SIZE
	_place()
	get_viewport().size_changed.connect(_place)

func _place() -> void:
	var viewport_size: Vector2 = get_viewport_rect().size
	position = Vector2(MARGIN, viewport_size.y - PANEL_SIZE.y - MARGIN)

func _process(delta: float) -> void:
	clock += delta
	_poll()
	var key := _state_key()
	var log_fading := not press_log.is_empty()
	if key != last_state_key or log_fading:
		last_state_key = key
		queue_redraw()

func _poll() -> void:
	var pads := Input.get_connected_joypads()
	device = pads[0] if not pads.is_empty() else -1
	if device < 0:
		return
	for button in BUTTON_NAMES:
		var down := Input.is_joy_button_pressed(device, button)
		if down and not buttons_down.get(button, false):
			_log_button(button)
		buttons_down[button] = down
	left_stick = _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
	right_stick = _stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
	l2 = clampf(Input.get_joy_axis(device, JOY_AXIS_TRIGGER_LEFT), 0.0, 1.0)
	r2 = clampf(Input.get_joy_axis(device, JOY_AXIS_TRIGGER_RIGHT), 0.0, 1.0)
	var l2_down := l2 > TRIGGER_THRESHOLD
	var r2_down := r2 > TRIGGER_THRESHOLD
	if r2_down and not r2_was_down:
		add_log(describe_r2_press(l2_down, buttons_down.get(JOY_BUTTON_LEFT_SHOULDER, false)))
	elif not r2_down and r2_was_down:
		add_log("R2 released  LET GO")
	if l2_down and not l2_was_down and not r2_down:
		add_log("L2  WEB (shot / modifier)")
	l2_was_down = l2_down
	r2_was_down = r2_down
	var expired := press_log.filter(func(entry): return clock - entry["time"] > LOG_LIFETIME)
	for entry in expired:
		press_log.erase(entry)

func _stick(axis_x: int, axis_y: int) -> Vector2:
	var value := Vector2(Input.get_joy_axis(device, axis_x), Input.get_joy_axis(device, axis_y))
	return Vector2.ZERO if value.length() < STICK_DEADZONE else value.limit_length(1.0)

func _log_button(button: int) -> void:
	if button >= JOY_BUTTON_DPAD_UP:
		return  # D-pad movement is visible on the pad; don't flood the log.
	add_log(describe_button(button, l2 > TRIGGER_THRESHOLD))

func describe_button(button: int, l2_held: bool) -> String:
	var button_name: String = BUTTON_NAMES.get(button, str(button))
	if l2_held and L2_MEANINGS.has(button):
		return "L2+%s  %s" % [button_name, L2_MEANINGS[button]]
	return ("%s  %s" % [button_name, BUTTON_MEANINGS.get(button, "")]).strip_edges()

func describe_r2_press(l2_held: bool, l1_held: bool) -> String:
	if l2_held:
		return "L2+R2  WEB ZIP"
	if l1_held:
		return "L1+R2  WEB BEHIND"
	return "R2  SWING"

func add_log(text: String) -> void:
	press_log.push_front({"text": text.strip_edges(), "time": clock})
	if press_log.size() > LOG_SIZE:
		press_log.resize(LOG_SIZE)

func _state_key() -> String:
	return "%d|%s|%s|%s|%.2f|%.2f" % [
		device, str(buttons_down.values()), str(left_stick.snapped(Vector2(0.05, 0.05))),
		str(right_stick.snapped(Vector2(0.05, 0.05))), l2, r2
	]

func _down(button: int) -> bool:
	return buttons_down.get(button, false)

func _draw() -> void:
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO, PANEL_SIZE), COLOR_PANEL)
	if device < 0:
		draw_string(font, Vector2(12.0, 26.0), "No controller connected", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, COLOR_IDLE)
		return
	# Shoulders and triggers.
	_trigger(Rect2(12.0, 8.0, 64.0, 14.0), "L2", l2)
	_shoulder(Rect2(12.0, 26.0, 64.0, 12.0), "L1", _down(JOY_BUTTON_LEFT_SHOULDER))
	_trigger(Rect2(224.0, 8.0, 64.0, 14.0), "R2", r2)
	_shoulder(Rect2(224.0, 26.0, 64.0, 12.0), "R1", _down(JOY_BUTTON_RIGHT_SHOULDER))
	# D-pad.
	var d := Vector2(44.0, 66.0)
	_dpad_arm(d + Vector2(0.0, -14.0), _down(JOY_BUTTON_DPAD_UP))
	_dpad_arm(d + Vector2(0.0, 14.0), _down(JOY_BUTTON_DPAD_DOWN))
	_dpad_arm(d + Vector2(-14.0, 0.0), _down(JOY_BUTTON_DPAD_LEFT))
	_dpad_arm(d + Vector2(14.0, 0.0), _down(JOY_BUTTON_DPAD_RIGHT))
	# Face buttons.
	var f := Vector2(256.0, 66.0)
	_face_triangle(f + Vector2(0.0, -16.0), _down(JOY_BUTTON_Y))
	_face_circle(f + Vector2(16.0, 0.0), _down(JOY_BUTTON_B))
	_face_cross(f + Vector2(0.0, 16.0), _down(JOY_BUTTON_A))
	_face_square(f + Vector2(-16.0, 0.0), _down(JOY_BUTTON_X))
	# Select / Start.
	_pill(Rect2(118.0, 58.0, 26.0, 10.0), "SEL", _down(JOY_BUTTON_BACK))
	_pill(Rect2(156.0, 58.0, 26.0, 10.0), "START", _down(JOY_BUTTON_START))
	# Sticks.
	_stick_widget(Vector2(108.0, 104.0), left_stick, _down(JOY_BUTTON_LEFT_STICK), "L")
	_stick_widget(Vector2(192.0, 104.0), right_stick, _down(JOY_BUTTON_RIGHT_STICK), "R")
	# Recent presses, newest first, fading out.
	var y := 144.0
	for entry in press_log:
		var age: float = clock - entry["time"]
		var alpha := clampf(1.0 - (age - LOG_LIFETIME * 0.5) / (LOG_LIFETIME * 0.5), 0.0, 1.0)
		draw_string(font, Vector2(12.0, y), entry["text"], HORIZONTAL_ALIGNMENT_LEFT, -1, 14,
			Color(COLOR_TEXT, COLOR_TEXT.a * alpha))
		y += 15.0

func _trigger(rect: Rect2, label: String, amount: float) -> void:
	draw_rect(rect, COLOR_IDLE, false, 1.5)
	if amount > 0.02:
		var fill := Color(COLOR_LIT, 0.35 + 0.65 * amount)
		draw_rect(Rect2(rect.position, Vector2(rect.size.x * amount, rect.size.y)), fill)
	var text_color := Color.BLACK if amount > 0.5 else COLOR_TEXT
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(4.0, 11.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, text_color)

func _shoulder(rect: Rect2, label: String, lit: bool) -> void:
	if lit:
		draw_rect(rect, COLOR_LIT)
	else:
		draw_rect(rect, COLOR_IDLE, false, 1.5)
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(4.0, 10.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10,
		Color.BLACK if lit else COLOR_TEXT)

func _pill(rect: Rect2, label: String, lit: bool) -> void:
	_shoulder(rect, "", lit)
	draw_string(ThemeDB.fallback_font, rect.position + Vector2(0.0, -2.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 9, COLOR_TEXT)

func _dpad_arm(center: Vector2, lit: bool) -> void:
	var rect := Rect2(center - Vector2(6.0, 6.0), Vector2(12.0, 12.0))
	if lit:
		draw_rect(rect, COLOR_LIT)
	else:
		draw_rect(rect, COLOR_IDLE, false, 1.5)

func _face_bg(center: Vector2, color: Color, lit: bool) -> Color:
	if lit:
		draw_circle(center, 10.0, color)
		return Color.WHITE
	draw_arc(center, 10.0, 0.0, TAU, 20, COLOR_IDLE, 1.5)
	return color

func _face_triangle(c: Vector2, lit: bool) -> void:
	var col := _face_bg(c, COLOR_TRIANGLE, lit)
	draw_polyline(PackedVector2Array([c + Vector2(0, -5), c + Vector2(5, 4), c + Vector2(-5, 4), c + Vector2(0, -5)]), col, 1.8)

func _face_circle(c: Vector2, lit: bool) -> void:
	var col := _face_bg(c, COLOR_CIRCLE, lit)
	draw_arc(c, 5.0, 0.0, TAU, 16, col, 1.8)

func _face_cross(c: Vector2, lit: bool) -> void:
	var col := _face_bg(c, COLOR_CROSS, lit)
	draw_line(c + Vector2(-4, -4), c + Vector2(4, 4), col, 1.8)
	draw_line(c + Vector2(4, -4), c + Vector2(-4, 4), col, 1.8)

func _face_square(c: Vector2, lit: bool) -> void:
	var col := _face_bg(c, COLOR_SQUARE, lit)
	draw_rect(Rect2(c - Vector2(4, 4), Vector2(8, 8)), col, false, 1.8)

func _stick_widget(center: Vector2, value: Vector2, clicked: bool, label: String) -> void:
	draw_arc(center, 20.0, 0.0, TAU, 28, COLOR_IDLE, 1.5)
	var dot := center + value * 15.0
	var active := clicked or value != Vector2.ZERO
	if value != Vector2.ZERO:
		draw_line(center, dot, Color(COLOR_LIT, 0.5), 1.5)
	draw_circle(dot, 7.0, COLOR_LIT if active else COLOR_IDLE)
	if clicked:
		draw_arc(center, 23.0, 0.0, TAU, 28, COLOR_LIT, 2.0)
	draw_string(ThemeDB.fallback_font, center + Vector2(-3.0, 4.0) + value * 15.0, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10,
		Color.BLACK if active else COLOR_TEXT)
