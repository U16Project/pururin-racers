extends Node3D

const ReplayTape := preload("res://scripts/replay/replay_tape.gd")
const ReplayConfig := preload("res://scripts/replay/replay_config.gd")
const ReplayCelebration := preload("res://scripts/replay/replay_celebration.gd")
const ReplayPanel := preload("res://scripts/replay/replay_panel.gd")
const GoalVisual := preload("res://scripts/presentation/goal_visual.gd")
const CourseMarkers := preload("res://scripts/presentation/course_markers.gd")
const RaceVenue := preload("res://scripts/presentation/race_venue.gd")
const StartGate := preload("res://scripts/presentation/start_gate.gd")
const FinishCelebration := preload("res://scripts/presentation/finish_celebration.gd")
const DraftHudFormatter := preload("res://scripts/presentation/draft_hud_formatter.gd")
const CourseBuilder := preload("res://scripts/course_builder.gd")
const RaceSession := preload("res://scripts/race_session.gd")
const RaceTelemetryRecorder := preload("res://scripts/race_telemetry_recorder.gd")
## ローカル簡易レースの進行・UI・8プル生成。


const LocalRaceMath := preload("res://scripts/local_race_math.gd")
const RaceHud := preload("res://scripts/presentation/race_hud.gd")
const RaceControlPanelScene := preload("res://scenes/hud/race_control_panel.tscn")
const FpsLabel := preload("res://scripts/debug/fps_label.gd")
const FirstDrawWarmup := preload("res://scripts/presentation/first_draw_warmup.gd")
## 表情の部品を先に作る処理に、1コマで使ってよい時間（ミリ秒）。
const FACE_PREPARE_BUDGET_MS := 8
const SunShadow := preload("res://scripts/presentation/sun_shadow.gd")
const HudStatsConfig := preload("res://scripts/config/pururin_stats_config.gd")
## 左上の操作盤と、画面の左上の角からのすき間。
const HEART_HUD_MARGIN := Vector2(20.0, 20.0)
## 操作盤と、その下の順位表とのすき間。
const STANDINGS_GAP := 10.0
## 操作盤の絵を描き直す回数（1秒あたり）。
const HEART_HUD_UPDATES_PER_S := 10.0
## ウェブ版オフラインテストで、順位表の絵を描き直す回数（1秒あたり）。
const RACE_HUD_UPDATES_PER_S := 4.0
const RaceResultBoard := preload("res://scripts/presentation/race_result_board.gd")
## オンラインフリー対戦の結果の板の、着順1行の高さ。
const FREE_RESULT_ROW_HEIGHT := 34.0
## 結果の板と、下の帯（見ている子の情報）とのすき間。
const RESULT_BAR_GAP := 8.0
const MenuStyle := preload("res://scripts/menu/menu_style.gd")
const PururinRosterConfig := preload("res://scripts/config/pururin_roster_config.gd")
const PururinVisualStyle := preload("res://scripts/pururin_visual_style.gd")
const PururinLookConfig := preload("res://scripts/config/pururin_look_config.gd")
const PururinBodyBuilder := preload("res://scripts/presentation/pururin_body_builder.gd")
const PreRaceShow := preload("res://scripts/presentation/pre_race_show.gd")
const StartCountdown := preload("res://scripts/presentation/start_countdown.gd")
const StartNotchHint := preload("res://scripts/presentation/start_notch_hint.gd")
const RaceScenePreload := preload("res://scripts/race_scene_preload.gd")
const RaceEntriesScene := preload("res://scenes/race_entries.tscn")
const OnlineConfig := preload("res://scripts/config/online_config.gd")
## 何のレースかの札の色（ゲームモード選択のカードと同じ）。
const OnlineFreeLobby := preload("res://scripts/online_free_lobby.gd")
const COLOR_KIND_OFFLINE := Color(0.32, 0.86, 0.5)
const COLOR_KIND_ONLINE := Color(1.0, 0.8, 0.28)
const COLOR_KIND_FRIEND := Color(0.35, 0.86, 1.0)
## 枠順の抽選：枠番を回しておく秒数、1行ずつ決まる間（秒）、「枠順決定！」を出しておく秒数。
const FREE_DRAW_SPIN_S := 1.5
const FREE_DRAW_EACH_S := 0.5
const FREE_DRAWN_S := 2.0
const PururinStatsMath := preload("res://scripts/pururin_stats_math.gd")
const RunnerScript := preload("res://scripts/runner_local_race.gd")
const BrainDriver := preload("res://scripts/cpu_brain/brain_driver.gd")
const LocalRaceCamera := preload("res://scripts/local_race_camera.gd")
const RaceControllerInput := preload("res://scripts/input/race_controller_input.gd")
const TouchControls := preload("res://scripts/presentation/touch_controls.gd")
const ControlGuide := preload("res://scripts/presentation/control_guide.gd")
const RaceInfoBox := preload("res://scripts/presentation/hud/race_info_box.gd")
const WatchBar := preload("res://scripts/presentation/hud/watch_bar.gd")
const WatchMarker := preload("res://scripts/presentation/watch_marker.gd")

const PlayerGroundMarker := preload("res://scripts/presentation/player_ground_marker.gd")
const RACE_SELECT_SCENE := "res://scenes/race_select.tscn"
const ONLINE_LOBBY_SCENE := "res://scenes/online_lobby.tscn"
const ONLINE_FREE_LOBBY_SCENE := "res://scenes/online_free_lobby.tscn"
const OnlineSession := preload("res://scripts/online/online_session.gd")
const OnlineProtocol := preload("res://scripts/online/online_protocol.gd")
const OwnedPururins := preload("res://scripts/config/owned_pururins.gd")
## オンラインで、今の操作を、変わっていなくても送り直す間（秒）。
const ONLINE_INPUT_RESEND_S := 0.25
## 結果の板を出すまでの待ち。最後の走者がゴールしてからの秒数と、ユーザーがゴールしてからの秒数（長いほうを待つ）。
const RESULT_WAIT_AFTER_LAST_S := 2.0
## 結果の板の、エントリーの続け方のボタンの左右の余白。
const FREE_AFTER_BUTTON_MARGIN := 8.0
const RESULT_WAIT_AFTER_PLAYER_S := 5.0
const FINAL_STRETCH_DISTANCE_M := 400.0
## 首位の自プルがこの距離まで来たら、ゴール線を越える少し前から紙吹雪を始める。
const CELEBRATION_EARLY_TRIGGER_M := 8.0
## 先頭がゴールしてから、観客のざわめきが消えるまでの秒数。
const FINAL_STRETCH_FADE_OUT_S := 10.0
@onready var _track: Path3D = $TrackPath
@onready var _runners_root: Node3D = $Runners
@onready var _hud_label: Label = %HudLabel
@onready var _guide_label: Label = $UI/GuideLabel
## オンラインの「みんなの準備を待っています…」の文（数字と START! は、_start_countdown_view が出す）。
@onready var _countdown_label: Label = %CountdownLabel
## スタート前のカウントダウン（3・2・1・START!）と、スタートのノッチの案内。
var _replay := false
var _replay_tape: RefCounted
var _replay_clock := 0.0
var _replay_playing := true
var _replay_recording := false
var _replay_path := ""
var _replay_button: Button
var _replay_panel: CanvasLayer
## 再生速度の段（replay.json の speeds の何番目か）。
var _replay_speed_index := 0
## 左右を押している向き（-1・0・1）と、押している秒数（長押しで早送り・早戻し）。
var _replay_hold_dir := 0
var _replay_hold_s := 0.0
## SELECT の表示切替（0＝全表示、1＝VTR操作盤のみ非表示、2＝VTR操作盤・レース中表示を非表示）。
var _replay_display_mode := 0
var _replay_celebration := ReplayCelebration.new()

var _start_countdown_view: Control
## スタートのノッチを選ぶ案内（カウントダウンの前まで）。
var _start_notch_hint: Control
@onready var _pause_panel: Control = %PausePanel
@onready var _result_panel: Control = %ResultPanel
## 着順の表（結果の板の中に、コードで足す）。
var _result_board: Control
@onready var _pause_return_button: Button = %PauseReturnButton
@onready var _result_return_button: Button = %ResultReturnButton
@onready var _resume_button: Button = %ResumeButton
@onready var _camera: Camera3D = $Camera3D
@onready var _start_marker: MeshInstance3D = $StartMarker
@onready var _goal_marker: MeshInstance3D = $GoalMarker

var _goal_visual := GoalVisual.new()
var _course_markers := CourseMarkers.new()
var _venue := RaceVenue.new()
var _start_gate := StartGate.new()
var _celebration := FinishCelebration.new()

var _runners: Array[Node3D] = []
var _paused: bool = false
var _race_over: bool = false
var _finish_count: int = 0
var _race_elapsed: float = 0.0
var _results_pending: bool = false
var _results_wait_remaining: float = 0.0
## 子ごとの、ゴールした時点の操作盤の表示（ゴール後は、これを出し続ける）。
var _finish_hud_states: Dictionary = {}
var _result_retry_button: Button
## オンラインフリー対戦の結果の板：このあと、走ったルームのエントリーをどうするか（続けて呼ばれる・保留・取り消す）と、
## 優先をいちばん前にするか、そのルームの画面に残るボタン。
var _free_after_buttons := {}
var _free_after_top: CheckBox
var _result_stay_button: Button
## チケットをもらったときの知らせ（結果の板）。
var _free_notice_label: Label
## 走ったルームが本戦か（本戦では、エントリーの続け方は選ばない。勝ち上がりは、サーバーが決める）。
var _free_final := false
## オンラインのレースの画面を出ると決めたか（出たあとに届く知らせで、もう一度出ようとしないため）。
var _online_left := false
## ゴールした走者の、ゴールした時点の心拍と体力（順位表の、その行に出し続ける）。走者 → {heart_bpm, fuel_ratio}。
var _finish_standing_values: Dictionary = {}
## 自分以外を追っている間だけ出す札。
var _watch_bar: PanelContainer
## 右上の、レースの種類・区分と距離・時計の札。
var _race_info_box: PanelContainer
## ほかの子を見ているときに、その子の頭の上に出す目印。
var _watch_marker: MeshInstance3D = WatchMarker.new()
var _player: Node3D = null
var _race_started: bool = false
var _start_countdown_remaining: float = 0.0
var _start_signal_remaining: float = 0.0
## レース画面に入ってから、カウントダウンを始めるまでの待ち。
var _entry_wait_remaining: float = 0.0
var _final_stretch_ambience_started := false
## これから先に作っておく、表情の部品（[体, 表情の名前] の並び）。
var _faces_to_prepare: Array = []
var _online_ready_sent := false
## スタート前の見せ方（画面のある所だけ。終わったら null）。
var _pre_race_show: Node
## 会場のパドックから始めるときの種類（RaceScenePreload.PADDOCK_*。空ならふつう）と、パドックに重ねる画面。
var _paddock_mode := ""
var _paddock_overlay: Control
## ゲートインの間に重ねる、見るだけの出走表（Y で出し入れ）。
var _gate_in_list: Control
## ゲートインの出走表を隠す前に、カーソルがあった所。
var _gate_in_list_focus: WeakRef
## フリー対戦で、会場で出走者を待っている間か（自分のぷるりんだけ。レースはまだ無い）と、待ち始めた時刻（ミリ秒）。
var _free_waiting := false
## オンラインのゲーム側：人（通信ごしの人と自分）が動かす走者と、そのうち、抜けてCPUが代わりに走っている走者（走者 → true）。
var _human_runners := {}
var _cpu_sub_runners := {}
var _free_wait_started_msec := 0
var _free_joining := false
var _free_cancel_dialog: Control
var _free_cancel_wait: Button
var _free_cancel_focus: WeakRef
var _free_cancel_refocusing := false
var _free_wait_guide: Label
## オンライン：サーバーが、全員の準備を待つのをやめて、入場の待ちへ進んだか。
var _online_hold_released := false
## カウントダウンを始めたか（入場の待ちと、スタート前の準備が、両方終わってから true）。
var _countdown_begun := false
var _final_stretch_ambience_fading := false
## 前のtickで、自分が接触か押し合いの最中だったか。始まった瞬間だけ音を鳴らす。
var _contact_sound_was_touching := false
var _race_distance_m: float = RaceSession.DEFAULT_DISTANCE_M
var _race_route: Dictionary = {}
var _launch_visual: MeshInstance3D
var _telemetry_recorder := RaceTelemetryRecorder.new()
## 常時表示のHUD。詳細な診断テキスト（_hud_label）はF3で切り替えるデバッグ表示。
var _race_hud: Control
## オンラインのゲーム側か（サーバーのレースを映すだけで、自分では走りを計算しない）。
var _online_view := false
var _online_client: Node
## 個体のID → 走者（届いた状態を、走者に配るため）。
var _runners_by_id := {}
## 最後に送った操作と、送ってからの秒数。
var _online_sent_input := {}
var _online_input_age_s := 0.0
## カウントダウンの表示（と音）を、もう始めたか。
var _online_countdown_shown := false
## 自分の走者の、前に届いた状態（音を鳴らすきっかけを見つけるため）。
var _online_previous_own := {}
## オンラインのサーバーで、全員のレースの画面ができるのを待っているか（待っているあいだ、入場の待ちもカウントダウンも進めない）。
var _start_hold := false
## 通信ごしの人（オンラインのサーバーだけ）。人の番号 → 走者、人の番号 → 今の操作。
var _remote_runners := {}
## オンラインのサーバーの上のレースか（人が全員やめて、通信ごしの走者がいなくなっても、そのまま）。
var _online_host := false
var _remote_inputs := {}
## CPUの席を動かす、育てたCPU（強化学習の頭）。オンラインのゲーム側（映すだけ）では使わない。
var _brain: RefCounted
var _heart_hud: Control
## 操作盤は、別の絵（SubViewport）に描いて、その絵を画面に貼る。毎コマ描き直すと重い（細かい部品が何百もある）ので、
## 絵の描き直しは、1秒に HEART_HUD_UPDATES_PER_S 回だけにする。
var _heart_hud_viewport: SubViewport
var _heart_hud_view: TextureRect
var _heart_hud_drawn_msec := -1000000
## ウェブ版オフラインテストのときだけ使う、順位表（前の操作盤）の絵と、その貼り先。
var _race_hud_viewport: SubViewport
var _race_hud_view: TextureRect
var _race_hud_drawn_msec := -1000000
## 画面の上の仮想パッド。
var _touch_controls: Control
var _pause_guide_button: Button
## オンラインで「レースをやめて待機室へ」を押したときの確かめの板（一時停止の板の中で、入れ替えて出す）。
var _quit_confirm_box: VBoxContainer
var _quit_confirm_button: Button
var _quit_cancel_button: Button
var _control_guide: Control
var _guide_pad_was_shown := false
## 詳細な診断テキストの後半（2列目）。前半は _hud_label（1列目）。どちらも操作盤の右。
var _hud_label_right: Label


func _ready() -> void:
	_replay = RaceSession.is_replay()
	if _replay:
		var problem := ReplayTape.validate(RaceSession.replay_data)
		if not problem.is_empty():
			_replay_error(problem)
			return
		if RaceSession.replay_data["header"]["course"] != CourseBuilder.load_layout():
			_replay_error("この版では見られません（コースが違います）")
			return
	_camera.set("input_allowed", _camera_input_allowed)
	_camera.connect("follow_step_requested", _follow_rank_neighbor)
	_camera.connect("return_player_requested", func() -> void: _follow_runner(_player))
	_race_info_box = RaceInfoBox.new()
	$UI.add_child(_race_info_box)
	_watch_bar = WatchBar.new()
	_watch_bar.name = "CameraWatchBar"
	_watch_bar.visible = false
	$UI.add_child(_watch_bar)
	print("ぷるりんレーサーズ — ローカル簡易レースを開始します")
	_pause_panel.visible = false
	_result_panel.visible = false
	_race_hud = RaceHud.new()
	_race_hud.name = "RaceHud"
	if RaceSession.is_course_only():
		# ウェブ版オフラインテスト：順位表（前の操作盤）も、別の絵に描いて貼る。描き直しは、操作盤と同じ回数だけ（軽くするため）。
		_race_hud_viewport = SubViewport.new()
		_race_hud_viewport.name = "RaceHudViewport"
		_race_hud_viewport.transparent_bg = true
		_race_hud_viewport.disable_3d = true
		_race_hud_viewport.size_2d_override_stretch = true
		_race_hud_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
		$UI.add_child(_race_hud_viewport)
		_race_hud_viewport.add_child(_race_hud)
		_race_hud_view = TextureRect.new()
		_race_hud_view.name = "RaceHudView"
		_race_hud_view.texture = _race_hud_viewport.get_texture()
		_race_hud_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		_race_hud_view.stretch_mode = TextureRect.STRETCH_SCALE
		_race_hud_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
		$UI.add_child(_race_hud_view)
		$UI.move_child(_race_hud_view, 0)
	else:
		$UI.add_child(_race_hud)
		$UI.move_child(_race_hud, 0)
	_heart_hud_viewport = SubViewport.new()
	_heart_hud_viewport.name = "HeartRaceHudViewport"
	_heart_hud_viewport.transparent_bg = true
	_heart_hud_viewport.disable_3d = true
	_heart_hud_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	$UI.add_child(_heart_hud_viewport)
	_heart_hud = RaceControlPanelScene.instantiate()
	_heart_hud.name = "HeartRaceHud"
	_heart_hud_viewport.add_child(_heart_hud)
	_heart_hud_view = TextureRect.new()
	_heart_hud_view.name = "HeartRaceHudView"
	_heart_hud_view.texture = _heart_hud_viewport.get_texture()
	_heart_hud_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_heart_hud_view.stretch_mode = TextureRect.STRETCH_SCALE
	_heart_hud_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$UI.add_child(_heart_hud_view)
	$UI.move_child(_heart_hud_view, 1)
	_place_heart_hud()
	get_viewport().size_changed.connect(_place_heart_hud)
	# 画面の上の仮想パッド（スマホ用。左下のボタンかF2で出し入れ）。
	_touch_controls = TouchControls.new()
	$UI.add_child(_touch_controls)
	_hud_label_right = _hud_label.duplicate()
	_hud_label_right.name = "HudLabelRight"
	_hud_label_right.unique_name_in_owner = false
	_hud_label_right.text = ""
	$UI.add_child(_hud_label_right)
	_hud_label.visible = false
	_hud_label_right.visible = false
	_guide_label.visible = false
	_layout_overlay_labels()
	_build_result_board()
	_add_pause_marks()
	_add_pause_guide_button()
	_pause_return_button.pressed.connect(_on_pause_return_pressed)
	_build_quit_confirm()
	_style_boards()
	_result_return_button.pressed.connect(_return_to_race_select)
	MenuStyle.add_mark(_result_return_button, "B", 24.0)
	_resume_button.pressed.connect(_set_paused.bind(false))
	UIAudio.bind_button_sound(_pause_return_button, "back")
	# 着順の板のボタンは、どちらも決定の音。
	UIAudio.bind_button_sound(_result_return_button, "confirmation")
	UIAudio.bind_button_sound(_resume_button, "back")
	var course_result := CourseBuilder.load_layout_result()
	if course_result.has("error"):
		_hud_label.text = "コース設定を確認してください：" + str(course_result.error)
		set_process(false)
		return
	LocalRaceMath.apply_course_to_path(_track)
	_race_distance_m = float(RaceSession.replay_data["header"]["distance_m"]) if _replay else RaceSession.selected_distance_m()
	_race_route = CourseBuilder.route_for_distance(
		CourseBuilder.load_layout(), _race_distance_m
	)
	_launch_visual = MeshInstance3D.new()
	_launch_visual.name = "RouteLaunchStraight"
	_track.add_child(_launch_visual)
	if LocalRaceMath.Config.values().is_empty():
		_hud_label.text = "レース設定を確認してください：" + LocalRaceMath.Config.last_error
		set_process(false)
		return
	if PururinRosterConfig.values().is_empty():
		_hud_label.text = "ぷるりん設定を確認してください：" + PururinRosterConfig.last_error
		set_process(false)
		return
	# ユーザーのぷるりんが選ばれていないときは、別の個体で走らせず、止める。
	var start_problem := "" if _replay else RaceSession.race_start_problem()
	if not start_problem.is_empty():
		_hud_label.text = "レース選択で、ユーザーのぷるりんと対戦相手を選んでください（%s）" % start_problem
		_hud_label.visible = true
		set_process(false)
		return
	_place_markers()
	_spawn_field()
	if _is_online_host():
		_stop_presentation_for_server()
	else:
		_warm_up_first_draw()
	if _online_view:
		_online_client = OnlineSession.client(get_tree())
		_online_client.message_received.connect(_on_online_message)
		_online_client.closed.connect(_leave_online_race)
		# オンラインでは、もう1回は部屋から始める。
		_result_retry_button.visible = false
		_result_return_button.text = "ロビーへ戻る" if OnlineSession.free_mode else "部屋へ戻る"
		if OnlineSession.free_mode:
			_build_free_after_choice()
		_pause_return_button.text = "レースをやめて%sへ" % online_return_place()
		# 画面ができたことは、スタート前の準備（_is_preparing）が終わってから、サーバーに知らせる（_send_online_ready_when_prepared）。
	_entry_wait_remaining = LocalRaceMath.Config.number("race_entry_wait_seconds")
	_countdown_label.visible = false
	_start_countdown_view = StartCountdown.new()
	_start_countdown_view.name = "StartCountdown"
	$UI.add_child(_start_countdown_view)
	_start_notch_hint = StartNotchHint.new()
	_start_notch_hint.name = "StartNotchHint"
	$UI.add_child(_start_notch_hint)
	if _replay:
		_start_replay()
		# 導入（レース場 → パドック → ゲートイン）は、記録した出走表から作り直して見せる。
		# 導入の間は、VTR操作盤を出さない（上の見出しと重なるので。とばすのは、導入の案内の A）。
		RaceAudio.play_race_entry()
		_replay_panel.call("set_panel_visible", false)
		_start_pre_race_show()
		return
	if not _is_online_host() and ReplayConfig.values().is_empty():
		_replay_error(ReplayConfig.last_error)
		return
	RaceAudio.play_race_entry()
	# 画面のある所では、スタート前の見せ方から（画面の無いサーバー・ラボで走らせるときは、出さない）。
	if not _is_online_host():
		_paddock_mode = RaceScenePreload.take_paddock_mode()
		_start_pre_race_show()
	if _entry_wait_remaining <= 0.0 and not _is_showing_pre_race():
		_begin_start_countdown()
	if _player != null:
		_player.call("set_drive_level", LocalRaceMath.Config.number("player_start_drive_level"))
	_guide_label.text = "\n".join(PackedStringArray([
		"←→／十字キー左右　ライン",
		"↑↓／十字キー　ノッチ",
		"Xキー・Space／A　ブレーキ",
		"Cキー／B　ダッシュ",
		"Zキー／X　ブースト",
		"Sキー／Y　視点切替（通常・遠め・上方）",
		"右スティック／右ドラッグ　向き（離しても残る）",
		"左スティック／Shift＋WASD　距離・回転",
		"L3／F　距離・回転を戻す、R3／R　向きを戻す",
		"L2・R2／Q・E　スライド（同時押しで戻す）",
		"Esc／Start　メニュー",
		"F3　詳細表示の切替",
	]))


## 会場で待つ間の B・Esc は、出走表より先に受け取る。
func _input(event: InputEvent) -> void:
	if _replay:
		_replay_input(event)
		return
	if not _free_waiting or _online_left:
		return
	if event.is_action_pressed("ui_cancel") or RaceControllerInput.is_cancel_pressed(event):
		get_viewport().set_input_as_handled()
		if is_instance_valid(_free_cancel_dialog):
			_close_free_cancel()
		else:
			_open_free_cancel()


func _open_free_cancel() -> void:
	if not _free_waiting or _online_left or is_instance_valid(_free_cancel_dialog):
		return
	var focused := get_viewport().gui_get_focus_owner()
	_free_cancel_focus = weakref(focused) if focused != null else null
	var shade := ColorRect.new()
	shade.name = "FreeCancelDialog"
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0, 0, 0, 0.65)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	$UI.add_child(shade)
	_free_cancel_dialog = shade
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", MenuStyle.panel_box())
	center.add_child(panel)
	var column := VBoxContainer.new()
	panel.add_child(column)
	column.add_child(MenuStyle.label("待つのをやめて、ロビーへ戻りますか？\nこのルームのエントリーは取り消されます。", 20))
	var leave := MenuStyle.pill_button("戻る", "quiet", 20, true)
	column.add_child(leave)
	leave.pressed.connect(_cancel_free_waiting)
	_free_cancel_wait = MenuStyle.pill_button("待つ", "primary", 20, true)
	column.add_child(_free_cancel_wait)
	_free_cancel_wait.pressed.connect(_close_free_cancel)
	for button: Button in [leave, _free_cancel_wait]:
		button.focus_neighbor_left = button.get_path_to(button)
		button.focus_neighbor_right = button.get_path_to(button)
		var other := _free_cancel_wait if button == leave else leave
		button.focus_neighbor_top = button.get_path_to(other)
		button.focus_neighbor_bottom = button.get_path_to(other)
		button.focus_next = button.get_path_to(other)
		button.focus_previous = button.get_path_to(other)
		UIAudio.bind_button_sound(button, "back" if button == leave else "confirmation")
	if not get_viewport().gui_focus_changed.is_connected(_keep_free_cancel_focus):
		get_viewport().gui_focus_changed.connect(_keep_free_cancel_focus)
	_free_cancel_wait.grab_focus()


func _keep_free_cancel_focus(control: Control) -> void:
	if _free_cancel_refocusing or not is_instance_valid(_free_cancel_dialog):
		return
	if control == null or not _free_cancel_dialog.is_ancestor_of(control):
		_free_cancel_refocusing = true
		_free_cancel_wait.grab_focus()
		_free_cancel_refocusing = false


func _close_free_cancel() -> void:
	if not is_instance_valid(_free_cancel_dialog):
		return
	var dialog := _free_cancel_dialog
	_free_cancel_dialog = null
	dialog.hide()
	dialog.queue_free()
	var focused: Control = _free_cancel_focus.get_ref() if _free_cancel_focus != null else null
	_free_cancel_focus = null
	if _free_waiting and is_instance_valid(focused) and focused.is_visible_in_tree():
		focused.grab_focus()


func _cancel_free_waiting() -> void:
	if not _free_waiting or _online_left:
		return
	if _online_client != null and is_instance_valid(_online_client):
		_online_client.send(OnlineProtocol.FREE_CANCEL, {"room_id": OnlineSession.free_race_room})
	OnlineSession.free_return_notice = "待つのをやめて、エントリーを取り消しました。"
	_leave_free_waiting()


func _unhandled_input(event: InputEvent) -> void:
	if _replay:
		return
	# ボタンを押すと場面が変わることがあるので、画面は先に取っておく。
	var viewport := get_viewport()
	if _free_waiting and is_instance_valid(_free_cancel_dialog):
		if RaceControllerInput.is_accept_pressed(event):
			RaceControllerInput.activate_focused_control(viewport)
		viewport.set_input_as_handled()
		return
	# パドックで出走表などを重ねている間・会場で出走者を待っている間は、一時停止しない。
	if _is_in_paddock_overlay() or _free_waiting:
		return
	# ゲートインの間は、Y で出走表を出し入れする。
	if _is_showing_pre_race() and is_instance_valid(_gate_in_list) and not _paused and RaceControllerInput.is_face_pressed(event, JOY_BUTTON_Y):
		viewport.set_input_as_handled()
		_toggle_gate_in_list()
		return
	# オフラインでは、スタート前の見せ方を A・Enter で飛ばせる（準備が終わっていなければ、並んだ所で待つ）。
	# パドックで出走表を待っている間は、A は出走表の決定なので飛ばさない。レース場の全景なら、飛ばしてパドックへ。
	var waiting_in_paddock := bool(_pre_race_show.get("hold_paddock")) and int(_pre_race_show.get("_stage")) != PreRaceShow.STAGE_OVERVIEW if _is_showing_pre_race() else false
	if _is_showing_pre_race() and not waiting_in_paddock and not _online_view and not _paused and (RaceControllerInput.is_accept_pressed(event) or event.is_action_pressed("ui_accept")):
		viewport.set_input_as_handled()
		_pre_race_show.call("skip")
		return
	if RaceControllerInput.is_accept_pressed(event) and RaceControllerInput.activate_focused_control(viewport):
		viewport.set_input_as_handled()
		return
	if is_instance_valid(_control_guide):
		return
	if _race_over:
		# 結果の板では、Start と、B・Esc（印のとおり）で「戻る」ボタンを押す。
		var back_pressed := event.is_action_pressed("ui_cancel") or RaceControllerInput.is_cancel_pressed(event)
		if (RaceControllerInput.is_menu_pressed(event) or back_pressed) and _result_panel.visible:
			viewport.set_input_as_handled()
			RaceControllerInput.activate_control(_result_return_button)
		return
	if RaceControllerInput.is_menu_pressed(event):
		_set_paused(not _paused)
		get_viewport().set_input_as_handled()
	elif (event.is_action_pressed("ui_cancel") or RaceControllerInput.is_cancel_pressed(event)) and _paused:
		UIAudio.play_back()
		# 確かめの板が出ていれば、一時停止の板へ戻るだけ。
		if _quit_confirm_box.visible:
			_show_quit_confirm(false)
		else:
			_set_paused(false)
		get_viewport().set_input_as_handled()
	elif not _paused and _race_started and _player_takes_input() and RaceControllerInput.is_dash_pressed(event):
		# オンラインでは、押したことをサーバーへ送る（音は、効いたことが届いてから鳴らす）。
		if _online_view:
			_online_client.send(OnlineProtocol.ACTION, {"kind": OnlineProtocol.ACTION_DASH})
		elif bool(_player.call("trigger_dash")):
			RaceAudio.play_dash()
		get_viewport().set_input_as_handled()
	elif not _paused and _race_started and _player_takes_input() and RaceControllerInput.is_boost_pressed(event):
		if _online_view:
			_online_client.send(OnlineProtocol.ACTION, {"kind": OnlineProtocol.ACTION_BOOST})
		elif bool(_player.call("trigger_boost")):
			RaceAudio.play_boost()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_ESCAPE:
			_set_paused(not _paused)
			get_viewport().set_input_as_handled()
		elif event.physical_keycode == KEY_F3:
			# 診断数値と操作ガイドと、重さを確かめる表示（コマ数など）は、同じ「詳細表示」として切り替える。
			_hud_label.visible = not _hud_label.visible
			_hud_label_right.visible = _hud_label.visible
			_guide_label.visible = _hud_label.visible
			var fps_label := $UI.get_node_or_null("FpsLabel") as Control
			if fps_label != null:
				fps_label.visible = _hud_label.visible
			if _hud_label.visible and _player != null:
				_update_detail_text()
			get_viewport().set_input_as_handled()


## カメラの操作は、スタート前の見せ方（ゲートインなど）が終わってから（カウントダウンの間から）。オフラインもオンラインも。
## 自分のゴール後も、着順の結果が出たあとも選べる。
func _camera_input_allowed() -> bool:
	return not _runners.is_empty() and not _paused and not _is_showing_pre_race() and not _is_in_paddock_overlay() and not is_instance_valid(_control_guide) and not (_replay and _replay_panel != null and _replay_panel.call("is_menu_open"))


func _follow_rank_neighbor(step: int) -> void:
	if not _camera_input_allowed():
		return
	var ordered := _runners.duplicate()
	ordered.sort_custom(func(a: Node3D, b: Node3D) -> bool:
		var a_place := _live_place(a)
		var b_place := _live_place(b)
		return a_place < b_place if a_place != b_place else _runners.find(a) < _runners.find(b))
	_follow_runner(LocalRaceCamera.adjacent_target(ordered, _camera.get("_target"), step))


## 操作する自分は変えず、カメラだけを替える。ゴール後の時間は、替えた子に合わせて渡す。
func _follow_runner(runner: Node3D) -> void:
	if not _camera_input_allowed() or runner == null or runner == _camera.get("_target"):
		return
	var goal_seconds := maxf(_race_elapsed - float(runner.call("get_finish_time")), 0.0) if bool(runner.call("is_finished")) else 0.0
	_camera.call("set_follow_target", runner, goal_seconds)


func _process(_delta: float) -> void:
	# 後ろからの画面に替わってから、カウントダウンが始まるまで、スタートのノッチの案内を出す（↑↓ はカウントダウン中も選べる）。
	if _start_countdown_view != null:
		var choosing := not _replay and _player != null and not _race_started and not _is_showing_pre_race() and not _is_in_paddock_overlay() and not bool(_start_countdown_view.call("is_counting")) and not _paused
		_start_notch_hint.call("set_shown", choosing, _notch_gauge_screen_rect() if choosing else Rect2())
	# 右上の札は、カウントダウンから結果の板が出るまで。
	_race_info_box.visible = not _runners.is_empty() and not _is_showing_pre_race() and not _is_in_paddock_overlay() and not _result_panel.visible
	if _race_info_box.visible:
		_race_info_box.call("show_race", race_label(), LocalRaceMath.format_race_time(_race_elapsed))
	var watched := _camera.get("_target") as Node3D
	_watch_bar.visible = _camera_input_allowed() and watched != null
	if _watch_bar.visible:
		_watch_bar.call("show_runner", watched, _live_place(watched), _runners.size(), _race_distance_m)
	_watch_marker.call("attach_to", watched if _watch_bar.visible and watched != _player else null)
	# 結果の板が下の帯にかかるときは（オンラインフリー対戦の板は、選ぶ欄のぶん背が高い）、板を上へずらす。
	if _result_panel.visible and _watch_bar.visible:
		var overlap := _result_panel.get_rect().end.y - (_watch_bar.position.y - RESULT_BAR_GAP)
		if overlap > 0.0:
			_result_panel.position.y = maxf(RESULT_BAR_GAP, _result_panel.position.y - overlap)
	if _runners.is_empty():
		return
	_prepare_next_face()
	if _replay:
		_process_replay(_delta)
		return
	if _free_waiting:
		_update_free_waiting()
		return
	if _online_view:
		_send_online_ready_when_prepared()
		_process_online_view(_delta)
		if _replay_recording:
			call_deferred("_capture_replay_tick", _delta)
		return
	# ゆっくりの戻しは、一時停止中でも進める（止めたまま、ゆっくりが残らないように）。
	_celebration.advance(_delta)
	if _player_takes_input():
		_player.call("set_braking", _race_started and not _paused and not _race_over and RaceControllerInput.brake_pressed())
	if _brain != null and not _paused:
		_brain.update(_delta, _runners, _race_elapsed, _race_started and not _race_over)
	for peer_id: int in _remote_runners:
		var remote_input: Dictionary = _remote_inputs[peer_id]
		_remote_runners[peer_id].call("set_remote_input", float(remote_input["line"]), float(remote_input["notch"]))
		_remote_runners[peer_id].call("set_braking", _race_started and not _paused and not _race_over and bool(remote_input["brake"]))
	if not _paused and not _race_started:
		# オンラインのサーバーでは、全員の画面ができるまで、入場の待ちを始めない。
		if not _start_hold:
			_update_before_start(_delta)
	elif not _paused:
		# 結果の板を出したあとも、走者は止めない（時計と記録だけ止める）。
		_update_start_signal(_delta)
		if not _race_over:
			_race_elapsed += _delta
		# ランナーは前tickに確定したドラフト値を使って移動する。
		# 移動と接触解決が終わってから、次tick用のドラフトを一括計算する。
		_share_snapshots()
		# 音と、ゴールの門の札は、画面のあるときだけ（サーバーでは、やらない）。
		if not _is_online_host():
			_update_final_stretch_audio()
			_update_heartbeat_audio(_delta)
			_update_goal_gate()
		call_deferred("_finalize_draft_tick")
		if not _race_over:
			_record_telemetry_sample()
	if _results_pending and not _race_over and not _paused:
		_results_wait_remaining -= _delta
		if _results_wait_remaining <= 0.0:
			_show_results()
	_update_hud()
	if _replay_recording and not _paused:
		call_deferred("_capture_replay_tick", _delta)


## ゴールの門の札を、いちばん後ろの走者に合わせる（全員が通りすぎるまでは「あと◯周」のまま）。
func _update_goal_gate() -> void:
	var last_progress := INF
	for runner in _runners:
		last_progress = minf(last_progress, float(runner.call("get_race_progress")))
	_goal_visual.set_laps_to_go(GoalVisual.laps_to_go(_race_distance_m, LocalRaceMath.lap_length_m(), last_progress))
	_goal_visual.set_carpet_shown(_race_distance_m - last_progress < LocalRaceMath.Config.number("goal_carpet_show_remaining_m"))


## 先頭走者が残り400mへ入ったら、ゴールに近づくほど観客のざわめきを大きくする。
## 先頭がゴールしたあとは下げるだけなので、ここでは触らない。
func _update_final_stretch_audio() -> void:
	if _final_stretch_ambience_fading:
		return
	var leader_progress := 0.0
	for runner in _runners:
		leader_progress = maxf(leader_progress, float(runner.call("get_race_progress")))
	var remaining := _race_distance_m - leader_progress
	if remaining > FINAL_STRETCH_DISTANCE_M:
		return
	if not _final_stretch_ambience_started:
		_final_stretch_ambience_started = true
		RaceAudio.start_final_stretch_ambience()
	RaceAudio.set_final_stretch_level(1.0 - remaining / FINAL_STRETCH_DISTANCE_M)


## ユーザーのぷるりんの心拍に合わせて音を鳴らす。ゴールしたら止める。
func _update_heartbeat_audio(delta: float) -> void:
	if _player == null:
		return
	if bool(_player.call("is_finished")):
		RaceAudio.stop_heartbeat()
		return
	RaceAudio.update_heartbeat(float(_player.call("get_heart_rate_bpm")), delta)


## 先頭がゴールした瞬間から、ざわめきをじわじわ下げ始める。
func _start_final_stretch_fade_out() -> void:
	if _final_stretch_ambience_fading:
		return
	_final_stretch_ambience_fading = true
	RaceAudio.fade_out_final_stretch_ambience(FINAL_STRETCH_FADE_OUT_S)


## スタート前の見せ方を始める。オフラインは準備が終わったら、オンラインはサーバーが待つのをやめたら、④ から先へ進む。
func _start_pre_race_show() -> void:
	var show := PreRaceShow.new()
	show.name = "PreRaceShow"
	add_child(show)
	show.may_finish = func() -> bool: return _online_hold_released if _online_view else not _is_preparing()
	# VTRの START のメニューを開いている間も、導入を止める。
	show.is_paused = func() -> bool: return _paused or (_replay_panel != null and bool(_replay_panel.call("is_menu_open")))
	show.player_runner = _player
	show.online = _online_view
	var goal := _track.get_node_or_null(GoalVisual.ROOT_NAME) as Node3D
	show.begin(_track, _race_route, _runners, $UI, _camera, _pre_race_label(), goal.global_position if goal != null else _track.global_position)
	# 見せ方の間は、ノッチを動かせない（パドックの出走表の上下などが、レースに届かないように）。
	if _player != null:
		_player.set("pre_start_input", false)
	show.finished.connect(func() -> void:
		_pre_race_show = null
		# レースの画面に替わったら、番号のゲートはすぐ片づける（スタートの前を、すっきり見せる）。
		_start_gate.clear_after_start(0.0)
		if _player != null:
			_player.set("pre_start_input", true)
		# VTR：導入が終わったら、記録のはじめ（後ろからの画面）から再生する。
		if _replay:
			_apply_replay_display()
			_replay_playing = true
			_seek_replay(0.0)
		# 記録は、後ろからの画面に替わった所から（入場の待ち → カウントダウン → レース）。
		elif _records_replay():
			_begin_replay_recording())
	_pre_race_show = show
	show.hold_paddock = _paddock_mode in [RaceScenePreload.PADDOCK_OFFLINE, RaceScenePreload.PADDOCK_FREE_WAIT]
	_free_waiting = _paddock_mode == RaceScenePreload.PADDOCK_FREE_WAIT
	if _free_waiting:
		# 出走者が決まるまで、自分のぷるりんだけでパドックを歩いて待つ。
		_free_wait_started_msec = Time.get_ticks_msec()
		_free_wait_guide = MenuStyle.label("B・Esc：やめてロビーへ", 18)
		_free_wait_guide.name = "FreeWaitGuide"
		$UI.add_child(_free_wait_guide)
		_free_wait_guide.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
		_free_wait_guide.position = Vector2(MenuStyle.SCREEN_MARGIN, get_viewport().get_visible_rect().size.y - MenuStyle.GUIDE_HEIGHT)
	if _paddock_mode == RaceScenePreload.PADDOCK_OFFLINE:
		show.paddock_entered.connect(_open_offline_paddock)
	elif _free_waiting:
		# 待っている間も、オフラインと同じパドックの画面（自分の行と「待受中…」の行。枠順は未定）。
		show.paddock_entered.connect(_open_free_waiting_paddock)
	elif _online_view:
		# オンライン：同じパドックの出走表とステータスを、見るだけで重ねる（進めるのはサーバー。決まった秒数で先へ進む）。
		show.paddock_entered.connect(_open_online_paddock)
	elif _replay:
		# VTR：レースのときと同じパドックの出走表とステータスを、記録した出走表で、見るだけで重ねる（決まった秒数で先へ進む）。
		show.paddock_entered.connect(_open_replay_paddock)
	show.paddock_left.connect(_close_paddock_overlay)
	show.gate_in_entered.connect(_open_gate_in_list)
	show.finished.connect(_close_gate_in_list)


## オフラインのパドック：会場のパドックの上に、出走表（左）とステータス（右）を重ねる。
## 「レース開始」で紹介 → ゲートインへ、「選択に戻る」でレース選択へ。
func _open_offline_paddock() -> void:
	var overlay: Control = RaceEntriesScene.instantiate()
	overlay.set("overlay_mode", true)
	overlay.set("show_camera_guide", bool(_pre_race_show.get("hold_paddock")))
	overlay.name = "PaddockOverlay"
	$UI.add_child(overlay)
	overlay.connect("entry_shown", func(gate: int) -> void: _pre_race_show.call("focus_gate", gate))
	overlay.connect("start_requested", func() -> void:
		overlay.queue_free()
		_paddock_overlay = null
		_pre_race_show.call("release_paddock"))
	overlay.connect("back_requested", func() -> void: get_tree().change_scene_to_file(RACE_SELECT_SCENE))
	_paddock_overlay = overlay
	_pre_race_show.call("focus_gate", int(overlay.get("shown_gate")))


## 会場で出走者を待つ間：上に、待っていることと残りの秒数を出す。レースを始める知らせが来ていたら、全員で入り直す。
func _update_free_waiting() -> void:
	if _free_joining:
		return
	for message: Dictionary in OnlineSession.take_free_wait_messages():
		if not _free_waiting or _online_left:
			break
		_on_free_waiting_message(message)
	if not _free_waiting or _online_left:
		return
	if _is_showing_pre_race():
		var left := maxf(OnlineConfig.free_fill_wait_s() - float(Time.get_ticks_msec() - _free_wait_started_msec) / 1000.0, 0.0)
		_pre_race_show.call("set_notice", "出走者を集めています　最大あと %d 秒（足りない枠はCPU）" % ceili(left) if left > 0.0 else "まもなく出走者が決まります")


## 待っている間に届いた知らせ：レースを始める知らせなら全員で入り直す。呼び出しが終わった（取りやめ）なら、ロビーへ戻る。
func _on_free_waiting_message(data: Dictionary) -> void:
	match str(data["t"]):
		OnlineProtocol.RACE_START:
			_start_free_race(data)
		OnlineProtocol.FREE_OFFER_END:
			if str(data.get("room_id", OnlineSession.free_race_room)) == OnlineSession.free_race_room:
				OnlineSession.free_return_notice = "呼び出しが取りやめになったため、ロビーへ戻りました。"
				_leave_free_waiting()


## 待っている間のパドックの画面：自分の行と、空いている枠の数だけ「待受中…」の行。枠番は「枠未定」。
func _open_free_waiting_paddock() -> void:
	# パドックに着く前に出走者がそろっていたら、そろったあとの流れ（_start_free_race）が出走表を出す。
	if not _free_waiting:
		return
	_open_online_paddock({"gates_unknown": true, "waiting_rows": OnlineProtocol.ROOM_CAPACITY - RaceSession.field_entries().size()})
	if is_instance_valid(_free_wait_guide):
		$UI.move_child(_free_wait_guide, $UI.get_child_count() - 1)
	if is_instance_valid(_free_cancel_dialog):
		$UI.move_child(_free_cancel_dialog, $UI.get_child_count() - 1)


## 出走者がそろった（レースを始める知らせ）：画面はそのまま、届いた出走で走者を並べ直し、パドックに全員を加える。
## 出走表を作り直して、枠順の抽選を見せてから、ゲートインへ。
func _start_free_race(data: Dictionary) -> void:
	if _free_joining:
		return
	_free_joining = true
	_close_free_cancel()
	if is_instance_valid(_free_wait_guide):
		_free_wait_guide.queue_free()
	OnlineSession.clear_free_wait()
	OnlineSession.free_race_room = str(data.get("free_room_id", OnlineSession.free_race_room))
	OnlineSession.free_race_stage = str(data.get("stage", OnlineSession.free_race_stage))
	RaceSession.set_online_entries(data["entries"])
	RaceSession.set_online_view(OnlineSession.peer_id)
	_spawn_field()
	_queue_face_preparation()
	if _player != null:
		_player.set("pre_start_input", false)
	_free_waiting = false
	if not _is_showing_pre_race():
		return
	_pre_race_show.set("player_runner", _player)
	_pre_race_show.call("set_runners", _runners)
	_pre_race_show.call("set_notice", "")
	# まだ会場を写している（パドックに着く前に、そろった）：パドックに着いてから、抽選を見せる。
	if not bool(_pre_race_show.call("is_in_paddock")):
		await _pre_race_show.paddock_entered
		if not _is_showing_pre_race():
			return
	_open_online_paddock({"gates_unknown": true})
	# 1. そろった知らせ → 2. 枠順抽選の見出し → 3. 抽選（1枠から順に決まる）→ 4. 枠順決定 → ゲートインの見出しへ。
	_pre_race_show.call("show_title_card", "出走者がそろいました", "このあと、枠順を抽選します")
	await _pre_race_show.title_card_done
	if not _is_showing_pre_race():
		return
	_pre_race_show.call("show_title_card", "枠順抽選", "1枠から順に決まります")
	await _pre_race_show.title_card_done
	var overlay := _paddock_overlay
	if not is_instance_valid(overlay) or not _is_showing_pre_race():
		return
	overlay.call("play_draw", FREE_DRAW_SPIN_S, FREE_DRAW_EACH_S)
	await overlay.draw_finished
	if not _is_showing_pre_race():
		return
	_pre_race_show.call("show_title_card", "枠順決定！", "あなたは %d枠です" % (int(_player.get("gate_index")) + 1) if _player != null else "", FREE_DRAWN_S)
	await _pre_race_show.title_card_done
	if _is_showing_pre_race():
		_pre_race_show.call("release_paddock")


## 待っていたレースが取りやめになった・つながりが切れた：ロビーへ戻る（レースには出ていないので、結果の選びは送らない）。
func _leave_free_waiting() -> void:
	if _online_left:
		return
	_online_left = true
	_close_free_cancel()
	OnlineSession.clear_free_wait()
	RaceSession.set_online_entries([])
	RaceSession.set_online_view(0)
	get_tree().change_scene_to_file(ONLINE_FREE_LOBBY_SCENE)


## オンラインのパドック：出走表（左）とステータス（右）を、見るだけで重ねる。カーソルで見たぷるりんに、カメラが寄る。
func _open_online_paddock(options: Dictionary = {}) -> void:
	# 前の出走表が残っていたら、片づけてから出す（2枚重なって、片方がレース中まで残らないように）。
	_close_paddock_overlay()
	var overlay: Control = RaceEntriesScene.instantiate()
	overlay.set("overlay_mode", true)
	overlay.set("read_only", true)
	for key: String in options:
		overlay.set(key, options[key])
	overlay.set("show_camera_guide", bool(_pre_race_show.get("hold_paddock")))
	overlay.name = "PaddockOverlay"
	$UI.add_child(overlay)
	overlay.connect("entry_shown", func(gate: int) -> void: _pre_race_show.call("focus_gate", gate))
	_paddock_overlay = overlay
	_pre_race_show.call("focus_gate", int(overlay.get("shown_gate")))


## ゲートインの出走表を、出し入れする。隠すとカーソルが外れるので、出し直したら、隠す前の行へ戻す。
func _toggle_gate_in_list() -> void:
	if _gate_in_list.visible:
		var focused := get_viewport().gui_get_focus_owner()
		_gate_in_list_focus = weakref(focused) if focused != null and _gate_in_list.is_ancestor_of(focused) else null
		_gate_in_list.visible = false
	else:
		_gate_in_list.visible = true
		var saved: Control = _gate_in_list_focus.get_ref() if _gate_in_list_focus != null else null
		if is_instance_valid(saved) and saved.is_visible_in_tree():
			saved.grab_focus()
		else:
			_gate_in_list.call("focus_first")


## VTRのパドック：記録した出走表で、見るだけ。A は重ねた画面で使わず、導入をとばすのに使う。
func _open_replay_paddock() -> void:
	var header: Dictionary = _replay_tape.data["header"]
	_open_online_paddock({"recorded_entries": header["entries"], "recorded_user_gate": int(header["user_gate"]), "accept_passes": true})


## ゲートインの間：出走表とステータスを、見るだけで重ねる（はじめは出しておき、Y で出し入れ）。
## オンラインでは、パドックでほかの人を待つ間に見られないことがあるので、ここでも見られるようにする。
func _open_gate_in_list() -> void:
	_close_gate_in_list()
	var overlay: Control = RaceEntriesScene.instantiate()
	overlay.set("overlay_mode", true)
	overlay.set("read_only", true)
	overlay.set("show_soon", false)
	overlay.set("accept_passes", true)
	# VTR：記録した出走表で出す。
	if _replay:
		overlay.set("recorded_entries", _replay_tape.data["header"]["entries"])
		overlay.set("recorded_user_gate", int(_replay_tape.data["header"]["user_gate"]))
	overlay.name = "GateInList"
	$UI.add_child(overlay)
	_gate_in_list = overlay


func _close_gate_in_list() -> void:
	if is_instance_valid(_gate_in_list):
		_gate_in_list.queue_free()
	_gate_in_list = null


## パドックの場面が終わったら、重ねていた出走表を片づける。
func _close_paddock_overlay() -> void:
	if _is_in_paddock_overlay():
		_paddock_overlay.queue_free()
	_paddock_overlay = null


## 会場のパドックで、出走表などを重ねて出している間か（その間の操作は、重ねた画面が受ける）。
func _is_in_paddock_overlay() -> bool:
	return _paddock_overlay != null and is_instance_valid(_paddock_overlay)


## 何のレースか（スタート前の見せ方の上の帯に出す）。kind＝遊び方の札、tags＝ルームの種類・本戦の段階の札（[文字, 色]）、
## title＝ルーム名・部屋名（オフラインは区分）と距離。
func race_label() -> Dictionary:
	# VTRは、記録したときの名前（ルーム名・準決勝などの札も）。
	if _replay:
		return (RaceSession.replay_data["header"]["label"] as Dictionary).duplicate(true)
	var distance := "%dm" % int(_race_distance_m)
	var category := LocalRaceMath.Config.distance_name(_race_distance_m)
	if not _online_view:
		return {"kind": ["オフラインフリー対戦", COLOR_KIND_OFFLINE], "tags": [], "title": ("%s　%s" % [category, distance]).strip_edges()}
	if not OnlineSession.free_mode:
		return {"kind": ["ともだち対戦", COLOR_KIND_FRIEND], "tags": [], "title": "%s　%s" % [str(OnlineSession.room.get("room", category)), distance]}
	var tags: Array = []
	var room_name := category
	for room: Dictionary in OnlineSession.free_lobby.get("rooms", []):
		if str(room.get("room_id", "")) == OnlineSession.free_race_room:
			room_name = str(room.get("name", category))
			# 札の色は、ロビーのカードと同じ（チケットが要るルームは、チケットの色）。
			var ticket := not str(room.get("needs_ticket", "")).is_empty()
			tags.append([str(room.get("tag", "")), OnlineFreeLobby.COLOR_TICKET_TAG if ticket else Color.html(str(room.get("tag_color", "#ffffff")))])
	var stage: String = {OnlineProtocol.STAGE_SEMI: "準決勝", OnlineProtocol.STAGE_FINAL: "決勝"}.get(OnlineSession.free_race_stage, "")
	if not stage.is_empty():
		tags.append([stage, COLOR_KIND_ONLINE])
	return {"kind": ["オンラインフリー対戦", COLOR_KIND_ONLINE], "tags": tags, "title": "%s　%s" % [room_name, distance]}


## スタート前の見せ方の上の帯に出す名前。VTRは、見ているのがVTRと分かるよう、「VTR観戦」の札を先頭に足す（レース中の右上の札には出さない）。
func _pre_race_label() -> Dictionary:
	var label := race_label()
	if _replay:
		(label["tags"] as Array).push_front(["VTR観戦", MenuStyle.COLOR_ACCENT])
	return label


## スタート前の見せ方の途中か。
func _is_showing_pre_race() -> bool:
	return _pre_race_show != null and is_instance_valid(_pre_race_show) and bool(_pre_race_show.call("is_running"))


## 入場の待ちが終わってから、カウントダウンを進める。見せ方の途中は、待つ。
func _update_before_start(delta: float) -> void:
	if _is_showing_pre_race():
		return
	if not _countdown_begun:
		_entry_wait_remaining -= delta
		# 入場の待ちが過ぎ、スタート前の準備も終わってから、カウントダウンへ進む
		# （準備で画面が止まっているあいだに、スタートしないように。準備が長引いても、毎コマここで確かめる）。
		if _entry_wait_remaining > 0.0 or _is_preparing():
			return
		delta = clampf(-_entry_wait_remaining, 0.0, delta)
		_entry_wait_remaining = 0.0
		_begin_start_countdown()
	_update_start_countdown(delta)


func _begin_start_countdown() -> void:
	_countdown_begun = true
	_start_countdown_remaining = LocalRaceMath.Config.number("start_countdown_seconds")
	_countdown_label.visible = false
	_start_countdown_view.call("show_count", _start_countdown_remaining)
	RaceAudio.play_countdown_start()
	if _replay_recording:
		_replay_tape.data["events"].append({"t": _replay_clock, "kind": "countdown"})


## 接触か押し合いが始まった瞬間だけ鳴らす。続いているあいだは、重ねて鳴らさない。
func _update_contact_audio() -> void:
	if _player == null:
		return
	var contact_count := int(_player.call("get_contact_count"))
	var in_push := bool(_player.call("is_in_push_contest"))
	if contact_sound_starts(_contact_sound_was_touching, contact_count, in_push):
		RaceAudio.play_contact()
	_contact_sound_was_touching = contact_count > 0 or in_push


static func contact_sound_starts(was_touching: bool, contact_count: int, in_push: bool) -> bool:
	return not was_touching and (contact_count > 0 or in_push)


func _update_start_countdown(delta: float) -> void:
	_start_countdown_remaining = maxf(_start_countdown_remaining - delta, 0.0)
	if _start_countdown_remaining > 0.0:
		_start_countdown_view.call("show_count", _start_countdown_remaining)
		return
	_race_started = true
	_start_gate.clear_after_start()
	# スタートの線も、ゲートと同じときに消す（周回でもう一度通る所に、残さない）。
	create_tween().tween_callback(_start_marker.hide).set_delay(StartGate.CLEAR_DELAY_S)
	if not _is_online_host():
		_telemetry_recorder.start(_race_distance_m)
	_start_countdown_view.call("show_start")
	_start_signal_remaining = 0.8
	for runner in _runners:
		runner.call("set_race_active", true)


func _update_start_signal(delta: float) -> void:
	if _start_signal_remaining <= 0.0:
		return
	_start_signal_remaining = maxf(_start_signal_remaining - delta, 0.0)
	if _start_signal_remaining <= 0.0:
		_countdown_label.visible = false


func _finalize_draft_tick() -> void:
	if _paused or _runners.is_empty():
		return
	# M5オンラインと同じく、移動後のゴール判定を先に確定する。
	# 着順とタイムを確定した後も、結果表示までは全員が接触・ドラフトを続ける。
	_maybe_start_player_finish_celebration()
	_check_finishes()
	_resolve_pushes()
	var snapshots: Array = []
	for runner in _runners:
		snapshots.append(runner.call("get_snapshot"))
	for index in _runners.size():
		var details: Dictionary = LocalRaceMath.calculate_draft_details(snapshots, index)
		_runners[index].call("apply_draft_details", details)
		_runners[index].call("apply_rear_assist_details", LocalRaceMath.calculate_rear_assist_details(snapshots, index))
		_runners[index].call("apply_contact_count", LocalRaceMath.lateral_contact_count(snapshots, index))
	_update_contact_audio()


## 横に動いて他の走者に重なった分を、押し合いの勝負で解く。位置が決まってから、ドラフトなどを計算する。
func _resolve_pushes() -> void:
	var entries: Array = []
	for runner in _runners:
		entries.append(runner.call("get_push_entry"))
	var result: Dictionary = LocalRaceMath.resolve_lateral_pushes(entries, get_process_delta_time())
	var offsets: Dictionary = result["offsets"]
	var contest: Array = result["contest_ids"]
	var lost: Array = result["lost_ids"]
	var diffs: Dictionary = result["diffs"]
	for index in _runners.size():
		var identifier := str(entries[index]["id"])
		_runners[index].call("apply_push_result", float(offsets.get(identifier, entries[index]["offset"])), identifier in contest, identifier in lost, int(diffs.get(identifier, 0)))


func _spawn_field() -> void:
	for child in _runners_root.get_children():
		child.queue_free()
	_runners.clear()
	_player = null
	_remote_runners.clear()
	_remote_inputs.clear()
	_runners_by_id.clear()
	_human_runners.clear()
	_cpu_sub_runners.clear()
	_online_view = not _replay and RaceSession.is_online_view()
	_brain = null if _online_view or _replay else BrainDriver.new(_track, _race_distance_m)
	# 出るのは、キャラが入っている枠だけ。スタートの位置は、枠の番号どおり（未選択の枠は、空けたまま）。
	var entries: Array = RaceSession.replay_data["header"]["entries"] if _replay else RaceSession.field_entries()
	var field_size := entries.size()
	for i in entries.size():
		var entry: Dictionary = entries[i]
		var pururin: Dictionary = entry["pururin"].duplicate(true) if _replay else PururinRosterConfig.pururin_by_id(str(entry["id"])).duplicate(true)
		# VTRの導入（パドックの体の写し）も、記録した見た目で作る。
		if _replay:
			pururin["look"] = (entry["look"] as Dictionary).duplicate(true)
		# オンラインで同じプルが何体もいるときは、走者ごとの番号（runner_id）で見分ける。
		var runner_id := str(entry.get("runner_id", entry["id"]))
		pururin["id"] = runner_id
		pururin["trainer_name"] = str(entry["trainer_name"]) if entry.has("trainer_name") else RaceSession.trainer_name_for(str(entry["id"]), bool(entry["player"]))
		var runner := Node3D.new()
		runner.name = "Runner%d" % (i + 1)
		runner.set_script(RunnerScript)
		# 体は、個体の見た目の設定から組み立てる（足元が走者の位置、正面が進む向き）。
		# 権威サーバーは受信した自作ファイルを開かない。走者の能力は上の pururin のまま。
		var visual_id := str(entry["id"])
		if not _online_view and DisplayServer.get_name() == "headless" and visual_id.begins_with("c-"):
			visual_id = str(load("res://scripts/config/pururin_maker_config.gd").values()["base_pururin"])
		var body := PururinBodyBuilder.build(entry["look"] if _replay else PururinLookConfig.look_for(visual_id), RaceSession.replay_data["header"]["look_config"] if _replay else PururinLookConfig.values())
		body.name = "Body"
		runner.add_child(body)
		_runners_root.add_child(runner)
		var is_player := bool(entry["player"])
		var start_gate := int(entry["gate"])
		var label: String = pururin["display_name"]
		# CPUの席（人でも通信ごしの人でもない）は、育てたCPUが、人と同じ入口で動かす。
		var brain_seat := not _replay and not _online_view and not is_player and int(entry.get("peer_id", 0)) == 0
		runner.call(
			"setup_for_race",
			_track,
			start_gate,
			LocalRaceMath.PLAYER_MAX_SPEED_KMH,
			is_player or brain_seat,
			label,
			pururin,
			_race_distance_m,
			field_size
		)
		if _replay:
			runner.set("puppet", true)
			runner.set("pre_start_input", false)
			runner.set_process(false)
			body.set_process(false)
		_runners.append(runner)
		_runners_by_id[runner_id] = runner
		var peer_id := int(entry.get("peer_id", 0))
		# オンラインのゲーム側：全員、サーバーから届いた状態を映すだけ。自分の番号の走者が、この画面の「自分」。
		if _online_view:
			runner.set("puppet", true)
			if peer_id != 0:
				_human_runners[runner] = true
			is_player = peer_id == RaceSession.online_view_peer_id()
			peer_id = 0
		if brain_seat:
			_hand_to_brain(runner, str(entry.get("trainer_id", "")))
		# 通信ごしの人（オンラインのサーバーだけ）：操作は通信で受け取る。この画面の「自分」にはしない。
		elif peer_id != 0:
			runner.set("remote_controlled", true)
			runner.call("set_drive_level", LocalRaceMath.Config.number("player_start_drive_level"))
			# サーバーの端末に、走者ごとの1秒おきの診断の文を流さない。
			runner.set("_drive_diagnostic_log_remaining", INF)
			_remote_runners[peer_id] = runner
			_online_host = true
			_remote_inputs[peer_id] = {"line": 0.0, "notch": 0.0, "brake": false}
		elif is_player:
			_player = runner
			# 自分のぷるりんの足元に、光る目印を付ける（集団の中でも、自分が分かるように）。
			var marker := MeshInstance3D.new()
			marker.set_script(PlayerGroundMarker)
			runner.add_child(marker)
			if _camera:
				if _camera.has_method("set_follow_target"):
					_camera.call("set_follow_target", runner)
				_camera.set("overview_ortho_size", 560.0)
				_camera.set("overview_height", 500.0)
	# 観戦モード（ユーザーの枠をCPUに替えた）：カメラは、その枠の子を追う（L1・R1 で、ほかの子へ替えられる）。
	if _player == null and not _online_view and not _online_host and (RaceSession.is_spectating() or _replay) and _camera != null and _camera.has_method("set_follow_target"):
		for runner: Node3D in _runners:
			if int(runner.get("gate_index")) == (int(RaceSession.replay_data["header"]["user_gate"]) if _replay else RaceSession.user_slot()):
				_camera.call("set_follow_target", runner)
		_camera.set("overview_ortho_size", 560.0)
		_camera.set("overview_height", 500.0)


# ---------------------------------------------------------------- オンラインのゲーム側

## オンラインのゲーム側の1コマ。走りは計算しない。操作を送り、届いた状態で、音と表示だけを進める。
func _process_online_view(delta: float) -> void:
	_celebration.advance(delta)
	_send_online_input(delta)
	_update_start_signal(delta)
	_update_goal_gate()
	if _race_started and not _race_over:
		_update_heartbeat_audio(delta)
	_update_hud()


## 今の操作（ライン・ノッチ・ブレーキ）を、変わったときと、決めた間ごとに、サーバーへ送る。
func _send_online_input(delta: float) -> void:
	if _player == null or _race_over:
		return
	var input := {"line": 0.0, "notch": 0.0, "brake": false}
	# スタート前の見せ方の間は、ノッチ・ブレーキなどを送らない（出走表のカーソルの上下が、ノッチに届かないように）。
	if not _paused and not _is_showing_pre_race():
		input = {
			"line": float(_player.call("_read_steer_axis")),
			"notch": float(_player.call("_read_drive_axis")),
			"brake": RaceControllerInput.brake_pressed(),
		}
	_online_input_age_s += delta
	if input != _online_sent_input or _online_input_age_s >= ONLINE_INPUT_RESEND_S:
		if _online_client.send(OnlineProtocol.INPUT, input):
			_online_sent_input = input
			_online_input_age_s = 0.0


func _on_online_message(data: Dictionary) -> void:
	if _free_waiting:
		# セッションが保存した分を一度だけ受け取る（切り替え中に届いた分も含む）。
		_update_free_waiting()
		return
	match str(data["t"]):
		OnlineProtocol.RACE_STATE: _apply_online_state(data)
		OnlineProtocol.RACE_RESULT: _apply_online_result(data)
		# サーバーがレースを片づけた（結果から決めた秒数がたった・全員が出た）：部屋へ戻る。
		OnlineProtocol.RACE_END: _leave_online_race()
		# オンラインフリー対戦で1位になって、チケットをもらった：そのぷるりんに覚えさせて、結果の板に出す。
		OnlineProtocol.FREE_TICKET: _apply_free_ticket(data)
		# 本戦の知らせ（決勝に進んだ・敗退・優勝など）：結果の板に出す。
		OnlineProtocol.FREE_NOTICE: _show_free_notice(str(data.get("text", "")))


## 届いたレースの状態を、走者と表示に入れる。
func _apply_online_state(data: Dictionary) -> void:
	for state: Dictionary in data["runners"]:
		var runner: Node3D = _runners_by_id.get(str(state["id"]))
		if runner == null:
			continue
		runner.call("apply_online_state", state)
		# 人が抜けて、サーバーのCPUが代わりに走りだした：その時点から「CPU（代わり）」の札にする。
		if bool(state.get("cpu", false)) and _human_runners.has(runner):
			_cpu_sub_runners[runner] = true
		if runner == _player and not _race_over:
			_play_online_own_sounds(state)
	# 結果の板を出したあとも、走者の位置は映し続ける（ゴール後に流して走るのが見える）。時計と表示は、止めたまま。
	if _race_over:
		return
	_race_elapsed = float(data["elapsed"])
	if _race_started:
		return
	# サーバーが待つのをやめたら、見せ方は ④ から先へ（もう始まっていれば、すぐ終える）。
	_online_hold_released = not bool(data["hold"])
	if _is_showing_pre_race():
		_pre_race_show.set("show_waiting", _online_ready_sent and bool(data["hold"]))
		if bool(data["started"]) or float(data["countdown"]) > 0.0:
			_pre_race_show.call("finish_now")
	if bool(data["started"]):
		_race_started = true
		_start_gate.clear_after_start()
		create_tween().tween_callback(_start_marker.hide).set_delay(StartGate.CLEAR_DELAY_S)
		_countdown_label.visible = false
		_start_countdown_view.call("show_start")
		_start_signal_remaining = 0.8
		for runner in _runners:
			runner.call("set_race_active", true)
	elif bool(data["hold"]):
		# 見せ方の途中は、見せ方の文で知らせる（下の文は出さない）。
		_countdown_label.visible = not _is_showing_pre_race()
		_countdown_label.text = "みんなの準備を待っています…"
		_online_countdown_shown = false
	elif float(data["countdown"]) > 0.0:
		_start_countdown_remaining = float(data["countdown"])
		if not _online_countdown_shown:
			_online_countdown_shown = true
			RaceAudio.play_countdown_start()
			# VTR：カウントダウンを数えている印と、始まりのできごと。
			if not _countdown_begun:
				_countdown_begun = true
				if _replay_recording:
					_replay_tape.data["events"].append({"t": _replay_clock, "kind": "countdown"})
		_countdown_label.visible = false
		_start_countdown_view.call("show_count", float(data["countdown"]))
	else:
		# 入場の待ちのあいだは、何も出さない。
		_countdown_label.visible = false
		_start_countdown_view.call("hide_all")


## 自分の走者の状態の変わり目で、音を鳴らす（ノッチ・ダッシュ・ブースト・ゴール）。
func _play_online_own_sounds(state: Dictionary) -> void:
	var previous := _online_previous_own
	_online_previous_own = state
	if previous.is_empty():
		return
	match RunnerScript.notch_sound_key(float(previous["notch"]), float(state["notch"])):
		"notch_up": UIAudio.play_notch_up()
		"notch_down": UIAudio.play_notch_down()
	if float(state["dash_ratio"]) > float(previous["dash_ratio"]):
		RaceAudio.play_dash()
	if int(state["boost_uses_left"]) < int(previous["boost_uses_left"]):
		RaceAudio.play_boost()
	if bool(state["finished"]) and not bool(previous["finished"]):
		if int(state["finish_order"]) == 1:
			_start_player_finish_celebration(true)
			RaceAudio.play_player_first_goal()
		else:
			RaceAudio.play_player_finish_bell()


## 届いた着順を走者に入れて、着順の板を出す。
func _apply_online_result(data: Dictionary) -> void:
	if _race_over:
		return
	for row: Dictionary in data["rows"]:
		var runner: Node3D = _runners_by_id.get(str(row["id"]))
		if runner != null:
			runner.call("mark_finished", int(row["place"]), float(row["time"]), bool(row.get("cut_off", false)))
	_show_results()


## オンラインのレースをやめたときに戻る所の名前（フリー対戦はロビー、ともだち対戦は部屋の待機室）。
static func online_return_place() -> String:
	return "ロビー" if OnlineSession.free_mode else "待機室"


## オンラインフリー対戦の結果の板に、このあとの選択を足す：走ったルームのエントリーを、続けて呼ばれる・保留・取り消す
## （はじめは、続けて呼ばれる）、優先をいちばん前にするか、そのルームの画面に残るか・ロビーへ戻るか。
func _build_free_after_choice() -> void:
	var box: VBoxContainer = _result_panel.get_node("ResultBox")
	var buttons: Control = box.get_node("ResultButtons")
	# 選ぶ欄のぶん背が高くなるので、着順の行と間を詰めて、画面の上下にすき間を残す。
	_result_board.set("row_height", FREE_RESULT_ROW_HEIGHT)
	box.add_theme_constant_override("separation", 8)
	var choice := VBoxContainer.new()
	choice.name = "FreeAfter"
	choice.add_theme_constant_override("separation", 8)
	box.add_child(choice)
	box.move_child(choice, buttons.get_index())
	var room_name := ""
	for room: Dictionary in OnlineSession.free_lobby.get("rooms", []):
		if str(room["room_id"]) == OnlineSession.free_race_room:
			room_name = str(room["name"])
			_free_final = str(room.get("kind", "")) == "final"
	_free_notice_label = MenuStyle.label("", 19, RaceHud.COLOR_GOLD)
	_free_notice_label.name = "FreeNotice"
	_free_notice_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	_free_notice_label.visible = false
	choice.add_child(_free_notice_label)
	if not _free_final:
		_build_free_entry_choice(choice, room_name)
	_result_stay_button = MenuStyle.pill_button("このルームに残る", "quiet", 20, true)
	_result_stay_button.name = "ResultStayButton"
	_result_stay_button.custom_minimum_size = Vector2(0.0, 56.0)
	_result_stay_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_result_stay_button.pressed.connect(_leave_free_race.bind(true))
	UIAudio.bind_button_sound(_result_stay_button, "confirmation")
	buttons.add_child(_result_stay_button)
	buttons.move_child(_result_stay_button, 0)
	_result_stay_button.focus_neighbor_right = _result_stay_button.get_path_to(_result_return_button)
	_result_return_button.focus_neighbor_left = _result_return_button.get_path_to(_result_stay_button)


## ふつうのルームの、エントリーの続け方（続けて呼ばれる・保留・取り消す、優先をいちばん前に）。
func _build_free_entry_choice(choice: VBoxContainer, room_name: String) -> void:
	choice.add_child(MenuStyle.label("このあと「%s」のエントリーは" % room_name, 17, MenuStyle.COLOR_DIM))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	choice.add_child(row)
	var group := ButtonGroup.new()
	for option: Array in [[OnlineProtocol.FREE_AFTER_ON, "続けて呼ばれる"], [OnlineProtocol.FREE_AFTER_HOLD, "保留にする"], [OnlineProtocol.FREE_AFTER_OFF, "取り消す"]]:
		var button := MenuStyle.pill_button(option[1], "tab", 17, true)
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(0.0, 44.0)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.add_theme_stylebox_override("pressed", MenuStyle.box(MenuStyle.COLOR_BUTTON_ON))
		button.add_theme_stylebox_override("hover_pressed", MenuStyle.box(MenuStyle.COLOR_BUTTON_ON))
		# 3つ並べても、字（「続けて呼ばれる」）が隣のボタンに隠れないように、左右の余白を小さくする。
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			var box := button.get_theme_stylebox(state).duplicate() as StyleBox
			box.content_margin_left = FREE_AFTER_BUTTON_MARGIN
			box.content_margin_right = FREE_AFTER_BUTTON_MARGIN
			button.add_theme_stylebox_override(state, box)
		UIAudio.bind_button_sound(button, "confirmation")
		row.add_child(button)
		_free_after_buttons[option[0]] = button
	(_free_after_buttons[OnlineProtocol.FREE_AFTER_ON] as Button).button_pressed = true
	_free_after_top = CheckBox.new()
	_free_after_top.text = "優先の順番を、いちばん前にする"
	_free_after_top.add_theme_font_size_override("font_size", 17)
	UIAudio.bind_button_sound(_free_after_top, "confirmation")
	choice.add_child(_free_after_top)


func _apply_free_ticket(data: Dictionary) -> void:
	OwnedPururins.add_ticket(str(data.get("uid", "")), str(data.get("ticket_id", "")), str(data.get("name", "")), int(data.get("expires_unix", 0)))
	_show_free_notice("「%s」をもらいました！" % str(data.get("name", "")))


## 結果の板に、フリー対戦の知らせを出す（前の知らせに、行を足す）。
func _show_free_notice(text: String) -> void:
	if _free_notice_label == null or text.is_empty():
		return
	_free_notice_label.text = text if _free_notice_label.text.is_empty() else _free_notice_label.text + "\n" + text
	_free_notice_label.visible = true


## オンラインフリー対戦の結果の板から出る：選んだことを OnlineSession に置いて（ロビーに戻ったら、サーバーへ送る）、ロビーへ。
## stay なら、ロビーに戻ったあと、走ったルームの画面を開く。
func _leave_free_race(stay: bool) -> void:
	_celebration.stop()
	OnlineSession.free_after = free_after_choice(stay)
	_leave_online_race()


## 結果の板で選んでいること（レースが終わる前に出たときは、空＝何も変えない）。
func free_after_choice(stay: bool) -> Dictionary:
	if not _race_over or OnlineSession.free_race_room.is_empty():
		return {}
	# 本戦では、エントリーの続け方は送らない（残るか戻るかだけ）。
	if _free_final or _free_after_buttons.is_empty():
		return {"room_id": OnlineSession.free_race_room, "stay": stay}
	var entry := OnlineProtocol.FREE_AFTER_ON
	for key: String in _free_after_buttons:
		if (_free_after_buttons[key] as Button).button_pressed:
			entry = key
	return {"room_id": OnlineSession.free_race_room, "entry": entry, "top": _free_after_top.button_pressed, "stay": stay}


## オンラインのレースの画面を出て、部屋の画面（フリー対戦なら、ロビー）へ戻る（つながりは、そのまま）。
func _leave_online_race() -> void:
	# 出ると決めたあとに届いた知らせ（レースの片づけなど）では、もう何もしない。
	if _online_left:
		return
	if _free_waiting:
		_leave_free_waiting()
		return
	_online_left = true
	# フリー対戦で、結果の板で選ぶ前に出た（サーバーが片づけた・ロビーへ戻るを押した）ら、そのとき選んでいたことを使う。
	if OnlineSession.free_mode and OnlineSession.free_after.is_empty():
		OnlineSession.free_after = free_after_choice(false)
	# 結果を見終わったことを、サーバーに知らせる（全員ぶんそろうと、決めた秒数を待たずに、次の準備へ進める）。
	if _online_client != null and is_instance_valid(_online_client):
		_online_client.send(OnlineProtocol.RACE_DONE)
	_celebration.stop()
	RaceSession.set_online_entries([])
	RaceSession.set_online_view(0)
	# オンラインフリー対戦から来たら、フリー対戦のロビーへ。ともだち対戦なら、部屋の画面へ。
	get_tree().change_scene_to_file(ONLINE_FREE_LOBBY_SCENE if OnlineSession.free_mode else ONLINE_LOBBY_SCENE)


# ---------------------------------------------------------------- オンラインのサーバー側

## 画面の無いサーバーの上では、見た目だけの処理を止める（走りの計算は、そのまま）。
## 止めるもの：走者の接触の光・表情・体の動き、体の部品の動き、カメラ、画面の部品（操作盤・仮想パッドなど）。
func _stop_presentation_for_server() -> void:
	# このPCをサーバーにしたとき、つないであるゲームパッドの操作が、サーバーの上のレースにも届く。
	# 受け取ると、結果の「戻る」が押されてサーバーごと別の画面へ切り替わったり、一時停止したりするので、受け取らない。
	set_process_unhandled_input(false)
	for runner in _runners:
		runner.set("presentation_enabled", false)
		var body := runner.get_node_or_null("Body")
		if body != null:
			body.process_mode = Node.PROCESS_MODE_DISABLED
	_camera.process_mode = Node.PROCESS_MODE_DISABLED
	$UI.process_mode = Node.PROCESS_MODE_DISABLED


## オンラインのサーバーの上のレースか。
func _is_online_host() -> bool:
	return _online_host


## レースの記録（あとで見返すためのファイル）に、今の状態を足す。サーバーの上では、記録しない（ファイルがたまり続けるため）。
func _record_telemetry_sample() -> void:
	if not _is_online_host():
		_telemetry_recorder.record_sample(_race_elapsed, _runners)


## 通信ごしの人の、今の操作を受け取る（オンラインのサーバーだけ）。その人の走者がいなければ、何もしない。
## line＝ライン（-1〜1）、notch＝ノッチの上げ下げ（-1〜1。押しているあいだの値）、brake＝ブレーキを押しているか。
func set_remote_input(peer_id: int, line: float, notch: float, brake: bool) -> void:
	if _remote_inputs.has(peer_id):
		_remote_inputs[peer_id] = {"line": line, "notch": notch, "brake": brake}


## 通信ごしの人が、ダッシュ（"dash"）かブースト（"boost"）を押した。使えたら true。
func trigger_remote_action(peer_id: int, action: String) -> bool:
	if _paused or not _race_started or not _remote_runners.has(peer_id):
		return false
	match action:
		"dash": return bool(_remote_runners[peer_id].call("trigger_dash"))
		"boost": return bool(_remote_runners[peer_id].call("trigger_boost"))
	return false


## 通信ごしの人の走者（いなければ null）。
func remote_runner(peer_id: int) -> Node3D:
	return _remote_runners.get(peer_id)


## 全員のレースの画面ができるまで、スタートへ向かう時計を止める（オンラインのサーバーだけ）。
func hold_start() -> void:
	_start_hold = true


func release_start_hold() -> void:
	_start_hold = false


func is_start_held() -> bool:
	return _start_hold


## 通信ごしの人が抜けた：その走者を、育てたCPUに任せる（オンラインのサーバーだけ）。性格は、その個体のトレーナー。
func release_remote_runner(peer_id: int) -> void:
	if not _remote_runners.has(peer_id):
		return
	var runner: Node3D = _remote_runners[peer_id]
	_remote_runners.erase(peer_id)
	_remote_inputs.erase(peer_id)
	runner.call("set_braking", false)
	var pururin: Dictionary = runner.get("_pururin")
	_hand_to_brain(runner, str(PururinRosterConfig.pururin_by_id(str(pururin.get("id", "")).split("#")[0]).get("trainer_id", "")))


## 走者を、育てたCPUで動かす。人と同じ入口（通信ごしの人と同じ扱い）で動かすので、走りの計算は人と同じ。
func _hand_to_brain(runner: Node3D, trainer_id: String) -> void:
	runner.set("remote_controlled", true)
	# 走者ごとの1秒おきの診断の文を流さない。
	runner.set("_drive_diagnostic_log_remaining", INF)
	if not bool(runner.call("is_race_active")):
		runner.call("set_drive_level", LocalRaceMath.Config.number("player_start_drive_level"))
	_brain.add_seat(runner, trainer_id)


## オンラインで配る、レースの今の状態。
func online_state() -> Dictionary:
	var runners: Array = []
	var humans: Array = _remote_runners.values()
	for runner in _runners:
		var state: Dictionary = runner.call("get_online_state")
		# 人が動かしていない（はじめからCPU・抜けてCPUに任せた）走者か。
		state["cpu"] = not humans.has(runner)
		runners.append(state)
	return {
		"elapsed": _race_elapsed,
		"started": _race_started,
		"entry_wait": maxf(_entry_wait_remaining, 0.0),
		"countdown": maxf(_start_countdown_remaining, 0.0),
		"hold": _start_hold,
		"over": _race_over,
		"runners": runners,
	}


## 着順の一覧（ゴールした順）。1体ぶん：走者のID、順位、タイム（秒）。
func online_result_rows() -> Array:
	var ordered: Array = _runners.duplicate()
	ordered.sort_custom(func(a, b): return a.call("get_finish_order") < b.call("get_finish_order"))
	var rows: Array = []
	for runner in ordered:
		rows.append({"id": str(runner.call("get_snapshot")["id"]), "place": int(runner.call("get_finish_order")), "time": float(runner.call("get_finish_time")), "cut_off": bool(runner.call("is_cut_off"))})
	return rows


## 画面の「自分」が、この画面のキー・パッドで動く走者か。
## ラボの観戦では、通信ごしに動く走者（育てるCPU）を「自分」として画面に出すので、ダッシュ・ブースト・ブレーキは届けない。
func _player_takes_input() -> bool:
	return _player != null and not bool(_player.get("remote_controlled"))


func is_race_started() -> bool:
	return _race_started


func is_race_over() -> bool:
	return _race_over


## ヘッドレス統合シミュレーションが通常レースの生成済みランナーを再利用するための参照。
func get_runners_for_simulation() -> Array:
	return _runners.duplicate()


func _place_markers() -> void:
	if _track == null or _track.curve == null:
		return
	var goal_pose := CourseBuilder.route_pose(
		_track.curve, _race_route, _race_distance_m, LocalRaceMath.lap_length_m()
	)
	var goal_path := float(goal_pose.get("mainline_distance", LocalRaceMath.goal_path_m()))
	_place_line_marker(
		_goal_marker,
		goal_path,
		Color(0.95, 0.95, 0.95)
	)
	_goal_visual.place(_track, goal_path)
	_goal_visual.set_laps_to_go(GoalVisual.laps_to_go(_race_distance_m, LocalRaceMath.lap_length_m(), 0.0))
	_goal_visual.set_carpet_shown(_race_distance_m < LocalRaceMath.Config.number("goal_carpet_show_remaining_m"))
	_place_route_marker(_start_marker, 0.0, Color(0.2, 0.85, 0.45))
	_start_marker.visible = true
	_course_markers.place(
		_track, _race_route, _race_distance_m, LocalRaceMath.lap_length_m(),
		LocalRaceMath.Config.number("course_marker_sign_interval_m"),
		LocalRaceMath.Config.number("course_marker_sign_max_remaining_m"),
		LocalRaceMath.Config.number("course_marker_sign_visible_distance_m")
	)
	_update_launch_visual()
	_venue.place(_track, ($Ground as MeshInstance3D).get_surface_override_material(0), CourseBuilder.load_layout(), _race_route, RaceSession.is_course_only())
	# ブラウザ版では、太陽の影を出さない（白っぽくなるため）。
	SunShadow.apply($Sun as DirectionalLight3D)
	if RaceSession.is_course_only():
		# ウェブ版オフラインテスト：軽くするために、太陽の影を切る。
		($Sun as DirectionalLight3D).shadow_enabled = false
	# 重さを確かめる表示（コマ数など）は、景色のあり・なしに関係なく、どのレースにも置く。見せるのは、詳細表示（F3）のときだけ。
	if $UI.get_node_or_null("FpsLabel") == null:
		var fps_label := FpsLabel.new()
		fps_label.visible = _hud_label.visible
		$UI.add_child(fps_label)
	_start_gate.place(_track, _race_route, LocalRaceMath.lap_length_m())


## 走者の表情の部品を、スタート前の待ち時間のうちに、1コマに1つずつ作っておく。
## レース中やゴールの瞬間に初めて作ると、そこで画面が引っかかる（スマホのブラウザ版で目立つ）。
func _queue_face_preparation() -> void:
	_faces_to_prepare.clear()
	for runner in _runners:
		var body := runner.get_node_or_null("Body")
		if body == null:
			continue
		for expression: String in body.call("expression_names"):
			if not bool(body.call("is_expression_prepared", expression)):
				_faces_to_prepare.append([body, expression])


## 1コマに、FACE_PREPARE_BUDGET_MS のあいだだけ作る（最低1つ）。速い機械では数コマで終わり、遅い機械でも、画面が止まらない。
func _prepare_next_face() -> void:
	var started := Time.get_ticks_msec()
	while not _faces_to_prepare.is_empty():
		var next: Array = _faces_to_prepare.pop_front()
		if is_instance_valid(next[0]):
			(next[0] as Node).call("prepare_expression", str(next[1]))
		if Time.get_ticks_msec() - started >= FACE_PREPARE_BUDGET_MS:
			break


## スタート前の準備（コースを一度描いておく・表情の部品を作っておく）が、まだ終わっていないか。
func _is_preparing() -> bool:
	return not _faces_to_prepare.is_empty() or has_node("FirstDrawWarmup")


## オンライン：準備が終わったら、画面ができたことを、サーバーに1回だけ知らせる
## （全員ぶんそろうと、スタートへ向かう時計が動き出す。準備の途中で知らせると、止まっているあいだにレースが始まる）。
func _send_online_ready_when_prepared() -> void:
	# 見せ方の ④（ゲートに並ぶ）のカメラが回り終わってから知らせる（見せ方を最後まで見て、後ろからの画面でノッチを選ぶ時間が残るように）。
	if _online_ready_sent or _is_preparing() or (_is_showing_pre_race() and not bool(_pre_race_show.call("is_lineup_done"))):
		return
	_online_ready_sent = true
	_online_client.send(OnlineProtocol.READY)


## コースの上の物を、スタート前に一度描いておく（ブラウザ版で、レース中に初めて映る物の所で止まらないように）。
func _warm_up_first_draw() -> void:
	_queue_face_preparation()
	if _track == null or _track.curve == null:
		return
	var points := _track.curve.get_baked_points()
	var center := Vector3.ZERO
	for point in points:
		center += point
	center /= maxf(float(points.size()), 1.0)
	var radius := 0.0
	for point in points:
		radius = maxf(radius, point.distance_to(center))
	var warmup := FirstDrawWarmup.new()
	warmup.setup(_track.to_global(center), radius)
	add_child(warmup)


func _place_route_marker(node: MeshInstance3D, route_distance_m: float, color: Color) -> void:
	var pose := CourseBuilder.route_pose(
		_track.curve, _race_route, route_distance_m, LocalRaceMath.lap_length_m()
	)
	if pose.is_empty():
		return
	var box := BoxMesh.new()
	box.size = Vector3(15.0, 0.035, 0.12)
	node.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color * 1.2
	mat.emission_energy_multiplier = 2.0
	node.material_override = mat
	var basis := Basis.looking_at(pose["travel"], Vector3.UP)
	node.global_transform = _track.global_transform * Transform3D(
		basis, pose["position"] + Vector3.UP * 0.14
	)


func _update_launch_visual() -> void:
	if _launch_visual == null:
		return
	var segments: Array = _race_route.get("segments", [])
	if segments.is_empty() or str(segments[0].get("type", "")) != "straight":
		_launch_visual.visible = false
		return
	var launch_length := float(segments[0].get("distance_m", 0.0))
	var join_pose := CourseBuilder.route_pose(
		_track.curve, _race_route, launch_length, LocalRaceMath.lap_length_m()
	)
	var mesh := BoxMesh.new()
	mesh.size = Vector3(15.0, 0.12, launch_length)
	_launch_visual.mesh = mesh
	# 助走の直線は、コースと同じ土の素材で塗る。
	_launch_visual.material_override = ($TrackPath/TrackRibbon as CSGPolygon3D).material
	_launch_visual.visible = true
	var travel: Vector3 = join_pose["travel"]
	var center: Vector3 = join_pose["position"] - travel * (launch_length * 0.5)
	_launch_visual.global_transform = _track.global_transform * Transform3D(
		Basis.looking_at(travel, Vector3.UP), center + Vector3.UP * 0.02
	)


func _place_line_marker(node: MeshInstance3D, path_d: float, color: Color) -> void:
	var xf: Transform3D = _track.curve.sample_baked_with_rotation(path_d)
	var travel := -xf.basis.z
	travel.y = 0.0
	if travel.length_squared() < 1e-8:
		travel = Vector3(0.0, 0.0, -1.0)
	else:
		travel = travel.normalized()
	var box := BoxMesh.new()
	# X = コース横断、Z = 進行方向の幅を持つ、地面より上の帯。
	box.size = Vector3(15.0, 0.035, 0.12)
	node.mesh = box
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color * 1.2
	mat.emission_energy_multiplier = 2.0
	node.material_override = mat
	var basis := Basis.looking_at(travel, Vector3.UP)
	node.global_transform = _track.global_transform * Transform3D(
		basis,
		xf.origin + Vector3.UP * 0.14
	)


func _share_snapshots() -> void:
	var snaps: Array = []
	for r in _runners:
		snaps.append(r.call("get_snapshot"))
	for index in _runners.size():
		var others: Array = []
		for other_index in snaps.size():
			if other_index != index:
				others.append(snaps[other_index])
		_runners[index].call("set_others_snapshot", others)


func _check_finishes() -> void:
	if _race_over:
		return
	# 同じtickで到達した走者は、生成順ではなく補間した通過時刻で着順を決める。
	var crossings: Array = []
	for r in _runners:
		if r.call("is_finished"):
			continue
		if LocalRaceMath.has_finished(r.call("get_race_progress"), _race_distance_m):
			var lead_s: float = r.call("get_finish_crossing_lead_s", _race_distance_m)
			crossings.append({
				"runner": r,
				"time": maxf(_race_elapsed - lead_s, 0.0),
				"id": str(r.call("get_snapshot").get("id", "")),
			})
	crossings.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if not is_equal_approx(float(a["time"]), float(b["time"])):
			return float(a["time"]) < float(b["time"])
		return str(a["id"]) < str(b["id"])
	)
	for crossing: Dictionary in crossings:
		_finish_count += 1
		crossing["runner"].call("mark_finished", _finish_count, float(crossing["time"]))
		if _finish_count == 1:
			_start_final_stretch_fade_out()
		# 紙吹雪とスローは、ユーザーのぷるりんが1位でゴールしたときだけ出す。
		if _finish_count == 1 and crossing["runner"] == _player:
			_start_player_finish_celebration(true)
			RaceAudio.play_player_first_goal()
		# ユーザー自身が2位以下でゴールしたときも、ゴール線を通ったことは音で知らせる。
		elif crossing["runner"] == _player:
			RaceAudio.play_player_finish_bell()
		elif _finish_count == 1 and _player != null:
			var remaining := _race_distance_m - float(_player.call("get_race_progress"))
			RaceAudio.play_other_leader_finish(remaining, _race_distance_m)
	_cut_off_unfinished()
	var all_done := true
	for r in _runners:
		if not r.call("is_finished"):
			all_done = false
			break
	if all_done and not _results_pending:
		_results_pending = true
		_results_wait_remaining = result_wait_seconds(_race_elapsed - float(_player.call("get_finish_time")) if _player != null else RESULT_WAIT_AFTER_PLAYER_S)


## 1着のゴールから決めた秒数（local_race.json の finish_cutoff_after_winner_s）がたったら、
## まだゴールしていない走者に、進んでいる順で着順を付けて打ち切る（タイムは、打ち切った時刻）。
func _cut_off_unfinished() -> void:
	if _finish_count == 0:
		return
	var winner_time := INF
	var left: Array = []
	for r in _runners:
		if r.call("is_finished"):
			winner_time = minf(winner_time, float(r.call("get_finish_time")))
		else:
			left.append(r)
	if left.is_empty() or _race_elapsed - winner_time < finish_cutoff_after_winner_s():
		return
	left.sort_custom(func(a, b) -> bool: return float(a.call("get_race_progress")) > float(b.call("get_race_progress")))
	for r in left:
		_finish_count += 1
		r.call("mark_finished", _finish_count, _race_elapsed, true)


static func finish_cutoff_after_winner_s() -> float:
	return LocalRaceMath.Config.number("finish_cutoff_after_winner_s")


## 直前に首位なら、ゴール線を越える約8m前から紙吹雪を見せ始める。
func _maybe_start_player_finish_celebration() -> void:
	if _celebration.has_played() or _player == null or bool(_player.call("is_finished")):
		return
	var remaining := _race_distance_m - float(_player.call("get_race_progress"))
	if should_start_player_finish_celebration(remaining, _live_place(_player)):
		_start_player_finish_celebration(false)


static func should_start_player_finish_celebration(remaining_m: float, live_place: int) -> bool:
	return live_place == 1 and remaining_m <= CELEBRATION_EARLY_TRIGGER_M


func _start_player_finish_celebration(start_slow_motion: bool) -> void:
	if _replay_recording and not _celebration.has_played():
		_replay_tape.data["events"].append({"t": _replay_clock, "kind": "celebration", "id": str(_player.call("get_snapshot")["id"])})
	var travel := -_goal_marker.global_transform.basis.z
	travel.y = 0.0
	# ウェブ版オフラインテストでは、紙ふぶきを出さない（スマホのブラウザでとても重いため）。スローの演出は、そのまま。
	_celebration.play(null if RaceSession.is_course_only() else _track, _goal_marker.global_position, 15.0, travel, start_slow_motion)


## 全員がゴールしてから、結果の板を出すまでの秒数。seconds_since_player_finish は、ユーザーがゴールしてからの秒数。
## 最後の走者のゴールから RESULT_WAIT_AFTER_LAST_S、ユーザーのゴールから RESULT_WAIT_AFTER_PLAYER_S の、遅いほうまで待つ。
static func result_wait_seconds(seconds_since_player_finish: float) -> float:
	return maxf(RESULT_WAIT_AFTER_LAST_S, RESULT_WAIT_AFTER_PLAYER_S - seconds_since_player_finish)


func _update_hud() -> void:
	# 観戦モードでは、カメラで見ている子の操作盤と順位表を出す。
	if _player == null and _hud_runner() == null:
		return
	_update_race_hud()
	# 詳細表示（F3）の文字は、見えているときだけ作る（毎コマ作ると、見えていなくても重い）。
	if _hud_label.visible and _player != null:
		_update_detail_text()


## 詳細表示（F3）の文字を作る。
func _update_detail_text() -> void:
	if not _race_started:
		_hud_label_right.text = ""
		var notch_hint := "カウント中に↑↓で開始出力を選択" if _entry_wait_remaining <= 0.0 else "↑↓で開始出力を選択"
		_hud_label.text = "\n".join(PackedStringArray([
			"開始出力 %+d" % int(roundi(_player.call("get_drive_level"))),
			notch_hint,
			"Esc＝メニュー",
		]))
		return
	var order := _live_place(_player)
	var prog: float = _player.call("get_race_progress")
	var cur: float = _player.call("get_actual_speed")
	var output_speed: float = _player.call("get_current_speed")
	var lines := PackedStringArray([
		"順位 %d／%d" % [order, _runners.size()],
		"残り %.0fm" % maxf(_race_distance_m - prog, 0.0),
	])
	var effective_stats: Dictionary = _player.call("get_effective_stats")
	lines.append("出力 %+d" % int(roundi(_player.call("get_drive_level"))))
	if effective_stats.has("top_speed") and effective_stats.has("acceleration"):
		lines.append("最高速 有効%d　自然到達 %.1fkm/h" % [effective_stats["top_speed"], _player.call("get_natural_top_speed")])
		lines.append("加速 有効%d　加速応答 ×%.2f" % [effective_stats["acceleration"], _player.call("get_acceleration_response_multiplier")])
	if effective_stats.has("aero"):
		lines.append("空力 有効%d　抵抗補正 x%.2f" % [
			effective_stats["aero"],
			LocalRaceMath.aero_air_resistance_multiplier(int(effective_stats["aero"])),
		])
	lines.append("心拍 %.0f/%.0f" % [
		_player.call("get_heart_rate_bpm"),
		LocalRaceMath.Config.number("heart_rate_normal_max_bpm"),
	])
	lines.append("200超過 負荷 %.1fs　推進効率 %.0f%%" % [
		_player.call("get_heart_overage_exposure"),
		_player.call("get_propulsion_efficiency") * 100.0,
	])
	lines.append("体力 %.1f / %.1fL（%.0f%%）" % [
		_player.call("get_stamina"),
		_player.call("get_stamina_capacity_l"),
		_player.call("get_stamina_ratio") * 100.0,
	])
	lines.append_array(_drive_diagnostic_hud_lines(_player.call("get_drive_diagnostics")))
	lines.append_array(DraftHudFormatter.status_lines(
		# ローカルは速度上限を直接上げず、空気抵抗軽減で自然に速度が伸びる。
		_player.call("get_draft_status"), LocalRaceMath.draft_response_reference_p(), false, true, true
	))
	var draft_status: Dictionary = _player.call("get_draft_status")
	lines.append("押し合い %s" % ("発生中（負荷x%.2f）" % float(_player.call("get_push_load_multiplier")) if _player.call("is_in_push_contest") else "なし"))
	lines.append("ダッシュ %s　ブースト %dpt 残り%d回　推進力x%.2f" % ["効果中" if _player.call("is_dash_active") else "なし", int(roundf(float(_player.call("get_boost_points")))), int(_player.call("get_boost_uses_left")), float(_player.call("get_drive_boost_multiplier"))])
	lines.append("横移動 負荷 心拍+%.1fbpm/s 体力-%.3fL/s" % [_player.call("get_lateral_move_heart_load_bpm_per_s"), _player.call("get_lateral_move_stamina_load_l_per_s")])
	lines.append("接触 %d人　負荷 心拍+%.1fbpm/s 体力-%.3fL/s" % [_player.call("get_contact_count"), _player.call("get_contact_heart_load_bpm_per_s"), _player.call("get_contact_stamina_load_l_per_s")])
	lines.append("操作性 有効%d　ライン移動 x%.2f" % [int(effective_stats.get("handling", 5)), _player.call("get_handling_steer_multiplier")])
	lines.append("後方支援 空気抵抗 -%.1f%%" % (float(draft_status.get("rear_assist_air_factor", 0.0)) * 100.0))
	lines.append("速度 実際 %.0f／出力上 %.0fkm/h" % [cur, output_speed])
	lines.append("タイム %s" % LocalRaceMath.format_race_time(_race_elapsed))
	lines.append("Esc＝メニュー")
	# 前半を1列目、後半を2列目に出す。
	var left_count := ceili(lines.size() * 0.5)
	_hud_label.text = "\n".join(lines.slice(0, left_count))
	_hud_label_right.text = "\n".join(lines.slice(left_count))


## 詳細表示（F3）の診断の、置き場所。画面の下寄り、まん中より右に2列（左は、操作盤と順位表が使う）。
const DETAIL_BOTTOM_MARGIN := 40.0
const DETAIL_HEIGHT := 248.0
const DETAIL_CENTER_OFFSET := 232.0
const DETAIL_MIN_LEFT := 498.0


## 診断の1列目の左はし。
static func detail_left(screen_width: float) -> float:
	return maxf(screen_width * 0.5 + DETAIL_CENTER_OFFSET, DETAIL_MIN_LEFT)


## 詳細表示（診断数値・操作ガイド）の配置。診断は、画面のまん中より右に2列。ガイドは右上に縦並び。
func _layout_overlay_labels() -> void:
	var outline := Color(0.03, 0.05, 0.1, 0.9)
	var column_width := 320.0
	for label: Label in [_hud_label, _hud_label_right]:
		label.anchor_top = 1.0
		label.anchor_bottom = 1.0
		label.offset_top = -(DETAIL_BOTTOM_MARGIN + DETAIL_HEIGHT)
		label.offset_bottom = -DETAIL_BOTTOM_MARGIN
		label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		label.clip_text = false
		label.add_theme_font_size_override("font_size", 13)
		label.add_theme_constant_override("line_spacing", -5)
		label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
		label.add_theme_color_override("font_outline_color", outline)
		label.add_theme_constant_override("outline_size", 5)
	var screen_width := get_viewport().get_visible_rect().size.x
	var first_left := detail_left(screen_width)
	# 狭い画面では、2列が画面の右端からはみ出さないよう、列の幅を縮める。
	column_width = minf(column_width, (screen_width - first_left - 16.0) * 0.5)
	_hud_label.offset_left = first_left
	_hud_label.offset_right = first_left + column_width
	_hud_label_right.offset_left = first_left + column_width
	_hud_label_right.offset_right = first_left + column_width * 2.0
	_guide_label.anchor_left = 1.0
	_guide_label.anchor_right = 1.0
	_guide_label.anchor_top = 0.0
	_guide_label.anchor_bottom = 0.0
	_guide_label.offset_left = -440.0
	_guide_label.offset_right = -16.0
	_guide_label.offset_top = 24.0
	_guide_label.offset_bottom = 300.0
	_guide_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_guide_label.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_guide_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_guide_label.add_theme_font_size_override("font_size", 15)
	_guide_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	_guide_label.add_theme_color_override("font_outline_color", outline)
	_guide_label.add_theme_constant_override("outline_size", 5)


## 操作盤の位置：画面の左上。
## 操作盤のノッチのゲージを囲む四角（画面の上の位置）。操作盤の NotchHintArea を、画面の大きさに直す。
func _notch_gauge_screen_rect() -> Rect2:
	var area := _heart_hud.get_node_or_null("NotchHintArea") as Control
	if area == null or _heart_hud_viewport.size.x <= 0:
		return Rect2()
	var factor := _heart_hud_view.size / Vector2(_heart_hud_viewport.size)
	var rect := area.get_global_rect()
	return Rect2(_heart_hud_view.position + rect.position * factor, rect.size * factor)


func _place_heart_hud() -> void:
	var screen := get_viewport().get_visible_rect().size
	# 絵は、画面の実際の点の細かさで描く（拡大してぼやけないように）。貼るときに、もとの大きさへ戻す。
	var zoom := maxf(get_viewport().get_stretch_transform().get_scale().x, 1.0)
	_heart_hud.call("set_scale_factor", zoom)
	var drawn_size := _heart_hud.custom_minimum_size.ceil()
	# 操作盤は、自分で、台の左上が絵の左上に来るように置く。
	_heart_hud_viewport.size = Vector2i(drawn_size)
	_heart_hud_view.size = drawn_size / zoom
	_heart_hud_view.position = HEART_HUD_MARGIN
	# 順位表は、操作盤のすぐ下。自分の行の色の帯の左はしを、操作盤の左はしにそろえる。
	_race_hud.set("standings_panel_width", _heart_hud_view.size.x)
	_race_hud.set("standings_origin", HEART_HUD_MARGIN + Vector2(RaceHud.STANDINGS_ROW_PAD, _heart_hud_view.size.y + STANDINGS_GAP))
	_heart_hud_drawn_msec = -1000000
	if _race_hud_viewport != null:
		# 順位表の絵は、画面いっぱい。画面の実際の点の細かさで描く。
		_race_hud_viewport.size = Vector2i((screen * zoom).ceil())
		_race_hud_viewport.size_2d_override = Vector2i(screen.ceil())
		_race_hud_view.position = Vector2.ZERO
		_race_hud_view.size = screen


func _update_race_hud() -> void:
	if _race_hud == null:
		return
	# ゴールした子は、ゴールしたコマで操作盤の表示を取っておく（あとで誰を見ても、ゴールした時の表示を出すため）。
	for runner in _runners:
		if bool(runner.call("is_finished")) and not _finish_hud_states.has(runner):
			var finish_state := _runner_hud_state(runner)
			finish_state["time_text"] = LocalRaceMath.format_race_time(float(runner.call("get_finish_time")))
			finish_state["time_s"] = float(runner.call("get_finish_time"))
			_finish_hud_states[runner] = finish_state
	# 操作盤に渡す値は、描き直すコマでだけ作る（順位表の値づくりなどが、毎コマだと重いため）。
	# 順位表を画面にそのまま出しているとき（ウェブ版オフラインテスト以外）は、今までどおり毎コマ。
	var now := Time.get_ticks_msec()
	var race_hud_due := _race_hud_viewport == null or float(now - _race_hud_drawn_msec) >= 1000.0 / RACE_HUD_UPDATES_PER_S
	var heart_hud_due := float(now - _heart_hud_drawn_msec) >= 1000.0 / HEART_HUD_UPDATES_PER_S
	if not race_hud_due and not heart_hud_due:
		return
	# 操作盤は、カメラで見ている子（自分も含む）の値を出す。操作するのは、いつも自分。
	var hud := _hud_runner()
	# ゴールした子は、ゴールした時点の表示で止める（あとで見返せるように）。順位表だけは、動かし続ける。
	var state: Dictionary = _finish_hud_states[hud].duplicate() if _finish_hud_states.has(hud) else _runner_hud_state(hud)
	state["standings"] = _hud_standings()
	if _race_hud_viewport == null:
		_race_hud.call("update_state", state)
	elif race_hud_due:
		# 順位表と操作盤は、同じコマで描き直さない（重いコマを作らないため）。
		_race_hud_drawn_msec = now
		_race_hud.call("update_state", state)
		_race_hud_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
		return
	if heart_hud_due:
		_heart_hud_drawn_msec = now
		_heart_hud.call("update_state", state)
		_heart_hud_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE


## その子の操作盤の値（進行バーと順位表は除く）。
func _runner_hud_state(hud: Node3D) -> Dictionary:
	var air_breakdown: Dictionary = hud.call("get_air_reduction_breakdown")
	var place := _live_place(hud) if _race_started else 0
	var style_id := str(hud.call("get_running_style_id"))
	var has_style := not style_id.is_empty()
	var attribute_id := str(hud.call("get_attribute_id"))
	var state := {
		"place": place,
		"player_name": str(hud.get("display_name")),
		# その走者のトレーナー名（出走の一覧で決めたもの）。ふつうは、登録したユーザーの名前。
		"trainer_name": str((hud.get("_pururin") as Dictionary).get("trainer_name", RaceSession.trainer_name_for(str(hud.call("get_snapshot")["id"]), true))),
		"style_group_index": PururinStatsMath.style_rank_group_index(style_id) if has_style else -1,
		"style_group_count": PururinStatsMath.rank_group_count() if has_style else 0,
		"style_rank_bonus": PururinStatsMath.rank_bonus(style_id, place, _runners.size()) if has_style and place > 0 else 0,
		"attribute_id": attribute_id,
		"attribute_color": Color.from_string(str(HudStatsConfig.values()["attributes"][attribute_id]["color"]), Color.WHITE) if not attribute_id.is_empty() else Color.WHITE,
		"field_size": _runners.size(),
		# ゴールしたら0（オンラインでは、届いた位置がゴールの少し手前のことがあるため）。
		"remaining_m": 0.0 if bool(hud.call("is_finished")) else maxf(_race_distance_m - float(hud.call("get_race_progress")), 0.0),
		"race_distance_m": _race_distance_m,
		"dash_ratio": hud.call("get_dash_time_ratio"),
		"boost_ratio": hud.call("get_boost_time_ratio"),
		"boost_points": hud.call("get_boost_points"),
		"boost_uses_left": hud.call("get_boost_uses_left"),
		"boost_max_uses": int(LocalRaceMath.Config.number("boost_max_uses")),
		"time_text": LocalRaceMath.format_race_time(_race_elapsed),
		"time_s": _race_elapsed,
		"speed_kmh": hud.call("get_actual_speed"),
		"notch": int(roundi(hud.call("get_drive_level"))),
		"notch_max": int(LocalRaceMath.DRIVE_LEVEL_MAX),
		"braking": hud.call("is_braking"),
		"fuel_ratio": hud.call("get_stamina_ratio"),
		"heart_bpm": hud.call("get_heart_rate_bpm"),
		# 鼓動の音が鳴っていないあいだ（スタート前・ゴール後）は、光らせない。
		# ほかの子を見ているときは、その子の心拍の速さで光らせる（音は自分のまま）。
		"heart_beat_phase": _hud_heart_phase(hud) if _race_started and not bool(hud.call("is_finished")) else 1.0,
		"heart_min_bpm": LocalRaceMath.Config.number("heart_rate_min_bpm"),
		"heart_normal_max_bpm": LocalRaceMath.Config.number("heart_rate_normal_max_bpm"),
		"heart_max_bpm": LocalRaceMath.Config.number("heart_rate_overheat_max_bpm"),
		"air_green": float(air_breakdown["aero_rear"]),
		"air_blue": float(air_breakdown["draft"]),
		# 操作盤（ハート型）の空力のゲージ：根本（黄）＝空力の能力の分、緑＝後方支援の分、青＝ドラフト。
		"air_base": float(air_breakdown["base"]),
		"air_rear": float(air_breakdown["rear"]),
		# 押し合い中か（体力の削られた分を赤く残す）と、押し負けているか（ハートが赤く震える）。
		"pushing": bool(hud.call("is_in_push_contest")),
		"push_lost": bool(hud.call("is_losing_push")),
		"countdown": not _race_started,
	}
	return state


## 操作盤に出す子。カメラで見ている子（操作を受け付けていないときは自分）。
func _hud_runner() -> Node3D:
	if not _camera_input_allowed() and _player != null:
		return _player
	var watched := _camera.get("_target") as Node3D
	if is_instance_valid(watched) and _runners.has(watched):
		return watched
	return _player


## 操作盤のハートの光る時刻。自分は鼓動の音に合わせ、ほかの子はその子の心拍の速さで数える。
func _hud_heart_phase(runner: Node3D) -> float:
	var bpm := float(runner.call("get_heart_rate_bpm"))
	if _replay:
		return fposmod(_replay_clock * bpm / 60.0, 1.0)
	if runner == _player:
		return RaceAudio.heartbeat_phase(bpm)
	return fposmod(Time.get_ticks_msec() / 1000.0 * bpm / 60.0, 1.0)


## 左上の順位表に出す全走者。今の順位の順（ゴール済みは着順で上）。
func _hud_standings() -> Array:
	var rows: Array = []
	# カメラで見ている「ほかの子」の行に、黄色い枠を付ける（頭の上の目印と同じ色）。
	var watched: Node3D = _camera.get("_target") as Node3D if _camera_input_allowed() else null
	for runner in _runners:
		# スタートまでは、枠順で並べる（順位の補正もまだ付けない）。
		var place := _live_place(runner) if _race_started else int(runner.get("gate_index")) + 1
		var style_id := str(runner.call("get_running_style_id"))
		var has_style := not style_id.is_empty()
		var finished := bool(runner.call("is_finished"))
		var condition := {"heart_bpm": float(runner.call("get_heart_rate_bpm")), "fuel_ratio": float(runner.call("get_stamina_ratio"))}
		if finished:
			# ゴールした行の心拍と体力は、ゴールした時点の数字で止める。
			if not _finish_standing_values.has(runner):
				_finish_standing_values[runner] = condition
			condition = _finish_standing_values[runner]
		rows.append({
			"place": place,
			"name": str(runner.get("display_name")),
			"color": _runner_color(runner),
			"player": runner == _player,
			"watched": runner == watched and runner != _player,
			"kind": control_kind(runner),
			"finished": finished,
			"finish_time": float(runner.call("get_finish_time")),
			"style_group_index": PururinStatsMath.style_rank_group_index(style_id) if has_style else -1,
			"style_group_count": PururinStatsMath.rank_group_count() if has_style else 0,
			"style_rank_bonus": PururinStatsMath.rank_bonus(style_id, place, _runners.size()) if has_style and _race_started else 0,
			"heart_bpm": float(condition["heart_bpm"]),
			"fuel_ratio": float(condition["fuel_ratio"]),
		})
	# 同じ順位（横並び）は、元の並びのままにする。
	for index in rows.size():
		rows[index]["index"] = index
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return a["place"] < b["place"] if a["place"] != b["place"] else a["index"] < b["index"])
	return rows


func _drive_diagnostic_hud_lines(diagnostics: Dictionary) -> PackedStringArray:
	var drive_contribution := float(diagnostics.get("drive_contribution_kmh_per_s", 0.0))
	var drive_label := "制動" if drive_contribution < 0.0 else "推進力"
	return PackedStringArray([
		"%s %+.2fkm/h/s" % [drive_label, drive_contribution],
		"転がり抵抗 %+.2fkm/h/s" % -float(diagnostics.get("rolling_resistance_kmh_per_s", 0.0)),
		"空気抵抗（二乗） %+.2fkm/h/s" % -float(diagnostics.get("air_resistance_kmh_per_s", 0.0)),
		"ドラフト軽減 %+.2fkm/h/s" % float(diagnostics.get("draft_air_reduction_kmh_per_s", 0.0)),
		"計算加速度 %+.2fkm/h/s" % float(diagnostics.get("total_acceleration_kmh_per_s", 0.0)),
	])


func _live_place(runner: Node3D) -> int:
	var my_prog: float = runner.call("get_race_progress")
	var my_finished: bool = runner.call("is_finished")
	var my_finish_order: int = runner.call("get_finish_order")
	var better := 0
	for r in _runners:
		if r == runner:
			continue
		var other_finished: bool = r.call("is_finished")
		if my_finished:
			# ゴール済み同士は、進捗ではなく確定した着順だけで比較する。
			if other_finished and r.call("get_finish_order") < my_finish_order:
				better += 1
			continue
		if other_finished:
			better += 1
			continue
		if r.call("get_race_progress") > my_prog + 0.001:
			better += 1
	return better + 1


func _show_results() -> void:
	_celebration.stop()
	RaceAudio.stop_final_stretch_ambience()
	RaceAudio.stop_heartbeat()
	if not _online_view and not _is_online_host():
		_telemetry_recorder.finalize(_race_elapsed, _runners)
	# 結果の板を出しても、走者は止めない。
	_race_over = true
	_pause_panel.visible = false
	_result_panel.visible = true
	# 結果の板と重ならないように、仮想パッドは引っ込める。
	_touch_controls.call("set_pad_shown", false)
	_result_board.call("set_rows", _result_rows())
	var label := race_label()
	var head := PackedStringArray([str(label["kind"][0])])
	for tag: Array in label["tags"]:
		head.append(str(tag[0]))
	head.append(str(label["title"]))
	_set_result_title("　".join(head))
	if _result_retry_button.visible:
		_result_retry_button.grab_focus()
	elif is_instance_valid(_result_stay_button) and _result_stay_button.visible:
		# オンラインフリー対戦：A を続けて押しても、ロビーへ飛ばず、ルームに残る側にする（ロビーへは B）。
		_result_stay_button.grab_focus()
	else:
		_result_return_button.grab_focus()
	RaceAudio.play_result_applause()


## オンラインで、その走者を誰が動かしているか（RaceHud の KIND_*）。オフラインは空（札を出さない）。
func control_kind(runner: Node3D) -> String:
	if not _online_view:
		return ""
	if _cpu_sub_runners.has(runner):
		return RaceHud.KIND_CPU_SUB
	return RaceHud.KIND_PLAYER if _human_runners.has(runner) else RaceHud.KIND_CPU


## 着順の表の中身。着順の順に、着順・名前・色・ユーザーかどうか・タイム。
func _result_rows() -> Array:
	var ordered: Array = _runners.duplicate()
	ordered.sort_custom(func(a, b): return a.call("get_finish_order") < b.call("get_finish_order"))
	var rows: Array = []
	for r in ordered:
		rows.append({
			"place": int(r.call("get_finish_order")),
			"name": str(r.get("display_name")),
			"trainer": str((r.get("_pururin") as Dictionary)["trainer_name"]),
			"kind": control_kind(r),
			"color": _runner_color(r),
			"player": r == _player,
			"time_text": "打ち切り" if bool(r.call("is_cut_off")) else LocalRaceMath.format_race_time(float(r.call("get_finish_time"))),
		})
	return rows


## 一時停止の板に、ゲームパッドのボタンのマークを付ける：STARTで開く・閉じる、Bでレースに戻る。
func _add_pause_marks() -> void:
	var title: Label = _pause_panel.get_node("PauseBox/PauseTitle")
	var font := title.get_theme_font("font")
	var text_width := font.get_string_size(title.text, HORIZONTAL_ALIGNMENT_LEFT, -1, title.get_theme_font_size("font_size")).x
	var start_mark := MenuStyle.mark("START", 22.0)
	start_mark.name = "StartMark"
	title.add_child(start_mark)
	start_mark.set_anchors_preset(Control.PRESET_CENTER)
	start_mark.offset_left = text_width * 0.5 + 12.0
	start_mark.offset_right = start_mark.offset_left + start_mark.custom_minimum_size.x
	start_mark.offset_top = -11.0
	start_mark.offset_bottom = 11.0
	MenuStyle.add_mark(_resume_button, "B", 24.0)


## 一時停止の板から開く操作ガイド。閉じると板へ戻り、レースは一時停止のまま。
func _add_pause_guide_button() -> void:
	var box := _pause_panel.get_node("PauseBox") as VBoxContainer
	_pause_guide_button = MenuStyle.pill_button("操作ガイド", "secondary", 20, true)
	_pause_guide_button.name = "PauseControlGuideButton"
	_pause_guide_button.custom_minimum_size = Vector2(0.0, 44.0)
	_pause_guide_button.pressed.connect(_open_control_guide_from_pause)
	UIAudio.bind_button_sound(_pause_guide_button, "confirmation")
	box.add_child(_pause_guide_button)
	box.move_child(_pause_guide_button, _pause_return_button.get_index())
	_resume_button.focus_neighbor_bottom = _resume_button.get_path_to(_pause_guide_button)
	_pause_guide_button.focus_neighbor_top = _pause_guide_button.get_path_to(_resume_button)
	_pause_guide_button.focus_neighbor_bottom = _pause_guide_button.get_path_to(_pause_return_button)
	_pause_return_button.focus_neighbor_top = _pause_return_button.get_path_to(_pause_guide_button)
	_pause_panel.offset_top = -150.0
	_pause_panel.offset_bottom = 150.0


## 一時停止の板の下のボタン。オンラインのレースの途中なら、いきなり抜けずに、確かめの板を出す。
func _on_pause_return_pressed() -> void:
	if _online_view and not _race_over:
		_show_quit_confirm(true)
		return
	_return_to_race_select()


## 確かめの板：「レースをやめますか」と、やめたあとどうなるかを出して、「やめて待機室へ」か「やめない」を選んでもらう。
func _build_quit_confirm() -> void:
	_quit_confirm_box = VBoxContainer.new()
	_quit_confirm_box.name = "QuitConfirmBox"
	_quit_confirm_box.visible = false
	_quit_confirm_box.add_theme_constant_override("separation", 12)
	_pause_panel.add_child(_quit_confirm_box)
	var title := Label.new()
	title.text = "レースをやめますか"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 24)
	_quit_confirm_box.add_child(title)
	var note := Label.new()
	note.text = "%sへ戻ります。\nあなたのプルは、CPUトレーナーが\n代わりに最後まで走ります。" % online_return_place()
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	note.add_theme_font_size_override("font_size", 16)
	note.add_theme_color_override("font_color", MenuStyle.COLOR_DIM)
	_quit_confirm_box.add_child(note)
	_quit_confirm_button = MenuStyle.pill_button("やめて%sへ" % online_return_place(), "quiet", 20, true)
	_quit_confirm_button.name = "QuitConfirmButton"
	_quit_confirm_button.custom_minimum_size = Vector2(0.0, 44.0)
	_quit_confirm_button.pressed.connect(_return_to_race_select)
	UIAudio.bind_button_sound(_quit_confirm_button, "back")
	_quit_confirm_box.add_child(_quit_confirm_button)
	_quit_cancel_button = MenuStyle.pill_button("やめない", "primary", 20, true)
	_quit_cancel_button.name = "QuitCancelButton"
	_quit_cancel_button.custom_minimum_size = Vector2(0.0, 44.0)
	_quit_cancel_button.pressed.connect(_show_quit_confirm.bind(false))
	UIAudio.bind_button_sound(_quit_cancel_button, "back")
	MenuStyle.add_mark(_quit_cancel_button, "B", 24.0)
	_quit_confirm_box.add_child(_quit_cancel_button)
	_quit_confirm_button.focus_neighbor_bottom = _quit_confirm_button.get_path_to(_quit_cancel_button)
	_quit_cancel_button.focus_neighbor_top = _quit_cancel_button.get_path_to(_quit_confirm_button)


## 確かめの板と、一時停止の板の中身を入れ替える。閉じたら「レースをやめて待機室へ」にカーソルを戻す。
func _show_quit_confirm(shown: bool, refocus: bool = true) -> void:
	if _quit_confirm_box == null:
		return
	_quit_confirm_box.visible = shown
	(_pause_panel.get_node("PauseBox") as Control).visible = not shown
	if not refocus:
		return
	# 間違えて押しても抜けないように、はじめのカーソルは「やめない」に置く。
	(_quit_cancel_button if shown else _pause_return_button).grab_focus()


func _open_control_guide_from_pause() -> void:
	if not _paused or is_instance_valid(_control_guide):
		return
	_guide_pad_was_shown = bool(_touch_controls.call("is_pad_shown"))
	_touch_controls.call("set_pad_shown", false)
	_touch_controls.set_process_input(false)
	_pause_panel.visible = false
	var guide := ControlGuide.new()
	guide.race_focus = true
	_control_guide = guide
	$UI.add_child(guide)
	guide.closed.connect(_on_control_guide_closed)


func _on_control_guide_closed() -> void:
	_control_guide = null
	if is_instance_valid(_touch_controls):
		_touch_controls.set_process_input(true)
		_touch_controls.call("set_pad_shown", _guide_pad_was_shown if not _race_over else false)
	_guide_pad_was_shown = false
	if _paused and not _race_over:
		_pause_panel.visible = true
		_pause_guide_button.grab_focus()


## 結果の板の見出し（何のレースか）。1行に収まるよう、長いときは字を小さくする（24から16まで）。
func _set_result_title(text: String) -> void:
	var title: Label = _result_panel.get_node("ResultBox/ResultTitle")
	title.text = text
	var width := (_result_panel.get_node("ResultBox") as Control).size.x
	var font := title.get_theme_font("font")
	var font_size := 24
	while font_size > 16 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
		font_size -= 1
	title.add_theme_font_size_override("font_size", font_size)


## 結果の板の中身を組む：見出しの下に飾りの線、着順の表、戻るボタン。
func _build_result_board() -> void:
	var box: VBoxContainer = _result_panel.get_node("ResultBox")
	var title: Label = box.get_node("ResultTitle")
	# 文字だけの着順（ResultLabel）は、この場面を土台にしているオンライン用の場面が使う。ローカルでは表を出すので隠す。
	(box.get_node("ResultLabel") as Label).visible = false
	title.add_theme_color_override("font_color", RaceHud.COLOR_GOLD)
	# 見出しは「着順」でなく、何のレースか（遊び方・ルームの札・区分と距離）。中身は結果を出すときに入れる。
	title.add_theme_font_size_override("font_size", 24)
	title.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	var line := ColorRect.new()
	line.color = Color(RaceHud.COLOR_GOLD, 0.7)
	line.custom_minimum_size = Vector2(0.0, 2.0)
	box.add_child(line)
	box.move_child(line, title.get_index() + 1)
	_result_board = RaceResultBoard.new()
	_result_board.name = "ResultBoard"
	box.add_child(_result_board)
	box.move_child(_result_board, line.get_index() + 1)
	# 板の大きさは固定。表は上から並べ、戻るボタンは、板の一番下に置く。
	var spacer := Control.new()
	spacer.name = "ResultSpacer"
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(spacer)
	box.move_child(spacer, _result_return_button.get_index())
	# 一番下に、ボタンを2つ横に並べる：「もう1回 同条件で」と「レース選択へ戻る」。
	var buttons := HBoxContainer.new()
	buttons.name = "ResultButtons"
	buttons.add_theme_constant_override("separation", 12)
	box.add_child(buttons)
	_result_retry_button = MenuStyle.pill_button("もう1回 同条件で", "primary", 20, true)
	_result_retry_button.name = "ResultRetryButton"
	_result_retry_button.custom_minimum_size = Vector2(0.0, 56.0)
	_result_retry_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_result_retry_button.pressed.connect(_retry_same_race)
	UIAudio.bind_button_sound(_result_retry_button, "confirmation")
	buttons.add_child(_result_retry_button)
	_replay_button = MenuStyle.pill_button("VTRを準備中", "quiet", 20, true)
	_replay_button.name = "ReplayButton"
	_replay_button.disabled = true
	_replay_button.visible = not RaceSession.is_online_view() and not RaceSession.has_online_entries() and not _replay
	_replay_button.pressed.connect(_watch_last_replay)
	box.add_child(_replay_button)
	box.move_child(_replay_button, buttons.get_index())
	_result_return_button.reparent(buttons)
	MenuStyle.style_pill_button(_result_return_button, "quiet", 20, 22, true)
	_result_return_button.custom_minimum_size = Vector2(0.0, 56.0)
	_result_return_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_result_retry_button.focus_neighbor_right = _result_retry_button.get_path_to(_result_return_button)
	_result_return_button.focus_neighbor_left = _result_return_button.get_path_to(_result_retry_button)


## 一時停止・結果の板を、メニューの画面と同じ見た目（縁つきの箱・太字の見出し・丸いボタン）にする。
func _style_boards() -> void:
	for panel: Control in [_pause_panel, _result_panel]:
		panel.add_theme_stylebox_override("panel", MenuStyle.panel_box(24.0, 20.0))
	for title: Label in [_pause_panel.get_node("PauseBox/PauseTitle") as Label, _result_panel.get_node("ResultBox/ResultTitle") as Label]:
		title.add_theme_font_override("font", MenuStyle.bold_font())
	MenuStyle.style_pill_button(_resume_button, "primary", 20, 22, true)
	MenuStyle.style_pill_button(_pause_return_button, "quiet", 20, 22, true)


func _set_paused(paused: bool) -> void:
	_paused = paused
	_camera.call("clear_pending_follow")
	_show_quit_confirm(false, false)
	# オンラインでは、レースはサーバーで進んでいるので、止めない（板を出すだけ）。
	if not _online_view:
		for r in _runners:
			r.call("set_paused", paused)
	if _race_over:
		_pause_panel.visible = false
		return
	_pause_panel.visible = paused
	if paused:
		_resume_button.grab_focus()


## 場面を抜けるときは、必ず速さをふつうに戻す（スローの最中にメニューへ戻っても、残さない）。
func _exit_tree() -> void:
	# 誰の上にも付いていない目印は、木に無いので、ここで片づける。
	if not _watch_marker.is_inside_tree():
		_watch_marker.free()
	if _replay:
		_replay_celebration.clear()
	else:
		_celebration.stop()
		if _replay_recording:
			_save_replay()
	RaceAudio.stop_final_stretch_ambience()
	RaceAudio.stop_heartbeat()
	RaceAudio.stop_race_oneshots()


## 同じ距離・同じ枠順・同じ顔ぶれで、もう1回走る（レース選択で決めた内容は、そのまま）。
## もう1回 同条件で：1回目と同じく、会場のパドック（出走表・ステータス・レース開始）から始め直す。
func _retry_same_race() -> void:
	_celebration.stop()
	RaceScenePreload.go(get_tree(), RaceScenePreload.PADDOCK_OFFLINE)


func _return_to_race_select() -> void:
	if _replay:
		RaceSession.replay_data = {}
		# VTR観戦の一覧から見たときは、一覧へ戻る。
		if not RaceSession.replay_return_scene.is_empty():
			var back := RaceSession.replay_return_scene
			RaceSession.replay_return_scene = ""
			get_tree().change_scene_to_file(back)
			return
	else:
		_celebration.stop()
	if _online_view:
		# レースの途中でやめるときは、待機室へ（走者は、サーバーでCPUトレーナーが代わりに走る）。
		if not _race_over and _online_client != null and is_instance_valid(_online_client):
			_online_client.send(OnlineProtocol.BACK, {"to": OnlineProtocol.BACK_TO_LOBBY})
		_leave_online_race()
		return
	RaceSession.mark_returning_from_race()
	get_tree().change_scene_to_file(RACE_SELECT_SCENE)


# ---------------------------------------------------------------- VTR（オフラインだけ）

func _runner_color(runner: Node3D) -> Color:
	if _replay:
		for entry: Dictionary in _replay_tape.data["header"]["entries"]:
			if int(entry["gate"]) == int(runner.get("gate_index")):
				return Color(str(entry["look"]["primary_color"]))
		assert(false, "VTRの出走表に、走者の枠がありません")
		return Color.MAGENTA
	return PururinVisualStyle.color_for_racer_id(str(runner.call("get_snapshot")["id"]))


func _replay_frame() -> Dictionary:
	var states: Array = []
	for runner in _runners:
		states.append(runner.call("get_online_state"))
	return {"t": _replay_clock, "elapsed": _race_elapsed, "counting": _countdown_begun, "countdown": _start_countdown_remaining, "started": _race_started, "over": _race_over, "gate_shown": _start_gate.is_out(), "start_marker_shown": _start_marker.visible, "runners": states}


## 自分のレースを記録するか（オフラインは全部、オンラインは自分が走るときだけ。サーバーは記録しない）。
func _records_replay() -> bool:
	return not _is_online_host() and (not _online_view or _player != null)


## VTRの一覧に出す見出し：日時・レースの名前・自分の子と順位・1着のタイム。
func _replay_summary() -> Dictionary:
	var label := race_label()
	var summary := {"format_version": ReplayTape.FORMAT_VERSION, "game_version": _replay_tape.data["game_version"], "created_unix": _replay_tape.data["created_unix"],
		"kind": label["kind"][0], "kind_color": label["kind"][1], "title": label["title"], "field_size": _runners.size(),
		"pururin": str(_player.get("display_name")) if _player != null else "", "place": -1, "winner_time": "", "finished": false}
	for row: Dictionary in _replay_tape.data["results"]:
		summary["finished"] = true
		if int(row["place"]) == 1:
			summary["winner_time"] = str(row["time_text"])
		if bool(row["player"]):
			summary["place"] = int(row["place"])
	return summary


func _begin_replay_recording() -> void:
	_replay_tape = ReplayTape.new()
	_replay_clock = 0.0
	var entries := RaceSession.field_entries()
	for i in entries.size():
		var runner: Node3D = _runners[i]
		entries[i]["pururin"] = (runner.get("_pururin") as Dictionary).duplicate(true)
		entries[i]["trainer_name"] = entries[i]["pururin"]["trainer_name"]
		entries[i]["look"] = PururinLookConfig.look_for(str(entries[i]["id"])).duplicate(true)
		# オンラインの人の枠には、CPUのトレーナーが無い（導入の紹介の札は、絵なしで名前だけ）。
		entries[i]["trainer_id"] = str(entries[i].get("trainer_id", ""))
	var user_gate := int(_player.get("gate_index")) if _online_view else RaceSession.user_slot()
	var header := {"entries": entries, "user_gate": user_gate, "distance_m": _race_distance_m, "course": CourseBuilder.load_layout(), "look_config": PururinLookConfig.values().duplicate(true), "course_only": RaceSession.is_course_only(), "label": race_label()}
	_replay_tape.start(header, _replay_frame())
	_replay_path = ReplayTape.FOLDER.path_join("%d-%d.vtr" % [int(Time.get_unix_time_from_system()), Time.get_ticks_usec()])
	_replay_recording = true


func _capture_replay_tick(delta: float) -> void:
	if not _replay_recording:
		return
	_replay_clock += delta
	if _race_over and float(_replay_tape.data["result_at"]) < 0.0:
		var rows := _result_rows()
		var times := online_result_rows()
		for i in rows.size():
			rows[i].merge(times[i], true)
		_replay_tape.set_result(_replay_clock, rows)
	_replay_tape.capture(_replay_frame())
	var result_at := float(_replay_tape.data["result_at"])
	if result_at >= 0.0 and _replay_clock >= result_at + ReplayConfig.number("after_result_s"):
		_save_replay()


func _save_replay() -> void:
	_replay_recording = false
	_replay_tape.finish()
	var result: Dictionary = _replay_tape.save_file(_replay_path, _replay_summary())
	if result.has("error"):
		_replay_button.text = "VTRの保存に失敗"
		push_error(str(result["error"]))
		return
	# 手元には、新しいほうから決めた件数だけ残す。
	for error in ReplayTape.prune(int(ReplayConfig.number("keep_max"))):
		push_error(error)
	_replay_button.text = "VTRを見る"
	_replay_button.disabled = false
	print("VTR %dm: 圧縮前 %d bytes / 圧縮後 %d bytes (%s)" % [int(_race_distance_m), result["raw_bytes"], result["compressed_bytes"], _replay_path])


func _watch_last_replay() -> void:
	var result := ReplayTape.load_file(_replay_path)
	if result.has("error"):
		_replay_error(str(result["error"]))
		return
	RaceSession.replay_data = result["data"]
	_celebration.stop()
	get_tree().change_scene_to_file(RaceScenePreload.SCENE_PATH)


func _replay_error(message: String) -> void:
	push_error(message)
	_hud_label.text = message
	_hud_label.visible = true
	set_process(false)


## VTR：START のメニューの「パドックへ戻る」。導入のはじめ（レース場）から見せ直す（導入の途中でも、再生の途中でも）。
func _back_to_replay_paddock() -> void:
	if _is_showing_pre_race():
		_pre_race_show.call("finish_now")
	_replay_playing = false
	_replay_hold_dir = 0
	_camera.call("reset_replay_camera")
	RaceAudio.stop_race_oneshots()
	RaceAudio.stop_heartbeat()
	_seek_replay(0.0)
	_close_gate_in_list()
	RaceAudio.play_race_entry()
	_replay_panel.call("set_panel_visible", false)
	_start_pre_race_show()


func _start_replay() -> void:
	_replay_tape = ReplayTape.new()
	_replay_tape.data = RaceSession.replay_data
	_camera.set_process(false)
	_camera.call("enable_replay")
	_result_retry_button.visible = false
	_replay_button.visible = false
	_result_return_button.focus_mode = Control.FOCUS_NONE
	_touch_controls.hide()
	_start_notch_hint.hide()
	_start_countdown_view.set_process(false)
	_replay_speed_index = ReplayConfig.speeds().find(1.0)
	_replay_panel = ReplayPanel.new()
	add_child(_replay_panel)
	_replay_panel.call("set_marks", _replay_start_time(), _replay_first_goal_time(), _replay_tape.duration())
	_seek_replay(0.0)


## スタートした時刻（VTRの時計）。
func _replay_start_time() -> float:
	for frame: Dictionary in _replay_tape.data["frames"]:
		if bool(frame["started"]):
			return float(frame["t"])
	return -1.0


## 1着がゴールした時刻（VTRの時計）。
func _replay_first_goal_time() -> float:
	var first := -1.0
	for event: Dictionary in _replay_tape.data["events"]:
		if str(event["kind"]) == "goal" and (first < 0.0 or float(event["t"]) < first):
			first = float(event["t"])
	return first


func _replay_speed() -> float:
	return float(ReplayConfig.speeds()[_replay_speed_index])


func _replay_input(event: InputEvent) -> void:
	if _replay_tape == null or _replay_panel == null:
		if RaceControllerInput.is_cancel_pressed(event):
			get_viewport().set_input_as_handled()
			_return_to_race_select()
		return
	# START のメニューが開いている間は、メニューの操作だけ（B・START で閉じて、そのまま続ける）。
	if _replay_panel.call("is_menu_open"):
		if event is InputEventMouse:
			return
		get_viewport().set_input_as_handled()
		if RaceControllerInput.is_cancel_pressed(event) or RaceControllerInput.is_menu_pressed(event):
			_replay_panel.call("close_menu")
		elif RaceControllerInput.is_accept_pressed(event):
			_replay_panel.call("press_menu_focus")
		elif _replay_pressed(event, JOY_BUTTON_DPAD_UP, KEY_UP):
			_replay_panel.call("move_menu_focus", -1)
		elif _replay_pressed(event, JOY_BUTTON_DPAD_DOWN, KEY_DOWN):
			_replay_panel.call("move_menu_focus", 1)
		return
	# START：観戦をやめる・パドックへ戻る・再生を続ける を選ぶメニュー（導入の間も開ける）。
	if RaceControllerInput.is_menu_pressed(event):
		get_viewport().set_input_as_handled()
		_replay_hold_dir = 0
		RaceAudio.stop_race_oneshots()
		RaceAudio.stop_heartbeat()
		_replay_panel.call("open_menu", _back_to_replay_paddock, _return_to_race_select)
		return
	# 導入の間：A で次の場面へ（パドックからは、ゲートインへ。とばさない）。ほかの再生の操作は、導入が終わってから。
	if _is_showing_pre_race():
		if RaceControllerInput.is_accept_pressed(event):
			get_viewport().set_input_as_handled()
			if _pre_race_show.call("is_in_paddock"):
				_pre_race_show.call("release_paddock")
			else:
				_pre_race_show.call("skip")
		elif is_instance_valid(_gate_in_list) and RaceControllerInput.is_face_pressed(event, JOY_BUTTON_Y):
			# ゲートインの間は、レースのときと同じく Y で出走表を出し入れ（X のトレーナー・ぷるりんの切替は、出走表が受ける）。
			get_viewport().set_input_as_handled()
			_toggle_gate_in_list()
		return
	if _camera.call("replay_input", event):
		get_viewport().set_input_as_handled()
		return
	if RaceControllerInput.is_accept_pressed(event):
		get_viewport().set_input_as_handled()
		_replay_playing = not _replay_playing
		if not _replay_playing:
			RaceAudio.stop_race_oneshots()
			RaceAudio.stop_heartbeat()
	elif _replay_pressed(event, JOY_BUTTON_DPAD_UP, KEY_UP) or _replay_pressed(event, JOY_BUTTON_DPAD_DOWN, KEY_DOWN):
		get_viewport().set_input_as_handled()
		var step := 1 if _replay_pressed(event, JOY_BUTTON_DPAD_UP, KEY_UP) else -1
		_replay_speed_index = clampi(_replay_speed_index + step, 0, ReplayConfig.speeds().size() - 1)
		if not is_equal_approx(_replay_speed(), 1.0):
			RaceAudio.stop_race_oneshots()
			RaceAudio.stop_heartbeat()
	elif _replay_pressed(event, JOY_BUTTON_BACK, KEY_L):
		get_viewport().set_input_as_handled()
		_replay_display_mode = (_replay_display_mode + 1) % ReplayPanel.DISPLAY_NAMES.size()
		_apply_replay_display()
		_replay_panel.call("show_display_toast", _replay_display_mode, ReplayConfig.number("toast_s"))
	elif _replay_pressed(event, JOY_BUTTON_DPAD_LEFT, KEY_LEFT) or _replay_pressed(event, JOY_BUTTON_DPAD_RIGHT, KEY_RIGHT):
		# 左右は、押している長さを毎コマ見て決める（短く押す＝5秒とぶ、長押し＝早送り・早戻し）。
		get_viewport().set_input_as_handled()


## そのボタンか、そのキーを押した瞬間か。
static func _replay_pressed(event: InputEvent, button: JoyButton, key: Key) -> bool:
	return RaceControllerInput.is_button_pressed(event, button) or (event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == key)


## 左右を押している向き（左＝-1、右＝1）。
func _replay_held_direction() -> int:
	var left := RaceControllerInput.button_down(JOY_BUTTON_DPAD_LEFT) or Input.is_physical_key_pressed(KEY_LEFT)
	var right := RaceControllerInput.button_down(JOY_BUTTON_DPAD_RIGHT) or Input.is_physical_key_pressed(KEY_RIGHT)
	return int(right) - int(left)


## SELECT の表示切替を、画面へ当てる。
func _apply_replay_display() -> void:
	_replay_panel.call("set_panel_visible", _replay_display_mode == 0)
	$UI.visible = _replay_display_mode < 2
	# 自分の子の足元の輪も、撮影のときは隠す（見ている子の頭の上の三角は、毎コマ外す）。
	for runner in _runners:
		for child in runner.get_children():
			if child.get_script() == PlayerGroundMarker:
				(child as Node3D).visible = _replay_display_mode < 2


func _process_replay(delta: float) -> void:
	# 導入の間は、VTRの時計を進めない（見せ方が自分で進む）。
	if _is_showing_pre_race():
		return
	var direction := 0 if _replay_panel.call("is_menu_open") else _replay_held_direction()
	var scanning := false
	if direction != 0:
		if direction != _replay_hold_dir:
			_replay_hold_dir = direction
			_replay_hold_s = 0.0
		_replay_hold_s += delta
		scanning = _replay_hold_s >= ReplayConfig.number("hold_s")
	elif _replay_hold_dir != 0:
		# 離したとき：短く押した＝5秒とぶ。長押しした＝その時刻から、選んでいる速さで再生。
		var step := _replay_hold_dir
		var held := _replay_hold_s >= ReplayConfig.number("hold_s")
		_replay_hold_dir = 0
		if held:
			_replay_playing = true
			_seek_replay(_replay_clock)
		else:
			_seek_replay(_replay_clock + step * ReplayConfig.number("seek_s"))
	var particle_speed := 0.0
	if _replay_panel.call("is_menu_open"):
		pass
	elif scanning:
		RaceAudio.stop_race_oneshots()
		RaceAudio.stop_heartbeat()
		var before := _replay_clock
		_replay_clock = clampf(_replay_clock + direction * ReplayConfig.number("scan_speed") * delta, 0.0, _replay_tape.duration())
		# 早戻しは、体を逆向きに揺らさない（位置だけ戻し、離した所でなじませる）。
		_apply_replay_frame(_replay_clock, _replay_clock - before if direction > 0 else 0.0)
		particle_speed = ReplayConfig.number("scan_speed") if direction > 0 else 0.0
	elif _replay_playing:
		var speed := _replay_speed()
		var before := _replay_clock
		var next := minf(_replay_clock + delta * speed, _replay_tape.duration())
		_replay_clock = next
		_apply_replay_frame(next, next - before)
		# 音は、ふつうの速さのときだけ。
		var with_sound := is_equal_approx(speed, 1.0)
		if with_sound:
			for event: Dictionary in _replay_tape.data["events"]:
				if float(event["t"]) > before and float(event["t"]) <= next:
					_play_replay_event(event)
		if next >= _replay_tape.duration():
			_replay_playing = false
		var watched := _hud_runner()
		if with_sound and _replay_playing and watched != null and _race_started and not bool(watched.call("is_finished")):
			RaceAudio.update_heartbeat(float(watched.call("get_heart_rate_bpm")), delta)
		else:
			RaceAudio.stop_heartbeat()
		particle_speed = speed if _replay_playing else 0.0
	_replay_celebration.set_speed(particle_speed)
	# カメラのゴール後の時刻も、VTRの時計へ戻す（一時停止中に回り込みを進めない）。
	_camera.call("_process", delta)
	var target := _camera.get("_target") as Node3D
	if target != null:
		_camera.set("_goal_seconds", maxf(_race_elapsed - float(target.call("get_finish_time")), 0.0) if bool(target.call("is_finished")) else 0.0)
	_camera.call("_apply")
	if _replay_display_mode == 2:
		_watch_marker.call("attach_to", null)
	var state := "play" if _replay_playing else "pause"
	if scanning:
		state = "forward" if direction > 0 else "backward"
	var shown_speed := ReplayConfig.number("scan_speed") if scanning else _replay_speed()
	var free_camera: bool = _camera.get("replay_free")
	_replay_panel.call("show_camera_guide", free_camera)
	_replay_panel.call("show_state", state, shown_speed, _replay_clock, _replay_tape.duration(), "自由カメラ" if free_camera else LocalRaceCamera.VIEW_NAMES[_camera.get("view")])
	_update_hud()


func _play_replay_event(event: Dictionary) -> void:
	if str(event["kind"]) == "countdown":
		RaceAudio.play_countdown_start()
		return
	var watched := _hud_runner()
	if watched == null or str(watched.call("get_snapshot")["id"]) != str(event["id"]):
		return
	match str(event["kind"]):
		"dash": RaceAudio.play_dash()
		"boost": RaceAudio.play_boost()
		"contact": RaceAudio.play_contact()
		"goal": RaceAudio.play_player_finish_bell()


func _apply_replay_frame(at: float, delta: float) -> void:
	var frame: Dictionary = _replay_tape.frame_at(at)
	_race_started = bool(frame["started"])
	_race_elapsed = float(frame["elapsed"])
	_race_over = float(_replay_tape.data["result_at"]) >= 0.0 and at >= float(_replay_tape.data["result_at"])
	for state: Dictionary in frame["runners"]:
		_runners_by_id[str(state["id"])].call("apply_replay_state", state, _race_started, delta)
	var gate := _track.get_node(StartGate.ROOT_NAME) as Node3D
	gate.visible = bool(frame["gate_shown"])
	_start_marker.visible = bool(frame["start_marker_shown"])
	# カウントダウンの数字と START! は、記録の時刻に合わせて出す（数字の出てからの秒数も合わせる。毎コマ出し直すと、数字が透明のままになる）。
	_start_countdown_view.set("top_limit", _replay_panel.call("bottom_edge"))
	if not _race_started and bool(frame["counting"]):
		var left := float(frame["countdown"])
		_start_countdown_view.call("show_count", left)
		_start_countdown_view.set("_count_time", ceilf(left) - left)
	elif _race_started and _race_elapsed < StartCountdown.START_SECONDS:
		_start_countdown_view.call("show_start")
		_start_countdown_view.set("_start_time", _race_elapsed)
	else:
		_start_countdown_view.call("hide_all")
	_result_panel.visible = _race_over
	if _race_over:
		_result_board.call("set_rows", _replay_tape.data["results"])
		_set_result_title("VTR観戦　%dm" % int(_race_distance_m))
	_update_goal_gate()
	_replay_celebration.update(self, at, _race_over)


func _seek_replay(at: float) -> void:
	RaceAudio.stop_race_oneshots()
	RaceAudio.stop_heartbeat()
	_finish_hud_states.clear()
	_replay_celebration.clear()
	_replay_clock = clampf(at, 0.0, _replay_tape.duration())
	for runner in _runners:
		var body := runner.get_node("Body")
		body.free()
		var entry: Dictionary = _replay_tape.data["header"]["entries"][_runners.find(runner)]
		body = PururinBodyBuilder.build(entry["look"], _replay_tape.data["header"]["look_config"])
		body.name = "Body"
		runner.add_child(body)
		body.set_process(false)
		runner.call("reset_replay_presentation")
	var cursor := maxf(0.0, _replay_clock - ReplayConfig.number("warmup_s"))
	_apply_replay_frame(cursor, 0.0)
	while cursor < _replay_clock:
		var next := minf(cursor + ReplayConfig.number("sample_interval_s"), _replay_clock)
		_apply_replay_frame(next, next - cursor)
		# ゴールしたときの表示も、巻き戻した位置から作り直す。
		_update_race_hud()
		cursor = next
	_restore_replay_finish_hud()
	_replay_celebration.clear()
	_replay_celebration.update(self, _replay_clock, _race_over)
	_replay_celebration.set_speed(_replay_speed() if _replay_playing else 0.0)
	var target := _camera.get("_target") as Node3D
	if target != null:
		_camera.set("_goal_seconds", maxf(_race_elapsed - float(target.call("get_finish_time")), 0.0) if bool(target.call("is_finished")) else 0.0)
		_camera.call("set_follow_target", target, float(_camera.get("_goal_seconds")))
	_heart_hud_drawn_msec = -1000000
	_update_hud()


## ゴールよりあとへとんでも、操作盤はゴールした時点の値で止める。
func _restore_replay_finish_hud() -> void:
	var frames: Array = _replay_tape.data["frames"]
	var current: Dictionary = _replay_tape.frame_at(_replay_clock)
	for i in _runners.size():
		var runner: Node3D = _runners[i]
		if not bool(runner.call("is_finished")):
			continue
		var lo := 0
		var hi := frames.size() - 1
		while lo < hi:
			var mid := (lo + hi) / 2
			if bool(frames[mid]["runners"][i]["finished"]):
				hi = mid
			else:
				lo = mid + 1
		runner.call("apply_replay_state", frames[lo]["runners"][i], bool(frames[lo]["started"]), 0.0)
		var state := _runner_hud_state(runner)
		state["time_text"] = LocalRaceMath.format_race_time(float(runner.call("get_finish_time")))
		state["time_s"] = float(runner.call("get_finish_time"))
		_finish_hud_states[runner] = state
		runner.call("apply_replay_state", current["runners"][i], bool(current["started"]), 0.0)
