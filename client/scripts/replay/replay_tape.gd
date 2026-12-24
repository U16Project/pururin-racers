extends RefCounted
## 走りの状態を一定の間隔で残す。再生では数値だけを補間し、着順などの切替は前の記録を使う。

const Config := preload("res://scripts/replay/replay_config.gd")
const FORMAT_VERSION := 2
const FOLDER := "user://replays"
const SAVED_FOLDER := "user://replays_saved"
## 一覧に出す見出し（日時・レースの名前・自分の順位など）を、VTRと同じ名前の小さなファイルに置く（一覧で重いVTRを開かないため）。
const SUMMARY_EXTENSION := "info"
const CONTINUOUS := ["progress", "offset", "speed", "actual_speed", "heart", "stamina_ratio", "air_aero", "air_draft", "air_base", "air_rear", "dash_ratio", "boost_ratio"]
var data: Dictionary = {}
var _previous: Dictionary = {}
var _next_sample := 0.0

func start(header: Dictionary, first: Dictionary) -> void:
	data = {"format_version": FORMAT_VERSION, "game_version": Config.values()["game_version"], "created_unix": Time.get_unix_time_from_system(), "header": header.duplicate(true), "frames": [], "events": [], "results": [], "result_at": -1.0}
	_previous = first.duplicate(true)
	_next_sample = 0.0
	capture(first)

func capture(frame: Dictionary) -> void:
	var frames: Array = data["frames"]
	# できごとは、間引く前の状態の変わり目から残す。
	for i in frame["runners"].size():
		var now: Dictionary = frame["runners"][i]
		var old: Dictionary = _previous["runners"][i]
		for kind in ["dash", "boost", "contact", "goal"]:
			var occurred := false
			match kind:
				"dash": occurred = float(now.dash_ratio) > float(old.dash_ratio)
				"boost": occurred = int(now.boost_uses_left) < int(old.boost_uses_left)
				"contact": occurred = int(now.contacts) > 0 and int(old.contacts) == 0
				"goal": occurred = bool(now.finished) and not bool(old.finished)
			if occurred:
				data["events"].append({"t": frame["t"], "id": now["id"], "kind": kind})
	while _next_sample <= float(frame["t"]) + 0.000001:
		var sample := interpolate(_previous, frame, _next_sample)
		frames.append(sample)
		_next_sample += Config.number("sample_interval_s")
	_previous = frame.duplicate(true)

func set_result(at: float, rows: Array) -> void:
	data["result_at"] = at
	data["results"] = rows.duplicate(true)

func finish() -> void:
	if not _previous.is_empty() and (data["frames"].is_empty() or float(data["frames"].back()["t"]) < float(_previous["t"])):
		data["frames"].append(_previous.duplicate(true))

func duration() -> float:
	return float(data["frames"].back()["t"])

func frame_at(at: float) -> Dictionary:
	var frames: Array = data["frames"]
	var lo := 0
	var hi := frames.size() - 1
	while lo < hi:
		var mid := (lo + hi + 1) / 2
		if float(frames[mid]["t"]) <= at:
			lo = mid
		else:
			hi = mid - 1
	return interpolate(frames[lo], frames[mini(lo + 1, frames.size() - 1)], clampf(at, 0.0, duration()))

static func interpolate(a: Dictionary, b: Dictionary, at: float) -> Dictionary:
	var span := float(b["t"]) - float(a["t"])
	var weight := clampf((at - float(a["t"])) / span, 0.0, 1.0) if span > 0.0 else 0.0
	var result: Dictionary = (b if weight >= 1.0 else a).duplicate(true)
	result["t"] = at
	for key in ["elapsed", "countdown"]:
		result[key] = lerpf(float(a[key]), float(b[key]), weight)
	for i in result["runners"].size():
		for key in CONTINUOUS:
			result["runners"][i][key] = lerpf(float(a["runners"][i][key]), float(b["runners"][i][key]), weight)
	return result

func save_file(path: String, summary: Dictionary = {}) -> Dictionary:
	var err := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if err != OK:
		return {"error": "VTRの保存先を作れません: %s" % err}
	if not summary.is_empty():
		var info := FileAccess.open(summary_path(path), FileAccess.WRITE)
		if info == null:
			return {"error": "VTRの見出しを保存できません: %s" % FileAccess.get_open_error()}
		info.store_var(summary)
		info.close()
	var bytes := var_to_bytes(data)
	var file := FileAccess.open_compressed(path, FileAccess.WRITE, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		return {"error": "VTRを保存できません: %s" % FileAccess.get_open_error()}
	file.store_buffer(bytes)
	file.close()
	return {"raw_bytes": bytes.size(), "compressed_bytes": FileAccess.get_file_as_bytes(path).size()}

static func load_file(path: String) -> Dictionary:
	var file := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
	if file == null:
		return {"error": "VTRを読めません: %s" % FileAccess.get_open_error()}
	var content: Variant = bytes_to_var(file.get_buffer(file.get_length()))
	var problem := validate(content)
	if not problem.is_empty():
		return {"error": problem}
	return {"data": content}

static func validate(content: Variant) -> String:
	if not content is Dictionary:
		return "VTRの中身が壊れています"
	for key in ["format_version", "game_version", "created_unix", "header", "frames", "events", "results", "result_at"]:
		if not content.has(key):
			return "VTRに必要な項目がありません: " + key
	if content.format_version != FORMAT_VERSION or content.game_version != Config.values()["game_version"]:
		return "この版では見られません"
	if not content.frames is Array or content.frames.is_empty() or not content.header is Dictionary:
		return "VTRの記録がありません"
	if not content.header.has_all(["distance_m", "user_gate", "course", "look_config", "course_only", "label"]) or not content.header.label is Dictionary:
		return "VTRの画面を作る材料がありません"
	if not content.header.course is Dictionary or not content.header.look_config is Dictionary or not content.header.course_only is bool:
		return "VTRのコース・見た目の材料が壊れています"
	if content.header.distance_m not in preload("res://scripts/race_session.gd").SUPPORTED_DISTANCE_M:
		return "VTRの距離に対応していません"
	if not content.events is Array or not content.results is Array or not (content.result_at is int or content.result_at is float):
		return "VTRのできごと・結果が壊れています"
	for event: Variant in content.events:
		if not event is Dictionary or not event.has_all(["t", "kind"]) or not (event.t is int or event.t is float) or event.kind not in ["countdown", "dash", "boost", "contact", "goal", "celebration"]:
			return "VTRのできごとが壊れています"
		# カウントダウンの始まりは、レース全体のできごと（だれのものでもない）。
		if event.kind != "countdown" and not event.has("id"):
			return "VTRのできごとが壊れています"
	var previous_t := -1.0
	var ids: Array = []
	if not content.header.get("entries") is Array or content.header.entries.is_empty():
		return "VTRの出走表がありません"
	for entry: Variant in content.header.entries:
		if not entry is Dictionary or not entry.has_all(["id", "gate", "player", "pururin", "look", "trainer_id", "trainer_name"]):
			return "VTRの出走表が壊れています"
		# オンラインで同じ個体が何体も出るときは、走者ごとの番号（runner_id）で見分ける。
		var runner_id := str(entry.get("runner_id", entry.id))
		if not entry.pururin is Dictionary or not entry.look is Dictionary or not entry.look.has("primary_color") or runner_id in ids:
			return "VTRの個体・見た目が壊れています"
		ids.append(runner_id)
	for frame: Variant in content.frames:
		if not frame is Dictionary or not frame.has_all(["t", "elapsed", "counting", "countdown", "started", "over", "gate_shown", "start_marker_shown", "runners"]):
			return "VTRの時刻が壊れています"
		if not (frame.t is float or frame.t is int) or not is_finite(float(frame.t)) or float(frame.t) <= previous_t or not frame.runners is Array or frame.runners.size() != ids.size():
			return "VTRの時刻・頭数が合いません"
		previous_t = float(frame.t)
		for i in ids.size():
			var state: Variant = frame.runners[i]
			if not state is Dictionary or not state.has_all(CONTINUOUS + ["id", "gate", "notch", "braking", "push_lost", "boost_uses_left", "contacts", "pushing", "finished", "finish_order", "finish_time"]) or str(state.id) != ids[i]:
				return "VTRの走者の状態が壊れています"
			for key in CONTINUOUS + ["gate", "notch", "boost_uses_left", "contacts", "finish_order", "finish_time"]:
				if not (state[key] is int or state[key] is float) or not is_finite(float(state[key])):
					return "VTRの走者に数値でない項目があります: " + key
	return ""

static func summary_path(path: String) -> String:
	return path.get_basename() + "." + SUMMARY_EXTENSION

## 新しいほうから keep 件を残し、それより古いVTR（と見出し）を消す。新しさは、ファイルの名前（保存した時刻）で決める。
static func prune(keep: int, folder: String = FOLDER) -> PackedStringArray:
	var errors := PackedStringArray()
	var paths := _newest_first(folder)
	for i in range(keep, paths.size()):
		for target in [paths[i], summary_path(paths[i])]:
			if not FileAccess.file_exists(target):
				continue
			var err := DirAccess.remove_absolute(target)
			if err != OK:
				errors.append("古いVTRを消せません: %s (%s)" % [target, err])
	return errors

## 一覧：新しい順に、{path, summary, playable}。見出しが無い・版が違うVTRは playable が偽（一覧には出す）。
static func list(folder: String = FOLDER) -> Array:
	var rows: Array = []
	for path: String in _newest_first(folder):
		var summary: Dictionary = {}
		var info := FileAccess.open(summary_path(path), FileAccess.READ)
		if info != null:
			var content: Variant = info.get_var()
			if content is Dictionary:
				summary = content
		var playable: bool = not summary.is_empty() and summary.get("format_version") == FORMAT_VERSION and summary.get("game_version") == Config.values()["game_version"]
		rows.append({"path": path, "summary": summary, "playable": playable, "saved_unix": FileAccess.get_modified_time(path)})
	return rows

static func _newest_first(folder: String) -> Array:
	var paths: Array = []
	if not DirAccess.dir_exists_absolute(folder):
		return paths
	for name in DirAccess.get_files_at(folder):
		if name.get_extension() == "vtr":
			paths.append(folder.path_join(name))
	# 名前は「保存した時刻（秒）-細かい時刻」なので、名前の数の大きいほうが新しい。
	paths.sort_custom(func(a: String, b: String) -> bool: return a.get_file().naturalnocasecmp_to(b.get_file()) > 0)
	return paths

## 同じファイル名を、同じレースの印にする（一覧の★もこの判定を使う）。
static func saved_path(path: String, folder: String = SAVED_FOLDER) -> String:
	return folder.path_join(path.get_file())

static func is_saved(path: String, folder: String = SAVED_FOLDER) -> bool:
	return FileAccess.file_exists(saved_path(path, folder))

## 自動保存とは別の場所へ写す。すでにあれば、そのままにする。
static func save_copy(path: String, folder: String = SAVED_FOLDER) -> Dictionary:
	if is_saved(path, folder):
		return {}
	var err := DirAccess.make_dir_recursive_absolute(folder)
	if err != OK:
		return {"error": "VTRの保存先を作れません: %s" % err}
	var target := saved_path(path, folder)
	var source_info := summary_path(path)
	var target_info := summary_path(target)
	if FileAccess.file_exists(source_info):
		err = DirAccess.copy_absolute(source_info, target_info)
		if err != OK:
			return {"error": "VTRの見出しを写せません: %s" % err}
	err = DirAccess.copy_absolute(path, target)
	if err != OK:
		for partial in [target, target_info]:
			if FileAccess.file_exists(partial):
				DirAccess.remove_absolute(partial)
		return {"error": "VTRを写せません: %s" % err}
	return {}

## 保存したVTRだけを消す。自動保存側には触れない。
static func delete_saved(path: String, folder: String = SAVED_FOLDER) -> Dictionary:
	var target := saved_path(path, folder)
	for item in [target, summary_path(target)]:
		if FileAccess.file_exists(item):
			var err := DirAccess.remove_absolute(item)
			if err != OK:
				return {"error": "VTRを消せません: %s" % err}
	return {}
