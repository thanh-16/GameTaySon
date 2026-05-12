extends Control

## Main Menu — Màn hình menu chính.
## Bấm "Chọn Chương" → hiện full-screen chọn level.

@onready var bg_texture: TextureRect = $BackgroundTexture
@onready var firefly_particles: GPUParticles2D = $FireflyParticles
@onready var mist_particles: GPUParticles2D = $MistParticles

@onready var title_label: Label = $UI/TitlePanel/TitleContainer/TitleLabel
@onready var subtitle_label: Label = $UI/TitlePanel/TitleContainer/SubtitleLabel
@onready var btn_start: Button = $UI/ButtonContainer/BtnStart
@onready var version_label: Label = $VersionLabel

# Level select overlay (tạo bằng code)
var _level_overlay: ColorRect
var _level_buttons: Array[Button] = []
var _level_panel_visible := false

const LEVELS := [
	{
		"name": "Chương 1: Ngọn Lửa Quy Nhơn",
		"desc": "Khởi đầu cuộc khởi nghĩa",
		"scene": "res://scenes/levels/level1/level1_scene.tscn",
		"unlock_act": 1,
	},
	{
		"name": "Chương 2: Vượt Đèo Chiến Đấu",
		"desc": "Hành quân qua núi rừng",
		"scene": "res://scenes/levels/level2/level2_scene.tscn",
		"unlock_act": 1,
	},
	{
		"name": "Chương 3: Bóng Tối Rừng Tre",
		"desc": "Đối mặt hiểm nguy",
		"scene": "res://scenes/levels/level3/level3_scene.tscn",
		"unlock_act": 3,
	},
]


func _ready() -> void:
	GameManager.current_state = GameManager.GameState.MENU
	AudioManager.play_music(SfxGenerator.create_menu_melody(), 1.5, -4.0)
	version_label.text = "v%s" % GameManager.GAME_VERSION

	btn_start.pressed.connect(_on_start_pressed)
	btn_start.mouse_entered.connect(_on_button_hover.bind(btn_start))
	btn_start.mouse_exited.connect(_on_button_unhover.bind(btn_start))

	_create_level_overlay()
	_play_entrance_animation()


## Tạo overlay full-screen cho chọn chương
func _create_level_overlay() -> void:
	_level_overlay = ColorRect.new()
	_level_overlay.name = "LevelOverlay"
	_level_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_level_overlay.color = Color(0.02, 0.01, 0.01, 0.92)
	_level_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_level_overlay.visible = false
	_level_overlay.modulate.a = 0.0
	add_child(_level_overlay)

	# Title
	var lbl_title := Label.new()
	lbl_title.text = "CHỌN CHƯƠNG"
	lbl_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl_title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	lbl_title.offset_top = 80
	lbl_title.offset_left = -200
	lbl_title.offset_right = 200
	lbl_title.add_theme_font_size_override("font_size", 36)
	lbl_title.add_theme_color_override("font_color", Color(0.96, 0.84, 0.36))
	_level_overlay.add_child(lbl_title)

	# VBox cho buttons — giữa màn hình
	var vbox := VBoxContainer.new()
	vbox.name = "LevelVBox"
	vbox.set_anchors_preset(Control.PRESET_CENTER)
	vbox.offset_left = -220
	vbox.offset_right = 220
	vbox.offset_top = -80
	vbox.offset_bottom = 120
	vbox.add_theme_constant_override("separation", 16)
	_level_overlay.add_child(vbox)

	var current_act: int = GameManager.player_data.get("act", 1)

	for i in LEVELS.size():
		var level_data: Dictionary = LEVELS[i]
		var is_unlocked: bool = current_act >= int(level_data["unlock_act"])
		var btn := Button.new()

		if is_unlocked:
			btn.text = "⚔  %s" % level_data["name"]
		else:
			btn.text = "🔒  %s" % level_data["name"]
			btn.disabled = true

		btn.custom_minimum_size = Vector2(420, 60)

		# Style
		var style_n := StyleBoxFlat.new()
		style_n.bg_color = Color(0.08, 0.05, 0.02, 0.85) if is_unlocked else Color(0.04, 0.03, 0.01, 0.5)
		style_n.border_color = Color(0.7, 0.55, 0.25, 0.6) if is_unlocked else Color(0.3, 0.25, 0.15, 0.3)
		style_n.set_border_width_all(2)
		style_n.set_corner_radius_all(8)
		style_n.set_content_margin_all(14)
		btn.add_theme_stylebox_override("normal", style_n)

		var style_h := style_n.duplicate()
		style_h.bg_color = Color(0.18, 0.12, 0.04, 0.95)
		style_h.border_color = Color(0.95, 0.75, 0.3, 0.9)
		btn.add_theme_stylebox_override("hover", style_h)

		var style_d := style_n.duplicate()
		style_d.bg_color = Color(0.03, 0.02, 0.01, 0.4)
		btn.add_theme_stylebox_override("disabled", style_d)

		btn.add_theme_color_override("font_color", Color(0.95, 0.85, 0.45) if is_unlocked else Color(0.4, 0.35, 0.25, 0.5))
		btn.add_theme_color_override("font_hover_color", Color(1, 0.92, 0.55))
		btn.add_theme_color_override("font_disabled_color", Color(0.35, 0.3, 0.2, 0.4))
		btn.add_theme_font_size_override("font_size", 22)

		if is_unlocked:
			btn.pressed.connect(_on_level_pressed.bind(i))
			btn.mouse_entered.connect(_on_button_hover.bind(btn))
			btn.mouse_exited.connect(_on_button_unhover.bind(btn))

		vbox.add_child(btn)
		_level_buttons.append(btn)

	# Nút quay lại — bottom
	var btn_back := Button.new()
	btn_back.text = "◀  Quay Lại"
	btn_back.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	btn_back.offset_top = -80
	btn_back.offset_bottom = -30
	btn_back.offset_left = -100
	btn_back.offset_right = 100
	btn_back.add_theme_font_size_override("font_size", 20)
	btn_back.add_theme_color_override("font_color", Color(0.7, 0.6, 0.4, 0.8))
	btn_back.add_theme_color_override("font_hover_color", Color(0.95, 0.85, 0.5))
	btn_back.flat = true
	btn_back.pressed.connect(_hide_level_panel)
	btn_back.mouse_entered.connect(_on_button_hover.bind(btn_back))
	btn_back.mouse_exited.connect(_on_button_unhover.bind(btn_back))
	_level_overlay.add_child(btn_back)


func _play_entrance_animation() -> void:
	bg_texture.modulate.a = 0.0
	title_label.modulate.a = 0.0
	subtitle_label.modulate.a = 0.0
	btn_start.modulate.a = 0.0

	var tween := create_tween()
	tween.tween_property(bg_texture, "modulate:a", 1.0, 1.2).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.3)
	tween.tween_callback(func():
		title_label.pivot_offset = title_label.size / 2.0
		title_label.scale = Vector2(0.7, 0.7)
	)
	tween.tween_property(title_label, "modulate:a", 1.0, 0.6).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(title_label, "scale", Vector2(1.0, 1.0), 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	tween.tween_property(subtitle_label, "modulate:a", 1.0, 0.6).set_ease(Tween.EASE_OUT)
	tween.tween_interval(0.3)
	tween.tween_property(btn_start, "modulate:a", 1.0, 0.4).set_ease(Tween.EASE_OUT)


func _on_button_hover(btn: Button) -> void:
	btn.pivot_offset = btn.size / 2.0
	var tween := create_tween()
	tween.tween_property(btn, "scale", Vector2(1.05, 1.05), 0.12).set_ease(Tween.EASE_OUT)


func _on_button_unhover(btn: Button) -> void:
	var tween := create_tween()
	tween.tween_property(btn, "scale", Vector2(1.0, 1.0), 0.12).set_ease(Tween.EASE_OUT)


func _on_start_pressed() -> void:
	_show_level_panel()


func _show_level_panel() -> void:
	_level_panel_visible = true
	_level_overlay.visible = true
	var tween := create_tween()
	tween.tween_property(_level_overlay, "modulate:a", 1.0, 0.3).set_ease(Tween.EASE_OUT)

	# Animate each button
	for i in _level_buttons.size():
		var btn := _level_buttons[i]
		btn.modulate.a = 0.0
		btn.pivot_offset = btn.size / 2.0
		btn.scale = Vector2(0.85, 0.85)
		var btn_tween := create_tween()
		btn_tween.tween_interval(0.1 + i * 0.1)
		btn_tween.tween_property(btn, "modulate:a", 1.0, 0.25).set_ease(Tween.EASE_OUT)
		btn_tween.parallel().tween_property(btn, "scale", Vector2(1.0, 1.0), 0.2).set_ease(Tween.EASE_OUT)


func _hide_level_panel() -> void:
	_level_panel_visible = false
	var tween := create_tween()
	tween.tween_property(_level_overlay, "modulate:a", 0.0, 0.2).set_ease(Tween.EASE_IN)
	tween.tween_callback(func():
		_level_overlay.visible = false
	)


func _on_level_pressed(level_index: int) -> void:
	var level_data: Dictionary = LEVELS[level_index]
	GameManager.player_data["mission"] = level_index
	GameManager.save_game()
	SceneManager.transition_to(level_data["scene"])
