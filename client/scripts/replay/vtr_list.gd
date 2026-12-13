extends Control
## VTR観戦の一覧。手元に残した自分のレース（新しい順）から選んで再生する。

const SCENE_PATH := "res://scenes/vtr_list.tscn"
const MODE_SELECT_SCENE_PATH := "res://scenes/mode_select.tscn"
const BACKGROUND_IMAGE_PATH := "res://assets/ui/race_select_background.jpg"
const MenuStyle := preload("res://scripts/menu/menu_style.gd")
const RaceControllerInput := preload("res://scripts/input/race_controller_input.gd")
const TrainerProfile := preload("res://scripts/config/trainer_profile.gd")
const RaceSession := preload("res://scripts/race_session.gd")
const RaceScenePreload := preload("res://scripts/race_scene_preload.gd")
const ReplayTape := preload("res://scripts/replay/replay_tape.gd")
const ReplayConfig := preload("res://scripts/replay/replay_config.gd")
## 1行の高さと、列の幅（日時・自分のぷるりん・順位・1着のタイム）。
const ROW_HEIGHT := 60.0
const ROW_GAP := 8
const DATE_WIDTH := 130.0
const PURURIN_WIDTH := 150.0
const PLACE_WIDTH := 120.0
const TIME_WIDTH := 150.0
const LIST_TOP_GAP := 16.0
const COLOR_FIRST := Color(1.0, 0.847, 0.302, 1.0)
## 選んだ行は少し大きくなる（ボタンの共通の動き）。はみ出さないよう、左右に空ける幅。
const ROW_SIDE_ROOM := 36
## 行の地（後ろの絵が透けて読みにくくならないよう、濃くする）。見られない行は、さらに暗く。
const COLOR_ROW := Color(0.08, 0.12, 0.2, 0.96)
const COLOR_ROW_OFF := Color(0.06, 0.07, 0.1, 0.92)
const COLOR_ROW_OFF_BORDER := Color(0.45, 0.5, 0.6, 0.35)

## 最後に再生した行（一覧へ戻ってきたとき、カーソルをここへ戻す）。
static var _last_path := ""
## 読むフォルダ（テストで替える）。
var folder := ReplayTape.FOLDER

var _rows: Array = []
var _list: VBoxContainer
var _message: Label


func _ready() -> void:
	MenuStyle.background(self, BACKGROUND_IMAGE_PATH)
	var top := MenuStyle.top_bar(self, "VTR観戦", TrainerProfile.trainer_name())
	var hints := HBoxContainer.new()
	hints.add_theme_constant_override("separation", 18)
	top.add_child(hints)
	top.move_child(hints, 0)
	MenuStyle.guide_item(hints, "A", "再生")
	var back := MenuStyle.guide_button(hints, "B", "戻る")
	back.name = "BackButton"
	back.pressed.connect(go_back)
	UIAudio.bind_button_sound(back, "back")
	var column := VBoxContainer.new()
	column.name = "Column"
	column.set_anchors_preset(Control.PRESET_FULL_RECT)
	column.offset_top = MenuStyle.BAR_HEIGHT + LIST_TOP_GAP
	# 行の左右の空き（ROW_SIDE_ROOM）のぶん外へ広げ、行の端を画面の余白にそろえる。
	column.offset_left = MenuStyle.SCREEN_MARGIN - ROW_SIDE_ROOM
	column.offset_right = -MenuStyle.SCREEN_MARGIN + ROW_SIDE_ROOM
	column.offset_bottom = -LIST_TOP_GAP
	column.add_theme_constant_override("separation", 6)
	add_child(column)
	var head := MarginContainer.new()
	head.add_theme_constant_override("margin_left", ROW_SIDE_ROOM)
	head.add_theme_constant_override("margin_right", ROW_SIDE_ROOM)
	column.add_child(head)
	var head_lines := VBoxContainer.new()
	head.add_child(head_lines)
	_rows = ReplayTape.list(folder)
	var count := MenuStyle.label("保存しているVTR　%d件（新しい%d件まで、自動で残します）" % [_rows.size(), int(ReplayConfig.number("keep_max"))], 16, MenuStyle.COLOR_DIM)
	count.name = "Count"
	head_lines.add_child(count)
	_message = MenuStyle.label("", 16, MenuStyle.COLOR_TAKEN)
	_message.name = "Message"
	_message.visible = false
	head_lines.add_child(_message)
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.follow_focus = true
	column.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, int(MenuStyle.FOCUS_ROOM))
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, ROW_SIDE_ROOM)
	scroll.add_child(margin)
	_list = VBoxContainer.new()
	_list.name = "List"
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", ROW_GAP)
	margin.add_child(_list)
	if _rows.is_empty():
		var empty := MenuStyle.label("まだVTRがありません。レースをすると、自動で保存されます。", 20)
		empty.name = "Empty"
		empty.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_list.add_child(empty)
		return
	var buttons: Array[Button] = []
	for row: Dictionary in _rows:
		var button := _row_button(row)
		_list.add_child(button)
		buttons.append(button)
	for i in buttons.size():
		var button := buttons[i]
		button.focus_neighbor_left = button.get_path_to(button)
		button.focus_neighbor_right = button.get_path_to(button)
		button.focus_neighbor_top = button.get_path_to(buttons[maxi(i - 1, 0)])
		button.focus_neighbor_bottom = button.get_path_to(buttons[mini(i + 1, buttons.size() - 1)])
	var focus := buttons[0]
	for i in _rows.size():
		if str(_rows[i]["path"]) == _last_path:
			focus = buttons[i]
	focus.grab_focus()


## 1行：日時・レースの種類の札・レースの名前・自分のぷるりん・順位・1着のタイム。見られないVTRは、暗くして理由を出す。
func _row_button(row: Dictionary) -> Button:
	var summary: Dictionary = row["summary"]
	var playable := bool(row["playable"])
	var button := Button.new()
	button.name = "Row" + str(row["path"]).get_file().get_basename().replace("-", "_")
	button.custom_minimum_size = Vector2(0.0, ROW_HEIGHT)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	MenuStyle.style_card_button(button)
	button.add_theme_stylebox_override("normal", MenuStyle.card_box(COLOR_ROW if playable else COLOR_ROW_OFF, MenuStyle.COLOR_CARD_BORDER if playable else COLOR_ROW_OFF_BORDER))
	UIAudio.bind_button_sound(button, "confirmation" if playable else "error")
	button.pressed.connect(play.bind(str(row["path"]), playable))
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.set_anchors_preset(Control.PRESET_FULL_RECT)
	line.offset_left = 18.0
	line.offset_right = -18.0
	line.add_theme_constant_override("separation", 16)
	button.add_child(line)
	var when := float(summary.get("created_unix", row["saved_unix"]))
	var date := Time.get_datetime_dict_from_unix_time(int(when + Time.get_time_zone_from_system()["bias"] * 60))
	_cell(line, "%d/%02d　%02d:%02d" % [date["month"], date["day"], date["hour"], date["minute"]], 17, MenuStyle.COLOR_DIM, DATE_WIDTH)
	if not playable:
		_cell(line, "この版では見られません", 18, MenuStyle.COLOR_DIM, 0.0).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		return button
	var kind := MenuStyle.tag(str(summary["kind"]), summary["kind_color"] as Color, 14)
	kind.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(kind)
	var title := MenuStyle.bold_label(str(summary["title"]), 20)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	title.clip_text = true
	line.add_child(title)
	var pururin := str(summary["pururin"])
	_cell(line, pururin if not pururin.is_empty() else "観戦", 18, MenuStyle.COLOR_TEXT, PURURIN_WIDTH)
	var place := int(summary["place"])
	var place_text := "途中まで" if not bool(summary["finished"]) else ("%d着／%d体" % [place, int(summary["field_size"])] if place > 0 else "")
	_cell(line, place_text, 18, COLOR_FIRST if place == 1 else MenuStyle.COLOR_TEXT, PLACE_WIDTH)
	var winner := str(summary["winner_time"])
	_cell(line, "1着 " + winner if not winner.is_empty() else "", 16, MenuStyle.COLOR_DIM, TIME_WIDTH)
	return button


func _cell(line: HBoxContainer, text: String, font_size: int, color: Color, width: float) -> Label:
	var cell := MenuStyle.label(text, font_size, color)
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.custom_minimum_size = Vector2(width, 0.0)
	cell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cell.clip_text = true
	line.add_child(cell)
	return cell


## 選んだVTRを開いて再生する。終わると、この一覧へ戻る。
func play(path: String, playable: bool) -> void:
	if not playable:
		_show_message("このVTRは、この版では見られません")
		return
	var result := ReplayTape.load_file(path)
	if result.has("error"):
		UIAudio.play_error()
		_show_message(str(result["error"]))
		return
	_last_path = path
	RaceSession.replay_data = result["data"]
	RaceSession.replay_return_scene = SCENE_PATH
	get_tree().change_scene_to_file(RaceScenePreload.SCENE_PATH)


func _show_message(text: String) -> void:
	_message.text = text
	_message.visible = true


func go_back() -> void:
	get_tree().change_scene_to_file(MODE_SELECT_SCENE_PATH)


func _unhandled_input(event: InputEvent) -> void:
	var viewport := get_viewport()
	if event.is_action_pressed("ui_cancel") or RaceControllerInput.is_cancel_pressed(event):
		UIAudio.play_back()
		viewport.set_input_as_handled()
		go_back()
	elif RaceControllerInput.is_accept_pressed(event) and RaceControllerInput.activate_focused_control(viewport):
		viewport.set_input_as_handled()
