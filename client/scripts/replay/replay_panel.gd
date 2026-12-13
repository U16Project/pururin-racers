extends CanvasLayer
## VTR操作盤。画面の上の真ん中に、再生の様子（再生・停止・早送り・早戻し、再生速度、時刻、進み具合）と操作の案内を出す。
## SELECT の表示切替の札と、B の「VTRを終わりますか？」の窓も、ここに置く（レースの表示を隠しても残る層）。

const MenuStyle := preload("res://scripts/menu/menu_style.gd")

const PANEL_WIDTH := 640.0
const PANEL_TOP := 14.0
## 左上の操作盤と重ならないように、画面の真ん中から少し右へずらす。
const PANEL_SHIFT_X := 40.0
const COLOR_BACK := Color(0.04, 0.07, 0.13, 0.86)
const COLOR_BORDER := Color(0.45, 0.78, 1.0, 0.55)
const COLOR_SCAN := Color(1.0, 0.847, 0.302, 1.0)
const COLOR_TRACK := Color(0.97, 0.98, 1.0, 0.18)
const COLOR_START_TICK := Color(0.97, 0.98, 1.0, 0.6)
const COLOR_TAG_TEXT := Color(0.043, 0.106, 0.165, 1.0)
## 再生の様子ごとの、記号と言葉。
const STATES := {
	"play": ["▶", "再生"],
	"pause": ["❚❚", "停止"],
	"forward": ["▶▶", "早送り"],
	"backward": ["◀◀", "早戻し"],
}
## SELECT の表示切替の札（押すたびに順に替わる）。
const DISPLAY_NAMES := ["全表示", "VTR操作盤のみ非表示", "VTR操作盤・レース中表示を非表示"]

var _panel: PanelContainer
var _panel_style: StyleBoxFlat
var _state_mark: Label
var _state_label: Label
var _speed_chip: Label
var _time_label: Label
var _total_label: Label
var _progress: Control
var _view_label: Label
var _follow_guide: HBoxContainer
var _free_guide: HBoxContainer
var _free_view_label: Label
var _toast: PanelContainer
var _toast_label: Label
var _toast_left := 0.0
var _menu: Control
var _menu_buttons: Array[Button] = []
## メニューを開く前にカーソルがあった所（閉じたら戻す。パドックの出走表など）。
var _menu_return_focus: WeakRef
## 進み具合（0〜1）と、スタート・1着のゴールの位置（0〜1。無いときは負）。
var _progress_at := 0.0
var _start_at := -1.0
var _goal_at := -1.0
var _scanning := false


func _ready() -> void:
	layer = 5
	_build_panel()
	_build_toast()
	_build_menu()


func _build_panel() -> void:
	_panel = PanelContainer.new()
	_panel.name = "ReplayPanel"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel_style = StyleBoxFlat.new()
	_panel_style.bg_color = COLOR_BACK
	_panel_style.border_color = COLOR_BORDER
	_panel_style.set_border_width_all(2)
	_panel_style.set_corner_radius_all(14)
	_panel_style.content_margin_left = 18.0
	_panel_style.content_margin_right = 18.0
	_panel_style.content_margin_top = 10.0
	_panel_style.content_margin_bottom = 10.0
	_panel.add_theme_stylebox_override("panel", _panel_style)
	_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_panel.offset_left = -PANEL_WIDTH * 0.5 + PANEL_SHIFT_X
	_panel.offset_right = PANEL_WIDTH * 0.5 + PANEL_SHIFT_X
	_panel.offset_top = PANEL_TOP
	add_child(_panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_panel.add_child(column)
	# 1行目：VTR の札、様子、再生速度、時刻。
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	column.add_child(top)
	var tag := MenuStyle.bold_label("VTR", 13, COLOR_TAG_TEXT, 0)
	var tag_box := StyleBoxFlat.new()
	tag_box.bg_color = MenuStyle.COLOR_ACCENT
	tag_box.set_corner_radius_all(6)
	tag_box.content_margin_left = 8.0
	tag_box.content_margin_right = 8.0
	tag.add_theme_stylebox_override("normal", tag_box)
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(tag)
	_state_mark = MenuStyle.bold_label("", 20)
	_state_mark.name = "StateMark"
	top.add_child(_state_mark)
	_state_label = MenuStyle.bold_label("", 20)
	_state_label.name = "StateLabel"
	top.add_child(_state_label)
	_speed_chip = MenuStyle.bold_label("", 16, MenuStyle.COLOR_TEXT, 0)
	_speed_chip.name = "SpeedChip"
	_speed_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_speed_chip)
	_free_view_label = MenuStyle.label("自由カメラ", 13, MenuStyle.COLOR_BAR_DIM)
	top.add_child(_free_view_label)
	_free_view_label.hide()
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	_time_label = MenuStyle.bold_label("", 20)
	_time_label.name = "TimeLabel"
	top.add_child(_time_label)
	_total_label = MenuStyle.label("", 15, MenuStyle.COLOR_DIM)
	_total_label.add_theme_constant_override("outline_size", 0)
	_total_label.name = "TotalLabel"
	_total_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_total_label)
	# 2行目：進み具合の線（白い目印＝スタート、黄色＝1着のゴール）。
	_progress = Control.new()
	_progress.name = "Progress"
	_progress.custom_minimum_size.y = 16.0
	_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress.draw.connect(_draw_progress)
	column.add_child(_progress)
	# 3・4行目：操作の案内。
	var line := ColorRect.new()
	line.color = Color(0.97, 0.98, 1.0, 0.14)
	line.custom_minimum_size.y = 1.0
	column.add_child(line)
	var guide_a := _guide_row(column)
	_guide_item(guide_a, "A", "再生／停止")
	_guide_item(guide_a, "◀▶", "5秒（長押しで早送り）")
	_guide_item(guide_a, "▲▼", "再生速度")
	_guide_item(guide_a, "SELECT", "操作盤表示切替")
	_follow_guide = _guide_row(column)
	_view_label = _guide_item(_follow_guide, "Y", "通常視点")
	_view_label.name = "ViewLabel"
	_guide_item(_follow_guide, "L1 R1", "ぷるりん切替")
	_guide_item(_follow_guide, "L2 R2", "スライド")
	_guide_item(_follow_guide, "X", "自由カメラ")
	_guide_item(_follow_guide, "START", "メニュー")
	_free_guide = _guide_row(column)
	_guide_item(_free_guide, "X", "追うカメラへ")
	_guide_item(_free_guide, "L1 R1", "上下")
	_guide_item(_free_guide, "L2 R2", "スライド")
	_guide_item(_free_guide, "START", "メニュー")
	_free_guide.hide()


func show_camera_guide(free_camera: bool) -> void:
	_follow_guide.visible = not free_camera
	_free_guide.visible = free_camera
	_free_view_label.visible = free_camera



func _guide_row(column: VBoxContainer) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	column.add_child(row)
	return row


## 案内を1つ。kind はボタンの印（空白で区切ると複数）。◀▶ と ▲▼ は文字で出す。
func _guide_item(row: HBoxContainer, kind: String, text: String) -> Label:
	var item := HBoxContainer.new()
	item.add_theme_constant_override("separation", 5)
	row.add_child(item)
	for one in kind.split(" "):
		if one in ["◀▶", "▲▼"]:
			var arrows := MenuStyle.label(one, 12, MenuStyle.COLOR_TEXT)
			arrows.add_theme_constant_override("outline_size", 0)
			arrows.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			item.add_child(arrows)
		else:
			item.add_child(MenuStyle.mark(one, 18.0))
	var label := MenuStyle.label(text, 13, MenuStyle.COLOR_BAR_DIM)
	label.add_theme_constant_override("outline_size", 0)
	label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	item.add_child(label)
	return label


func _draw_progress() -> void:
	var width := _progress.size.x
	var y := _progress.size.y * 0.5
	var fill := COLOR_SCAN if _scanning else MenuStyle.COLOR_ACCENT
	_progress.draw_rect(Rect2(0.0, y - 2.0, width, 4.0), COLOR_TRACK)
	_progress.draw_rect(Rect2(0.0, y - 2.0, width * _progress_at, 4.0), fill)
	if _start_at >= 0.0:
		_progress.draw_rect(Rect2(width * _start_at - 1.0, y - 6.0, 2.0, 12.0), COLOR_START_TICK)
	if _goal_at >= 0.0:
		_progress.draw_rect(Rect2(width * _goal_at - 1.0, y - 6.0, 2.0, 12.0), COLOR_SCAN)
	var knob := Vector2(width * _progress_at, y)
	_progress.draw_circle(knob, 9.0, Color(fill, 0.35))
	_progress.draw_circle(knob, 6.0, MenuStyle.COLOR_TEXT)


## 今の様子を出す。state は STATES のどれか。speed はその時の速さ（早送り・早戻しはその速さ）。
func show_state(state: String, speed: float, at: float, total: float, view_name: String) -> void:
	_scanning = state in ["forward", "backward"]
	var color := COLOR_SCAN if _scanning else MenuStyle.COLOR_TEXT
	_state_mark.text = STATES[state][0]
	_state_label.text = STATES[state][1]
	_state_mark.add_theme_color_override("font_color", color)
	_state_label.add_theme_color_override("font_color", color)
	_speed_chip.text = speed_text(speed)
	# ×1 以外は、黄色で目立たせる。
	var chip := StyleBoxFlat.new()
	chip.set_corner_radius_all(13)
	chip.content_margin_left = 10.0
	chip.content_margin_right = 10.0
	if is_equal_approx(speed, 1.0):
		chip.bg_color = Color.TRANSPARENT
		chip.border_color = Color(MenuStyle.COLOR_TEXT, 0.45)
		chip.set_border_width_all(2)
		_speed_chip.add_theme_color_override("font_color", MenuStyle.COLOR_TEXT)
	else:
		chip.bg_color = COLOR_SCAN
		_speed_chip.add_theme_color_override("font_color", COLOR_TAG_TEXT)
	_speed_chip.add_theme_stylebox_override("normal", chip)
	_time_label.text = time_text(at)
	_total_label.text = "/ " + time_text(total)
	_panel_style.border_color = Color(COLOR_SCAN, 0.75) if _scanning else COLOR_BORDER
	_progress_at = clampf(at / total, 0.0, 1.0) if total > 0.0 else 0.0
	_progress.queue_redraw()
	_view_label.text = view_name


## 進み具合の線の目印（秒）。無いときは負。
func set_marks(start_s: float, goal_s: float, total: float) -> void:
	_start_at = start_s / total if start_s >= 0.0 and total > 0.0 else -1.0
	_goal_at = goal_s / total if goal_s >= 0.0 and total > 0.0 else -1.0
	_progress.queue_redraw()


func set_panel_visible(shown: bool) -> void:
	_panel.visible = shown


func is_panel_visible() -> bool:
	return _panel.visible


## 画面の上で、操作盤が占める下端（出していなければ0）。
func bottom_edge() -> float:
	return _panel.get_global_rect().end.y if _panel.visible else 0.0


static func speed_text(speed: float) -> String:
	return "×%s" % (str(int(speed)) if is_equal_approx(speed, roundf(speed)) else str(speed))


## 分:秒.1桁（0:47.5）。
static func time_text(seconds: float) -> String:
	var tenths := int(floorf(maxf(seconds, 0.0) * 10.0))
	return "%d:%02d.%d" % [tenths / 600, (tenths / 10) % 60, tenths % 10]


# ---------------------------------------------------------------- 表示切替の札

func _build_toast() -> void:
	_toast = PanelContainer.new()
	_toast.name = "DisplayToast"
	_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := StyleBoxFlat.new()
	box.bg_color = COLOR_BACK
	box.border_color = COLOR_BORDER
	box.set_border_width_all(2)
	box.set_corner_radius_all(12)
	box.content_margin_left = 20.0
	box.content_margin_right = 20.0
	box.content_margin_top = 8.0
	box.content_margin_bottom = 8.0
	_toast.add_theme_stylebox_override("panel", box)
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = PANEL_TOP
	_toast.visible = false
	add_child(_toast)
	_toast_label = MenuStyle.bold_label("", 18)
	_toast_label.name = "ToastLabel"
	_toast.add_child(_toast_label)


## SELECT の札を出す。seconds たったら消える。
func show_display_toast(mode: int, seconds: float) -> void:
	_toast_label.text = DISPLAY_NAMES[mode]
	_toast.reset_size()
	_toast.offset_left = -_toast.get_combined_minimum_size().x * 0.5 + PANEL_SHIFT_X
	_toast.offset_right = _toast.get_combined_minimum_size().x * 0.5 + PANEL_SHIFT_X
	# 操作盤が出ているときは、その下に出す。
	_toast.offset_top = PANEL_TOP + (_panel.size.y + 8.0 if _panel.visible else 0.0)
	_toast.offset_bottom = _toast.offset_top + _toast.get_combined_minimum_size().y
	_toast.visible = true
	_toast_left = seconds


func toast_text() -> String:
	return _toast_label.text if _toast.visible else ""


func _process(delta: float) -> void:
	if _toast.visible:
		_toast_left -= delta
		if _toast_left <= 0.0:
			_toast.visible = false


# ---------------------------------------------------------------- START のメニュー

func _build_menu() -> void:
	_menu = ColorRect.new()
	_menu.name = "ReplayMenu"
	(_menu as ColorRect).color = Color(0.0, 0.0, 0.0, 0.6)
	_menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.mouse_filter = Control.MOUSE_FILTER_STOP
	_menu.visible = false
	add_child(_menu)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", MenuStyle.panel_box(30.0, 22.0))
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	panel.add_child(column)
	var title := MenuStyle.bold_label("VTR観戦", 22)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	for item: Array in [["ReplayMenuContinue", "再生を続ける", "primary"], ["ReplayMenuPaddock", "パドックへ戻る", "quiet"], ["ReplayMenuQuit", "観戦をやめる", "quiet"]]:
		var button := MenuStyle.pill_button(item[1], item[2], 19)
		button.name = item[0]
		button.custom_minimum_size = Vector2(260.0, 46.0)
		column.add_child(button)
		_menu_buttons.append(button)
	_menu_buttons[0].pressed.connect(close_menu)
	for i in _menu_buttons.size():
		var button := _menu_buttons[i]
		button.focus_neighbor_left = button.get_path_to(button)
		button.focus_neighbor_right = button.get_path_to(button)
		button.focus_neighbor_top = button.get_path_to(_menu_buttons[maxi(i - 1, 0)])
		button.focus_neighbor_bottom = button.get_path_to(_menu_buttons[mini(i + 1, _menu_buttons.size() - 1)])


## START のメニューを開く。はじめのカーソルは「再生を続ける」（うっかり押しても終わらない）。
func open_menu(on_paddock: Callable, on_quit: Callable) -> void:
	for pair: Array in [[_menu_buttons[1], on_paddock], [_menu_buttons[2], on_quit]]:
		var button: Button = pair[0]
		for connection in button.pressed.get_connections():
			button.pressed.disconnect(connection["callable"])
		button.pressed.connect(close_menu)
		button.pressed.connect(pair[1])
	var before := _menu.get_viewport().gui_get_focus_owner()
	_menu_return_focus = weakref(before) if before != null else null
	_menu.visible = true
	_menu_buttons[0].grab_focus()


func close_menu() -> void:
	_menu.visible = false
	var focused := _menu.get_viewport().gui_get_focus_owner()
	if focused != null and _menu.is_ancestor_of(focused):
		focused.release_focus()
	var before: Control = _menu_return_focus.get_ref() if _menu_return_focus != null else null
	_menu_return_focus = null
	if is_instance_valid(before) and before.is_visible_in_tree():
		before.grab_focus()


func is_menu_open() -> bool:
	return _menu.visible


## メニューの中で、上下でカーソルを動かす（-1＝上、1＝下）。
func move_menu_focus(step: int) -> void:
	var index := _menu_buttons.find(_menu.get_viewport().gui_get_focus_owner())
	_menu_buttons[clampi(index + step, 0, _menu_buttons.size() - 1)].grab_focus()


func press_menu_focus() -> void:
	var focused := _menu.get_viewport().gui_get_focus_owner()
	if focused in _menu_buttons:
		(focused as Button).pressed.emit()
