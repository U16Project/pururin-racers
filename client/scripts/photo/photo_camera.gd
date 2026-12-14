extends RefCounted
## 撮影専用の入力。既存の InputMap とレース入力には手を加えない。
const RaceInput := preload("res://scripts/input/race_controller_input.gd")
var navigating := true
var settings: Dictionary

func _init(values: Dictionary) -> void:
	settings = values

func event(event_value: InputEvent, camera: Camera3D) -> void:
	if event_value is InputEventMouseMotion and Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
		turn(camera, -event_value.relative * float(settings["mouse_rad_per_pixel"]))

func turn(camera: Camera3D, amount: Vector2) -> void:
	camera.rotation.y += amount.x
	var limit := deg_to_rad(float(settings["pitch_limit_deg"]))
	camera.rotation.x = clampf(camera.rotation.x + amount.y, -limit, limit)

func axis(device: int, index: JoyAxis) -> float:
	var value := Input.get_joy_axis(device, index)
	return 0.0 if absf(value) < float(settings["stick_deadzone"]) else value

## 移動の速さ（m/秒）。fast は「速い」、faster は「さらに倍速」（速いの、さらに倍）。
func speed(fast: bool, faster: bool) -> float:
	var result := float(settings["move_m_per_s"])
	if fast or faster:
		result *= float(settings["fast_multiplier"])
	if faster:
		result *= float(settings["faster_multiplier"])
	return result

## パッドは RT を押している間＝速い、LT と RT を同時に押している間＝さらに倍速。
## キーボードは Shift を押している間＝速い、Shift と Ctrl を同時に押している間＝さらに倍速。
func step(camera: Camera3D, delta: float, keyboard_allowed: bool) -> void:
	var movement := Vector3.ZERO
	var fast := false
	var faster := false
	if keyboard_allowed:
		movement = Vector3(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
		fast = Input.is_physical_key_pressed(KEY_SHIFT)
		faster = fast and Input.is_physical_key_pressed(KEY_CTRL)
	if navigating and not Input.get_connected_joypads().is_empty():
		var device: int = Input.get_connected_joypads()[0]
		movement.x += axis(device, JOY_AXIS_LEFT_X)
		movement.z += axis(device, JOY_AXIS_LEFT_Y)
		movement.y += float(Input.is_joy_button_pressed(device, JOY_BUTTON_RIGHT_SHOULDER)) - float(Input.is_joy_button_pressed(device, JOY_BUTTON_LEFT_SHOULDER))
		turn(camera, -Vector2(axis(device, JOY_AXIS_RIGHT_X), axis(device, JOY_AXIS_RIGHT_Y)) * float(settings["pad_turn_rad_per_s"]) * delta)
		# 引き金は、レースと同じ読み方（パッドの設定の補正込み）で、半分より深く引いたら押したことにする。
		var right_trigger := RaceInput.axis_value(JOY_AXIS_TRIGGER_RIGHT) >= RaceInput.TRIGGER_THRESHOLD
		var left_trigger := RaceInput.axis_value(JOY_AXIS_TRIGGER_LEFT) >= RaceInput.TRIGGER_THRESHOLD
		fast = fast or right_trigger
		faster = faster or (right_trigger and left_trigger)
	var move_speed := speed(fast, faster)
	var direction := camera.basis * Vector3(movement.x, 0.0, movement.z) + Vector3.UP * movement.y
	camera.position += direction.limit_length() * move_speed * delta
