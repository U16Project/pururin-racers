extends RefCounted
## レースとVTRで共通のカメラ設定。初期値はJSONだけに置く。

const PATH := "res://data/config/race_camera.json"
const RANGES := {
	"camera_move_mps": [0.01, 100.0],
	"camera_free_move_mps": [0.01, 100.0],
	"camera_turn_radps": [0.01, 10.0],
	"camera_mouse_rad_per_pixel": [0.0001, 0.1],
	"camera_pitch_limit_deg": [1.0, 89.0],
	"camera_min_height_m": [0.01, 10.0],
	"camera_vertical_mps": [0.01, 100.0],
	"camera_deadzone": [0.0, 0.9],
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
	for key in data:
		if not RANGES.has(key):
			errors.append("%s: 未知の設定項目です" % key)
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
