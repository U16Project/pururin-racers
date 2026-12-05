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
var _folder := "user://test_replay_%d" % Time.get_ticks_usec()

func after_each() -> void:
	Session.replay_data = {}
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
	return {"t": t, "elapsed": t, "countdown": 0.0, "started": true, "over": finished, "gate_shown": t < Gate.CLEAR_DELAY_S, "start_marker_shown": t < Gate.CLEAR_DELAY_S, "runners": [state]}

func _header() -> Dictionary:
	var id := Session.default_player_pururin_id()
	var pururin := Roster.pururin_by_id(id).duplicate(true)
	pururin["trainer_name"] = "テスト"
	return {"distance_m": Session.SUPPORTED_DISTANCE_M[0], "user_gate": 0, "course": Course.load_layout(), "course_only": false, "look_config": Look.values().duplicate(true), "entries": [{"id": id, "gate": 0, "player": true, "trainer_id": "", "trainer_name": "テスト", "pururin": pururin, "look": Look.look_for(id).duplicate(true)}]}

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
	tape.capture(last)
	tape.set_result(interval * 4.0, [{"place": 1, "time_s": 1.25, "color": Color.RED}])
	tape.finish()
	assert_eq(tape.data.frames.size(), 5)
	assert_eq(tape.data.events.size(), 4)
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

func test_expiration_uses_config_and_keeps_boundary_and_other_files() -> void:
	var tape := _tape()
	var now := Time.get_unix_time_from_system()
	var age := Config.number("retention_days") * 86400.0
	for item: Array in [["old.vtr", age + 1.0], ["boundary.vtr", age], ["new.vtr", age - 1.0]]:
		tape.data.created_unix = now - float(item[1])
		assert_false(tape.save_file(_folder.path_join(item[0])).has("error"))
	var other := FileAccess.open(_folder.path_join("keep.txt"), FileAccess.WRITE)
	other.store_string("残す")
	other.close()
	assert_true(Tape.prune(now, _folder).is_empty())
	assert_false(FileAccess.file_exists(_folder.path_join("old.vtr")))
	assert_true(FileAccess.file_exists(_folder.path_join("boundary.vtr")))
	assert_true(FileAccess.file_exists(_folder.path_join("new.vtr")))
	assert_true(FileAccess.file_exists(_folder.path_join("keep.txt")))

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
	event.physical_keycode = KEY_RIGHT
	race.call("_replay_input", event)
	assert_almost_eq(float(race.get("_replay_clock")), minf(Config.number("seek_s"), tape.duration()), 0.000001)
	event.physical_keycode = KEY_LEFT
	race.call("_replay_input", event)
	assert_eq(race.get("_replay_clock"), 0.0)
	var pad := InputEventJoypadButton.new()
	pad.button_index = JOY_BUTTON_A
	pad.pressed = true
	race.call("_replay_input", pad)
	assert_true(race.get("_replay_playing"))
	assert_eq(Engine.time_scale, 1.0)
