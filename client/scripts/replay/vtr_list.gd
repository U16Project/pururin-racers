extends Control
## 自動で残すレースと、自分で選んで残すVTR。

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
const ROOMS := ["最近のレース", "保存したVTR"]
const ROW_HEIGHT := 84.0
const ROW_GAP := 10
const ROW_SIDE_ROOM := 24
const LIST_TOP_GAP := 16.0
const DETAIL_RATIO := 0.36
const COLOR_FIRST := Color(1.0, 0.847, 0.302, 1.0)
const COLOR_ROW := Color(0.08, 0.12, 0.2, 0.96)
const COLOR_ROW_OFF := Color(0.06, 0.07, 0.1, 0.92)
const COLOR_ROW_OFF_BORDER := Color(0.45, 0.5, 0.6, 0.35)

static var _last_path := ""
static var _last_room := 0
## テストは、実際の保存先に触れない別の場所を指定する。
var folder := ReplayTape.FOLDER
var saved_folder := ReplayTape.SAVED_FOLDER
var _room := 0
var _paths := ["", ""]
var _selected := ""
var _rows: Array = []
var _list: VBoxContainer
var _message: Label
var _details: Label
var _hints: HBoxContainer
var _tabs: Array[Button] = []
var _confirm: Control
var _back: Button
var _action: Button

func _ready() -> void:
	_room = _last_room
	_paths[_room] = _last_path
	MenuStyle.background(self, BACKGROUND_IMAGE_PATH)
	var top := MenuStyle.top_bar(self, "VTR観戦", TrainerProfile.trainer_name())
	_hints = HBoxContainer.new()
	_hints.add_theme_constant_override("separation", 18)
	top.add_child(_hints)
	top.move_child(_hints, 0)
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_top = MenuStyle.BAR_HEIGHT + LIST_TOP_GAP
	column.offset_left = MenuStyle.SCREEN_MARGIN
	column.offset_right = -MenuStyle.SCREEN_MARGIN
	column.offset_bottom = -40.0
	column.add_theme_constant_override("separation", 10)
	add_child(column)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 12)
	column.add_child(tabs)
	for i in ROOMS.size():
		var tab := MenuStyle.pill_button("", "quiet", 22, true)
		tab.name = "Room%d" % i
		tab.focus_mode = Control.FOCUS_NONE
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.pressed.connect(switch_room.bind(i))
		UIAudio.bind_button_sound(tab, "confirmation")
		tabs.add_child(tab)
		_tabs.append(tab)
	_message = MenuStyle.label("", 16, MenuStyle.COLOR_TAKEN)
	_message.name = "Message"
	_message.visible = false
	column.add_child(_message)
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	column.add_child(body)
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_stretch_ratio = 1.0 - DETAIL_RATIO
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	scroll.follow_focus = true
	body.add_child(scroll)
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
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = DETAIL_RATIO
	panel.add_theme_stylebox_override("panel", MenuStyle.panel_box(20.0, 18.0))
	body.add_child(panel)
	var detail_scroll := ScrollContainer.new()
	detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(detail_scroll)
	_details = MenuStyle.label("", 18)
	_details.name = "Details"
	_details.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail_scroll.add_child(_details)
	_refresh()

func switch_room(room: int) -> void:
	if _confirm != null:
		return
	_paths[_room] = _selected
	_room = wrapi(room, 0, ROOMS.size())
	_message.visible = false
	_refresh()

func _refresh() -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_rows = ReplayTape.list(folder if _room == 0 else saved_folder)
	for i in _tabs.size():
		var count := ReplayTape.list(folder if i == 0 else saved_folder).size()
		_tabs[i].text = "%s　%d%s" % [ROOMS[i], count, "/%d" % int(ReplayConfig.number("keep_max")) if i == 0 else ""]
		MenuStyle.style_pill_button(_tabs[i], "primary" if i == _room else "quiet", 22, 22, true)
		_tabs[i].button_pressed = i == _room
	_selected = ""
	_details.text = "レースを選んでください。"
	if _rows.is_empty():
		var empty := MenuStyle.label("まだVTRがありません。レースをすると、自動で保存されます。" if _room == 0 else "最近のレースで X を押すと、ここに残せます。", 20)
		empty.name = "Empty"
		empty.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		empty.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_list.add_child(empty)
		_update_hints()
		_back.grab_focus()
		return
	var buttons: Array[Button] = []
	for row: Dictionary in _rows:
		var button := _row_button(row)
		_list.add_child(button)
		button.focus_entered.connect(_select.bind(row))
		buttons.append(button)
	for i in buttons.size():
		var button := buttons[i]
		button.focus_neighbor_left = button.get_path_to(button)
		button.focus_neighbor_right = button.get_path_to(button)
		button.focus_neighbor_top = button.get_path_to(buttons[maxi(i - 1, 0)])
		button.focus_neighbor_bottom = button.get_path_to(buttons[mini(i + 1, buttons.size() - 1)])
	var index := 0
	for i in _rows.size():
		if str(_rows[i]["path"]) == _paths[_room]:
			index = i
	_select(_rows[index])
	buttons[index].grab_focus()

func _date(row: Dictionary) -> String:
	var when := float(row["summary"].get("created_unix", row["saved_unix"]))
	var date := Time.get_datetime_dict_from_unix_time(int(when + Time.get_time_zone_from_system()["bias"] * 60))
	return "%d/%02d/%02d　%02d:%02d" % [date["year"], date["month"], date["day"], date["hour"], date["minute"]]

func _place(summary: Dictionary) -> String:
	if not bool(summary.get("finished", false)):
		return "途中まで"
	var place := int(summary.get("place", -1))
	return "%d着／%d体" % [place, int(summary.get("field_size", 0))] if place > 0 else "観戦"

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
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	column.offset_left = 16.0
	column.offset_right = -16.0
	column.offset_top = 10.0
	column.offset_bottom = -10.0
	button.add_child(column)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation", 10)
	column.add_child(line)
	_cell(line, _date(row), 15, MenuStyle.COLOR_DIM, 155.0)
	var kind := MenuStyle.tag(str(summary.get("kind", "—")), summary.get("kind_color", MenuStyle.COLOR_DIM) as Color, 12)
	kind.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(kind)
	_cell(line, _place(summary), 16, COLOR_FIRST if int(summary.get("place", -1)) == 1 else MenuStyle.COLOR_TEXT, 90.0)
	var lower := HBoxContainer.new()
	lower.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lower.add_theme_constant_override("separation", 10)
	column.add_child(lower)
	var title := _cell(lower, str(summary.get("title", "—")), 18, MenuStyle.COLOR_TEXT, 0.0)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cell(lower, str(summary.get("pururin", "観戦")), 16, MenuStyle.COLOR_DIM, 100.0)
	_cell(lower, "1着 " + str(summary.get("winner_time", "—")), 15, MenuStyle.COLOR_DIM, 100.0)
	if _room == 0 and ReplayTape.is_saved(str(row["path"]), saved_folder):
		_cell(lower, "★", 20, COLOR_FIRST, 24.0)
	if not playable:
		title.text = "この版では見られません"
		column.modulate = Color(0.65, 0.65, 0.65)
	return button

func _cell(line: HBoxContainer, text: String, font_size: int, color: Color, width: float) -> Label:
	var cell := MenuStyle.label(text, font_size, color)
	cell.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cell.custom_minimum_size = Vector2(width, 0.0)
	cell.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cell.clip_text = true
	line.add_child(cell)
	return cell

func _select(row: Dictionary) -> void:
	_selected = str(row["path"])
	_paths[_room] = _selected
	var summary: Dictionary = row["summary"]
	var lines: Array[String] = [_date(row), str(summary.get("kind", "—")), str(summary.get("title", "—")), "自分の順位　" + _place(summary), "1着のタイム　" + str(summary.get("winner_time", "—")), "", "出走トレーナー ／ ぷるりん ／ 着順"]
	for entry: Dictionary in summary.get("entries", []):
		lines.append("%s ／ %s ／ %s" % [entry.get("trainer", "—"), entry.get("pururin", "—"), "%d着" % int(entry["place"]) if int(entry.get("place", -1)) > 0 else "—"])
	if not summary.has("entries") or (summary["entries"] as Array).is_empty():
		lines.append("—")
	if not bool(row["playable"]):
		lines.append("\nこのVTRは、この版では見られません")
	_details.text = "\n".join(lines)
	_update_hints()

func _update_hints() -> void:
	if _action == null:
		MenuStyle.guide_item(_hints, "A", "再生")
		_action = MenuStyle.guide_button(_hints, "X", "")
		_action.focus_mode = Control.FOCUS_NONE
		_action.pressed.connect(save_or_delete)
		_back = MenuStyle.guide_button(_hints, "B", "戻る")
		_back.name = "BackButton"
		_back.focus_mode = Control.FOCUS_ALL
		_back.pressed.connect(go_back)
		UIAudio.bind_button_sound(_back, "back")
	_back.focus_mode = Control.FOCUS_ALL
	var saved := not _selected.is_empty() and ReplayTape.is_saved(_selected, saved_folder)
	_action.text = "消す" if _room == 1 else ("保存済み" if saved else "保存する")
	_action.disabled = _selected.is_empty() or (_room == 0 and saved)
	# 部屋切替は下端にも案内する。
	if not has_node("RoomGuide"):
		var guide := MenuStyle.label("L1 / R1（, / .） 部屋切替", 16, MenuStyle.COLOR_DIM)
		guide.name = "RoomGuide"
		guide.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		guide.offset_top = -28.0
		guide.offset_left = MenuStyle.SCREEN_MARGIN + ROW_SIDE_ROOM
		add_child(guide)

func save_or_delete() -> void:
	if _selected.is_empty() or _confirm != null:
		return
	if _room == 1:
		_open_confirm()
		return
	var result := ReplayTape.save_copy(_selected, saved_folder)
	if result.has("error"):
		_show_message(str(result["error"]))
		UIAudio.play_error()
		return
	_refresh()

func _open_confirm() -> void:
	var shade := ColorRect.new()
	shade.name = "DeleteConfirm"
	shade.color = Color(0, 0, 0, 0.6)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_confirm = shade
	for button in _list.get_children():
		if button is Button:
			button.focus_mode = Control.FOCUS_NONE
	_back.focus_mode = Control.FOCUS_NONE
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", MenuStyle.panel_box(28.0, 22.0))
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	panel.add_child(column)
	column.add_child(MenuStyle.bold_label("このVTRを消しますか？", 26))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	column.add_child(row)
	var yes := MenuStyle.pill_button("はい", "primary", 20)
	yes.name = "DeleteYes"
	yes.pressed.connect(_answer_delete.bind(true))
	UIAudio.bind_button_sound(yes, "confirmation")
	row.add_child(yes)
	var no := MenuStyle.pill_button("いいえ", "quiet", 20)
	no.name = "DeleteNo"
	no.pressed.connect(_answer_delete.bind(false))
	UIAudio.bind_button_sound(no, "back")
	row.add_child(no)
	for button: Button in [yes, no]:
		button.focus_neighbor_left = button.get_path_to(no if button == yes else yes)
		button.focus_neighbor_right = button.focus_neighbor_left
		button.focus_neighbor_top = button.get_path_to(button)
		button.focus_neighbor_bottom = button.get_path_to(button)
		button.focus_next = button.get_path_to(no if button == yes else yes)
		button.focus_previous = button.focus_next
	no.grab_focus()

func _answer_delete(yes: bool) -> void:
	_confirm.queue_free()
	_confirm = null
	if yes:
		var index := 0
		for i in _rows.size():
			if str(_rows[i]["path"]) == _selected:
				index = i
		var result := ReplayTape.delete_saved(_selected, saved_folder)
		if result.has("error"):
			_show_message(str(result["error"]))
			UIAudio.play_error()
		elif _rows.size() > 1:
			_paths[_room] = str(_rows[index + 1 if index + 1 < _rows.size() else index - 1]["path"])
	_refresh()

func play(path: String, playable: bool) -> void:
	if _confirm != null:
		return
	if not playable:
		_show_message("このVTRは、この版では見られません")
		return
	var result := ReplayTape.load_file(path)
	if result.has("error"):
		UIAudio.play_error()
		_show_message(str(result["error"]))
		return
	_last_path = path
	_last_room = _room
	RaceSession.replay_data = result["data"]
	RaceSession.replay_return_scene = SCENE_PATH
	_launch_replay()

func _launch_replay() -> void:
	get_tree().change_scene_to_file(RaceScenePreload.SCENE_PATH)

func _show_message(text: String) -> void:
	_message.text = text
	_message.visible = true

func go_back() -> void:
	if _confirm != null:
		_answer_delete(false)
		return
	get_tree().change_scene_to_file(MODE_SELECT_SCENE_PATH)

func _unhandled_input(event: InputEvent) -> void:
	var viewport := get_viewport()
	if event.is_action_pressed("ui_cancel") or RaceControllerInput.is_cancel_pressed(event):
		UIAudio.play_back()
		viewport.set_input_as_handled()
		go_back()
	elif _confirm == null and RaceControllerInput.camera_follow_step(event) != 0:
		switch_room(_room + RaceControllerInput.camera_follow_step(event))
		viewport.set_input_as_handled()
	elif _confirm == null and RaceControllerInput.is_face_pressed(event, JOY_BUTTON_X):
		save_or_delete()
		viewport.set_input_as_handled()
	elif RaceControllerInput.is_accept_pressed(event) and RaceControllerInput.activate_focused_control(viewport):
		viewport.set_input_as_handled()
