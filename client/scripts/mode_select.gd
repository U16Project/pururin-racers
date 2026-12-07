extends Control
## ゲームモード選択。絵つきのカードを3列に並べ、3段目はスクロールして見る。

const RACE_SELECT_SCENE_PATH := "res://scenes/race_select.tscn"
const MENU_SCENE_PATH := "res://scenes/options.tscn"
const ONLINE_LOBBY_SCENE_PATH := "res://scenes/online_lobby.tscn"
const ONLINE_FREE_LOBBY_SCENE_PATH := "res://scenes/online_free_lobby.tscn"
const BACKGROUND_IMAGE_PATH := "res://assets/ui/race_select_background.jpg"
const MenuStyle := preload("res://scripts/menu/menu_style.gd")
const RaceControllerInput := preload("res://scripts/input/race_controller_input.gd")
const OnlineSession := preload("res://scripts/online/online_session.gd")
const TrainerProfile := preload("res://scripts/config/trainer_profile.gd")
const PURURIN_MANAGER_SCENE_PATH := "res://scenes/pururin_manager.tscn"
const VTR_LIST_SCENE_PATH := "res://scenes/vtr_list.tscn"
const CARD_GAP := 20
## 絵を、カードの縁から内側へ寄せる幅（選んでいるときの黄色い枠が、絵に隠れないように）。
const CARD_INSET := 4.0
## カードの並び（3列×3段）と、上の帯からのすき間。
const CARD_COLUMNS := 3
const CARD_TOP_GAP := 24.0
const BASE_CARD_HEIGHT := 212.0
const BASE_SCREEN_HEIGHT := 648.0
## カーソルが合ったときの効果：拡大しておいた絵が元の大きさへ縮んでいき、題とひとことの色が変わる（離れると戻る）。
const IMAGE_REST_SCALE := 1.22
const IMAGE_SHRINK_S := 0.7
const TEXT_COLOR_S := 0.18
## カード1枚ぶん：ボタンの名前、題、札（文字・色）、ひとこと、絵（ファイルと、切り出す場所）。preparing が真なら、準備中（選べるが、決めるとエラー音と準備中の窓）。
const MODES := [
	{"name": "StoryButton", "title": "ストーリー", "tag": "準備中", "tag_color": Color(0.62, 0.68, 0.78), "preparing": true,
		"text": "ぷるりんたちの物語。準備中です。",
		"image": "res://assets/ui/mode_cards/story.png", "region": Rect2(0, 0, 1536, 1024)},
	{"name": "TutorialButton", "title": "チュートリアル", "tag": "準備中", "tag_color": Color(0.62, 0.68, 0.78), "preparing": true,
		"text": "走り方を、順に覚えます。準備中です。",
		"image": "res://assets/ui/mode_cards/tutorial.png", "region": Rect2(0, 0, 1536, 1024)},
	{"name": "OfflineFreeRaceButton", "title": "オフラインフリー対戦", "tag": "ひとりで", "tag_color": Color(0.32, 0.86, 0.5),
		"text": "CPUと走ります。距離も相手も、自分で決められます。",
		"image": "res://assets/ui/mode_cards/offline.png", "region": Rect2(0, 0, 1536, 1024)},
	{"name": "OnlineFreeRaceButton", "title": "オンラインフリー対戦", "tag": "オンライン", "tag_color": Color(1.0, 0.8, 0.28),
		"text": "ロビーでエントリーして、みんなと走ります。大会もあります。",
		"image": "res://assets/ui/mode_cards/online.png", "region": Rect2(0, 0, 1536, 1024)},
	{"name": "FriendRaceButton", "title": "ともだち対戦", "tag": "オンライン", "tag_color": Color(1.0, 0.8, 0.28),
		"text": "部屋を作って、ともだちと走ります。",
		"image": "res://assets/ui/mode_cards/friend.png", "region": Rect2(0, 0, 1536, 1024)},
	{"name": "PururinMakerButton", "title": "ぷるりん管理コーナー", "tag": "つくる", "tag_color": Color(1.0, 0.56, 0.74),
		"text": "自分だけのぷるりんを作ります。部品も自分で足せます。",
		"image": "res://assets/ui/mode_cards/manager.png", "region": Rect2(0, 0, 1536, 1024)},
	{"name": "VTRWatchButton", "title": "VTR観戦", "tag": "見る", "tag_color": Color(0.35, 0.86, 1.0),
		"text": "保存した自分のレースを、好きな視点で見返します。",
		"image": "res://assets/ui/mode_cards/vtr.png", "region": Rect2(0, 0, 1536, 1024)},
]

## 最後に決めたモードへ、戻ってきたときのカーソルを戻す。
static var _last_mode := "OfflineFreeRaceButton"

var _offline_button: Button
var _online_button: Button
var _friend_button: Button
var _back_button: Button
var _cards_view: ScrollContainer
var _cards_grid: GridContainer
var _scroll_tween: Tween
var _third_row := false
var _preparing_dialog: Control
## 準備中の窓を出したカード（閉じたら、カーソルをここへ戻す）。
var _preparing_card: Button


func _ready() -> void:
	MenuStyle.background(self, BACKGROUND_IMAGE_PATH)
	var top := MenuStyle.top_bar(self, "ゲームモード選択", TrainerProfile.trainer_name())
	var hints := HBoxContainer.new()
	hints.add_theme_constant_override("separation", 18)
	top.add_child(hints)
	top.move_child(hints, 0)
	MenuStyle.guide_item(hints, "A", "決定")
	_back_button = MenuStyle.guide_button(hints, "B", "戻る")
	_back_button.name = "BackButton"
	_back_button.pressed.connect(go_to_menu)
	UIAudio.bind_button_sound(_back_button, "back")
	_cards_view = ScrollContainer.new()
	_cards_view.name = "CardsView"
	_cards_view.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_cards_view.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_cards_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cards_view.offset_top = MenuStyle.BAR_HEIGHT + CARD_TOP_GAP - MenuStyle.FOCUS_ROOM
	_cards_view.offset_left = MenuStyle.SCREEN_MARGIN - MenuStyle.FOCUS_ROOM
	_cards_view.offset_right = -MenuStyle.SCREEN_MARGIN + MenuStyle.FOCUS_ROOM
	add_child(_cards_view)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, int(MenuStyle.FOCUS_ROOM))
	margin.add_theme_constant_override("margin_bottom", int(CARD_TOP_GAP))
	_cards_view.add_child(margin)
	var grid := GridContainer.new()
	grid.name = "Cards"
	grid.columns = CARD_COLUMNS
	grid.add_theme_constant_override("h_separation", CARD_GAP)
	grid.add_theme_constant_override("v_separation", CARD_GAP)
	_cards_grid = grid
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_child(grid)
	var cards: Array[Button] = []
	for mode: Dictionary in MODES:
		var card := _mode_card(mode)
		if bool(mode.get("preparing", false)):
			card.pressed.connect(open_preparing_dialog.bind(card, str(mode["title"])))
			UIAudio.bind_button_sound(card, "error")
		else:
			UIAudio.bind_button_sound(card, "confirmation")
		grid.add_child(card)
		cards.append(card)
		card.focus_entered.connect(_focus_card.bind(cards.size() - 1))
	_offline_button = grid.get_node("OfflineFreeRaceButton")
	_online_button = grid.get_node("OnlineFreeRaceButton")
	_friend_button = grid.get_node("FriendRaceButton")
	_offline_button.pressed.connect(go_to_race_select)
	_online_button.pressed.connect(go_to_online_free_lobby)
	_friend_button.pressed.connect(go_to_online_lobby)
	(grid.get_node("PururinMakerButton") as Button).pressed.connect(go_to_pururin_maker)
	(grid.get_node("VTRWatchButton") as Button).pressed.connect(go_to_vtr_list)
	_link_focus(cards)
	_build_bottom_shade()
	resized.connect(_resize_cards)
	_resize_cards()
	_build_preparing_dialog()
	(grid.get_node(_last_mode) as Button).grab_focus()


## 絵つきのカード：絵を全面に敷き、下を暗くして、札・題・ひとことを乗せる。
func _mode_card(mode: Dictionary) -> Button:
	var card := Button.new()
	card.name = str(mode["name"])
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	MenuStyle.style_card_button(card)
	# 絵は、角を丸めた不透明の板の中に入れて、はみ出しを切る（カードの地は半透明なので、カードでは切らない）。
	var frame := Panel.new()
	frame.name = "Image"
	frame.clip_children = CanvasItem.CLIP_CHILDREN_ONLY
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_theme_stylebox_override("panel", MenuStyle.box(MenuStyle.COLOR_BAR, 11, 0.0, 0.0))
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	_inset(frame, CARD_INSET)
	card.add_child(frame)
	var image := TextureRect.new()
	var atlas := AtlasTexture.new()
	atlas.atlas = load(str(mode["image"]))
	atlas.region = mode["region"]
	image.texture = atlas
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 大きい絵を小さく見せるので、縮小用の絵（ミップマップ）があれば使う。
	image.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	image.set_anchors_preset(Control.PRESET_FULL_RECT)
	image.scale = Vector2.ONE * IMAGE_REST_SCALE
	image.resized.connect(func() -> void: image.pivot_offset = image.size * 0.5)
	frame.add_child(image)
	var shade := TextureRect.new()
	var gradient := Gradient.new()
	gradient.set_color(0, Color(MenuStyle.COLOR_BAR, 0.0))
	gradient.set_color(1, Color(MenuStyle.COLOR_BAR, 0.95))
	var shade_texture := GradientTexture2D.new()
	shade_texture.gradient = gradient
	shade_texture.fill_from = Vector2(0.0, 0.3)
	shade_texture.fill_to = Vector2(0.0, 1.0)
	shade.texture = shade_texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.add_child(shade)
	var tag := MenuStyle.tag(str(mode["tag"]), mode["tag_color"])
	tag.name = "Tag"
	tag.position = Vector2(14.0, 14.0)
	card.add_child(tag)
	var text_box := VBoxContainer.new()
	text_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	text_box.add_theme_constant_override("separation", 2)
	text_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	text_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	text_box.offset_left = 18.0
	text_box.offset_right = -18.0
	text_box.offset_bottom = -14.0
	card.add_child(text_box)
	var title := MenuStyle.bold_label(str(mode["title"]), 32, MenuStyle.COLOR_TEXT, 8)
	title.name = "Title"
	text_box.add_child(title)
	var text := MenuStyle.label(str(mode["text"]), 16, MenuStyle.COLOR_BAR_DIM)
	text.name = "Text"
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_theme_constant_override("outline_size", 4)
	text_box.add_child(text)
	for change: Signal in [card.focus_entered, card.focus_exited, card.mouse_entered, card.mouse_exited]:
		change.connect(_refresh_card_effect.bind(card, image, title, text))
	return card


## カーソル（またはマウス）が合っているカードは、絵を縮めて全体を見せ、文字の色を変える。離れたら元へ戻す。
func _refresh_card_effect(card: Button, image: Control, title: Label, text: Label) -> void:
	var active := card.has_focus() or card.is_hovered()
	if bool(card.get_meta("effect_active", false)) == active or not card.is_inside_tree():
		return
	card.set_meta("effect_active", active)
	if card.has_meta("effect_tween"):
		(card.get_meta("effect_tween") as Tween).kill()
	var tween := card.create_tween().set_parallel()
	card.set_meta("effect_tween", tween)
	tween.tween_property(image, "scale", Vector2.ONE * (1.0 if active else IMAGE_REST_SCALE), IMAGE_SHRINK_S).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(title, "theme_override_colors/font_color", MenuStyle.COLOR_FOCUS if active else MenuStyle.COLOR_TEXT, TEXT_COLOR_S)
	tween.tween_property(text, "theme_override_colors/font_color", MenuStyle.COLOR_TEXT if active else MenuStyle.COLOR_BAR_DIM, TEXT_COLOR_S)


func _inset(control: Control, margin: float) -> void:
	control.offset_left = margin
	control.offset_top = margin
	control.offset_right = -margin
	control.offset_bottom = -margin


## 空いている所へは移らず、B の案内はこれまで通りマウスで押せる。
func _link_focus(cards: Array[Button]) -> void:
	for index in cards.size():
		var card := cards[index]
		var column := index % CARD_COLUMNS
		var left := cards[index - 1] if column > 0 else card
		var right := cards[index + 1] if column < CARD_COLUMNS - 1 and index + 1 < cards.size() else card
		var up := cards[index - CARD_COLUMNS] if index >= CARD_COLUMNS else card
		# 真下が空いていても、下に段があれば、その段の最後のカードへ（3段目は VTR観戦 だけなので、2段目のどこからでも下で行ける）。
		var has_lower_row := index / CARD_COLUMNS < (cards.size() - 1) / CARD_COLUMNS
		var down := cards[mini(index + CARD_COLUMNS, cards.size() - 1)] if has_lower_row else card
		card.focus_neighbor_left = card.get_path_to(left)
		card.focus_neighbor_right = card.get_path_to(right)
		card.focus_neighbor_top = card.get_path_to(up)
		card.focus_neighbor_bottom = card.get_path_to(down)


## 基本の高さ648では212。縦に広がった分を上の2段で分け、3段目の見える高さは約100のままにする。
func _resize_cards() -> void:
	var height := _card_height()
	for card: Control in _cards_grid.get_children():
		card.custom_minimum_size.y = height
	if _third_row:
		_focus_card.call_deferred(CARD_COLUMNS * 2)


func _card_height() -> float:
	return BASE_CARD_HEIGHT + (size.y - BASE_SCREEN_HEIGHT) / 2.0


func _focus_card(index: int) -> void:
	_third_row = index >= CARD_COLUMNS * 2
	if is_instance_valid(_scroll_tween):
		_scroll_tween.kill()
	# 箱の並びが決まる前でも、3段分の高さから送り先を求められる。
	var height := _card_height()
	var target := maxf(0.0, height * 3.0 + CARD_GAP * 2.0 + MenuStyle.FOCUS_ROOM + CARD_TOP_GAP - _cards_view.size.y) if _third_row else 0.0
	_scroll_tween = create_tween()
	_scroll_tween.tween_property(_cards_view, "scroll_vertical", int(ceil(target)), 0.25).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _build_bottom_shade() -> void:
	var shade := TextureRect.new()
	shade.name = "BottomShade"
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shade.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	shade.offset_top = -40.0
	var gradient := Gradient.new()
	gradient.set_color(0, Color(MenuStyle.COLOR_BAR, 0.0))
	gradient.set_color(1, MenuStyle.COLOR_BAR)
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill_from = Vector2.ZERO
	texture.fill_to = Vector2.DOWN
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	add_child(shade)


## 「まだ準備中です」の窓（ボタンは「閉じる」だけ）。
func _build_preparing_dialog() -> void:
	_preparing_dialog = _dialog("PreparingDialog")
	var column := _dialog_column(_preparing_dialog, "")
	var close := MenuStyle.pill_button("閉じる", "primary", 19)
	close.name = "PreparingClose"
	close.custom_minimum_size = Vector2(180.0, 46.0)
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(close_preparing_dialog)
	UIAudio.bind_button_sound(close, "back")
	MenuStyle.add_mark(close, "B", 24.0)
	column.add_child(close)
	for side in ["left", "right", "top", "bottom"]:
		close.set("focus_neighbor_" + side, close.get_path_to(close))


## 画面をおおう暗い幕（窓を出している間、後ろを押せなくする）。
func _dialog(dialog_name: String) -> Control:
	var shade := ColorRect.new()
	shade.name = dialog_name
	shade.color = Color(0.0, 0.0, 0.0, 0.6)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	shade.visible = false
	add_child(shade)
	return shade


## 幕の真ん中の窓。文を入れ、その下にボタンを足せる縦の並びを返す。
func _dialog_column(dialog: Control, message: String) -> VBoxContainer:
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	dialog.add_child(center)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", MenuStyle.panel_box(30.0, 22.0))
	center.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 20)
	panel.add_child(column)
	var label := MenuStyle.bold_label(message, 22)
	label.name = "Message"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(label)
	return column


## 準備中のカードを決めた：エラー音（カードに結んである）と、準備中の窓。
func open_preparing_dialog(card: Button, title: String) -> void:
	_preparing_card = card
	(_preparing_dialog.find_child("Message", true, false) as Label).text = "%sは、まだ準備中です" % title
	_preparing_dialog.visible = true
	(_preparing_dialog.find_child("PreparingClose", true, false) as Button).grab_focus()


func close_preparing_dialog() -> void:
	_preparing_dialog.visible = false
	_preparing_card.grab_focus()


## オンラインフリー対戦：共通のロビーへ。
func go_to_online_free_lobby() -> void:
	_last_mode = "OnlineFreeRaceButton"
	get_tree().change_scene_to_file(ONLINE_FREE_LOBBY_SCENE_PATH)


## ともだち対戦：部屋の画面へ（今は、合言葉の部屋に集まる所まで）。
func go_to_online_lobby() -> void:
	_last_mode = "FriendRaceButton"
	OnlineSession.free_mode = false
	get_tree().change_scene_to_file(ONLINE_LOBBY_SCENE_PATH)


func go_to_pururin_maker() -> void:
	_last_mode = "PururinMakerButton"
	get_tree().change_scene_to_file(PURURIN_MANAGER_SCENE_PATH)


func go_to_vtr_list() -> void:
	_last_mode = "VTRWatchButton"
	get_tree().change_scene_to_file(VTR_LIST_SCENE_PATH)


func go_to_race_select() -> void:
	_last_mode = "OfflineFreeRaceButton"
	get_tree().change_scene_to_file(RACE_SELECT_SCENE_PATH)


func go_to_menu() -> void:
	get_tree().change_scene_to_file(MENU_SCENE_PATH)


func _unhandled_input(event: InputEvent) -> void:
	var viewport := get_viewport()
	# 窓が出ている間：B・Esc は「やめる」「閉じる」、A は選んでいるボタン。後ろの画面には届けない。
	if _preparing_dialog.visible:
		if event.is_action_pressed("ui_cancel") or RaceControllerInput.is_cancel_pressed(event):
			UIAudio.play_back()
			close_preparing_dialog()
		elif RaceControllerInput.is_accept_pressed(event):
			RaceControllerInput.activate_focused_control(viewport)
		viewport.set_input_as_handled()
		return
	if event.is_action_pressed("ui_cancel") or RaceControllerInput.is_cancel_pressed(event):
		UIAudio.play_back()
		viewport.set_input_as_handled()
		go_to_menu()
	elif RaceControllerInput.is_accept_pressed(event) and RaceControllerInput.activate_focused_control(viewport):
		viewport.set_input_as_handled()
