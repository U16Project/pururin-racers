extends GutTest

const Data := preload("res://scripts/photo/photo_data.gd")
const Photo := preload("res://scenes/photo_mode.tscn")
const Look := preload("res://scripts/config/pururin_look_config.gd")
const Roster := preload("res://scripts/config/pururin_roster_config.gd")
const Builder := preload("res://scripts/presentation/pururin_body_builder.gd")
const CameraInput := preload("res://scripts/photo/photo_camera.gd")
const Options := preload("res://scenes/options.tscn")
const Session := preload("res://scripts/race_session.gd")
var folder := "user://test_photo_%d" % Time.get_ticks_usec()

func after_each() -> void:
	if DirAccess.dir_exists_absolute(folder):
		for file: String in DirAccess.get_files_at(folder):
			DirAccess.remove_absolute(folder.path_join(file))
		DirAccess.remove_absolute(folder)

func _layout() -> Dictionary:
	var settings := Data.config()
	return {"version": 1, "camera": {"position": [2.5, 4.0, -8.0], "rotation": [-0.2, 1.4, 0.0], "fov": settings["fov_deg"]}, "actors": [{"id": Roster.values()["roster"][0]["id"], "position": [3.0, 0.0, -2.25], "yaw": 0.7, "action": Data.names("action_names").back(), "expression": Data.names("expression_names").back(), "time": 1.2375, "playing": false}]}

func test_layout_round_trip_preserves_all_fields() -> void:
	var data := _layout()
	data["actors"].append(data["actors"][0].duplicate(true))
	data["actors"][1]["playing"] = true
	var path := folder.path_join("layout.json")
	assert_eq(Data.save_layout(path, data), OK)
	var expected := data.duplicate(true)
	expected["markers"] = Data.layout_markers(data)
	assert_eq(Data.load_layout(path), expected)

func test_invalid_layout_rejected() -> void:
	var data := _layout()
	data["actors"][0]["time"] = -1
	assert_false(Data.valid_layout(data))
	data = _layout()
	data["actors"][0]["action"] = "missing_action"
	assert_false(Data.valid_layout(data))
	assert_false(Data.valid_layout({}))
	assert_eq(Data.save_layout("res://test_photo_forbidden.json", _layout()), ERR_INVALID_PARAMETER)

func test_names_are_read_from_json() -> void:
	var parts: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Look.PARTS_PATH))
	var looks: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Look.LOOKS_PATH))
	assert_eq(Data.names("action_names"), parts["action_names"])
	assert_eq(Data.names("expression_names"), looks["expression_names"])

func test_capture_size_uses_height_and_aspect_not_window_size() -> void:
	for height: int in [180, 720, 2160]:
		for ratio: Array in [[16, 9], [4, 3], [1, 1]]:
			var settings := {"capture_height_px": height, "capture_aspect": ratio}
			assert_eq(Data.capture_size(settings), Vector2i(roundi(float(height) * ratio[0] / ratio[1]), height))
	var settings := Data.config()
	var size := Data.capture_size(settings)
	assert_eq(size.y, int(settings["capture_height_px"]))
	assert_almost_eq(float(size.x) / size.y, float(settings["capture_aspect"][0]) / float(settings["capture_aspect"][1]), 1.0 / size.y)

func test_seek_motion_is_repeatable_without_advancing_race_motion() -> void:
	var id: String = Roster.values()["roster"][0]["id"]
	var body := Builder.build(Look.look_for(id), Look.values(), false)
	add_child_autofree(body)
	body.set_action(str(Data.names("action_names").back()))
	body.seek_motion(0.375)
	var poses := []
	for child: Node3D in body.get_children():
		poses.append(child.transform)
	body.seek_motion(1.25)
	body.seek_motion(0.375)
	for i in poses.size():
		assert_eq(body.get_child(i).transform, poses[i])
	assert_true(body.is_processing(), "seek だけで通常レースの自動更新を止めない")

func test_camera_speed_and_pitch_follow_supplied_settings() -> void:
	var settings := Data.config().duplicate(true)
	settings["move_m_per_s"] = 7.0
	settings["fast_multiplier"] = 3.0
	settings["faster_multiplier"] = 5.0
	var input := CameraInput.new(settings)
	var camera := Camera3D.new()
	autofree(camera)
	input.turn(camera, Vector2(0, TAU))
	assert_almost_eq(camera.rotation.x, deg_to_rad(float(settings["pitch_limit_deg"])), 0.00001)
	var key := InputEventKey.new()
	key.keycode = KEY_W
	key.physical_keycode = KEY_W
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
	input.navigating = false
	var seconds := 0.25
	input.step(camera, seconds, true)
	var release := key.duplicate()
	release.pressed = false
	Input.parse_input_event(release)
	Input.flush_buffered_events()
	var expected := -camera.basis.z * float(settings["move_m_per_s"]) * seconds
	assert_true(camera.position.is_equal_approx(expected))
	var base := float(settings["move_m_per_s"])
	assert_almost_eq(input.speed(false, false), base, 0.00001)
	assert_almost_eq(input.speed(true, false), base * float(settings["fast_multiplier"]), 0.00001)
	assert_almost_eq(input.speed(true, true), base * float(settings["fast_multiplier"]) * float(settings["faster_multiplier"]), 0.00001)

func test_scene_builds_reused_venue_and_multiple_editable_actors() -> void:
	var old_quality := Session.is_course_only()
	Session.set_course_only(true)
	var scene := Photo.instantiate()
	add_child_autofree(scene)
	await get_tree().process_frame
	assert_not_null(scene.track.get_node_or_null("RaceVenue"))
	assert_null(scene.world.get_script(), "レースの進行を起動しない")
	assert_gt(scene.source.item_count, 0)
	scene._add_actor()
	scene._add_actor()
	assert_eq(scene.actors.size(), 2)
	if scene.actors.size() == 2:
		var body: Node3D = scene.actors[1]["body"]
		var toward_camera: Vector3 = scene.camera.global_position - body.global_position
		toward_camera.y = 0
		assert_gt((-body.global_basis.z).dot(toward_camera.normalized()), 0.999)
		var before_yaw: float = body.rotation.y
		scene._move_selected()
		assert_almost_eq(body.rotation.y, before_yaw, 0.00001)
		scene.markers = {"goal_shown": false, "start_shown": false, "paddock_shown": false, "signs_shown": false, "laps_to_go": 3, "carpet_shown": false}
		scene._apply_markers()
		scene.actions.select(scene.actions.item_count - 1)
		scene.expressions.select(scene.expressions.item_count - 1)
		scene.time.value = 0.625
		scene._edit()
		assert_eq(scene.actors[1]["action"], Data.names("action_names").back())
		assert_eq(scene.actors[1]["expression"], Data.names("expression_names").back())
		assert_eq(scene.actors[1]["time"], scene.time.value)
		assert_true(Data.valid_layout(scene.layout_data()))
		assert_false(scene.actors[1]["body"].is_processing())
		scene._delete_actor()
		assert_eq(scene.actors.size(), 1)
		var saved: Dictionary = scene.layout_data()
		var path := folder.path_join("scene.json")
		assert_eq(Data.save_layout(path, saved), OK)
		scene.slots.clear()
		scene.slots.add_item("test")
		scene.slots.set_item_metadata(0, path)
		scene._delete_actor()
		scene._load_selected()
		var restored: Dictionary = scene.layout_data()
		for key: String in ["goal_shown", "start_shown", "paddock_shown", "signs_shown", "carpet_shown"]:
			assert_eq(restored["markers"][key], saved["markers"][key])
		assert_eq(int(restored["markers"]["laps_to_go"]), int(saved["markers"]["laps_to_go"]))
		assert_eq(scene.goal_visual.laps_to_go_shown(), int(saved["markers"]["laps_to_go"]))
		assert_eq(scene.goal_shown.button_pressed, saved["markers"]["goal_shown"])
		assert_eq(scene.start_shown.button_pressed, saved["markers"]["start_shown"])
		assert_eq(scene.paddock_shown.button_pressed, saved["markers"]["paddock_shown"])
		assert_eq(scene.signs_shown.button_pressed, saved["markers"]["signs_shown"])
		assert_eq(scene.carpet_shown.button_pressed, saved["markers"]["carpet_shown"])
		assert_eq(int(scene.laps.value), int(saved["markers"]["laps_to_go"]))
		for i in (saved["actors"] as Array).size():
			var before: Dictionary = saved["actors"][i]
			var after: Dictionary = restored["actors"][i]
			for key: String in ["id", "action", "expression", "playing"]:
				assert_eq(after[key], before[key])
			assert_true(Data.vector(after["position"]).is_equal_approx(Data.vector(before["position"])))
			for key: String in ["yaw", "time"]:
				assert_almost_eq(after[key], before[key], maxf(absf(before[key]), 1.0) * 0.000001)
		for key: String in ["position", "rotation"]:
			assert_true(Data.vector(restored["camera"][key]).is_equal_approx(Data.vector(saved["camera"][key])), key)
		assert_eq(restored["camera"]["fov"], saved["camera"]["fov"])
	var viewport: SubViewport = scene.create_capture_viewport()
	assert_eq(viewport.size, Data.capture_size(Data.config()))
	assert_true(scene.preview.own_world_3d)
	assert_eq(viewport.find_world_3d(), scene.world.get_world_3d())
	assert_eq(viewport.get_child(0).get_world_3d(), scene.camera.get_world_3d())
	assert_eq(viewport.get_child_count(), 1, "撮影先にUIやガイドを含めない")
	assert_true(viewport.get_child(0) is Camera3D)
	viewport.free()
	Session.set_course_only(old_quality)

func test_options_has_development_entry() -> void:
	var options := Options.instantiate()
	add_child_autofree(options)
	await get_tree().process_frame
	var entry := options.find_child("PhotoModeButton", true, false)
	assert_eq(entry != null, OS.has_feature("editor"))
	if entry != null:
		var quit := options.find_child("QuitButton", true, false) as Button
		assert_eq(quit.get_node(quit.focus_neighbor_bottom), entry)

func test_full_venue_reuses_race_environment_and_ground() -> void:
	var old_quality := Session.is_course_only()
	Session.set_course_only(false)
	var scene := Photo.instantiate()
	add_child_autofree(scene)
	await get_tree().process_frame
	var state: SceneState = load("res://scenes/local_race.tscn").get_state()
	for i in state.get_node_count():
		var path := str(state.get_node_path(i)).trim_prefix("./")
		if path not in ["WorldEnvironment", "Sun", "Ground"]:
			continue
		var node: Node = scene.world.get_node(path)
		for j in state.get_node_property_count(i):
			var key := state.get_node_property_name(i, j)
			var expected: Variant = state.get_node_property_value(i, j)
			if expected is float:
				assert_almost_eq(node.get(key), expected, maxf(absf(expected), 1.0) * 0.000001, path + ":" + str(key))
			else:
				assert_eq(node.get(key), expected, path + ":" + str(key))
	assert_not_null(scene.track.get_node_or_null("RaceVenue/HomeStraight"))
	var ground: MeshInstance3D = scene.world.get_node("Ground")
	var point := ground.global_position
	# コース内外を、シーンの地面の中心とコース曲線の点から調べる。
	var ribbon: CSGPolygon3D = scene.track.get_node("TrackRibbon")
	var top := -INF
	for vertex: Vector2 in ribbon.polygon:
		top = maxf(top, vertex.y)
	point = scene.track.to_global(scene.track.curve.sample_baked(0))
	assert_almost_eq(scene.ground_height(point), point.y + top, 0.00001)
	Session.set_course_only(old_quality)

func test_marker_defaults_upgrade_old_layout_and_reject_invalid_values() -> void:
	var data := _layout()
	assert_eq(Data.layout_markers(data), Data.config()["markers"])
	data["version"] = 2
	data["markers"] = {"start_shown": false}
	assert_true(Data.valid_layout(data))
	var expected: Dictionary = Data.config()["markers"].duplicate(true)
	expected["start_shown"] = false
	assert_eq(Data.layout_markers(data), expected)
	for invalid: Variant in [-1, 0.5, "2", INF]:
		data["markers"] = {"laps_to_go": invalid}
		assert_false(Data.valid_layout(data))
	for key: String in ["goal_shown", "start_shown", "paddock_shown", "signs_shown", "carpet_shown"]:
		data["markers"] = {key: 1}
		assert_false(Data.valid_layout(data))
	data.erase("markers")
	for invalid: Variant in [-1, 1234.0, "1600", INF]:
		data["distance_m"] = invalid
		assert_false(Data.valid_layout(data), "コースにない距離は読まない")
	for route: Dictionary in preload("res://scripts/course_builder.gd").load_layout()["routes"]:
		data["distance_m"] = route["distance_m"]
		assert_true(Data.valid_layout(data))

func test_markers_reuse_race_positions_and_controls() -> void:
	var course := preload("res://scripts/course_builder.gd")
	var math := preload("res://scripts/local_race_math.gd")
	var goal := preload("res://scripts/presentation/goal_visual.gd")
	var gate := preload("res://scripts/presentation/start_gate.gd")
	var parts := preload("res://scripts/presentation/venue_parts.gd")
	var old_quality := Session.is_course_only()
	Session.set_course_only(true)
	var scene := Photo.instantiate()
	add_child_autofree(scene)
	await get_tree().process_frame
	var route := course.route_for_distance(course.load_layout(), Session.selected_distance_m())
	var goal_pose := course.route_pose(scene.track.curve, route, Session.selected_distance_m(), math.lap_length_m())
	var expected_goal: Transform3D = scene.track.curve.sample_baked_with_rotation(float(goal_pose["mainline_distance"]))
	assert_true(scene.track.get_node(goal.ROOT_NAME).position.is_equal_approx(expected_goal.origin))
	var start_pose := course.route_pose(scene.track.curve, route, 0, math.lap_length_m())
	var expected_start := parts.frame_at(start_pose["position"] + start_pose["travel"] * gate.AHEAD_OF_LINE_M, start_pose["travel"])
	assert_true(scene.track.get_node(gate.ROOT_NAME).transform.is_equal_approx(expected_start))
	# パドックは、レース前の見せ方と同じ計算の置き場所に、1つだけ置く。
	var paddock := preload("res://scripts/presentation/paddock_ring.gd")
	var gate_center: Vector3 = scene.track.to_global(start_pose["position"])
	gate_center.y = scene.ground_height(gate_center)
	var place: Dictionary = paddock.frame(scene.track, route, scene.track.get_node(goal.ROOT_NAME).global_position, gate_center)
	var rings: Array = scene.world.find_children(paddock.ROOT_NAME, "", true, false)
	assert_eq(rings.size(), 1)
	assert_gt((rings[0] as Node3D).get_child_count(), 0)
	var dirt := (rings[0] as Node3D).get_child(0) as MeshInstance3D
	var first: Vector3 = dirt.to_global((dirt.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX][0])
	var expected_first: Vector3 = paddock.point(place, 0.0) - paddock.out_dir(place, 0.0) * paddock.PATH_WIDTH_M * 0.5 + Vector3.UP * 0.02
	assert_true(first.is_equal_approx(expected_first))
	# スタート・ゴールの光る線は、レースと同じ部品で、同じ所に置く。
	var lines := preload("res://scripts/presentation/course_lines.gd")
	var signs := preload("res://scripts/presentation/course_markers.gd")
	var expected_start_line := MeshInstance3D.new()
	var expected_goal_line := MeshInstance3D.new()
	add_child_autofree(expected_start_line)
	add_child_autofree(expected_goal_line)
	lines.place_start(expected_start_line, scene.track, route)
	lines.place_goal(expected_goal_line, scene.track, float(goal_pose["mainline_distance"]))
	assert_true(scene.start_line.global_transform.is_equal_approx(expected_start_line.global_transform))
	assert_true(scene.goal_line.global_transform.is_equal_approx(expected_goal_line.global_transform))
	var sign_root: Node3D = scene.track.get_node(signs.ROOT_NAME)
	assert_gt(sign_root.get_child_count(), 0)
	assert_eq(scene.markers, Data.config()["markers"])
	for shown: bool in [false, true]:
		scene.goal_shown.button_pressed = shown
		scene.start_shown.button_pressed = shown
		scene.paddock_shown.button_pressed = shown
		scene.signs_shown.button_pressed = shown
		assert_eq(scene.track.get_node(goal.ROOT_NAME).visible, shown)
		assert_eq(scene.goal_line.visible, shown)
		assert_eq(scene.start_gate.is_out(), shown)
		assert_eq(scene.start_line.visible, shown)
		assert_eq((rings[0] as Node3D).visible, shown)
		assert_eq(sign_root.visible, shown)
	# 距離を切り替えると、ゲート・線・看板・パドックを、その距離のルートで作り直す。会場は1つだけ。
	for index in scene.distances.size():
		scene.distance_choice.select(index)
		scene._select_distance(index)
		var other := course.route_for_distance(course.load_layout(), scene.distances[index])
		var other_start := course.route_pose(scene.track.curve, other, 0, math.lap_length_m())
		var other_gate := parts.frame_at(other_start["position"] + other_start["travel"] * gate.AHEAD_OF_LINE_M, other_start["travel"])
		assert_true(scene.track.get_node(gate.ROOT_NAME).transform.is_equal_approx(other_gate))
		assert_eq(scene.track.find_children(preload("res://scripts/presentation/race_venue.gd").ROOT_NAME, "", false, false).size(), 1)
		assert_eq(scene.world.find_children(paddock.ROOT_NAME, "", false, false).size(), 1)
		assert_eq(scene.layout_data()["distance_m"], scene.distances[index])
	scene.laps.value = 2
	assert_eq(scene.goal_visual.laps_to_go_shown(), 2)
	assert_true(scene.track.get_node("GoalGate/LapTextFront").visible)
	scene.laps.value = 0
	for shown: bool in [false, true]:
		scene.carpet_shown.button_pressed = shown
		assert_eq(scene.track.get_node("GoalGate/Carpet").visible, shown)
	Session.set_course_only(old_quality)

func test_cover_mapping_matches_center_crop_for_different_screen_ratios() -> void:
	var image := Vector2(Data.capture_size(Data.config()))
	for screen: Vector2 in [image, Vector2(800, 600), Vector2(600, 1000), Vector2(2100, 900)]:
		var crop := Data.covered_image_rect(image, screen)
		assert_true(crop.get_center().is_equal_approx(Vector2.ONE * 0.5))
		assert_almost_eq(crop.size.x * image.x / (crop.size.y * image.y), screen.x / screen.y, 0.00001)
		assert_almost_eq(maxf(crop.size.x, crop.size.y), 1.0, 0.00001)

func _assert_preview_ignores_input(node: Node) -> void:
	if node is Control:
		assert_eq(node.mouse_filter, Control.MOUSE_FILTER_IGNORE)
	for child: Node in node.get_children():
		_assert_preview_ignores_input(child)

func test_menu_preview_data_and_overlay_stay_outside_capture() -> void:
	var old_quality := Session.is_course_only()
	Session.set_course_only(true)
	var scene := Photo.instantiate()
	add_child_autofree(scene)
	for i in 4:
		await get_tree().process_frame
	var data := Data.menu_preview_data()
	var ids: Array = []
	for screen: Dictionary in data["screens"]:
		ids.append(screen["id"])
		assert_true(FileAccess.file_exists(screen["scene"]))
		assert_false(screen["panels"].is_empty())
		for entry: Dictionary in screen["panels"]:
			assert_eq(entry["rect"].size(), 4)
			assert_gt(float(entry["rect"][2]), 0.0)
			assert_gt(float(entry["rect"][3]), 0.0)
	assert_eq(ids, ["mode_select", "race_select", "pururin_maker", "pururin_manager", "replay/vtr_list", "race_entries", "options_screen", "trainer_profile_screen", "online_lobby"])
	assert_gt(scene.menu_preview.size.x, 0.0)
	for i in data["screens"].size():
		scene.menu_screen.select(i + 1)
		scene.menu_screen.item_selected.emit(i + 1)
		assert_eq(scene.preview_settings["screen"], ids[i])
		assert_gt(scene.menu_preview.get_child_count(), 0)
		_assert_preview_ignores_input(scene.menu_preview)
	var viewport: SubViewport = scene.create_capture_viewport()
	assert_eq(viewport.get_child_count(), 1)
	assert_true(viewport.get_child(0) is Camera3D)
	assert_false(viewport.is_ancestor_of(scene.menu_preview))
	viewport.free()
	scene.menu_screen.item_selected.emit(0)
	assert_eq(scene.menu_preview.get_child_count(), 0)
	Session.set_course_only(old_quality)

func _banner_edge_is_mixed(image: Image, center: Vector2, radius: float, a: Color, b: Color) -> bool:
	var point := Vector2i(center + Vector2.ONE.normalized() * radius)
	var difference := Vector3(b.r - a.r, b.g - a.g, b.b - a.b)
	for y in range(point.y - 2, point.y + 3):
		for x in range(point.x - 2, point.x + 3):
			var pixel := image.get_pixel(x, y)
			var offset := Vector3(pixel.r - a.r, pixel.g - a.g, pixel.b - a.b)
			var fraction := offset.dot(difference) / difference.length_squared()
			if fraction > 0.02 and fraction < 0.98 and (offset - difference * fraction).length() < 0.02 and pixel.a == 1.0:
				return true
	return false

func test_banner_resolution_smooth_emblem_and_binary_cloth_edge() -> void:
	var parts := preload("res://scripts/presentation/venue_parts.gd")
	var image := parts.banner_image(parts.COLOR_NAVY)
	assert_eq(image.get_size(), parts.BANNER_TEXTURE_SIZE)
	assert_true(image.has_mipmaps())
	var unit := image.get_width() / 128.0
	var middle := Vector2(image.get_width() * 0.5, image.get_height() * 0.373)
	var ring := 50 * unit
	assert_true(_banner_edge_is_mixed(image, middle, ring + 3 * unit, parts.COLOR_GOLD, parts.COLOR_NAVY), "金の外側と布の色を混ぜる")
	assert_true(_banner_edge_is_mixed(image, middle, ring - 3 * unit, parts.COLOR_WHITE, parts.COLOR_GOLD), "白と金の境目を混ぜる")
	var offsets := [Vector2(0, -26), Vector2(-24, 0), Vector2(24, 0), Vector2(0, 26)]
	for i in parts.BANNER_ATTRIBUTES.size():
		assert_true(_banner_edge_is_mixed(image, middle + offsets[i] * unit, 17 * unit, parts.attribute_color(parts.BANNER_ATTRIBUTES[i]), parts.COLOR_WHITE), "属性の丸と白の境目を混ぜる")
	for y in range(floori(image.get_height() - ring), image.get_height()):
		for x in range(0, image.get_width(), maxi(1, image.get_width() / 16)):
			var cut := image.get_height() - ring + absf(x - image.get_width() * 0.5) * ring / (image.get_width() * 0.5)
			assert_eq(image.get_pixel(x, y).a, 0.0 if y > cut else 1.0)
	var parent := Node3D.new()
	add_child_autofree(parent)
	var banner := parts.banner(parent, Vector3.UP, parts.COLOR_NAVY, 1, 2, Vector3.BACK)
	assert_eq(banner.material_override.transparency, BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR)
