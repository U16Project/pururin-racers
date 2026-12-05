extends RefCounted
## VTRの設定。初期値はJSONだけに置く。

const PATH := "res://data/config/replay.json"
const RANGES := {
	"schema_version": [1.0, 1.0],
	"sample_interval_s": [0.001, 1.0],
	"after_result_s": [0.0, 60.0],
	"retention_days": [1.0, 3650.0],
	"seek_s": [0.01, 60.0],
	"warmup_s": [0.0, 10.0],
}
static var _cached: Dictionary = {}
static var _attempted := false
static var last_error := ""

static func load_file(path: String = PATH) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"error": "%s: 読み込めません (%s)" % [path, FileAccess.get_open_error()]}
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return {"error": "%s: %s" % [path, parser.get_error_message()]}
	var errors := validate(parser.data)
	if not errors.is_empty():
		return {"error": "%s: %s" % [path, "; ".join(errors)]}
	return {"data": parser.data}

static func validate(data: Variant) -> PackedStringArray:
	var errors := PackedStringArray()
	if not data is Dictionary:
		return PackedStringArray(["ルートはオブジェクトが必要です"])
	for key in RANGES:
		var value: Variant = data.get(key)
		if not (value is float or value is int):
			errors.append("%s: 数値が必要です" % key)
		elif not is_finite(float(value)) or value < RANGES[key][0] or value > RANGES[key][1]:
			errors.append("%s: 範囲外です" % key)
	if not data.get("game_version") is String or str(data.get("game_version", "")).is_empty():
		errors.append("game_version: 空でない文字が必要です")
	for key in data:
		if not RANGES.has(key) and key != "game_version":
			errors.append("%s: 未知の設定項目です" % key)
	if data.has("retention_days") and (data.retention_days is float or data.retention_days is int) and float(data.retention_days) != floorf(float(data.retention_days)):
		errors.append("retention_days: 整数が必要です")
	return errors

static func values() -> Dictionary:
	if not _attempted:
		_attempted = true
		var result := load_file()
		if result.has("error"):
			last_error = result.error
			push_error(last_error)
		else:
			_cached = result.data
			_cached.make_read_only()
	return _cached

static func number(key: String) -> float:
	var data := values()
	assert(not data.is_empty(), last_error)
	return float(data[key])
