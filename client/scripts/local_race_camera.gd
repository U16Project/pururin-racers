extends Camera3D
## 本番・VTRで共通の追うカメラ。VTRだけ自由カメラへ切り替えられる。
## 左で距離・回転、右で向き、引き金でスライド。それぞれのずれを独立して保持する。

const CameraConfig := preload("res://scripts/config/race_camera_config.gd")
const RaceControllerInput := preload("res://scripts/input/race_controller_input.gd")

signal follow_step_requested(step: int)
signal return_player_requested

enum View { DEFAULT, FAR, OVERHEAD }

## 各視点の、後ろへの距離・高さ（m）。
const VIEW_SETTINGS := {
	View.DEFAULT: {"back": 6.0, "height": 3.0},
	View.FAR: {"back": 12.0, "height": 4.0},
	View.OVERHEAD: {"back": 27.0, "height": 13.0},
}
const VIEW_ORDER := [View.DEFAULT, View.FAR, View.OVERHEAD]
## 画面に出す視点の名前。
const VIEW_NAMES := {View.DEFAULT: "通常視点", View.FAR: "遠め視点", View.OVERHEAD: "上方視点"}
## L1・R1の同時押しを待つ時間。
const FOLLOW_CHORD_SECONDS := 0.15
## 追う視点で見る点の高さ（走者の足元から）。
const LOOK_TARGET_HEIGHT_M := 0.6
## ゴール後：回り込みを始めるまでの秒数、後ろから前へ回り込む秒数、そのあと回り続ける速さ（度/秒）。
const GOAL_VIEW_DELAY_S := 1.5
const GOAL_SWING_SECONDS := 2.0
const GOAL_ORBIT_DEG_PER_S := 20.0
const BACK_MIN_M := 0.0
const BACK_MAX_M := 40.0
const LATERAL_MAX_M := 12.0

var view: View = View.DEFAULT
var _target: Node3D
## レースの進行側が、操作を受けてよい場面かを答える。
var input_allowed: Callable
var _pending_follow_step := 0
var _pending_follow_at := 0.0
## キーボードでの微調整（視点ごとの基準に足す）。
var _back_offset := 0.0
var _lateral_offset := 0.0
var _yaw_offset := 0.0
## 追っている走者がゴールしてからの秒数（ゴール前は0）。
var _goal_seconds := 0.0
## 自由カメラの間も、追う視点のずれはそのまま保管する。
var replay_enabled := false
var replay_free := false
var _look_offset := Vector2.ZERO
var _free_entry_position := Vector3.ZERO
var _free_entry_basis := Basis.IDENTITY


func _ready() -> void:
	current = true


func set_follow_target(node: Node3D, seconds_since_goal: float = 0.0) -> void:
	_target = node
	_goal_seconds = maxf(seconds_since_goal, 0.0) if _target_finished() else 0.0
	_apply()


func accepts_input() -> bool:
	return current and input_allowed.is_valid() and bool(input_allowed.call())


## 順位表の隣のぷるりんを選ぶ。端は回り込む。
static func adjacent_target(ordered: Array, target: Node3D, step: int) -> Node3D:
	var index := ordered.find(target)
	if ordered.is_empty() or index < 0:
		return target
	return ordered[posmod(index + step, ordered.size())]


## 片方だけなら少し待つ。反対側が間に合えば、切り替えず自分へ戻す。
func queue_follow_step(step: int, now: float) -> void:
	if _pending_follow_step == -step and now - _pending_follow_at <= FOLLOW_CHORD_SECONDS:
		_pending_follow_step = 0
		return_player_requested.emit()
		return
	advance_follow_selection(now)
	if _pending_follow_step == 0:
		_pending_follow_step = step
		_pending_follow_at = now


func advance_follow_selection(now: float) -> void:
	if _pending_follow_step != 0 and now - _pending_follow_at > FOLLOW_CHORD_SECONDS:
		var step := _pending_follow_step
		_pending_follow_step = 0
		follow_step_requested.emit(step)


func clear_pending_follow() -> void:
	_pending_follow_step = 0


func _unhandled_input(event: InputEvent) -> void:
	if replay_enabled:
		return # VTRのイベントは進行側で一度だけ振り分ける。
	if _camera_input(event):
		get_viewport().set_input_as_handled()


static func _is_key(event: InputEvent, keycode: Key) -> bool:
	return event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == keycode


## 視点を順番に切り替える。
static func next_view(current_view: View) -> View:
	var index := VIEW_ORDER.find(current_view)
	return VIEW_ORDER[(index + 1) % VIEW_ORDER.size()]


func _set_view(next: View) -> void:
	view = next
	_apply()


func _reset_adjustment() -> void:
	_back_offset = 0.0
	_lateral_offset = 0.0
	_yaw_offset = 0.0
	_look_offset = Vector2.ZERO


func _process(delta: float) -> void:
	if not replay_enabled and input_allowed.is_valid() and bool(input_allowed.call()):
		advance_goal_view(delta)
	if accepts_input():
		_process_controls(delta)
	else:
		clear_pending_follow()
	_apply()


## ゴールしてからの秒数を進める（ゴール前は0に戻す）。
func advance_goal_view(delta: float) -> void:
	_goal_seconds = _goal_seconds + delta if _target_finished() else 0.0


func _target_finished() -> bool:
	return _target != null and _target.has_method("is_finished") and bool(_target.call("is_finished"))


## ゴール後、走者のまわりを回る角度（ラジアン。0が真後ろ、PI が真正面）。
## 少し待ってから、前へ回り込み、そのあとは同じ向きへ、ゆっくり回り続ける。
static func goal_orbit_angle(seconds_since_goal: float) -> float:
	var swing := seconds_since_goal - GOAL_VIEW_DELAY_S
	if swing <= 0.0:
		return 0.0
	if swing < GOAL_SWING_SECONDS:
		return PI * smoothstep(0.0, 1.0, swing / GOAL_SWING_SECONDS)
	return PI + deg_to_rad(GOAL_ORBIT_DEG_PER_S) * (swing - GOAL_SWING_SECONDS)


func _apply() -> void:
	if replay_free or _target == null:
		return
	var forward := -_target.global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized() if forward.length_squared() > 0.0001 else Vector3.FORWARD
	_apply_view(forward)


func _apply_view(forward: Vector3) -> void:
	var settings: Dictionary = VIEW_SETTINGS[view]
	# ゴール後は、走者のまわりを回る。
	var orbit := goal_orbit_angle(_goal_seconds) + _yaw_offset
	if orbit != 0.0:
		forward = (Basis(Vector3.UP, orbit) * forward).normalized()
	var back := clampf(float(settings["back"]) + _back_offset, BACK_MIN_M, BACK_MAX_M)
	var right := forward.cross(Vector3.UP).normalized()
	global_position = _target.global_position - forward * back + Vector3.UP * float(settings["height"])
	var direction := (_target.global_position + Vector3.UP * LOOK_TARGET_HEIGHT_M - global_position).normalized()
	# 真下を見るとき（上空で真上に来たとき）でも、向きが決まるようにする。
	var up := Vector3.UP if absf(direction.dot(Vector3.UP)) < 0.999 else forward
	look_at(global_position + direction, up)
	rotation = Vector3(clampf(rotation.x + _look_offset.y, -_pitch_limit(), _pitch_limit()), rotation.y + _look_offset.x, 0.0)
	# 向きはスライドする前の位置から求める。右スティックを動かしても位置は変わらない。
	global_position += right * _lateral_offset


func enable_replay() -> void:
	replay_enabled = true
	reset_replay_camera()


## 導入へ戻るときは、追うカメラの通常視点からやり直す。
func reset_replay_camera() -> void:
	replay_free = false
	_reset_adjustment()
	_set_view(View.DEFAULT)


func replay_input(event: InputEvent) -> bool:
	if not replay_enabled or not accepts_input():
		return false
	if RaceControllerInput.is_face_pressed(event, JOY_BUTTON_X):
		clear_pending_follow()
		replay_free = not replay_free
		if replay_free:
			_free_entry_position = global_position
			_free_entry_basis = global_basis
		else:
			_apply() # 追う視点は、入る前のずれを保ったまま現在のぷるりんへ戻る。
		return true
	return _camera_input(event)


func _camera_input(event: InputEvent) -> bool:
	if not accepts_input():
		clear_pending_follow()
		return false
	if event is InputEventKey and (event.shift_pressed or Input.is_key_pressed(KEY_SHIFT)) and event.physical_keycode in [KEY_W, KEY_A, KEY_S, KEY_D]:
		return true # Shift+S はYとして扱わない。
	if RaceControllerInput.is_face_pressed(event, JOY_BUTTON_Y):
		if not replay_free:
			_set_view(next_view(view))
		return true
	if RaceControllerInput.is_button_pressed(event, JOY_BUTTON_LEFT_STICK) or _is_key(event, KEY_F):
		if replay_free:
			global_position = _free_entry_position
		else:
			_back_offset = 0.0
			_yaw_offset = 0.0
			_apply()
		return true
	if RaceControllerInput.is_button_pressed(event, JOY_BUTTON_RIGHT_STICK) or _is_key(event, KEY_R):
		if replay_free:
			global_basis = _free_entry_basis
		else:
			_look_offset = Vector2.ZERO
			_apply()
		return true
	var step := RaceControllerInput.camera_follow_step(event)
	if step != 0:
		if not replay_free:
			queue_follow_step(step, Time.get_ticks_usec() / 1000000.0)
		return true # 自由カメラのL1・R1は、押している間の上下移動。
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		_rotate_look(-event.relative * CameraConfig.number("camera_mouse_rad_per_pixel"))
		_apply()
		return true
	return false


func _pitch_limit() -> float:
	return deg_to_rad(CameraConfig.number("camera_pitch_limit_deg"))


func _rotate_look(amount: Vector2) -> void:
	if replay_free:
		rotation = Vector3(clampf(rotation.x + amount.y, -_pitch_limit(), _pitch_limit()), rotation.y + amount.x, 0.0)
	else:
		_look_offset.x += amount.x
		_look_offset.y = clampf(_look_offset.y + amount.y, -_pitch_limit(), _pitch_limit())


func _stick(x_axis: JoyAxis, y_axis: JoyAxis) -> Vector2:
	var stick := RaceControllerInput.camera_stick(x_axis, y_axis)
	return stick if stick.length() >= CameraConfig.number("camera_deadzone") else Vector2.ZERO


func _process_controls(delta: float) -> void:
	var movement := _stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
	if Input.is_key_pressed(KEY_SHIFT):
		movement += Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	movement = movement.limit_length()
	_rotate_look(-_stick(JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y) * CameraConfig.number("camera_turn_radps") * delta)
	var speed := CameraConfig.number("camera_move_mps")
	var triggers := RaceControllerInput.camera_turn()
	if replay_free:
		var horizontal := Basis(Vector3.UP, rotation.y)
		var slide := 0.0 if triggers.x > 0.0 and triggers.y > 0.0 else triggers.y - triggers.x
		global_position += horizontal * Vector3(movement.x + slide, 0.0, movement.y) * CameraConfig.number("camera_free_move_mps") * delta
		var down := RaceControllerInput.button_down(JOY_BUTTON_LEFT_SHOULDER) or Input.is_physical_key_pressed(KEY_COMMA)
		var up := RaceControllerInput.button_down(JOY_BUTTON_RIGHT_SHOULDER) or Input.is_physical_key_pressed(KEY_PERIOD)
		global_position.y = maxf(CameraConfig.number("camera_min_height_m"), global_position.y + (float(up) - float(down)) * CameraConfig.number("camera_vertical_mps") * delta)
	else:
		if not is_zero_approx(movement.y):
			var base_back := float(VIEW_SETTINGS[view]["back"])
			_back_offset = clampf(base_back + _back_offset + movement.y * speed * delta, BACK_MIN_M, BACK_MAX_M) - base_back
		_yaw_offset += movement.x * CameraConfig.number("camera_turn_radps") * delta
		if triggers.x > 0.0 and triggers.y > 0.0:
			_lateral_offset = 0.0
		else:
			_lateral_offset = clampf(_lateral_offset + (triggers.y - triggers.x) * speed * delta, -LATERAL_MAX_M, LATERAL_MAX_M)
		advance_follow_selection(Time.get_ticks_usec() / 1000000.0)
