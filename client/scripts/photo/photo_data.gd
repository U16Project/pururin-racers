extends RefCounted
## 撮影設定、配置の保存、画像候補。背景の採用以外は user:// 内だけを扱う。
const Look := preload("res://scripts/config/pururin_look_config.gd")
const Course := preload("res://scripts/course_builder.gd")
const CONFIG_PATH := "res://data/config/photo_mode.json"
const BACKGROUNDS := {
	"race_select": "res://assets/ui/race_select_background.jpg",
	"trainer": "res://assets/ui/trainer_background.jpg",
}

static func config() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(CONFIG_PATH))

static func names(key: String) -> Array:
	return Look.values()[key].duplicate()

static func capture_size(settings: Dictionary) -> Vector2i:
	var aspect: Array = settings["capture_aspect"]
	var height := int(settings["capture_height_px"])
	return Vector2i(roundi(float(height) * float(aspect[0]) / float(aspect[1])), height)

static func vector_data(value: Vector3) -> Array:
	return [value.x, value.y, value.z]

static func vector(value: Array) -> Vector3:
	return Vector3(float(value[0]), float(value[1]), float(value[2]))

static func folder() -> String:
	return str(config()["save_folder"])

static func stamp() -> String:
	return Time.get_datetime_string_from_system().replace(":", "-") + "_%d" % Time.get_ticks_usec()

static func save_layout(path: String, data: Dictionary) -> Error:
	if not path.begins_with("user://"):
		return ERR_INVALID_PARAMETER
	var error := DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if error != OK:
		return error
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(data, "\t", false, true))
	return file.get_error()

static func load_layout(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not valid_layout(parsed):
		return {"error": "配置ファイルの形式を確認してください"}
	parsed["version"] = int(parsed["version"])
	parsed["markers"] = layout_markers(parsed)
	return parsed

static func _numbers(value: Variant, count: int) -> bool:
	if not value is Array or value.size() != count:
		return false
	for item: Variant in value:
		if not (item is float or item is int) or not is_finite(float(item)):
			return false
	return true

static func valid_layout(data: Variant) -> bool:
	if not data is Dictionary or (data.get("version") != 1 and data.get("version") != 2) or not data.get("camera") is Dictionary or not data.get("actors") is Array:
		return false
	# 距離は、コースにあるレースの距離だけ。無ければ、今の距離のまま読む（古い保存）。
	if data.has("distance_m"):
		if not _numbers([data["distance_m"]], 1) or Course.route_for_distance(Course.load_layout(), float(data["distance_m"])).is_empty():
			return false
	if data.has("markers"):
		if not data["markers"] is Dictionary:
			return false
		var markers: Dictionary = data["markers"]
		for key: String in ["goal_shown", "start_shown", "paddock_shown", "signs_shown", "carpet_shown"]:
			if markers.has(key) and not markers[key] is bool:
				return false
		if markers.has("laps_to_go") and (not _numbers([markers["laps_to_go"]], 1) or float(markers["laps_to_go"]) < 0 or float(markers["laps_to_go"]) != floorf(float(markers["laps_to_go"]))):
			return false
	var camera: Dictionary = data["camera"]
	if not _numbers(camera.get("position"), 3) or not _numbers(camera.get("rotation"), 3) or not _numbers([camera.get("fov")], 1):
		return false
	var settings := config()
	if float(camera["fov"]) < float(settings["fov_min_deg"]) or float(camera["fov"]) > float(settings["fov_max_deg"]):
		return false
	for actor: Variant in data["actors"]:
		if not actor is Dictionary or not actor.get("id") is String:
			return false
		if not _numbers(actor.get("position"), 3) or not _numbers([actor.get("yaw"), actor.get("time")], 2):
			return false
		if float(actor["time"]) < 0.0 or not actor.get("playing") is bool:
			return false
		if actor.get("action") not in names("action_names") or actor.get("expression") not in names("expression_names"):
			return false
	return true

static func files(extension: String) -> Array[String]:
	var result: Array[String] = []
	for file in DirAccess.get_files_at(folder()):
		if file.get_extension() == extension:
			result.append(folder().path_join(file))
	result.sort()
	result.reverse()
	return result

## 呼び出し先も開発版を検査する。控えの作成が失敗したら上書きしない。
static func adopt(candidate: String, target: String) -> Error:
	if not OS.has_feature("editor") or not BACKGROUNDS.has(target):
		return ERR_UNAUTHORIZED
	if candidate.get_base_dir() != folder() or candidate.get_extension() != "jpg":
		return ERR_INVALID_PARAMETER
	var image := Image.load_from_file(candidate)
	if image == null or image.get_size() != capture_size(config()):
		return ERR_INVALID_DATA
	var destination: String = BACKGROUNDS[target]
	var backup := folder().path_join("backups")
	var error := DirAccess.make_dir_recursive_absolute(backup)
	if error != OK:
		return error
	error = DirAccess.copy_absolute(destination, backup.path_join(stamp() + "_" + destination.get_file()))
	if error != OK:
		return error
	return DirAccess.copy_absolute(candidate, destination)

## version 1 と項目の足りない配置は、JSON の初期値で補う。
static func layout_markers(data: Dictionary) -> Dictionary:
	var markers: Dictionary = config()["markers"].duplicate(true)
	markers.merge(data.get("markers", {}), true)
	return markers

static func menu_preview_data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string("res://data/config/photo_menu_preview.json"))

## STRETCH_KEEP_ASPECT_COVERED が表示する、元画像内の割合。
static func covered_image_rect(image_size: Vector2, screen_size: Vector2) -> Rect2:
	var scale := maxf(screen_size.x / image_size.x, screen_size.y / image_size.y)
	var fraction := screen_size / (image_size * scale)
	return Rect2((Vector2.ONE - fraction) * 0.5, fraction)
