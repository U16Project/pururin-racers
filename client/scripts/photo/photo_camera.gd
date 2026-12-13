extends RefCounted
## 撮影専用の入力。既存の InputMap とレース入力には手を加えない。
var fast := false
var navigating := true
var settings: Dictionary

func _init(values: Dictionary) -> void:
	settings = values

func event(event_value: InputEvent, camera: Camera3D) -> void:
	if event_value is InputEventJoypadButton and event_value.pressed:
		if event_value.button_index == JOY_BUTTON_LEFT_STICK:
			fast = not fast
	if event_value is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		turn(camera, -event_value.relative * float(settings["mouse_rad_per_pixel"]))

func turn(camera: Camera3D, amount: Vector2) -> void:
	camera.rotation.y += amount.x
	var limit := deg_to_rad(float(settings["pitch_limit_deg"]))
	camera.rotation.x = clampf(camera.rotation.x + amount.y, -limit, limit)

func axis(device: int, index: JoyAxis) -> float:
	var value := Input.get_joy_axis(device, index)
	return 0.0 if absf(value) < float(settings["stick_deadzone"]) else value

func step(camera: Camera3D, delta: float, keyboard_allowed: bool) -> void:
	var movement := Vector3.ZERO
	if keyboard_allowed:
		movement = Vector3(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if navigating and not Input.get_connected_joypads().is_empty():
		var device: int = Input.get_connected_joypads()[0]
		movement.x += axis(device, JOY_AXIS_LEFT_X)
		movement.z += axis(device, JOY_AXIS_LEFT_Y)
		movement.y += float(Input.is_joy_button_pressed(device, JOY_BUTTON_RIGHT_SHOULDER)) - float(Input.is_joy_button_pressed(device, JOY_BUTTON_LEFT_SHOULDER))
		movement.y += maxf(axis(device, JOY_AXIS_TRIGGER_RIGHT), 0.0) - maxf(axis(device, JOY_AXIS_TRIGGER_LEFT), 0.0)
		turn(camera, -Vector2(axis(device, JOY_AXIS_RIGHT_X), axis(device, JOY_AXIS_RIGHT_Y)) * float(settings["pad_turn_rad_per_s"]) * delta)
	var speed := float(settings["move_m_per_s"])
	if fast or (keyboard_allowed and Input.is_physical_key_pressed(KEY_SHIFT)):
		speed *= float(settings["fast_multiplier"])
	var direction := camera.basis * Vector3(movement.x, 0.0, movement.z) + Vector3.UP * movement.y
	camera.position += direction.limit_length() * speed * delta
