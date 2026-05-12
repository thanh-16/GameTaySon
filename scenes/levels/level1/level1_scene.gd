extends Node2D

## ==========================================
## MAN 1 - TAY SON KHOI NGHIA
## Giai cuu dan lang khoi ap buc
## Tutorial: lam quen thao tac di chuyen, nhan, chem
## ==========================================



const GROUND_Y := 520.0
const MAP_W := 4000.0
const MAP_H := 720.0
const NUM_ZONES := 5

enum EType { SOLDIER, ARCHER }

var _zone_names: Array[String] = [
	"Lang Que", "Duong Lang", "Cho Lang", "Dinh Lang", "Giai Phong"
]

# Player stats
var player_hp := 100.0
var player_max_hp := 100.0
var _face_right := true
var _move_x := 0.0
var _on_ground := true
var _vel_y := 0.0
var _active := false
var _atk_cd := 0.0
var _cur_zone := -1
var _zone_spawned: Array[bool] = [false, false, false, false, false]
var score := 0
var enemies_alive := 0
var combo := 0
var _combo_timer := 0.0
var _dash_cd := 0.0
var _was_on_ground := true
var _in_combat := false

# Falling rocks system
var _falling_rocks: Array[Dictionary] = []  # {node, x, y, vel_x, vel_y, size, warning_node, state}
var _rock_spawn_timer := 0.0
var _rocks_active := false
var _ground_rocks: Array[Dictionary] = []  # {x, size, node} — đá đã rơi xuống đất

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

# Skill UI
var _skill_dash_bg: ColorRect
var _skill_dash_fill: ColorRect
var _skill_dash_label: Label

# Hero
var _hero: CombatVFX.DaiVietWarrior


func _ready() -> void:
	_create_layers()
	_create_player()
	_create_ui()
	_build_sky()
	_build_ground()
	_build_environment()
	_show_tutorial()
	_active = true


# ==========================================
# SETUP
# ==========================================

func _create_layers() -> void:
	# Parallax background layers (different scroll speeds)
	bg_layer = Node2D.new()
	bg_layer.name = "BG"
	bg_layer.z_index = -20
	add_child(bg_layer)

	# Separate parallax sub-layers
	var sky_far := Node2D.new()
	sky_far.name = "SkyFar"
	sky_far.set_meta("parallax_factor", 0.05)
	bg_layer.add_child(sky_far)

	var mountains := Node2D.new()
	mountains.name = "Mountains"
	mountains.set_meta("parallax_factor", 0.15)
	bg_layer.add_child(mountains)

	var hills := Node2D.new()
	hills.name = "Hills"
	hills.set_meta("parallax_factor", 0.3)
	bg_layer.add_child(hills)

	var cloud_layer := Node2D.new()
	cloud_layer.name = "Clouds"
	cloud_layer.set_meta("parallax_factor", 0.1)
	bg_layer.add_child(cloud_layer)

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
	enemy_container.z_index = 3
	add_child(enemy_container)

	player_node = Node2D.new()
	player_node.name = "Player"
	player_node.z_index = 5
	player_node.position = Vector2(150, GROUND_Y)
	add_child(player_node)

	effects_layer = Node2D.new()
	effects_layer.name = "FX"
	effects_layer.z_index = 10
	add_child(effects_layer)

	fg_layer = Node2D.new()
	fg_layer.name = "FG"
	fg_layer.z_index = 15
	add_child(fg_layer)


func _create_player() -> void:
	# Shadow
	player_shadow = Sprite2D.new()
	player_shadow.texture = _make_ellipse_tex(Color(0, 0, 0, 0.3), 40, 12)
	player_shadow.position = Vector2(0, 4)
	player_node.add_child(player_shadow)

	# Hero — Adventurer sprite (tăng kích thước)
	_hero = CombatVFX.DaiVietWarrior.new()
	_hero.name = "Hero"
	_hero.scale = Vector2(1.65, 1.65)
	_hero.position.y = -7.0  # Bù offset bị scale lên, căn chân bằng enemy
	_hero.z_index = 5
	player_node.add_child(_hero)

	# Camera
	camera = Camera2D.new()
	camera.name = "Cam"
	camera.zoom = Vector2(1.0, 1.0)
	camera.limit_left = 0
	camera.limit_right = int(MAP_W)
	camera.limit_top = 0
	camera.limit_bottom = int(MAP_H)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 5.0
	camera.enabled = true
	player_node.add_child(camera)


func _create_ui() -> void:
	ui_layer = CanvasLayer.new()
	ui_layer.name = "UI"
	add_child(ui_layer)

	zone_label = Label.new()
	zone_label.name = "ZoneLabel"
	zone_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	zone_label.add_theme_font_size_override("font_size", 22)
	zone_label.add_theme_color_override("font_color", Color(1, 0.9, 0.5))
	zone_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	zone_label.offset_top = 10
	zone_label.offset_left = -150
	zone_label.offset_right = 150
	zone_label.modulate.a = 0.0
	ui_layer.add_child(zone_label)

	# HP BAR
	hp_bar_bg = ColorRect.new()
	hp_bar_bg.color = Color(0.1, 0.08, 0.05, 0.85)
	hp_bar_bg.size = Vector2(204, 22)
	hp_bar_bg.position = Vector2(18, 18)
	hp_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(hp_bar_bg)
	hp_bar_fill = ColorRect.new()
	hp_bar_fill.color = Color(0.85, 0.2, 0.1)
	hp_bar_fill.size = Vector2(200, 18)
	hp_bar_fill.position = Vector2(20, 20)
	hp_bar_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(hp_bar_fill)
	var hp_lbl := Label.new()
	hp_lbl.text = "HP"
	hp_lbl.add_theme_font_size_override("font_size", 12)
	hp_lbl.add_theme_color_override("font_color", Color(1, 0.9, 0.5))
	hp_lbl.position = Vector2(22, 19)
	hp_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(hp_lbl)

	# COMBO LABEL
	combo_label = Label.new()
	combo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combo_label.add_theme_font_size_override("font_size", 28)
	combo_label.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	combo_label.set_anchors_preset(Control.PRESET_CENTER_TOP)
	combo_label.offset_top = 55
	combo_label.offset_left = -100
	combo_label.offset_right = 100
	combo_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(combo_label)

	# SCORE LABEL
	score_label = Label.new()
	score_label.add_theme_font_size_override("font_size", 16)
	score_label.add_theme_color_override("font_color", Color(0.9, 0.85, 0.6, 0.7))
	score_label.position = Vector2(18, 45)
	score_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(score_label)

	# SKILL COOLDOWN UI — Dash (F)
	var skill_panel := HBoxContainer.new()
	skill_panel.name = "SkillPanel"
	skill_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	skill_panel.offset_left = 18
	skill_panel.offset_bottom = -18
	skill_panel.offset_top = -62
	skill_panel.add_theme_constant_override("separation", 10)
	ui_layer.add_child(skill_panel)

	# Dash skill icon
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


# ==========================================
# GAME LOOP
# ==========================================

func _process(delta: float) -> void:
	if not _active:
		return

	if _atk_cd > 0:
		_atk_cd -= delta
	if _dash_cd > 0:
		_dash_cd -= delta
	if _combo_timer > 0:
		_combo_timer -= delta
		if _combo_timer <= 0:
			combo = 0

	_do_player(delta)
	_check_zone()
	_do_enemies(delta)
	_do_falling_rocks(delta)
	_update_ui()
	_update_parallax()


func _do_player(delta: float) -> void:
	# Movement
	_move_x = 0.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		_move_x = 1.0
	elif Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		_move_x = -1.0

	var _prev_x := player_node.position.x
	player_node.position.x += _move_x * 200.0 * delta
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
	else:
		if _hero.anim_state == "run":
			_hero.anim_state = "idle"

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
		if player_node.position.y >= GROUND_Y:
			player_node.position.y = GROUND_Y
			_on_ground = true
			_vel_y = 0.0
			if _hero.anim_state == "jump":
				_hero.anim_state = "idle"

	# Shadow
	player_shadow.position.y = GROUND_Y - player_node.position.y + 4
	player_shadow.modulate.a = clampf(1.0 - (GROUND_Y - player_node.position.y) / 200.0, 0.1, 0.3)


func _input(event: InputEvent) -> void:
	if not _active:
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var key := event as InputEventKey
		if key.keycode == KEY_ENTER or key.keycode == KEY_J:
			_on_atk()
			get_viewport().set_input_as_handled()
		elif key.keycode == KEY_SPACE or key.keycode == KEY_W:
			_on_jump()
			get_viewport().set_input_as_handled()
		elif key.keycode == KEY_F or key.keycode == KEY_K:
			_on_dash()
			get_viewport().set_input_as_handled()
		elif key.keycode == KEY_E:
			_on_skill_e()
			get_viewport().set_input_as_handled()

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_on_atk()
			get_viewport().set_input_as_handled()


# ==========================================
# COMBAT
# ==========================================

func _on_atk() -> void:
	if _atk_cd > 0:
		return
	_atk_cd = 0.28

	combo += 1
	if combo > 3:
		combo = 1
	_combo_timer = 0.8

	_hero.play_attack(combo)
	AudioManager.play_sfx(SfxGenerator.create_sword_swing(), -3.0)



	# Hit detection
	var atk_range := 65.0
	var hit_any := false
	for en in enemy_container.get_children():
		if not en.has_meta("alive") or not (en.get_meta("alive") as bool):
			continue
		var dx := absf(player_node.position.x - en.position.x)
		if dx < atk_range:
			var dmg := 8 + combo * 4
			_dmg_enemy(en, dmg)
			hit_any = true

	if hit_any:
		_shake(2.0, 0.06)
		AudioManager.play_sfx(SfxGenerator.create_sword_hit(), -2.0)


func _on_jump() -> void:
	if _on_ground:
		_on_ground = false
		_vel_y = -420.0
		_hero.anim_state = "jump"
		if _hero.has_method("play_jump"):
			_hero.play_jump()
		AudioManager.play_sfx(SfxGenerator.create_player_jump(), -5.0)


func _on_dash() -> void:
	if _dash_cd > 0:
		return
	_dash_cd = 2.0
	var dir := 1.0 if _face_right else -1.0
	_hero.anim_state = "dash"
	if _hero.has_method("play_dash"):
		_hero.play_dash()
	AudioManager.play_sfx(SfxGenerator.create_skill_q_dash(), -2.0)
	# Slow-motion effect
	Engine.time_scale = 0.3
	var restore_tw := create_tween()
	restore_tw.set_process_mode(Tween.TWEEN_PROCESS_IDLE)
	restore_tw.tween_interval(0.12)
	restore_tw.tween_callback(func(): Engine.time_scale = 1.0)
	# Dash trail — tapered streaks
	for i in 10:
		var streak := Polygon2D.new()
		var sx := player_node.position.x - dir * i * 10.0
		var sy := player_node.position.y - 25.0 + randf_range(-5, 5)
		var sw := 6.0 - i * 0.4
		var sh := 32.0 - i * 2.0
		streak.polygon = PackedVector2Array([
			Vector2(sx - sw * 0.5, sy - sh * 0.5),
			Vector2(sx + sw * 0.5, sy - sh * 0.3),
			Vector2(sx + sw * 0.3, sy + sh * 0.5),
			Vector2(sx - sw * 0.3, sy + sh * 0.4)])
		streak.color = Color(1.0, 0.85 - i * 0.04, 0.3, 0.6 - i * 0.05)
		streak.z_index = 8
		effects_layer.add_child(streak)
		var ttw := create_tween()
		ttw.tween_property(streak, "modulate:a", 0.0, 0.25 + i * 0.04)
		ttw.tween_callback(streak.queue_free)
	# 3 rapid sword slash lines during dash
	for si in 3:
		var sl := Polygon2D.new()
		var slx := player_node.position.x + dir * (30 + si * 35)
		var sly := player_node.position.y - 25
		sl.polygon = PackedVector2Array([
			Vector2(slx, sly - 20), Vector2(slx + dir * 15, sly - 18),
			Vector2(slx + dir * 8, sly + 20), Vector2(slx - dir * 5, sly + 18)])
		sl.color = Color(1, 0.95, 0.7, 0.65 - si * 0.15)
		sl.z_index = 12
		effects_layer.add_child(sl)
		var stw := create_tween()
		stw.tween_interval(si * 0.05)
		stw.tween_property(sl, "modulate:a", 0.0, 0.2)
		stw.tween_callback(sl.queue_free)
	# Speed line (sword thrust)
	var thrust := Polygon2D.new()
	var tp := player_node.position
	thrust.polygon = PackedVector2Array([
		Vector2(tp.x, tp.y - 30), Vector2(tp.x + dir * 80, tp.y - 27),
		Vector2(tp.x + dir * 110, tp.y - 25), Vector2(tp.x + dir * 80, tp.y - 23),
		Vector2(tp.x, tp.y - 20)])
	thrust.color = Color(0.95, 0.9, 0.7, 0.75)
	thrust.z_index = 12
	effects_layer.add_child(thrust)
	var ttw2 := create_tween()
	ttw2.tween_property(thrust, "modulate:a", 0.0, 0.3)
	ttw2.tween_callback(thrust.queue_free)
	# Dash movement
	var tw := create_tween()
	tw.tween_property(player_node, "position:x", player_node.position.x + dir * 140.0, 0.13).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): _hero.anim_state = "idle")
	# Hit enemies in path
	for en in enemy_container.get_children():
		if not en.has_meta("alive") or not (en.get_meta("alive") as bool):
			continue
		var dx := absf(player_node.position.x - en.position.x)
		if dx < 150:
			_dmg_enemy(en, 22)
	_shake(4.0, 0.08)
	AudioManager.play_sfx(SfxGenerator.create_sword_hit(), -1.0)


func _on_skill_q() -> void:
	if _atk_cd > 0:
		return
	_atk_cd = 0.5
	_hero.play_skill_q()
	AudioManager.play_sfx(SfxGenerator.create_skill_q_dash(), -1.0)
	# Skill Q: Wide upward slash
	var atk_range := 80.0
	var hit_any := false
	for en in enemy_container.get_children():
		if not en.has_meta("alive") or not (en.get_meta("alive") as bool):
			continue
		var dx := absf(player_node.position.x - en.position.x)
		if dx < atk_range:
			_dmg_enemy(en, 20)
			hit_any = true
	if hit_any:
		_shake(4.0, 0.08)
	# Blue skill glow
	_spawn_skill_flash(player_node.position + Vector2(0, -30), Color(0.3, 0.7, 1.0, 0.6))


func _on_skill_e() -> void:
	if _atk_cd > 0:
		return
	_atk_cd = 1.5
	_hero.play_skill_e()
	AudioManager.play_sfx(SfxGenerator.create_skill_e_spin(), -1.0)

	var dir := 1.0 if _face_right else -1.0
	var cx := player_node.position.x
	var cy := player_node.position.y - 30

	# ═══ KIẾM QUANG — Vệt chém mỏng sắc bay xa ═══
	_shake(4.0, 0.08)

	# Kiếm quang node
	var ki := Node2D.new()
	ki.position = Vector2(cx + dir * 40, cy)
	ki.z_index = 80
	effects_layer.add_child(ki)

	# ── Vệt kiếm quang: hình cung mỏng sắc, cao ~80px ──
	# Cung ngoài (cạnh sắc sáng) và cung trong tạo hình lưỡi mỏng
	var slash := Polygon2D.new()
	var sw := 18.0    # chiều ngang mỏng của vệt
	var sh := 45.0    # chiều cao nửa cung (tổng ~90px)
	var blade_pts := PackedVector2Array()
	# Mũi trên nhọn
	blade_pts.append(Vector2(sw * 0.3, -sh))
	# Cạnh ngoài phải (cung sắc)
	blade_pts.append(Vector2(sw * 0.8, -sh * 0.85))
	blade_pts.append(Vector2(sw * 1.0, -sh * 0.6))
	blade_pts.append(Vector2(sw * 1.1, -sh * 0.3))
	blade_pts.append(Vector2(sw * 1.15, 0))
	blade_pts.append(Vector2(sw * 1.1, sh * 0.3))
	blade_pts.append(Vector2(sw * 1.0, sh * 0.6))
	blade_pts.append(Vector2(sw * 0.8, sh * 0.85))
	# Mũi dưới nhọn
	blade_pts.append(Vector2(sw * 0.3, sh))
	# Cạnh trong trái (bụng kiếm - gần hơn tạo độ mỏng)
	blade_pts.append(Vector2(sw * 0.0, sh * 0.8))
	blade_pts.append(Vector2(-sw * 0.15, sh * 0.5))
	blade_pts.append(Vector2(-sw * 0.2, sh * 0.2))
	blade_pts.append(Vector2(-sw * 0.2, 0))
	blade_pts.append(Vector2(-sw * 0.2, -sh * 0.2))
	blade_pts.append(Vector2(-sw * 0.15, -sh * 0.5))
	blade_pts.append(Vector2(sw * 0.0, -sh * 0.8))
	slash.polygon = blade_pts
	slash.scale.x = dir
	slash.color = Color(1.0, 0.92, 0.35, 0.95)
	ki.add_child(slash)

	# ── Lõi sáng trắng (mỏng hơn nữa) ──
	var core := Polygon2D.new()
	var core_pts := PackedVector2Array()
	core_pts.append(Vector2(sw * 0.35, -sh * 0.9))
	core_pts.append(Vector2(sw * 0.65, -sh * 0.6))
	core_pts.append(Vector2(sw * 0.75, -sh * 0.3))
	core_pts.append(Vector2(sw * 0.8, 0))
	core_pts.append(Vector2(sw * 0.75, sh * 0.3))
	core_pts.append(Vector2(sw * 0.65, sh * 0.6))
	core_pts.append(Vector2(sw * 0.35, sh * 0.9))
	core_pts.append(Vector2(sw * 0.15, sh * 0.65))
	core_pts.append(Vector2(sw * 0.05, sh * 0.3))
	core_pts.append(Vector2(sw * 0.0, 0))
	core_pts.append(Vector2(sw * 0.05, -sh * 0.3))
	core_pts.append(Vector2(sw * 0.15, -sh * 0.65))
	core.polygon = core_pts
	core.scale.x = dir
	core.color = Color(1.0, 1.0, 0.9, 0.75)
	ki.add_child(core)

	# ── Vệt kéo phía sau (wake trail dài) ──
	var trail := Polygon2D.new()
	trail.polygon = PackedVector2Array([
		Vector2(-sw * 0.2, -sh * 0.6),
		Vector2(-sw * 2.5, -sh * 0.15),
		Vector2(-sw * 3.5, 0),
		Vector2(-sw * 2.5, sh * 0.15),
		Vector2(-sw * 0.2, sh * 0.6)])
	trail.scale.x = dir
	trail.color = Color(1.0, 0.9, 0.4, 0.25)
	ki.add_child(trail)

	# ── Tia lóe sáng trên mũi kiếm quang ──
	var tip_flash := Polygon2D.new()
	tip_flash.polygon = PackedVector2Array([
		Vector2(sw * 0.3, -sh * 1.05),
		Vector2(sw * 0.5, -sh * 0.95),
		Vector2(sw * 0.3, -sh * 0.85),
		Vector2(sw * 0.1, -sh * 0.95)])
	tip_flash.scale.x = dir
	tip_flash.color = Color(1, 1, 1, 0.85)
	ki.add_child(tip_flash)

	# ── Bay đi xa ──
	var fly_end := ki.position.x + 480.0 * dir
	var fly_tw := create_tween()
	fly_tw.tween_property(ki, "position:x", fly_end, 0.4).set_ease(Tween.EASE_OUT)
	fly_tw.parallel().tween_property(ki, "modulate:a", 0.0, 0.5)
	fly_tw.tween_callback(ki.queue_free)

	# Sát thương tầm xa: bay qua đâu đánh đó
	for en in enemy_container.get_children():
		if not en.has_meta("alive") or not (en.get_meta("alive") as bool):
			continue
		var ex: float = en.position.x
		var in_path := false
		if dir > 0 and ex > cx and ex < cx + 480:
			in_path = true
		elif dir < 0 and ex < cx and ex > cx - 480:
			in_path = true
		if in_path:
			var hit_delay := absf(ex - cx) / 1200.0
			var hit_tw := create_tween()
			hit_tw.tween_interval(hit_delay)
			hit_tw.tween_callback(func():
				if en.has_meta("alive") and en.get_meta("alive") as bool:
					_dmg_enemy(en, 30)
			)

	# Golden skill glow at origin
	_spawn_skill_flash(player_node.position + Vector2(0, -30), Color(1.0, 0.85, 0.2, 0.7))


func _dmg_enemy(en: Node2D, dmg: int) -> void:
	var hp: int = int(en.get_meta("hp")) - dmg
	en.set_meta("hp", hp)
	var mhp: int = int(en.get_meta("max_hp"))

	# Update HP bar
	var hpf := en.get_node_or_null("HpF") as ColorRect
	if hpf:
		hpf.size.x = maxf(0, (float(hp) / float(mhp)) * 38.0)

	# Damage number
	_spawn_dmg_num(en.position + Vector2(0, -77), dmg)

	# Sparks
	_spawn_sparks(en.position + Vector2(0, -42), 4)

	# Blood particles
	_spawn_blood(en.position + Vector2(randf_range(-10, 10), randf_range(-52, -32)), 6)

	# Knockback
	var dir: float = 1.0 if en.position.x > player_node.position.x else -1.0
	var tw := create_tween()
	tw.tween_property(en, "position:x", en.position.x + dir * 30.0, 0.08)

	# Hit flash on enemy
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

	# Kill explosion VFX
	_spawn_kill_effect(en.position + Vector2(0, -22))

	var tw := create_tween()
	tw.tween_property(en, "modulate:a", 0.0, 0.8)
	tw.tween_callback(en.queue_free)

	# Check zone clear
	if enemies_alive <= 0:
		_zone_cleared()
		_check_combat_music()


func _zone_cleared() -> void:
	if _cur_zone >= NUM_ZONES - 1:
		_victory()
	_check_combat_music()


func _check_combat_music() -> void:
	var has_enemies := enemies_alive > 0
	if has_enemies and not _in_combat:
		_in_combat = true
		AudioManager.play_music(SfxGenerator.create_combat_bamboo_music(), 0.5, -3.0)
	elif not has_enemies and _in_combat:
		_in_combat = false
		AudioManager.play_music(SfxGenerator.create_menu_melody(), 1.0, -5.0)


# ==========================================
# ENEMIES
# ==========================================

func _make_enemy(x_pos: float, etype: int = EType.SOLDIER, hp_val: int = 40) -> Node2D:
	var en := Node2D.new()
	en.position = Vector2(x_pos, GROUND_Y)
	en.set_meta("hp", hp_val)
	en.set_meta("max_hp", hp_val)
	en.set_meta("alive", true)
	en.set_meta("etype", etype)
	en.set_meta("atk_t", randf_range(1.0, 2.0))
	en.set_meta("speed", randf_range(50, 90))

	# Quân triều đình (TrieuDinh sprite)
	var ch := CombatVFX.HeavyKnightEnemy.new()
	ch.name = "Char"
	en.add_child(ch)

	# HP bar background
	var hpbg := ColorRect.new()
	hpbg.name = "HpBg"
	hpbg.size = Vector2(40, 5)
	hpbg.position = Vector2(-20, -80)
	hpbg.color = Color(0.15, 0.08, 0.05, 0.8)
	hpbg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	en.add_child(hpbg)

	# HP bar fill
	var hpf := ColorRect.new()
	hpf.name = "HpF"
	hpf.size = Vector2(38, 3)
	hpf.position = Vector2(-19, -79)
	hpf.color = Color(0.9, 0.15, 0.08)
	hpf.mouse_filter = Control.MOUSE_FILTER_IGNORE
	en.add_child(hpf)

	enemy_container.add_child(en)
	enemies_alive += 1
	return en


func _do_enemies(delta: float) -> void:
	for en in enemy_container.get_children():
		if not en.has_meta("alive") or not (en.get_meta("alive") as bool):
			continue

		var dx: float = player_node.position.x - en.position.x
		var adx: float = absf(dx)
		var spd: float = float(en.get_meta("speed"))

		# Face player
		var char_node := en.get_node_or_null("Char")
		if char_node and char_node.has_method("set") and char_node.get("facing_right") != null:
			char_node.facing_right = dx > 0

		# Move toward player
		if adx > 50:
			# Check for rock obstacles and climb over
			var blocked := false
			for gr in _ground_rocks:
				var grx: float = float(gr["x"])
				var grs: float = float(gr["size"])
				if absf(en.position.x - grx) < grs + 5:
					# Jump over rock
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

			# Attack
			var atk_t: float = en.get_meta("atk_t")
			atk_t -= delta
			if atk_t <= 0:
				atk_t = randf_range(1.5, 2.5)
				# Enemy swings weapon
				if char_node and char_node.has_method("play_attack"):
					char_node.play_attack()
				# Deal damage to player
				player_hp -= (8.0 + _cur_zone * 3.0)
				if player_hp <= 0:
					player_hp = 0
					_game_over()
				_hero.play_hit()
				_shake(2.0, 0.06)
				_spawn_blood(player_node.position + Vector2(0, -25), 4)
				_spawn_sparks(player_node.position + Vector2(0, -25), 3)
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

	match z:
		0:
			# Tutorial zone - 2 weak enemies
			var e1 := _make_enemy(500, EType.SOLDIER, 25)
			e1.set_meta("atk_t", 3.0)
			e1.set_meta("speed", 45)
			var e2 := _make_enemy(650, EType.SOLDIER, 25)
			e2.set_meta("atk_t", 3.5)
			e2.set_meta("speed", 40)
		1:
			# Village path - 4 soldiers, medium
			_make_enemy(1050, EType.SOLDIER, 40)
			_make_enemy(1200, EType.SOLDIER, 40)
			_make_enemy(1350, EType.SOLDIER, 45)
			var a1 := _make_enemy(1450, EType.ARCHER, 30)
			a1.set_meta("speed", 30)
		2:
			# Market - đá bắt đầu rơi từ zone này!
			_rocks_active = true
			_rock_spawn_timer = 3.0  # Rơi lần đầu sau 3s
			var m1 := _make_enemy(1750, EType.SOLDIER, 55)
			m1.set_meta("atk_t", 1.2)
			m1.set_meta("speed", 75)
			_make_enemy(1900, EType.SOLDIER, 55)
			_make_enemy(2050, EType.ARCHER, 35)
			var m4 := _make_enemy(2200, EType.SOLDIER, 60)
			m4.set_meta("atk_t", 1.0)
			m4.set_meta("speed", 85)
			_make_enemy(2350, EType.ARCHER, 35)
		3:
			# Dinh Lang - đá rơi nhiều hơn + MINI BOSS
			_rocks_active = true
			_rock_spawn_timer = 2.0
			var d1 := _make_enemy(2600, EType.SOLDIER, 65)
			d1.set_meta("atk_t", 0.8)
			d1.set_meta("speed", 90)
			_make_enemy(2750, EType.ARCHER, 40)
			var d3 := _make_enemy(2850, EType.SOLDIER, 70)
			d3.set_meta("atk_t", 0.7)
			d3.set_meta("speed", 95)
			_make_enemy(2950, EType.ARCHER, 40)
			var d5 := _make_enemy(3050, EType.SOLDIER, 70)
			d5.set_meta("atk_t", 0.8)
			# Mini Boss
			var boss := _make_enemy(3200, EType.SOLDIER, 250)
			var boss_char := boss.get_node_or_null("Char")
			if boss_char:
				boss_char.is_boss = true
				boss_char.scale = Vector2(1.5, 1.5)
				boss_char.position.y = -17.0 * boss_char.scale.y  # Re-align after scale change
			boss.set_meta("speed", 50)
			boss.set_meta("atk_t", 0.6)
			# Boss HP bar bigger
			var hpbg := boss.get_node_or_null("HpBg")
			var hpf2 := boss.get_node_or_null("HpF")
			if hpbg:
				hpbg.size = Vector2(70, 8)
				hpbg.position = Vector2(-35, -106)
			if hpf2:
				hpf2.size = Vector2(68, 6)
				hpf2.position = Vector2(-34, -105)
			# Boss name label
			var boss_lbl := Label.new()
			boss_lbl.text = "Tướng Giặc"
			boss_lbl.add_theme_font_size_override("font_size", 14)
			boss_lbl.add_theme_color_override("font_color", Color(1, 0.3, 0.1))
			boss_lbl.position = Vector2(-32, -121)
			boss.add_child(boss_lbl)
		4:
			# Liberation — dừng đá rơi
			_rocks_active = false
			_victory()


# ==========================================
# VFX
# ==========================================

func _spawn_dmg_num(pos: Vector2, dmg: int) -> void:
	var lbl := Label.new()
	lbl.text = str(dmg)
	var is_big := dmg >= 20
	lbl.add_theme_font_size_override("font_size", 18 if not is_big else 28)
	lbl.add_theme_color_override("font_color", Color(1, 0.9, 0.3) if not is_big else Color(1, 0.35, 0.15))
	lbl.global_position = pos + Vector2(randf_range(-12, 12), 0)
	lbl.z_index = 200
	effects_layer.add_child(lbl)
	var tw := create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y - 35, 0.6)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.6)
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


func _spawn_kill_effect(pos: Vector2) -> void:
	# Expanding circle flash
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
	# Kill text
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
	# Blood burst
	_spawn_blood(pos + Vector2(0, -25), 12)
	# Sparks burst
	_spawn_sparks(pos + Vector2(0, -20), 6)


func _spawn_skill_flash(pos: Vector2, col: Color) -> void:
	# Arc ring effect
	var ring := Polygon2D.new()
	var pts := PackedVector2Array()
	for k in 24:
		var a := TAU * k / 23.0
		var r_inner := 15.0
		var r_outer := 28.0
		pts.append(Vector2(pos.x + cos(a) * r_outer, pos.y + sin(a) * r_outer))
	for k in range(23, -1, -1):
		var a := TAU * k / 23.0
		var r_inner := 15.0
		pts.append(Vector2(pos.x + cos(a) * r_inner, pos.y + sin(a) * r_inner))
	ring.polygon = pts
	ring.color = col
	ring.z_index = 90
	effects_layer.add_child(ring)
	var tw := create_tween()
	tw.tween_property(ring, "scale", Vector2(3.5, 3.5), 0.3).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.4)
	tw.tween_callback(ring.queue_free)
	# Inner glow
	var glow := Polygon2D.new()
	var gpts := PackedVector2Array()
	for k in 16:
		var a := TAU * k / 15.0
		gpts.append(Vector2(pos.x + cos(a) * 12, pos.y + sin(a) * 12))
	glow.polygon = gpts
	glow.color = Color(col.r, col.g, col.b, 0.3)
	glow.z_index = 89
	effects_layer.add_child(glow)
	var gtw := create_tween()
	gtw.tween_property(glow, "scale", Vector2(4.0, 4.0), 0.25)
	gtw.parallel().tween_property(glow, "modulate:a", 0.0, 0.35)
	gtw.tween_callback(glow.queue_free)


func _shake(intensity: float, duration: float) -> void:
	var tw := create_tween()
	for i in 4:
		tw.tween_property(camera, "offset", Vector2(randf_range(-intensity, intensity), randf_range(-intensity, intensity)), duration / 4.0)
	tw.tween_property(camera, "offset", Vector2.ZERO, 0.05)


func _victory() -> void:
	_active = false
	_in_combat = false
	AudioManager.play_music(SfxGenerator.create_victory_fanfare(), 0.3, -2.0)

	# Victory panel
	var panel := ColorRect.new()
	panel.color = Color(0.02, 0.02, 0.02, 0.9)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.size = Vector2(380, 260)
	panel.offset_left = -190
	panel.offset_right = 190
	panel.offset_top = -130
	panel.offset_bottom = 130
	panel.modulate.a = 0.0
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(panel)

	var title := Label.new()
	title.text = "CHIEN THANG!"
	title.add_theme_font_size_override("font_size", 28)
	title.add_theme_color_override("font_color", Color(1, 0.9, 0.3))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.position = Vector2(80, 15)
	panel.add_child(title)

	var msg := Label.new()
	msg.text = "Dan lang da duoc giai phong!\nDiem: %d" % score
	msg.add_theme_font_size_override("font_size", 14)
	msg.add_theme_color_override("font_color", Color(0.85, 0.8, 0.65))
	msg.position = Vector2(90, 60)
	panel.add_child(msg)

	# Skill unlock
	var skill_title := Label.new()
	skill_title.text = "KY NANG MOI MO KHOA!"
	skill_title.add_theme_font_size_override("font_size", 16)
	skill_title.add_theme_color_override("font_color", Color(0.3, 0.9, 1.0))
	skill_title.position = Vector2(75, 110)
	panel.add_child(skill_title)

	var skill_desc := Label.new()
	skill_desc.text = "E — LOC KIEM\nXoay kiem tao loc cuon\ngay sat thuong xung quanh"
	skill_desc.add_theme_font_size_override("font_size", 13)
	skill_desc.add_theme_color_override("font_color", Color(1, 0.85, 0.4))
	skill_desc.position = Vector2(90, 140)
	panel.add_child(skill_desc)

	var next_lbl := Label.new()
	next_lbl.text = "Tiep theo: Man 2 — Duong Len Nui..."
	next_lbl.add_theme_font_size_override("font_size", 12)
	next_lbl.add_theme_color_override("font_color", Color(0.6, 0.55, 0.4))
	next_lbl.position = Vector2(70, 220)
	panel.add_child(next_lbl)

	var tw := create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.6)
	tw.tween_interval(5.0)
	tw.tween_callback(func():
		SceneManager.transition_to("res://scenes/levels/level2/level2_scene.tscn")
	)


func _game_over() -> void:
	_active = false
	_in_combat = false
	_hero.play_death()
	AudioManager.play_music(SfxGenerator.create_defeat_dirge(), 0.3, -2.0)
	var lbl := Label.new()
	lbl.text = "THAT BAI..."
	lbl.add_theme_font_size_override("font_size", 32)
	lbl.add_theme_color_override("font_color", Color(0.9, 0.2, 0.1))
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.set_anchors_preset(Control.PRESET_CENTER)
	lbl.offset_left = -150
	lbl.offset_right = 150
	lbl.modulate.a = 0.0
	ui_layer.add_child(lbl)
	var tw := create_tween()
	tw.tween_property(lbl, "modulate:a", 1.0, 0.8)
	tw.tween_interval(3.0)
	tw.tween_callback(func():
		get_tree().reload_current_scene()
	)


func _show_tutorial() -> void:
	var panel := ColorRect.new()
	panel.color = Color(0.02, 0.02, 0.02, 0.85)
	panel.size = Vector2(320, 220)
	panel.position = Vector2(30, 400)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(panel)

	var title := Label.new()
	title.text = "HUONG DAN"
	title.add_theme_font_size_override("font_size", 20)
	title.add_theme_color_override("font_color", Color(1, 0.85, 0.3))
	title.position = Vector2(110, 8)
	panel.add_child(title)

	var controls := [
		["A / D", "Di chuyen"],
		["Space", "Nhay"],
		["Enter / J", "Chem"],
		["F / K", "Luot (Dash)"],
		["Q", "Ky nang 1"],
		["E", "Ky nang 2"],
		["Click chuot", "Chem"],
	]
	for i in controls.size():
		var key_lbl := Label.new()
		key_lbl.text = controls[i][0]
		key_lbl.add_theme_font_size_override("font_size", 14)
		key_lbl.add_theme_color_override("font_color", Color(0.95, 0.7, 0.2))
		key_lbl.position = Vector2(15, 38 + i * 24)
		panel.add_child(key_lbl)

		var desc_lbl := Label.new()
		desc_lbl.text = controls[i][1]
		desc_lbl.add_theme_font_size_override("font_size", 14)
		desc_lbl.add_theme_color_override("font_color", Color(0.8, 0.75, 0.6, 0.8))
		desc_lbl.position = Vector2(150, 38 + i * 24)
		panel.add_child(desc_lbl)

	# Fade out after 5 seconds
	var tw := create_tween()
	tw.tween_interval(5.0)
	tw.tween_property(panel, "modulate:a", 0.0, 1.5)
	tw.tween_callback(panel.queue_free)


# ==========================================
# MAP BUILDING
# ==========================================

func _build_sky() -> void:
	var sky_far := bg_layer.get_node("SkyFar")
	var mountains := bg_layer.get_node("Mountains")
	var hills := bg_layer.get_node("Hills")
	var cloud_layer := bg_layer.get_node("Clouds")

	# Sky gradient (on far layer) — darker, moody
	var colors: Array[Color] = [
		Color(0.18, 0.28, 0.52),
		Color(0.25, 0.38, 0.58),
		Color(0.35, 0.48, 0.60),
		Color(0.50, 0.55, 0.52),
	]
	for i in colors.size():
		var band := ColorRect.new()
		band.size = Vector2(MAP_W * 3, MAP_H * 0.28)
		band.position = Vector2(-MAP_W, i * MAP_H * 0.22)
		band.color = colors[i]
		band.mouse_filter = Control.MOUSE_FILTER_IGNORE
		sky_far.add_child(band)

	# Sun with glow (on far layer)
	var sun := Polygon2D.new()
	var sun_pts := PackedVector2Array()
	for k in 24:
		sun_pts.append(Vector2(MAP_W * 0.75 + cos(TAU * k / 23.0) * 45, 80 + sin(TAU * k / 23.0) * 45))
	sun.polygon = sun_pts
	sun.color = Color(1.0, 0.95, 0.7, 0.9)
	sky_far.add_child(sun)
	# Sun glow
	var glow := Polygon2D.new()
	var glow_pts := PackedVector2Array()
	for k in 24:
		glow_pts.append(Vector2(MAP_W * 0.75 + cos(TAU * k / 23.0) * 80, 80 + sin(TAU * k / 23.0) * 80))
	glow.polygon = glow_pts
	glow.color = Color(1.0, 0.92, 0.6, 0.15)
	sky_far.add_child(glow)



	# Far mountains (on mountains layer — slow scroll)
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	for i in 5:
		var mx := rng.randf_range(-500, MAP_W + 200)
		var mw := rng.randf_range(500, 1000)
		var mh := rng.randf_range(180, 350)
		var mt := Polygon2D.new()
		mt.polygon = PackedVector2Array([
			Vector2(mx, GROUND_Y),
			Vector2(mx + mw * 0.2, GROUND_Y - mh * 0.6),
			Vector2(mx + mw * 0.35, GROUND_Y - mh * 0.85),
			Vector2(mx + mw * 0.45, GROUND_Y - mh),
			Vector2(mx + mw * 0.55, GROUND_Y - mh * 0.9),
			Vector2(mx + mw * 0.7, GROUND_Y - mh * 0.5),
			Vector2(mx + mw, GROUND_Y)])
		mt.color = Color(0.15 + i * 0.04, 0.22 + i * 0.04, 0.18 + i * 0.02, 0.25 + i * 0.08)
		mountains.add_child(mt)
		# Snow cap
		if mh > 250:
			var snow := Polygon2D.new()
			snow.polygon = PackedVector2Array([
				Vector2(mx + mw * 0.38, GROUND_Y - mh * 0.88),
				Vector2(mx + mw * 0.45, GROUND_Y - mh),
				Vector2(mx + mw * 0.52, GROUND_Y - mh * 0.92)])
			snow.color = Color(0.95, 0.95, 0.98, 0.4)
			mountains.add_child(snow)

	# Near hills (on hills layer — medium scroll)
	rng.seed = 77
	for i in 6:
		var hx := rng.randf_range(-200, MAP_W + 100)
		var hw := rng.randf_range(300, 600)
		var hh := rng.randf_range(60, 120)
		var hill := Polygon2D.new()
		var hill_pts := PackedVector2Array()
		hill_pts.append(Vector2(hx, GROUND_Y))
		for k in 12:
			var frac := float(k) / 11.0
			var y_off := sin(frac * PI) * hh
			hill_pts.append(Vector2(hx + frac * hw, GROUND_Y - y_off))
		hill_pts.append(Vector2(hx + hw, GROUND_Y))
		hill.polygon = hill_pts
		hill.color = Color(0.12 + i * 0.02, 0.28 + i * 0.03, 0.10, 0.35 + i * 0.05)
		hills.add_child(hill)

	# Clouds (on cloud layer)
	rng.seed = 55
	for i in 10:
		var cx := rng.randf_range(-300, MAP_W + 400)
		var cy := rng.randf_range(20, 160)
		for j in rng.randi_range(3, 6):
			var blob := Polygon2D.new()
			var bw := rng.randf_range(40, 110)
			var bh := rng.randf_range(15, 30)
			var ox := (j - 2) * bw * 0.4
			var pts := PackedVector2Array()
			for k in 12:
				pts.append(Vector2(cx + ox + cos(TAU * k / 11.0) * bw, cy + sin(TAU * k / 11.0) * bh))
			blob.polygon = pts
			blob.color = Color(1, 1, 1, rng.randf_range(0.25, 0.55))
			cloud_layer.add_child(blob)


func _update_parallax() -> void:
	var cam_x := player_node.position.x
	for child in bg_layer.get_children():
		if child.has_meta("parallax_factor"):
			var factor: float = child.get_meta("parallax_factor")
			child.position.x = -cam_x * factor


func _build_ground() -> void:
	# Ground texture from bg_ground.png
	var ground_tex := load("res://assets/backgrounds/bg_ground.png") as Texture2D
	if ground_tex:
		var tiles := ceili(MAP_W / ground_tex.get_width()) + 1
		for i in tiles:
			var sp := Sprite2D.new()
			sp.texture = ground_tex
			sp.position = Vector2(i * ground_tex.get_width(), GROUND_Y + ground_tex.get_height() * 0.5)
			sp.z_index = -1
			ground_layer.add_child(sp)
	else:
		# Fallback procedural ground
		var earth := Polygon2D.new()
		earth.polygon = PackedVector2Array([
			Vector2(0, GROUND_Y), Vector2(MAP_W, GROUND_Y),
			Vector2(MAP_W, MAP_H), Vector2(0, MAP_H)])
		earth.color = Color(0.30, 0.20, 0.10)
		ground_layer.add_child(earth)

	# Top soil with slight undulation
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var soil_pts := PackedVector2Array()
	for i in 80:
		var sx := float(i) / 79.0 * MAP_W
		var sy := GROUND_Y + sin(sx * 0.01) * 3.0 + sin(sx * 0.03) * 1.5
		soil_pts.append(Vector2(sx, sy))
	soil_pts.append(Vector2(MAP_W, GROUND_Y + 15))
	soil_pts.append(Vector2(0, GROUND_Y + 15))
	var topsoil := Polygon2D.new()
	topsoil.polygon = soil_pts
	topsoil.color = Color(0.40, 0.30, 0.16)
	ground_layer.add_child(topsoil)

	# Dirt path — lighter center
	var path := Polygon2D.new()
	var path_pts := PackedVector2Array()
	for i in 60:
		var px := float(i) / 59.0 * MAP_W
		var py := GROUND_Y + 1 + sin(px * 0.008 + 0.5) * 2.0
		path_pts.append(Vector2(px, py))
	for i in range(59, -1, -1):
		var px := float(i) / 59.0 * MAP_W
		var py := GROUND_Y + 10 + sin(px * 0.008 + 0.5) * 1.5
		path_pts.append(Vector2(px, py))
	path.polygon = path_pts
	path.color = Color(0.48, 0.38, 0.22, 0.6)
	ground_layer.add_child(path)

	# Scattered pebbles
	for i in 30:
		var px := rng.randf_range(20, MAP_W - 20)
		var py := GROUND_Y + rng.randf_range(2, 12)
		var pr := rng.randf_range(1.5, 4.0)
		var pebble := Polygon2D.new()
		var ppts := PackedVector2Array()
		for k in 6:
			var a := TAU * k / 5.0
			ppts.append(Vector2(px + cos(a) * pr * rng.randf_range(0.7, 1.0), py + sin(a) * pr * 0.7))
		pebble.polygon = ppts
		pebble.color = Color(rng.randf_range(0.35, 0.5), rng.randf_range(0.3, 0.4), rng.randf_range(0.2, 0.3), 0.5)
		ground_layer.add_child(pebble)

	# Grass tufts
	var gx := 0.0
	while gx < MAP_W:
		var tw_w := rng.randf_range(6, 14)
		var tw_h := rng.randf_range(5, 18)
		var gy := GROUND_Y + sin(gx * 0.01) * 3.0
		var tuft := Polygon2D.new()
		tuft.polygon = PackedVector2Array([
			Vector2(gx, gy + 1),
			Vector2(gx + tw_w * 0.2, gy - tw_h),
			Vector2(gx + tw_w * 0.35, gy - tw_h * 0.4),
			Vector2(gx + tw_w * 0.5, gy - tw_h * 0.9),
			Vector2(gx + tw_w * 0.7, gy - tw_h * 0.3),
			Vector2(gx + tw_w * 0.85, gy - tw_h * 0.7),
			Vector2(gx + tw_w, gy + 1)])
		tuft.color = Color(0.08, rng.randf_range(0.35, 0.58), 0.06, rng.randf_range(0.6, 0.85))
		ground_layer.add_child(tuft)
		gx += tw_w + rng.randf_range(1, 5)


func _update_ui() -> void:
	# HP bar
	var hp_ratio := clampf(player_hp / player_max_hp, 0.0, 1.0)
	hp_bar_fill.size.x = 200.0 * hp_ratio
	if hp_ratio > 0.5:
		hp_bar_fill.color = Color(0.2, 0.75, 0.15)
	elif hp_ratio > 0.25:
		hp_bar_fill.color = Color(0.9, 0.7, 0.1)
	else:
		hp_bar_fill.color = Color(0.85, 0.2, 0.1)
	# Combo
	if combo > 1:
		combo_label.text = "%d HIT!" % combo
	else:
		combo_label.text = ""
	# Score
	score_label.text = "Score: %d" % score

	# Skill cooldowns
	# Dash
	if _dash_cd > 0:
		var dash_ratio := _dash_cd / 2.0
		_skill_dash_fill.size.y = 42.0 * dash_ratio
		_skill_dash_fill.position.y = 42.0 * (1.0 - dash_ratio)
		_skill_dash_label.text = "%.1f" % _dash_cd
		_skill_dash_bg.modulate = Color(0.5, 0.5, 0.5, 0.85)
	else:
		_skill_dash_fill.size.y = 0
		_skill_dash_fill.position.y = 42
		_skill_dash_label.text = ""
		_skill_dash_bg.modulate = Color(1, 1, 1, 1)


func _build_environment() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 101

	# Trees — background decoration
	for i in 40:
		var tx := rng.randf_range(30, MAP_W - 30)
		_build_tree(tx, rng)

	# Rocks scattered on ground — đậm màu, giống đá thật
	for i in 20:
		var rx := rng.randf_range(50, MAP_W - 50)
		var rw := rng.randf_range(15, 40)
		var rh := rng.randf_range(10, 25)
		var rock := Polygon2D.new()
		rock.polygon = PackedVector2Array([
			Vector2(rx - rw * 0.5, GROUND_Y + 2),
			Vector2(rx - rw * 0.35, GROUND_Y - rh * 0.7),
			Vector2(rx - rw * 0.1, GROUND_Y - rh),
			Vector2(rx + rw * 0.2, GROUND_Y - rh * 0.85),
			Vector2(rx + rw * 0.45, GROUND_Y - rh * 0.4),
			Vector2(rx + rw * 0.5, GROUND_Y + 2)])
		var g := rng.randf_range(0.12, 0.24)
		rock.color = Color(g + 0.06, g * 0.75, g * 0.55, 1.0)
		decoration_layer.add_child(rock)
		# Highlight
		var hl := Polygon2D.new()
		hl.polygon = PackedVector2Array([
			Vector2(rx - rw * 0.2, GROUND_Y - rh * 0.6),
			Vector2(rx, GROUND_Y - rh * 0.95),
			Vector2(rx + rw * 0.15, GROUND_Y - rh * 0.7),
			Vector2(rx - rw * 0.05, GROUND_Y - rh * 0.45)])
		hl.color = Color(g + 0.1, g + 0.08, g + 0.05, 0.7)
		decoration_layer.add_child(hl)

	# Flowers
	for i in 30:
		var fx2 := rng.randf_range(20, MAP_W - 20)
		var stem := Polygon2D.new()
		stem.polygon = PackedVector2Array([Vector2(fx2, GROUND_Y), Vector2(fx2, GROUND_Y - rng.randf_range(8, 18)), Vector2(fx2 + 1, GROUND_Y - rng.randf_range(8, 18)), Vector2(fx2 + 1, GROUND_Y)])
		stem.color = Color(0.15, 0.4, 0.1, 0.6)
		decoration_layer.add_child(stem)
		var petal_colors := [Color(0.9, 0.3, 0.4, 0.7), Color(0.95, 0.85, 0.2, 0.7), Color(0.3, 0.5, 0.9, 0.7), Color(0.9, 0.5, 0.8, 0.7)]
		var pc: Color = petal_colors[rng.randi_range(0, 3)]
		var fy := GROUND_Y - rng.randf_range(10, 20)
		for pi in 5:
			var pa := TAU * pi / 5.0
			var pp := Polygon2D.new()
			var pr := rng.randf_range(2.5, 4.0)
			pp.polygon = PackedVector2Array([Vector2(fx2, fy), Vector2(fx2 + cos(pa) * pr, fy + sin(pa) * pr), Vector2(fx2 + cos(pa + 0.3) * pr * 0.5, fy + sin(pa + 0.3) * pr * 0.5)])
			pp.color = pc
			decoration_layer.add_child(pp)

	# Lanterns along path (zone 2-3)
	for i in 6:
		var lx := 1500.0 + i * 200.0
		var pole := Polygon2D.new()
		pole.polygon = PackedVector2Array([Vector2(lx - 1.5, GROUND_Y), Vector2(lx + 1.5, GROUND_Y), Vector2(lx + 1.5, GROUND_Y - 60), Vector2(lx - 1.5, GROUND_Y - 60)])
		pole.color = Color(0.35, 0.25, 0.12, 0.7)
		decoration_layer.add_child(pole)
		var lantern := Polygon2D.new()
		lantern.polygon = PackedVector2Array([
			Vector2(lx - 6, GROUND_Y - 55), Vector2(lx + 6, GROUND_Y - 55),
			Vector2(lx + 4, GROUND_Y - 68), Vector2(lx - 4, GROUND_Y - 68)])
		lantern.color = Color(0.9, 0.25, 0.1, 0.75)
		decoration_layer.add_child(lantern)

	# ═══ FOREGROUND — chỉ dưới mặt đất + vài cây tre tạo 3D ═══
	_build_foreground(rng)


func _build_foreground(rng: RandomNumberGenerator) -> void:
	# Lớp đất phía trước (procedural)
	var fg_ground := Polygon2D.new()
	fg_ground.polygon = PackedVector2Array([
		Vector2(-200, GROUND_Y + 3),
		Vector2(MAP_W + 200, GROUND_Y + 3),
		Vector2(MAP_W + 200, GROUND_Y + 60),
		Vector2(-200, GROUND_Y + 60)])
	fg_ground.color = Color(0.28, 0.18, 0.08, 0.35)
	fg_ground.z_index = 16
	fg_layer.add_child(fg_ground)

	# Large rocks scattered along the ground (foreground layer, z_index 15+)
	for i in 20:
		var rx := rng.randf_range(50, MAP_W - 50)
		var rw := rng.randf_range(20, 55)
		var rh := rng.randf_range(12, 35)
		var rock := Polygon2D.new()
		var base_y := GROUND_Y + rng.randf_range(5, 20)
		rock.polygon = PackedVector2Array([
			Vector2(rx - rw * 0.5, base_y),
			Vector2(rx - rw * 0.4, base_y - rh * 0.6),
			Vector2(rx - rw * 0.15, base_y - rh),
			Vector2(rx + rw * 0.1, base_y - rh * 0.9),
			Vector2(rx + rw * 0.35, base_y - rh * 0.5),
			Vector2(rx + rw * 0.5, base_y)])
		var grey := rng.randf_range(0.15, 0.30)
		rock.color = Color(grey + 0.05, grey * 0.8, grey * 0.6, 1.0)
		rock.z_index = 16
		fg_layer.add_child(rock)
		var hl := Polygon2D.new()
		hl.polygon = PackedVector2Array([
			Vector2(rx - rw * 0.25, base_y - rh * 0.7),
			Vector2(rx - rw * 0.05, base_y - rh * 0.95),
			Vector2(rx + rw * 0.1, base_y - rh * 0.8),
			Vector2(rx - rw * 0.1, base_y - rh * 0.55)])
		hl.color = Color(grey + 0.12, grey + 0.1, grey + 0.06, 0.7)
		hl.z_index = 16
		fg_layer.add_child(hl)

	# Vài cây tre foreground (semi-transparent) — tạo cảm giác 3D
	for i in 4:
		var bx := rng.randf_range(200, MAP_W - 200)
		var fg_grove := CombatVFX.BambooGrove.new()
		fg_grove.position = Vector2(bx, GROUND_Y + 8)
		fg_grove.grove_w = rng.randf_range(20, 40)
		fg_grove.num_stalks = rng.randi_range(2, 3)
		fg_grove.modulate = Color(1, 1, 1, 0.25)
		fg_grove.z_index = 16
		fg_layer.add_child(fg_grove)
	# Bụi cỏ nhỏ dưới mặt đất
	for i in 20:
		var bx := rng.randf_range(20, MAP_W - 20)
		var bw := rng.randf_range(15, 35)
		var bh := rng.randf_range(8, 18)
		var bush := Polygon2D.new()
		var by := GROUND_Y + rng.randf_range(5, 15)
		var bush_pts := PackedVector2Array()
		bush_pts.append(Vector2(bx - bw * 0.5, by))
		for k in 6:
			var t := float(k) / 5.0
			bush_pts.append(Vector2(bx - bw * 0.5 + t * bw, by - bh * sin(t * PI) * rng.randf_range(0.6, 1.0)))
		bush_pts.append(Vector2(bx + bw * 0.5, by))
		bush.polygon = bush_pts
		var g := rng.randf_range(0.12, 0.28)
		bush.color = Color(g * 0.4, g, g * 0.3, 0.4)
		bush.z_index = 16
		fg_layer.add_child(bush)


# ==========================================
# FALLING ROCKS SYSTEM
# ==========================================

func _spawn_falling_rock() -> void:
	# Đá rơi từ phía trên bên phải, hướng sang trái
	var target_x := player_node.position.x + randf_range(-100, 150)
	var rock_size := randf_range(15, 45)  # to nhỏ khác nhau
	
	# Vị trí bắt đầu: trên cao bên phải
	var start_x := target_x + randf_range(200, 400)
	var start_y := -100.0
	
	# ═══ PHA 1: CẢNH BÁO ═══
	# Rung nhẹ màn hình báo hiệu
	_shake(1.5, 0.2)
	
	# Hiện vùng cảnh báo trên mặt đất
	var warning := Node2D.new()
	warning.z_index = 50
	effects_layer.add_child(warning)
	
	# Vạch đỏ nhấp nháy tại vị trí sẽ rơi
	var warn_circle := Polygon2D.new()
	var warn_pts := PackedVector2Array()
	for k in 16:
		var a := TAU * k / 15.0
		warn_pts.append(Vector2(target_x + cos(a) * rock_size * 0.8, GROUND_Y - 2 + sin(a) * rock_size * 0.25))
	warn_circle.polygon = warn_pts
	warn_circle.color = Color(1, 0.2, 0.1, 0.5)
	warning.add_child(warn_circle)
	
	# Text cảnh báo "⚠"
	var warn_lbl := Label.new()
	warn_lbl.text = "⚠ SẠT LỞ ĐÁ!"
	warn_lbl.add_theme_font_size_override("font_size", 16)
	warn_lbl.add_theme_color_override("font_color", Color(1, 0.3, 0.1))
	warn_lbl.position = Vector2(target_x - 55, GROUND_Y - 45)
	warn_lbl.z_index = 55
	warning.add_child(warn_lbl)
	
	# Nhấp nháy cảnh báo
	var blink_tw := create_tween()
	blink_tw.set_loops(4)
	blink_tw.tween_property(warn_circle, "modulate:a", 0.2, 0.15)
	blink_tw.tween_property(warn_circle, "modulate:a", 1.0, 0.15)
	
	# ═══ PHA 2: ĐÁ RƠI (sau 1.2s) ═══
	var delay_tw := create_tween()
	delay_tw.tween_interval(1.2)
	delay_tw.tween_callback(func():
		# Xóa cảnh báo
		warning.queue_free()
		
		# Tạo đá node
		var rock_node := Polygon2D.new()
		var rw := rock_size
		var rh := rock_size * randf_range(0.7, 1.0)
		rock_node.polygon = PackedVector2Array([
			Vector2(-rw * 0.5, rh * 0.3),
			Vector2(-rw * 0.4, -rh * 0.4),
			Vector2(-rw * 0.1, -rh * 0.5),
			Vector2(rw * 0.2, -rh * 0.45),
			Vector2(rw * 0.45, -rh * 0.1),
			Vector2(rw * 0.5, rh * 0.3),
			Vector2(rw * 0.1, rh * 0.5),
			Vector2(-rw * 0.3, rh * 0.45)])
		var g := randf_range(0.12, 0.22)
		rock_node.color = Color(g + 0.08, g * 0.75, g * 0.55, 1.0)
		rock_node.position = Vector2(start_x, start_y)
		rock_node.z_index = 20
		effects_layer.add_child(rock_node)
		
		# Highlight trên đá
		var hl := Polygon2D.new()
		hl.polygon = PackedVector2Array([
			Vector2(-rw * 0.15, -rh * 0.4),
			Vector2(rw * 0.1, -rh * 0.42),
			Vector2(rw * 0.15, -rh * 0.2),
			Vector2(-rw * 0.1, -rh * 0.2)])
		hl.color = Color(g + 0.18, g + 0.15, g + 0.08, 0.9)
		rock_node.add_child(hl)
		
		_falling_rocks.append({
			"node": rock_node,
			"x": start_x,
			"y": start_y,
			"vel_x": randf_range(-250, -150),  # bay sang trái
			"vel_y": randf_range(350, 550),     # rơi xuống
			"size": rock_size,
			"target_x": target_x,
			"landed": false
		})
	)


func _do_falling_rocks(delta: float) -> void:
	if not _rocks_active:
		return
	
	# Spawn timer
	_rock_spawn_timer -= delta
	if _rock_spawn_timer <= 0:
		_rock_spawn_timer = randf_range(2.5, 5.0)
		_spawn_falling_rock()
	
	# Update rocks
	var to_remove: Array[int] = []
	for i in _falling_rocks.size():
		var rock: Dictionary = _falling_rocks[i]
		if rock["landed"]:
			continue
		
		# Gravity + movement
		rock["vel_y"] = float(rock["vel_y"]) + 400.0 * delta
		rock["x"] = float(rock["x"]) + float(rock["vel_x"]) * delta
		rock["y"] = float(rock["y"]) + float(rock["vel_y"]) * delta
		
		var rock_node: Polygon2D = rock["node"]
		rock_node.position = Vector2(float(rock["x"]), float(rock["y"]))
		rock_node.rotation += delta * 3.0  # xoay khi rơi
		
		# Kiểm tra chạm đất
		if float(rock["y"]) >= GROUND_Y:
			rock["landed"] = true
			rock["y"] = GROUND_Y
			rock_node.position.y = GROUND_Y
			rock_node.rotation = 0
			
			# ═══ IMPACT: rung nhẹ + bụi ═══
			var impact_strength := float(rock["size"]) / 45.0
			_shake(2.0 * impact_strength, 0.12)
			AudioManager.play_sfx(SfxGenerator.create_enemy_death(), -4.0)
			
			# Bụi đất bắn tung
			for di in 8:
				var dust := Polygon2D.new()
				var ds := randf_range(3, 7)
				var dust_pts := PackedVector2Array()
				for dk in 6:
					var da := TAU * dk / 5.0
					dust_pts.append(Vector2(cos(da) * ds, sin(da) * ds))
				dust.polygon = dust_pts
				dust.color = Color(0.4, 0.3, 0.2, 0.6)
				dust.position = Vector2(float(rock["x"]) + randf_range(-20, 20), GROUND_Y)
				dust.z_index = 25
				effects_layer.add_child(dust)
				var dtw := create_tween()
				dtw.tween_property(dust, "position", dust.position + Vector2(randf_range(-40, 40), randf_range(-50, -15)), 0.4)
				dtw.parallel().tween_property(dust, "modulate:a", 0.0, 0.5)
				dtw.tween_callback(dust.queue_free)
			
			# Kiểm tra đá trúng player
			var dx_player := absf(float(rock["x"]) - player_node.position.x)
			if dx_player < float(rock["size"]) * 0.6:
				player_hp -= 25.0 + float(rock["size"]) * 0.5
				_hero.play_hit()
				_shake(5.0, 0.15)
				_spawn_blood(player_node.position + Vector2(0, -25), 8)
				if player_hp <= 0:
					player_hp = 0
					_game_over()
			
			# Kiểm tra đá trúng enemy
			for en in enemy_container.get_children():
				if not en.has_meta("alive") or not (en.get_meta("alive") as bool):
					continue
				var dx_en := absf(float(rock["x"]) - en.position.x)
				if dx_en < float(rock["size"]) * 0.6:
					_dmg_enemy(en, 999)  # Đá rơi trúng = chết
			
			# Đặt đá trên mặt đất — có thể chạm và trèo qua
			rock_node.position.y = GROUND_Y - float(rock["size"]) * 0.3
			rock_node.rotation = 0
			_ground_rocks.append({"x": float(rock["x"]), "size": float(rock["size"]), "node": rock_node})
			to_remove.append(i)
	
	# Xóa đá đã xử lý
	for i in range(to_remove.size() - 1, -1, -1):
		_falling_rocks.remove_at(to_remove[i])


func _build_tree(x: float, rng: RandomNumberGenerator) -> void:
	var th := rng.randf_range(70, 150)
	# Trunk (thicker)
	var tw2 := rng.randf_range(3.5, 6.0)
	var trunk := Polygon2D.new()
	trunk.polygon = PackedVector2Array([
		Vector2(x - tw2, GROUND_Y), Vector2(x + tw2, GROUND_Y),
		Vector2(x + tw2 * 0.6, GROUND_Y - th), Vector2(x - tw2 * 0.6, GROUND_Y - th)])
	trunk.color = Color(rng.randf_range(0.25, 0.35), rng.randf_range(0.15, 0.22), rng.randf_range(0.06, 0.12), 0.75)
	decoration_layer.add_child(trunk)
	# Roots
	for ri in rng.randi_range(1, 3):
		var rd := rng.randf_range(-1, 1)
		var root := Polygon2D.new()
		root.polygon = PackedVector2Array([Vector2(x + rd * tw2, GROUND_Y), Vector2(x + rd * tw2 * 2.5, GROUND_Y + 3), Vector2(x + rd * tw2 * 2, GROUND_Y + 5), Vector2(x + rd * tw2 * 0.5, GROUND_Y + 2)])
		root.color = trunk.color
		decoration_layer.add_child(root)
	# Canopy layers — rounded ellipses
	for ci in rng.randi_range(2, 4):
		var cw := rng.randf_range(22, 50) * (1.0 - ci * 0.1)
		var ch := cw * rng.randf_range(0.5, 0.8)
		var cy := GROUND_Y - th - ch * 0.3 + ci * 8
		var canopy := Polygon2D.new()
		var cpts := PackedVector2Array()
		for k in 16:
			var a := TAU * k / 15.0
			cpts.append(Vector2(x + cos(a) * cw, cy + sin(a) * ch))
		canopy.polygon = cpts
		canopy.color = Color(0.06 + ci * 0.02, rng.randf_range(0.30, 0.55), 0.05, rng.randf_range(0.4, 0.7))
		decoration_layer.add_child(canopy)


# ==========================================
# HELPERS
# ==========================================

func _make_ellipse_tex(col: Color, w: int, h: int) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var cx := w / 2.0
	var cy := h / 2.0
	for y in h:
		for x in w:
			var dx := (x - cx) / cx
			var dy := (y - cy) / cy
			if dx * dx + dy * dy <= 1.0:
				img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)
