extends Node3D
## 開発用の独立した撮影画面。レースのコントローラーは生成しない。
const Data := preload("res://scripts/photo/photo_data.gd")
const CameraInput := preload("res://scripts/photo/photo_camera.gd")
const MenuStyle := preload("res://scripts/menu/menu_style.gd")
const Look := preload("res://scripts/config/pururin_look_config.gd")
const Roster := preload("res://scripts/config/pururin_roster_config.gd")
const Mine := preload("res://scripts/config/my_pururins.gd")
const BodyBuilder := preload("res://scripts/presentation/pururin_body_builder.gd")
const Course := preload("res://scripts/course_builder.gd")
const Math := preload("res://scripts/local_race_math.gd")
const Venue := preload("res://scripts/presentation/race_venue.gd")
const Session := preload("res://scripts/race_session.gd")
const Shadow := preload("res://scripts/presentation/sun_shadow.gd")
const GoalVisual := preload("res://scripts/presentation/goal_visual.gd")
const StartGate := preload("res://scripts/presentation/start_gate.gd")
const PaddockRing := preload("res://scripts/presentation/paddock_ring.gd")
const CourseMarkers := preload("res://scripts/presentation/course_markers.gd")
const CourseLines := preload("res://scripts/presentation/course_lines.gd")
const RaceInput := preload("res://scripts/input/race_controller_input.gd")

var settings: Dictionary
var controls: RefCounted
var camera: Camera3D
var track: Path3D
var world: Node3D
var preview: SubViewport
var ui: CanvasLayer
var panel: PanelContainer
var column: VBoxContainer
var status: Label
var guide: Label
var source: OptionButton
var selected: OptionButton
var actions: OptionButton
var expressions: OptionButton
var playing: CheckButton
var time: SpinBox
var px: SpinBox
var pz: SpinBox
var yaw: SpinBox
var fov: SpinBox
var slots: OptionButton
var candidates: OptionButton
var thumbnail: TextureRect
var actors: Array[Dictionary] = []
var sources: Array[Dictionary] = []
var current := -1
var syncing := false
var capturing := false
var goal_visual := GoalVisual.new()
var start_gate := StartGate.new()
var course_markers := CourseMarkers.new()
var venue := Venue.new()
## 今、会場を作っているレースの距離（m）。最初は、レース選択で選んだ距離。
var distance_m := 0.0
var distances: Array[float] = []
var distance_choice: OptionButton
var start_line := MeshInstance3D.new()
var goal_line := MeshInstance3D.new()
var markers: Dictionary
var goal_shown: CheckButton
var start_shown: CheckButton
var paddock_shown: CheckButton
var signs_shown: CheckButton
var carpet_shown: CheckButton
var laps: SpinBox
var menu_preview: Control
var menu_screen: OptionButton
var preview_dim: CheckButton
var preview_settings: Dictionary
var preview_data: Dictionary
var _pose_controls: Array[Control] = []

func _ready() -> void:
	if not OS.has_feature("editor"):
		get_tree().change_scene_to_file("res://scenes/options.tscn")
		return
	settings = Data.config()
	markers = settings["markers"].duplicate(true)
	preview_settings = settings["menu_preview"].duplicate(true)
	preview_data = Data.menu_preview_data()
	controls = CameraInput.new(settings)
	_build_world()
	_build_ui()
	DirAccess.make_dir_recursive_absolute(Data.folder())
	_refresh_files()

func _build_world() -> void:
	# SceneStateから必要なノードだけを組み立てる。レース側の _init / _ready は実行しない。
	# 光・空・地面・リボンのプロパティとリソースは、既存シーンを正本として使う。
	world = Node3D.new()
	world.name = "PhotoWorld"
	var state: SceneState = load("res://scenes/local_race.tscn").get_state()
	for i in state.get_node_count():
		var path := str(state.get_node_path(i)).trim_prefix("./")
		if path.get_slice("/", 0) not in ["WorldEnvironment", "Sun", "Ground", "TrackPath", "Camera3D"]:
			continue
		var node: Node = ClassDB.instantiate(state.get_node_type(i))
		node.name = state.get_node_name(i)
		for j in state.get_node_property_count(i):
			var key := state.get_node_property_name(i, j)
			if key == &"script" and node is Camera3D:
				continue
			node.set(key, state.get_node_property_value(i, j))
		var parent_path := path.get_base_dir()
		var parent := world if parent_path.is_empty() else world.get_node(parent_path)
		parent.add_child(node)
	camera = world.get_node("Camera3D")
	var aspect := AspectRatioContainer.new()
	aspect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var size := Data.capture_size(settings)
	aspect.ratio = float(size.x) / float(size.y)
	aspect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(aspect)
	var display := SubViewportContainer.new()
	display.stretch = true
	display.mouse_filter = Control.MOUSE_FILTER_IGNORE
	aspect.add_child(display)
	menu_preview = Control.new()
	menu_preview.name = "MenuPanelPreview"
	menu_preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_preview.clip_contents = true
	aspect.add_child(menu_preview)
	menu_preview.resized.connect(_update_menu_preview)
	get_viewport().size_changed.connect(_update_menu_preview)
	preview = SubViewport.new()
	preview.own_world_3d = true
	preview.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	display.add_child(preview)
	preview.add_child(world)
	track = world.get_node("TrackPath")
	Math.apply_course_to_path(track)
	var layout := Course.load_layout()
	for route: Dictionary in layout["routes"]:
		distances.append(float(route["distance_m"]))
	start_line.name = "StartMarker"
	goal_line.name = "GoalMarker"
	world.add_child(start_line)
	world.add_child(goal_line)
	distance_m = Session.selected_distance_m()
	place_course()
	Shadow.apply(world.get_node("Sun"))
	if Session.is_course_only():
		world.get_node("Sun").shadow_enabled = false
	var start := track.curve.sample_baked_with_rotation(float(layout["goal_path_m"]))
	camera.transform = track.transform * start
	camera.position += camera.basis * Data.vector(settings["initial_camera_offset_m"])
	camera.rotation.x = deg_to_rad(float(settings["initial_pitch_deg"]))
	camera.far = float(settings["camera_far_m"])
	camera.fov = float(settings["fov_deg"])
	camera.current = true

## 距離に合わせて、会場（柵の切れ目・助走の直線）、ゲート、門、光る線、看板、パドックを作り直す。
## どれもレースと同じ部品・同じ値で置く。置いたぷるりんとカメラは動かさない。
func place_course() -> void:
	var layout := Course.load_layout()
	var route := Course.route_for_distance(layout, distance_m)
	var ground: MeshInstance3D = world.get_node("Ground")
	venue.place(track, ground.get_surface_override_material(0), layout, route, Session.is_course_only())
	var goal_pose := Course.route_pose(track.curve, route, distance_m, Math.lap_length_m())
	var goal_path := float(goal_pose.get("mainline_distance", Math.goal_path_m()))
	goal_visual.place(track, goal_path)
	start_gate.place(track, route, Math.lap_length_m())
	CourseLines.place_start(start_line, track, route)
	CourseLines.place_goal(goal_line, track, goal_path)
	course_markers.place(
		track, route, distance_m, Math.lap_length_m(),
		Math.Config.number("course_marker_sign_interval_m"),
		Math.Config.number("course_marker_sign_max_remaining_m"),
		Math.Config.number("course_marker_sign_visible_distance_m")
	)
	# パドックは、レース前の見せ方と同じ部品・同じ置き場所の計算で置く。ゲートの真ん中は、スタート位置のコースの上。
	var old_ring := world.get_node_or_null(PaddockRing.ROOT_NAME)
	if old_ring != null:
		old_ring.free()
	var start_pose := Course.route_pose(track.curve, route, 0.0, Math.lap_length_m())
	var gate_center := track.to_global(start_pose["position"])
	gate_center.y = ground_height(gate_center)
	var goal_node := track.get_node(GoalVisual.ROOT_NAME) as Node3D
	PaddockRing.build(world, PaddockRing.frame(track, route, goal_node.global_position, gate_center))
	_apply_markers()

func _select_distance(index: int) -> void:
	distance_m = distances[index]
	place_course()

func _button(text: String, callback: Callable) -> Button:
	var button := MenuStyle.pill_button(text, "secondary", 16)
	column.add_child(button)
	button.pressed.connect(callback)
	return button

func _label(text: String) -> void:
	column.add_child(MenuStyle.label(text, 16))

func _choice(text: String, names: Array, callback: Callable) -> OptionButton:
	_label(text)
	var choice := OptionButton.new()
	MenuStyle.style_button(choice, 16)
	for item: Variant in names:
		choice.add_item(str(item))
	column.add_child(choice)
	choice.item_selected.connect(callback)
	return choice

func _number(text: String, step: float, callback: Callable, lower: float, upper: float, unbounded: bool = false) -> SpinBox:
	var row := HBoxContainer.new()
	column.add_child(row)
	var caption := MenuStyle.label(text, 16)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(caption)
	var spin := SpinBox.new()
	spin.min_value = lower
	spin.max_value = upper
	spin.allow_greater = unbounded
	spin.allow_lesser = unbounded
	spin.step = step
	spin.custom_minimum_size.x = 155.0
	row.add_child(spin)
	spin.value_changed.connect(callback)
	return spin

func _build_ui() -> void:
	ui = CanvasLayer.new()
	add_child(ui)
	panel = PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	panel.offset_left = 12
	panel.offset_right = 360
	panel.offset_top = 12
	panel.offset_bottom = -88
	panel.add_theme_stylebox_override("panel", MenuStyle.panel_box(12, 12))
	ui.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	column = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(column)
	_label("撮影モード（開発用）")
	_button("オプションへ戻る", func(): get_tree().change_scene_to_file("res://scenes/options.tscn"))
	fov = _number("画角（FOV）", float(settings["rotation_step_deg"]), func(value: float): camera.fov = value, float(settings["fov_min_deg"]), float(settings["fov_max_deg"]))
	fov.value = camera.fov
	var distance_names: Array = []
	for each: float in distances:
		distance_names.append("%dm" % int(each))
	distance_choice = _choice("レースの距離（会場・ゲート・線・看板を作り直す）", distance_names, _select_distance)
	distance_choice.select(maxi(distances.find(distance_m), 0))
	var source_names: Array = []
	for id: String in Mine.ids():
		sources.append({"id": id})
		source_names.append("自分：" + str(Mine.pururin_by_id(id)["display_name"]))
	for pururin: Dictionary in Roster.values()["roster"]:
		if str(pururin["control_kind"]) == "cpu":
			sources.append({"id": str(pururin["id"])})
			source_names.append("CPU：" + str(pururin["display_name"]))
	source = _choice("追加するぷるりん", source_names, func(_i: int): pass)
	_button("カメラの前へ追加", _add_actor)
	selected = _choice("編集するぷるりん", [], _select_actor)
	px = _number("位置 X（m）", float(settings["position_step_m"]), func(_v: float): _edit(), -1, 1, true)
	pz = _number("位置 Z（m）", float(settings["position_step_m"]), func(_v: float): _edit(), -1, 1, true)
	yaw = _number("向き（度）", float(settings["rotation_step_deg"]), func(_v: float): _edit(), -180, 180, true)
	actions = _choice("ポーズ", Data.names("action_names"), func(_i: int): _edit())
	expressions = _choice("表情", Data.names("expression_names"), func(_i: int): _edit())
	playing = CheckButton.new()
	playing.text = "動きを再生（オフで停止）"
	MenuStyle.style_button(playing, 16)
	column.add_child(playing)
	playing.toggled.connect(func(_v: bool): _edit())
	time = _number("動きの時刻（秒）", float(settings["time_step_s"]), func(_v: float): _edit(), 0, 1)
	time.allow_greater = true
	_pose_controls.assign([px, pz, yaw, actions, expressions, playing, time])
	_button("選んだ子をカメラの前へ", _move_selected)
	_button("選んだ子を削除", _delete_actor)
	goal_shown = _check("GOAL アーチを表示", bool(markers["goal_shown"]), func(value: bool): markers["goal_shown"] = value; _apply_markers())
	start_shown = _check("スタートゲートを表示", bool(markers["start_shown"]), func(value: bool): markers["start_shown"] = value; _apply_markers())
	paddock_shown = _check("パドックを表示", bool(markers["paddock_shown"]), func(value: bool): markers["paddock_shown"] = value; _apply_markers())
	signs_shown = _check("残り距離の看板を表示", bool(markers["signs_shown"]), func(value: bool): markers["signs_shown"] = value; _apply_markers())
	laps = _number("GOAL までの残り周回", 1, func(value: float): markers["laps_to_go"] = int(value); _apply_markers(), 0, 1)
	laps.allow_greater = true
	laps.set_value_no_signal(float(markers["laps_to_go"]))
	carpet_shown = _check("じゅうたんを表示（残り0周）", bool(markers["carpet_shown"]), func(value: bool): markers["carpet_shown"] = value; _apply_markers())
	var screen_names: Array = ["下見を出さない"]
	var screen_ids: Array = [""]
	for screen: Dictionary in preview_data["screens"]:
		screen_names.append(screen["label"])
		screen_ids.append(screen["id"])
	menu_screen = _choice("メニューのパネル位置の下見", screen_names, func(index: int): preview_settings["screen"] = screen_ids[index]; _update_menu_preview())
	menu_screen.select(screen_ids.find(preview_settings["screen"]))
	preview_dim = _check("下見をメニューの暗さにする", bool(preview_settings["dimmed"]), func(value: bool): preview_settings["dimmed"] = value; _update_menu_preview())
	_update_menu_preview()
	_button("配置を新しい枠へ保存", _save)
	slots = _choice("保存した配置（新しい順）", [], func(_i: int): pass)
	_button("選んだ配置を読み込む", _load_selected)
	_button("UIを隠す／表示（Tab・Y）", _toggle_ui)
	_button("撮影する（F12・START）", capture)
	candidates = _choice("画像候補（新しい順）", [], func(_i: int): _show_candidate())
	thumbnail = TextureRect.new()
	thumbnail.custom_minimum_size.y = 160
	thumbnail.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	thumbnail.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	column.add_child(thumbnail)
	_button("レース選択の背景にする", _adopt.bind("race_select"))
	_button("トレーナー画面の背景にする", _adopt.bind("trainer"))
	status = MenuStyle.label("", 14)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(status)
	guide = MenuStyle.label("", 15)
	guide.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	guide.offset_left = 12
	guide.offset_top = -78
	guide.offset_right = -12
	ui.add_child(guide)
	_sync_editor()
	controls.navigating = false
	source.grab_focus()
	_update_guide()

func _update_guide() -> void:
	guide.text = "WASD 移動／Q・E 上下／右ドラッグ 向き／Shift 速い／Shift+Ctrl さらに倍速\nパッド：Y メニュー⇔移動／左 移動・右 向き／LB・RB 上下／RT 速い／LT+RT さらに倍速\nTab・Y UI表示／F12・START 撮影　現在：%s" % ("カメラ移動" if controls.navigating else "メニュー操作")

func _toggle_ui() -> void:
	if capturing:
		return
	panel.visible = not panel.visible
	controls.navigating = not panel.visible
	guide.visible = panel.visible
	if controls.navigating:
		get_viewport().gui_release_focus()
	else:
		source.grab_focus()
	_update_guide()

func _input(event: InputEvent) -> void:
	if controls == null or capturing:
		return
	var toggle: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_TAB
	toggle = toggle or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_Y)
	if toggle:
		_toggle_ui()
		get_viewport().set_input_as_handled()
		return
	var shoot: bool = event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F12
	shoot = shoot or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START)
	if shoot:
		capture()
		get_viewport().set_input_as_handled()
		return
	controls.event(event, camera)
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		if controls.navigating:
			get_viewport().set_input_as_handled()
		elif RaceInput.is_accept_pressed(event) and RaceInput.activate_focused_control(get_viewport()):
			get_viewport().set_input_as_handled()

func _process(delta: float) -> void:
	if camera == null or capturing:
		return
	var focus := get_viewport().gui_get_focus_owner()
	controls.step(camera, delta, not (focus is LineEdit or focus is SpinBox))
	for actor: Dictionary in actors:
		if actor["playing"]:
			actor["time"] += delta
			actor["body"].seek_motion(float(actor["time"]))
	if current >= 0 and actors[current]["playing"]:
		syncing = true
		time.set_value_no_signal(float(actors[current]["time"]))
		syncing = false

## 地面はレースの PlaneMesh、コース上はリボンの上面を読む。景色の建物には吸着しない。
func ground_height(point: Vector3) -> float:
	var height := -INF
	for plane: MeshInstance3D in [world.get_node("Ground"), track.get_node("RaceVenue/WideGround")]:
		var local := plane.to_local(point)
		var size: Vector2 = (plane.mesh as PlaneMesh).size
		if absf(local.x) <= size.x * 0.5 and absf(local.z) <= size.y * 0.5:
			height = maxf(height, plane.global_position.y)
	var local := track.to_local(point)
	local.y = 0
	var closest := track.curve.get_closest_point(local)
	var ribbon: CSGPolygon3D = track.get_node("TrackRibbon")
	var half_width := 0.0
	var top := -INF
	for vertex: Vector2 in ribbon.polygon:
		half_width = maxf(half_width, absf(vertex.x))
		top = maxf(top, vertex.y)
	if Vector2(local.x - closest.x, local.z - closest.z).length() <= half_width:
		height = maxf(height, track.to_global(closest).y + top)
	return height

func _front() -> Vector3:
	var forward := -camera.global_basis.z
	forward.y = 0
	return camera.global_position + forward.normalized() * float(settings["spawn_forward_m"])

func _add_actor() -> void:
	if source.selected < 0:
		return
	var id: String = sources[source.selected]["id"]
	var point := _front()
	point.y = ground_height(point)
	if not is_finite(point.y):
		status.text = "地面のある場所へ移動してください"
		return
	# 体の正面は −Z。カメラの前方へ置いた体を、カメラ側へ向ける。
	var actor := {"id": id, "position": Data.vector_data(point), "yaw": camera.rotation.y + PI, "action": Data.names("action_names")[0], "expression": Data.names("expression_names")[0], "time": settings["initial_time_s"], "playing": settings["initial_playing"]}
	_spawn(actor)
	_rebuild_selection(actors.size() - 1)

func _spawn(actor: Dictionary) -> void:
	var body := BodyBuilder.build(Look.look_for(str(actor["id"])), Look.values(), false)
	world.add_child(body)
	body.set_process(false)
	actor["body"] = body
	actors.append(actor)
	_apply(actor)

func _apply(actor: Dictionary) -> void:
	var body: Node3D = actor["body"]
	body.position = Data.vector(actor["position"])
	body.rotation.y = float(actor["yaw"])
	body.set_action(str(actor["action"]))
	body.set_expression(str(actor["expression"]))
	body.seek_motion(float(actor["time"]))

func _rebuild_selection(index: int) -> void:
	selected.clear()
	for i in actors.size():
		selected.add_item("%d：%s" % [i + 1, actors[i]["id"]])
	_select_actor(index)

func _select_actor(index: int) -> void:
	current = index
	if index >= 0:
		selected.select(index)
	_sync_editor()

func _sync_editor() -> void:
	syncing = true
	for control: Control in _pose_controls:
		if control is BaseButton:
			control.disabled = current < 0
		elif control is SpinBox:
			control.editable = current >= 0
	if current >= 0:
		var actor := actors[current]
		px.value = float(actor["position"][0])
		pz.value = float(actor["position"][2])
		yaw.value = rad_to_deg(float(actor["yaw"]))
		actions.select(Data.names("action_names").find(actor["action"]))
		expressions.select(Data.names("expression_names").find(actor["expression"]))
		playing.button_pressed = actor["playing"]
		time.value = float(actor["time"])
	syncing = false

func _edit() -> void:
	if syncing or current < 0:
		return
	var point := Vector3(px.value, 0, pz.value)
	point.y = ground_height(point)
	if not is_finite(point.y):
		status.text = "地面の範囲外です"
		_sync_editor()
		return
	var actor := actors[current]
	actor.merge({"position": Data.vector_data(point), "yaw": deg_to_rad(yaw.value), "action": actions.get_item_text(actions.selected), "expression": expressions.get_item_text(expressions.selected), "playing": playing.button_pressed, "time": time.value}, true)
	_apply(actor)

func _move_selected() -> void:
	if current < 0:
		return
	var point := _front()
	syncing = true
	px.value = point.x
	pz.value = point.z
	syncing = false
	_edit()

func _delete_actor() -> void:
	if current < 0:
		return
	actors[current]["body"].free()
	actors.remove_at(current)
	_rebuild_selection(mini(current, actors.size() - 1))

func layout_data() -> Dictionary:
	var saved := []
	for actor: Dictionary in actors:
		var entry := actor.duplicate(true)
		entry.erase("body")
		saved.append(entry)
	return {"version": 2, "distance_m": distance_m, "markers": markers.duplicate(true), "camera": {"position": Data.vector_data(camera.position), "rotation": Data.vector_data(camera.rotation), "fov": camera.fov}, "actors": saved}

func _save() -> void:
	var error := Data.save_layout(Data.folder().path_join(Data.stamp() + ".json"), layout_data())
	status.text = "配置を保存しました" if error == OK else "配置を保存できません：" + error_string(error)
	_refresh_files()

func _load_selected() -> void:
	if slots.selected < 0:
		return
	var data := Data.load_layout(str(slots.get_item_metadata(slots.selected)))
	if data.has("error"):
		status.text = data["error"]
		return
	# 消す前に、保存した個体が現在も存在するか確認する。
	for actor: Dictionary in data["actors"]:
		var pururin := Roster.pururin_by_id(str(actor["id"]))
		if pururin.is_empty():
			status.text = "元のぷるりんがありません：" + str(actor["id"])
			return
	for actor: Dictionary in actors:
		actor["body"].free()
	actors.clear()
	camera.position = Data.vector(data["camera"]["position"])
	camera.rotation = Data.vector(data["camera"]["rotation"])
	camera.fov = float(data["camera"]["fov"])
	fov.value = camera.fov
	markers = Data.layout_markers(data)
	if data.has("distance_m"):
		distance_m = float(data["distance_m"])
		distance_choice.select(maxi(distances.find(distance_m), 0))
		place_course()
	_apply_markers()
	goal_shown.set_pressed_no_signal(bool(markers["goal_shown"]))
	start_shown.set_pressed_no_signal(bool(markers["start_shown"]))
	paddock_shown.set_pressed_no_signal(bool(markers["paddock_shown"]))
	signs_shown.set_pressed_no_signal(bool(markers["signs_shown"]))
	carpet_shown.set_pressed_no_signal(bool(markers["carpet_shown"]))
	laps.set_value_no_signal(float(markers["laps_to_go"]))
	for actor: Dictionary in data["actors"]:
		_spawn(actor)
	_rebuild_selection(0 if not actors.is_empty() else -1)
	status.text = "配置を読み込みました"

func _refresh_files() -> void:
	for pair: Array in [[slots, "json"], [candidates, "jpg"]]:
		var choice: OptionButton = pair[0]
		choice.clear()
		for path: String in Data.files(pair[1]):
			choice.add_item(path.get_file())
			choice.set_item_metadata(choice.item_count - 1, path)
	_show_candidate()

func _show_candidate() -> void:
	thumbnail.texture = null
	if candidates.selected >= 0:
		var image := Image.load_from_file(str(candidates.get_item_metadata(candidates.selected)))
		if image != null:
			thumbnail.texture = ImageTexture.create_from_image(image)

## 撮影用の世界は共有し、カメラと描画寸法は独立させる。CanvasLayerはコピーしない。
func create_capture_viewport() -> SubViewport:
	var viewport := SubViewport.new()
	viewport.size = Data.capture_size(settings)
	# own_world_3d が有効な画面の、実際に描画している世界を共有する。
	viewport.world_3d = preview.find_world_3d()
	viewport.msaa_3d = preview.msaa_3d
	viewport.screen_space_aa = preview.screen_space_aa
	var shot_camera := Camera3D.new()
	shot_camera.transform = camera.global_transform
	shot_camera.fov = camera.fov
	shot_camera.near = camera.near
	shot_camera.far = camera.far
	shot_camera.keep_aspect = camera.keep_aspect
	viewport.add_child(shot_camera)
	add_child(viewport)
	shot_camera.current = true
	return viewport

func capture() -> void:
	if capturing:
		return
	if DisplayServer.get_name() == "headless":
		status.text = "画像の撮影には画面の描画が必要です"
		return
	capturing = true
	var was_visible := ui.visible
	ui.hide()
	# UIとは独立した3Dの世界を、固定寸法で描き直す。配置の時刻は処理を止めて保つ。
	var viewport := create_capture_viewport()
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := viewport.get_texture().get_image()
	var path := Data.folder().path_join(Data.stamp() + ".jpg")
	var error := ERR_CANT_CREATE
	if image != null and image.get_size() == Data.capture_size(settings):
		error = image.save_jpg(path, float(settings["jpeg_quality"]))
	viewport.queue_free()
	ui.visible = was_visible
	capturing = false
	_refresh_files()
	status.text = "撮影しました：" + path if error == OK else "撮影できません：" + error_string(error)

func _adopt(target: String) -> void:
	if candidates.selected < 0:
		return
	var error := Data.adopt(str(candidates.get_item_metadata(candidates.selected)), target)
	status.text = "背景に採用しました（元画像は backups に保存済み）" if error == OK else "採用できません：" + error_string(error)

func _check(text: String, value: bool, callback: Callable) -> CheckButton:
	var check := CheckButton.new()
	check.text = text
	MenuStyle.style_button(check, 16)
	check.button_pressed = value
	column.add_child(check)
	check.toggled.connect(callback)
	return check

func _apply_markers() -> void:
	# 光る線は、レースと同じく、ゴールの線は門と、スタートの線はゲートと、いっしょに出し入れする。
	track.get_node(GoalVisual.ROOT_NAME).visible = bool(markers["goal_shown"])
	goal_line.visible = bool(markers["goal_shown"])
	track.get_node(StartGate.ROOT_NAME).visible = bool(markers["start_shown"])
	start_line.visible = bool(markers["start_shown"])
	track.get_node(CourseMarkers.ROOT_NAME).visible = bool(markers["signs_shown"])
	world.get_node(PaddockRing.ROOT_NAME).visible = bool(markers["paddock_shown"])
	goal_visual.set_laps_to_go(int(markers["laps_to_go"]))
	goal_visual.set_carpet_shown(bool(markers["carpet_shown"]))

## 画面に合わせて中央を切り出す背景の上へ、実測したパネルの割合を戻す。
## 下見はプレビューの2Dだけに置く。撮影Viewportが共有するWorld3Dには入れない。
func _update_menu_preview() -> void:
	if menu_preview == null:
		return
	for child: Node in menu_preview.get_children():
		child.free()
	if str(preview_settings["screen"]).is_empty():
		return
	var screen: Dictionary = {}
	for entry: Dictionary in preview_data["screens"]:
		if entry["id"] == preview_settings["screen"]:
			screen = entry
			break
	if screen.is_empty():
		return
	var size := menu_preview.size
	var crop := Data.covered_image_rect(Vector2(Data.capture_size(settings)), get_viewport().get_visible_rect().size)
	var visible_rect := Rect2(crop.position * size, crop.size * size)
	if bool(preview_settings["dimmed"]):
		var dim := _preview_color_rect(Rect2(Vector2.ZERO, size), MenuStyle.COLOR_BACKGROUND_DIM)
		var multiply := CanvasItemMaterial.new()
		multiply.blend_mode = CanvasItemMaterial.BLEND_MODE_MUL
		dim.material = multiply
	# この範囲の外は、選択したメニュー画面の比率では切り落とされる。
	for rect: Rect2 in [Rect2(0, 0, visible_rect.position.x, size.y), Rect2(visible_rect.end.x, 0, size.x - visible_rect.end.x, size.y), Rect2(visible_rect.position.x, 0, visible_rect.size.x, visible_rect.position.y), Rect2(visible_rect.position.x, visible_rect.end.y, visible_rect.size.x, size.y - visible_rect.end.y)]:
		_preview_color_rect(rect, Color(0, 0, 0, 0.75))
	for entry: Dictionary in screen["panels"]:
		var values: Array = entry["rect"]
		var rect := Rect2(visible_rect.position + Vector2(values[0], values[1]) * visible_rect.size, Vector2(values[2], values[3]) * visible_rect.size)
		# スクロール領域外や、画面をはみ出したパネルは画面の範囲で切る。
		rect = rect.intersection(visible_rect)
		if not rect.has_area():
			continue
		var frame := Panel.new()
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.position = rect.position
		frame.size = rect.size
		var style := StyleBoxFlat.new()
		style.bg_color = Color(0.07, 0.1, 0.16, 0.65)
		style.border_color = Color(1, 1, 1, 0.8)
		style.set_border_width_all(1)
		frame.add_theme_stylebox_override("panel", style)
		menu_preview.add_child(frame)
		var label := MenuStyle.label(str(entry["label"]), 14)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.add_child(label)
	var caption := MenuStyle.label("%s ／ %s 背景 ／ 枠内はパネル・外の暗い部分は切れる範囲" % [screen["label"], screen["background"]], 14)
	caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
	caption.position = visible_rect.position
	menu_preview.add_child(caption)

func _preview_color_rect(rect: Rect2, color: Color) -> ColorRect:
	var node := ColorRect.new()
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	node.position = rect.position
	node.size = rect.size
	node.color = color
	menu_preview.add_child(node)
	return node
