extends GutTest
## 起動からレースまでの画面の流れ：ロゴ → タイトル → レース選択 → レース。

const Logo := preload("res://scripts/logo.gd")
const LogoScene := preload("res://scenes/logo.tscn")
const TitleScene := preload("res://scenes/title.tscn")
const MenuScene := preload("res://scenes/trainer_profile.tscn")
const MenuHome := preload("res://scripts/options_screen.gd")
const OptionsScene := preload("res://scenes/options.tscn")
const ModeSelectScene := preload("res://scenes/mode_select.tscn")
const RaceSelect := preload("res://scripts/race_select.gd")
const RaceSelectScene := preload("res://scenes/race_select.tscn")
const RaceSession := preload("res://scripts/race_session.gd")
const PururinSlot := preload("res://scripts/menu/pururin_slot.gd")
const PururinDetail := preload("res://scripts/menu/pururin_detail.gd")
const PururinPicker := preload("res://scripts/menu/pururin_picker.gd")
const PururinTile := preload("res://scripts/menu/pururin_tile.gd")
const PururinStatsConfig := preload("res://scripts/config/pururin_stats_config.gd")
const PururinRosterConfig := preload("res://scripts/config/pururin_roster_config.gd")
const PururinStatsMath := preload("res://scripts/pururin_stats_math.gd")
const MyPururins := preload("res://scripts/config/my_pururins.gd")
const PartsSettings := preload("res://scripts/online/online_parts_settings.gd")
const RaceControllerInput := preload("res://scripts/input/race_controller_input.gd")
const EMPTY_MY_PURURINS_FOLDER := "user://test_my_pururins_empty"

## ヘッドレスではOSの窓モードが変わらないため、入力が要求した切替を記録する。
class TitleInputProbe extends "res://scripts/options_screen.gd":
	var requested_steps: Array = []
	func _cycle_screen_mode(direction: int) -> void:
		requested_steps.append(direction)


class SplashTitleInputProbe extends "res://scripts/title.gd":
	var menu_open_count := 0

	func go_to_menu() -> void:
		menu_open_count += 1



## 作成コーナーで作ったぷるりん（この機械の保存）が、選べる個体に混ざらないように、空の場所を使う。
func before_all() -> void:
	MyPururins.use_folder(EMPTY_MY_PURURINS_FOLDER)


func after_all() -> void:
	MyPururins.use_folder("")

func before_each() -> void:
	RaceSession.select_distance(RaceSession.DEFAULT_DISTANCE_M)
	RaceSession.clear_slots()
	RaceSession.take_returning_from_race()


func test_game_starts_with_the_logo_and_the_logo_leads_to_the_title() -> void:
	assert_eq(str(ProjectSettings.get_setting("application/run/main_scene")), "res://scenes/logo.tscn")
	var logo := LogoScene.instantiate()
	add_child(logo)
	assert_true(ResourceLoader.exists(Logo.LOGO_IMAGE_PATH))
	assert_true(ResourceLoader.exists(logo.next_scene_path()))
	assert_eq(logo.next_scene_path(), "res://scenes/title.tscn")
	logo.free()


func test_logo_is_skipped_by_pressing_any_key_or_button_but_not_by_releasing() -> void:
	var key := InputEventKey.new()
	key.pressed = true
	assert_true(Logo.is_skip_event(key))
	key.pressed = false
	assert_false(Logo.is_skip_event(key))
	var pad := InputEventJoypadButton.new()
	pad.pressed = true
	assert_true(Logo.is_skip_event(pad))
	assert_false(Logo.is_skip_event(InputEventJoypadMotion.new()))


func test_title_shows_only_a_prompt_and_any_button_opens_the_menu() -> void:
	var title := TitleScene.instantiate()
	add_child(title)
	assert_not_null((title.find_child("Background", true, false) as Sprite2D).texture)
	assert_eq(title.find_children("*", "BaseButton", true, false).size(), 0)
	var prompt := title.get_node("PressAnyButton") as Label
	assert_eq(prompt.text, "ー　PRESS ANY BUTTON　ー")
	assert_eq(prompt.anchor_left, 0.5)
	assert_eq(prompt.anchor_top, 1.0)
	assert_gt(prompt.offset_top, -120.0, "絵の下の方")
	assert_eq(title.next_scene_path(), "res://scenes/trainer_profile.tscn")
	assert_true(ResourceLoader.exists(title.next_scene_path()))
	var key := InputEventKey.new()
	key.pressed = true
	assert_true(Logo.is_skip_event(key))
	title.free()


func test_title_accepts_a_mouse_click_after_its_arm_delay() -> void:
	var title := SplashTitleInputProbe.new()
	add_child(title)
	title.set("_armed_at_msec", 0)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	title._input(click)
	assert_eq(title.menu_open_count, 1)
	title.free()


func test_profile_is_only_for_profile_editing_and_next_or_back() -> void:
	var menu := MenuScene.instantiate()
	add_child(menu)
	var next: Button = menu.find_child("FreeRaceButton", true, false)
	var back: Button = menu.find_child("BackButton", true, false)
	assert_eq(next.text, "次へ")
	assert_eq(next.get_node("ButtonMark").get("kind"), "START")
	# 「戻る」は、下の帯の案内（B）。マウスでも押せるが、カーソルは入らない。
	assert_eq(back.get_node("ButtonMark").get("kind"), "B")
	assert_eq(back.focus_mode, Control.FOCUS_NONE)
	assert_eq(next.find_valid_focus_neighbor(SIDE_BOTTOM), next)
	for name in ["CameraExplorationButton", "QuitButton", "ScreenModeSelector", "QualityButton", "PadDiagnosticsButton", "OfflineFreeRaceButton"]:
		assert_null(menu.find_child(name, true, false), name)
	assert_eq(menu.get("OPTIONS_SCENE_PATH"), "res://scenes/options.tscn")
	menu.free()

func test_mode_select_offers_offline_play_and_friend_race() -> void:
	var screen := ModeSelectScene.instantiate()
	add_child(screen)
	var offline := screen.find_child("OfflineFreeRaceButton", true, false) as Button
	var online := screen.find_child("OnlineFreeRaceButton", true, false) as Button
	var friend := screen.find_child("FriendRaceButton", true, false) as Button
	# モードは、絵つきのカード。題はカードの中の文字。
	assert_eq((offline.find_child("Title", true, false) as Label).text, "オフラインフリー対戦")
	assert_eq((online.find_child("Title", true, false) as Label).text, "オンラインフリー対戦")
	assert_false(online.disabled)
	assert_eq((friend.find_child("Title", true, false) as Label).text, "ともだち対戦")
	assert_false(friend.disabled)
	# 3列×3段。3段目の左にVTR観戦を置く。
	var story := screen.find_child("StoryButton", true, false) as Button
	var tutorial := screen.find_child("TutorialButton", true, false) as Button
	assert_eq(screen.find_child("Cards", true, false).get_children().map(func(card: Node) -> String: return str(card.name)), ["StoryButton", "TutorialButton", "OfflineFreeRaceButton", "OnlineFreeRaceButton", "FriendRaceButton", "PururinMakerButton", "VTRWatchButton"])
	assert_eq(offline.get_node(offline.focus_neighbor_left), tutorial)
	assert_eq(story.get_node(story.focus_neighbor_bottom), online)
	# 2段目は、どのカードからでも、下で VTR観戦 へ移る（真下が空いていても止まらない）。
	var vtr := screen.find_child("VTRWatchButton", true, false) as Button
	for name in ["OnlineFreeRaceButton", "FriendRaceButton", "PururinMakerButton"]:
		var card := screen.find_child(name, true, false) as Button
		assert_eq(card.get_node(card.focus_neighbor_bottom), vtr, name)
	assert_eq(vtr.get_node(vtr.focus_neighbor_bottom), vtr)
	assert_eq((story.find_child("Tag", true, false).find_child("Text", true, false) as Label).text, "準備中")
	assert_null(screen.find_child("QuitButton", true, false))
	assert_null(screen.find_child("QuitDialog", true, false))
	offline.grab_focus()
	assert_eq(screen.get("RACE_SELECT_SCENE_PATH"), "res://scenes/race_select.tscn")
	assert_eq(screen.get("MENU_SCENE_PATH"), "res://scenes/options.tscn")
	assert_eq(screen.get("ONLINE_LOBBY_SCENE_PATH"), "res://scenes/online_lobby.tscn")
	assert_eq(get_viewport().gui_get_focus_owner(), offline)
	screen.free()


func test_mode_cards_peek_scroll_and_return_at_different_heights() -> void:
	var screen := ModeSelectScene.instantiate()
	screen.set_anchors_preset(Control.PRESET_TOP_LEFT)
	add_child(screen)
	var view: ScrollContainer = screen.find_child("CardsView", true, false)
	var vtr: Button = screen.find_child("VTRWatchButton", true, false)
	var online: Button = screen.find_child("OnlineFreeRaceButton", true, false)
	assert_eq(vtr.find_valid_focus_neighbor(SIDE_TOP), online)
	assert_eq(online.find_valid_focus_neighbor(SIDE_BOTTOM), vtr)
	assert_eq(vtr.find_valid_focus_neighbor(SIDE_RIGHT), vtr)
	assert_eq(view.vertical_scroll_mode, ScrollContainer.SCROLL_MODE_SHOW_NEVER)
	assert_eq((screen.find_child("BottomShade", true, false) as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE)
	assert_eq((screen.find_child("BackButton", true, false) as Control).get_parent().get_parent().name, &"RightRow")
	for height in [648.0, 800.0]:
		screen.size = Vector2(1152.0, height)
		screen._resize_cards()
		online.grab_focus()
		await wait_seconds(0.3)
		var peek: float = screen.size.y - vtr.position.y - view.position.y - 10.0
		assert_almost_eq(vtr.size.y, 212.0 + (height - 648.0) / 2.0, 1.0)
		assert_almost_eq(peek, 96.0, 2.0, "3段目の上が約100見える")
		vtr.grab_focus()
		await wait_seconds(0.3)
		assert_gt(view.scroll_vertical, 0)
		assert_lte(vtr.get_global_rect().end.y, screen.get_global_rect().end.y, "3段目が全部入る")
		online.grab_focus()
		await wait_seconds(0.3)
		assert_eq(view.scroll_vertical, 0)
	# 準備中のカードは、準備中の窓を出し、閉じるとカードへ戻る。
	var story: Button = screen.find_child("StoryButton", true, false)
	story.grab_focus()
	story.pressed.emit()
	assert_true((screen.find_child("PreparingDialog", true, false) as Control).visible)
	screen.close_preparing_dialog()
	assert_eq(get_viewport().gui_get_focus_owner(), story)
	# VTR観戦は、もう準備中ではない（一覧の画面へ）。
	assert_eq((vtr.find_child("Tag", true, false).find_child("Text", true, false) as Label).text, "見る")
	assert_eq(screen.get("VTR_LIST_SCENE_PATH"), "res://scenes/vtr_list.tscn")
	screen.free()


func test_options_screen_holds_quality_window_and_guide_between_profile_and_modes() -> void:
	var screen := OptionsScene.instantiate()
	add_child(screen)
	for name in ["QualityButton", "ScreenModeSelector", "ControlGuideButton", "NextButton", "BackButton", "QuitButton"]:
		assert_not_null(screen.find_child(name, true, false), name)
	for name in ["OfflineFreeRaceButton", "FriendRaceButton", "CameraExplorationButton"]:
		assert_null(screen.find_child(name, true, false), name)
	assert_eq(screen.get("MODE_SELECT_SCENE_PATH"), "res://scenes/mode_select.tscn")
	assert_eq(screen.get("MENU_SCENE_PATH"), "res://scenes/trainer_profile.tscn")
	assert_eq((screen.find_child("NextButton", true, false) as Button).text, "次へ（ゲームモード選択）")
	await wait_process_frames(3)
	var columns: Control = screen.find_child("Columns", true, false)
	var left: Control = screen.find_child("MenuColumn", true, false)
	var panel: Control = screen.find_child("Panel", true, false)
	# 左右の列は同じ幅で、右の板の中身が入る最小の幅。
	assert_almost_eq(left.size.x, panel.size.x, 1.0)
	assert_almost_eq(panel.size.x, panel.get_combined_minimum_size().x, 1.0)
	assert_almost_eq(panel.position.x - left.size.x, 24.0, 1.0)
	assert_almost_eq(left.position.y, panel.position.y, 1.0)
	assert_almost_eq(columns.get_global_rect().get_center().x, screen.get_global_rect().get_center().x, 1.0)
	# 「ゲームを終了」は、すぐには終わらず、確かめの窓（はじめのカーソルは「やめる」）。B で閉じる。
	(screen.find_child("QuitButton", true, false) as Button).pressed.emit()
	assert_true((screen.find_child("QuitDialog", true, false) as Control).visible)
	assert_eq(get_viewport().gui_get_focus_owner(), screen.find_child("QuitNo", true, false))
	screen._unhandled_input(_pad_button(JOY_BUTTON_B))
	assert_false((screen.find_child("QuitDialog", true, false) as Control).visible)
	assert_eq(get_viewport().gui_get_focus_owner(), screen.find_child("QuitButton", true, false))
	var quit: Control = screen.find_child("QuitButton", true, false)
	var quality: Control = screen.find_child("QualityButton", true, false)
	assert_eq(quit.find_valid_focus_neighbor(SIDE_TOP), screen.find_child("NextButton", true, false))
	assert_eq(quality.find_valid_focus_neighbor(SIDE_LEFT), screen.find_child("NextButton", true, false))
	assert_eq(quit.find_valid_focus_neighbor(SIDE_RIGHT), screen.find_child("ControlGuideButton", true, false))
	# 「次へ」に START の目印があるので、Start で次へ進む。
	var next := screen.find_child("NextButton", true, false) as Button
	next.pressed.disconnect(screen.go_to_mode_select)
	watch_signals(next)
	screen._unhandled_input(_pad_button(JOY_BUTTON_START))
	assert_signal_emit_count(next, "pressed", 1)
	screen.free()
	var modes := ModeSelectScene.instantiate()
	add_child(modes)
	for name in ["QualityButton", "ScreenModeSelector", "ControlGuideButton"]:
		assert_null(modes.find_child(name, true, false), name)
	modes.free()


func test_modes_use_accept_without_a_start_shortcut() -> void:
	var screen := ModeSelectScene.instantiate()
	add_child(screen)
	var offline: Button = screen.find_child("OfflineFreeRaceButton", true, false)
	var friend: Button = screen.find_child("FriendRaceButton", true, false)
	offline.pressed.disconnect(screen.go_to_race_select)
	friend.pressed.disconnect(screen.go_to_online_lobby)
	watch_signals(offline)
	watch_signals(friend)
	screen._unhandled_input(_pad_button(JOY_BUTTON_START))
	assert_signal_not_emitted(offline, "pressed")
	friend.grab_focus()
	assert_null(friend.get_node_or_null("ButtonMark"))
	assert_null(offline.get_node_or_null("ButtonMark"))
	screen._unhandled_input(_pad_button(JOY_BUTTON_START))
	assert_signal_not_emitted(friend, "pressed")
	screen._unhandled_input(_pad_button(JOY_BUTTON_A))
	assert_signal_emit_count(friend, "pressed", 1)
	var release := _pad_button(JOY_BUTTON_START)
	release.pressed = false
	screen._unhandled_input(release)
	assert_signal_emit_count(friend, "pressed", 1)
	screen.free()


func test_quality_choice_is_shared_with_online_and_survives_reopening() -> void:
	var before := RaceSession.is_course_only()
	RaceSession.set_course_only(false)
	var screen := OptionsScene.instantiate()
	add_child(screen)
	var quality := screen.find_child("QualityLabel", true, false) as Label
	assert_true(quality.text.contains("標準"))
	screen.step_quality()
	assert_true(RaceSession.is_course_only())
	assert_true(quality.text.contains("軽量"))
	var lobby: Node = load("res://scenes/online_lobby.tscn").instantiate()
	assert_true(lobby.is_light_scenery())
	lobby.free()
	screen.free()
	screen = OptionsScene.instantiate()
	add_child(screen)
	assert_true(screen.find_child("QualityLabel", true, false).text.contains("軽量"))
	screen.step_quality()
	assert_false(RaceSession.is_course_only())
	screen.free()
	RaceSession.set_course_only(before)


func test_option_row_changes_only_while_chosen_with_a_and_b_restores() -> void:
	var before := RaceSession.is_course_only()
	var screen := TitleInputProbe.new()
	add_child(screen)
	var row: Control = screen.find_child("QualityButton", true, false)
	var arrow: Control = screen.find_child("NextQualityButton", true, false)
	var accept_label: Label = screen.find_child("AcceptLabel", true, false)
	var back: Button = screen.find_child("BackButton", true, false)
	# ふだんは ← で左の列へ移るだけで、値は変わらない。矢印は見えず、案内は「A 選ぶ」。
	row.grab_focus()
	assert_eq(accept_label.text, "選ぶ")
	assert_eq(arrow.modulate.a, 0.0)
	get_viewport().push_input(_action("ui_right"))
	assert_eq(RaceSession.is_course_only(), before)
	get_viewport().push_input(_action("ui_left"))
	assert_eq(RaceSession.is_course_only(), before)
	assert_eq(get_viewport().gui_get_focus_owner(), screen.find_child("NextButton", true, false))
	assert_eq(accept_label.text, "決定")
	# A で選ぶ。矢印が出て、案内は「←→ 変える・A 決定・B キャンセル」。←→ で値が変わり、↑↓ では動かない。
	row.grab_focus()
	get_viewport().push_input(_pad_button(JOY_BUTTON_A))
	assert_true(screen.is_editing())
	assert_eq(arrow.modulate.a, 1.0)
	assert_true((screen.find_child("ChangeHint", true, false) as Control).visible)
	assert_false((screen.find_child("StartItem", true, false) as Control).visible)
	assert_eq(back.text, "キャンセル")
	get_viewport().push_input(_action("ui_left"))
	assert_eq(RaceSession.is_course_only(), not before)
	get_viewport().push_input(_action("ui_left"))
	assert_eq(RaceSession.is_course_only(), not before, "押しっぱなしは1回だけ")
	get_viewport().push_input(_action("ui_down"))
	assert_eq(get_viewport().gui_get_focus_owner(), row)
	# START では次へ進まない。
	var next := screen.find_child("NextButton", true, false) as Button
	next.pressed.disconnect(screen.go_to_mode_select)
	watch_signals(next)
	get_viewport().push_input(_pad_button(JOY_BUTTON_START))
	assert_signal_not_emitted(next, "pressed")
	# B で選ぶ前の値に戻り、ふだんへ戻る。
	get_viewport().push_input(_pad_button(JOY_BUTTON_B))
	assert_false(screen.is_editing())
	assert_eq(RaceSession.is_course_only(), before)
	assert_eq(arrow.modulate.a, 0.0)
	assert_eq(back.text, "戻る")
	assert_eq(get_viewport().gui_get_focus_owner(), row)
	# A で選んで変え、A で決めると、その値のまま。
	get_viewport().push_input(_pad_button(JOY_BUTTON_A))
	get_viewport().push_input(_action("ui_right"))
	get_viewport().push_input(_pad_button(JOY_BUTTON_A))
	assert_false(screen.is_editing())
	assert_eq(RaceSession.is_course_only(), not before)
	assert_true(screen.requested_steps.is_empty(), "画質操作で窓サイズは変わらない")
	screen.free()
	RaceSession.set_course_only(before)


func test_parts_row_b_restores_and_mouse_click_chooses() -> void:
	var before: bool = PartsSettings.hidden()
	var screen := TitleInputProbe.new()
	add_child(screen)
	var row: Control = screen.find_child("HideRemoteParts", true, false)
	row.grab_focus()
	get_viewport().push_input(_pad_button(JOY_BUTTON_A))
	get_viewport().push_input(_action("ui_right"))
	assert_eq(PartsSettings.hidden(), not before)
	get_viewport().push_input(_pad_button(JOY_BUTTON_B))
	assert_eq(PartsSettings.hidden(), before)
	# マウスでは、行を押すと選ぶ状態に入り、矢印で変えられる。下の帯の「キャンセル」で元に戻る。
	screen.begin_edit(row)
	(screen.find_child("PreviousPartsButton", true, false) as Button).pressed.emit()
	assert_eq(PartsSettings.hidden(), not before)
	(screen.find_child("BackButton", true, false) as Button).pressed.emit()
	assert_false(screen.is_editing())
	assert_eq(PartsSettings.hidden(), before)
	screen.free()
	PartsSettings.set_hidden(before)


func test_title_screen_modes_cycle_both_directions() -> void:
	assert_eq(MenuHome.SCREEN_MODE_LABELS, ["通常ウィンドウ", "最大化", "全画面"])
	var windowed := DisplayServer.WINDOW_MODE_WINDOWED
	var maximized := DisplayServer.WINDOW_MODE_MAXIMIZED
	var fullscreen := DisplayServer.WINDOW_MODE_FULLSCREEN
	assert_eq(MenuHome.cycled_screen_mode(windowed, 1), maximized)
	assert_eq(MenuHome.cycled_screen_mode(maximized, 1), fullscreen)
	assert_eq(MenuHome.cycled_screen_mode(fullscreen, 1), windowed)
	assert_eq(MenuHome.cycled_screen_mode(windowed, -1), fullscreen)
	assert_eq(MenuHome.cycled_screen_mode(fullscreen, -1), maximized)
	assert_eq(MenuHome.cycled_screen_mode(maximized, -1), windowed)
	assert_eq(MenuHome.screen_mode_index(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN), 2)


func test_title_screen_mode_selector_shows_current_mode_and_is_reachable() -> void:
	var menu := OptionsScene.instantiate()
	add_child(menu)
	await get_tree().process_frame
	var row := menu.find_child("ScreenModeSelector", true, false) as HBoxContainer
	assert_eq(row.get_node("ModeCaption").text, "ウィンドウサイズ")
	assert_eq(row.get_children().map(func(child): return child.name), [&"ModeCaption", &"PreviousModeButton", &"ModeLabel", &"NextModeButton"])
	var label := row.get_node("ModeLabel") as Label
	var previous := row.get_node("PreviousModeButton") as Button
	var next := row.get_node("NextModeButton") as Button
	var guide_button := menu.find_child("ControlGuideButton", true, false) as Button
	# 操作ガイドのボタンは、オプションの行と同じ幅・高さで、ゲームパッドの絵つき。
	var mode_card := row.get_parent() as Control
	assert_eq(guide_button.size.x, mode_card.size.x)
	assert_eq(guide_button.size.y, mode_card.size.y)
	assert_not_null(guide_button.get_node_or_null("PadIcon"))
	for child: Control in row.get_children():
		assert_gte(child.position.x, 0.0, child.name)
		assert_lte(child.position.x + child.size.x, row.size.x, child.name)
	assert_eq(next.position.x + next.size.x, row.size.x)
	assert_eq(label.text, MenuHome.SCREEN_MODE_LABELS[MenuHome.screen_mode_index(DisplayServer.window_get_mode())])
	assert_eq(previous.text, "◀")
	assert_eq(next.text, "▶")
	var diagnostics := menu.get_node_or_null("Columns/MenuColumn/PadDiagnosticsButton")
	# 左の列から右の設定へ入り、右の板は上下で順に移る。
	var quality: Control = menu.find_child("QualityButton", true, false)
	var hide_remote_parts: Control = menu.find_child("HideRemoteParts", true, false)
	assert_eq(quality.find_valid_focus_neighbor(SIDE_LEFT), menu.find_child("NextButton", true, false))
	assert_eq(row.find_valid_focus_neighbor(SIDE_BOTTOM), hide_remote_parts)
	assert_eq(hide_remote_parts.find_valid_focus_neighbor(SIDE_TOP), row)
	assert_eq(hide_remote_parts.find_valid_focus_neighbor(SIDE_BOTTOM), guide_button)
	assert_eq(guide_button.find_valid_focus_neighbor(SIDE_TOP), hide_remote_parts)
	assert_eq(guide_button.find_valid_focus_neighbor(SIDE_BOTTOM), guide_button)
	assert_null(diagnostics)
	var quality_row: Control = menu.find_child("QualityButton", true, false)
	assert_eq(row.find_valid_focus_neighbor(SIDE_TOP), quality_row)
	# 画質の板の中、行のすぐ下に画質の説明。その次の板がウィンドウサイズ、その次が相手の自作部品。
	var note := menu.find_child("QualityNote", true, false) as Label
	assert_eq(note.get_parent().get_parent(), quality_row.get_parent())
	assert_eq(note.get_parent().get_index(), quality_row.get_index() + 1)
	var value := quality_row.find_child("QualityLabel", true, false) as Control
	# 説明は右寄せで、行の右の端（▶ の右）にそろう。
	assert_eq(note.horizontal_alignment, HORIZONTAL_ALIGNMENT_RIGHT)
	assert_almost_eq(note.get_global_rect().end.x, quality_row.get_global_rect().end.x, 1.0)
	assert_not_null(value)
	assert_eq(note.get_line_count(), 1)
	var quality_card := quality_row.get_parent().get_parent()
	assert_eq(quality_card.get_index() + 1, mode_card.get_index())
	assert_eq(mode_card.get_index() + 1, hide_remote_parts.get_parent().get_index())
	assert_eq(quality_row.get_child(1).position.x, row.get_child(1).position.x)
	assert_eq(hide_remote_parts.get_child(1).position.x, row.get_child(1).position.x)
	assert_eq(row.focus_mode, Control.FOCUS_ALL)
	assert_eq(previous.focus_mode, Control.FOCUS_NONE)
	assert_eq(next.focus_mode, Control.FOCUS_NONE)
	menu.free()


func test_screen_mode_row_cycles_both_ways_while_chosen() -> void:
	var title := TitleInputProbe.new()
	add_child(title)
	var row := title.find_child("ScreenModeSelector", true, false) as Control
	row.grab_focus()
	get_viewport().push_input(_pad_button(JOY_BUTTON_A))
	get_viewport().push_input(_action("ui_right"))
	get_viewport().push_input(_action("ui_right"))
	assert_eq(title.requested_steps, [1], "押しっぱなしは1回だけ")
	var released := _action("ui_right")
	released.pressed = false
	get_viewport().push_input(released)
	assert_eq(title.requested_steps, [1], "離したときは切り替えない")
	get_viewport().push_input(_action("ui_left"))
	assert_eq(title.requested_steps, [1, -1])
	assert_eq(get_viewport().gui_get_focus_owner(), row)
	get_viewport().push_input(_pad_button(JOY_BUTTON_A))
	get_viewport().push_input(_action("ui_left"))
	assert_eq(title.requested_steps, [1, -1], "決めたあとは ← で左の列へ")
	assert_eq(get_viewport().gui_get_focus_owner(), title.find_child("QuitButton", true, false))
	title.free()


func test_screen_mode_row_accepts_pad_right_and_keyboard_left() -> void:
	var title := TitleInputProbe.new()
	add_child(title)
	var row := title.find_child("ScreenModeSelector", true, false) as Control
	row.grab_focus()
	var accept := InputEventKey.new()
	accept.physical_keycode = RaceControllerInput.face_key(JOY_BUTTON_A)
	accept.pressed = true
	get_viewport().push_input(accept)
	assert_true(title.is_editing(), "キーボードは X が A")
	var pad := _pad_button(JOY_BUTTON_DPAD_RIGHT)
	pad.device = 15
	pad.set_meta("pad_corrected", true)
	get_viewport().push_input(pad)
	pad.pressed = false
	get_viewport().push_input(pad)
	var key := InputEventKey.new()
	key.keycode = KEY_LEFT
	key.pressed = true
	get_viewport().push_input(key)
	key.echo = true
	get_viewport().push_input(key)
	assert_eq(title.requested_steps, [1, -1])
	assert_eq(get_viewport().gui_get_focus_owner(), row)
	title.free()


func test_screen_mode_row_stick_motion_changes_once_until_returned_to_center() -> void:
	var title := TitleInputProbe.new()
	add_child(title)
	var row := title.find_child("ScreenModeSelector", true, false) as Control
	row.grab_focus()
	title.begin_edit(row)
	for value in [0.8, 0.9, 1.0, 0.0, -0.8, -1.0, 0.0, 0.8]:
		get_viewport().push_input(_trigger(JOY_AXIS_LEFT_X, value))
	assert_eq(title.requested_steps, [1, -1, 1])
	assert_eq(get_viewport().gui_get_focus_owner(), row)
	title.free()


func _pad_button(button: JoyButton) -> InputEventJoypadButton:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = true
	return event


func test_race_select_offers_every_supported_distance_and_remembers_the_choice() -> void:
	var screen := RaceSelectScene.instantiate()
	add_child(screen)
	var buttons: Array = screen.get("_distance_buttons")
	var distances := RaceSession.supported_distances_m()
	assert_eq(buttons.size(), distances.size())
	for index in buttons.size():
		assert_eq(buttons[index].button_pressed, is_equal_approx(float(distances[index]), RaceSession.selected_distance_m()))
	(buttons[0] as Button).button_pressed = true
	assert_eq(RaceSession.selected_distance_m(), float(distances[0]))
	screen.free()


func test_title_button_can_be_pressed_with_the_gamepad_accept_button() -> void:
	var title := MenuScene.instantiate()
	add_child(title)
	var button: Button = title.find_child("FreeRaceButton", true, false)
	assert_eq(get_viewport().gui_get_focus_owner(), button)
	# 場面の切り替えは起こさず、ボタンが押されたことだけ確かめる。
	button.pressed.disconnect(title.register)
	watch_signals(button)
	title._unhandled_input(_pad_button(JOY_BUTTON_A))
	assert_signal_emitted(button, "pressed")
	title.free()


func _action(action: String) -> InputEventAction:
	var event := InputEventAction.new()
	event.action = action
	event.pressed = true
	return event


func test_race_select_starts_with_every_slot_empty_and_the_race_button_disabled() -> void:
	var screen := RaceSelectScene.instantiate()
	add_child(screen)
	var slots: Array = screen.get("_slots")
	assert_eq(slots.size(), RaceSession.SLOT_COUNT)
	for slot: Control in slots:
		assert_eq(slot.call("shown_text"), PururinSlot.EMPTY_TEXT)
	assert_true((screen.get_node("Panel/Content").find_child("RaceButton", true, false) as Button).disabled)
	assert_eq((screen.get("_hint_label") as Label).text, RaceSelect.START_PROBLEM_TEXT["no_player"])
	var focused := get_viewport().gui_get_focus_owner() as Button
	assert_true((screen.get("_distance_buttons") as Array).has(focused), "タイトルから来たときは、距離の段から")
	assert_true(focused.button_pressed, "今選ばれている距離のボタン")
	screen.free()


func test_left_and_right_on_a_slot_change_its_pururin_and_the_detail_follows() -> void:
	var screen := RaceSelectScene.instantiate()
	add_child(screen)
	var ids := RaceSession.roster_ids()
	var slots: Array = screen.get("_slots")
	var detail: Control = screen.get("_detail")
	var user_slot: Control = slots[RaceSession.user_slot()]
	user_slot.grab_focus()
	user_slot._gui_input(_action("ui_right"))
	assert_eq(RaceSession.selected_player_pururin_id(), ids[0])
	assert_eq(detail.call("shown_pururin_id"), ids[0])
	assert_true(str(user_slot.call("shown_text")).begins_with(str(PururinRosterConfig.pururin_by_id(ids[0])["display_name"])))
	assert_eq((screen.get("_hint_label") as Label).text, RaceSelect.START_PROBLEM_TEXT["no_opponent"])
	var first_opponent: Control = slots[1]
	first_opponent.grab_focus()
	assert_eq(detail.call("shown_pururin_id"), "", "空のスロットへ移ると、詳細は未選択")
	first_opponent._gui_input(_action("ui_left"))
	assert_eq(RaceSession.slot_pururin_id(1), ids[ids.size() - 1], "未選択の前は、一覧の最後")
	assert_false((screen.get("_race_button") as Button).disabled)
	assert_eq((screen.get("_hint_label") as Label).text, "")
	first_opponent._gui_input(_action("ui_right"))
	assert_eq(RaceSession.slot_pururin_id(1), RaceSession.EMPTY)
	assert_true((screen.get("_race_button") as Button).disabled)
	screen.free()


func test_a_pururin_used_elsewhere_is_only_shown_as_taken_and_leaving_resets_the_slot() -> void:
	var ids := RaceSession.roster_ids()
	RaceSession.set_slot(RaceSession.user_slot(), ids[0])
	var screen := RaceSelectScene.instantiate()
	add_child(screen)
	var slots: Array = screen.get("_slots")
	var detail: Control = screen.get("_detail")
	var opponent: Control = slots[1]
	opponent.grab_focus()
	# 未選択の次は一覧の1番目。ユーザーが使っているので、「選択済み」として見せるだけ。
	opponent._gui_input(_action("ui_right"))
	assert_true(opponent.call("is_taken"))
	assert_eq(opponent.call("pururin_id"), ids[0])
	assert_eq(RaceSession.slot_pururin_id(1), RaceSession.EMPTY, "中身は空のまま")
	assert_eq(RaceSession.selected_player_pururin_id(), ids[0], "先に使っているスロットは、そのまま")
	assert_true(detail.call("is_showing_taken"))
	assert_eq(detail.call("shown_pururin_id"), ids[0])
	# そのまま別のスロットへ移ると、未選択に戻る。
	slots[2].grab_focus()
	assert_false(opponent.call("is_taken"))
	assert_eq(opponent.call("shown_text"), PururinSlot.EMPTY_TEXT)
	assert_false(detail.call("is_showing_taken"))
	# もう1つ右へ進めば、空いている2番目の個体で決まる。
	opponent.grab_focus()
	opponent._gui_input(_action("ui_right"))
	opponent._gui_input(_action("ui_right"))
	assert_false(opponent.call("is_taken"))
	assert_eq(RaceSession.slot_pururin_id(1), ids[1])
	screen.free()


func test_y_takes_the_shown_pururin_from_the_slot_that_held_it() -> void:
	var ids := RaceSession.roster_ids()
	RaceSession.set_slot(RaceSession.user_slot(), ids[0])
	RaceSession.set_slot(3, ids[1])
	var screen := RaceSelectScene.instantiate()
	add_child(screen)
	var slots: Array = screen.get("_slots")
	var opponent: Control = slots[1]
	opponent.grab_focus()
	opponent._gui_input(_action("ui_right"))
	opponent._gui_input(_action("ui_right"))
	assert_true(opponent.call("is_taken"), "4枠が使っている2番目の個体")
	opponent._gui_input(_pad_button(JOY_BUTTON_Y))
	assert_eq(RaceSession.slot_pururin_id(1), ids[1])
	assert_eq(RaceSession.slot_pururin_id(3), RaceSession.EMPTY)
	assert_false(opponent.call("is_taken"))
	assert_eq(slots[3].call("shown_text"), PururinSlot.EMPTY_TEXT)
	# 右側の「強制選択」ボタンでも奪える（ユーザーから奪うと、レースは始められなくなる）。
	opponent._gui_input(_action("ui_left"))
	assert_true(opponent.call("is_taken"), "ユーザーが使っている1番目の個体")
	(screen.get("_detail").find_child("ForceButton", true, false) as Button).pressed.emit()
	assert_eq(RaceSession.slot_pururin_id(1), ids[0])
	assert_eq(RaceSession.selected_player_pururin_id(), RaceSession.EMPTY)
	assert_true((screen.get("_race_button") as Button).disabled)
	screen.free()


func test_race_select_keeps_the_previous_choices_when_reopened() -> void:
	var ids := RaceSession.roster_ids()
	RaceSession.set_slot(RaceSession.user_slot(), ids[1])
	RaceSession.set_slot(4, ids[6])
	var screen := RaceSelectScene.instantiate()
	add_child(screen)
	var slots: Array = screen.get("_slots")
	assert_eq(slots[RaceSession.user_slot()].call("pururin_id"), ids[1])
	assert_eq(slots[4].call("pururin_id"), ids[6])
	assert_true((screen.get("_distance_buttons") as Array).has(get_viewport().gui_get_focus_owner()), "タイトルから来たときは、選び終わっていても、距離の段から")
	screen.free()
	# レースから戻ったときは、レース開始ボタンから。印は1回で消える。
	RaceSession.mark_returning_from_race()
	var returned := RaceSelectScene.instantiate()
	add_child(returned)
	assert_eq(get_viewport().gui_get_focus_owner(), returned.get("_race_button"))
	assert_false(RaceSession.take_returning_from_race())
	returned.free()


func test_moving_onto_a_distance_button_selects_it_and_up_from_the_user_slot_returns_to_it() -> void:
	var screen := RaceSelectScene.instantiate()
	add_child(screen)
	var distances := RaceSession.supported_distances_m()
	var distance_buttons: Array = screen.get("_distance_buttons")
	var last: Button = distance_buttons[distances.size() - 1]
	last.grab_focus()
	assert_eq(RaceSession.selected_distance_m(), float(distances[distances.size() - 1]))
	var user_slot: Control = (screen.get("_slots") as Array)[RaceSession.user_slot()]
	assert_eq(user_slot.get_node(user_slot.focus_neighbor_top), last)
	for button: Button in distance_buttons:
		assert_eq(button.get_node(button.focus_neighbor_bottom), user_slot)
	screen.free()


func test_detail_preview_uses_attribute_adjusted_pre_race_stats() -> void:
	var preview := PururinDetail.preview_for("cpu-1")
	assert_eq(preview["id"], "cpu-1")
	assert_eq(preview["display_name"], "アカネ")
	assert_eq(preview["attribute"], "火")
	assert_eq(preview["running_style"], "逃げ")
	# 期待値は、一覧の配分と属性から作る（配分を変えても壊れないように）。
	var pururin := PururinRosterConfig.pururin_by_id("cpu-1")
	var expected := PururinStatsMath.pre_race_stats(str(pururin["attribute"]), pururin["allocation"])
	for stat_id: String in ["acceleration", "cardio", "top_speed"]:
		assert_eq(preview["pre_race_stats"][stat_id], expected[stat_id], stat_id)
	assert_eq(PururinDetail.preview_for("unknown"), {})


func test_stat_bars_have_one_step_per_point_up_to_the_pre_race_maximum() -> void:
	var config := PururinStatsConfig.values()
	var maximum := int(config["attribute_stat_max"])
	assert_eq(PururinDetail.bar_segment_count(), maximum)
	assert_eq(PururinDetail.bar_filled_segments(maximum), maximum)
	assert_eq(PururinDetail.bar_filled_segments(5), 5)
	assert_eq(PururinDetail.bar_filled_segments(0), 0)
	for stat_id: String in config["stat_ids"]:
		assert_true(PururinDetail.STAT_LABELS.has(stat_id), stat_id)


func test_detail_preview_carries_the_attribute_and_style_for_their_marks() -> void:
	var config := PururinStatsConfig.values()
	for identifier in RaceSession.roster_ids():
		var preview := PururinDetail.preview_for(identifier)
		assert_true(config["attributes"].has(preview["attribute_id"]))
		assert_true(config["running_styles"].has(preview["style_id"]))
		assert_true(preview["attribute_color"] is Color)


func test_l1_and_r1_move_the_distance_one_step_and_stop_at_the_ends() -> void:
	var screen := RaceSelectScene.instantiate()
	add_child(screen)
	var distances := RaceSession.supported_distances_m()
	var start := distances.find(RaceSession.selected_distance_m())
	screen._unhandled_input(_pad_button(JOY_BUTTON_RIGHT_SHOULDER))
	assert_eq(RaceSession.selected_distance_m(), float(distances[start + 1]))
	screen._unhandled_input(_pad_button(JOY_BUTTON_LEFT_SHOULDER))
	assert_eq(RaceSession.selected_distance_m(), float(distances[start]))
	for _step in distances.size() + 2:
		screen._unhandled_input(_pad_button(JOY_BUTTON_LEFT_SHOULDER))
	assert_eq(RaceSession.selected_distance_m(), float(distances[0]), "左の端で止まる")
	for _step in distances.size() + 2:
		screen._unhandled_input(_pad_button(JOY_BUTTON_RIGHT_SHOULDER))
	assert_eq(RaceSession.selected_distance_m(), float(distances[distances.size() - 1]), "右の端で止まる")
	# 画面のボタンでも同じ。マークは L1 と R1。
	var previous: Button = screen.find_child("DistancePrev", true, false)
	var next: Button = screen.find_child("DistanceNext", true, false)
	assert_eq(previous.get_node("ButtonMark").get("kind"), "L1")
	assert_eq(next.get_node("ButtonMark").get("kind"), "R1")
	previous.pressed.emit()
	assert_eq(RaceSession.selected_distance_m(), float(distances[distances.size() - 2]))
	screen.free()


func _trigger(axis: JoyAxis, value: float) -> InputEventJoypadMotion:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	return event


func test_x_clears_the_focused_slot_and_the_three_buttons_work_on_unlocked_slots() -> void:
	var ids := RaceSession.roster_ids()
	RaceSession.select_full_field(ids[0])
	var screen := RaceSelectScene.instantiate()
	add_child(screen)
	var slots: Array = screen.get("_slots")
	slots[2].grab_focus()
	slots[2]._gui_input(_pad_button(JOY_BUTTON_X))
	assert_eq(RaceSession.slot_pururin_id(2), RaceSession.EMPTY)
	assert_eq(slots[2].call("shown_text"), PururinSlot.EMPTY_TEXT)
	# 4枠を施錠してから、キャラ選択全解除：施錠中だけ残る（ユーザーも解除される）。
	slots[3].grab_focus()
	slots[3]._gui_input(_pad_button(JOY_BUTTON_BACK))
	assert_true(RaceSession.is_locked(3))
	assert_true(slots[3].call("is_locked"))
	var kept := RaceSession.slot_pururin_id(3)
	(screen.get("_clear_button") as Button).pressed.emit()
	for slot in RaceSession.SLOT_COUNT:
		assert_eq(slots[slot].call("pururin_id"), kept if slot == 3 else "")
	# キャラ選択ランダム：施錠中は変わらず、ほかは全部埋まる。
	(screen.get("_random_button") as Button).pressed.emit()
	assert_eq(RaceSession.slot_pururin_id(3), kept)
	for slot in RaceSession.SLOT_COUNT:
		assert_ne(slots[slot].call("shown_text"), PururinSlot.EMPTY_TEXT)
	assert_false((screen.get("_race_button") as Button).disabled)
	# 枠順ランダム：ユーザーの札は、ユーザーのスロットがある枠に付く。
	(screen.get("_order_button") as Button).pressed.emit()
	for slot in RaceSession.SLOT_COUNT:
		assert_eq(slots[slot].call("is_user"), RaceSession.is_user_slot(slot))
		assert_eq(slots[slot].call("is_locked"), RaceSession.is_locked(slot))
		assert_eq(slots[slot].call("pururin_id"), RaceSession.slot_pururin_id(slot))
	screen.free()


func test_a_locked_slot_ignores_left_right_and_x_and_cannot_be_robbed() -> void:
	var ids := RaceSession.roster_ids()
	RaceSession.set_slot(0, ids[0])
	var screen := RaceSelectScene.instantiate()
	add_child(screen)
	var slots: Array = screen.get("_slots")
	slots[0].grab_focus()
	slots[0]._gui_input(_pad_button(JOY_BUTTON_BACK))
	slots[0]._gui_input(_action("ui_right"))
	slots[0]._gui_input(_pad_button(JOY_BUTTON_X))
	assert_eq(RaceSession.slot_pururin_id(0), ids[0])
	# 別のスロットで同じ個体を出すと「選択済み」。施錠中なので、Yでも、ボタンでも奪えない。
	slots[1].grab_focus()
	slots[1]._gui_input(_action("ui_right"))
	assert_true(slots[1].call("is_taken"))
	var force_button: Button = screen.get("_detail").find_child("ForceButton", true, false)
	assert_true(force_button.disabled)
	assert_eq(force_button.text, PururinDetail.FORCE_LOCKED_TEXT)
	slots[1]._gui_input(_pad_button(JOY_BUTTON_Y))
	assert_eq(RaceSession.slot_pururin_id(0), ids[0])
	assert_eq(RaceSession.slot_pururin_id(1), RaceSession.EMPTY)
	screen.free()


func test_l2_and_r2_move_the_focused_slot_between_gates_and_focus_follows() -> void:
	var ids := RaceSession.roster_ids()
	RaceSession.set_slot(0, ids[0])
	RaceSession.set_slot(1, ids[1])
	var screen := RaceSelectScene.instantiate()
	add_child(screen)
	var slots: Array = screen.get("_slots")
	slots[0].grab_focus()
	# R2 を引いた瞬間に、下の枠へ。引いたままでは、もう動かない。
	slots[0]._gui_input(_trigger(JOY_AXIS_TRIGGER_RIGHT, 1.0))
	assert_eq(RaceSession.user_slot(), 1)
	assert_eq(get_viewport().gui_get_focus_owner(), slots[1], "選択の枠は、動かしたスロットに付いていく")
	slots[1]._gui_input(_trigger(JOY_AXIS_TRIGGER_RIGHT, 1.0))
	assert_eq(RaceSession.user_slot(), 1)
	slots[1]._gui_input(_trigger(JOY_AXIS_TRIGGER_RIGHT, 0.0))
	assert_true(slots[1].call("is_user"))
	assert_false(slots[0].call("is_user"))
	assert_eq(slots[0].call("pururin_id"), ids[1])
	assert_eq(slots[1].call("pururin_id"), ids[0])
	# L2 で上の枠へ戻る。1枠では、それ以上動かない。
	slots[1]._gui_input(_trigger(JOY_AXIS_TRIGGER_LEFT, 1.0))
	slots[0]._gui_input(_trigger(JOY_AXIS_TRIGGER_LEFT, 0.0))
	assert_eq(RaceSession.user_slot(), 0)
	slots[0]._gui_input(_trigger(JOY_AXIS_TRIGGER_LEFT, 1.0))
	slots[0]._gui_input(_trigger(JOY_AXIS_TRIGGER_LEFT, 0.0))
	assert_eq(RaceSession.user_slot(), 0)
	assert_eq(get_viewport().gui_get_focus_owner(), slots[0])
	screen.free()


func test_buttons_with_a_fixed_gamepad_button_show_its_mark() -> void:
	var screen := RaceSelectScene.instantiate()
	add_child(screen)
	assert_eq((screen.get("_back_button") as Button).get_node("ButtonMark").get("kind"), "B")
	assert_eq((screen.get("_race_button") as Button).get_node("ButtonMark").get("kind"), "START")
	assert_eq((screen.get("_detail").find_child("ForceButton", true, false) as Button).get_node("ButtonMark").get("kind"), "Y")
	var kinds := []
	for row_name in ["ButtonNote1", "ButtonNote2"]:
		for mark in screen.find_child(row_name, true, false).find_children("*", "Control", true, false):
			if mark.get("kind") != null and str(mark.get("kind")) != "":
				kinds.append(str(mark.get("kind")))
	assert_eq(kinds, ["Y", "A", "X", "SELECT", "L2", "R2"])
	screen.free()


func test_moving_a_slot_that_only_shows_a_taken_pururin_resets_it_to_empty() -> void:
	var ids := RaceSession.roster_ids()
	RaceSession.set_slot(0, ids[0])
	var screen := RaceSelectScene.instantiate()
	add_child(screen)
	var slots: Array = screen.get("_slots")
	slots[1].grab_focus()
	slots[1]._gui_input(_action("ui_right"))
	assert_true(slots[1].call("is_taken"))
	slots[1]._gui_input(_trigger(JOY_AXIS_TRIGGER_RIGHT, 1.0))
	slots[2]._gui_input(_trigger(JOY_AXIS_TRIGGER_RIGHT, 0.0))
	assert_eq(get_viewport().gui_get_focus_owner(), slots[2])
	for slot in [1, 2]:
		assert_false(slots[slot].call("is_taken"))
		assert_eq(slots[slot].call("shown_text"), PururinSlot.EMPTY_TEXT)
	assert_false(screen.get("_detail").call("is_showing_taken"))
	assert_eq(RaceSession.slot_pururin_id(0), ids[0])
	screen.free()


func test_force_button_and_its_mark_are_dimmed_when_the_holder_is_locked() -> void:
	var ids := RaceSession.roster_ids()
	RaceSession.set_slot(0, ids[0])
	RaceSession.toggle_lock(0)
	var screen := RaceSelectScene.instantiate()
	add_child(screen)
	var slots: Array = screen.get("_slots")
	slots[1].grab_focus()
	slots[1]._gui_input(_action("ui_right"))
	var force_button: Button = screen.get("_detail").find_child("ForceButton", true, false)
	var mark: Control = force_button.get_node("ButtonMark")
	assert_true(force_button.disabled)
	assert_lt(mark.modulate.a, 1.0)
	# 施錠していない個体なら、ふつうの明るさ。
	RaceSession.toggle_lock(0)
	slots[1]._gui_input(_action("ui_left"))
	slots[1]._gui_input(_action("ui_right"))
	assert_false(force_button.disabled)
	assert_eq(mark.modulate, Color.WHITE)
	screen.free()


func test_l1_r1_carry_the_focus_frame_along_when_the_distance_row_is_focused() -> void:
	var screen := RaceSelectScene.instantiate()
	add_child(screen)
	var distances := RaceSession.supported_distances_m()
	var buttons: Array = screen.get("_distance_buttons")
	var last := distances.size() - 1
	(buttons[last] as Button).grab_focus()
	screen._unhandled_input(_pad_button(JOY_BUTTON_LEFT_SHOULDER))
	screen._unhandled_input(_pad_button(JOY_BUTTON_LEFT_SHOULDER))
	assert_eq(RaceSession.selected_distance_m(), float(distances[last - 2]))
	assert_eq(get_viewport().gui_get_focus_owner(), buttons[last - 2], "選択の枠も、選ばれている距離に付いていく")
	# 距離の段を選んでいないときは、選択の枠はそのまま。上の段へ移るときの行き先だけが変わる。
	var slots: Array = screen.get("_slots")
	slots[0].grab_focus()
	screen._unhandled_input(_pad_button(JOY_BUTTON_RIGHT_SHOULDER))
	assert_eq(RaceSession.selected_distance_m(), float(distances[last - 1]))
	assert_eq(get_viewport().gui_get_focus_owner(), slots[0])
	assert_eq(slots[0].get_node(slots[0].focus_neighbor_top), buttons[last - 1])
	screen.free()


func test_every_focusable_part_has_explicit_neighbours_so_left_and_right_never_jump_rows() -> void:
	var screen := RaceSelectScene.instantiate()
	add_child(screen)
	var buttons: Array = screen.get("_distance_buttons")
	for index in buttons.size():
		var button: Button = buttons[index]
		assert_eq(button.get_node(button.focus_neighbor_left), buttons[maxi(index - 1, 0)])
		assert_eq(button.get_node(button.focus_neighbor_right), buttons[mini(index + 1, buttons.size() - 1)])
	var slots: Array = screen.get("_slots")
	for index in slots.size():
		var slot: Control = slots[index]
		assert_eq(slot.get_node(slot.focus_neighbor_left), slot)
		assert_eq(slot.get_node(slot.focus_neighbor_right), slot)
		if index > 0:
			assert_eq(slot.get_node(slot.focus_neighbor_top), slots[index - 1])
		if index < slots.size() - 1:
			assert_eq(slot.get_node(slot.focus_neighbor_bottom), slots[index + 1])
	var back: Button = screen.get("_back_button")
	var race: Button = screen.get("_race_button")
	assert_eq(back.get_node(back.focus_neighbor_right), race)
	assert_eq(race.get_node(race.focus_neighbor_left), back)
	# 行き先が決まっていない向きが、1つも無いこと。
	for node: Control in buttons + slots + [back, race, screen.get("_order_button"), screen.get("_random_button"), screen.get("_clear_button")]:
		for path: NodePath in [node.focus_neighbor_left, node.focus_neighbor_right, node.focus_neighbor_top, node.focus_neighbor_bottom]:
			assert_false(path.is_empty(), str(node.name))
	screen.free()


func test_accepting_a_slot_opens_the_picker_with_the_cursor_on_its_pururin() -> void:
	var ids := RaceSession.roster_ids()
	RaceSession.set_slot(0, ids[2])
	var screen := RaceSelectScene.instantiate()
	add_child(screen)
	var slots: Array = screen.get("_slots")
	var picker: Control = screen.get("_picker")
	assert_false(picker.call("is_open"))
	slots[0].grab_focus()
	slots[0]._gui_input(_pad_button(JOY_BUTTON_A))
	assert_true(picker.call("is_open"))
	assert_eq(picker.call("slot"), 0)
	var tiles: Array = picker.call("tiles")
	assert_eq(tiles.size(), ids.size() + 1, "未選択のタイルと、全部の個体")
	assert_eq(tiles[0].call("pururin_id"), RaceSession.EMPTY)
	assert_eq((picker.find_child("Grid", true, false) as GridContainer).columns, PururinPicker.COLUMNS)
	assert_eq(PururinPicker.COLUMNS, 3)
	var focused := get_viewport().gui_get_focus_owner()
	assert_eq(focused.call("pururin_id"), ids[2], "カーソルは、今入っているキャラ")
	assert_eq(focused.call("state"), PururinTile.State.CURRENT)
	# 空のスロットで開くと、カーソルは「未選択」。
	screen._unhandled_input(_pad_button(JOY_BUTTON_B))
	assert_false(picker.call("is_open"))
	assert_eq(get_viewport().gui_get_focus_owner(), slots[0], "閉じると、元のスロットに戻る")
	slots[1].grab_focus()
	slots[1]._gui_input(_action("ui_accept"))
	assert_true(picker.call("is_open"))
	assert_eq(get_viewport().gui_get_focus_owner().call("pururin_id"), RaceSession.EMPTY)
	screen.free()


func test_picker_puts_a_free_pururin_into_the_slot_and_the_detail_follows_the_cursor() -> void:
	var ids := RaceSession.roster_ids()
	var screen := RaceSelectScene.instantiate()
	add_child(screen)
	var slots: Array = screen.get("_slots")
	var picker: Control = screen.get("_picker")
	var detail: Control = screen.get("_detail")
	slots[3].grab_focus()
	slots[3]._gui_input(_pad_button(JOY_BUTTON_A))
	var tile: Button = picker.call("tile_for", ids[5])
	tile.grab_focus()
	assert_eq(detail.call("shown_pururin_id"), ids[5], "カーソルのキャラが、右側に出る")
	screen._unhandled_input(_pad_button(JOY_BUTTON_A))
	assert_eq(RaceSession.slot_pururin_id(3), ids[5])
	assert_false(picker.call("is_open"))
	assert_eq(slots[3].call("pururin_id"), ids[5])
	assert_eq(get_viewport().gui_get_focus_owner(), slots[3])
	# 「未選択」のタイルを決定すると、スロットが空になる。
	slots[3]._gui_input(_pad_button(JOY_BUTTON_A))
	(picker.call("tile_for", RaceSession.EMPTY) as Button).grab_focus()
	screen._unhandled_input(_pad_button(JOY_BUTTON_A))
	assert_eq(RaceSession.slot_pururin_id(3), RaceSession.EMPTY)
	screen.free()


func test_picker_marks_taken_and_locked_pururin_and_only_y_takes_an_unlocked_one() -> void:
	var ids := RaceSession.roster_ids()
	RaceSession.set_slot(0, ids[0])
	RaceSession.set_slot(1, ids[1])
	RaceSession.toggle_lock(1)
	var screen := RaceSelectScene.instantiate()
	add_child(screen)
	var slots: Array = screen.get("_slots")
	var picker: Control = screen.get("_picker")
	var detail: Control = screen.get("_detail")
	slots[4].grab_focus()
	slots[4]._gui_input(_pad_button(JOY_BUTTON_A))
	var taken: Button = picker.call("tile_for", ids[0])
	var locked: Button = picker.call("tile_for", ids[1])
	var free: Button = picker.call("tile_for", ids[2])
	assert_eq(taken.call("state"), PururinTile.State.TAKEN)
	assert_eq(taken.call("holder_slot"), 0)
	assert_eq(locked.call("state"), PururinTile.State.LOCKED)
	assert_eq(locked.call("holder_slot"), 1)
	assert_eq(free.call("state"), PururinTile.State.FREE)
	# 施錠済み：決定も強制選択も効かない。右側のボタンは「施錠中」。
	locked.grab_focus()
	assert_true(detail.call("is_showing_taken"))
	assert_true((detail.find_child("ForceButton", true, false) as Button).disabled)
	screen._unhandled_input(_pad_button(JOY_BUTTON_A))
	locked._gui_input(_pad_button(JOY_BUTTON_Y))
	assert_true(picker.call("is_open"))
	assert_eq(RaceSession.slot_pururin_id(1), ids[1])
	assert_eq(RaceSession.slot_pururin_id(4), RaceSession.EMPTY)
	# 選択済み：決定は効かない。Yで奪って閉じる。
	taken.grab_focus()
	assert_false((detail.find_child("ForceButton", true, false) as Button).disabled)
	screen._unhandled_input(_pad_button(JOY_BUTTON_A))
	assert_true(picker.call("is_open"))
	assert_eq(RaceSession.slot_pururin_id(4), RaceSession.EMPTY)
	taken._gui_input(_pad_button(JOY_BUTTON_Y))
	assert_false(picker.call("is_open"))
	assert_eq(RaceSession.slot_pururin_id(4), ids[0])
	assert_eq(RaceSession.slot_pururin_id(0), RaceSession.EMPTY)
	screen.free()


func test_a_locked_slot_does_not_open_the_picker_and_the_open_picker_blocks_the_screen_behind() -> void:
	var ids := RaceSession.roster_ids()
	RaceSession.set_slot(0, ids[0])
	RaceSession.set_slot(1, ids[1])
	RaceSession.toggle_lock(0)
	var screen := RaceSelectScene.instantiate()
	add_child(screen)
	var slots: Array = screen.get("_slots")
	var picker: Control = screen.get("_picker")
	slots[0].grab_focus()
	slots[0]._gui_input(_pad_button(JOY_BUTTON_A))
	assert_false(picker.call("is_open"), "施錠中のスロットでは開かない")
	slots[1].grab_focus()
	slots[1]._gui_input(_pad_button(JOY_BUTTON_A))
	assert_true(picker.call("is_open"))
	# 窓が開いている間は、STARTでも L1・R1 でも、後ろは動かない。
	var distance := RaceSession.selected_distance_m()
	screen._unhandled_input(_pad_button(JOY_BUTTON_START))
	screen._unhandled_input(_pad_button(JOY_BUTTON_RIGHT_SHOULDER))
	assert_true(picker.call("is_open"))
	assert_eq(RaceSession.selected_distance_m(), distance)
	assert_true((screen.get("_picker_cover") as Control).visible)
	screen._unhandled_input(_pad_button(JOY_BUTTON_B))
	assert_false((screen.get("_picker_cover") as Control).visible)
	screen.free()


func test_picker_tiles_keep_the_cursor_inside_the_window() -> void:
	var screen := RaceSelectScene.instantiate()
	add_child(screen)
	var slots: Array = screen.get("_slots")
	var picker: Control = screen.get("_picker")
	slots[0].grab_focus()
	slots[0]._gui_input(_pad_button(JOY_BUTTON_A))
	var tiles: Array = picker.call("tiles")
	for index in tiles.size():
		var tile: Button = tiles[index]
		for path: NodePath in [tile.focus_neighbor_left, tile.focus_neighbor_right, tile.focus_neighbor_top, tile.focus_neighbor_bottom]:
			assert_true(tiles.has(tile.get_node(path)), "行き先は、必ず窓の中のタイル")
		var last_row := (tiles.size() - 1) / PururinPicker.COLUMNS
		if index + PururinPicker.COLUMNS < tiles.size():
			assert_eq(tile.get_node(tile.focus_neighbor_bottom), tiles[index + PururinPicker.COLUMNS])
		elif index / PururinPicker.COLUMNS < last_row:
			# 真下が空いていても、下の段があれば、その段の最後のタイルへ（下の段を見逃さないように）。
			assert_eq(tile.get_node(tile.focus_neighbor_bottom), tiles[tiles.size() - 1])
		else:
			assert_eq(tile.get_node(tile.focus_neighbor_bottom), tile)
	screen.free()


func test_a_nine_character_name_is_never_cut_on_the_race_select_screen() -> void:
	var ids := RaceSession.roster_ids()
	var pururin := PururinRosterConfig.pururin_by_id(ids[0])
	var original := str(pururin["display_name"])
	var nine := "ア".repeat(9)
	pururin["display_name"] = nine
	RaceSession.set_slot(0, ids[0])
	var screen := RaceSelectScene.instantiate()
	add_child(screen)
	await wait_process_frames(2)
	var slots: Array = screen.get("_slots")
	# スロット：そのままの大きさで入る。
	var in_slot: Dictionary = slots[0].call("fitted_name")
	assert_eq(in_slot["text"], nine)
	assert_eq(in_slot["x_scale"], 1.0)
	# 右側の詳細：そのままの大きさで入る。
	slots[0].grab_focus()
	var in_detail: Dictionary = screen.get("_detail").find_child("NameLabel", true, false).call("fitted")
	assert_eq(in_detail["text"], nine)
	assert_eq(in_detail["x_scale"], 1.0)
	# 一覧の窓のタイル：縮むが、削られない。
	slots[1].grab_focus()
	slots[1]._gui_input(_pad_button(JOY_BUTTON_A))
	await wait_process_frames(2)
	var in_tile: Dictionary = (screen.get("_picker").call("tile_for", ids[0]) as Button).call("fitted_name")
	assert_eq(in_tile["text"], nine)
	screen.free()
	pururin["display_name"] = original


func test_every_running_style_name_fits_in_the_detail_panel_at_full_size() -> void:
	var styles: Dictionary = PururinStatsConfig.values()["running_styles"]
	var screen := RaceSelectScene.instantiate()
	add_child(screen)
	var seen := {}
	for id: String in RaceSession.roster_ids():
		screen.get("_detail").call("show_pururin", id)
		await wait_process_frames(2)
		var style_id := str(PururinRosterConfig.pururin_by_id(id)["running_style"])
		var label: Control = screen.get("_detail").find_child("StyleLabel", true, false)
		var fitted: Dictionary = label.call("fitted")
		# 切らない。縮めもしない。
		assert_eq(fitted["text"], str(styles[style_id]["label"]), id)
		assert_eq(fitted["x_scale"], 1.0, id)
		assert_eq(int(fitted["font_size"]), PururinDetail.INFO_FONT_SIZE, id)
		seen[style_id] = true
	# 個体一覧で、全部の脚質を確かめている。
	for style_id: String in styles:
		assert_true(seen.has(style_id), style_id)
	screen.free()


func test_stat_bars_show_the_attribute_bonus_and_the_steps_that_cannot_be_used() -> void:
	var config := PururinStatsConfig.values()
	var bonus := int(config["attribute_bonus_per_stat"])
	var allocation_max := int(config["allocation_max"])
	var maximum := int(config["attribute_stat_max"])
	assert_gt(maximum, allocation_max)
	# ボーナスのある能力：下から、ボーナスの数だけ属性の色。その上は、配分したぶん。一番上の段まで使える。
	var filled := bonus + 5
	for segment in maximum:
		var kind := PururinDetail.bar_segment_kind(true, filled, segment)
		if segment < bonus:
			assert_eq(kind, "bonus", str(segment))
		elif segment < filled:
			assert_eq(kind, "filled", str(segment))
		else:
			assert_eq(kind, "empty", str(segment))
	# ボーナスの無い能力：配分の上限より上の段は、使えない段。
	for segment in maximum:
		var kind := PururinDetail.bar_segment_kind(false, 4, segment)
		if segment >= allocation_max:
			assert_eq(kind, "locked", str(segment))
		else:
			assert_eq(kind, "filled" if segment < 4 else "empty", str(segment))
	# 水属性は通常バーと近い色なので、ボーナス段だけ濃い青にする。
	var water_color := Color.from_string(str(config["attributes"]["water"]["color"]), Color.WHITE)
	assert_ne(PururinDetail.bonus_bar_color("water", water_color), PururinDetail.COLOR_BAR)
	# 個体の表示用の情報に、その属性のボーナスの能力が入る。
	for id: String in RaceSession.roster_ids():
		var pururin := PururinRosterConfig.pururin_by_id(id)
		assert_eq(PururinDetail.preview_for(id)["bonus_stats"], config["attributes"][str(pururin["attribute"])]["bonus_stats"], id)


func test_title_shows_which_build_is_running() -> void:
	var title := TitleScene.instantiate()
	add_child_autofree(title)
	var version := title.find_child("VersionLabel", true, false) as Label
	assert_not_null(version)
	var BuildInfo := preload("res://scripts/build_info.gd")
	assert_eq(version.text, BuildInfo.label_text())
	# テストは、書き出した版ではないので、日時は無く、「開発中」と出る。書き出した版では、日時が出る。
	assert_eq(BuildInfo.built_at(), "")
	assert_eq(BuildInfo.label_text(), BuildInfo.DEVELOPMENT_TEXT)



func test_modes_restore_the_last_decided_card() -> void:
	var Mode := load("res://scripts/mode_select.gd")
	var before: String = Mode._last_mode
	Mode._last_mode = "OnlineFreeRaceButton"
	var screen: Control = ModeSelectScene.instantiate()
	add_child_autofree(screen)
	assert_eq(get_viewport().gui_get_focus_owner(), screen.find_child("OnlineFreeRaceButton", true, false))
	Mode._last_mode = before


## 通信の返事を手で届け、画面が返事を待つ間の操作を確かめる。
class FreeLobbyClient extends Node:
	signal connected
	signal closed
	signal message_received(data: Dictionary)
	var sent: Array = []
	var open := true
	func is_open() -> bool:
		return open
	func send(type: String, fields: Dictionary = {}) -> bool:
		if not open:
			return false
		sent.append({"t": type, "fields": fields.duplicate(true)})
		return true
	func disconnect_from_server() -> void:
		open = false


class FreeLobbyWaitingProbe extends "res://scripts/online_free_lobby.gd":
	var entered: Array = []
	func _go_to_waiting_venue(offer: Dictionary) -> void:
		entered.append(offer)


func _free_lobby_fixture() -> Dictionary:
	var Session := load("res://scripts/online/online_session.gd")
	var Server := load("res://scripts/online/online_server.gd")
	var Config := load("res://scripts/config/online_config.gd")
	var server: Node = Server.new()
	server.listen_on_ready = false
	add_child_autofree(server)
	server.set_process(false)
	var before := {"client": Session._client, "peer": Session.peer_id, "lobby": Session.free_lobby, "free": Session.free_mode}
	var client := FreeLobbyClient.new()
	add_child_autofree(client)
	client.message_received.connect(Session._remember)
	Session._client = client
	Session.peer_id = 1
	Session.free_lobby = {"peer_id": 1, "rooms": server.free_room_list(), "entries": []}
	var screen: Control = load("res://scenes/online_free_lobby.tscn").instantiate()
	screen.set_script(FreeLobbyWaitingProbe)
	add_child_autofree(screen)
	return {"screen": screen, "client": client, "before": before}


func _finish_free_lobby_fixture(fixture: Dictionary) -> void:
	var Session := load("res://scripts/online/online_session.gd")
	var screen: Control = fixture["screen"]
	screen.free()
	Session.clear_free_wait()
	Session._client = fixture["before"]["client"]
	Session.peer_id = fixture["before"]["peer"]
	Session.free_lobby = fixture["before"]["lobby"]
	Session.free_mode = fixture["before"]["free"]


func test_free_lobby_waits_for_one_answer_and_discards_unrelated_errors() -> void:
	var fixture := _free_lobby_fixture()
	var screen: Control = fixture["screen"]
	var client: FreeLobbyClient = fixture["client"]
	var Config := load("res://scripts/config/online_config.gd")
	var Protocol := load("res://scripts/online/online_protocol.gd")
	var room: Dictionary = Config.free_rooms()[0]
	screen.open_room(str(room["id"]))
	screen.call("_show_offer", {"room_id": room["id"], "name": room["name"], "distance_m": room["distance_m"], "pururin_id": RaceSession.roster_ids()[0], "wait_s": Config.free_answer_wait_s()})
	screen.answer(true)
	screen.answer(false)
	var back := InputEventJoypadButton.new()
	back.button_index = JOY_BUTTON_B
	back.pressed = true
	screen.call("_input", back)
	assert_eq(client.sent.filter(func(message: Dictionary) -> bool: return message["t"] == Protocol.FREE_ANSWER).size(), 1)
	assert_true((screen.get("entered") as Array).is_empty())
	(screen.find_child("RoomsTab", true, false) as Control).grab_focus()
	assert_eq(get_viewport().gui_get_focus_owner(), screen.find_child("OfferPanel", true, false), "回答待ちでも背景へカーソルを出さない")
	client.message_received.emit({"t": Protocol.ERROR, "code": Protocol.ERROR_BAD_MESSAGE})
	assert_true((screen.get("entered") as Array).is_empty())
	client.message_received.emit({"t": Protocol.FREE_ANSWER_RESULT, "room_id": room["id"], "accepted": true})
	client.message_received.emit({"t": Protocol.FREE_ANSWER_RESULT, "room_id": room["id"], "accepted": true})
	assert_eq((screen.get("entered") as Array).size(), 1)
	_finish_free_lobby_fixture(fixture)


func test_free_lobby_modals_restore_focus_and_close_without_running_actions() -> void:
	var fixture := _free_lobby_fixture()
	var screen: Control = fixture["screen"]
	var Config := load("res://scripts/config/online_config.gd")
	var room: Dictionary = Config.free_rooms()[0]
	var calls := [0]
	screen.ask("確認", "はい", Callable(), "いいえ", func() -> void: calls[0] += 1)
	var select := InputEventJoypadButton.new()
	select.button_index = JOY_BUTTON_BACK
	select.pressed = true
	screen.call("_unhandled_input", select)
	assert_false((screen.find_child("ChatOverlay", true, false) as Control).visible)
	(screen.find_child("RoomsTab", true, false) as Control).grab_focus()
	assert_true((screen.find_child("ConfirmDialog", true, false) as Control).is_ancestor_of(get_viewport().gui_get_focus_owner()))
	screen.call("_show_offer", {"room_id": room["id"], "name": room["name"], "distance_m": room["distance_m"], "pururin_id": RaceSession.roster_ids()[0], "wait_s": Config.free_answer_wait_s()})
	assert_eq(calls[0], 0)
	assert_false((screen.find_child("ConfirmDialog", true, false) as Control).visible)
	screen.call("_close_offer")
	screen.open_room(str(room["id"]))
	screen.open_server_dialog()
	(screen.find_child("ServerUrl", true, false) as Control).grab_focus()
	var back := InputEventJoypadButton.new()
	back.button_index = JOY_BUTTON_B
	back.pressed = true
	screen.call("_input", back)
	assert_false((screen.find_child("ServerDialog", true, false) as Control).visible)
	assert_true((screen.find_child("RoomView", true, false) as Control).is_ancestor_of(get_viewport().gui_get_focus_owner()))
	_finish_free_lobby_fixture(fixture)


## サーバーの状態遷移を、ソケットを使わずに確かめる。
class FreeLobbyServer extends "res://scripts/online/online_server.gd":
	var replies: Array = []
	func _send(_peer_id: int, data: Dictionary) -> void:
		replies.append(data)


class FreeRaceRunner extends Node:
	var released: Array = []
	func release_remote_runner(peer: int) -> void:
		released.append(peer)


func _free_server_fixture() -> Dictionary:
	var server := FreeLobbyServer.new()
	server.listen_on_ready = false
	add_child_autofree(server)
	server.set_process(false)
	var Config := load("res://scripts/config/online_config.gd")
	var id := str(Config.free_rooms()[0]["id"])
	var peer := {"socket": WebSocketPeer.new(), "name": "確認", "free": true, "room": 0, "viewing": "", "offer": "", "offer_until_msec": 0, "free_room": 0, "returning": false, "final_room": "", "rest_until_msec": 0,
		"entries": [{"room_id": id, "pururin_id": RaceSession.roster_ids()[0], "hold": false, "since_msec": Time.get_ticks_msec()}]}
	server._peers[1] = peer
	return {"server": server, "peer": peer, "id": id}


func test_free_server_defers_final_calls_and_cancels_accepted_finalists() -> void:
	var fixture := _free_server_fixture()
	var server: FreeLobbyServer = fixture["server"]
	var peer: Dictionary = fixture["peer"]
	var id: String = fixture["id"]
	var Config := load("res://scripts/config/online_config.gd")
	var Protocol := load("res://scripts/online/online_protocol.gd")
	var data: Dictionary = server._free_rooms[id]
	data.merge({"final": {"answer_wait_s": Config.free_answer_wait_s(), "max_players": Protocol.ROOM_CAPACITY}, "start_unix": 0, "accepted": [], "advancers": [], "deferred": [], "call_until_msec": 0, "call_stage": "", "phase": Protocol.FINAL_PHASE_CALLING})
	peer["returning"] = true
	assert_true(server._final_call(id, [1], Protocol.STAGE_SEMI))
	assert_eq(server._final_pending(id), 1)
	assert_eq(str(peer["offer"]), "")
	var deadline := int(data["call_until_msec"])
	server._free_enter(1)
	assert_eq(str(peer["offer"]), id)
	assert_eq(int(peer["offer_until_msec"]), deadline)
	server._free_answer(1, id, true)
	assert_eq(str(server.free_entry_list(1)[0]["state"]), Protocol.FREE_ENTRY_ACCEPTED)
	server._free_answer(1, id, true)
	assert_eq((data["accepted"] as Array).size(), 1, "同じ回答は重ねて受けない")
	server._free_cancel(1, id)
	assert_true((data["accepted"] as Array).is_empty())
	assert_eq(str(peer["final_room"]), "")
	server._update_final(id)
	assert_eq(str(data["phase"]), Protocol.FINAL_PHASE_DONE)


func test_free_server_finishes_when_all_deferred_finalists_miss_the_deadline() -> void:
	var fixture := _free_server_fixture()
	var server: FreeLobbyServer = fixture["server"]
	var peer: Dictionary = fixture["peer"]
	var id: String = fixture["id"]
	var Config := load("res://scripts/config/online_config.gd")
	var Protocol := load("res://scripts/online/online_protocol.gd")
	var data: Dictionary = server._free_rooms[id]
	data.merge({"final": {"answer_wait_s": Config.free_answer_wait_s(), "max_players": Protocol.ROOM_CAPACITY}, "start_unix": 0, "accepted": [], "advancers": [], "deferred": [], "call_until_msec": 0, "call_stage": "", "phase": Protocol.FINAL_PHASE_FINAL_CALLING})
	peer["returning"] = true
	server._final_call(id, [1], Protocol.STAGE_FINAL)
	data["call_until_msec"] = Time.get_ticks_msec() - 1
	server._update_final(id)
	assert_eq(str(data["phase"]), Protocol.FINAL_PHASE_DONE)
	assert_eq(str(peer["final_room"]), "")
	assert_true((peer["entries"] as Array).is_empty())
	assert_true(server.replies.any(func(data: Dictionary) -> bool: return data["t"] == Protocol.FREE_NOTICE))


func test_free_server_enter_releases_a_race_that_started_before_cancel() -> void:
	var fixture := _free_server_fixture()
	var server: FreeLobbyServer = fixture["server"]
	var peer: Dictionary = fixture["peer"]
	var id: String = fixture["id"]
	var runner := FreeRaceRunner.new()
	add_child_autofree(runner)
	var room := server._free_make_race(id)
	server._rooms[room]["race"] = runner
	server._rooms[room]["order"] = [1]
	peer["free_room"] = room
	server._free_cancel(1, id)
	server._free_enter(1)
	assert_eq(runner.released, [1])
	assert_false((server._rooms[room]["order"] as Array).has(1))
	assert_eq(int(peer["free_room"]), 0)
	assert_false(bool(peer["returning"]))
	# テスト用の走者の片づけは、テスト側で行う。
	server._rooms[room]["race"] = null


func test_free_server_rejects_expired_answers_and_reports_the_locked_room() -> void:
	var fixture := _free_server_fixture()
	var server: FreeLobbyServer = fixture["server"]
	var peer: Dictionary = fixture["peer"]
	var id: String = fixture["id"]
	var Protocol := load("res://scripts/online/online_protocol.gd")
	peer["offer"] = id
	peer["offer_until_msec"] = Time.get_ticks_msec() - 1
	server._free_answer(1, id, true)
	assert_eq(str(server.replies.back()["t"]), Protocol.FREE_ANSWER_RESULT)
	assert_false(bool(server.replies.back()["accepted"]))
	assert_eq(int(peer["free_room"]), 0)
	var original := str(peer["entries"][0]["pururin_id"])
	server._free_entry(1, id, {"pururin_id": RaceSession.roster_ids()[1], "uid": "a".repeat(32), "secret": "b".repeat(64)})
	assert_eq(str(server.replies.back()["code"]), Protocol.ERROR_PICK_LOCKED)
	assert_eq(str(server.replies.back()["room_id"]), id)
	assert_eq(str(peer["entries"][0]["pururin_id"]), original)
