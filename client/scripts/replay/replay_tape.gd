extends RefCounted
## 走りの状態を一定の間隔で残す。再生では数値だけを補間し、着順などの切替は前の記録を使う。

const Config := preload("res://scripts/replay/replay_config.gd")
const FORMAT_VERSION := 1
const FOLDER := "user://replays"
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

func save_file(path: String) -> Dictionary:
	var err := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if err != OK:
		return {"error": "VTRの保存先を作れません: %s" % err}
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
	if not content.header.has_all(["distance_m", "user_gate", "course", "look_config", "course_only"]):
		return "VTRの画面を作る材料がありません"
	if not content.header.course is Dictionary or not content.header.look_config is Dictionary or not content.header.course_only is bool:
		return "VTRのコース・見た目の材料が壊れています"
	if content.header.distance_m not in preload("res://scripts/race_session.gd").SUPPORTED_DISTANCE_M:
		return "VTRの距離に対応していません"
	if not content.events is Array or not content.results is Array or not (content.result_at is int or content.result_at is float):
		return "VTRのできごと・結果が壊れています"
	for event: Variant in content.events:
		if not event is Dictionary or not event.has_all(["t", "id", "kind"]) or not (event.t is int or event.t is float) or event.kind not in ["dash", "boost", "contact", "goal", "celebration"]:
			return "VTRのできごとが壊れています"
	var previous_t := -1.0
	var ids: Array = []
	if not content.header.get("entries") is Array or content.header.entries.is_empty():
		return "VTRの出走表がありません"
	for entry: Variant in content.header.entries:
		if not entry is Dictionary or not entry.has_all(["id", "gate", "player", "pururin", "look", "trainer_id", "trainer_name"]):
			return "VTRの出走表が壊れています"
		if not entry.pururin is Dictionary or not entry.look is Dictionary or not entry.look.has("primary_color") or str(entry.id) in ids:
			return "VTRの個体・見た目が壊れています"
		ids.append(str(entry.id))
	for frame: Variant in content.frames:
		if not frame is Dictionary or not frame.has_all(["t", "elapsed", "countdown", "started", "over", "gate_shown", "start_marker_shown", "runners"]):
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

## 保存した日付で期限を決める。他の拡張子や、読めないファイルは削除しない。
static func prune(now: float, folder: String = FOLDER) -> PackedStringArray:
	var errors := PackedStringArray()
	if not DirAccess.dir_exists_absolute(folder):
		return errors
	for name in DirAccess.get_files_at(folder):
		if name.get_extension() != "vtr":
			continue
		var path := folder.path_join(name)
		var file := FileAccess.open_compressed(path, FileAccess.READ, FileAccess.COMPRESSION_ZSTD)
		if file == null:
			errors.append("古いVTRを調べられません: " + path)
			continue
		var content: Variant = bytes_to_var(file.get_buffer(file.get_length()))
		if not content is Dictionary or not content.get("created_unix") is float:
			errors.append("VTRの保存日が読めません: " + path)
			continue
		if now - float(content.created_unix) > Config.number("retention_days") * 86400.0:
			var err := DirAccess.remove_absolute(path)
			if err != OK:
				errors.append("古いVTRを消せません: %s (%s)" % [path, err])
	return errors
