extends Node2D

## ==========================================
## MAN 2 - DUONG LEN NUI
## Vuot rung nui, chien dau voi giac quan
## Skill moi: Loc Kiem (unlocked tu man 1)
## ==========================================

const GROUND_Y := 520.0
const MAP_W := 8000.0
const MAP_H := 720.0
const NUM_ZONES := 8

enum EType { SOLDIER, ARCHER }

var _zone_names: Array[String] = [
	"Chân Núi", "Đường Rừng", "Suối Vàng", "Thung Lũng", "Rừng Trúc", "Bão Tố", "Doanh Trại", "Chiến Thắng"
]

# Player stats
var player_hp := 120.0
var player_max_hp := 120.0
var _face_right := true
var _move_x := 0.0
var _on_ground := true
var _vel_y := 0.0
var _active := false
var _atk_cd := 0.0
var _cur_zone := -1
var _zone_spawned: Array[bool] = [false, false, false, false, false, false, false, false]
var score := 0
var enemies_alive := 0
var combo := 0
var _combo_timer := 0.0
var _dash_cd := 0.0
var _was_on_ground := true
var _player_invincible := false  # Bất tử khi nhảy/dash
var _invincible_timer := 0.0     # I-frames sau dodge
var _in_combat := false
var _loc_kiem_cd := 0.0
var _items_collected := 0
var _flags_collected := 0
var _bonus_dmg := 0
var _bonus_dmg_timer := 0.0
var _falling_rocks: Array[Dictionary] = []
var _npcs: Array[Node2D] = []
var _items: Array[Node2D] = []
var _prisoner_freed := false
var _item_layer: Node2D
var _storm_active := false
var _storm_timer := 0.0
var _lightning_timer := 0.0
var _rain_drops: Array[Polygon2D] = []
var _rain_overlay: ColorRect
var _ground_rocks: Array[Dictionary] = []  # {x, size, node}
var _boss_node: Node2D = null
var _boss_skill_drop: Node2D = null  # Vật phẩm skill rơi ra khi boss chết
var _boss_hit_count := 0
var _boss_rage_threshold := 5  # mỗi 5 đòn kích hoạt rage
var _boss_rage_active := false
var _boss_summon_cd := 12.0     # Cooldown triệu hồi binh
var _boss_dragon_cd := 8.0      # Cooldown long quyền
var _boss_summon_count := 0     # Đếm số lần triệu hồi (giới hạn)

# ═══ GAME FEEL SYSTEMS ═══
# Hit-stop: đóng băng thời gian khi đòn đánh va chạm
var _hitstop_timer := 0.0
# Camera Shake: rung camera có decay theo cường độ
var _shake_intensity := 0.0
var _shake_decay := 0.0
var _shake_timer := 0.0
# Input Buffering: buffer nút attack để combo mượt
var _input_buffer_timer := 0.0
var _input_buffered_action := ""
const INPUT_BUFFER_WINDOW := 0.2  # 200ms buffer window
# Attack Lunge: đẩy nhân vật về phía trước khi chém
const LUNGE_DISTANCE := 35.0  # pixel đẩy tới

# ═══ COMPANION SYSTEM (Tù Binh) ═══
var _companions: Array[Node2D] = []     # Bạn đồng hành đã giải cứu
var _rescue_prompt_visible := false      # Hiển thị nhắc nhở nhấn G
var _nearby_prisoner: Node2D = null      # Tù binh gần nhất

# Layers
var bg_layer: Node2D
var ground_layer: Node2D
var decoration_layer: Node2D
var enemy_container: Node2D
var effects_layer: Node2D
var fg_layer: Node2D
var player_node: Node2D
var player_shadow: Sprite2D
var camera: Camera2D
var ui_layer: CanvasLayer
var zone_label: Label
var hp_bar_bg: ColorRect
var hp_bar_fill: ColorRect
var combo_label: Label
var score_label: Label

# Settings / Pause
var _paused := false
var _settings_panel: Panel = null
var _settings_overlay: ColorRect = null
var _run_dust_timer := 0.0

# Hero
var _hero: CombatVFX.DaiVietWarrior

# Skill UI
var _skill_dash_bg: ColorRect
var _skill_dash_fill: ColorRect
var _skill_dash_label: Label
var _skill_loc_bg: ColorRect
var _skill_loc_fill: ColorRect
var _skill_loc_label: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_create_layers()
	_create_player()
	_create_ui()
	_build_sky()
	_build_ground()
	_build_foreground()
	_show_level_intro()
	_active = true

	# Nhạc nền khi bắt đầu level
	AudioManager.play_music(_create_nature_bgm(), 1.5, 0.0)


# ==========================================
# LAYERS
# ==========================================

func _create_layers() -> void:
	bg_layer = Node2D.new()
	bg_layer.name = "BG"
	bg_layer.z_index = -20
	add_child(bg_layer)

	# Parallax sub-layers
	var sky_far := Node2D.new()
	sky_far.name = "SkyFar"
	sky_far.set_meta("parallax_factor", 0.03)
	bg_layer.add_child(sky_far)

	var mountains := Node2D.new()
	mountains.name = "Mountains"
	mountains.set_meta("parallax_factor", 0.1)
	bg_layer.add_child(mountains)

	var midground := Node2D.new()
	midground.name = "Midground"
	midground.set_meta("parallax_factor", 0.2)
	bg_layer.add_child(midground)

	var mist := Node2D.new()
	mist.name = "Mist"
	mist.set_meta("parallax_factor", 0.08)
	bg_layer.add_child(mist)

	ground_layer = Node2D.new()
	ground_layer.name = "Ground"
	ground_layer.z_index = 0
	add_child(ground_layer)

	decoration_layer = Node2D.new()
	decoration_layer.name = "Deco"
	decoration_layer.z_index = 2
	add_child(decoration_layer)

	enemy_container = Node2D.new()
	enemy_container.name = "Enemies"
	enemy_container.z_index = 5
	add_child(enemy_container)

	effects_layer = Node2D.new()
	effects_layer.name = "Effects"
	effects_layer.z_index = 10
	add_child(effects_layer)

	fg_layer = Node2D.new()
	fg_layer.name = "FG"
	fg_layer.z_index = 15
	add_child(fg_layer)

	_item_layer = Node2D.new()
	_item_layer.name = "Items"
	_item_layer.z_index = 4
	add_child(_item_layer)


func _create_player() -> void:
	player_node = Node2D.new()
	player_node.name = "Player"
	player_node.position = Vector2(100, GROUND_Y)
	player_node.z_index = 5
	add_child(player_node)

	_hero = CombatVFX.DaiVietWarrior.new()
	_hero.name = "Hero"
	_hero.scale = Vector2(1.65, 1.65)
	_hero.position.y = -7.0  # Bù offset bị scale lên, căn chân bằng enemy
	player_node.add_child(_hero)

	player_shadow = Sprite2D.new()
	player_shadow.name = "Shadow"
	player_shadow.texture = _make_ellipse_tex(Color(0, 0, 0, 0.25), 32, 10)
	player_node.add_child(player_shadow)

	camera = Camera2D.new()
	camera.name = "Cam"
	camera.limit_left = 0
	camera.limit_right = int(MAP_W)
	camera.limit_top = 0
	camera.limit_bottom = int(MAP_H)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 5.0
	player_node.add_child(camera)
	camera.make_current()


func _create_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.name = "UI"
	add_child(ui_layer)

	# HP label
	var hp_lbl := Label.new()
	hp_lbl.text = "HP"
	hp_lbl.add_theme_font_size_override("font_size", 12)
	hp_lbl.add_theme_color_override("font_color", Color(0.9, 0.9, 0.8))
	hp_lbl.position = Vector2(16, 12)
	ui_layer.add_child(hp_lbl)

	hp_bar_bg = ColorRect.new()
	hp_bar_bg.size = Vector2(204, 18)
	hp_bar_bg.position = Vector2(14, 28)
	hp_bar_bg.color = Color(0.15, 0.1, 0.05, 0.8)
	hp_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(hp_bar_bg)

	hp_bar_fill = ColorRect.new()
	hp_bar_fill.size = Vector2(200, 14)
	hp_bar_fill.position = Vector2(16, 30)
	hp_bar_fill.color = Color(0.2, 0.8, 0.3)
	hp_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(hp_bar_fill)

	score_label = Label.new()
	score_label.text = "Score: 0"
	score_label.add_theme_font_size_override("font_size", 14)
	score_label.add_theme_color_override("font_color", Color(1, 0.9, 0.5))
	score_label.position = Vector2(16, 52)
	ui_layer.add_child(score_label)

	combo_label = Label.new()
	combo_label.add_theme_font_size_override("font_size", 18)
	combo_label.add_theme_color_override("font_color", Color(1, 0.6, 0.2))
	combo_label.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	combo_label.offset_left = -120
	combo_label.offset_top = 20
	ui_layer.add_child(combo_label)

	# Zone label with background
	var zone_bg := Panel.new()
	var zone_bg_style := StyleBoxFlat.new()
	zone_bg_style.bg_color = Color(0.0, 0.0, 0.0, 0.65)
	zone_bg_style.border_color = Color(1.0, 0.8, 0.3, 0.5)
	zone_bg_style.set_border_width_all(2)
	zone_bg_style.set_corner_radius_all(8)
	zone_bg.add_theme_stylebox_override("panel", zone_bg_style)
	zone_bg.set_anchors_preset(Control.PRESET_CENTER_TOP)
	zone_bg.offset_top = 50
	zone_bg.offset_left = -160
	zone_bg.offset_right = 160
	zone_bg.offset_bottom = 100
	zone_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	zone_bg.modulate.a = 0.0
	zone_bg.name = "ZoneBg"
	ui_layer.add_child(zone_bg)

	zone_label = Label.new()
	zone_label.add_theme_font_size_override("font_size", 28)
	zone_label.add_theme_color_override("font_color", Color(1, 0.9, 0.35))
	zone_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	zone_label.add_theme_constant_override("outline_size", 4)
	zone_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	zone_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	zone_label.offset_top = 60
	zone_label.offset_left = -150
	zone_label.offset_right = 150
	zone_label.modulate.a = 0.0
	ui_layer.add_child(zone_label)

	# Settings button (top-right)
	var settings_btn := Button.new()
	settings_btn.text = "⚙️"
	settings_btn.add_theme_font_size_override("font_size", 20)
	var sb_normal := StyleBoxFlat.new()
	sb_normal.bg_color = Color(0.0, 0.0, 0.0, 0.5)
	sb_normal.set_corner_radius_all(6)
	sb_normal.set_border_width_all(1)
	sb_normal.border_color = Color(0.8, 0.7, 0.3, 0.4)
	var sb_hover := StyleBoxFlat.new()
	sb_hover.bg_color = Color(0.15, 0.12, 0.2, 0.8)
	sb_hover.set_corner_radius_all(6)
	sb_hover.set_border_width_all(1)
	sb_hover.border_color = Color(1.0, 0.8, 0.3, 0.8)
	settings_btn.add_theme_stylebox_override("normal", sb_normal)
	settings_btn.add_theme_stylebox_override("hover", sb_hover)
	settings_btn.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	settings_btn.offset_left = -50
	settings_btn.offset_right = -10
	settings_btn.offset_top = 10
	settings_btn.offset_bottom = 46
	settings_btn.pressed.connect(_pause_game)
	ui_layer.add_child(settings_btn)

	# SKILL COOLDOWN UI
	var skill_panel := HBoxContainer.new()
	skill_panel.name = "SkillPanel"
	skill_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	skill_panel.offset_left = 18
	skill_panel.offset_bottom = -18
	skill_panel.offset_top = -62
	skill_panel.add_theme_constant_override("separation", 10)
	ui_layer.add_child(skill_panel)

	# -- Dash skill (F) --
	var dash_container := VBoxContainer.new()
	dash_container.add_theme_constant_override("separation", 2)
	skill_panel.add_child(dash_container)

	var dash_key_lbl := Label.new()
	dash_key_lbl.text = "F"
	dash_key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dash_key_lbl.add_theme_font_size_override("font_size", 10)
	dash_key_lbl.add_theme_color_override("font_color", Color(0.7, 0.65, 0.5, 0.8))
	dash_container.add_child(dash_key_lbl)

	_skill_dash_bg = ColorRect.new()
	_skill_dash_bg.custom_minimum_size = Vector2(42, 42)
	_skill_dash_bg.color = Color(0.1, 0.08, 0.05, 0.85)
	_skill_dash_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dash_container.add_child(_skill_dash_bg)

	_skill_dash_fill = ColorRect.new()
	_skill_dash_fill.size = Vector2(42, 0)
	_skill_dash_fill.position = Vector2(0, 42)
	_skill_dash_fill.color = Color(0.15, 0.12, 0.08, 0.7)
	_skill_dash_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skill_dash_bg.add_child(_skill_dash_fill)

	var dash_icon := Label.new()
	dash_icon.text = "⚡"
	dash_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dash_icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	dash_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	dash_icon.add_theme_font_size_override("font_size", 20)
	_skill_dash_bg.add_child(dash_icon)

	_skill_dash_label = Label.new()
	_skill_dash_label.text = ""
	_skill_dash_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skill_dash_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_skill_dash_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_skill_dash_label.add_theme_font_size_override("font_size", 14)
	_skill_dash_label.add_theme_color_override("font_color", Color(1, 0.9, 0.4))
	_skill_dash_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skill_dash_bg.add_child(_skill_dash_label)

	# -- Lốc Kiếm skill (E) --
	var loc_container := VBoxContainer.new()
	loc_container.add_theme_constant_override("separation", 2)
	skill_panel.add_child(loc_container)

	var loc_key_lbl := Label.new()
	loc_key_lbl.text = "E"
	loc_key_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loc_key_lbl.add_theme_font_size_override("font_size", 10)
	loc_key_lbl.add_theme_color_override("font_color", Color(0.7, 0.65, 0.5, 0.8))
	loc_container.add_child(loc_key_lbl)

	_skill_loc_bg = ColorRect.new()
	_skill_loc_bg.custom_minimum_size = Vector2(42, 42)
	_skill_loc_bg.color = Color(0.05, 0.1, 0.12, 0.85)
	_skill_loc_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	loc_container.add_child(_skill_loc_bg)

	_skill_loc_fill = ColorRect.new()
	_skill_loc_fill.size = Vector2(42, 0)
	_skill_loc_fill.position = Vector2(0, 42)
	_skill_loc_fill.color = Color(0.08, 0.15, 0.18, 0.7)
	_skill_loc_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skill_loc_bg.add_child(_skill_loc_fill)

	var loc_icon := Label.new()
	loc_icon.text = "🌀"
	loc_icon.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loc_icon.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	loc_icon.set_anchors_preset(Control.PRESET_FULL_RECT)
	loc_icon.add_theme_font_size_override("font_size", 20)
	_skill_loc_bg.add_child(loc_icon)

	_skill_loc_label = Label.new()
	_skill_loc_label.text = ""
	_skill_loc_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_skill_loc_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_skill_loc_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_skill_loc_label.add_theme_font_size_override("font_size", 14)
	_skill_loc_label.add_theme_color_override("font_color", Color(0.4, 0.95, 1.0))
	_skill_loc_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skill_loc_bg.add_child(_skill_loc_label)


func _show_level_intro() -> void:
	var panel := ColorRect.new()
	panel.color = Color(0.02, 0.02, 0.05, 0.92)
	panel.size = Vector2(320, 200)
	panel.position = Vector2(20, 250)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(panel)
	var title := Label.new()
	title.text = "MÀN 2 — ĐƯỜNG LÊN NÚI"
	title.add_theme_font_size_override("font_size", 18)
	title.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	title.position = Vector2(25, 15)
	panel.add_child(title)
	var desc := Label.new()
	desc.text = "Kỹ năng: E — Lốc Kiếm\nXoay kiếm tạo lốc cuốn\nCooldown: 5 giây\n\nA/D: Di chuyển | Space: Nhảy\nJ/Enter: Chém | F: Lướt kiếm\nE: Lốc Kiếm"
	desc.add_theme_font_size_override("font_size", 12)
	desc.add_theme_color_override("font_color", Color(0.85, 0.82, 0.7))
	desc.position = Vector2(25, 50)
	panel.add_child(desc)
	var tw := create_tween()
	tw.tween_interval(5.0)
	tw.tween_property(panel, "modulate:a", 0.0, 1.5)
	tw.tween_callback(panel.queue_free)


# ==========================================
# GAME LOOP
# ==========================================

func _process(delta: float) -> void:
	if not _active or _paused:
		return

	# ═══ HIT-STOP: đóng băng game khi hit ═══
	if _hitstop_timer > 0:
		_hitstop_timer -= delta
		if _hitstop_timer > 0:
			return  # Đóng băng mọi thứ — chỉ trừ timer

	if _atk_cd > 0:
		_atk_cd -= delta
	if _dash_cd > 0:
		_dash_cd -= delta
	# Invincibility timer (post-dodge i-frames)
	if _invincible_timer > 0:
		_invincible_timer -= delta
		if _invincible_timer <= 0:
			_player_invincible = false
	# Player is invincible when airborne or dashing
	if not _on_ground or _hero.anim_state == "dash":
		_player_invincible = true
	elif _invincible_timer <= 0:
		_player_invincible = false
	if _loc_kiem_cd > 0:
		_loc_kiem_cd -= delta
	if _combo_timer > 0:
		_combo_timer -= delta
		if _combo_timer <= 0:
			combo = 0

	# ═══ INPUT BUFFER: kiểm tra buffer khi cooldown hết ═══
	if _input_buffer_timer > 0:
		_input_buffer_timer -= delta
		if _input_buffer_timer <= 0:
			_input_buffered_action = ""
	if _input_buffered_action == "attack" and _atk_cd <= 0:
		_input_buffered_action = ""
		_input_buffer_timer = 0.0
		_on_atk()

	# Auto-pickup boss skill drop
	if _boss_skill_drop and is_instance_valid(_boss_skill_drop):
		if absf(player_node.position.x - _boss_skill_drop.position.x) < 60:
			_pickup_boss_skill()

	# ═══ CAMERA SHAKE: decay mượt ═══
	if _shake_timer > 0:
		_shake_timer -= delta
		# Exponential decay — rung mạnh lúc đầu, giảm dần
		var decay_factor := _shake_timer / _shake_decay if _shake_decay > 0 else 0.0
		var cur_intensity := _shake_intensity * decay_factor * decay_factor  # quadratic decay
		camera.offset = Vector2(
			randf_range(-cur_intensity, cur_intensity),
			randf_range(-cur_intensity, cur_intensity)
		)
		if _shake_timer <= 0:
			camera.offset = Vector2.ZERO

	_do_player(delta)
	_check_zone()
	_do_enemies(delta)
	_do_companions(delta)  # ══ AI bạn đồng hành ══
	_do_items(delta)
	_do_falling_rocks(delta)
	_do_storm(delta)
	_update_ui()
	_update_parallax()
	if _bonus_dmg_timer > 0:
		_bonus_dmg_timer -= delta
		if _bonus_dmg_timer <= 0:
			_bonus_dmg = 0


func _do_player(delta: float) -> void:
	_move_x = 0.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		_move_x = 1.0
	elif Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		_move_x = -1.0

	var _prev_x := player_node.position.x
	player_node.position.x += _move_x * 210.0 * delta
	player_node.position.x = clampf(player_node.position.x, 30, MAP_W - 30)

	# Block by ground rocks — phải nhảy qua, không đi xuyên
	if _on_ground:
		for gr in _ground_rocks:
			var grx: float = float(gr["x"])
			var grs: float = float(gr["size"])
			if absf(player_node.position.x - grx) < grs * 0.7:
				# Chặn lại — phải nhảy qua
				player_node.position.x = _prev_x

	if _move_x != 0:
		_face_right = _move_x > 0
		_hero.facing_right = _face_right
		if _hero.anim_state == "idle":
			_hero.anim_state = "run"
		# Bụi chạy
		if _on_ground:
			_run_dust_timer -= delta
			if _run_dust_timer <= 0:
				_run_dust_timer = 0.15
				_spawn_run_dust()
	else:
		if _hero.anim_state == "run":
			_hero.anim_state = "idle"
		_run_dust_timer = 0.0

	# Fall off rock edge — nếu đứng trên đá mà đi ra ngoài mép thì rơi xuống
	if _on_ground and player_node.position.y < GROUND_Y - 2:
		var still_on_rock := false
		for gr in _ground_rocks:
			var grx: float = float(gr["x"])
			var grs: float = float(gr["size"])
			if absf(player_node.position.x - grx) < grs * 0.6:
				still_on_rock = true
				break
		if not still_on_rock:
			_on_ground = false
			_vel_y = 0.0

	# Gravity
	if not _on_ground:
		_vel_y += 950.0 * delta
		player_node.position.y += _vel_y * delta
		# Check landing on rocks
		for gr in _ground_rocks:
			var grx: float = float(gr["x"])
			var grs: float = float(gr["size"])
			if absf(player_node.position.x - grx) < grs * 0.6:
				var rock_top: float = GROUND_Y - grs
				if player_node.position.y >= rock_top and _vel_y > 0:
					player_node.position.y = rock_top
					_on_ground = true
					_vel_y = 0.0
					if _hero.anim_state == "jump":
						_hero.anim_state = "idle"
					if not _was_on_ground:
						_spawn_landing_dust()
						_was_on_ground = true
		if player_node.position.y >= GROUND_Y:
			player_node.position.y = GROUND_Y
			_on_ground = true
			_vel_y = 0.0
			if _hero.anim_state == "jump":
				_hero.anim_state = "idle"
			if not _was_on_ground:
				_spawn_landing_dust()
				_was_on_ground = true
		if not _on_ground:
			_was_on_ground = false

	# Shadow
	player_shadow.position.y = GROUND_Y - player_node.position.y + 4
	player_shadow.modulate.a = clampf(1.0 - (GROUND_Y - player_node.position.y) / 200.0, 0.1, 0.3)


func _input(event: InputEvent) -> void:
	# ESC luôn hoạt động (kể cả khi pause)
	if event is InputEventKey and event.pressed and not event.echo:
		var ek := event as InputEventKey
		if ek.keycode == KEY_ESCAPE:
			if _paused:
				_resume_game()
			else:
				_pause_game()
			get_viewport().set_input_as_handled()
			return

	if not _active or _paused:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.keycode == KEY_ENTER or key.keycode == KEY_J:
			# ═══ INPUT BUFFER: nếu đang cooldown, lưu vào buffer ═══
			if _atk_cd > 0:
				_input_buffered_action = "attack"
				_input_buffer_timer = INPUT_BUFFER_WINDOW
			else:
				_on_atk()
			get_viewport().set_input_as_handled()
		elif key.keycode == KEY_SPACE or key.keycode == KEY_W:
			_on_jump()
			get_viewport().set_input_as_handled()
		elif key.keycode == KEY_F or key.keycode == KEY_K:
			_on_dash()
			get_viewport().set_input_as_handled()
		elif key.keycode == KEY_E:
			_on_loc_kiem()
			get_viewport().set_input_as_handled()
		elif key.keycode == KEY_G:
			_on_rescue()
			get_viewport().set_input_as_handled()

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			# ═══ INPUT BUFFER: buffer cho mouse click ═══
			if _atk_cd > 0:
				_input_buffered_action = "attack"
				_input_buffer_timer = INPUT_BUFFER_WINDOW
			else:
				_on_atk()
			get_viewport().set_input_as_handled()


# ==========================================
# PAUSE / SETTINGS
# ==========================================

func _pause_game() -> void:
	if _paused:
		return
	_paused = true
	get_tree().paused = true
	_build_settings_panel()

func _resume_game() -> void:
	if not _paused:
		return
	_paused = false
	get_tree().paused = false
	if _settings_overlay and is_instance_valid(_settings_overlay):
		_settings_overlay.queue_free()
		_settings_overlay = null
	if _settings_panel and is_instance_valid(_settings_panel):
		_settings_panel.queue_free()
		_settings_panel = null

func _build_settings_panel() -> void:
	# Overlay tối
	_settings_overlay = ColorRect.new()
	_settings_overlay.color = Color(0.0, 0.0, 0.0, 0.55)
	_settings_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_settings_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_overlay.process_mode = Node.PROCESS_MODE_ALWAYS
	ui_layer.add_child(_settings_overlay)

	# Panel chính
	_settings_panel = Panel.new()
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.08, 0.07, 0.12, 0.95)
	ps.border_color = Color(0.9, 0.75, 0.3, 0.7)
	ps.set_border_width_all(2)
	ps.set_corner_radius_all(10)
	_settings_panel.add_theme_stylebox_override("panel", ps)
	_settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	_settings_panel.offset_left = -180
	_settings_panel.offset_right = 180
	_settings_panel.offset_top = -220
	_settings_panel.offset_bottom = 220
	_settings_panel.process_mode = Node.PROCESS_MODE_ALWAYS
	ui_layer.add_child(_settings_panel)

	# Title
	var title := Label.new()
	title.text = "⚙️ CÀI ĐẶT"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(10, 12)
	title.size = Vector2(340, 30)
	_settings_panel.add_child(title)

	# Separator
	var sep := ColorRect.new()
	sep.color = Color(0.9, 0.75, 0.3, 0.3)
	sep.position = Vector2(20, 48)
	sep.size = Vector2(320, 1)
	_settings_panel.add_child(sep)

	# ═══ Âm lượng Nhạc ═══
	var music_lbl := Label.new()
	music_lbl.text = "🎵 Âm lượng nhạc"
	music_lbl.add_theme_font_size_override("font_size", 14)
	music_lbl.add_theme_color_override("font_color", Color(0.85, 0.82, 0.7))
	music_lbl.position = Vector2(20, 60)
	music_lbl.size = Vector2(200, 20)
	_settings_panel.add_child(music_lbl)

	var music_slider := HSlider.new()
	music_slider.min_value = 0.0
	music_slider.max_value = 1.0
	music_slider.step = 0.05
	music_slider.value = db_to_linear(AudioServer.get_bus_volume_db(0))
	music_slider.position = Vector2(20, 85)
	music_slider.size = Vector2(320, 20)
	music_slider.process_mode = Node.PROCESS_MODE_ALWAYS
	music_slider.value_changed.connect(func(val: float):
		AudioServer.set_bus_volume_db(0, linear_to_db(val))
	)
	_settings_panel.add_child(music_slider)

	# ═══ Âm lượng SFX ═══
	var sfx_lbl := Label.new()
	sfx_lbl.text = "🔊 Âm lượng hiệu ứng"
	sfx_lbl.add_theme_font_size_override("font_size", 14)
	sfx_lbl.add_theme_color_override("font_color", Color(0.85, 0.82, 0.7))
	sfx_lbl.position = Vector2(20, 115)
	sfx_lbl.size = Vector2(200, 20)
	_settings_panel.add_child(sfx_lbl)

	var sfx_bus_idx := AudioServer.get_bus_index("SFX") if AudioServer.get_bus_index("SFX") >= 0 else 0
	var sfx_slider := HSlider.new()
	sfx_slider.min_value = 0.0
	sfx_slider.max_value = 1.0
	sfx_slider.step = 0.05
	sfx_slider.value = db_to_linear(AudioServer.get_bus_volume_db(sfx_bus_idx))
	sfx_slider.position = Vector2(20, 140)
	sfx_slider.size = Vector2(320, 20)
	sfx_slider.process_mode = Node.PROCESS_MODE_ALWAYS
	sfx_slider.value_changed.connect(func(val: float):
		AudioServer.set_bus_volume_db(sfx_bus_idx, linear_to_db(val))
	)
	_settings_panel.add_child(sfx_slider)

	# ═══ Rung màn hình ═══
	var shake_cb := CheckButton.new()
	shake_cb.text = "📳 Rung màn hình"
	shake_cb.button_pressed = true
	shake_cb.add_theme_font_size_override("font_size", 14)
	shake_cb.add_theme_color_override("font_color", Color(0.85, 0.82, 0.7))
	shake_cb.position = Vector2(20, 175)
	shake_cb.size = Vector2(320, 30)
	shake_cb.process_mode = Node.PROCESS_MODE_ALWAYS
	shake_cb.toggled.connect(func(on: bool):
		if not on:
			_shake_intensity = 0.0
			_shake_decay = 0.0
	)
	_settings_panel.add_child(shake_cb)

	# ═══ Buttons ═══
	var btn_style := StyleBoxFlat.new()
	btn_style.bg_color = Color(0.15, 0.13, 0.2, 0.9)
	btn_style.border_color = Color(0.7, 0.6, 0.3, 0.5)
	btn_style.set_border_width_all(1)
	btn_style.set_corner_radius_all(6)

	var btn_hover := StyleBoxFlat.new()
	btn_hover.bg_color = Color(0.25, 0.2, 0.35, 0.95)
	btn_hover.border_color = Color(1.0, 0.8, 0.3, 0.8)
	btn_hover.set_border_width_all(1)
	btn_hover.set_corner_radius_all(6)

	# Tiếp tục
	var resume_btn := Button.new()
	resume_btn.text = "▶ Tiếp tục"
	resume_btn.add_theme_font_size_override("font_size", 15)
	resume_btn.add_theme_stylebox_override("normal", btn_style)
	resume_btn.add_theme_stylebox_override("hover", btn_hover)
	resume_btn.add_theme_color_override("font_color", Color(0.4, 1.0, 0.5))
	resume_btn.position = Vector2(40, 280)
	resume_btn.size = Vector2(280, 36)
	resume_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	resume_btn.pressed.connect(_resume_game)
	_settings_panel.add_child(resume_btn)

	# Chơi lại
	var restart_btn := Button.new()
	restart_btn.text = "🔄 Chơi lại"
	restart_btn.add_theme_font_size_override("font_size", 15)
	restart_btn.add_theme_stylebox_override("normal", btn_style)
	restart_btn.add_theme_stylebox_override("hover", btn_hover)
	restart_btn.add_theme_color_override("font_color", Color(1.0, 0.85, 0.3))
	restart_btn.position = Vector2(40, 325)
	restart_btn.size = Vector2(280, 36)
	restart_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	restart_btn.pressed.connect(func():
		get_tree().paused = false
		get_tree().reload_current_scene()
	)
	_settings_panel.add_child(restart_btn)

	# Thoát
	var quit_btn := Button.new()
	quit_btn.text = "🚪 Về menu chính"
	quit_btn.add_theme_font_size_override("font_size", 15)
	quit_btn.add_theme_stylebox_override("normal", btn_style)
	quit_btn.add_theme_stylebox_override("hover", btn_hover)
	quit_btn.add_theme_color_override("font_color", Color(1.0, 0.3, 0.2))
	quit_btn.position = Vector2(40, 370)
	quit_btn.size = Vector2(280, 36)
	quit_btn.process_mode = Node.PROCESS_MODE_ALWAYS
	quit_btn.pressed.connect(func():
		get_tree().paused = false
		SceneManager.transition_to("res://scenes/main_menu/main_menu.tscn")
	)
	_settings_panel.add_child(quit_btn)

func _on_atk() -> void:
	if _atk_cd > 0:
		return
	_atk_cd = 0.26

	combo += 1
	if combo > 3:
		combo = 1
	_combo_timer = 0.8

	_hero.play_attack(combo)
	AudioManager.play_sfx(SfxGenerator.create_sword_swing(), -3.0)
	_spawn_slash_arc(combo)

	# ═══ ATTACK LUNGE: đẩy nhân vật về phía trước khi chém ═══
	# Combo càng cao lunge càng xa — tạo cảm giác đòn đánh có lực
	var dir := 1.0 if _face_right else -1.0
	var lunge_dist := LUNGE_DISTANCE * (0.7 + combo * 0.15)  # combo 1=30px, 2=36px, 3=42px
	var lunge_tw := create_tween()
	lunge_tw.tween_property(player_node, "position:x",
		player_node.position.x + dir * lunge_dist, 0.08).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)



	var atk_range := 70.0
	var hit_any := false
	for en in enemy_container.get_children():
		if not en.has_meta("alive") or not (en.get_meta("alive") as bool):
			continue
		var dx := absf(player_node.position.x - en.position.x)
		if dx < atk_range:
			var dmg := 10 + combo * 5
			_dmg_enemy(en, dmg)
			hit_any = true

	if hit_any:
		# ═══ HIT-STOP: đóng băng thời gian tỉ lệ combo ═══
		# Combo 1: 0.05s, Combo 2: 0.07s, Combo 3: 0.10s
		_apply_hitstop(0.03 + combo * 0.025)
		# ═══ CAMERA SHAKE: cường độ tỉ lệ combo ═══
		_shake_pro(1.5 + combo * 1.0, 0.08 + combo * 0.02)
		AudioManager.play_sfx(SfxGenerator.create_sword_hit(), -2.0)


func _on_jump() -> void:
	if _on_ground:
		_on_ground = false
		_vel_y = -420.0
		_hero.anim_state = "jump"
		if _hero.has_method("play_jump"):
			_hero.play_jump()
		_spawn_jump_dust()
		AudioManager.play_sfx(SfxGenerator.create_player_jump(), -5.0)


func _on_dash() -> void:
	if _dash_cd > 0:
		return
	_dash_cd = 1.2
	_player_invincible = true
	_invincible_timer = 0.3  # 300ms i-frames after dash ends
	var dir := 1.0 if _face_right else -1.0
	_hero.anim_state = "dash"
	if _hero.has_method("play_dash"):
		_hero.play_dash()
	AudioManager.play_sfx(SfxGenerator.create_skill_q_dash(), -2.0)
	_spawn_dash_afterimage()
	# Dash trail
	for i in 8:
		var streak := Polygon2D.new()
		var sx := player_node.position.x - dir * i * 12.0
		var sy := player_node.position.y - 25.0 + randf_range(-5, 5)
		var sw := 6.0 - i * 0.5
		var sh := 30.0 - i * 2.0
		streak.polygon = PackedVector2Array([
			Vector2(sx - sw * 0.5, sy - sh * 0.5),
			Vector2(sx + sw * 0.5, sy - sh * 0.3),
			Vector2(sx + sw * 0.3, sy + sh * 0.5),
			Vector2(sx - sw * 0.3, sy + sh * 0.4)])
		streak.color = Color(1.0, 0.85 - i * 0.05, 0.3, 0.55 - i * 0.06)
		streak.z_index = 8
		effects_layer.add_child(streak)
		var ttw := create_tween()
		ttw.tween_property(streak, "modulate:a", 0.0, 0.2 + i * 0.04)
		ttw.tween_callback(streak.queue_free)
	# Sword thrust speed line
	var thrust := Polygon2D.new()
	var tp := player_node.position
	thrust.polygon = PackedVector2Array([
		Vector2(tp.x, tp.y - 28), Vector2(tp.x + dir * 70, tp.y - 26),
		Vector2(tp.x + dir * 90, tp.y - 25), Vector2(tp.x + dir * 70, tp.y - 24),
		Vector2(tp.x, tp.y - 22)])
	thrust.color = Color(0.95, 0.9, 0.7, 0.7)
	thrust.z_index = 12
	effects_layer.add_child(thrust)
	var ttw2 := create_tween()
	ttw2.tween_property(thrust, "modulate:a", 0.0, 0.25)
	ttw2.tween_callback(thrust.queue_free)
	# Movement
	var tw := create_tween()
	tw.tween_property(player_node, "position:x", player_node.position.x + dir * 140.0, 0.12).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): _hero.anim_state = "idle")
	for en in enemy_container.get_children():
		if not en.has_meta("alive") or not (en.get_meta("alive") as bool):
			continue
		var dx := absf(player_node.position.x - en.position.x)
		if dx < 150:
			_dmg_enemy(en, 20)
	_shake(3.5, 0.08)


func _on_loc_kiem() -> void:
	# ═══ LỐC KIẾM — CHÉM LIÊN TỤC RA KIẾM KHÍ TẦM XA ═══
	if _loc_kiem_cd > 0 or _atk_cd > 0:
		return
	_loc_kiem_cd = 5.0
	_atk_cd = 1.8

	var dir := 1.0 if _face_right else -1.0
	var cx := player_node.position.x
	var cy := player_node.position.y - 30

	AudioManager.play_sfx(SfxGenerator.create_skill_e_spin(), 0.0)

	# Chém liên tục 5 nhát — mỗi nhát bắn ra kiếm khí tầm xa
	for i in 5:
		var delay := i * 0.18
		var slash_y := randf_range(-10, 10)
		var ki_col_arr := [
			Color(0.2, 0.85, 1.0, 0.95),
			Color(0.4, 0.95, 1.0, 0.9),
			Color(0.8, 0.95, 1.0, 0.85),
			Color(0.3, 0.9, 0.7, 0.9),
			Color(0.6, 0.85, 1.0, 0.9),
		]
		var ki_color: Color = ki_col_arr[i]

		var tw := create_tween()
		tw.tween_interval(delay)
		tw.tween_callback(func():
			if not _active:
				return
			# Animation chém kiếm khí
			if _hero.has_method("play_skill_e"):
				_hero.play_skill_e()
			else:
				_hero.play_attack(randi_range(1, 3))
			AudioManager.play_sfx(SfxGenerator.create_sword_swing(), -3.0)
			_shake(2.5, 0.05)

			# ═══ KIẾM QUANG — Vệt chém mỏng sắc ═══
			var ki := Node2D.new()
			ki.position = Vector2(cx + dir * 40, cy + slash_y)
			ki.z_index = 80
			effects_layer.add_child(ki)

			# Vệt kiếm quang: cung mỏng sắc dọc
			var slash2 := Polygon2D.new()
			var sw2 := 16.0
			var sh2 := 40.0
			var b_pts := PackedVector2Array()
			b_pts.append(Vector2(sw2 * 0.3, -sh2))
			b_pts.append(Vector2(sw2 * 0.8, -sh2 * 0.85))
			b_pts.append(Vector2(sw2 * 1.0, -sh2 * 0.6))
			b_pts.append(Vector2(sw2 * 1.1, -sh2 * 0.3))
			b_pts.append(Vector2(sw2 * 1.15, 0))
			b_pts.append(Vector2(sw2 * 1.1, sh2 * 0.3))
			b_pts.append(Vector2(sw2 * 1.0, sh2 * 0.6))
			b_pts.append(Vector2(sw2 * 0.8, sh2 * 0.85))
			b_pts.append(Vector2(sw2 * 0.3, sh2))
			b_pts.append(Vector2(sw2 * 0.0, sh2 * 0.8))
			b_pts.append(Vector2(-sw2 * 0.15, sh2 * 0.5))
			b_pts.append(Vector2(-sw2 * 0.2, 0))
			b_pts.append(Vector2(-sw2 * 0.15, -sh2 * 0.5))
			b_pts.append(Vector2(sw2 * 0.0, -sh2 * 0.8))
			slash2.polygon = b_pts
			slash2.scale.x = dir
			slash2.color = ki_color
			ki.add_child(slash2)

			# Lõi sáng trắng mỏng
			var core2 := Polygon2D.new()
			var c_pts := PackedVector2Array()
			c_pts.append(Vector2(sw2 * 0.35, -sh2 * 0.85))
			c_pts.append(Vector2(sw2 * 0.65, -sh2 * 0.55))
			c_pts.append(Vector2(sw2 * 0.75, 0))
			c_pts.append(Vector2(sw2 * 0.65, sh2 * 0.55))
			c_pts.append(Vector2(sw2 * 0.35, sh2 * 0.85))
			c_pts.append(Vector2(sw2 * 0.1, sh2 * 0.6))
			c_pts.append(Vector2(sw2 * 0.0, 0))
			c_pts.append(Vector2(sw2 * 0.1, -sh2 * 0.6))
			core2.polygon = c_pts
			core2.scale.x = dir
			core2.color = Color(1, 1, 1, 0.55)
			ki.add_child(core2)

			# Đuôi vệt kéo dài
			var trail2 := Polygon2D.new()
			trail2.polygon = PackedVector2Array([
				Vector2(-sw2 * 0.2, -sh2 * 0.5),
				Vector2(-sw2 * 2.2, -sh2 * 0.1),
				Vector2(-sw2 * 3.0, 0),
				Vector2(-sw2 * 2.2, sh2 * 0.1),
				Vector2(-sw2 * 0.2, sh2 * 0.5)])
			trail2.scale.x = dir
			trail2.color = Color(ki_color.r, ki_color.g, ki_color.b, 0.25)
			ki.add_child(trail2)

			# Bay đi xa
			var fly_end := ki.position.x + 500.0 * dir
			var fly_tw := create_tween()
			fly_tw.tween_property(ki, "position:x", fly_end, 0.5).set_ease(Tween.EASE_OUT)
			fly_tw.parallel().tween_property(ki, "modulate:a", 0.0, 0.55)
			fly_tw.tween_callback(ki.queue_free)

			# Sát thương: bay qua đâu đánh đó
			var ki_start_x := ki.position.x
			for en in enemy_container.get_children():
				if not en.has_meta("alive") or not (en.get_meta("alive") as bool):
					continue
				var ex: float = en.position.x
				# Kiểm tra địch nằm trên đường bay
				if dir > 0 and ex > ki_start_x - 20 and ex < ki_start_x + 500:
					var hit_delay := absf(ex - ki_start_x) / 1000.0
					var hit_tw := create_tween()
					hit_tw.tween_interval(hit_delay)
					hit_tw.tween_callback(func():
						if en.has_meta("alive") and en.get_meta("alive") as bool:
							_dmg_enemy(en, 22)
							_spawn_sparks(en.position + Vector2(0, -30), 4)
					)
				elif dir < 0 and ex < ki_start_x + 20 and ex > ki_start_x - 500:
					var hit_delay2 := absf(ex - ki_start_x) / 1000.0
					var hit_tw2 := create_tween()
					hit_tw2.tween_interval(hit_delay2)
					hit_tw2.tween_callback(func():
						if en.has_meta("alive") and en.get_meta("alive") as bool:
							_dmg_enemy(en, 22)
							_spawn_sparks(en.position + Vector2(0, -30), 4)
					)
		)

	# Flash trung tâm
	_spawn_skill_flash(Vector2(cx, cy), Color(0.0, 0.8, 1.0, 0.7))
	_spawn_skill_flash(Vector2(cx, cy), Color(0.3, 0.9, 0.95, 0.5))


## Thử gây damage cho player — trả true nếu thành công, false nếu dodge
func _try_damage_player(dmg: float) -> bool:
	if _player_invincible:
		# Dodge! Show NÉ text
		var dodge_lbl := Label.new()
		dodge_lbl.text = "NÉ!"
		dodge_lbl.add_theme_font_size_override("font_size", 16)
		dodge_lbl.add_theme_color_override("font_color", Color(1, 0.9, 0.2))
		dodge_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		dodge_lbl.add_theme_constant_override("outline_size", 2)
		dodge_lbl.position = player_node.position + Vector2(-12, -90 + randf_range(-10, 10))
		add_child(dodge_lbl)
		var dtw := create_tween()
		dtw.tween_property(dodge_lbl, "position:y", dodge_lbl.position.y - 30, 0.6)
		dtw.parallel().tween_property(dodge_lbl, "modulate:a", 0.0, 0.6)
		dtw.tween_callback(dodge_lbl.queue_free)
		return false
	player_hp -= dmg
	if player_hp <= 0:
		player_hp = 0
		_game_over()
	return true

func _dmg_enemy(en: Node2D, dmg: int) -> void:
	var total_dmg: int = dmg + _bonus_dmg
	var hp: int = int(en.get_meta("hp")) - total_dmg
	en.set_meta("hp", hp)
	var mhp: int = int(en.get_meta("max_hp"))

	var hpf := en.get_node_or_null("HpF") as ColorRect
	if hpf:
		var bar_max_w := 86.0 if en == _boss_node else 38.0
		hpf.size.x = maxf(0, (float(hp) / float(mhp)) * bar_max_w)

	_spawn_dmg_num(en.position + Vector2(0, -77), dmg)
	_spawn_sparks(en.position + Vector2(0, -42), 4)
	_spawn_blood(en.position + Vector2(randf_range(-10, 10), randf_range(-52, -32)), 6)

	var dir: float = 1.0 if en.position.x > player_node.position.x else -1.0
	var tw := create_tween()
	tw.tween_property(en, "position:x", en.position.x + dir * 30.0, 0.08)

	var char_node := en.get_node_or_null("Char")
	if char_node and char_node.has_method("play_hit"):
		char_node.play_hit()
	AudioManager.play_sfx(SfxGenerator.create_enemy_hurt(), -4.0)

	if hp <= 0:
		_kill_enemy(en)


func _kill_enemy(en: Node2D) -> void:
	en.set_meta("alive", false)
	enemies_alive -= 1
	score += 10 + combo * 5
	AudioManager.play_sfx(SfxGenerator.create_enemy_death(), -2.0)

	var char_node := en.get_node_or_null("Char")
	if char_node and char_node.has_method("play_death"):
		char_node.play_death()

	_spawn_kill_effect(en.position + Vector2(0, -22))

	var tw := create_tween()
	tw.tween_property(en, "modulate:a", 0.0, 0.8)
	tw.tween_callback(en.queue_free)

	# Nếu giết boss → rơi vật phẩm skill rồng!
	if en == _boss_node:
		var boss_pos := en.position
		_boss_node = null
		_shake(8.0, 0.2)

		# Flash trắng ngắn
		var wflash := ColorRect.new()
		wflash.color = Color(1, 1, 0.9, 0.5)
		wflash.size = Vector2(1280, 720)
		wflash.set_anchors_preset(Control.PRESET_FULL_RECT)
		wflash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui_layer.add_child(wflash)
		var wftw := create_tween()
		wftw.tween_property(wflash, "color:a", 0.0, 0.8)
		wftw.tween_callback(wflash.queue_free)

		# Vật phẩm rơi ra — Long Quyền Ấn
		var skill_drop := Node2D.new()
		skill_drop.position = boss_pos + Vector2(0, -60)
		skill_drop.z_index = 15
		add_child(skill_drop)

		# Dragon skill icon sprite — nhỏ vừa đủ
		var skill_tex: Texture2D = load("res://assets/ChuaNguyen/dragon_skill.png")
		if skill_tex:
			var orb_spr := Sprite2D.new()
			orb_spr.texture = skill_tex
			orb_spr.scale = Vector2(0.06, 0.06)
			orb_spr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			skill_drop.add_child(orb_spr)
			# Slow spin
			var spin_tw := create_tween().set_loops()
			spin_tw.tween_property(orb_spr, "rotation", TAU, 4.0)

		# Golden glow circle behind
		var glow_circle := Polygon2D.new()
		var gpts := PackedVector2Array()
		for gi in 25:
			var ga := float(gi) / 24.0 * TAU
			gpts.append(Vector2(cos(ga) * 20, sin(ga) * 20))
		glow_circle.polygon = gpts
		glow_circle.color = Color(1.0, 0.85, 0.2, 0.4)
		skill_drop.add_child(glow_circle)
		# Pulsing glow
		var gltw := create_tween().set_loops(6)
		gltw.tween_property(glow_circle, "scale", Vector2(2.0, 2.0), 0.4)
		gltw.parallel().tween_property(glow_circle, "color:a", 0.15, 0.4)
		gltw.tween_property(glow_circle, "scale", Vector2(1.0, 1.0), 0.4)
		gltw.parallel().tween_property(glow_circle, "color:a", 0.5, 0.4)

		# Expanding light rings
		for ri in 3:
			var ring := Polygon2D.new()
			var rpts := PackedVector2Array()
			for rpi in 33:
				var ra := float(rpi) / 32.0 * TAU
				rpts.append(Vector2(cos(ra) * 5, sin(ra) * 5))
			ring.polygon = rpts
			ring.color = Color(1.0, 0.8, 0.2, 0.7)
			ring.position = Vector2.ZERO
			skill_drop.add_child(ring)
			var rtw := create_tween()
			rtw.tween_interval(ri * 0.3)
			rtw.tween_property(ring, "scale", Vector2(6.0, 6.0), 0.6)
			rtw.parallel().tween_property(ring, "color:a", 0.0, 0.6)
			rtw.tween_callback(ring.queue_free)

		# Golden sparkles
		for si in 12:
			var spark := Polygon2D.new()
			spark.polygon = PackedVector2Array([Vector2(-2,-2), Vector2(2,-2), Vector2(2,2), Vector2(-2,2)])
			spark.color = Color(1.0, randf_range(0.7, 1.0), randf_range(0.1, 0.4), 0.9)
			var angle := randf() * TAU
			spark.position = Vector2(cos(angle) * randf_range(10, 40), sin(angle) * randf_range(10, 40))
			skill_drop.add_child(spark)
			var stw := create_tween()
			stw.tween_property(spark, "position", Vector2(cos(angle) * 60, sin(angle) * 60 - 20), 0.8)
			stw.parallel().tween_property(spark, "modulate:a", 0.0, 0.8)
			stw.parallel().tween_property(spark, "scale", Vector2(2.0, 2.0), 0.5)
			stw.tween_callback(spark.queue_free)

		# Drop down animation
		var drop_tw := create_tween()
		drop_tw.tween_property(skill_drop, "position:y", boss_pos.y - 10, 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BOUNCE)

		# Float & glow
		var float_tw := create_tween().set_loops(4)
		float_tw.set_parallel(false)
		float_tw.tween_interval(0.5)
		float_tw.tween_property(skill_drop, "position:y", boss_pos.y - 20, 0.6).set_ease(Tween.EASE_IN_OUT)
		float_tw.tween_property(skill_drop, "position:y", boss_pos.y - 10, 0.6).set_ease(Tween.EASE_IN_OUT)

		# Store pickup state (auto-pickup, no G key needed)
		skill_drop.set_meta("boss_pos", boss_pos)
		_boss_skill_drop = skill_drop
		return

	if enemies_alive <= 0:
		_zone_cleared()
		_check_combat_music()


## ═══ BOSS RAGE — Kích hoạt chiêu đặc biệt ═══
func _trigger_boss_rage(boss_en: Node2D) -> void:
	_boss_rage_active = true
	var bchar := boss_en.get_node_or_null("Char")

	# 1. Flash đỏ toàn màn hình
	var flash := ColorRect.new()
	flash.color = Color(1.0, 0.1, 0.0, 0.35)
	flash.size = Vector2(1280, 720)
	flash.position = Vector2(-640, -360) + player_node.position
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash)
	var ftw := create_tween()
	ftw.tween_property(flash, "color:a", 0.0, 0.6)
	ftw.tween_callback(flash.queue_free)

	# 2. Rung mạnh
	_shake(6.0, 0.15)

	# 3. Boss defend pose
	if bchar and bchar.get("anim_state") != null:
		bchar.anim_state = "defend"

	# 4. Warning text
	var warn_lbl := Label.new()
	warn_lbl.text = "⚡ BOSS PHẪN NỘ! ⚡"
	warn_lbl.add_theme_font_size_override("font_size", 24)
	warn_lbl.add_theme_color_override("font_color", Color(1, 0.2, 0.0))
	warn_lbl.position = boss_en.position + Vector2(-80, -280)
	add_child(warn_lbl)
	var ltw := create_tween()
	ltw.tween_property(warn_lbl, "position:y", warn_lbl.position.y - 40, 1.0)
	ltw.parallel().tween_property(warn_lbl, "modulate:a", 0.0, 1.0)
	ltw.tween_callback(warn_lbl.queue_free)

	# 5. Delay rồi tung Shockwave
	var stw := create_tween()
	stw.tween_interval(0.5)
	stw.tween_callback(func():
		if not is_instance_valid(boss_en):
			_boss_rage_active = false
			return
		# Boss jump + slam
		if bchar and bchar.get("anim_state") != null:
			bchar.anim_state = "attack"
		AudioManager.play_sfx(SfxGenerator.create_sword_hit(), 0.0)
		_shake(8.0, 0.2)

		# Shockwave VFX
		var wave := _create_shockwave(boss_en.position + Vector2(0, -10))
		add_child(wave)

		# === NỔ LỚN gần boss ===
		# Vòng tròn nổ đỏ cam
		for ri in 3:
			var boom := Polygon2D.new()
			var bpts := PackedVector2Array()
			var bseg := 20
			var br := 8.0
			for bi in bseg + 1:
				var ba := float(bi) / float(bseg) * TAU
				bpts.append(Vector2(cos(ba) * br, sin(ba) * br))
			boom.polygon = bpts
			boom.color = Color(1.0, 0.25 + ri * 0.15, 0.0, 0.9)
			boom.position = boss_en.position + Vector2(randf_range(-40, 40), randf_range(-60, -10))
			add_child(boom)
			var btw := create_tween()
			btw.tween_property(boom, "scale", Vector2(8.0 + ri * 3.0, 8.0 + ri * 3.0), 0.35)
			btw.parallel().tween_property(boom, "color:a", 0.0, 0.4)
			btw.tween_callback(boom.queue_free)

		# Cột lửa bắn lên
		for fi in 5:
			var fire := Polygon2D.new()
			fire.polygon = PackedVector2Array([
				Vector2(-4, 0), Vector2(0, -25), Vector2(4, 0)])
			fire.color = Color(1.0, 0.4 + randf() * 0.3, 0.0, 0.9)
			fire.position = boss_en.position + Vector2(randf_range(-70, 70), -5)
			add_child(fire)
			var ftw2 := create_tween()
			ftw2.tween_property(fire, "position:y", fire.position.y - randf_range(80, 150), 0.5)
			ftw2.parallel().tween_property(fire, "scale", Vector2(2.5, 3.0), 0.3)
			ftw2.parallel().tween_property(fire, "modulate:a", 0.0, 0.5)
			ftw2.tween_callback(fire.queue_free)

		# Tia lửa nhiều hơn
		for i in range(20):
			var sp := Polygon2D.new()
			sp.polygon = PackedVector2Array([Vector2(-3, -3), Vector2(3, -3), Vector2(3, 3), Vector2(-3, 3)])
			sp.color = Color(1, randf_range(0.2, 0.7), 0.0)
			sp.position = boss_en.position + Vector2(randf_range(-80, 80), randf_range(-90, -5))
			add_child(sp)
			var ptw := create_tween()
			ptw.tween_property(sp, "position", sp.position + Vector2(randf_range(-100, 100), randf_range(-140, 40)), 0.7)
			ptw.parallel().tween_property(sp, "modulate:a", 0.0, 0.7)
			ptw.tween_callback(sp.queue_free)

		# Damage AoE — phạm vi gần boss 150px
		var aoe_range := 150.0
		var aoe_dmg := 20.0
		if absf(player_node.position.x - boss_en.position.x) < aoe_range:
			if _try_damage_player(aoe_dmg):
				_hero.play_hit()
				_spawn_blood(player_node.position + Vector2(0, -30), 6)

		for comp in _companions:
			if not is_instance_valid(comp) or not (comp.get_meta("alive") as bool):
				continue
			if absf(comp.position.x - boss_en.position.x) < aoe_range:
				_dmg_companion(comp, int(aoe_dmg))

		_boss_rage_active = false
	)


## ═══ BOSS SKILL 1 — TRIỆU HỒI BINH LÍNH ═══
func _boss_summon_soldiers(boss_en: Node2D) -> void:
	if not is_instance_valid(boss_en) or _boss_summon_count >= 3:
		return
	_boss_summon_count += 1

	var bchar := boss_en.get_node_or_null("Char")

	# 1. Boss raise hand animation
	if bchar and bchar.get("anim_state") != null:
		bchar.anim_state = "attack"

	# 2. Warning text
	var warn := Label.new()
	warn.text = "🏴 QUÂN LÍNH ĐÂU! 🏴"
	warn.add_theme_font_size_override("font_size", 20)
	warn.add_theme_color_override("font_color", Color(1, 0.85, 0.2))
	warn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	warn.add_theme_constant_override("outline_size", 3)
	warn.position = boss_en.position + Vector2(-70, -260)
	add_child(warn)
	var wtw := create_tween()
	wtw.tween_property(warn, "position:y", warn.position.y - 30, 1.2)
	wtw.parallel().tween_property(warn, "modulate:a", 0.0, 1.2)
	wtw.tween_callback(warn.queue_free)

	# 3. Summon VFX - portals
	var num_summon := 2 + (_boss_summon_count - 1)  # 2, 3, 4 soldiers
	for si in num_summon:
		var spawn_x := boss_en.position.x + randf_range(-200, -80) if randf() > 0.5 else boss_en.position.x + randf_range(80, 200)
		var portal_pos := Vector2(spawn_x, GROUND_Y - 10)

		# Portal circle VFX
		var portal := Polygon2D.new()
		var ppts := PackedVector2Array()
		for pi in 25:
			var pa := float(pi) / 24.0 * TAU
			ppts.append(Vector2(cos(pa) * 20, sin(pa) * 8))
		portal.polygon = ppts
		portal.color = Color(0.6, 0.0, 0.8, 0.8)
		portal.position = portal_pos
		add_child(portal)

		var ptw := create_tween()
		ptw.tween_property(portal, "scale", Vector2(2.0, 2.0), 0.3)
		ptw.parallel().tween_property(portal, "color", Color(1.0, 0.5, 0.0, 0.9), 0.3)
		ptw.tween_interval(0.3)
		ptw.tween_property(portal, "modulate:a", 0.0, 0.5)
		ptw.tween_callback(portal.queue_free)

		# Spawn soldier after delay
		var stw := create_tween()
		var delay := 0.5 + si * 0.3
		stw.tween_interval(delay)
		stw.tween_callback(func():
			if not is_instance_valid(boss_en):
				return
			var etype := EType.SOLDIER if randf() > 0.3 else EType.ARCHER
			var hp_val := 40 + _boss_summon_count * 10
			var en := _make_enemy(int(spawn_x), etype, hp_val)
			en.set_meta("speed", 80)
			en.set_meta("atk_t", 0.8)
			# Spawn flash
			_spawn_sparks(Vector2(spawn_x, GROUND_Y - 20), 8)
		)

	_shake(3.0, 0.1)
	AudioManager.play_sfx(SfxGenerator.create_sword_hit(), -1.0)


## ═══ BOSS SKILL 2 — LONG QUYỀN (Dragon Strike) ═══
func _boss_dragon_strike(boss_en: Node2D) -> void:
	if not is_instance_valid(boss_en):
		return

	var bchar := boss_en.get_node_or_null("Char")
	if bchar and bchar.get("anim_state") != null:
		bchar.anim_state = "attack"

	# 1. Warning
	var warn := Label.new()
	warn.text = "🐉 LONG QUYỀN! 🐉"
	warn.add_theme_font_size_override("font_size", 22)
	warn.add_theme_color_override("font_color", Color(1, 0.3, 0.0))
	warn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	warn.add_theme_constant_override("outline_size", 3)
	warn.position = boss_en.position + Vector2(-60, -260)
	add_child(warn)
	var wtw := create_tween()
	wtw.tween_property(warn, "position:y", warn.position.y - 30, 1.0)
	wtw.parallel().tween_property(warn, "modulate:a", 0.0, 1.0)
	wtw.tween_callback(warn.queue_free)

	# 2. Charge VFX - energy gathering
	for ci in 8:
		var spark := Polygon2D.new()
		spark.polygon = PackedVector2Array([Vector2(-2, -2), Vector2(2, -2), Vector2(2, 2), Vector2(-2, 2)])
		spark.color = Color(1.0, 0.6 + randf() * 0.4, 0.0, 0.9)
		var angle := randf() * TAU
		var dist := randf_range(50, 100)
		spark.position = boss_en.position + Vector2(cos(angle) * dist, sin(angle) * dist - 40)
		add_child(spark)
		var ctw := create_tween()
		ctw.tween_property(spark, "position", boss_en.position + Vector2(0, -40), 0.4)
		ctw.parallel().tween_property(spark, "scale", Vector2(3.0, 3.0), 0.2)
		ctw.tween_property(spark, "modulate:a", 0.0, 0.1)
		ctw.tween_callback(spark.queue_free)

	# 3. Launch dragon after charge
	var facing_dir := 1.0 if bchar and bchar.facing_right else -1.0
	var dtw := create_tween()
	dtw.tween_interval(0.5)
	dtw.tween_callback(func():
		if not is_instance_valid(boss_en):
			return
		_shake(5.0, 0.12)
		AudioManager.play_sfx(SfxGenerator.create_sword_hit(), 1.0)

		# ═══ DRAGON PROJECTILE — real-time animated ═══
		var dragon_node := Node2D.new()
		dragon_node.z_index = 10
		var d_start_x := boss_en.position.x + facing_dir * 30
		var d_fly_y := boss_en.position.y - 40
		dragon_node.position = Vector2(d_start_x, d_fly_y)
		add_child(dragon_node)

		# Load texture & build 8 segments
		var dtex: Texture2D = load("res://assets/ChuaNguyen/dragon.png")
		var d_segs: Array[Sprite2D] = []
		var d_seg_n := 8
		var d_seg_positions: Array[Vector2] = []  # world-space history for chain-follow
		if dtex:
			var tw_ := dtex.get_width()
			var th_ := dtex.get_height()
			var sw_ := tw_ / d_seg_n
			for si in d_seg_n:
				var at := AtlasTexture.new()
				at.atlas = dtex
				at.region = Rect2(si * sw_, 0, sw_, th_)
				var s := Sprite2D.new()
				s.texture = at
				s.scale = Vector2(0.18, 0.18)
				s.flip_h = facing_dir < 0
				s.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
				dragon_node.add_child(s)
				d_segs.append(s)
				d_seg_positions.append(Vector2.ZERO)

		# State vars stored as meta
		dragon_node.set_meta("dir", facing_dir)
		dragon_node.set_meta("t", 0.0)
		dragon_node.set_meta("speed", 600.0)
		dragon_node.set_meta("start_x", d_start_x)
		dragon_node.set_meta("fly_y", d_fly_y)
		dragon_node.set_meta("segs", d_segs)
		dragon_node.set_meta("seg_pos", d_seg_positions)
		dragon_node.set_meta("ghost_cd", 0.0)
		dragon_node.set_meta("flame_cd", 0.0)
		dragon_node.set_meta("alive", true)
		dragon_node.set_meta("lifetime", 0.0)
		dragon_node.set_meta("scene_ref", self)
		var max_dist := 550.0
		dragon_node.set_meta("max_dist", max_dist)

		# Real-time _process via callable
		var _dragon_process := func(d: float) -> void:
			if not is_instance_valid(dragon_node) or not dragon_node.get_meta("alive"):
				return
			var dir_: float = dragon_node.get_meta("dir")
			var t_: float = dragon_node.get_meta("t") + d
			var lt: float = dragon_node.get_meta("lifetime") + d
			dragon_node.set_meta("t", t_)
			dragon_node.set_meta("lifetime", lt)
			var sy: float = dragon_node.get_meta("fly_y")
			var sx: float = dragon_node.get_meta("start_x")
			var spd: float = dragon_node.get_meta("speed")
			var segs_: Array = dragon_node.get_meta("segs")
			var seg_pos_: Array = dragon_node.get_meta("seg_pos")
			var scene_: Node = dragon_node.get_meta("scene_ref")

			# Move dragon
			dragon_node.position.x += dir_ * spd * d
			dragon_node.position.y = sy + sin(lt * TAU * 1.8) * 18

			# Head position (segment 0 follows dragon_node)
			var head_local := Vector2.ZERO
			seg_pos_[0] = head_local

			# Chain-follow: each segment follows the previous
			var seg_spacing: float = 12.0 * absf(dir_)
			for si in segs_.size():
				if si == 0:
					# Head: just undulate slightly
					var phase0 := lt * TAU * 3.5
					segs_[si].position = Vector2(0, sin(phase0) * 2.0)
					segs_[si].rotation = sin(phase0) * 0.06
					seg_pos_[si] = segs_[si].position
				else:
					# Body/tail: follow previous segment with wave
					var prev_pos: Vector2 = seg_pos_[si - 1]
					var target := prev_pos + Vector2(-dir_ * seg_spacing, 0)
					# Add sine wave perpendicular to travel
					var phase := lt * TAU * 3.0 - si * 1.1
					var amp := 2.5 + si * 1.2  # tail waves more
					target.y += sin(phase) * amp
					# Smooth follow (lerp for lag)
					var cur: Vector2 = seg_pos_[si]
					var new_pos := cur.lerp(target, minf(d * 18.0, 1.0))
					seg_pos_[si] = new_pos
					segs_[si].position = new_pos
					# Rotation follows direction to previous
					var to_prev := prev_pos - new_pos
					segs_[si].rotation = atan2(to_prev.y, to_prev.x * dir_) * 0.5
					# Scale breathing
					var breath_scale := 0.18 + sin(lt * 8.0 + si * 0.5) * 0.008
					segs_[si].scale = Vector2(breath_scale, breath_scale)

			# Ghost afterimage
			var gcd: float = dragon_node.get_meta("ghost_cd") - d
			if gcd <= 0 and is_instance_valid(scene_):
				gcd = 0.08
				# Create ghost copy
				var ghost := Sprite2D.new()
				ghost.texture = segs_[0].texture.atlas if segs_.size() > 0 and segs_[0].texture is AtlasTexture else null
				if ghost.texture:
					ghost.scale = Vector2(0.16, 0.16)
					ghost.flip_h = dir_ < 0
					ghost.position = dragon_node.position
					ghost.modulate = Color(1.0, 0.5, 0.1, 0.35)
					ghost.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
					ghost.z_index = 9
					scene_.add_child(ghost)
					var gtw := scene_.create_tween()
					gtw.tween_property(ghost, "modulate:a", 0.0, 0.25)
					gtw.parallel().tween_property(ghost, "scale", Vector2(0.2, 0.2), 0.25)
					gtw.tween_callback(ghost.queue_free)
			dragon_node.set_meta("ghost_cd", gcd)

			# Fire particles
			var fcd: float = dragon_node.get_meta("flame_cd") - d
			if fcd <= 0 and is_instance_valid(scene_):
				fcd = 0.04
				# Flame trail behind
				var flame := Polygon2D.new()
				var fs := randf_range(3, 7)
				flame.polygon = PackedVector2Array([
					Vector2(-fs, -fs * 0.7), Vector2(fs, 0),
					Vector2(-fs * 0.5, fs * 0.7)])
				flame.color = Color(1.0, randf_range(0.2, 0.7), 0.0, randf_range(0.6, 0.95))
				flame.position = dragon_node.position + Vector2(
					-dir_ * randf_range(20, 50), randf_range(-10, 10))
				flame.z_index = 8
				scene_.add_child(flame)
				var ftw := scene_.create_tween()
				ftw.tween_property(flame, "modulate:a", 0.0, 0.2)
				ftw.parallel().tween_property(flame, "scale", Vector2(1.8, 1.8), 0.2)
				ftw.tween_callback(flame.queue_free)

				# Fire breath at head
				if randf() > 0.4:
					var br := Polygon2D.new()
					br.polygon = PackedVector2Array([
						Vector2(0, -3), Vector2(dir_ * randf_range(10, 18), 0), Vector2(0, 3)])
					br.color = Color(1.0, randf_range(0.3, 0.7), 0.0, 0.85)
					br.position = dragon_node.position + Vector2(dir_ * 45, randf_range(-5, 5))
					br.z_index = 11
					scene_.add_child(br)
					var btw := scene_.create_tween()
					btw.tween_property(br, "position:x", br.position.x + dir_ * 15, 0.15)
					btw.parallel().tween_property(br, "modulate:a", 0.0, 0.2)
					btw.tween_callback(br.queue_free)

				# Embers
				if randf() > 0.5:
					var em := Polygon2D.new()
					em.polygon = PackedVector2Array([Vector2(-1.5,-1.5), Vector2(1.5,-1.5), Vector2(1.5,1.5), Vector2(-1.5,1.5)])
					em.color = Color(1.0, randf_range(0.6, 1.0), randf_range(0, 0.3), 0.9)
					em.position = dragon_node.position + Vector2(randf_range(-30, 30), randf_range(-15, 15))
					em.z_index = 11
					scene_.add_child(em)
					var etw := scene_.create_tween()
					etw.tween_property(em, "position", em.position + Vector2(randf_range(-25, 25), randf_range(-35, -5)), 0.4)
					etw.parallel().tween_property(em, "modulate:a", 0.0, 0.4)
					etw.tween_callback(em.queue_free)
			dragon_node.set_meta("flame_cd", fcd)

			# Check end of flight
			var traveled := absf(dragon_node.position.x - sx)
			if traveled > dragon_node.get_meta("max_dist"):
				dragon_node.set_meta("alive", false)
				var dpos := dragon_node.position
				dragon_node.queue_free()
				# Explosion
				if is_instance_valid(scene_):
					for ei in 15:
						var ex := Polygon2D.new()
						var esz := randf_range(3, 9)
						ex.polygon = PackedVector2Array([
							Vector2(-esz, -esz), Vector2(esz, -esz),
							Vector2(esz, esz), Vector2(-esz, esz)])
						ex.color = Color(1, randf_range(0.2, 0.6), 0, 0.9)
						ex.position = dpos + Vector2(randf_range(-20, 20), randf_range(-20, 20))
						ex.z_index = 12
						scene_.add_child(ex)
						var xtw := scene_.create_tween()
						xtw.tween_property(ex, "position", ex.position + Vector2(randf_range(-80, 80), randf_range(-100, 40)), 0.5)
						xtw.parallel().tween_property(ex, "scale", Vector2(2.5 + randf(), 2.5 + randf()), 0.4)
						xtw.parallel().tween_property(ex, "modulate:a", 0.0, 0.5)
						xtw.tween_callback(ex.queue_free)
					_spawn_sparks(dpos, 12)

		# Connect to scene _process via tween loop
		var proc_tw := create_tween()
		proc_tw.tween_method(func(t: float) -> void:
			if is_instance_valid(dragon_node):
				_dragon_process.call(get_process_delta_time())
		, 0.0, 1.0, 1.5)  # 1.5s max lifetime
		proc_tw.tween_callback(func():
			if is_instance_valid(dragon_node):
				dragon_node.queue_free()
		)

		# Damage check during flight
		var dmg_tw := create_tween()
		for di in 12:
			dmg_tw.tween_interval(0.08)
			dmg_tw.tween_callback(func():
				if not is_instance_valid(dragon_node):
					return
				var dx := dragon_node.position.x
				# Hit player?
				if absf(player_node.position.x - dx) < 40 and absf(player_node.position.y - dragon_node.position.y) < 50:
					if _try_damage_player(15.0):
						_hero.play_hit()
						_shake(4.0, 0.1)
						_spawn_blood(player_node.position + Vector2(0, -25), 5)
						_spawn_sparks(player_node.position + Vector2(0, -25), 6)
				# Hit companions?
				for comp in _companions:
					if not is_instance_valid(comp) or not (comp.get_meta("alive") as bool):
						continue
					if absf(comp.position.x - dx) < 35:
						_dmg_companion(comp, 12)
						_spawn_sparks(comp.position + Vector2(0, -20), 4)
			)
	)


func _create_shockwave(pos: Vector2) -> Node2D:
	var wave_node := Node2D.new()
	wave_node.position = pos

	# Expanding ring
	for ring_i in range(3):
		var ring := Polygon2D.new()
		var pts: PackedVector2Array = PackedVector2Array()
		var seg := 24
		var r := 5.0
		for i in range(seg + 1):
			var a := float(i) / float(seg) * TAU
			pts.append(Vector2(cos(a) * r, sin(a) * r * 0.3))
		ring.polygon = pts
		ring.color = Color(1.0, 0.3, 0.0, 0.8)
		wave_node.add_child(ring)

		var delay := ring_i * 0.12
		var tw := wave_node.create_tween()
		tw.tween_interval(delay)
		tw.tween_property(ring, "scale", Vector2(25.0, 12.0), 0.5).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.parallel().tween_property(ring, "color:a", 0.0, 0.5)

	# Auto-cleanup
	var ctw := wave_node.create_tween()
	ctw.tween_interval(1.0)
	ctw.tween_callback(wave_node.queue_free)

	return wave_node


func _zone_cleared() -> void:
	# Không trigger _victory ở đây — chỉ boss chết mới victory
	_check_combat_music()


func _check_combat_music() -> void:
	var has_enemies := enemies_alive > 0
	if has_enemies and not _in_combat:
		_in_combat = true
		AudioManager.play_music(SfxGenerator.create_mountain_music(), 0.5, -3.0)
	elif not has_enemies and _in_combat:
		_in_combat = false
		AudioManager.play_music(_create_nature_bgm(), 1.0, 0.0)


# ==========================================
# ENEMIES
# ==========================================

func _make_enemy(x_pos: float, etype: int = EType.SOLDIER, hp_val: int = 50) -> Node2D:
	var en := Node2D.new()
	en.position = Vector2(x_pos, GROUND_Y)
	en.set_meta("alive", true)
	en.set_meta("hp", hp_val)
	en.set_meta("max_hp", hp_val)
	en.set_meta("etype", etype)
	en.set_meta("speed", 65)
	en.set_meta("atk_t", randf_range(1.0, 1.8))
	enemy_container.add_child(en)
	enemies_alive += 1

	var char_node := CombatVFX.HeavyKnightEnemy.new()
	char_node.name = "Char"
	en.add_child(char_node)

	# HP bar
	var hpbg := ColorRect.new()
	hpbg.name = "HpBg"
	hpbg.size = Vector2(42, 5)
	hpbg.position = Vector2(-21, -80)
	hpbg.color = Color(0.2, 0.1, 0.05, 0.7)
	hpbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	en.add_child(hpbg)

	var hpf := ColorRect.new()
	hpf.name = "HpF"
	hpf.size = Vector2(38, 3)
	hpf.position = Vector2(-19, -79)
	hpf.color = Color(0.8, 0.15, 0.1)
	hpf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	en.add_child(hpf)

	return en


func _do_enemies(delta: float) -> void:
	# ═══ Boss Skill Cooldowns ═══
	if _boss_node != null and is_instance_valid(_boss_node) and not _boss_rage_active:
		_boss_summon_cd -= delta
		_boss_dragon_cd -= delta
		if _boss_dragon_cd <= 0:
			_boss_dragon_cd = randf_range(7.0, 10.0)
			_boss_dragon_strike(_boss_node)
		elif _boss_summon_cd <= 0:
			_boss_summon_cd = randf_range(14.0, 20.0)
			_boss_summon_soldiers(_boss_node)

	for en in enemy_container.get_children():
		if not en.has_meta("alive") or not (en.get_meta("alive") as bool):
			continue

		# ── Cố định Y trên mặt đất ──
		if en.position.y != GROUND_Y and not en.has_meta("jumping"):
			en.position.y = GROUND_Y

		# ── TÌM MỤC TIÊU GẦN NHẤT (player hoặc nghĩa quân) ──
		var target_x: float = player_node.position.x
		var target_is_player := true
		var target_comp: Node2D = null
		var best_dist: float = absf(player_node.position.x - en.position.x)

		for comp in _companions:
			if not is_instance_valid(comp) or not (comp.get_meta("alive") as bool):
				continue
			var cd := absf(comp.position.x - en.position.x)
			if cd < best_dist:
				best_dist = cd
				target_x = comp.position.x
				target_is_player = false
				target_comp = comp

		var dx: float = target_x - en.position.x
		var adx: float = best_dist
		var spd: float = float(en.get_meta("speed")) if en.has_meta("speed") else 65.0
		var char_node := en.get_node_or_null("Char")
		if char_node and char_node.get("facing_right") != null:
			char_node.facing_right = dx > 0

		# ── TÁCH NHAU: đẩy ra khi chồng lên nhau ──
		for other in enemy_container.get_children():
			if other == en or not other.has_meta("alive") or not (other.get_meta("alive") as bool):
				continue
			var sep_d: float = en.position.x - other.position.x
			if absf(sep_d) < 75:
				var push: float = sign(sep_d) * 80.0 * delta
				if absf(sep_d) < 10:
					push = (1.0 if randf() > 0.5 else -1.0) * 80.0 * delta
				en.position.x += push

		if adx > 50:
			# Check for rock obstacles and climb over
			var blocked := false
			for gr in _ground_rocks:
				var grx: float = float(gr["x"])
				var grs: float = float(gr["size"])
				if absf(en.position.x - grx) < grs + 5:
					var jump_tw := create_tween()
					jump_tw.tween_property(en, "position:y", GROUND_Y - grs - 20, 0.2)
					jump_tw.tween_property(en, "position:x", en.position.x + sign(dx) * (grs + 15), 0.15)
					jump_tw.tween_property(en, "position:y", GROUND_Y, 0.15)
					blocked = true
					break
			if not blocked:
				en.position.x += sign(dx) * spd * delta
			if char_node and char_node.get("anim_state") != null:
				char_node.anim_state = "walk"
		else:
			if char_node and char_node.get("anim_state") != null:
				if char_node.anim_state != "attack" and char_node.anim_state != "hit":
					char_node.anim_state = "idle"

			var atk_t: float = en.get_meta("atk_t")
			atk_t -= delta
			if atk_t <= 0:
				var is_boss_en := (en == _boss_node and _boss_node != null)
				atk_t = randf_range(0.6, 1.2) if is_boss_en else randf_range(0.7, 1.4)
				if char_node and char_node.has_method("play_attack"):
					char_node.play_attack()

				# Boss attack VFX
				if is_boss_en:
					var slash_dir: float = -1.0 if char_node.facing_right else 1.0
					var slash_pos: Vector2 = en.position + Vector2(slash_dir * -40.0, -60.0)
					var slash := CombatVFX.SkillSlashVFX.new()
					slash.position = slash_pos
					slash.arc_direction = slash_dir
					slash.slash_color = Color(1.0, 0.2, 0.1, 0.9)
					add_child(slash)
					_spawn_sparks(slash_pos, 5)
					AudioManager.play_sfx(SfxGenerator.create_sword_hit(), -2.0)
					_shake(3.0, 0.08)

				var boss_dmg_mult := 0.8 if is_boss_en else 1.0
				if target_is_player:
					# Đánh player — lính thường đánh trúng dù nhảy
					var dmg_val := (8.0 + _cur_zone * 2.5) * boss_dmg_mult
					player_hp -= dmg_val
					if player_hp <= 0:
						player_hp = 0
						_game_over()
					_hero.play_hit()
					_shake(2.0, 0.06)
					_spawn_blood(player_node.position + Vector2(0, -25), 4)
					_spawn_sparks(player_node.position + Vector2(0, -25), 3)
				else:
					# Đánh nghĩa quân
					if target_comp and is_instance_valid(target_comp):
						_dmg_companion(target_comp, int((8.0 + _cur_zone * 3.0) * boss_dmg_mult))
						_spawn_sparks(target_comp.position + Vector2(0, -30), 3)
			en.set_meta("atk_t", atk_t)


# ==========================================
# ZONE SYSTEM
# ==========================================

func _check_zone() -> void:
	var new_zone := int(player_node.position.x / (MAP_W / NUM_ZONES))
	new_zone = clampi(new_zone, 0, NUM_ZONES - 1)
	if new_zone != _cur_zone:
		_cur_zone = new_zone
		_enter_zone(_cur_zone)


func _enter_zone(z: int) -> void:

	if _zone_spawned[z]:
		return
	_zone_spawned[z] = true

	_check_combat_music()

	match z:
		0:
			# Chân Núi — 2 enemies
			_show_dialogue("Giặc phía trước! Cẩn thận!", 2.0)
			_spawn_item(550, "potion", "+30 HP")
			var e1 := _make_enemy(750, EType.SOLDIER, 45)
			e1.set_meta("atk_t", 2.5)
			_make_enemy(950, EType.SOLDIER, 45)
		1:
			# Duong Rung — collect 3 flags + ambush
			_show_dialogue("Thu thập lá cờ để đánh dấu đường!", 2.5)
			_spawn_item(1200, "flag", "Cờ Tây Sơn")
			_spawn_item(1500, "flag", "Cờ Tây Sơn")
			_spawn_item(1800, "flag", "Cờ Tây Sơn")
			_make_enemy(1400, EType.SOLDIER, 55)
			var e2 := _make_enemy(1600, EType.SOLDIER, 55)
			e2.set_meta("speed", 80)
			_make_enemy(1750, EType.ARCHER, 35)
			_make_enemy(1900, EType.SOLDIER, 60)
		2:
			# Suoi Vang — heal + giải cứu quan khởi nghĩa
			_show_dialogue("Suối vàng! Hồi sức và cứu quân khởi nghĩa!\\n+40 HP", 3.0)
			player_hp = minf(player_hp + 40, player_max_hp)
			_spawn_npc(2300, "Quân KN", "Cứu tôi với! Giặc bắt tôi làm phu!", Color(0.5, 0.5, 0.6))
			_spawn_npc(2450, "Quân KN", "Đa tạ! Tôi sẽ chiến đấu cùng anh!", Color(0.5, 0.55, 0.6))
			_make_enemy(2200, EType.SOLDIER, 60)
			_make_enemy(2350, EType.SOLDIER, 65)
			var e3 := _make_enemy(2500, EType.ARCHER, 40)
			e3.set_meta("atk_t", 1.0)
			_make_enemy(2650, EType.SOLDIER, 65)
		3:
			# Thung Lung — falling rocks + ambush + thêm quan khởi nghĩa
			_show_dialogue("CẢNH BÁO! Đá rơi từ trên núi!\\nNé tránh và cứu quân khởi nghĩa!", 2.5)
			_start_falling_rocks(2800.0, 3400.0, 8)
			_spawn_npc(3000, "Quân KN", "Cứu tôi! Chúng tôi bị giặc phục kích!", Color(0.55, 0.5, 0.6))
			_spawn_npc(3200, "Quân KN", "Anh hùng! Hãy cứu chúng tôi!", Color(0.5, 0.5, 0.58))
			var t1 := _make_enemy(2950, EType.SOLDIER, 70)
			t1.set_meta("speed", 90)
			t1.set_meta("atk_t", 0.8)
			_make_enemy(3100, EType.SOLDIER, 70)
			_make_enemy(3250, EType.ARCHER, 45)
			var behind := _make_enemy(2750, EType.SOLDIER, 65)
			behind.set_meta("speed", 85)
			_make_enemy(2650, EType.ARCHER, 40)
		4:
			# Rung Truc — scroll pickup + ninjas + quân khởi nghĩa
			_show_dialogue("Cuộn chiếu chỉ! Tăng sát thương!\\nTìm cứu quân khởi nghĩa!", 2.5)
			_spawn_item(3600, "scroll", "+10 DMG (20s)")
			_spawn_item(4000, "potion", "+25 HP")
			_spawn_npc(3700, "Quân KN", "Cảm ơn anh hùng! Tôi sẽ theo anh!", Color(0.52, 0.5, 0.58))
			for ni in 6:
				var nx := 3750 + ni * 110
				var ne := _make_enemy(nx, EType.SOLDIER, 60)
				ne.set_meta("speed", 100 + ni * 5)
				ne.set_meta("atk_t", 0.7)
		5:
			# BAO TO — Storm zone!
			_show_dialogue("Bão tố! Sấm sét đánh xuống!\nNé tránh tia sét!", 2.5)
			_start_storm()
			_spawn_item(4700, "potion", "+35 HP")
			var s1 := _make_enemy(4600, EType.SOLDIER, 65)
			s1.set_meta("speed", 70)
			_make_enemy(4800, EType.ARCHER, 50)
			var s3 := _make_enemy(4950, EType.SOLDIER, 70)
			s3.set_meta("atk_t", 0.8)
			_make_enemy(5100, EType.SOLDIER, 70)
			_make_enemy(5250, EType.ARCHER, 45)
		6:
			# Doanh Trai — BOSS Chúa Nguyễn
			_stop_storm()
			_show_dialogue("Doanh trại giặc phía trước!\nHạ Chúa Nguyễn để chiến thắng!", 2.5)
			_spawn_item(6000, "potion", "+40 HP")
			var d1 := _make_enemy(6100, EType.SOLDIER, 85)
			d1.set_meta("atk_t", 0.6)
			d1.set_meta("speed", 100)
			_make_enemy(6250, EType.ARCHER, 55)
			var d3 := _make_enemy(6400, EType.SOLDIER, 90)
			d3.set_meta("atk_t", 0.5)
			_make_enemy(6550, EType.ARCHER, 55)
			# BOSS — Chúa Nguyễn
			var boss := _make_enemy(6700, EType.SOLDIER, 800)
			# Xóa Char cũ và thay bằng ChuaNguyenBoss
			var old_char := boss.get_node_or_null("Char")
			if old_char:
				boss.remove_child(old_char)
				old_char.queue_free()
			var boss_char := CombatVFX.ChuaNguyenBoss.new()
			boss_char.name = "Char"
			boss_char.scale = Vector2(1.5, 1.5)
			boss.add_child(boss_char)
			_boss_node = boss
			boss.set_meta("speed", 55)
			boss.set_meta("atk_t", 0.4)
			var hpbg := boss.get_node_or_null("HpBg")
			var hpf := boss.get_node_or_null("HpF")
			if hpbg:
				hpbg.size = Vector2(90, 9)
				hpbg.position = Vector2(-15, -170)
			if hpf:
				hpf.size = Vector2(86, 7)
				hpf.position = Vector2(-13, -169)
			var boss_lbl := Label.new()
			boss_lbl.text = "CHÚA NGUYỄN"
			boss_lbl.add_theme_font_size_override("font_size", 14)
			boss_lbl.add_theme_color_override("font_color", Color(1, 0.15, 0.05))
			boss_lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
			boss_lbl.add_theme_constant_override("outline_size", 3)
			boss_lbl.position = Vector2(-20, -190)
			boss.add_child(boss_lbl)
		7:
			_stop_storm()
			# Không gọi _victory ở đây — phải giết Chúa Nguyễn mới thắng!


func _show_dialogue(text: String, duration: float) -> void:
	var panel := ColorRect.new()
	panel.color = Color(0, 0, 0, 0.8)
	panel.size = Vector2(500, 65)
	panel.position = Vector2(150, 580)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(panel)
	# Border
	var border := ColorRect.new()
	border.color = Color(0.8, 0.65, 0.2, 0.6)
	border.size = Vector2(500, 2)
	border.position = Vector2(0, 0)
	border.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(border)
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 15)
	lbl.add_theme_color_override("font_color", Color(1, 0.95, 0.7))
	lbl.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.position = Vector2(18, 10)
	panel.add_child(lbl)
	panel.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.3)
	tw.tween_interval(duration)
	tw.tween_property(panel, "modulate:a", 0.0, 0.8)
	tw.tween_callback(panel.queue_free)


# ==========================================
# NPC SYSTEM
# ==========================================

func _spawn_npc(x_pos: float, npc_name: String, dialogue: String, col: Color) -> void:
	var npc := Node2D.new()
	npc.position = Vector2(x_pos, GROUND_Y)
	npc.set_meta("npc_name", npc_name)
	npc.set_meta("dialogue", dialogue)
	npc.set_meta("talked", false)

	var is_farmer := npc_name == "Lao Nong"
	var is_prisoner := npc_name == "Quan KN"

	if is_prisoner:
		# ═══ TÙ BINH — Dùng sprite NghiaQuanWarrior ═══
		var char := CombatVFX.NghiaQuanWarrior.new()
		char.name = "Char"
		npc.add_child(char)
		# Xiềng xích overlay
		for cx_off in [-12, 12]:
			var chain := Polygon2D.new()
			var cpts := PackedVector2Array()
			for k in 8:
				var a := TAU * k / 7.0
				cpts.append(Vector2(cx_off + cos(a) * 3, -22 + sin(a) * 3))
			chain.polygon = cpts
			chain.color = Color(0.5, 0.5, 0.5, 0.8)
			chain.z_index = 5
			npc.add_child(chain)
	else:
		# ═══ FARMER / GENERIC NPC — Procedural ═══
		var leg_l := Polygon2D.new()
		leg_l.polygon = PackedVector2Array([
			Vector2(-5, 0), Vector2(-2, 0), Vector2(-2, -14), Vector2(-5, -14)])
		leg_l.color = col.darkened(0.3)
		npc.add_child(leg_l)
		var leg_r := Polygon2D.new()
		leg_r.polygon = PackedVector2Array([
			Vector2(2, 0), Vector2(5, 0), Vector2(5, -14), Vector2(2, -14)])
		leg_r.color = leg_l.color
		npc.add_child(leg_r)
		var body := Polygon2D.new()
		if is_farmer:
			body.polygon = PackedVector2Array([
				Vector2(-8, -14), Vector2(8, -14), Vector2(7, -38), Vector2(-7, -38)])
			body.color = Color(0.55, 0.40, 0.22)
		else:
			body.polygon = PackedVector2Array([
				Vector2(-7, -14), Vector2(7, -14), Vector2(6, -36), Vector2(-6, -36)])
			body.color = col
		npc.add_child(body)
		var arm_l := Polygon2D.new()
		arm_l.polygon = PackedVector2Array([
			Vector2(-10, -34), Vector2(-7, -34), Vector2(-8, -18), Vector2(-11, -18)])
		arm_l.color = Color(0.82, 0.68, 0.52)
		npc.add_child(arm_l)
		var arm_r := Polygon2D.new()
		arm_r.polygon = PackedVector2Array([
			Vector2(7, -34), Vector2(10, -34), Vector2(11, -18), Vector2(8, -18)])
		arm_r.color = Color(0.82, 0.68, 0.52)
		npc.add_child(arm_r)
		var head := Polygon2D.new()
		var hpts := PackedVector2Array()
		for k in 14:
			var a := TAU * k / 13.0
			hpts.append(Vector2(cos(a) * 8, -43 + sin(a) * 8))
		head.polygon = hpts
		head.color = Color(0.85, 0.72, 0.55)
		npc.add_child(head)
		var eye_l := Polygon2D.new()
		var elpts := PackedVector2Array()
		for k in 6:
			var a := TAU * k / 5.0
			elpts.append(Vector2(-3 + cos(a) * 1.5, -44 + sin(a) * 1.5))
		eye_l.polygon = elpts
		eye_l.color = Color(0.15, 0.1, 0.05)
		npc.add_child(eye_l)
		var eye_r := Polygon2D.new()
		var erpts := PackedVector2Array()
		for k in 6:
			var a := TAU * k / 5.0
			erpts.append(Vector2(3 + cos(a) * 1.5, -44 + sin(a) * 1.5))
		eye_r.polygon = erpts
		eye_r.color = Color(0.15, 0.1, 0.05)
		npc.add_child(eye_r)
		if is_farmer:
			var hat := Polygon2D.new()
			hat.polygon = PackedVector2Array([
				Vector2(-14, -49), Vector2(14, -49), Vector2(0, -65)])
			hat.color = Color(0.75, 0.65, 0.35)
			npc.add_child(hat)
			var stick := Polygon2D.new()
			stick.polygon = PackedVector2Array([
				Vector2(12, -30), Vector2(14, -30), Vector2(16, 2), Vector2(14, 2)])
			stick.color = Color(0.45, 0.30, 0.15)
			npc.add_child(stick)
			var belt := Polygon2D.new()
			belt.polygon = PackedVector2Array([
				Vector2(-8, -22), Vector2(8, -22), Vector2(8, -19), Vector2(-8, -19)])
			belt.color = Color(0.3, 0.22, 0.1)
			npc.add_child(belt)
		else:
			var trim := Polygon2D.new()
			trim.polygon = PackedVector2Array([
				Vector2(-7, -36), Vector2(7, -36), Vector2(7, -33), Vector2(-7, -33)])
			trim.color = Color(0.85, 0.72, 0.25)
			npc.add_child(trim)

	# Name label
	var nlbl := Label.new()
	nlbl.text = npc_name
	nlbl.add_theme_font_size_override("font_size", 10)
	nlbl.add_theme_color_override("font_color", Color(0.9, 0.85, 0.5))
	var label_y := -62 if is_prisoner else (-70 if not is_farmer else -78)
	nlbl.position = Vector2(-20, label_y)
	npc.add_child(nlbl)
	# "!" marker
	var mark := Label.new()
	mark.name = "Mark"
	mark.text = "!"
	mark.add_theme_font_size_override("font_size", 20)
	mark.add_theme_color_override("font_color", Color(1, 0.9, 0.2))
	var mark_y := -72 if is_prisoner else (-85 if not is_farmer else -92)
	mark.position = Vector2(-5, mark_y)
	npc.add_child(mark)
	# Bobbing animation
	var btw := create_tween().set_loops(100)
	btw.tween_property(mark, "position:y", mark.position.y - 4.0, 0.5).set_ease(Tween.EASE_IN_OUT)
	btw.tween_property(mark, "position:y", mark.position.y + 4.0, 0.5).set_ease(Tween.EASE_IN_OUT)
	_item_layer.add_child(npc)
	_npcs.append(npc)

	# ═══ HIỆU ỨNG CẦU CỨU (SOS) cho tù binh ═══
	if is_prisoner:
		# Dấu chấm than đỏ nháy (SOS marker)
		var sos := Label.new()
		sos.name = "SOS"
		sos.text = "CUU TOI!"
		sos.add_theme_font_size_override("font_size", 11)
		sos.add_theme_color_override("font_color", Color(1, 0.3, 0.2))
		sos.position = Vector2(-22, -78)
		npc.add_child(sos)
		# Nháy đỏ SOS
		var sos_tw := create_tween().set_loops(80)
		sos_tw.tween_property(sos, "modulate:a", 0.2, 0.4)
		sos_tw.tween_property(sos, "modulate:a", 1.0, 0.4)
		# Prompt "Nhấn G" (ẩn mặc định, hiển khi gần)
		var gprompt := Label.new()
		gprompt.name = "RescuePrompt"
		gprompt.text = "[G] Giai cuu"
		gprompt.add_theme_font_size_override("font_size", 12)
		gprompt.add_theme_color_override("font_color", Color(0.2, 1, 0.4))
		gprompt.position = Vector2(-25, -108)
		gprompt.visible = false
		npc.add_child(gprompt)


# ==========================================
# ITEM SYSTEM
# ==========================================

func _spawn_item(x_pos: float, item_type: String, desc: String) -> void:
	var item := Node2D.new()
	item.position = Vector2(x_pos, GROUND_Y - 20)
	item.set_meta("type", item_type)
	item.set_meta("desc", desc)
	item.set_meta("collected", false)
	# Visual based on type
	var vis := Polygon2D.new()
	var pts := PackedVector2Array()
	match item_type:
		"potion":
			# Red bottle shape
			for k in 10:
				var a := TAU * k / 9.0
				pts.append(Vector2(cos(a) * 6, sin(a) * 8))
			vis.color = Color(0.9, 0.2, 0.15, 0.85)
		"flag":
			# Triangle flag
			pts = PackedVector2Array([
				Vector2(-2, -18), Vector2(-2, 0), Vector2(12, -6)])
			vis.color = Color(0.9, 0.1, 0.05, 0.9)
			# Pole
			var pole := Polygon2D.new()
			pole.polygon = PackedVector2Array([
				Vector2(-3, -18), Vector2(-1, -18), Vector2(-1, 2), Vector2(-3, 2)])
			pole.color = Color(0.5, 0.35, 0.2)
			item.add_child(pole)
		"scroll":
			# Yellow scroll
			pts = PackedVector2Array([
				Vector2(-8, -5), Vector2(8, -5), Vector2(8, 5), Vector2(-8, 5)])
			vis.color = Color(0.9, 0.8, 0.3, 0.9)
	vis.polygon = pts
	item.add_child(vis)
	# Label
	var ilbl := Label.new()
	ilbl.text = desc
	ilbl.add_theme_font_size_override("font_size", 9)
	ilbl.add_theme_color_override("font_color", Color(1, 0.95, 0.7))
	ilbl.position = Vector2(-18, -35)
	item.add_child(ilbl)
	# Glow ring
	var glow := Polygon2D.new()
	var gpts := PackedVector2Array()
	for k in 16:
		var a := TAU * k / 15.0
		gpts.append(Vector2(cos(a) * 12, sin(a) * 12))
	glow.polygon = gpts
	glow.color = Color(1, 0.9, 0.4, 0.2)
	glow.name = "Glow"
	item.add_child(glow)
	# Float animation
	var ftw := create_tween().set_loops(100)
	ftw.tween_property(item, "position:y", GROUND_Y - 26.0, 0.8).set_ease(Tween.EASE_IN_OUT)
	ftw.tween_property(item, "position:y", GROUND_Y - 14.0, 0.8).set_ease(Tween.EASE_IN_OUT)
	_item_layer.add_child(item)
	_items.append(item)


func _do_items(delta: float) -> void:
	# ═══ RESET RESCUE PROMPT mỗi frame ═══
	_rescue_prompt_visible = false
	_nearby_prisoner = null

	# Check NPC proximity
	for npc in _npcs:
		if not is_instance_valid(npc):
			continue
		if npc.get_meta("talked") as bool:
			continue
		var nm: String = npc.get_meta("npc_name")
		var dx: float = absf(player_node.position.x - npc.position.x)
		if dx < 70:
			if nm == "Quân KN":
				# Tù binh — KHÔNG tự động cứu, chỉ hiện nhắc nhở nhấn G
				_nearby_prisoner = npc
				_rescue_prompt_visible = true
				# Hiện prompt "Nhấn G để giải cứu"
				var prompt := npc.get_node_or_null("RescuePrompt")
				if prompt:
					prompt.visible = true
			else:
				# NPC thường — tự động trigger dialogue
				npc.set_meta("talked", true)
				var dlg: String = npc.get_meta("dialogue")
				_show_dialogue(nm + ": " + dlg, 3.5)
				var mark := npc.get_node_or_null("Mark")
				if mark:
					mark.visible = false
	# Check item proximity
	for item in _items:
		if not is_instance_valid(item):
			continue
		if item.get_meta("collected") as bool:
			continue
		var dx: float = absf(player_node.position.x - item.position.x)
		if dx < 40:
			item.set_meta("collected", true)
			var itype: String = item.get_meta("type")
			var idesc: String = item.get_meta("desc")
			match itype:
				"potion":
					var heal := 30.0
					if idesc.contains("40"):
						heal = 40.0
					elif idesc.contains("25"):
						heal = 25.0
					player_hp = minf(player_hp + heal, player_max_hp)
					_show_dialogue("Da uong thuoc! +" + str(int(heal)) + " HP", 1.5)
				"flag":
					_flags_collected += 1
					score += 20
					_show_dialogue("Thu thap co! (" + str(_flags_collected) + "/3) +20 diem", 1.5)
				"scroll":
					_bonus_dmg = 10
					_bonus_dmg_timer = 20.0
					_show_dialogue("Cuon chieu chi! +10 sat thuong (20 giay)", 2.0)
			_items_collected += 1
			AudioManager.play_sfx(SfxGenerator.create_player_jump(), -3.0)
			# Pickup VFX
			var tw := create_tween()
			tw.tween_property(item, "scale", Vector2(1.5, 1.5), 0.15)
			tw.parallel().tween_property(item, "modulate:a", 0.0, 0.3)
			tw.tween_callback(item.queue_free)


# ==========================================
# FALLING ROCKS TRAP
# ==========================================

func _start_falling_rocks(x_start: float, x_end: float, count: int) -> void:
	# Cảnh báo đá rơi — nền + text
	var warn_bg := Panel.new()
	var wbs := StyleBoxFlat.new()
	wbs.bg_color = Color(0.3, 0.0, 0.0, 0.75)
	wbs.border_color = Color(1.0, 0.3, 0.0, 0.7)
	wbs.set_border_width_all(2)
	wbs.set_corner_radius_all(8)
	warn_bg.add_theme_stylebox_override("panel", wbs)
	warn_bg.set_anchors_preset(Control.PRESET_CENTER_TOP)
	warn_bg.offset_top = 130
	warn_bg.offset_left = -170
	warn_bg.offset_right = 170
	warn_bg.offset_bottom = 175
	warn_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(warn_bg)

	var warn := Label.new()
	warn.text = "⚠️ Sạt Lở Núi - ĐÁ RƠI! ⚠️"
	warn.add_theme_font_size_override("font_size", 22)
	warn.add_theme_color_override("font_color", Color(1.0, 0.35, 0.0))
	warn.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	warn.add_theme_constant_override("outline_size", 3)
	warn.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	warn.set_anchors_preset(Control.PRESET_CENTER_TOP)
	warn.offset_top = 140
	warn.offset_left = -160
	warn.offset_right = 160
	ui_layer.add_child(warn)

	var wtw := create_tween()
	wtw.tween_property(warn, "modulate:a", 0.0, 2.5).set_delay(1.5)
	wtw.tween_callback(warn.queue_free)
	var wtw2 := create_tween()
	wtw2.tween_property(warn_bg, "modulate:a", 0.0, 2.5).set_delay(1.5)
	wtw2.tween_callback(warn_bg.queue_free)
	_shake(3.0, 0.1)
	for i in count:
		# 3 loại kích thước: nhỏ, trung, lớn
		var size_roll := randf()
		var rock_size: float
		var rock_dmg_player: float
		var rock_dmg_enemy: float
		var rock_speed: float
		if size_roll < 0.4:
			# Nhỏ — nhanh, ít sát thương
			rock_size = randf_range(8, 15)
			rock_dmg_player = 8.0
			rock_dmg_enemy = 15.0
			rock_speed = randf_range(550, 750)
		elif size_roll < 0.75:
			# Trung — cân bằng
			rock_size = randf_range(18, 30)
			rock_dmg_player = 18.0
			rock_dmg_enemy = 30.0
			rock_speed = randf_range(450, 650)
		else:
			# Lớn — chậm, sát thương cao
			rock_size = randf_range(35, 50)
			rock_dmg_player = 30.0
			rock_dmg_enemy = 50.0
			rock_speed = randf_range(350, 500)
		var rock_data := {
			"x": randf_range(x_start, x_end),
			"y": -50.0 - randf_range(0, 150),
			"speed": rock_speed,
			"size": rock_size,
			"dmg_p": rock_dmg_player,
			"dmg_e": rock_dmg_enemy,
			"active": true,
			"delay": i * 0.3 + randf_range(0, 0.25),
			"node": null as Variant
		}
		_falling_rocks.append(rock_data)


func _do_falling_rocks(delta: float) -> void:
	for rock in _falling_rocks:
		if not (rock["active"] as bool):
			continue
		# Delay timer
		rock["delay"] = float(rock["delay"]) - delta
		if float(rock["delay"]) > 0:
			continue
		# Create node if needed
		if rock["node"] == null:
			var rn := Polygon2D.new()
			var rs: float = float(rock["size"])
			var rpts := PackedVector2Array()
			for k in 7:
				var a := TAU * k / 6.0
				rpts.append(Vector2(cos(a) * rs * randf_range(0.65, 1.0), sin(a) * rs * randf_range(0.65, 1.0)))
			rn.polygon = rpts
			# Màu sắc theo kích thước
			if rs < 16:
				rn.color = Color(0.4, 0.35, 0.28, 1.0)  # Nhỏ: nâu nhạt
			elif rs < 32:
				rn.color = Color(0.28, 0.22, 0.16, 1.0)  # Trung: nâu đậm
			else:
				rn.color = Color(0.18, 0.14, 0.10, 1.0)  # Lớn: rất đậm
			# Highlight cho đá rõ khối hơn
			var hl := Polygon2D.new()
			var hlpts := PackedVector2Array()
			for k2 in 5:
				var a2 := TAU * k2 / 4.0
				hlpts.append(Vector2(cos(a2) * rs * 0.4, sin(a2) * rs * 0.35 - rs * 0.15))
			hl.polygon = hlpts
			hl.color = Color(0.48, 0.42, 0.32, 0.7)
			rn.add_child(hl)
			# Đá lớn có thêm vết nứt
			if rs > 30:
				var crack := Line2D.new()
				crack.width = 1.5
				crack.default_color = Color(0.12, 0.08, 0.05, 0.6)
				crack.add_point(Vector2(-rs * 0.3, -rs * 0.2))
				crack.add_point(Vector2(0, rs * 0.1))
				crack.add_point(Vector2(rs * 0.2, -rs * 0.15))
				rn.add_child(crack)
			rn.z_index = 50
			rn.position = Vector2(float(rock["x"]), float(rock["y"]))
			# Xoay nhẹ cho tự nhiên
			rn.rotation = randf_range(-0.3, 0.3)
			effects_layer.add_child(rn)
			rock["node"] = rn
			# Whoosh sound
			AudioManager.play_sfx(_create_rock_whoosh_sfx(), -5.0)
			# Warning shadow on ground — lớn hơn nếu đá lớn
			var shadow := Polygon2D.new()
			var spts := PackedVector2Array()
			for k in 10:
				var a := TAU * k / 9.0
				spts.append(Vector2(float(rock["x"]) + cos(a) * rs * 0.9, GROUND_Y + sin(a) * 3))
			shadow.polygon = spts
			shadow.color = Color(0.8, 0.1, 0.05, 0.25 + rs * 0.003)
			shadow.z_index = 1
			effects_layer.add_child(shadow)
			var stw := create_tween()
			stw.tween_property(shadow, "modulate:a", 0.0, 2.0)
			stw.tween_callback(shadow.queue_free)
		# Move rock down
		var rn2: Polygon2D = rock["node"] as Polygon2D
		if rn2 == null:
			continue
		rock["y"] = float(rock["y"]) + float(rock["speed"]) * delta
		rn2.position.y = float(rock["y"])
		# Xoay khi rơi
		rn2.rotation += delta * 2.0 * signf(rn2.rotation + 0.1)
		# Hit ground
		if float(rock["y"]) >= GROUND_Y - 5:
			rock["active"] = false
			var rs2: float = float(rock["size"])
			var shake_str := 2.0 + rs2 * 0.08
			_shake(shake_str, 0.1 + rs2 * 0.002)
			AudioManager.play_sfx(_create_rock_impact_sfx(), -2.0)
			# Damage player if nearby — hit radius theo kích thước
			var rx: float = float(rock["x"])
			var hit_radius_p: float = rs2 + 12
			if absf(player_node.position.x - rx) < hit_radius_p:
				var dmg_p: float = float(rock["dmg_p"]) if rock.has("dmg_p") else 15.0
				player_hp -= dmg_p
				_spawn_blood(player_node.position + Vector2(0, -20), 2 + int(rs2 / 15))
				var dmg_text := "Trúng đá! -%d HP" % [int(dmg_p)]
				if rs2 > 30:
					dmg_text = "ĐÁ LỚN! -%d HP" % [int(dmg_p)]
				_show_dialogue(dmg_text, 1.0)
				if player_hp <= 0:
					player_hp = 0
					_game_over()
			# Damage enemies nearby — tầm đánh rộng hơn, sát thương cao hơn
			var hit_radius_e: float = rs2 + 8
			for en in enemy_container.get_children():
				if not en.has_meta("alive") or not (en.get_meta("alive") as bool):
					continue
				if absf(en.position.x - rx) < hit_radius_e:
					var dmg_e: float = float(rock["dmg_e"]) if rock.has("dmg_e") else 25.0
					_dmg_enemy(en, int(dmg_e))
			# Rock stays on ground as obstacle!
			rn2.position = Vector2(rx, GROUND_Y - rs2 * 0.5)
			rn2.rotation = randf_range(-0.2, 0.2)
			rn2.modulate.a = 1.0
			_ground_rocks.append({"x": rx, "size": rs2, "node": rn2})
			# Impact dust VFX — nhiều hơn nếu đá lớn
			var dust_count := 4 + int(rs2 / 8)
			for di in dust_count:
				var dust := Polygon2D.new()
				var dpts := PackedVector2Array()
				var ds := randf_range(2 + rs2 * 0.05, 5 + rs2 * 0.1)
				for k in 6:
					var a := TAU * k / 5.0
					dpts.append(Vector2(cos(a) * ds, sin(a) * ds * 0.5))
				dust.polygon = dpts
				dust.color = Color(0.55, 0.45, 0.30, 0.5 + rs2 * 0.005)
				dust.position = Vector2(rx + randf_range(-rs2, rs2), GROUND_Y - 3)
				dust.z_index = 55
				effects_layer.add_child(dust)
				var dtw := create_tween()
				dtw.tween_property(dust, "position:y", dust.position.y - randf_range(10, 30 + rs2 * 0.5), 0.4)
				dtw.parallel().tween_property(dust, "modulate:a", 0.0, 0.5)
				dtw.tween_callback(dust.queue_free)
			_spawn_sparks(Vector2(rx, GROUND_Y - 5), 3 + int(rs2 / 10))


# ==========================================
# STORM SYSTEM — Rain + Lightning
# ==========================================

func _start_storm() -> void:
	_storm_active = true
	_lightning_timer = 0.5
	_storm_timer = 5.0  # only 5 seconds!
	# Dark rain overlay
	_rain_overlay = ColorRect.new()
	_rain_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rain_overlay.color = Color(0.05, 0.05, 0.15, 0.45)
	_rain_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rain_overlay.modulate.a = 0.0
	ui_layer.add_child(_rain_overlay)
	var tw := create_tween()
	tw.tween_property(_rain_overlay, "modulate:a", 1.0, 0.3)  # fast fade in
	# Start rain sound + thunder warning
	_play_rain_loop()
	AudioManager.play_sfx(_create_thunder_sfx(), -1.0)
	_show_dialogue("BAO TO! Sam set dang den!", 1.5)


func _stop_storm() -> void:
	_storm_active = false
	if _rain_overlay and is_instance_valid(_rain_overlay):
		var tw := create_tween()
		tw.tween_property(_rain_overlay, "modulate:a", 0.0, 2.0)
		tw.tween_callback(_rain_overlay.queue_free)
	# Clear rain drops
	for rd in _rain_drops:
		if is_instance_valid(rd):
			rd.queue_free()
	_rain_drops.clear()


func _do_storm(delta: float) -> void:
	if not _storm_active:
		return
	# Spawn rain drops continuously
	for i in 3:
		var rd := Polygon2D.new()
		var rx := player_node.position.x + randf_range(-700, 700)
		var ry := randf_range(-50, 100)
		rd.polygon = PackedVector2Array([
			Vector2(rx, ry), Vector2(rx + 1, ry),
			Vector2(rx + 0.5, ry + randf_range(8, 18)), Vector2(rx - 0.5, ry + randf_range(8, 18))])
		rd.color = Color(0.6, 0.7, 0.85, randf_range(0.15, 0.35))
		rd.z_index = 60
		effects_layer.add_child(rd)
		_rain_drops.append(rd)
	# Move rain drops down
	var to_remove: Array[int] = []
	for idx in _rain_drops.size():
		var rd := _rain_drops[idx]
		if not is_instance_valid(rd):
			to_remove.append(idx)
			continue
		rd.position.y += 600.0 * delta
		if rd.position.y > GROUND_Y + 50:
			rd.queue_free()
			to_remove.append(idx)
	# Cleanup — reverse iterate
	for i in range(to_remove.size() - 1, -1, -1):
		if to_remove[i] < _rain_drops.size():
			_rain_drops.remove_at(to_remove[i])
	# Storm duration timer — auto-stop after 5s
	_storm_timer -= delta
	if _storm_timer <= 0:
		_stop_storm()
		_show_dialogue("Bao to da qua!", 1.5)
		return
	# Lightning timer — fast strikes!
	_lightning_timer -= delta
	if _lightning_timer <= 0:
		_lightning_timer = randf_range(0.8, 1.5)
		_strike_lightning()


func _strike_lightning() -> void:
	# Pick a strike position near the player
	var strike_x := player_node.position.x + randf_range(-350, 350)
	var strike_y := GROUND_Y
	# Screen flash
	var flash := ColorRect.new()
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.color = Color(0.95, 0.95, 1.0, 0.7)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(flash)
	var ftw := create_tween()
	ftw.tween_property(flash, "modulate:a", 0.0, 0.25)
	ftw.tween_callback(flash.queue_free)
	# Lightning bolt — jagged line from sky to ground
	var bolt := Polygon2D.new()
	var bpts := PackedVector2Array()
	var bx := strike_x
	var by := -20.0
	var bolt_w := 4.0
	while by < strike_y:
		bpts.append(Vector2(bx - bolt_w, by))
		bpts.append(Vector2(bx + bolt_w, by))
		by += randf_range(20, 45)
		bx += randf_range(-25, 25)
		bolt_w *= 0.92
	# Close the polygon at bottom
	bpts.append(Vector2(bx + 2, strike_y))
	bpts.append(Vector2(bx - 2, strike_y))
	bolt.polygon = bpts
	bolt.color = Color(0.95, 0.92, 1.0, 0.9)
	bolt.z_index = 200
	effects_layer.add_child(bolt)
	var btw := create_tween()
	btw.tween_property(bolt, "modulate:a", 0.0, 0.35)
	btw.tween_callback(bolt.queue_free)
	# Glow at impact point
	var glow := Polygon2D.new()
	var gpts := PackedVector2Array()
	for k in 16:
		var a := TAU * k / 15.0
		gpts.append(Vector2(strike_x + cos(a) * 30, strike_y - 5 + sin(a) * 8))
	glow.polygon = gpts
	glow.color = Color(0.8, 0.85, 1.0, 0.6)
	glow.z_index = 110
	effects_layer.add_child(glow)
	var gtw := create_tween()
	gtw.tween_property(glow, "scale", Vector2(2.5, 2.5), 0.2)
	gtw.parallel().tween_property(glow, "modulate:a", 0.0, 0.4)
	gtw.tween_callback(glow.queue_free)
	# Shake + thunder SFX
	_shake(6.0, 0.15)
	AudioManager.play_sfx(_create_thunder_sfx(), 0.0)
	# Damage check — player
	if absf(player_node.position.x - strike_x) < 40:
		player_hp -= 20
		_spawn_blood(player_node.position + Vector2(0, -20), 5)
		_show_dialogue("Trung set! -20 HP", 1.0)
		if player_hp <= 0:
			player_hp = 0
			_game_over()
	# Damage check — enemies (near instant kill)
	for en in enemy_container.get_children():
		if not en.has_meta("alive") or not (en.get_meta("alive") as bool):
			continue
		if absf(en.position.x - strike_x) < 35:
			_dmg_enemy(en, 100)


func _play_rain_loop() -> void:
	if not _storm_active:
		return
	AudioManager.play_sfx(_create_rain_sfx(), -8.0)
	# Loop every 2 seconds
	var tw := create_tween()
	tw.tween_interval(2.0)
	tw.tween_callback(_play_rain_loop)


func _create_nature_bgm() -> AudioStream:
	var mp3 := AudioStreamMP3.new()
	var f := FileAccess.open("res://assets/audio/nhạc nền game/Untitled.mp3", FileAccess.READ)
	if f:
		mp3.data = f.get_buffer(f.get_length())
		f.close()
	mp3.loop = true
	return mp3


func _create_thunder_sfx() -> AudioStreamWAV:
	var sample_rate := 22050
	var duration := 0.8
	var num_samples := int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(num_samples * 2)
	var rng := RandomNumberGenerator.new()
	for i in num_samples:
		var t := float(i) / sample_rate
		# Thunder = low rumble + crack
		var crack := 0.0
		if t < 0.05:
			crack = rng.randf_range(-0.9, 0.9)  # sharp crack
		var rumble := sin(t * 60.0) * 0.3 * (1.0 - t / duration)
		rumble += sin(t * 35.0 + 0.5) * 0.2 * (1.0 - t / duration)
		rumble += rng.randf_range(-0.15, 0.15) * (1.0 - t / duration)
		var sample := clampf((crack + rumble) * 0.7, -1.0, 1.0)
		var val := int(sample * 32000)
		data[i * 2] = val & 0xFF
		data[i * 2 + 1] = (val >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = data
	return stream


func _create_rain_sfx() -> AudioStreamWAV:
	var sample_rate := 22050
	var duration := 2.2
	var num_samples := int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(num_samples * 2)
	var rng := RandomNumberGenerator.new()
	for i in num_samples:
		var t := float(i) / sample_rate
		# Rain = filtered white noise with gentle volume swell
		var noise := rng.randf_range(-1.0, 1.0)
		var env := 0.3 + 0.1 * sin(t * 2.5)  # gentle swell
		var sample := noise * env * 0.15
		var val := int(clampf(sample, -1.0, 1.0) * 32000)
		data[i * 2] = val & 0xFF
		data[i * 2 + 1] = (val >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = data
	return stream


func _create_rock_impact_sfx() -> AudioStreamWAV:
	var sample_rate := 22050
	var duration := 0.4
	var num_samples := int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(num_samples * 2)
	var rng := RandomNumberGenerator.new()
	for i in num_samples:
		var t := float(i) / sample_rate
		# Deep thud + rumble
		var thud := sin(t * 80.0) * 0.6 * exp(-t * 8.0)
		thud += sin(t * 45.0) * 0.3 * exp(-t * 5.0)
		# Crunch noise
		var crunch := rng.randf_range(-0.4, 0.4) * exp(-t * 12.0)
		var sample := clampf((thud + crunch) * 0.8, -1.0, 1.0)
		var val := int(sample * 32000)
		data[i * 2] = val & 0xFF
		data[i * 2 + 1] = (val >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = data
	return stream


func _create_rock_whoosh_sfx() -> AudioStreamWAV:
	var sample_rate := 22050
	var duration := 0.3
	var num_samples := int(sample_rate * duration)
	var data := PackedByteArray()
	data.resize(num_samples * 2)
	var rng := RandomNumberGenerator.new()
	for i in num_samples:
		var t := float(i) / sample_rate
		# Descending wind whoosh
		var freq := 400.0 - t * 800.0
		var wind := sin(t * freq) * 0.2
		wind += rng.randf_range(-0.15, 0.15) * (0.3 + t)
		var env := sin(t / duration * PI) * 0.5
		var sample := clampf(wind * env, -1.0, 1.0)
		var val := int(sample * 32000)
		data[i * 2] = val & 0xFF
		data[i * 2 + 1] = (val >> 8) & 0xFF
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = sample_rate
	stream.data = data
	return stream


# ==========================================
# VFX
# ==========================================

func _spawn_dmg_num(pos: Vector2, dmg: int) -> void:
	var lbl := Label.new()
	lbl.text = str(dmg)
	var is_big := dmg >= 25
	lbl.add_theme_font_size_override("font_size", 18 if not is_big else 30)
	lbl.add_theme_color_override("font_color", Color(1, 0.9, 0.3) if not is_big else Color(1, 0.3, 0.1))
	lbl.global_position = pos + Vector2(randf_range(-12, 12), 0)
	lbl.z_index = 200
	effects_layer.add_child(lbl)
	var tw := create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y - 40, 0.6)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.65)
	tw.tween_callback(lbl.queue_free)


func _spawn_sparks(pos: Vector2, n: int) -> void:
	for i in n:
		var sp := CombatVFX.HitSpark.new()
		sp.position = pos + Vector2(randf_range(-8, 8), randf_range(-8, 8))
		sp.z_index = 100
		effects_layer.add_child(sp)


func _spawn_blood(pos: Vector2, n: int) -> void:
	for i in n:
		var drop := Polygon2D.new()
		var r := randf_range(2.0, 4.5)
		var pts := PackedVector2Array()
		for k in 8:
			var a := TAU * k / 7.0
			pts.append(Vector2(cos(a) * r, sin(a) * r))
		drop.polygon = pts
		drop.color = Color(randf_range(0.55, 0.75), 0.02, 0.01, 0.9)
		drop.position = pos
		drop.z_index = 105
		effects_layer.add_child(drop)
		var vel := Vector2(randf_range(-90, 90), randf_range(-130, -20))
		var tw := create_tween()
		tw.tween_property(drop, "position", drop.position + vel * 0.45, 0.45).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(drop, "modulate:a", 0.0, 0.55)
		tw.tween_callback(drop.queue_free)


# ==========================================
# HIỆU ỨNG BỔ SUNG
# ==========================================

## Bụi chạy - mỗi ~0.15s khi chạy
func _spawn_run_dust() -> void:
	for i in 2:
		var dust := Polygon2D.new()
		var r := randf_range(2.0, 4.0)
		var pts := PackedVector2Array()
		for k in 6:
			var a := TAU * k / 5.0
			pts.append(Vector2(cos(a) * r * randf_range(0.7, 1.3), sin(a) * r * randf_range(0.7, 1.3)))
		dust.polygon = pts
		dust.color = Color(0.6, 0.5, 0.35, 0.5)
		dust.position = player_node.position + Vector2(randf_range(-8, 8), randf_range(-3, 3))
		dust.z_index = 5
		effects_layer.add_child(dust)
		var tw := create_tween()
		tw.tween_property(dust, "position:y", dust.position.y - randf_range(8, 18), 0.35)
		tw.parallel().tween_property(dust, "scale", Vector2(1.8, 1.8), 0.35)
		tw.parallel().tween_property(dust, "modulate:a", 0.0, 0.35)
		tw.tween_callback(dust.queue_free)

## Bụi nhảy lên
func _spawn_jump_dust() -> void:
	for i in 4:
		var dust := Polygon2D.new()
		var r := randf_range(3.0, 5.5)
		var pts := PackedVector2Array()
		for k in 6:
			var a := TAU * k / 5.0
			pts.append(Vector2(cos(a) * r, sin(a) * r * 0.6))
		dust.polygon = pts
		dust.color = Color(0.55, 0.45, 0.3, 0.6)
		dust.position = player_node.position + Vector2(randf_range(-12, 12), randf_range(-2, 4))
		dust.z_index = 5
		effects_layer.add_child(dust)
		var dir := -1.0 + i * 0.5
		var tw := create_tween()
		tw.tween_property(dust, "position", dust.position + Vector2(dir * randf_range(10, 25), randf_range(-5, 10)), 0.3)
		tw.parallel().tween_property(dust, "scale", Vector2(2.0, 1.5), 0.3)
		tw.parallel().tween_property(dust, "modulate:a", 0.0, 0.3)
		tw.tween_callback(dust.queue_free)

## Bụi tiếp đất - mạnh hơn
func _spawn_landing_dust() -> void:
	_shake(2.0, 0.04)
	for i in 6:
		var dust := Polygon2D.new()
		var r := randf_range(3.0, 6.0)
		var pts := PackedVector2Array()
		for k in 8:
			var a := TAU * k / 7.0
			pts.append(Vector2(cos(a) * r, sin(a) * r * 0.5))
		dust.polygon = pts
		dust.color = Color(0.5, 0.42, 0.28, 0.65)
		dust.position = player_node.position + Vector2(randf_range(-6, 6), 0)
		dust.z_index = 5
		effects_layer.add_child(dust)
		var spread := (i - 2.5) * 14.0
		var tw := create_tween()
		tw.tween_property(dust, "position", dust.position + Vector2(spread, randf_range(-15, -5)), 0.35)
		tw.parallel().tween_property(dust, "scale", Vector2(2.5, 2.0), 0.35)
		tw.parallel().tween_property(dust, "modulate:a", 0.0, 0.4)
		tw.tween_callback(dust.queue_free)

## Dash afterimage - bóng ma phía sau
func _spawn_dash_afterimage() -> void:
	for i in 5:
		var ghost := Polygon2D.new()
		var dir := 1.0 if _face_right else -1.0
		var gx := player_node.position.x - dir * i * 18.0
		var gy := player_node.position.y - 25.0
		ghost.polygon = PackedVector2Array([
			Vector2(-8, -22), Vector2(0, -28), Vector2(8, -22),
			Vector2(10, 0), Vector2(5, 8), Vector2(-5, 8), Vector2(-10, 0)])
		ghost.position = Vector2(gx, gy)
		ghost.color = Color(0.3, 0.6, 1.0, 0.4 - i * 0.07)
		ghost.z_index = 7
		effects_layer.add_child(ghost)
		var tw := create_tween()
		tw.tween_interval(i * 0.03)
		tw.tween_property(ghost, "modulate:a", 0.0, 0.3)
		tw.parallel().tween_property(ghost, "scale", Vector2(1.3, 1.3), 0.3)
		tw.tween_callback(ghost.queue_free)

## Vệt chém sáng - arc trail khi tấn công
func _spawn_slash_arc(cmb: int) -> void:
	var dir := 1.0 if _face_right else -1.0
	var base := player_node.position + Vector2(dir * 25, -25)
	var arc_color := Color(1.0, 0.95, 0.6, 0.8) if cmb < 3 else Color(1.0, 0.5, 0.1, 0.9)
	# Arc slash
	for i in 8:
		var seg := Polygon2D.new()
		var angle := -0.8 + i * 0.22 if cmb < 3 else 0.8 - i * 0.22
		var r1 := 25.0 + i * 3.0
		var r2 := r1 + 4.0
		var a1 := angle
		var a2 := angle + 0.25
		seg.polygon = PackedVector2Array([
			Vector2(cos(a1) * r1 * dir, sin(a1) * r1),
			Vector2(cos(a2) * r1 * dir, sin(a2) * r1),
			Vector2(cos(a2) * r2 * dir, sin(a2) * r2),
			Vector2(cos(a1) * r2 * dir, sin(a1) * r2)])
		seg.position = base
		seg.color = Color(arc_color.r, arc_color.g, arc_color.b, 0.7 - i * 0.08)
		seg.z_index = 15
		effects_layer.add_child(seg)
		var tw := create_tween()
		tw.tween_interval(i * 0.015)
		tw.tween_property(seg, "modulate:a", 0.0, 0.2)
		tw.tween_callback(seg.queue_free)
	# Sword gleam
	var gleam := Polygon2D.new()
	gleam.polygon = PackedVector2Array([
		Vector2(0, -3), Vector2(dir * 55, -1), Vector2(dir * 60, 0),
		Vector2(dir * 55, 1), Vector2(0, 3)])
	gleam.position = base
	gleam.color = Color(1.0, 1.0, 0.9, 0.6)
	gleam.z_index = 16
	effects_layer.add_child(gleam)
	var gtw := create_tween()
	gtw.tween_property(gleam, "modulate:a", 0.0, 0.15)
	gtw.tween_callback(gleam.queue_free)


func _spawn_kill_effect(pos: Vector2) -> void:
	var ring := Polygon2D.new()
	var ring_pts := PackedVector2Array()
	for k in 20:
		var a := TAU * k / 19.0
		ring_pts.append(Vector2(pos.x + cos(a) * 25, pos.y - 30 + sin(a) * 25))
	ring.polygon = ring_pts
	ring.color = Color(1.0, 0.25, 0.1, 0.45)
	ring.z_index = 110
	effects_layer.add_child(ring)
	var ftw := create_tween()
	ftw.tween_property(ring, "scale", Vector2(3.0, 3.0), 0.3).set_ease(Tween.EASE_OUT)
	ftw.parallel().tween_property(ring, "modulate:a", 0.0, 0.4)
	ftw.tween_callback(ring.queue_free)
	var lbl := Label.new()
	lbl.text = "HA!"
	lbl.add_theme_font_size_override("font_size", 26)
	lbl.add_theme_color_override("font_color", Color(1, 0.85, 0.2))
	lbl.position = pos + Vector2(-15, -70)
	lbl.z_index = 200
	effects_layer.add_child(lbl)
	var ltw := create_tween()
	ltw.tween_property(lbl, "position:y", lbl.position.y - 45, 0.65)
	ltw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.85)
	ltw.tween_callback(lbl.queue_free)
	_spawn_blood(pos + Vector2(0, -25), 12)
	_spawn_sparks(pos + Vector2(0, -20), 6)


func _spawn_skill_flash(pos: Vector2, col: Color) -> void:
	var ring := Polygon2D.new()
	var pts := PackedVector2Array()
	for k in 24:
		var a := TAU * k / 23.0
		pts.append(Vector2(pos.x + cos(a) * 28, pos.y + sin(a) * 28))
	for k in range(23, -1, -1):
		var a := TAU * k / 23.0
		pts.append(Vector2(pos.x + cos(a) * 15, pos.y + sin(a) * 15))
	ring.polygon = pts
	ring.color = col
	ring.z_index = 90
	effects_layer.add_child(ring)
	var tw := create_tween()
	tw.tween_property(ring, "scale", Vector2(3.5, 3.5), 0.3).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.4)
	tw.tween_callback(ring.queue_free)


# ═══ HIT-STOP LOGIC ═══
# Đóng băng toàn bộ game trong thời gian ngắn khi đòn va chạm
# Tạo cảm giác "impact" mạnh — kỹ thuật kinh điển từ Street Fighter
func _apply_hitstop(duration: float) -> void:
	_hitstop_timer = duration

# ═══ CAMERA SHAKE NÂNG CẤP ═══
# Rung camera có giảm chấn quadratic (mạnh → yếu dần tự nhiên)
# intensity: cường độ rung (pixel), duration: thời gian rung
func _shake_pro(intensity: float, duration: float) -> void:
	# Nếu shake mới mạnh hơn shake đang chạy → override
	if intensity > _shake_intensity * (_shake_timer / maxf(_shake_decay, 0.01)):
		_shake_intensity = intensity
		_shake_decay = duration
		_shake_timer = duration

# Giữ hàm cũ tương thích với code đã có (rơi đá, sấm sét...)
func _shake(intensity: float, duration: float) -> void:
	_shake_pro(intensity, duration)


# ==========================================
# COMPANION SYSTEM — Bạn đồng hành (Tù binh giải cứu)
# ==========================================

func _on_rescue() -> void:
	# Nhấn G — giải cứu tù binh gần nhất
	if _nearby_prisoner == null or not is_instance_valid(_nearby_prisoner):
		return

	var npc := _nearby_prisoner
	npc.set_meta("talked", true)
	_prisoner_freed = true
	score += 50

	# Ẩn SOS + prompt
	var sos := npc.get_node_or_null("SOS")
	if sos: sos.queue_free()
	var prompt := npc.get_node_or_null("RescuePrompt")
	if prompt: prompt.queue_free()
	var mark := npc.get_node_or_null("Mark")
	if mark: mark.visible = false

	_show_dialogue("GIẢI CỨU THÀNH CÔNG!\nQuân khởi nghĩa sẽ đi theo chiến đấu!", 3.5)

	# ═══ BANNER THÔNG BÁO GIẢI CỨU ═══
	var banner := ColorRect.new()
	banner.size = Vector2(300, 45)
	banner.position = Vector2(490, 200)
	banner.color = Color(0.1, 0.3, 0.1, 0.85)
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var banner_lbl := Label.new()
	banner_lbl.text = "  QUÂN KHỚI NGHĨA ĐÃ ĐƯỢC GIẢI CỨU!\n  Sẽ đi theo và chiến đấu cùng bạn!"
	banner_lbl.add_theme_font_size_override("font_size", 14)
	banner_lbl.add_theme_color_override("font_color", Color(0.3, 1, 0.4))
	banner_lbl.position = Vector2(5, 5)
	banner.add_child(banner_lbl)
	# Border
	var border := ColorRect.new()
	border.size = Vector2(300, 2)
	border.position = Vector2(0, 0)
	border.color = Color(0.3, 0.95, 0.4, 0.8)
	banner.add_child(border)
	var border2 := ColorRect.new()
	border2.size = Vector2(300, 2)
	border2.position = Vector2(0, 43)
	border2.color = Color(0.3, 0.95, 0.4, 0.8)
	banner.add_child(border2)
	add_child(banner)
	var btw := create_tween()
	btw.tween_interval(3.0)
	btw.tween_property(banner, "modulate:a", 0.0, 0.5)
	btw.tween_callback(banner.queue_free)

	# ═══ TẠO COMPANION ═══
	var comp := Node2D.new()
	comp.position = npc.position
	comp.set_meta("alive", true)
	comp.set_meta("hp", 45)
	comp.set_meta("max_hp", 45)
	comp.set_meta("atk_t", 1.5)
	comp.set_meta("speed", 180)     # Nhanh hơn địch để bắt kịp player
	comp.set_meta("dmg", 15)

	# Nhân vật Nghĩa Quân (ally) — dùng sprite mới
	var char := CombatVFX.NghiaQuanWarrior.new()
	char.name = "Char"
	comp.add_child(char)

	# Tên "Q.Khởi Nghĩa" — trên đầu
	var nlbl := Label.new()
	nlbl.text = "Khoi Nghia"
	nlbl.add_theme_font_size_override("font_size", 10)
	nlbl.add_theme_color_override("font_color", Color(0.4, 0.95, 0.5))
	nlbl.position = Vector2(-28, -88)
	comp.add_child(nlbl)

	# HP bar xanh lá — ngay dưới tên
	var hpbg := ColorRect.new()
	hpbg.name = "HpBg"
	hpbg.size = Vector2(40, 5)
	hpbg.position = Vector2(-20, -78)
	hpbg.color = Color(0.1, 0.15, 0.05, 0.7)
	hpbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	comp.add_child(hpbg)

	var hpf := ColorRect.new()
	hpf.name = "HpF"
	hpf.size = Vector2(36, 3)
	hpf.position = Vector2(-18, -77)
	hpf.color = Color(0.2, 0.85, 0.3)
	hpf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	comp.add_child(hpf)

	_item_layer.add_child(comp)
	_companions.append(comp)

	# VFX giải cứu — flash sáng
	var flash := CombatVFX.SkillImpactVFX.new()
	flash.position = npc.position + Vector2(0, -25)
	flash.impact_color = Color(0.3, 1, 0.5)
	effects_layer.add_child(flash)

	# Ẩn NPC gốc
	npc.visible = false
	_nearby_prisoner = null
	_rescue_prompt_visible = false
	AudioManager.play_sfx(SfxGenerator.create_player_jump(), -2.0)


func _do_companions(delta: float) -> void:
	# ═══ AI BẠN ĐỒNG HÀNH ═══
	for comp in _companions:
		if not is_instance_valid(comp):
			continue
		if not comp.get_meta("alive") as bool:
			continue

		var char_node := comp.get_node_or_null("Char")
		var comp_spd: float = float(comp.get_meta("speed"))

		# Tìm địch gần nhất
		var nearest_en: Node2D = null
		var nearest_dist := 99999.0
		for en in enemy_container.get_children():
			if not en.has_meta("alive") or not (en.get_meta("alive") as bool):
				continue
			var d := absf(comp.position.x - en.position.x)
			if d < nearest_dist:
				nearest_dist = d
				nearest_en = en

		# ── DI CHUYỂN: xử lý đá chắn đường ──
		var _comp_prev_x := comp.position.x

		if nearest_en != null and nearest_dist < 250:
			# ── CHẾ ĐỘ CHIẾN ĐẤU: đuổi theo địch gần nhất ──
			var dx: float = nearest_en.position.x - comp.position.x
			if char_node and char_node.get("facing_right") != null:
				char_node.facing_right = dx > 0

			if nearest_dist > 50:
				# Chạy về phía địch
				comp.position.x += sign(dx) * comp_spd * delta
				if char_node and char_node.get("anim_state") != null:
					char_node.anim_state = "run"
			else:
				# Trong tầm đánh — TẤN CÔNG!
				var atk_t: float = float(comp.get_meta("atk_t"))
				atk_t -= delta
				if atk_t <= 0:
					atk_t = randf_range(0.6, 1.2)
					if char_node and char_node.has_method("play_attack"):
						char_node.play_attack(randi_range(1, 2))
					# Gây sát thương địch
					var comp_dmg: int = int(comp.get_meta("dmg"))
					_dmg_enemy(nearest_en, comp_dmg)
					# VFX đánh: tia lửa + vệt chém
					var atk_dir: float = 1.0 if char_node.facing_right else -1.0
					_spawn_sparks(comp.position + Vector2(atk_dir * 35, -35), 4)
					var slash_fx := CombatVFX.SkillSlashVFX.new()
					slash_fx.position = comp.position + Vector2(atk_dir * 30, -25)
					slash_fx.arc_direction = atk_dir
					slash_fx.slash_color = Color(0.9, 0.3, 0.2, 0.7)
					slash_fx.arc_radius = 30.0
					effects_layer.add_child(slash_fx)
					AudioManager.play_sfx(SfxGenerator.create_sword_hit(), -5.0)
				else:
					if char_node and char_node.get("anim_state") != null:
						if char_node.anim_state != "attack" and char_node.anim_state != "attack2":
							char_node.anim_state = "idle"
				comp.set_meta("atk_t", atk_t)
		else:
			# ── CHẾ ĐỘ THEO DÕI: đi theo player ──
			var follow_x := player_node.position.x - 50  # Offset phía sau
			var dx2: float = follow_x - comp.position.x
			if char_node and char_node.get("facing_right") != null:
				char_node.facing_right = dx2 > 0
			if absf(dx2) > 30:
				comp.position.x += sign(dx2) * comp_spd * 0.8 * delta
				if char_node and char_node.get("anim_state") != null:
					char_node.anim_state = "run"
			else:
				if char_node and char_node.get("anim_state") != null:
					char_node.anim_state = "idle"

		# ── CHẶN ĐÁ: nghĩa quân nhảy qua đá ──
		for gr in _ground_rocks:
			var grx: float = float(gr["x"])
			var grs: float = float(gr["size"])
			if absf(comp.position.x - grx) < grs * 0.7:
				# Nhảy qua đá
				var jump_tw := create_tween()
				var jump_dir: float = sign(comp.position.x - _comp_prev_x)
				if jump_dir == 0.0:
					jump_dir = 1.0
				jump_tw.tween_property(comp, "position:y", GROUND_Y - grs - 30, 0.15)
				jump_tw.tween_property(comp, "position:x", comp.position.x + jump_dir * (grs + 20), 0.12)
				jump_tw.tween_property(comp, "position:y", GROUND_Y, 0.12)
				break

		# (Địch không gây sát thương lên nghĩa quân — chỉ đá rơi mới giết)

		# ── BỊ ĐÁ RƠI ──
		for rock in _falling_rocks:
			if not (rock.get("active", false) as bool):
				continue
			var rx: float = float(rock.get("x", 0))
			var ry: float = float(rock.get("y", 0))
			if absf(comp.position.x - rx) < 25 and ry > comp.position.y - 50:
				_dmg_companion(comp, 999)  # Đá rơi trúng = chết ngay


func _dmg_companion(comp: Node2D, dmg: int) -> void:
	if not comp.get_meta("alive") as bool:
		return
	var hp: int = int(comp.get_meta("hp")) - dmg
	comp.set_meta("hp", hp)
	var mhp: int = int(comp.get_meta("max_hp"))

	# Update HP bar
	var hpf := comp.get_node_or_null("HpF")
	if hpf:
		hpf.size.x = maxf(0, 36.0 * float(hp) / float(mhp))

	# Hit flash
	var char_node := comp.get_node_or_null("Char")
	if char_node and char_node.has_method("play_hit"):
		char_node.play_hit()

	# Knockback nhẹ
	var dir := 1.0 if comp.position.x > player_node.position.x else -1.0
	var tw := create_tween()
	tw.tween_property(comp, "position:x", comp.position.x + dir * 15.0, 0.06)

	if hp <= 0:
		_kill_companion(comp)


func _kill_companion(comp: Node2D) -> void:
	comp.set_meta("alive", false)
	_show_dialogue("Quan khoi nghia da hy sinh!", 2.5)

	var char_node := comp.get_node_or_null("Char")
	if char_node and char_node.has_method("play_death"):
		char_node.play_death()

	# Spawn blood
	_spawn_blood(comp.position + Vector2(0, -20), 8)

	# Fade out
	var tw := create_tween()
	tw.tween_property(comp, "modulate:a", 0.0, 1.0)
	tw.tween_callback(comp.queue_free)


## ═══ NHẶT SKILL BOSS ═══
func _pickup_boss_skill() -> void:
	if not _boss_skill_drop or not is_instance_valid(_boss_skill_drop):
		return

	var drop_pos := _boss_skill_drop.position
	AudioManager.play_sfx(SfxGenerator.create_sword_hit(), 1.0)
	_shake(4.0, 0.1)

	# Absorption VFX — particles fly from drop into player
	for ai in 20:
		var ap := Polygon2D.new()
		var asize := randf_range(2, 5)
		ap.polygon = PackedVector2Array([
			Vector2(-asize, -asize), Vector2(asize, -asize),
			Vector2(asize, asize), Vector2(-asize, asize)])
		ap.color = Color(1.0, randf_range(0.6, 1.0), randf_range(0.0, 0.4), 0.9)
		ap.position = drop_pos + Vector2(randf_range(-30, 30), randf_range(-30, 30))
		ap.z_index = 16
		add_child(ap)
		var atw := create_tween()
		var delay := ai * 0.04
		atw.tween_interval(delay)
		atw.tween_property(ap, "position", player_node.position + Vector2(0, -30), 0.4).set_ease(Tween.EASE_IN)
		atw.parallel().tween_property(ap, "scale", Vector2(0.3, 0.3), 0.4)
		atw.tween_property(ap, "modulate:a", 0.0, 0.1)
		atw.tween_callback(ap.queue_free)

	# Flash trắng nhỏ trên player
	var pflash := ColorRect.new()
	pflash.color = Color(1, 1, 0.8, 0.6)
	pflash.size = Vector2(1280, 720)
	pflash.set_anchors_preset(Control.PRESET_FULL_RECT)
	pflash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(pflash)
	var pftw := create_tween()
	pftw.tween_interval(0.8)
	pftw.tween_property(pflash, "color:a", 0.0, 0.5)
	pftw.tween_callback(pflash.queue_free)

	# Remove skill drop
	var dtw := create_tween()
	dtw.tween_property(_boss_skill_drop, "scale", Vector2(0.1, 0.1), 0.5)
	dtw.parallel().tween_property(_boss_skill_drop, "modulate:a", 0.0, 0.5)
	dtw.tween_callback(_boss_skill_drop.queue_free)
	_boss_skill_drop = null

	# Skill acquisition banner with icon
	var banner_container := Control.new()
	banner_container.set_anchors_preset(Control.PRESET_FULL_RECT)
	banner_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_container.modulate.a = 0.0
	ui_layer.add_child(banner_container)

	# Dark overlay behind
	var skill_overlay := ColorRect.new()
	skill_overlay.color = Color(0, 0, 0, 0.6)
	skill_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	skill_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_container.add_child(skill_overlay)

	# Panel nền cho icon + text
	var skill_panel := Panel.new()
	var sp_style := StyleBoxFlat.new()
	sp_style.bg_color = Color(0.06, 0.04, 0.02, 0.9)
	sp_style.border_color = Color(1.0, 0.75, 0.2, 0.7)
	sp_style.set_border_width_all(2)
	sp_style.set_corner_radius_all(12)
	skill_panel.add_theme_stylebox_override("panel", sp_style)
	skill_panel.set_anchors_preset(Control.PRESET_CENTER)
	skill_panel.offset_left = -160
	skill_panel.offset_right = 160
	skill_panel.offset_top = -95
	skill_panel.offset_bottom = 55
	skill_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_container.add_child(skill_panel)

	# Skill icon in center — nhỏ gọn
	var skill_icon_tex: Texture2D = load("res://assets/ChuaNguyen/dragon_skill.png")
	if skill_icon_tex:
		var icon_tr := TextureRect.new()
		icon_tr.texture = skill_icon_tex
		icon_tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_tr.custom_minimum_size = Vector2(60, 60)
		icon_tr.size = Vector2(60, 60)
		icon_tr.set_anchors_preset(Control.PRESET_CENTER)
		icon_tr.offset_left = -30
		icon_tr.offset_right = 30
		icon_tr.offset_top = -80
		icon_tr.offset_bottom = -20
		icon_tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		banner_container.add_child(icon_tr)
		# Glow pulse behind icon
		var icon_glow := TextureRect.new()
		icon_glow.texture = skill_icon_tex
		icon_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon_glow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon_glow.custom_minimum_size = Vector2(75, 75)
		icon_glow.size = Vector2(75, 75)
		icon_glow.set_anchors_preset(Control.PRESET_CENTER)
		icon_glow.offset_left = -37
		icon_glow.offset_right = 38
		icon_glow.offset_top = -87
		icon_glow.offset_bottom = -12
		icon_glow.modulate = Color(1.0, 0.7, 0.1, 0.3)
		icon_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		banner_container.add_child(icon_glow)
		icon_glow.move_to_front()
		icon_tr.move_to_front()
		var ig_tw := create_tween().set_loops(4)
		ig_tw.tween_property(icon_glow, "modulate:a", 0.5, 0.3)
		ig_tw.tween_property(icon_glow, "modulate:a", 0.15, 0.3)

	var banner := Label.new()
	banner.text = "🐉 LONG QUYỀN ẤN 🐉"
	banner.add_theme_font_size_override("font_size", 30)
	banner.add_theme_color_override("font_color", Color(1, 0.85, 0.2))
	banner.add_theme_color_override("font_outline_color", Color(0.3, 0.1, 0.0, 0.9))
	banner.add_theme_constant_override("outline_size", 4)
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.set_anchors_preset(Control.PRESET_CENTER)
	banner.offset_left = -200
	banner.offset_right = 200
	banner.offset_top = -10
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_container.add_child(banner)

	var sub_banner := Label.new()
	sub_banner.text = "Đã nhận được Chiêu Thức Rồng Lửa!"
	sub_banner.add_theme_font_size_override("font_size", 14)
	sub_banner.add_theme_color_override("font_color", Color(1, 0.9, 0.6))
	sub_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	sub_banner.add_theme_constant_override("outline_size", 2)
	sub_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub_banner.set_anchors_preset(Control.PRESET_CENTER)
	sub_banner.offset_left = -200
	sub_banner.offset_right = 200
	sub_banner.offset_top = 25
	sub_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	banner_container.add_child(sub_banner)

	var btw := create_tween()
	btw.tween_property(banner_container, "modulate:a", 1.0, 0.5)
	btw.tween_interval(2.5)
	btw.tween_property(banner_container, "modulate:a", 0.0, 0.5)
	btw.tween_callback(banner_container.queue_free)

	# Delay rồi victory
	var vtw := create_tween()
	vtw.tween_interval(3.0)
	vtw.tween_callback(_victory)

func _victory() -> void:
	_active = false
	_in_combat = false
	AudioManager.play_music(SfxGenerator.create_victory_fanfare(), 0.3, -2.0)

	# Dark overlay
	var overlay := ColorRect.new()
	overlay.color = Color(0.0, 0.0, 0.0, 0.0)
	overlay.size = Vector2(1280, 720)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(overlay)
	var otw := create_tween()
	otw.tween_property(overlay, "color:a", 0.65, 0.8)

	# Victory panel
	var panel := Panel.new()
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.08, 0.06, 0.12, 0.92)
	panel_style.border_color = Color(1.0, 0.8, 0.3, 0.8)
	panel_style.set_border_width_all(3)
	panel_style.set_corner_radius_all(12)
	panel.add_theme_stylebox_override("panel", panel_style)
	panel.size = Vector2(420, 430)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -210
	panel.offset_right = 210
	panel.offset_top = -215
	panel.offset_bottom = 215
	panel.modulate.a = 0.0
	ui_layer.add_child(panel)

	# Title
	var title := Label.new()
	title.text = "⚔️ CHIẾN THẮNG! ⚔️"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(10, 15)
	title.size = Vector2(400, 40)
	panel.add_child(title)

	# Subtitle
	var sub := Label.new()
	sub.text = "Chúa Nguyễn đã bị hạ!\nDoanh trại giặc tan rã!"
	sub.add_theme_font_size_override("font_size", 14)
	sub.add_theme_color_override("font_color", Color(0.85, 0.82, 0.7))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.position = Vector2(10, 55)
	sub.size = Vector2(400, 40)
	panel.add_child(sub)

	# Rewards header
	var rh := Label.new()
	rh.text = "🎁 PHẦN THƯỞNG"
	rh.add_theme_font_size_override("font_size", 18)
	rh.add_theme_color_override("font_color", Color(0.4, 1.0, 0.6))
	rh.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rh.position = Vector2(10, 110)
	rh.size = Vector2(400, 30)
	panel.add_child(rh)

	# Reward items
	var rewards := [
		["🐉 Long Quyền Ấn", "Chiêu thức rồng lửa — Skill mới!", Color(1.0, 0.85, 0.2)],
		["🗡️ Kiếm Tướng Quân", "Sát thương +15 vĩnh viễn", Color(1.0, 0.7, 0.2)],
		["🛡️ Bùa Hộ Mệnh", "Giảm 10% sát thương nhận", Color(0.5, 0.8, 1.0)],
		["💚 Hồi Phục", "+50 HP tối đa", Color(0.4, 1.0, 0.5)],
	]
	for ri in rewards.size():
		var item_name: Array = rewards[ri]
		var rlbl := Label.new()
		rlbl.text = str(item_name[0])
		rlbl.add_theme_font_size_override("font_size", 15)
		rlbl.add_theme_color_override("font_color", item_name[2] as Color)
		rlbl.position = Vector2(40, 148 + ri * 42)
		rlbl.size = Vector2(340, 22)
		panel.add_child(rlbl)

		var rdesc := Label.new()
		rdesc.text = str(item_name[1])
		rdesc.add_theme_font_size_override("font_size", 11)
		rdesc.add_theme_color_override("font_color", Color(0.7, 0.68, 0.6))
		rdesc.position = Vector2(60, 168 + ri * 42)
		rdesc.size = Vector2(320, 18)
		panel.add_child(rdesc)

	# Score
	var slbl := Label.new()
	slbl.text = "Điểm: %d  |  Combo cao nhất: %d" % [score, combo]
	slbl.add_theme_font_size_override("font_size", 13)
	slbl.add_theme_color_override("font_color", Color(0.9, 0.85, 0.6))
	slbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	slbl.position = Vector2(10, 330)
	slbl.size = Vector2(400, 20)
	panel.add_child(slbl)

	# Continue hint
	var clbl := Label.new()
	clbl.text = "Tiếp tục sau 5 giây..."
	clbl.add_theme_font_size_override("font_size", 12)
	clbl.add_theme_color_override("font_color", Color(0.6, 0.6, 0.55))
	clbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clbl.position = Vector2(10, 380)
	clbl.size = Vector2(400, 20)
	panel.add_child(clbl)

	# Animate panel in
	var ptw := create_tween()
	ptw.tween_property(panel, "modulate:a", 1.0, 0.6).set_delay(0.5)
	ptw.tween_interval(5.0)
	ptw.tween_callback(func():
		SceneManager.transition_to("res://scenes/main_menu/main_menu.tscn")
	)


func _game_over() -> void:
	_active = false
	_in_combat = false
	_hero.play_death()
	AudioManager.play_music(SfxGenerator.create_defeat_dirge(), 0.3, -2.0)

	# Dark overlay
	var overlay := ColorRect.new()
	overlay.color = Color(0.0, 0.0, 0.0, 0.0)
	overlay.size = Vector2(1280, 720)
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(overlay)
	var otw := create_tween()
	otw.tween_property(overlay, "color:a", 0.7, 1.0)

	# Defeat panel
	var panel := Panel.new()
	var panel_style := StyleBoxFlat.new()
	panel_style.bg_color = Color(0.12, 0.05, 0.05, 0.92)
	panel_style.border_color = Color(0.8, 0.15, 0.1, 0.8)
	panel_style.set_border_width_all(3)
	panel_style.set_corner_radius_all(12)
	panel.add_theme_stylebox_override("panel", panel_style)
	panel.size = Vector2(380, 280)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.offset_left = -190
	panel.offset_right = 190
	panel.offset_top = -140
	panel.offset_bottom = 140
	panel.modulate.a = 0.0
	ui_layer.add_child(panel)

	# Skull / defeat title
	var title := Label.new()
	title.text = "💀 THẤT BẠI 💀"
	title.add_theme_font_size_override("font_size", 32)
	title.add_theme_color_override("font_color", Color(0.9, 0.15, 0.1))
	title.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	title.add_theme_constant_override("outline_size", 3)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(10, 25)
	title.size = Vector2(360, 40)
	panel.add_child(title)

	# Subtitle
	var sub := Label.new()
	sub.text = "Nghĩa quân đã ngã xuống...\nBạn có muốn thử lại không?"
	sub.add_theme_font_size_override("font_size", 13)
	sub.add_theme_color_override("font_color", Color(0.75, 0.65, 0.6))
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	sub.position = Vector2(10, 75)
	sub.size = Vector2(360, 50)
	panel.add_child(sub)

	# ─── Button: Chơi Lại ───
	var retry_btn := Button.new()
	retry_btn.text = "⚔️  CHƠI LẠI"
	retry_btn.custom_minimum_size = Vector2(240, 45)
	retry_btn.size = Vector2(240, 45)
	retry_btn.position = Vector2(70, 140)
	var retry_style := StyleBoxFlat.new()
	retry_style.bg_color = Color(0.7, 0.15, 0.1, 0.9)
	retry_style.set_corner_radius_all(8)
	retry_style.set_border_width_all(2)
	retry_style.border_color = Color(1.0, 0.4, 0.2, 0.6)
	retry_btn.add_theme_stylebox_override("normal", retry_style)
	var retry_hover := StyleBoxFlat.new()
	retry_hover.bg_color = Color(0.9, 0.2, 0.1, 0.95)
	retry_hover.set_corner_radius_all(8)
	retry_hover.set_border_width_all(2)
	retry_hover.border_color = Color(1.0, 0.6, 0.3, 0.8)
	retry_btn.add_theme_stylebox_override("hover", retry_hover)
	var retry_press := StyleBoxFlat.new()
	retry_press.bg_color = Color(0.5, 0.1, 0.05, 0.95)
	retry_press.set_corner_radius_all(8)
	retry_btn.add_theme_stylebox_override("pressed", retry_press)
	retry_btn.add_theme_font_size_override("font_size", 16)
	retry_btn.add_theme_color_override("font_color", Color(1, 0.9, 0.8))
	retry_btn.add_theme_color_override("font_hover_color", Color(1, 1, 0.9))
	retry_btn.pressed.connect(func():
		get_tree().reload_current_scene()
	)
	panel.add_child(retry_btn)

	# ─── Button: Màn Hình Chính ───
	var menu_btn := Button.new()
	menu_btn.text = "🏠  MÀN HÌNH CHÍNH"
	menu_btn.custom_minimum_size = Vector2(240, 40)
	menu_btn.size = Vector2(240, 40)
	menu_btn.position = Vector2(70, 195)
	var menu_style := StyleBoxFlat.new()
	menu_style.bg_color = Color(0.2, 0.18, 0.15, 0.85)
	menu_style.set_corner_radius_all(8)
	menu_style.set_border_width_all(1)
	menu_style.border_color = Color(0.5, 0.45, 0.4, 0.5)
	menu_btn.add_theme_stylebox_override("normal", menu_style)
	var menu_hover := StyleBoxFlat.new()
	menu_hover.bg_color = Color(0.3, 0.25, 0.2, 0.9)
	menu_hover.set_corner_radius_all(8)
	menu_hover.set_border_width_all(1)
	menu_hover.border_color = Color(0.7, 0.6, 0.5, 0.7)
	menu_btn.add_theme_stylebox_override("hover", menu_hover)
	var menu_press := StyleBoxFlat.new()
	menu_press.bg_color = Color(0.15, 0.12, 0.1, 0.95)
	menu_press.set_corner_radius_all(8)
	menu_btn.add_theme_stylebox_override("pressed", menu_press)
	menu_btn.add_theme_font_size_override("font_size", 14)
	menu_btn.add_theme_color_override("font_color", Color(0.8, 0.75, 0.7))
	menu_btn.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.9))
	menu_btn.pressed.connect(func():
		SceneManager.transition_to("res://scenes/main_menu/main_menu.tscn")
	)
	panel.add_child(menu_btn)

	# Animate panel in
	var ptw := create_tween()
	ptw.tween_property(panel, "modulate:a", 1.0, 0.8).set_delay(1.0)


# ==========================================
# MAP BUILDING — Mountain Forest Theme
# ==========================================

func _build_foreground() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 777

	# Lớp đất phía trước (procedural — không cần texture)
	var fg_ground := Polygon2D.new()
	fg_ground.polygon = PackedVector2Array([
		Vector2(-200, GROUND_Y + 3),
		Vector2(MAP_W + 200, GROUND_Y + 3),
		Vector2(MAP_W + 200, GROUND_Y + 60),
		Vector2(-200, GROUND_Y + 60)])
	fg_ground.color = Color(0.28, 0.18, 0.08, 0.35)
	fg_ground.z_index = 16
	fg_layer.add_child(fg_ground)

	# Đá tảng foreground dưới mặt đất
	for i in 25:
		var rx := rng.randf_range(50, MAP_W - 50)
		var rw := rng.randf_range(18, 50)
		var rh := rng.randf_range(10, 30)
		var rock := Polygon2D.new()
		var base_y := GROUND_Y + rng.randf_range(5, 18)
		rock.polygon = PackedVector2Array([
			Vector2(rx - rw * 0.5, base_y),
			Vector2(rx - rw * 0.35, base_y - rh * 0.6),
			Vector2(rx - rw * 0.1, base_y - rh),
			Vector2(rx + rw * 0.15, base_y - rh * 0.85),
			Vector2(rx + rw * 0.4, base_y - rh * 0.4),
			Vector2(rx + rw * 0.5, base_y)])
		var grey := rng.randf_range(0.15, 0.28)
		rock.color = Color(grey + 0.05, grey * 0.8, grey * 0.6, 1.0)
		rock.z_index = 16
		fg_layer.add_child(rock)

	# Vài cây tre foreground (semi-transparent) — tạo chiều sâu 3D
	for i in 5:
		var bx := rng.randf_range(200, MAP_W - 200)
		var fg_grove := CombatVFX.BambooGrove.new()
		fg_grove.position = Vector2(bx, GROUND_Y + 8)
		fg_grove.grove_w = rng.randf_range(20, 45)
		fg_grove.num_stalks = rng.randi_range(2, 4)
		fg_grove.modulate = Color(1, 1, 1, 0.2)
		fg_grove.z_index = 16
		fg_layer.add_child(fg_grove)

	# Bụi cỏ nhỏ dưới mặt đất
	for i in 25:
		var bx := rng.randf_range(20, MAP_W - 20)
		var bw := rng.randf_range(15, 40)
		var bh := rng.randf_range(8, 20)
		var bush := Polygon2D.new()
		var by := GROUND_Y + rng.randf_range(4, 14)
		var bush_pts := PackedVector2Array()
		bush_pts.append(Vector2(bx - bw * 0.5, by))
		for k in 6:
			var t := float(k) / 5.0
			bush_pts.append(Vector2(bx - bw * 0.5 + t * bw, by - bh * sin(t * PI) * rng.randf_range(0.5, 1.0)))
		bush_pts.append(Vector2(bx + bw * 0.5, by))
		bush.polygon = bush_pts
		var g := rng.randf_range(0.1, 0.25)
		bush.color = Color(g * 0.4, g, g * 0.3, 0.35)
		bush.z_index = 16
		fg_layer.add_child(bush)


func _build_sky() -> void:
	var sky_far := bg_layer.get_node("SkyFar")
	var mountains := bg_layer.get_node("Mountains")
	var midground := bg_layer.get_node("Midground")
	var mist := bg_layer.get_node("Mist")

	# Images are 576x324 — scale to fill viewport
	var img_scale := Vector2(2.5, 2.5)
	# Scaled height = 324 * 2.5 = 810
	# Ground in images is at ~85% height from top
	# We want that ground to align with GROUND_Y (520)
	var scaled_h: float = 324.0 * img_scale.y
	var center_y: float = GROUND_Y - scaled_h * 0.35  # ground at ~85% aligns with GROUND_Y

	# Layer 1 — sky + clouds (farthest back, parallax 3%)
	var tex1 := load("res://assets/nature_landscape_pixel_background/Background/1.png") as Texture2D
	if tex1:
		var tw: float = tex1.get_width() * img_scale.x
		var tiles := ceili(MAP_W * 2.5 / tw) + 2
		for i in tiles:
			var sp := Sprite2D.new()
			sp.texture = tex1
			sp.scale = img_scale
			sp.position = Vector2(i * tw - MAP_W * 0.5, center_y)
			sky_far.add_child(sp)

	# Layer 3 — atmosphere/haze (parallax 8%)
	var tex3 := load("res://assets/nature_landscape_pixel_background/Background/3.png") as Texture2D
	if tex3:
		var tw: float = tex3.get_width() * img_scale.x
		var tiles := ceili(MAP_W * 2.5 / tw) + 2
		for i in tiles:
			var sp := Sprite2D.new()
			sp.texture = tex3
			sp.scale = img_scale
			sp.position = Vector2(i * tw - MAP_W * 0.5, center_y)
			mist.add_child(sp)

	# Layer 2 — mountains + hills (parallax 10%)
	var tex2 := load("res://assets/nature_landscape_pixel_background/Background/2.png") as Texture2D
	if tex2:
		var tw: float = tex2.get_width() * img_scale.x
		var tiles := ceili(MAP_W * 2.5 / tw) + 2
		for i in tiles:
			var sp := Sprite2D.new()
			sp.texture = tex2
			sp.scale = img_scale
			sp.position = Vector2(i * tw - MAP_W * 0.5, center_y)
			mountains.add_child(sp)

	# Layer 4 — trees + ground (closest, parallax 20%)
	var tex4 := load("res://assets/nature_landscape_pixel_background/Background/4.png") as Texture2D
	if tex4:
		var tw: float = tex4.get_width() * img_scale.x
		var tiles := ceili(MAP_W * 2.0 / tw) + 2
		for i in tiles:
			var sp := Sprite2D.new()
			sp.texture = tex4
			sp.scale = img_scale
			sp.position = Vector2(i * tw - MAP_W * 0.4, center_y)
			midground.add_child(sp)

	# Dark strip below ground line
	var below := Polygon2D.new()
	below.polygon = PackedVector2Array([
		Vector2(-500, GROUND_Y), Vector2(MAP_W + 500, GROUND_Y),
		Vector2(MAP_W + 500, MAP_H + 100), Vector2(-500, MAP_H + 100)])
	below.color = Color(0.12, 0.10, 0.06)
	ground_layer.add_child(below)


func _update_parallax() -> void:
	var cam_x := player_node.position.x
	for child in bg_layer.get_children():
		if child.has_meta("parallax_factor"):
			var factor: float = child.get_meta("parallax_factor")
			child.position.x = -cam_x * factor


# ==========================================
# NEW GROUND (pixel style)
# ==========================================

func _build_ground() -> void:
	# Grass strip on top
	var grass := Polygon2D.new()
	grass.polygon = PackedVector2Array([
		Vector2(-200, GROUND_Y - 8), Vector2(MAP_W + 200, GROUND_Y - 8),
		Vector2(MAP_W + 200, GROUND_Y + 4), Vector2(-200, GROUND_Y + 4)])
	grass.color = Color(0.18, 0.42, 0.12)
	ground_layer.add_child(grass)
	# Main earth
	var earth := Polygon2D.new()
	earth.polygon = PackedVector2Array([
		Vector2(-200, GROUND_Y + 4), Vector2(MAP_W + 200, GROUND_Y + 4),
		Vector2(MAP_W + 200, MAP_H + 50), Vector2(-200, MAP_H + 50)])
	earth.color = Color(0.35, 0.22, 0.10)
	ground_layer.add_child(earth)
	# Darker sub-layer
	var subearth := Polygon2D.new()
	subearth.polygon = PackedVector2Array([
		Vector2(-200, GROUND_Y + 30), Vector2(MAP_W + 200, GROUND_Y + 30),
		Vector2(MAP_W + 200, MAP_H + 50), Vector2(-200, MAP_H + 50)])
	subearth.color = Color(0.25, 0.15, 0.07)
	ground_layer.add_child(subearth)
	# Scattered pebbles
	var rng := RandomNumberGenerator.new()
	rng.seed = 777
	for i in 60:
		var px := rng.randf_range(0, MAP_W)
		var py := rng.randf_range(GROUND_Y + 8, GROUND_Y + 28)
		var ps := rng.randf_range(2, 6)
		var pebble := Polygon2D.new()
		var ppts := PackedVector2Array()
		for k in 6:
			var a := TAU * k / 5.0
			ppts.append(Vector2(px + cos(a) * ps, py + sin(a) * ps * 0.6))
		pebble.polygon = ppts
		pebble.color = Color(rng.randf_range(0.3, 0.5), rng.randf_range(0.25, 0.35), rng.randf_range(0.15, 0.25), 0.5)
		ground_layer.add_child(pebble)
	# Grass tufts on edge
	var gx := 0.0
	while gx < MAP_W:
		var tw_w := rng.randf_range(4, 10)
		var tw_h := rng.randf_range(5, 16)
		var tuft := Polygon2D.new()
		tuft.polygon = PackedVector2Array([
			Vector2(gx, GROUND_Y - 7),
			Vector2(gx + tw_w * 0.3, GROUND_Y - 7 - tw_h),
			Vector2(gx + tw_w * 0.5, GROUND_Y - 7 - tw_h * 0.4),
			Vector2(gx + tw_w * 0.7, GROUND_Y - 7 - tw_h * 0.8),
			Vector2(gx + tw_w, GROUND_Y - 7)])
		tuft.color = Color(0.1, rng.randf_range(0.35, 0.55), 0.06, rng.randf_range(0.4, 0.7))
		ground_layer.add_child(tuft)
		gx += tw_w + rng.randf_range(2, 6)




func _build_environment() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 202

	# Rocks only (no trees)
	for i in 20:
		var rx := rng.randf_range(50, MAP_W - 50)
		_build_rock(rx, rng)




func _build_rock(x: float, rng: RandomNumberGenerator) -> void:
	var rw := rng.randf_range(10, 30)
	var rh := rng.randf_range(8, 22)
	var rock := Polygon2D.new()
	var pts := PackedVector2Array()
	for k in 8:
		var a := TAU * k / 7.0
		pts.append(Vector2(x + cos(a) * rw * rng.randf_range(0.7, 1.0), GROUND_Y - rh * 0.5 + sin(a) * rh * 0.5))
	rock.polygon = pts
	rock.color = Color(rng.randf_range(0.20, 0.35), rng.randf_range(0.18, 0.30), rng.randf_range(0.12, 0.22), 1.0)
	decoration_layer.add_child(rock)




func _update_ui() -> void:
	var hp_ratio := clampf(player_hp / player_max_hp, 0.0, 1.0)
	hp_bar_fill.size.x = 200.0 * hp_ratio
	if hp_ratio > 0.5:
		hp_bar_fill.color = Color(0.2, 0.8, 0.3)
	elif hp_ratio > 0.25:
		hp_bar_fill.color = Color(0.85, 0.75, 0.15)
	else:
		hp_bar_fill.color = Color(0.85, 0.15, 0.1)
	score_label.text = "Score: %d" % score
	if combo > 1:
		combo_label.text = "%d COMBO!" % combo
	else:
		combo_label.text = ""

	# Skill cooldowns
	# Dash
	if _dash_cd > 0:
		var dash_ratio := _dash_cd / 1.2
		_skill_dash_fill.size.y = 42.0 * dash_ratio
		_skill_dash_fill.position.y = 42.0 * (1.0 - dash_ratio)
		_skill_dash_label.text = "%.1f" % _dash_cd
		_skill_dash_bg.modulate = Color(0.5, 0.5, 0.5, 0.85)
	else:
		_skill_dash_fill.size.y = 0
		_skill_dash_fill.position.y = 42
		_skill_dash_label.text = ""
		_skill_dash_bg.modulate = Color(1, 1, 1, 1)

	# Lốc Kiếm
	if _loc_kiem_cd > 0:
		var loc_ratio := _loc_kiem_cd / 5.0
		_skill_loc_fill.size.y = 42.0 * loc_ratio
		_skill_loc_fill.position.y = 42.0 * (1.0 - loc_ratio)
		_skill_loc_label.text = "%.1f" % _loc_kiem_cd
		_skill_loc_bg.modulate = Color(0.5, 0.5, 0.5, 0.85)
	else:
		_skill_loc_fill.size.y = 0
		_skill_loc_fill.position.y = 42
		_skill_loc_label.text = ""
		_skill_loc_bg.modulate = Color(1, 1, 1, 1)


# ==========================================
# HELPERS
# ==========================================

func _make_ellipse_tex(col: Color, w: int, h: int) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var cx := w / 2.0
	var cy := h / 2.0
	for y in h:
		for xi in w:
			var ddx := (xi - cx) / cx
			var ddy := (y - cy) / cy
			if ddx * ddx + ddy * ddy <= 1.0:
				img.set_pixel(xi, y, col)
	return ImageTexture.create_from_image(img)
