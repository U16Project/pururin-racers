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
const CameraConfig := preload("res://scripts/config/race_camera_config.gd")
const Camera := preload("res://scripts/local_race_camera.gd")
const VtrList := preload("res://scripts/replay/vtr_list.gd")
const ListScene := preload("res://scenes/vtr_list.tscn")
const PreRaceShow := preload("res://scripts/presentation/pre_race_show.gd")
var _folder := "user://test_replay_%d" % Time.get_ticks_usec()
var _saved_folder := _folder + "_saved"

func after_each() -> void:
	Session.replay_data = {}
	VtrList._last_room = 0
	VtrList._last_path = ""
	for key: Key in [KEY_LEFT, KEY_RIGHT, KEY_SHIFT, KEY_W, KEY_A, KEY_S, KEY_D, KEY_Q, KEY_E, KEY_COMMA, KEY_PERIOD]:
		_hold_key(key, false)
	for axis: JoyAxis in [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y, JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT]:
		_camera_axis(axis, 0.0)
	for folder in [_folder, _saved_folder]:
		if DirAccess.dir_exists_absolute(folder):
			for name in DirAccess.get_files_at(folder):
				DirAccess.remove_absolute(folder.path_join(name))
			DirAccess.remove_absolute(folder)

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
	assert_eq(view_label.text, Camera.VIEW_NAMES[Camera.View.DEFAULT])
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

## オンラインのレースの記録には、自分の枠にも通信の番号が残る。再生では、それでサーバー扱いにならず、自分のぷるりんを追って、画面も動く。
func test_online_recording_replays_with_own_runner_camera_and_screen() -> void:
	var tape := _tape()
	tape.data.header.entries[0]["peer_id"] = 2
	Session.replay_data = tape.data
	var race := Scene.instantiate()
	add_child_autofree(race)
	race.set_process(false)
	assert_false(race.call("_is_online_host"))
	var runner: Node3D = race.get("_runners")[0]
	assert_eq(race.get("_player"), runner)
	assert_eq(race.get("_camera").get("_target"), runner)
	assert_false(runner.get("remote_controlled"))
	assert_true(runner.get("presentation_enabled"))
	assert_ne(race.get("_camera").process_mode, Node.PROCESS_MODE_DISABLED)
	assert_ne(race.get_node("UI").process_mode, Node.PROCESS_MODE_DISABLED)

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
	# 結果の板の下のボタンは「観戦をやめる」。板が出ている間は B で押せる（ここでは場面を変えないよう、押されたかだけ数える）。
	var quit_button: Button = race.get("_result_return_button")
	assert_eq(quit_button.text, "観戦をやめる")
	quit_button.pressed.disconnect(Callable(race, "_return_to_race_select"))
	var presses := [0]
	quit_button.pressed.connect(func() -> void: presses[0] += 1)
	race.call("_replay_input", _pad(JOY_BUTTON_B))
	assert_eq(presses[0], 1)
	race.call("_seek_replay", tape.duration())
	assert_eq(race.get("_finish_hud_states")[runner]["heart_bpm"], tape.data.frames[2].runners[0].heart)
	assert_false(race.get("_track").get_node(Gate.ROOT_NAME).visible)
	race.call("_seek_replay", 0.0)
	assert_false(runner.is_finished())
	assert_false(race.get("_result_panel").visible)
	race.call("_replay_input", _pad(JOY_BUTTON_B))
	assert_eq(presses[0], 1, "板が出ていない間の B では、観戦をやめない")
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
	screen.set("saved_folder", _saved_folder)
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
	screen.set("saved_folder", _saved_folder)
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

## 実際の入力部品へスティックを入れる。テスト後は必ず中立へ戻す。
func _camera_axis(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.device = 0
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _replay_camera() -> Camera3D:
	var target := Node3D.new()
	add_child_autofree(target)
	var camera := Camera3D.new()
	camera.set_script(Camera)
	add_child_autofree(camera)
	camera.set_process(false)
	camera.set("input_allowed", func() -> bool: return true)
	camera.call("set_follow_target", target)
	camera.call("enable_replay")
	return camera


func test_follow_controls_and_independent_resets_in_replay_and_live() -> void:
	for replay: bool in [false, true]:
		var camera := _replay_camera()
		camera.set("replay_enabled", replay)
		var dt := Config.number("sample_interval_s")
		var distance := CameraConfig.number("camera_move_mps") * dt
		var angle := CameraConfig.number("camera_turn_radps") * dt
		var start := camera.position
		_camera_axis(JOY_AXIS_LEFT_Y, -1.0)
		camera.call("_process", dt)
		_camera_axis(JOY_AXIS_LEFT_Y, 0.0)
		assert_almost_eq(camera.position.z, start.z - distance, 0.0001)
		_camera_axis(JOY_AXIS_LEFT_X, 1.0)
		camera.call("_process", dt)
		_camera_axis(JOY_AXIS_LEFT_X, 0.0)
		var expected := Basis(Vector3.UP, angle) * Vector3(0.0, start.y, start.z - distance)
		assert_true(camera.position.is_equal_approx(expected))
		var target: Node3D = camera.get("_target")
		assert_true((-camera.basis.z).is_equal_approx((target.position + Vector3.UP * Camera.LOOK_TARGET_HEIGHT_M - expected).normalized()))
		var moved := camera.position
		_camera_axis(JOY_AXIS_RIGHT_X, 1.0)
		camera.call("_process", dt)
		_camera_axis(JOY_AXIS_RIGHT_X, 0.0)
		assert_true(camera.position.is_equal_approx(moved))
		var turned := camera.basis
		camera.call("_process", dt)
		assert_true(camera.basis.is_equal_approx(turned))
		_hold_key(KEY_E, true)
		camera.call("_process", dt)
		_hold_key(KEY_E, false)
		assert_true(camera.basis.is_equal_approx(turned), "スライドは向きを変えない")
		assert_almost_eq(camera.position.distance_to(moved), distance, 0.0001)
		camera.call("_camera_input", _key(KEY_F))
		assert_eq(camera.get("_back_offset"), 0.0)
		assert_eq(camera.get("_yaw_offset"), 0.0)
		assert_almost_eq(float(camera.get("_lateral_offset")), distance, 0.0001)
		assert_true((camera.get("_look_offset") as Vector2).is_equal_approx(Vector2(-angle, 0.0)))
		camera.call("_camera_input", _key(KEY_R))
		assert_eq(camera.get("_look_offset"), Vector2.ZERO)
		assert_almost_eq(float(camera.get("_lateral_offset")), distance, 0.0001)
		# Yは3種類のずれを消さない。
		camera.set("_back_offset", -distance)
		camera.set("_yaw_offset", angle)
		camera.set("_look_offset", Vector2(angle, angle))
		camera.call("_camera_input", _pad(JOY_BUTTON_Y))
		assert_eq(camera.get("view"), Camera.View.FAR)
		assert_almost_eq(float(camera.get("_back_offset")), -distance, 0.0001)
		assert_eq(camera.get("_yaw_offset"), angle)
		assert_eq(camera.get("_look_offset"), Vector2(angle, angle))
		_hold_key(KEY_Q, true)
		_hold_key(KEY_E, true)
		camera.call("_process", dt)
		_hold_key(KEY_Q, false)
		_hold_key(KEY_E, false)
		assert_eq(camera.get("_lateral_offset"), 0.0)
		assert_almost_eq(float(camera.get("_back_offset")), -distance, 0.0001)
		assert_eq(camera.get("_yaw_offset"), angle)
		assert_eq(camera.get("_look_offset"), Vector2(angle, angle))



func test_replay_free_camera_keeps_pose_moves_horizontally_and_clamps_height() -> void:
	var camera := _replay_camera()
	var start := camera.transform
	camera.call("replay_input", _key(KEY_Z))
	assert_true(camera.get("replay_free"))
	assert_true(camera.transform.is_equal_approx(start))
	var dt := Config.number("sample_interval_s")
	_camera_axis(JOY_AXIS_RIGHT_X, 1.0)
	_camera_axis(JOY_AXIS_RIGHT_Y, -1.0)
	camera.call("_process", dt)
	_camera_axis(JOY_AXIS_RIGHT_X, 0.0)
	_camera_axis(JOY_AXIS_RIGHT_Y, 0.0)
	assert_true(camera.position.is_equal_approx(start.origin))
	var before := camera.position
	var yaw := camera.rotation.y
	_camera_axis(JOY_AXIS_LEFT_Y, -1.0)
	camera.call("_process", dt)
	_camera_axis(JOY_AXIS_LEFT_Y, 0.0)
	var expected := before + Basis(Vector3.UP, yaw) * Vector3.FORWARD * CameraConfig.number("camera_free_move_mps") * dt
	assert_true(camera.position.is_equal_approx(expected))
	assert_almost_eq(camera.position.y, before.y, 0.0001)
	before = camera.position
	_hold_key(KEY_PERIOD, true)
	camera.call("_process", dt)
	_hold_key(KEY_PERIOD, false)
	assert_almost_eq(camera.position.y, before.y + CameraConfig.number("camera_vertical_mps") * dt, 0.0001)
	assert_almost_eq(camera.position.x, before.x, 0.0001)
	assert_almost_eq(camera.position.z, before.z, 0.0001)
	_hold_key(KEY_COMMA, true)
	camera.call("_process", (camera.position.y + 1.0) / CameraConfig.number("camera_vertical_mps"))
	_hold_key(KEY_COMMA, false)
	assert_almost_eq(camera.position.y, CameraConfig.number("camera_min_height_m"), 0.0001)
	camera.call("replay_input", _key(KEY_Z))
	assert_false(camera.get("replay_free"))
	assert_eq(camera.get("_look_offset"), Vector2.ZERO)
	assert_true(camera.transform.is_equal_approx(start))


func test_free_analog_slide_entry_resets_and_restores_follow_offsets() -> void:
	var camera := _replay_camera()
	var target: Node3D = camera.get("_target")
	camera.set("_back_offset", 1.0)
	camera.set("_yaw_offset", 0.3)
	camera.set("_lateral_offset", 0.5)
	camera.set("_look_offset", Vector2(0.2, 0.1))
	camera.call("_apply")
	var entry := camera.transform
	camera.call("replay_input", _pad(JOY_BUTTON_X))
	var dt := Config.number("sample_interval_s")
	for strength: float in [0.5, 1.0]:
		camera.call("replay_input", _pad(JOY_BUTTON_LEFT_STICK))
		_camera_axis(JOY_AXIS_LEFT_Y, -strength)
		camera.call("_process", dt)
		_camera_axis(JOY_AXIS_LEFT_Y, 0.0)
		var expected := entry.origin + Basis(Vector3.UP, camera.rotation.y) * Vector3.FORWARD * strength * CameraConfig.number("camera_free_move_mps") * dt
		assert_true(camera.position.is_equal_approx(expected))
	var before := camera.position
	var basis := camera.basis
	_hold_key(KEY_E, true)
	camera.call("_process", dt)
	_hold_key(KEY_E, false)
	assert_true(camera.position.is_equal_approx(before + Basis(Vector3.UP, camera.rotation.y) * Vector3.RIGHT * CameraConfig.number("camera_free_move_mps") * dt))
	assert_true(camera.basis.is_equal_approx(basis))
	var pose := camera.transform
	_hold_key(KEY_Q, true)
	_hold_key(KEY_E, true)
	camera.call("_process", dt)
	_hold_key(KEY_Q, false)
	_hold_key(KEY_E, false)
	camera.call("replay_input", _pad(JOY_BUTTON_Y))
	assert_true(camera.transform.is_equal_approx(pose))
	var mouse := InputEventMouseMotion.new()
	mouse.relative = Vector2(12.0, 8.0)
	mouse.button_mask = MOUSE_BUTTON_MASK_RIGHT
	camera.call("replay_input", mouse)
	var rotated := camera.basis
	camera.call("replay_input", _key(KEY_F))
	assert_true(camera.position.is_equal_approx(entry.origin))
	assert_true(camera.basis.is_equal_approx(rotated))
	camera.position += Vector3.ONE
	before = camera.position
	camera.call("replay_input", _key(KEY_R))
	assert_true(camera.position.is_equal_approx(before))
	assert_true(camera.basis.is_equal_approx(entry.basis))
	target.position += Vector3(10.0, 0.0, 10.0)
	pose = camera.transform
	camera.call("set_follow_target", target)
	assert_true(camera.transform.is_equal_approx(pose))
	assert_eq(camera.get("_target"), target)
	camera.call("replay_input", _pad(JOY_BUTTON_X))
	assert_true(camera.transform.is_equal_approx(Transform3D(entry.basis, entry.origin + target.position)))



func test_replay_keyboard_mouse_pitch_limits_and_input_lock() -> void:
	var camera := _replay_camera()
	var start := camera.transform
	for key: Key in [KEY_A, KEY_D, KEY_W]:
		_hold_key(key, true)
		camera.call("_process", Config.number("sample_interval_s"))
		_hold_key(key, false)
		assert_true(camera.transform.is_equal_approx(start), "Shiftなしは見回さない")
	_hold_key(KEY_SHIFT, true)
	_hold_key(KEY_S, true)
	camera.call("replay_input", _key(KEY_S))
	camera.call("_process", Config.number("sample_interval_s"))
	_hold_key(KEY_S, false)
	_hold_key(KEY_SHIFT, false)
	assert_eq(camera.get("view"), Camera.View.DEFAULT, "Shift+SでYを押さない")
	assert_gt(camera.position.z, start.origin.z)
	var mouse := InputEventMouseMotion.new()
	mouse.relative = Vector2(10.0, -10.0)
	mouse.button_mask = MOUSE_BUTTON_MASK_RIGHT
	var before := camera.position
	camera.call("replay_input", mouse)
	assert_true(camera.position.is_equal_approx(before))
	assert_eq(camera.get("_look_offset"), -mouse.relative * CameraConfig.number("camera_mouse_rad_per_pixel"))
	camera.call("replay_input", _pad(JOY_BUTTON_X))
	for sign_value: float in [-1.0, 1.0]:
		mouse.relative.y = sign_value * 100000.0
		camera.call("replay_input", mouse)
		assert_almost_eq(camera.rotation.x, -sign_value * deg_to_rad(CameraConfig.number("camera_pitch_limit_deg")), 0.0001)
	camera.set("input_allowed", func() -> bool: return false)
	var pose := camera.transform
	camera.call("replay_input", _key(KEY_Z))
	_hold_key(KEY_SHIFT, true)
	_hold_key(KEY_W, true)
	camera.call("_process", 1.0)
	_hold_key(KEY_W, false)
	_hold_key(KEY_SHIFT, false)
	assert_true(camera.get("replay_free"))
	assert_true(camera.transform.is_equal_approx(pose))


func test_replay_free_camera_keeps_play_seek_guides_and_menu_lock() -> void:
	var race := _long_replay()
	var camera := race.get_node("Camera3D") as Camera3D
	var panel: CanvasLayer = race.get("_replay_panel")
	race.call("_replay_input", _key(KEY_Z))
	var pose := camera.transform
	var target: Node3D = camera.get("_target")
	race.call("_replay_input", _pad(JOY_BUTTON_A))
	assert_false(race.get("_replay_playing"))
	for key: Key in [KEY_RIGHT, KEY_LEFT]:
		var clock: float = race.get("_replay_clock")
		_hold_key(key, true)
		race.call("_process_replay", Config.number("hold_s") * 0.5)
		_hold_key(key, false)
		race.call("_process_replay", 0.0)
		assert_almost_eq(float(race.get("_replay_clock")), clock + Config.number("seek_s") * (1.0 if key == KEY_RIGHT else -1.0), 0.0001)
		assert_true(camera.transform.is_equal_approx(pose))
	assert_true(panel.get("_free_guide").visible)
	assert_false(panel.get("_follow_guide").visible)
	assert_eq(panel.get("_free_view_label").text, "自由カメラ")
	assert_false(_guide_text(panel.get("_free_guide")).contains("速さ"))
	assert_eq(camera.get("_target"), target)
	race.call("_replay_input", _pad(JOY_BUTTON_A))
	assert_true(race.get("_replay_playing"))
	race.call("_process_replay", Config.number("sample_interval_s"))
	assert_true(camera.transform.is_equal_approx(pose))
	race.call("_replay_input", _pad(JOY_BUTTON_START))
	race.call("_replay_input", _key(KEY_Z))
	assert_true(camera.get("replay_free"))
	race.call("_replay_input", _pad(JOY_BUTTON_START))
	race.call("_replay_input", _key(KEY_Z))
	race.call("_process_replay", 0.0)
	assert_true(panel.get("_follow_guide").visible)
	assert_false(panel.get("_free_guide").visible)
	race.call("_replay_input", _key(KEY_Z))
	race.call("_back_to_replay_paddock")
	assert_false(camera.get("replay_free"))
	assert_eq(camera.get("_look_offset"), Vector2.ZERO)
	race.call("_replay_input", _key(KEY_Z))
	assert_false(camera.get("replay_free"), "導入は操作を受けない")


func test_shared_camera_config_validation_and_removed_replay_setting() -> void:
	assert_true(CameraConfig.validate(CameraConfig.values()).is_empty())
	for key: String in CameraConfig.values():
		var data := CameraConfig.values().duplicate(true)
		data.erase(key)
		assert_false(CameraConfig.validate(data).is_empty(), key + " 必須")
		for invalid: Variant in [-1.0, INF, "bad"]:
			data = CameraConfig.values().duplicate(true)
			data[key] = invalid
			assert_false(CameraConfig.validate(data).is_empty(), key + " 範囲・型")
	var unknown := CameraConfig.values().duplicate(true)
	unknown.camera_unknown = 1.0
	assert_false(CameraConfig.validate(unknown).is_empty())
	var replay_data := Config.values().duplicate(true)
	replay_data.camera_speed_steps = [1.0]
	assert_false(Config.validate(replay_data).is_empty())

func _guide_text(node: Node) -> String:
	var result: String = node.text if node is Label or node is Button else ""
	for child in node.get_children():
		result += _guide_text(child)
	return result



func test_live_x_keeps_camera_and_stick_does_not_steer_but_dpad_and_touch_do() -> void:
	var camera := _replay_camera()
	camera.set("replay_enabled", false)
	var pose := camera.transform
	camera.call("_unhandled_input", _pad(JOY_BUTTON_X))
	assert_false(camera.get("replay_free"))
	assert_true(camera.transform.is_equal_approx(pose))
	var race_input = load("res://scripts/input/race_controller_input.gd")
	var touch = load("res://scripts/input/touch_pad_input.gd")
	_camera_axis(JOY_AXIS_LEFT_X, 1.0)
	assert_eq(race_input.line_axis(), 0.0)
	_camera_axis(JOY_AXIS_LEFT_X, 0.0)
	for direction: float in [-1.0, 1.0]:
		touch.set_axis(JOY_AXIS_LEFT_X, direction)
		assert_eq(race_input.line_axis(), direction)
		assert_eq(race_input.camera_stick(JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y), Vector2.ZERO)
		touch.set_axis(JOY_AXIS_LEFT_X, 0.0)
		var event := _pad(JOY_BUTTON_DPAD_LEFT if direction < 0.0 else JOY_BUTTON_DPAD_RIGHT)
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		assert_eq(race_input.line_axis(), direction)
		event = event.duplicate()
		event.pressed = false
		Input.parse_input_event(event)
		Input.flush_buffered_events()



func test_replay_camera_guides_fit_in_the_existing_panel_width() -> void:
	var panel := ReplayPanel.new()
	add_child_autofree(panel)
	for free_camera: bool in [false, true]:
		panel.call("show_camera_guide", free_camera)
		panel.call("show_state", "pause", 1.0, 0.0, 60.0, "自由カメラ" if free_camera else "上方視点")
		await get_tree().process_frame
		await get_tree().process_frame
		var row: HBoxContainer = panel.get("_free_guide" if free_camera else "_follow_guide")
		var style: StyleBoxFlat = panel.get("_panel_style")
		assert_lte(row.get_combined_minimum_size().x, ReplayPanel.PANEL_WIDTH - style.content_margin_left - style.content_margin_right, "案内を2行に収める")


func test_replay_follow_offsets_and_y_keep_the_recorded_goal_orbit() -> void:
	var camera := _replay_camera()
	var target: Node3D = camera.get("_target")
	var script := GDScript.new()
	script.source_code = "extends Node3D\nfunc is_finished() -> bool:\n\treturn true\n"
	script.reload()
	target.set_script(script)
	var seconds := Camera.GOAL_VIEW_DELAY_S + Camera.GOAL_SWING_SECONDS
	camera.call("set_follow_target", target, seconds)
	var dt := Config.number("sample_interval_s")
	_camera_axis(JOY_AXIS_LEFT_X, 1.0)
	camera.call("_process", dt)
	_camera_axis(JOY_AXIS_LEFT_X, 0.0)
	var forward := Basis(Vector3.UP, Camera.goal_orbit_angle(seconds) + CameraConfig.number("camera_turn_radps") * dt) * Vector3.FORWARD
	var settings: Dictionary = Camera.VIEW_SETTINGS[Camera.View.DEFAULT]
	var expected := -forward * float(settings.back) + Vector3.UP * float(settings.height)
	assert_true(camera.position.is_equal_approx(expected))
	camera.call("set_follow_target", target, seconds)
	assert_true(camera.position.is_equal_approx(expected), "追うカメラのずれは時刻移動でも残す")
	camera.call("replay_input", _pad(JOY_BUTTON_Y))
	settings = Camera.VIEW_SETTINGS[Camera.View.FAR]
	expected = -forward * float(settings.back) + Vector3.UP * float(settings.height)
	assert_true(camera.position.is_equal_approx(expected), "Yでもゴール後の回り込みは続く")
	camera.call("replay_input", _pad(JOY_BUTTON_X))
	camera.call("replay_input", _pad(JOY_BUTTON_X))
	assert_eq(camera.get("view"), Camera.View.FAR)
	assert_true(camera.position.is_equal_approx(expected))


func test_view_change_keeps_distance_offset_at_the_view_boundary() -> void:
	var camera := _replay_camera()
	var original_offset := Camera.BACK_MIN_M - float(Camera.VIEW_SETTINGS[Camera.View.OVERHEAD].back)
	camera.set("view", Camera.View.OVERHEAD)
	camera.set("_back_offset", original_offset)
	camera.call("replay_input", _pad(JOY_BUTTON_Y))
	camera.call("_process", Config.number("sample_interval_s"))
	assert_eq(camera.get("_back_offset"), original_offset)
	camera.call("replay_input", _pad(JOY_BUTTON_Y))
	camera.call("replay_input", _pad(JOY_BUTTON_Y))
	assert_eq(camera.get("view"), Camera.View.OVERHEAD)
	assert_almost_eq(camera.position.z, Camera.BACK_MIN_M, 0.0001)


func test_live_keyboard_shift_and_mouse_keep_offsets_and_limit_pitch() -> void:
	var camera := _replay_camera()
	camera.set("replay_enabled", false)
	var pose := camera.transform
	for key: Key in [KEY_W, KEY_A, KEY_D]:
		_hold_key(key, true)
		camera.call("_process", Config.number("sample_interval_s"))
		_hold_key(key, false)
		assert_true(camera.transform.is_equal_approx(pose))
	var dt := Config.number("sample_interval_s")
	_hold_key(KEY_SHIFT, true)
	_hold_key(KEY_W, true)
	camera.call("_process", dt)
	_hold_key(KEY_W, false)
	_hold_key(KEY_SHIFT, false)
	assert_almost_eq(camera.position.z, pose.origin.z - CameraConfig.number("camera_move_mps") * dt, 0.0001)
	var position_before := camera.position
	var mouse := InputEventMouseMotion.new()
	mouse.button_mask = MOUSE_BUTTON_MASK_RIGHT
	for sign_value: float in [-1.0, 1.0]:
		mouse.relative = Vector2(0.0, sign_value * 100000.0)
		camera.call("_camera_input", mouse)
		assert_true(camera.position.is_equal_approx(position_before))
		assert_lte(absf(camera.rotation.x), deg_to_rad(CameraConfig.number("camera_pitch_limit_deg")) + 0.0001)
	camera.call("_camera_input", _key(KEY_R))
	assert_eq(camera.get("_look_offset"), Vector2.ZERO)
	assert_true(camera.position.is_equal_approx(position_before))


func _vtr_screen() -> Control:
	var screen := ListScene.instantiate()
	screen.set("folder", _folder)
	screen.set("saved_folder", _saved_folder)
	add_child_autofree(screen)
	return screen

func test_saved_copy_is_identical_unique_and_not_pruned() -> void:
	var path := _folder.path_join("1-1.vtr")
	assert_false(_tape().save_file(path, _info("保存するレース")).has("error"))
	assert_false(Tape.save_copy(path, _saved_folder).has("error"))
	var saved := Tape.saved_path(path, _saved_folder)
	assert_eq(FileAccess.get_file_as_bytes(saved), FileAccess.get_file_as_bytes(path))
	assert_eq(FileAccess.get_file_as_bytes(Tape.summary_path(saved)), FileAccess.get_file_as_bytes(Tape.summary_path(path)))
	assert_false(Tape.save_copy(path, _saved_folder).has("error"))
	assert_eq(Tape.list(_saved_folder).size(), 1)
	var keep := int(Config.number("keep_max"))
	for i in keep:
		assert_false(_tape().save_file(_folder.path_join("%d-1.vtr" % (i + 2)), _info(str(i))).has("error"))
	assert_true(Tape.prune(keep, _folder).is_empty())
	assert_eq(Tape.list(_folder).size(), keep)
	assert_false(FileAccess.file_exists(path))
	assert_true(Tape.is_saved(path, _saved_folder))
	assert_true(FileAccess.file_exists(Tape.summary_path(saved)))

func test_rooms_x_save_star_counts_and_delete_confirmation() -> void:
	var path := _folder.path_join("1-1.vtr")
	assert_false(_tape().save_file(path, _info("保存するレース")).has("error"))
	var screen := _vtr_screen()
	assert_eq((screen.find_child("Room0", true, false) as Button).text, "最近のレース　1/%d" % int(Config.number("keep_max")))
	screen.call("_unhandled_input", _pad(JOY_BUTTON_X))
	assert_true(Tape.is_saved(path, _saved_folder))
	assert_true("★" in _guide_text(screen.find_child("List", true, false)))
	assert_true(_guide_text(screen.get("_hints")).contains("保存済み"))
	screen.call("_unhandled_input", _key(KEY_Z))
	assert_eq(Tape.list(_saved_folder).size(), 1)
	assert_eq((screen.find_child("Room1", true, false) as Button).text, "保存したVTR　1")
	screen.call("_unhandled_input", _pad(JOY_BUTTON_RIGHT_SHOULDER))
	assert_eq(screen.get("_room"), 1)
	screen.call("_unhandled_input", _pad(JOY_BUTTON_X))
	assert_not_null(screen.get("_confirm"))
	assert_true(Tape.is_saved(path, _saved_folder), "確認前には消さない")
	assert_eq(get_viewport().gui_get_focus_owner().name, "DeleteNo")
	screen.find_child("DeleteNo", true, false).pressed.emit()
	assert_null(screen.get("_confirm"))
	assert_true(Tape.is_saved(path, _saved_folder))
	screen.call("save_or_delete")
	screen.call("_unhandled_input", _pad(JOY_BUTTON_B))
	assert_null(screen.get("_confirm"))
	assert_true(Tape.is_saved(path, _saved_folder))
	screen.call("save_or_delete")
	var yes: Button = screen.get("_confirm").find_child("DeleteYes", true, false)
	yes.grab_focus()
	screen.call("_unhandled_input", _pad(JOY_BUTTON_A))
	assert_false(Tape.is_saved(path, _saved_folder))
	assert_false(FileAccess.file_exists(Tape.summary_path(Tape.saved_path(path, _saved_folder))))
	assert_true(FileAccess.file_exists(path), "最近のレースは残す")
	assert_true(_guide_text(screen.find_child("Empty", true, false)).contains("最近のレースで X"))
	assert_eq((screen.find_child("Room1", true, false) as Button).text, "保存したVTR　0")
	screen.call("_unhandled_input", _key(KEY_COMMA))
	assert_eq(screen.get("_room"), 0)
	assert_false("★" in _guide_text(screen.find_child("List", true, false)))
	screen.call("_unhandled_input", _key(KEY_PERIOD))
	assert_eq(screen.get("_room"), 1)
	screen.call("_unhandled_input", _pad(JOY_BUTTON_LEFT_SHOULDER))
	assert_eq(screen.get("_room"), 0)

func test_playback_remembers_room_and_selected_row() -> void:
	for i in 3:
		var path := _folder.path_join("%d-1.vtr" % i)
		assert_false(_tape().save_file(path, _info(str(i))).has("error"))
		assert_false(Tape.save_copy(path, _saved_folder).has("error"))
	for room in VtrList.ROOMS.size():
		var screen = partial_double(VtrList).new()
		stub(screen, "_launch_replay").to_do_nothing()
		screen.folder = _folder
		screen.saved_folder = _saved_folder
		add_child_autofree(screen)
		screen.switch_room(room)
		var buttons: Array = screen.get("_list").get_children()
		buttons[1].grab_focus()
		var path: String = screen.get("_selected")
		buttons[1].pressed.emit()
		assert_false(Session.replay_data.is_empty())
		assert_eq(Session.replay_return_scene, VtrList.SCENE_PATH)
		screen.free()
		var returned := _vtr_screen()
		assert_eq(returned.get("_room"), room)
		assert_eq(returned.get("_selected"), path)
		assert_eq(get_viewport().gui_get_focus_owner(), returned.get("_list").get_child(1))
		returned.free()

func test_detail_supports_old_summaries_and_shows_new_entries() -> void:
	assert_false(_tape().save_file(_folder.path_join("1-1.vtr"), _info("古い見出し")).has("error"))
	var info := _info("詳しい見出し")
	info.entries = [{"trainer": "トレーナー", "pururin": "ぷるりん", "place": 1}]
	assert_false(_tape().save_file(_folder.path_join("2-1.vtr"), info).has("error"))
	var screen := _vtr_screen()
	var details: Label = screen.get("_details")
	assert_true(details.text.contains("トレーナー ／ ぷるりん ／ 1着"))
	screen.get("_list").get_child(1).grab_focus()
	assert_true(details.text.ends_with("—"))

func test_result_save_waits_for_recording_then_copies_and_disables() -> void:
	Session.select_distance(Session.DEFAULT_DISTANCE_M)
	Session.select_full_field(Session.default_player_pururin_id())
	var race := Scene.instantiate()
	add_child_autofree(race)
	race.set_process(false)
	var button: Button = race.get("_save_vtr_button")
	assert_true(button.visible)
	assert_true(button.disabled)
	assert_eq(button.text, "VTRを準備中")
	var path := _folder.path_join("result-%d.vtr" % Time.get_ticks_usec())
	race.set("_replay_path", path)
	race.call("_save_last_vtr")
	assert_false(Tape.is_saved(path))
	var tape := _tape()
	tape.data.frames.back().runners[0].finish_order = 1
	race.set("_replay_tape", tape)
	race.set("_replay_recording", true)
	race.call("_save_replay")
	assert_false(button.disabled)
	assert_eq(button.text, "VTRを保存")
	var info: Dictionary = race.call("_replay_summary")
	assert_eq(info.entries[0].trainer, tape.data.header.entries[0].trainer_name)
	assert_eq(info.entries[0].pururin, tape.data.header.entries[0].pururin.display_name)
	assert_eq(info.entries[0].place, 1)
	var panel: Control = race.get("_result_panel")
	panel.show()
	for i in 3:
		await get_tree().process_frame
	var watch: Button = race.get("_replay_button")
	var retry: Button = race.get("_result_retry_button")
	var back: Button = race.get("_result_return_button")
	assert_eq(watch.find_valid_focus_neighbor(SIDE_RIGHT), button)
	assert_eq(button.find_valid_focus_neighbor(SIDE_LEFT), watch)
	assert_true(retry.find_valid_focus_neighbor(SIDE_TOP) in [watch, button])
	assert_true(button.find_valid_focus_neighbor(SIDE_BOTTOM) in [retry, back])
	assert_true(panel.get_global_rect().encloses(button.get_global_rect()))
	button.grab_focus()
	assert_true(preload("res://scripts/input/race_controller_input.gd").activate_focused_control(get_viewport()))
	assert_true(Tape.is_saved(path))
	assert_true(button.disabled)
	assert_eq(button.text, "保存しました")
	assert_false(Tape.delete_saved(path).has("error"))
	# オンラインで記録するレースでも、保存完了後にボタンを使える。
	race.set("_online_view", true)
	assert_true(race.call("_records_replay"))
	race.call("_save_replay")
	assert_true(button.visible)
	assert_false(button.disabled)
	race.set("_online_view", false)

func test_result_save_is_hidden_during_replay_even_at_results() -> void:
	var race := _long_replay()
	assert_false(race.get("_save_vtr_button").visible)
	race.call("_seek_replay", race.get("_replay_tape").duration())
	assert_false(race.get("_save_vtr_button").visible)


func test_vtr_rooms_fit_the_menu_viewport() -> void:
	var info := _info("長いレース名を表示するときも距離と着順は読める")
	info.distance_m = Session.SUPPORTED_DISTANCE_M.back()
	info.entries = []
	for i in Session.SUPPORTED_DISTANCE_M.size():
		info.entries.append({"trainer": "トレーナー名の長い表示", "pururin": "ぷるりんの長い名前", "place": i + 1})
	for i in 10:
		assert_false(_tape().save_file(_folder.path_join("%d-1.vtr" % i), info).has("error"))
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1280, 720)
	add_child_autofree(viewport)
	var screen := ListScene.instantiate()
	screen.set("folder", _folder)
	screen.set("saved_folder", _saved_folder)
	viewport.add_child(screen)
	for i in 4:
		await get_tree().process_frame
	assert_eq(screen.size, Vector2(viewport.size))
	var scroll: Control = screen.find_child("Scroll", true, false)
	var details: Control = screen.get("_details")
	assert_lte(scroll.get_global_rect().end.x, details.get_global_rect().position.x)
	assert_lte(details.get_global_rect().end.x, float(viewport.size.x))
	assert_lte(scroll.get_global_rect().end.y, screen.get_node("RoomGuide").position.y)
	var row: Control = screen.get("_list").get_child(0)
	for line: Control in row.get_child(0).get_children():
		assert_lte(line.get_combined_minimum_size().x, row.size.x - 32.0, "行の各列が収まる")
		assert_lte(line.get_global_rect().end.x, scroll.get_global_rect().end.x)
	var title: Control = screen.get_node("TopBar/Title")
	var hints: Control = screen.get("_hints")
	assert_lte(title.get_global_rect().end.x, hints.get_global_rect().position.x)
	var room0: Control = screen.find_child("Room0", true, false)
	assert_lte(room0.get_global_rect().end.y, scroll.get_global_rect().position.y)
	screen.call("_unhandled_input", _pad(JOY_BUTTON_X))
	screen.call("switch_room", 1)
	screen.call("save_or_delete")
	for i in 3:
		await get_tree().process_frame
	var confirm: Control = screen.get("_confirm")
	for button_name in ["DeleteYes", "DeleteNo"]:
		var button: Control = confirm.find_child(button_name, true, false)
		assert_true(Rect2(Vector2.ZERO, Vector2(viewport.size)).encloses(button.get_global_rect()))
