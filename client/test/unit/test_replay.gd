extends GutTest

const Tape := preload("res://scripts/replay/replay_tape.gd")
const Config := preload("res://scripts/replay/replay_config.gd")
const Session := preload("res://scripts/race_session.gd")
const Runner := preload("res://scripts/runner_local_race.gd")
const Scene := preload("res://scenes/local_race.tscn")
const Course := preload("res://scripts/course_builder.gd")
const Look := preload("res://scripts/config/pururin_look_config.gd")
const Roster := preload("res://scripts/config/pururin_roster_config.gd")
const Math := preload("res://scripts/local_race_math.gd")
const Gate := preload("res://scripts/presentation/start_gate.gd")
const ReplayPanel := preload("res://scripts/replay/replay_panel.gd")
const Camera := preload("res://scripts/local_race_camera.gd")
const ListScene := preload("res://scenes/vtr_list.tscn")
const PreRaceShow := preload("res://scripts/presentation/pre_race_show.gd")
var _folder := "user://test_replay_%d" % Time.get_ticks_usec()

func after_each() -> void:
	Session.replay_data = {}
	for key: Key in [KEY_LEFT, KEY_RIGHT]:
		_hold_key(key, false)
	if DirAccess.dir_exists_absolute(_folder):
		for name in DirAccess.get_files_at(_folder):
			DirAccess.remove_absolute(_folder.path_join(name))
		DirAccess.remove_absolute(_folder)

func _state() -> Dictionary:
	var runner := Node3D.new()
	runner.set_script(Runner)
	var state: Dictionary = runner.get_online_state()
	runner.free()
	state["id"] = Session.default_player_pururin_id()
	return state

func _frame(t: float, progress: float = 0.0, finished: bool = false) -> Dictionary:
	var state := _state()
	state["progress"] = progress
	state["finished"] = finished
	state["finish_order"] = 1 if finished else -1
	state["finish_time"] = 1.25 if finished else -1.0
	return {"t": t, "elapsed": t, "counting": true, "countdown": 0.0, "started": true, "over": finished, "gate_shown": t < Gate.CLEAR_DELAY_S, "start_marker_shown": t < Gate.CLEAR_DELAY_S, "runners": [state]}

func _header() -> Dictionary:
	var id := Session.default_player_pururin_id()
	var pururin := Roster.pururin_by_id(id).duplicate(true)
	pururin["trainer_name"] = "テスト"
	return {"distance_m": Session.SUPPORTED_DISTANCE_M[0], "user_gate": 0, "course": Course.load_layout(), "course_only": false, "look_config": Look.values().duplicate(true), "label": {"kind": ["オフラインフリー対戦", Color.GREEN], "tags": [], "title": "テスト"}, "entries": [{"id": id, "gate": 0, "player": true, "trainer_id": "", "trainer_name": "テスト", "pururin": pururin, "look": Look.look_for(id).duplicate(true)}]}

func _tape() -> RefCounted:
	var tape := Tape.new()
	tape.start(_header(), _frame(0.0))
	return tape

func test_record_save_load_preserves_everything() -> void:
	var interval := Config.number("sample_interval_s")
	var tape := _tape()
	var last := _frame(interval * 4.0, 12.0, true)
	last.runners[0].dash_ratio = 1.0
	last.runners[0].boost_uses_left -= 1
	last.runners[0].contacts = 1
	tape.data.events.append({"t": 0.0, "kind": "countdown"})
	tape.capture(last)
	tape.set_result(interval * 4.0, [{"place": 1, "time_s": 1.25, "color": Color.RED}])
	tape.finish()
	assert_eq(tape.data.frames.size(), 5)
	assert_eq(tape.data.events.size(), 5)
	var path := _folder.path_join("roundtrip.vtr")
	var saved: Dictionary = tape.save_file(path)
	assert_false(saved.has("error"), str(saved))
	var loaded := Tape.load_file(path)
	assert_false(loaded.has("error"), str(loaded))
	assert_eq(loaded.get("data"), tape.data)
	assert_gt(saved.compressed_bytes, 0)
	for i in tape.data.frames.size():
		assert_almost_eq(float(tape.data.frames[i].t), interval * i, 0.000001)

func test_interpolation_keeps_discrete_values_until_the_boundary() -> void:
	var interval := Config.number("sample_interval_s")
	var tape := _tape()
	tape.capture(_frame(interval, 8.0, true))
	tape.finish()
	var middle: Dictionary = tape.frame_at(interval * 0.25)
	assert_almost_eq(float(middle.runners[0].progress), 2.0, 0.000001)
	assert_false(middle.runners[0].finished)
	assert_eq(middle.runners[0].finish_order, -1)
	assert_true(tape.frame_at(interval).runners[0].finished)
	assert_eq(tape.frame_at(interval).runners[0].finish_time, 1.25)
	assert_eq(tape.frame_at(-interval).runners[0].progress, 0.0)
	assert_eq(tape.frame_at(interval * 2.0).runners[0].progress, 8.0)

func _info(title: String) -> Dictionary:
	return {"format_version": Tape.FORMAT_VERSION, "game_version": Config.values().game_version, "created_unix": 0.0, "kind": "オフラインフリー対戦", "kind_color": Color.GREEN,
		"title": title, "field_size": 8, "pururin": "テスト", "place": 1, "winner_time": "2:00.00", "finished": true}

func test_only_the_newest_ones_are_kept_with_their_summaries() -> void:
	var tape := _tape()
	var keep := int(Config.number("keep_max"))
	# 名前は「保存した秒-細かい時刻」。数の大きいほうが新しい。
	for i in keep + 2:
		assert_false(tape.save_file(_folder.path_join("%d-%d.vtr" % [1000 + i, 5]), _info(str(i))).has("error"))
	var other := FileAccess.open(_folder.path_join("keep.txt"), FileAccess.WRITE)
	other.store_string("残す")
	other.close()
	assert_true(Tape.prune(keep, _folder).is_empty())
	for i in 2:
		assert_false(FileAccess.file_exists(_folder.path_join("%d-5.vtr" % (1000 + i))))
		assert_false(FileAccess.file_exists(_folder.path_join("%d-5.info" % (1000 + i))))
	assert_true(FileAccess.file_exists(_folder.path_join("%d-5.vtr" % 1002)))
	assert_true(FileAccess.file_exists(_folder.path_join("%d-5.info" % 1002)))
	assert_true(FileAccess.file_exists(_folder.path_join("keep.txt")))
	var rows := Tape.list(_folder)
	assert_eq(rows.size(), keep)
	assert_eq(rows[0].summary.title, str(keep + 1), "新しい順")
	assert_eq(rows.back().summary.title, "2")

func test_list_marks_vtrs_this_version_cannot_play() -> void:
	var tape := _tape()
	assert_false(tape.save_file(_folder.path_join("1-1.vtr")).has("error"), "見出しの無いVTR")
	var old := _info("古い版")
	old.game_version += "-違う版"
	assert_false(tape.save_file(_folder.path_join("2-1.vtr"), old).has("error"))
	assert_false(tape.save_file(_folder.path_join("3-1.vtr"), _info("今の版")).has("error"))
	var rows := Tape.list(_folder)
	assert_eq(rows.map(func(row: Dictionary) -> bool: return row.playable), [true, false, false])
	assert_eq(rows[0].summary.title, "今の版")
	assert_eq(rows[0].path, _folder.path_join("3-1.vtr"))

func test_missing_config_and_incompatible_tape_are_errors() -> void:
	var config := Config.values().duplicate(true)
	config.erase("warmup_s")
	assert_false(Config.validate(config).is_empty())
	var tape := _tape()
	tape.data.game_version += "-違う版"
	assert_eq(Tape.validate(tape.data), "この版では見られません")
	tape.data.game_version = Config.values().game_version
	tape.data.frames[0].runners[0].erase("progress")
	assert_false(Tape.validate(tape.data).is_empty())

func test_speed_steps_must_rise_and_include_normal_speed() -> void:
	assert_true(Config.validate(Config.values()).is_empty())
	assert_true(1.0 in Config.speeds())
	for speeds: Variant in [[], [2.0, 1.0], [0.5, 2.0], "1", [1.0, 99.0]]:
		var config := Config.values().duplicate(true)
		config["speeds"] = speeds
		assert_false(Config.validate(config).is_empty(), str(speeds))

func test_panel_texts_are_what_the_player_reads() -> void:
	assert_eq(ReplayPanel.time_text(47.56), "0:47.5")
	assert_eq(ReplayPanel.time_text(137.3), "2:17.3")
	assert_eq(ReplayPanel.speed_text(1.0), "×1")
	assert_eq(ReplayPanel.speed_text(0.25), "×0.25")
	assert_eq(ReplayPanel.DISPLAY_NAMES, ["全表示", "VTR操作盤のみ非表示", "VTR操作盤・レース中表示を非表示"])

func _hold_key(key: Key, pressed: bool) -> void:
	var event := InputEventKey.new()
	event.keycode = key
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()

func _key(key: Key) -> InputEventKey:
	var event := InputEventKey.new()
	event.physical_keycode = key
	event.pressed = true
	return event

func _pad(button: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	return event

## 導入（レース場 → パドック → ゲートイン）を A でとばし、終わるまで進める。
func _finish_intro(race: Node3D) -> void:
	var show: Node = race.get("_pre_race_show")
	assert_not_null(show, "VTRは導入から始まる")
	assert_true(race.call("_is_showing_pre_race"))
	var panel: CanvasLayer = race.get("_replay_panel")
	assert_false(panel.call("is_panel_visible"), "導入の間は、VTR操作盤を出さない")
	var clock: float = race.get("_replay_clock")
	race.call("_process_replay", 0.5)
	assert_eq(race.get("_replay_clock"), clock, "導入の間は、VTRの時計を進めない")
	race.call("_replay_input", _pad(JOY_BUTTON_A))
	# 画面の準備（表情の部品・はじめの描画）は、ふつうは毎コマ進む。ここでは先に済ませる。
	while race.call("_is_preparing"):
		race.call("_prepare_next_face")
		if race.has_node("FirstDrawWarmup"):
			race.get_node("FirstDrawWarmup").free()
	for i in 200:
		if not race.call("_is_showing_pre_race"):
			break
		race.call("_replay_input", _pad(JOY_BUTTON_A))
		show.call("_process", 0.1)
	assert_false(race.call("_is_showing_pre_race"))
	assert_eq(race.get("_replay_clock"), 0.0)
	assert_true(race.get("_replay_playing"))
	assert_true(panel.call("is_panel_visible"))

## 長い（60秒）VTRを、再生の場面で開く。
func _long_replay() -> Node3D:
	var tape := _tape()
	var distance: float = tape.data.header.distance_m
	tape.data.frames = [_frame(0.0), _frame(60.0, distance, true)]
	tape.set_result(60.0, [{"place": 1, "name": "テスト", "trainer": "テスト", "kind": "", "color": Color.RED, "player": true, "time_text": "1:00.00"}])
	Session.replay_data = tape.data
	var race := Scene.instantiate()
	add_child_autofree(race)
	race.set_process(false)
	_finish_intro(race)
	return race

func test_speed_hold_scan_display_and_quit_controls() -> void:
	var race := _long_replay()
	var speeds := Config.speeds()
	var step := 0.1
	race.call("_seek_replay", 10.0)
	# 再生速度：上で1段速く、下で1段遅く。端で止まる。
	race.call("_replay_input", _key(KEY_UP))
	var faster: float = speeds[mini(speeds.find(1.0) + 1, speeds.size() - 1)]
	race.call("_process_replay", step)
	assert_almost_eq(float(race.get("_replay_clock")), 10.0 + step * faster, 0.0001)
	for i in speeds.size() + 1:
		race.call("_replay_input", _pad(JOY_BUTTON_DPAD_DOWN))
	assert_eq(race.call("_replay_speed"), speeds[0])
	for i in speeds.size():
		race.call("_replay_input", _key(KEY_UP))
	assert_eq(race.call("_replay_speed"), speeds.back())
	# 短く押した右は、離したときに5秒とぶ。
	race.set("_replay_playing", false)
	race.call("_seek_replay", 10.0)
	_hold_key(KEY_RIGHT, true)
	race.call("_process_replay", Config.number("hold_s") * 0.5)
	_hold_key(KEY_RIGHT, false)
	race.call("_process_replay", 0.0)
	assert_almost_eq(float(race.get("_replay_clock")), 10.0 + Config.number("seek_s"), 0.0001)
	assert_false(race.get("_replay_playing"))
	# 長押しした左は、早戻し。離すと、その時刻から再生する。
	var from: float = race.get("_replay_clock")
	_hold_key(KEY_LEFT, true)
	race.call("_process_replay", Config.number("hold_s"))
	var scanned := from - Config.number("scan_speed") * Config.number("hold_s")
	assert_almost_eq(float(race.get("_replay_clock")), scanned, 0.0001)
	var panel: CanvasLayer = race.get("_replay_panel")
	assert_eq((panel.find_child("StateLabel", true, false) as Label).text, "早戻し")
	assert_eq((panel.find_child("SpeedChip", true, false) as Label).text, ReplayPanel.speed_text(Config.number("scan_speed")))
	_hold_key(KEY_LEFT, false)
	race.call("_process_replay", 0.0)
	assert_almost_eq(float(race.get("_replay_clock")), scanned, 0.0001)
	assert_true(race.get("_replay_playing"))
	# 視点の名前は、カメラの今の視点。
	var view_label := panel.find_child("ViewLabel", true, false) as Label
	assert_eq(view_label.text, "視点切替（現在：%s）" % Camera.VIEW_NAMES[Camera.View.DEFAULT])
	# SELECT：全表示 → VTR操作盤のみ非表示 → 全部非表示 → 全表示。押すたびに札が出る。
	var ui: CanvasLayer = race.get_node("UI")
	for mode in [1, 2, 0]:
		race.call("_replay_input", _pad(JOY_BUTTON_BACK))
		assert_eq(panel.call("is_panel_visible"), mode == 0)
		assert_eq(ui.visible, mode < 2)
		assert_eq(panel.call("toast_text"), ReplayPanel.DISPLAY_NAMES[mode])
		# 札の高さは、文字の高さだけ（前の札の位置に引きずられない）。
		var toast := panel.find_child("DisplayToast", true, false) as Control
		assert_almost_eq(toast.size.y, toast.get_combined_minimum_size().y, 0.5)
	# B では終わらない。START でメニューを開く（はじめのカーソルは「再生を続ける」）。メニューの間は時計が止まる。
	race.call("_replay_input", _pad(JOY_BUTTON_B))
	assert_false(panel.call("is_menu_open"), "B で観戦をやめない")
	race.call("_replay_input", _pad(JOY_BUTTON_START))
	assert_true(panel.call("is_menu_open"))
	assert_eq(get_viewport().gui_get_focus_owner(), panel.find_child("ReplayMenuContinue", true, false))
	var clock: float = race.get("_replay_clock")
	race.call("_process_replay", step)
	assert_eq(race.get("_replay_clock"), clock)
	# 上下でカーソルが動く。
	race.call("_replay_input", _pad(JOY_BUTTON_DPAD_DOWN))
	assert_eq(get_viewport().gui_get_focus_owner(), panel.find_child("ReplayMenuPaddock", true, false))
	race.call("_replay_input", _pad(JOY_BUTTON_DPAD_DOWN))
	assert_eq(get_viewport().gui_get_focus_owner(), panel.find_child("ReplayMenuQuit", true, false))
	race.call("_replay_input", _pad(JOY_BUTTON_DPAD_UP))
	race.call("_replay_input", _pad(JOY_BUTTON_DPAD_UP))
	# 「再生を続ける」で閉じる。B でも閉じる。
	race.call("_replay_input", _pad(JOY_BUTTON_A))
	assert_false(panel.call("is_menu_open"))
	race.call("_replay_input", _pad(JOY_BUTTON_START))
	race.call("_replay_input", _pad(JOY_BUTTON_B))
	assert_false(panel.call("is_menu_open"))
	assert_true(race.is_inside_tree())

func test_replay_scene_seeks_across_start_goal_and_results_without_simulation() -> void:
	var tape := _tape()
	var distance: float = tape.data.header.distance_m
	var finish_at := Config.number("warmup_s") + Gate.CLEAR_DELAY_S + 1.0
	tape.data.frames = [_frame(0.0), _frame(finish_at - 1.0, distance - 10.0), _frame(finish_at, distance, true), _frame(finish_at + Config.number("after_result_s") + 1.0, distance + 10.0, true)]
	tape.data.frames.back().runners[0].heart += 20.0
	tape.data.frames[0].started = false
	tape.data.frames[0].countdown = Math.Config.number("start_countdown_seconds")
	tape.data.events.append({"t": finish_at - 0.5, "id": Session.default_player_pururin_id(), "kind": "celebration"})
	tape.set_result(finish_at, [{"place": 1, "name": "テスト", "trainer": "テスト", "kind": "", "color": Color.RED, "player": true, "time_text": "0:01.25"}])
	Session.replay_data = tape.data
	var race := Scene.instantiate()
	add_child_autofree(race)
	race.set_process(false)
	_finish_intro(race)
	assert_null(race.get("_brain"))
	var runner: Node3D = race.get("_runners")[0]
	assert_false(runner.is_processing())
	assert_false(runner.get_node("Body").is_processing())
	race.call("_seek_replay", finish_at - 0.25)
	assert_not_null(race.get("_track").get_node_or_null("FinishCelebration"))
	race.call("_seek_replay", 0.0)
	assert_null(race.get("_track").get_node_or_null("FinishCelebration"))
	race.call("_seek_replay", finish_at)
	assert_null(race.get("_track").get_node_or_null("FinishCelebration"))
	assert_true(runner.is_finished())
	assert_eq(runner.get_finish_time(), 1.25)
	assert_true(race.get("_result_panel").visible)
	race.call("_seek_replay", tape.duration())
	assert_eq(race.get("_finish_hud_states")[runner]["heart_bpm"], tape.data.frames[2].runners[0].heart)
	assert_false(race.get("_track").get_node(Gate.ROOT_NAME).visible)
	race.call("_seek_replay", 0.0)
	assert_false(runner.is_finished())
	assert_false(race.get("_result_panel").visible)
	assert_true(race.get("_track").get_node(Gate.ROOT_NAME).visible)
	assert_true((race.get("_finish_hud_states") as Dictionary).is_empty())
	var event := InputEventKey.new()
	event.physical_keycode = KEY_X
	event.pressed = true
	race.call("_replay_input", event)
	var clock: float = race.get("_replay_clock")
	race.call("_process_replay", Config.number("sample_interval_s"))
	assert_eq(race.get("_replay_clock"), clock)
	assert_false(race.get("_replay_recording"))
	for key: Key in [KEY_RIGHT, KEY_LEFT]:
		_hold_key(key, true)
		race.call("_process_replay", 0.0)
		_hold_key(key, false)
		race.call("_process_replay", 0.0)
		assert_almost_eq(float(race.get("_replay_clock")), minf(Config.number("seek_s"), tape.duration()) if key == KEY_RIGHT else 0.0, 0.000001)
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	race.call("_replay_input", pad)
	assert_true(race.get("_replay_playing"))
	assert_eq(Engine.time_scale, 1.0)

func test_recording_starts_with_the_behind_view_and_keeps_the_whole_countdown() -> void:
	Session.select_distance(Session.DEFAULT_DISTANCE_M)
	Session.select_full_field(Session.default_player_pururin_id())
	var race := Scene.instantiate()
	add_child_autofree(race)
	race.set_process(false)
	while race.call("_is_preparing"):
		race.call("_prepare_next_face")
		if race.has_node("FirstDrawWarmup"):
			race.get_node("FirstDrawWarmup").free()
	# 導入（レース場・パドック・ゲートイン）の間は、まだ記録しない。
	assert_true(race.call("_is_showing_pre_race"))
	assert_false(race.get("_replay_recording"))
	race.get("_pre_race_show").call("finish_now")
	# 後ろからの画面に替わった所から記録する。入場の待ちも入る（まだ数えていない）。
	assert_true(race.get("_replay_recording"))
	var tape: RefCounted = race.get("_replay_tape")
	assert_false(bool(tape.data.frames[0].counting))
	assert_false(bool(tape.data.frames[0].started))
	race.call("_update_before_start", Math.Config.number("race_entry_wait_seconds") + 0.1)
	var kinds := (tape.data.events as Array).map(func(event: Dictionary) -> String: return str(event.kind))
	assert_eq(kinds, ["countdown"], "カウントダウンの始まりを、はじめから記録する")
	assert_eq(Tape.validate(tape.data), "", "記録したVTRは、そのまま読める")
	assert_eq(tape.data.header.label, race.call("race_label"), "レースの名前も残す（VTRの上の帯に出す）")
	# 一覧の見出し：まだ結果が無いので「途中まで」。自分の子の名前と頭数。
	var info: Dictionary = race.call("_replay_summary")
	assert_false(info.finished)
	assert_eq(info.place, -1)
	assert_eq(info.field_size, (race.get("_runners") as Array).size())
	assert_eq(info.pururin, str(race.get("_player").get("display_name")))
	assert_eq(info.title, race.call("race_label").title)
	assert_eq(info.game_version, Config.values().game_version)
	assert_false(race.get("_race_started"))
	# テストのレースは、閉じるときに保存しない。
	race.set("_replay_recording", false)

func test_vtr_list_shows_saved_races_newest_first() -> void:
	var tape := _tape()
	assert_false(tape.save_file(_folder.path_join("1-1.vtr"), _info("前のレース")).has("error"))
	var second := _info("あとのレース")
	second.place = 3
	assert_false(tape.save_file(_folder.path_join("2-1.vtr"), second).has("error"))
	assert_false(tape.save_file(_folder.path_join("3-1.vtr")).has("error"))
	var screen: Control = ListScene.instantiate()
	screen.set("folder", _folder)
	add_child_autofree(screen)
	var rows := screen.find_child("List", true, false).get_children()
	assert_eq(rows.size(), 3)
	assert_eq(get_viewport().gui_get_focus_owner(), rows[0], "はじめは、いちばん新しい行")
	var texts := func(row: Node) -> Array: return row.find_children("*", "Label", true, false).map(func(label: Label) -> String: return label.text)
	assert_true("この版では見られません" in texts.call(rows[0]))
	assert_true("あとのレース" in texts.call(rows[1]))
	assert_true("3着／8体" in texts.call(rows[1]))
	assert_true("1着／8体" in texts.call(rows[2]))
	# 見られない行を選ぶと、理由を出す（画面は替えない）。
	rows[0].pressed.emit()
	assert_true((screen.find_child("Message", true, false) as Label).visible)
	assert_true(Session.replay_data.is_empty())

func test_vtr_list_without_vtrs_says_how_to_make_one() -> void:
	var screen: Control = ListScene.instantiate()
	screen.set("folder", _folder)
	add_child_autofree(screen)
	assert_not_null(screen.find_child("Empty", true, false))

func test_replay_shows_vtr_tag_recorded_paddock_and_a_visible_countdown() -> void:
	var tape := _tape()
	var countdown := _frame(0.0)
	countdown.started = false
	countdown.counting = true
	countdown.countdown = 1.6
	tape.data.frames = [countdown, _frame(5.0)]
	Session.replay_data = tape.data
	var race := Scene.instantiate()
	add_child_autofree(race)
	race.set_process(false)
	# 導入の上の帯：記録したレースの名前に、「VTR観戦」の札を足す。レース中の右上の札は、記録した名前のまま。
	var label: Dictionary = race.call("_pre_race_label")
	assert_eq(label.tags[0][0], "VTR観戦")
	assert_eq(label.title, tape.data.header.label.title)
	assert_eq(race.call("race_label"), tape.data.header.label)
	# パドック：レースのときと同じ出走表の画面を、記録した出走表で、見るだけで重ねる。
	race.call("_open_replay_paddock")
	var overlay: Control = race.get_node("UI/PaddockOverlay")
	assert_true(overlay.get("read_only"))
	assert_eq(overlay.get("recorded_entries"), tape.data.header.entries)
	assert_not_null(overlay.find_child("Gate1", true, false))
	# カウントダウン：数字は、出てからの秒数に合わせて見える（毎コマ出し直して透明のままにしない）。
	race.call("_apply_replay_frame", 0.0, 0.0)
	var view: Control = race.get("_start_countdown_view")
	assert_true(view.call("is_counting"))
	assert_almost_eq(float(view.get("_count_time")), 0.4, 0.0001)
	assert_eq(float(view.get("top_limit")), float(race.get("_replay_panel").call("bottom_edge")), "数字は、上の操作盤にかからない高さに出す")
	# スタート前の待ちの間は、START! を出さない。
	countdown.counting = false
	tape.data.frames[0] = countdown
	race.call("_apply_replay_frame", 0.0, 0.0)
	assert_false(view.call("is_counting"))
	assert_eq(float(view.get("_start_time")), -1.0)

func test_replay_returns_to_the_intro_and_keeps_the_gate_in_list() -> void:
	var race := _long_replay()
	var panel: CanvasLayer = race.get("_replay_panel")
	# START のメニューの「パドックへ戻る」で、導入のはじめ（レース場）から見直す。
	race.call("_seek_replay", 20.0)
	race.call("_replay_input", _pad(JOY_BUTTON_START))
	race.call("_replay_input", _pad(JOY_BUTTON_DPAD_DOWN))
	race.call("_replay_input", _pad(JOY_BUTTON_A))
	assert_false(panel.call("is_menu_open"))
	assert_true(race.call("_is_showing_pre_race"), "導入へ戻る")
	var show: Node = race.get("_pre_race_show")
	assert_eq(int(show.get("_stage")), PreRaceShow.STAGE_OVERVIEW, "導入のはじめ（レース場）から")
	assert_false(panel.call("is_panel_visible"))
	assert_false(race.get("_replay_playing"))
	assert_eq(race.get("_replay_clock"), 0.0)
	# 導入の間も START のメニューを開け、その間は導入が止まる。
	race.call("_replay_input", _pad(JOY_BUTTON_START))
	assert_true(panel.call("is_menu_open"))
	assert_true(bool((show.get("is_paused") as Callable).call()))
	race.call("_replay_input", _pad(JOY_BUTTON_START))
	assert_false(panel.call("is_menu_open"))
	# パドックで A を押すと、ゲートインへ進む（ゲートインをとばさない）。
	show.set("_next_stage", -1)
	show.call("_enter", PreRaceShow.STAGE_PADDOCK)
	race.call("_replay_input", _pad(JOY_BUTTON_A))
	assert_true(PreRaceShow.STAGE_INTRO in [int(show.get("_stage")), int(show.get("_next_stage"))], "パドックの次はゲートイン")
	# ゲートインの出走表：記録した出走表で出し、Y で出し入れする。
	race.call("_open_gate_in_list")
	var list: Control = race.get("_gate_in_list")
	assert_eq(list.get("recorded_entries"), (Session.replay_data.header.entries as Array))
	race.call("_replay_input", _pad(JOY_BUTTON_Y))
	assert_false(list.visible)
	race.call("_replay_input", _pad(JOY_BUTTON_Y))
	assert_true(list.visible)
	# 導入をとばすと、また記録のはじめから再生する。
	_finish_intro(race)
