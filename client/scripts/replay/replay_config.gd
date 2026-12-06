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
	"hold_s": [0.05, 5.0],
	"scan_speed": [1.0, 60.0],
	"toast_s": [0.1, 10.0],
}
## 再生速度の段の、1つずつの範囲。
const SPEED_RANGE := [0.05, 16.0]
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
	var speeds: Variant = data.get("speeds")
	if not speeds is Array or (speeds as Array).is_empty():
		errors.append("speeds: 数値の並びが必要です")
	else:
		var previous := 0.0
		for speed: Variant in speeds:
			if not (speed is float or speed is int) or not is_finite(float(speed)) or speed < SPEED_RANGE[0] or speed > SPEED_RANGE[1] or float(speed) <= previous:
				errors.append("speeds: 範囲内の数を、小さい順に並べてください")
				break
			previous = float(speed)
		if not (speeds as Array).any(func(speed: Variant) -> bool: return (speed is float or speed is int) and is_equal_approx(float(speed), 1.0)):
			errors.append("speeds: 1（ふつうの速さ）が必要です")
	for key in data:
		if not RANGES.has(key) and key != "game_version" and key != "speeds":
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

## 再生速度の段。
static func speeds() -> Array:
	var data := values()
	assert(not data.is_empty(), last_error)
	return (data["speeds"] as Array).map(func(speed: Variant) -> float: return float(speed))


static func number(key: String) -> float:
	var data := values()
	assert(not data.is_empty(), last_error)
	return float(data[key])
