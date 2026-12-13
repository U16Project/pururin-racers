extends RefCounted
## キーボードと標準ゲームパッドをレース画面で共通に扱う小さな入力部品。

const TouchPadInput := preload("res://scripts/input/touch_pad_input.gd")

const DEVICE := 0
const STICK_DEADZONE := 0.25
const TRIGGER_THRESHOLD := 0.5

## 引き金（L2・R2）が、今引かれているか。「引いた瞬間」を数えるために覚えておく。
static var _trigger_down := {}
static var _trigger_generation := -1

static func _options() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("PadInputOptions") if tree != null else null

## 本物のパッドと、画面の上の仮想パッドの、どちらが押されていても押したことにする。
static func button_down(button: int) -> bool:
	if TouchPadInput.button_down(button):
		return true
	var options := _options()
	return options.button_down(button) if options != null else Input.is_joy_button_pressed(DEVICE, button)

## 倒し方は、本物のパッドと仮想パッドのうち、大きく倒しているほうを使う。
static func axis_value(axis: int) -> float:
	var options := _options()
	var pad: float = options.axis_value(axis) if options != null else Input.get_joy_axis(DEVICE, axis)
	var touch := TouchPadInput.axis_value(axis)
	return touch if absf(touch) > absf(pad) else pad


static func line_axis() -> float:
	var axis := 0.0
	if button_down(JOY_BUTTON_DPAD_LEFT):
		axis -= 1.0
	if button_down(JOY_BUTTON_DPAD_RIGHT):
		axis += 1.0
	if not is_zero_approx(axis):
		return axis
	return _deadzone(TouchPadInput.axis_value(JOY_AXIS_LEFT_X))


static func notch_axis() -> float:
	var axis := 0.0
	if button_down(JOY_BUTTON_DPAD_UP):
		axis += 1.0
	if button_down(JOY_BUTTON_DPAD_DOWN):
		axis -= 1.0
	return axis


## コントローラーの4つのボタン（ひし形）に当たる、キーボードのキー。
## キーボードでも、同じひし形に並ぶ：S＝上（Y）、Z＝左（X）、X＝下（A）、C＝右（B）。左手で押し、右手は矢印キー。
const FACE_KEYS := {JOY_BUTTON_Y: KEY_S, JOY_BUTTON_X: KEY_Z, JOY_BUTTON_A: KEY_X, JOY_BUTTON_B: KEY_C}


## コントローラーのそのボタンに当たる、キーボードのキー。
static func face_key(button: JoyButton) -> Key:
	return FACE_KEYS[button]


## コントローラーのそのボタンか、それに当たるキーを、押した瞬間か（押しっぱなしの繰り返しは数えない）。
static func is_face_pressed(event: InputEvent, button: JoyButton) -> bool:
	return is_button_pressed(event, button) or _is_key_just_pressed(event, face_key(button))


## ブレーキ操作。押している間だけ制動し、ノッチ設定は変えない。
## ゲームパッドはAボタン。キーボードは、Aに当たるキー（X）か、スペース。
static func brake_pressed() -> bool:
	return (
		Input.is_physical_key_pressed(KEY_SPACE)
		or Input.is_physical_key_pressed(face_key(JOY_BUTTON_A))
		or button_down(JOY_BUTTON_A)
	)


## ダッシュ。押した瞬間だけ（押しっぱなしの繰り返しは数えない）。ゲームパッドはB、キーボードはBに当たるキー（C）。
static func is_dash_pressed(event: InputEvent) -> bool:
	return is_face_pressed(event, JOY_BUTTON_B)


## ブースト。押した瞬間だけ。ゲームパッドはX、キーボードはXに当たるキー（Z）。
static func is_boost_pressed(event: InputEvent) -> bool:
	return is_face_pressed(event, JOY_BUTTON_X)


static func _is_key_just_pressed(event: InputEvent, keycode: Key) -> bool:
	return event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == keycode


## カメラのスティックは本物のパッドだけ。タッチの左軸は走者のコース寄せ専用。
static func camera_stick(x_axis: JoyAxis, y_axis: JoyAxis) -> Vector2:
	var options := _options()
	if options != null:
		return Vector2(options.axis_value(x_axis), options.axis_value(y_axis)).limit_length()
	return Vector2(Input.get_joy_axis(DEVICE, x_axis), Input.get_joy_axis(DEVICE, y_axis)).limit_length()


## 追うぷるりんを、順位の前（-1）・後ろ（1）へ切り替える。
static func camera_follow_step(event: InputEvent) -> int:
	if is_button_pressed(event, JOY_BUTTON_LEFT_SHOULDER) or _is_key_just_pressed(event, KEY_COMMA):
		return -1
	if is_button_pressed(event, JOY_BUTTON_RIGHT_SHOULDER) or _is_key_just_pressed(event, KEY_PERIOD):
		return 1
	return 0


## 押している間の引き金。カメラではスライド、パドックでは回転に使う。引き金の深さを使い、Q・E は全押しと同じ。
static func camera_turn() -> Vector2:
	var left := maxf(0.0, axis_value(JOY_AXIS_TRIGGER_LEFT))
	var right := maxf(0.0, axis_value(JOY_AXIS_TRIGGER_RIGHT))
	left = left if left >= STICK_DEADZONE else 0.0
	right = right if right >= STICK_DEADZONE else 0.0
	return Vector2(maxf(left, float(Input.is_physical_key_pressed(KEY_Q))), maxf(right, float(Input.is_physical_key_pressed(KEY_E))))


static func is_button_pressed(event: InputEvent, button: JoyButton) -> bool:
	return event is InputEventJoypadButton and event.pressed and event.button_index == button


static func is_menu_pressed(event: InputEvent) -> bool:
	return is_button_pressed(event, JOY_BUTTON_START)


## メニューの決定（選んでいるボタンを押す）。ゲームパッドは A、キーボードはAに当たるキー（X）。Enter は、Godot の標準の決定。
static func is_accept_pressed(event: InputEvent) -> bool:
	return is_face_pressed(event, JOY_BUTTON_A)


## メニューの戻る・閉じる。ゲームパッドは B、キーボードはBに当たるキー（C）。Esc は、Godot の標準の戻る。
static func is_cancel_pressed(event: InputEvent) -> bool:
	return is_face_pressed(event, JOY_BUTTON_B)


## レース選択で、距離を1つ前（-1）・次（1）へ動かす。ゲームパッドの L1・R1。それ以外は 0。
static func distance_step(event: InputEvent) -> int:
	if is_button_pressed(event, JOY_BUTTON_LEFT_SHOULDER):
		return -1
	if is_button_pressed(event, JOY_BUTTON_RIGHT_SHOULDER):
		return 1
	return 0


## キャラ選択で、スロットの施錠・解錠を切り替える。ゲームパッドは SELECT、キーボードは L。
static func is_slot_lock_pressed(event: InputEvent) -> bool:
	return is_button_pressed(event, JOY_BUTTON_BACK) or _is_key_just_pressed(event, KEY_L)


## L2（-1）・R2（1）を引いた瞬間。キャラ選択の枠の上下と、作成コーナーの表情切り替えで使う。それ以外は 0。
## ゲームパッドは L2・R2（引いた瞬間だけ数える）、キーボードは PageUp・PageDown。
## 引き金の状態を覚えるので、1つの入力につき1回だけ呼ぶ。
static func slot_move_direction(event: InputEvent) -> int:
	var options := _options()
	if options != null and _trigger_generation != options.generation:
		_trigger_down.clear()
		_trigger_generation = options.generation
	if _is_key_just_pressed(event, KEY_PAGEUP):
		return -1
	if _is_key_just_pressed(event, KEY_PAGEDOWN):
		return 1
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		var down: bool = event.axis_value >= TRIGGER_THRESHOLD
		var was_down := bool(_trigger_down.get(event.axis, false))
		_trigger_down[event.axis] = down
		if down and not was_down:
			return -1 if event.axis == JOY_AXIS_TRIGGER_LEFT else 1
	return 0


## キャラ選択で、スロットを未選択にする。ゲームパッドはX、キーボードはXに当たるキー（Z）。
static func is_slot_clear_pressed(event: InputEvent) -> bool:
	return is_face_pressed(event, JOY_BUTTON_X)


## キャラ選択で、他のスロットのキャラを奪う。ゲームパッドはY、キーボードはYに当たるキー（S）。
static func is_slot_force_pressed(event: InputEvent) -> bool:
	return is_face_pressed(event, JOY_BUTTON_Y)


static func activate_focused_control(viewport: Viewport) -> bool:
	var focused := viewport.gui_get_focus_owner()
	return activate_control(focused)


## ゲームパッドの決定（A）で、選んでいるボタンを押す。切り替え式のボタンは、入・切を切り替える
## （どれか1つを選ぶ組のボタンは、入にするだけ）。マウスで押したときと同じく、どちらも「押した」の合図を出す。
static func activate_control(control: Control) -> bool:
	if not control is BaseButton or not control.is_visible_in_tree() or control.disabled:
		return false
	var button := control as BaseButton
	if button.toggle_mode:
		button.button_pressed = true if button.button_group != null else not button.button_pressed
	button.emit_signal("pressed")
	return true


## START などの近道で、カーソルの無いボタンを押す。先にカーソルをそのボタンへ移し、どれを押したか見えてから押す
## （その動きは ButtonFeel が受け持つ。画面のない起動では、すぐ押す）。押せないボタンなら false。
static func press_shortcut(control: Control) -> bool:
	if not control is BaseButton or not control.is_visible_in_tree() or (control as BaseButton).disabled:
		return false
	var feel := control.get_tree().root.get_node_or_null("ButtonFeel")
	if feel != null and bool(feel.call("press_shortcut", control)):
		return true
	return activate_control(control)


static func _deadzone(value: float) -> float:
	return value if absf(value) >= STICK_DEADZONE else 0.0
