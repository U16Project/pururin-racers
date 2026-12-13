extends Control
## カーソルのある部品に重ねる見た目（ButtonFeel が、カーソルが乗ったときに付ける）。2026-12-08、見本の「案4＋文字」。
## ・枠のまわりを、光の帯が同じ速さでぐるっと回り続ける（しっぽの透明 → 黄 → 先の白 → 透明）。
## ・ボタンは全体を明るくし、文字を少し大きくしたり戻したりする（文字だけに見えるボタンは、明るくせず、文字を黄色にする）。
## カーソルが外れたら、毎コマ自分で気づいて、元に戻してから消える（付けた側が片づけ忘れても、残らない）。

const NODE_NAME := "FocusEffect"
const MenuStyle := preload("res://scripts/menu/menu_style.gd")
## 光の帯：1周の秒数・太さ・長さ（枠1周のうちの割合）・部品のふちから帯の真ん中までの幅。
const LAP_S := 1.6
const WIDTH := 5.0
const BAND := 140.0 / 360.0
const GROW := 3.5
## 帯の中の色の並び（しっぽ 0 → 先 1）。
const STOPS := [[0.0, Color(1.0, 0.847, 0.302, 0.0)], [0.57, Color(1.0, 0.847, 0.302, 1.0)], [0.86, Color(1.0, 1.0, 1.0, 1.0)], [1.0, Color(1.0, 1.0, 1.0, 0.0)]]
const STEP_PX := 3.0
const CORNER_STEPS := 8
## 明るさと、文字の大きさ（大きくするのに PULSE_S、戻すのに PULSE_S）。
const BRIGHT := Color(1.22, 1.22, 1.22, 1.0)
const TEXT_SCALE := 1.04
const PULSE_S := 1.1
## ボタン自身の文字は大きさを変えられないので、同じ文字の札を重ねて、それを大きくする。下の文字は、色を透明にして隠す。
const HIDDEN_TEXT_STATES := ["font_color", "font_focus_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_outline_color"]

var _target: Control
var _time := 0.0
var _ring := false
var _bright := false
var _radius := 12.0
var _grow := GROW
var _text_label: Label
var _labels: Array[WeakRef] = []
var _saved_colors := {}
var _restored := false
var _points: PackedVector2Array
var _lengths: PackedFloat32Array
var _path_size := Vector2(-1.0, -1.0)


## その部品に付ける（もう付いていれば、何もしない）。
static func attach(target: Control) -> void:
	if target.has_meta(NODE_NAME):
		return
	var effect: Control = load("res://scripts/menu/focus_effect.gd").new()
	effect.name = NODE_NAME
	effect.set("_target", target)
	target.set_meta(NODE_NAME, true)
	target.add_child(effect, false, Node.INTERNAL_MODE_BACK)


## カーソルのある間の、ふだんの明るさ（押したときの光り方が終わったら、ここへ戻す）。
static func rest_modulate(target: Control) -> Color:
	return BRIGHT if target.has_meta(NODE_NAME) and target is BaseButton and not target.has_meta(MenuStyle.FOCUS_KEEP_COLOR_META) else Color.WHITE


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var focus := _target.get_theme_stylebox("focus") as StyleBoxFlat
	_ring = focus != null and focus.border_color.is_equal_approx(MenuStyle.COLOR_FOCUS_RING)
	var normal := _target.get_theme_stylebox("normal") as StyleBoxFlat
	if normal != null:
		_radius = float(normal.corner_radius_top_left)
	elif focus != null:
		_radius = float(focus.corner_radius_top_left)
	# 中を切り取る部品では、帯が切れないよう、ふちの内側を回す。
	if _target.clip_contents:
		_grow = -GROW
	if not _target is BaseButton:
		return
	_bright = not _target.has_meta(MenuStyle.FOCUS_KEEP_COLOR_META)
	if _bright:
		_target.modulate = BRIGHT
	_add_text_label()
	# 折り返す文（カードの説明など）は大きくしない（横にはみ出して、カードの外へ出るため）。
	for label: Label in _target.find_children("*", "Label", true, false):
		if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
			_labels.append(weakref(label))
	if _text_label != null:
		_labels.append(weakref(_text_label))


func _add_text_label() -> void:
	if _target.get_class() != "Button":
		return
	var button := _target as Button
	if button.text.is_empty() or button.icon != null:
		return
	var label := Label.new()
	label.name = "FocusText"
	label.text = button.text
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = button.alignment
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.autowrap_mode = button.autowrap_mode
	label.text_overrun_behavior = button.text_overrun_behavior
	label.add_theme_font_override("font", button.get_theme_font("font"))
	label.add_theme_font_size_override("font_size", button.get_theme_font_size("font_size"))
	label.add_theme_color_override("font_color", button.get_theme_color("font_focus_color"))
	label.add_theme_color_override("font_outline_color", button.get_theme_color("font_outline_color"))
	label.add_theme_constant_override("outline_size", button.get_theme_constant("outline_size"))
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var box := button.get_theme_stylebox("normal")
	if box != null:
		label.offset_left = box.get_margin(SIDE_LEFT)
		label.offset_top = box.get_margin(SIDE_TOP)
		label.offset_right = -box.get_margin(SIDE_RIGHT)
		label.offset_bottom = -box.get_margin(SIDE_BOTTOM)
	for state: String in HIDDEN_TEXT_STATES:
		_saved_colors[state] = button.get_theme_color(state) if button.has_theme_color_override(state) else null
		button.add_theme_color_override(state, Color(0.0, 0.0, 0.0, 0.0))
	add_child(label)
	_text_label = label


func _process(delta: float) -> void:
	if not is_instance_valid(_target) or not _target.has_focus() or not _target.is_visible_in_tree():
		_restore()
		queue_free()
		return
	_time += delta
	if _text_label != null and _target is Button:
		_text_label.text = (_target as Button).text
	var pulse := (1.0 - cos(PI * _time / PULSE_S)) * 0.5
	var text_scale := Vector2.ONE * lerpf(1.0, TEXT_SCALE, pulse)
	for ref in _labels:
		var label := ref.get_ref() as Label
		if not is_instance_valid(label):
			continue
		var x := 0.0 if label.horizontal_alignment == HORIZONTAL_ALIGNMENT_LEFT else (label.size.x if label.horizontal_alignment == HORIZONTAL_ALIGNMENT_RIGHT else label.size.x * 0.5)
		label.pivot_offset = Vector2(x, label.size.y * 0.5)
		label.scale = text_scale
	if _ring:
		queue_redraw()


func _exit_tree() -> void:
	_restore()


## 明るさ・文字の色・文字の大きさを、付ける前に戻す。
func _restore() -> void:
	if _restored or not is_instance_valid(_target):
		return
	_restored = true
	_target.remove_meta(NODE_NAME)
	if _bright:
		_target.modulate = Color.WHITE
	for ref in _labels:
		var label := ref.get_ref() as Label
		if is_instance_valid(label):
			label.scale = Vector2.ONE
	for state: String in _saved_colors:
		if _saved_colors[state] == null:
			_target.remove_theme_color_override(state)
		else:
			_target.add_theme_color_override(state, _saved_colors[state])


func _draw() -> void:
	if not _ring:
		return
	if size != _path_size:
		_build_path()
	var total := _lengths[_lengths.size() - 1]
	if total <= 0.0:
		return
	# 先の位置は、枠にそって同じ速さで進む（上の真ん中から、時計回り）。
	var head := fmod(_time / LAP_S, 1.0) * total
	var length := BAND * total
	var count := maxi(int(length / STEP_PX), 2)
	var points := PackedVector2Array()
	var colors := PackedColorArray()
	for i in count + 1:
		var part := float(i) / count
		points.append(_point_at(fposmod(head - length + part * length, total)))
		colors.append(_color_at(part))
	draw_polyline_colors(points, colors, WIDTH, true)


func _color_at(part: float) -> Color:
	for i in STOPS.size() - 1:
		var a: Array = STOPS[i]
		var b: Array = STOPS[i + 1]
		if part <= float(b[0]):
			return (a[1] as Color).lerp(b[1] as Color, (part - float(a[0])) / (float(b[0]) - float(a[0])))
	return STOPS[STOPS.size() - 1][1]


## 枠の線（角の丸い四角）を、上の真ん中から時計回りの点の並びにし、そこまでの長さも持つ。
func _build_path() -> void:
	_path_size = size
	var rect := Rect2(Vector2.ONE * -_grow, size + Vector2.ONE * _grow * 2.0)
	var r := clampf(_radius + _grow, 0.0, minf(rect.size.x, rect.size.y) * 0.5)
	_points = PackedVector2Array([Vector2(rect.get_center().x, rect.position.y)])
	var corners := [
		[rect.position + Vector2(rect.size.x - r, r), -PI * 0.5],
		[rect.end - Vector2(r, r), 0.0],
		[rect.position + Vector2(r, rect.size.y - r), PI * 0.5],
		[rect.position + Vector2(r, r), PI],
	]
	for corner: Array in corners:
		for i in CORNER_STEPS + 1:
			var angle: float = corner[1] + PI * 0.5 * i / CORNER_STEPS
			_points.append((corner[0] as Vector2) + Vector2(cos(angle), sin(angle)) * r)
	_points.append(_points[0])
	_lengths = PackedFloat32Array([0.0])
	for i in range(1, _points.size()):
		_lengths.append(_lengths[i - 1] + _points[i].distance_to(_points[i - 1]))


func _point_at(distance: float) -> Vector2:
	for i in range(1, _lengths.size()):
		if distance <= _lengths[i]:
			var span := _lengths[i] - _lengths[i - 1]
			return _points[i - 1].lerp(_points[i], (distance - _lengths[i - 1]) / span if span > 0.0 else 0.0)
	return _points[_points.size() - 1]
