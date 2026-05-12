class_name CombatVFX
## VFX + Map Visuals + Animated Characters cho 2.5D Side-Scrolling Combat
## Nh Trn chng Mng Nguyn  th k 13
## Characters: v procedural vi body parts animated


# 
# ANIMATED CHARACTERS  B xng + v tng phn
# 


## ═══ Adventurer Player (Player) — Sprite-based ═══
## Uses FREE_Adventurer 2D Pixel Art spritesheets.
## Maintains the same public API as the original DaiVietWarrior so all level
## scripts continue to work without modification.
##
## Spritesheet format (all sheets): 768 × 80 px, 8 frames × 96 px wide.
## Origin (0,0) is at the character's FEET — sprite is drawn upward.
class AdventurerPlayer extends Node2D:
	# ── Public API (same as original DaiVietWarrior) ──
	var facing_right := true
	var anim_state   := "idle"
	var sword_tip_pos  := Vector2.ZERO
	var sword_hand_pos := Vector2.ZERO

	# ── Internal ──
	var _sprite: AnimatedSprite2D
	var _frames: SpriteFrames
	var _t        := 0.0
	var _combo    := 1
	var _hit_flash := 0.0  # seconds remaining for hit flash

	const FRAME_W    := 96
	const FRAME_H    := 80
	const NUM_FRAMES := 8
	# Asset base path inside res://
	const ASSET_BASE := "res://assets/FREE_Adventurer 2D Pixel Art/Sprites"

	func _ready() -> void:
		_build_frames()
		_sprite = AnimatedSprite2D.new()
		_sprite.sprite_frames = _frames
		# Offset: sprite center is at 40px from top.
		# Frames have transparent padding at bottom; shift up by ~20px (less than half)
		# to place the visible feet on the ground line.
		_sprite.offset = Vector2(0, -18)
		# Nearest-neighbour filter → crisp pixel art at any scale.
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.animation_finished.connect(_on_anim_finished)
		add_child(_sprite)
		_sprite.play("idle")
		# Estimate sword positions (used by slash VFX in level scripts)
		_update_sword_positions()

	func _build_frames() -> void:
		_frames = SpriteFrames.new()
		_frames.remove_animation("default")

		# Helper: add an animation from a spritesheet PNG
		var _add = func(anim_name: String, path: String, fps: float, loop: bool) -> void:
			_frames.add_animation(anim_name)
			_frames.set_animation_speed(anim_name, fps)
			_frames.set_animation_loop(anim_name, loop)
			var tex: Texture2D = load(path)
			if tex == null:
				push_error("AdventurerPlayer: cannot load " + path)
				return
			for i in NUM_FRAMES:
				var atlas := AtlasTexture.new()
				atlas.atlas = tex
				atlas.region = Rect2(i * FRAME_W, 0, FRAME_W, FRAME_H)
				_frames.add_frame(anim_name, atlas)

		# idle — right & left (mirrored at runtime)
		_add.call("idle",          ASSET_BASE + "/IDLE/idle_right.png",    8.0, true)
		_add.call("idle_left",     ASSET_BASE + "/IDLE/idle_left.png",     8.0, true)
		# run
		_add.call("run",           ASSET_BASE + "/RUN/run_right.png",     10.0, true)
		_add.call("run_left",      ASSET_BASE + "/RUN/run_left.png",      10.0, true)
		# attack (combo 1 & skill_q use attack1; combo 3 / skill_e use attack2)
		_add.call("attack1",       ASSET_BASE + "/ATTACK 1/attack1_right.png", 14.0, false)
		_add.call("attack1_left",  ASSET_BASE + "/ATTACK 1/attack1_left.png",  14.0, false)
		_add.call("attack2",       ASSET_BASE + "/ATTACK 2/attack2_right.png", 14.0, false)
		_add.call("attack2_left",  ASSET_BASE + "/ATTACK 2/attack2_left.png",  14.0, false)
		# jump re-uses run frames (no dedicated jump sheet)
		_add.call("jump",          ASSET_BASE + "/RUN/run_right.png",     10.0, false)
		_add.call("jump_left",     ASSET_BASE + "/RUN/run_left.png",      10.0, false)

	# ── Called every frame ──
	func _process(d: float) -> void:
		_t += d
		if _sprite == null:
			return
		# Hit-flash: tint red while flashing
		if _hit_flash > 0.0:
			_hit_flash -= d
			var blink := fmod(_t * 18.0, 2.0) < 1.0
			_sprite.modulate = Color(1.5, 0.5, 0.4) if blink else Color.WHITE
		else:
			_sprite.modulate = Color.WHITE
		_update_sprite_animation()
		_update_sword_positions()

	func _update_sprite_animation() -> void:
		# Choose animation name based on anim_state + facing direction
		if _sprite == null:
			return
		var anim := _resolve_anim(anim_state)
		if _sprite.animation != anim:
			_sprite.play(anim)

	func _resolve_anim(state: String) -> String:
		var suffix := "" if facing_right else "_left"
		match state:
			"run":
				return "run" + suffix
			"attack", "attack1":
				return "attack1" + suffix
			"attack2":
				return "attack2" + suffix
			"jump":
				return "jump" + suffix
			_:  # idle, hit, death → idle sheet
				return "idle" + suffix

	func _update_sword_positions() -> void:
		# Approximate sword hand & tip in local space relative to player feet (origin).
		# These are used by level scripts to spawn the slash VFX at the right spot.
		var fx := 1.0 if facing_right else -1.0
		sword_hand_pos = Vector2(fx * 20.0, -35.0)
		sword_tip_pos  = Vector2(fx * 48.0, -28.0)

	func _on_anim_finished() -> void:
		# After a non-looping animation ends, return to idle
		match anim_state:
			"attack", "attack1", "attack2", "jump":
				anim_state = "idle"

	# ── Public methods (same signatures as DaiVietWarrior) ──

	func play_attack(combo_hit: int = 1) -> void:
		_combo = combo_hit
		# Combo 3 / skill_e → use attack2 sheet for visual variety
		anim_state = "attack2" if combo_hit >= 3 else "attack"
		_update_sprite_animation()
		# Return to idle after animation finishes (handled by _on_anim_finished)
		# Also schedule a tween so the level script's anim_state == "idle" check works
		var tw := create_tween()
		tw.tween_interval(float(NUM_FRAMES) / 14.0)
		tw.tween_callback(func():
			anim_state = "idle"
		)

	func play_skill_q() -> void:
		play_attack(2)

	func play_skill_e() -> void:
		play_attack(3)

	func play_dash() -> void:
		anim_state = "attack"
		_update_sprite_animation()

	func play_hit() -> void:
		_hit_flash = 0.22  # flash duration

	func play_death() -> void:
		anim_state = "death"
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 1.2)

	func play_jump() -> void:
		anim_state = "jump"
		_update_sprite_animation()

	func play_land() -> void:
		anim_state = "idle"
		_update_sprite_animation()


## ═══ Tướng Quân Tây Sơn (Player) ═══
## Uses TuongQuan separated PNG spritesheets.
## flip_h for left/right direction.
class TaySonWarrior extends Node2D:
	var facing_right := true
	var anim_state   := "idle"
	var sword_tip_pos  := Vector2.ZERO
	var sword_hand_pos := Vector2.ZERO

	var _sprite: AnimatedSprite2D
	var _frames: SpriteFrames
	var _t        := 0.0
	var _combo    := 1
	var _hit_flash := 0.0

	const TQ_FRAME_W    := 128
	const TQ_FRAME_H    := 128
	const TQ_BASE       := "res://assets/TuongQuan"

	func _ready() -> void:
		_build_frames()
		_sprite = AnimatedSprite2D.new()
		_sprite.sprite_frames = _frames
		_sprite.offset = Vector2(0, -50)
		_sprite.scale = Vector2(1.0, 1.0)
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_sprite.animation_finished.connect(_on_anim_finished)
		add_child(_sprite)
		_sprite.play("idle")
		_update_sword_positions()

	func _build_frames() -> void:
		_frames = SpriteFrames.new()
		_frames.remove_animation("default")
		var _add = func(anim_name: String, path: String, num_frames: int, fps: float, loop: bool) -> void:
			_frames.add_animation(anim_name)
			_frames.set_animation_speed(anim_name, fps)
			_frames.set_animation_loop(anim_name, loop)
			var tex: Texture2D = load(path)
			if tex == null:
				push_error("TuongQuan: cannot load " + path)
				return
			for i in num_frames:
				var atlas := AtlasTexture.new()
				atlas.atlas = tex
				atlas.region = Rect2(i * TQ_FRAME_W, 0, TQ_FRAME_W, TQ_FRAME_H)
				_frames.add_frame(anim_name, atlas)
		_add.call("idle",    TQ_BASE + "/idle.png",    1, 1.0,  true)
		_add.call("run",     TQ_BASE + "/run.png",     4, 5.0,  true)
		_add.call("attack1", TQ_BASE + "/attack1.png", 6, 12.0, false)
		_add.call("attack2", TQ_BASE + "/attack2.png", 6, 12.0, false)
		_add.call("attack3", TQ_BASE + "/attack3.png", 6, 13.0, false)
		_add.call("attack4", TQ_BASE + "/attack4.png", 6, 12.0, false)
		_add.call("attack5", TQ_BASE + "/attack5.png", 6, 14.0, false)
		_add.call("skill",   TQ_BASE + "/skill.png",   8, 16.0, false)
		_add.call("dash",    TQ_BASE + "/dash.png",    6, 16.0, false)
		_add.call("death",   TQ_BASE + "/death.png",   6, 6.0,  false)
		_add.call("jump",    TQ_BASE + "/run.png",     4, 5.0,  false)

	func _process(d: float) -> void:
		_t += d
		if _sprite == null:
			return
		if _hit_flash > 0.0:
			_hit_flash -= d
			var blink := fmod(_t * 18.0, 2.0) < 1.0
			_sprite.modulate = Color(1.5, 0.5, 0.4) if blink else Color.WHITE
		else:
			_sprite.modulate = Color.WHITE

		if anim_state == "idle" and _sprite:
			var breath := sin(_t * 2.5) * 0.008
			_sprite.scale = Vector2(1.0, 1.0 + breath)
			_sprite.position.y = 0.0
			_sprite.rotation = 0.0
		else:
			_sprite.scale = Vector2(1.0, 1.0)
			_sprite.position.y = 0.0
			_sprite.rotation = 0.0
		_update_sprite_animation()
		_update_sword_positions()

	func _update_sprite_animation() -> void:
		if _sprite == null:
			return
		var anim := _resolve_anim(anim_state)
		if _sprite.animation != anim:
			_sprite.play(anim)

	func _resolve_anim(state: String) -> String:
		match state:
			"run":
				return "run"
			"attack", "attack1":
				return "attack1"
			"attack2":
				return "attack2"
			"attack3":
				return "attack3"
			"attack4":
				return "attack4"
			"attack5":
				return "attack5"
			"skill":
				return "skill"
			"dash":
				return "dash"
			"jump":
				return "jump"
			"death":
				return "death"
			_:
				return "idle"

	func _update_sword_positions() -> void:
		var fx := 1.0 if facing_right else -1.0
		sword_hand_pos = Vector2(fx * 20.0, -35.0)
		sword_tip_pos  = Vector2(fx * 42.0, -30.0)
		if _sprite:
			_sprite.flip_h = not facing_right

	var _attack_combo_index := 0  # 0-4, xoay vòng 5 kiểu đánh
	const ATTACK_ANIMS := ["attack1", "attack2", "attack3", "attack4", "attack5"]

	func _on_anim_finished() -> void:
		match anim_state:
			"attack", "attack1", "attack2", "attack3", "attack4", "attack5", "skill", "dash", "jump":
				anim_state = "idle"

	func play_attack(combo_hit: int = 1) -> void:
		_combo = combo_hit
		# Mỗi lần ấn đánh = 1 kiểu khác nhau, xoay vòng 5 kiểu
		var atk_name: String = ATTACK_ANIMS[_attack_combo_index]
		_attack_combo_index = (_attack_combo_index + 1) % ATTACK_ANIMS.size()
		anim_state = atk_name
		_update_sprite_animation()

		var dir_x := 1.0 if facing_right else -1.0
		var slash_type := (combo_hit - 1) % 5  # 5 kiểu chém

		# ── Lao tới khi chém ──
		var lunge := 3.0 + slash_type * 0.5
		var tw := create_tween()
		tw.tween_property(_sprite, "position:x", dir_x * lunge, 0.1).set_ease(Tween.EASE_IN)
		tw.tween_property(_sprite, "position:x", 0.0, 0.25).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func():
			anim_state = "idle"
		)

		# ── Tạo vệt chém theo kiểu ──
		var stw := create_tween()
		stw.tween_interval(0.06)
		stw.tween_callback(func():
			var sn := Node2D.new()
			sn.position = Vector2(dir_x * 10, -28)
			sn.z_index = 10
			add_child(sn)

			match slash_type:
				0:
					# ═══ Kiểu 1: Chém chéo từ trên xuống ╲ ═══
					var line := Line2D.new()
					line.width = 3.5
					line.default_color = Color(1, 1, 1, 0.8)
					line.width_curve = Curve.new()
					line.width_curve.add_point(Vector2(0, 1.0))
					line.width_curve.add_point(Vector2(0.5, 0.7))
					line.width_curve.add_point(Vector2(1.0, 0.1))
					for k in 10:
						var t := float(k) / 9.0
						var a := -PI * 0.35 + PI * 0.65 * t
						line.add_point(Vector2(cos(a) * (22 + t * 6) * dir_x, sin(a) * (22 + t * 6)))
					sn.add_child(line)

				1:
					# ═══ Kiểu 2: Chém ngang → ═══
					var line := Line2D.new()
					line.width = 4.0
					line.default_color = Color(0.9, 0.95, 1.0, 0.85)
					line.width_curve = Curve.new()
					line.width_curve.add_point(Vector2(0, 0.3))
					line.width_curve.add_point(Vector2(0.3, 1.0))
					line.width_curve.add_point(Vector2(1.0, 0.05))
					for k in 10:
						var t := float(k) / 9.0
						var x := t * 30.0 * dir_x
						var y := sin(t * PI) * -3.0  # cong nhẹ lên
						line.add_point(Vector2(x, y))
					sn.add_child(line)

				2:
					# ═══ Kiểu 3: Chém chéo ngược từ dưới lên ╱ ═══
					var line := Line2D.new()
					line.width = 3.0
					line.default_color = Color(1.0, 0.95, 0.8, 0.8)
					line.width_curve = Curve.new()
					line.width_curve.add_point(Vector2(0, 0.8))
					line.width_curve.add_point(Vector2(0.6, 1.0))
					line.width_curve.add_point(Vector2(1.0, 0.15))
					for k in 10:
						var t := float(k) / 9.0
						var a := PI * 0.55 - PI * 0.65 * t  # ngược hướng
						line.add_point(Vector2(cos(a) * (20 + t * 8) * dir_x, sin(a) * (20 + t * 8)))
					sn.add_child(line)

				3:
					# ═══ Kiểu 4: Chém chữ X ═══
					for cross_i in 2:
						var line := Line2D.new()
						line.width = 2.8
						line.default_color = Color(1, 0.9, 0.7, 0.75)
						line.width_curve = Curve.new()
						line.width_curve.add_point(Vector2(0, 0.6))
						line.width_curve.add_point(Vector2(0.5, 1.0))
						line.width_curve.add_point(Vector2(1.0, 0.1))
						var start_a := -PI * 0.3 if cross_i == 0 else PI * 0.3
						var end_a := PI * 0.55 if cross_i == 0 else -PI * 0.55
						for k in 8:
							var t := float(k) / 7.0
							var a := start_a + (end_a - start_a) * t
							var r := 18.0 + t * 8.0
							line.add_point(Vector2(cos(a) * r * dir_x, sin(a) * r))
						sn.add_child(line)

				4:
					# ═══ Kiểu 5: Chém xoáy tròn ═══
					var line := Line2D.new()
					line.width = 3.2
					line.default_color = Color(1.0, 0.85, 0.6, 0.8)
					line.width_curve = Curve.new()
					line.width_curve.add_point(Vector2(0, 0.2))
					line.width_curve.add_point(Vector2(0.4, 1.0))
					line.width_curve.add_point(Vector2(1.0, 0.05))
					for k in 16:
						var t := float(k) / 15.0
						var a := -PI * 0.5 + PI * 1.5 * t  # gần tròn 270°
						var r := 14.0 + t * 12.0
						line.add_point(Vector2(cos(a) * r * dir_x, sin(a) * r))
					sn.add_child(line)

			# ── Tia lửa (spark) ──
			var spark_count := 3 if slash_type < 3 else 5
			var spark_colors := [
				Color(1, 0.95, 0.7, 0.7),   # trắng vàng
				Color(0.8, 0.9, 1.0, 0.7),  # trắng xanh
				Color(1.0, 0.85, 0.6, 0.7), # vàng cam
				Color(1.0, 0.7, 0.4, 0.75), # cam
				Color(1.0, 0.8, 0.5, 0.7),  # vàng
			]
			var s_col: Color = spark_colors[slash_type]
			for si in spark_count:
				var spark := Polygon2D.new()
				var sx := dir_x * (15.0 + randf() * 14.0)
				var sy := randf_range(-12, 12)
				var s_size := 2.0 + randf() * 1.5
				spark.polygon = PackedVector2Array([
					Vector2(sx, sy - s_size),
					Vector2(sx + dir_x * (s_size + 1), sy),
					Vector2(sx, sy + s_size),
					Vector2(sx - dir_x * 1, sy)])
				spark.color = s_col
				sn.add_child(spark)

			# Fade nhanh
			var ftw := create_tween()
			ftw.tween_property(sn, "modulate:a", 0.0, 0.13)
			ftw.tween_callback(sn.queue_free)
		)

	func play_skill_q() -> void:
		play_attack(2)

	func play_skill_e() -> void:
		anim_state = "skill"
		_update_sprite_animation()
		var dir_x := 1.0 if facing_right else -1.0
		var skill_duration := 8.0 / 16.0  # 8 frames @ 16fps

		# ── Lướt tới (dash forward) ──
		var dash_dist := 25.0
		var tw := create_tween()
		tw.tween_property(_sprite, "position:x", dir_x * dash_dist, skill_duration * 0.6).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(_sprite, "position:x", 0.0, skill_duration * 0.4).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func():
			anim_state = "idle"
		)

		# ── Bóng afterimage (3 bóng mờ dần) ──
		for si in 3:
			var shadow_tw := create_tween()
			shadow_tw.tween_interval(0.04 + si * 0.06)  # mỗi bóng delay thêm
			shadow_tw.tween_callback(func():
				var shadow := AnimatedSprite2D.new()
				shadow.sprite_frames = _frames
				shadow.animation = "skill"
				shadow.frame = _sprite.frame if _sprite else si
				shadow.offset = Vector2(0, -50)
				shadow.scale = Vector2(1.0, 1.0)
				shadow.flip_h = not facing_right
				shadow.pause()
				shadow.modulate = Color(0.3, 0.5, 1.0, 0.6 - si * 0.15)  # xanh dương mờ dần
				shadow.position = Vector2(_sprite.position.x - dir_x * (si + 1) * 8, 0)
				shadow.z_index = -1
				add_child(shadow)
				# Fade bóng ra
				var fade_tw := create_tween()
				fade_tw.tween_property(shadow, "modulate:a", 0.0, 0.25)
				fade_tw.tween_callback(shadow.queue_free)
			)

		# ── Vệt chém ngang xuyên qua (horizontal slash trail) ──
		var slash_tw := create_tween()
		slash_tw.tween_interval(skill_duration * 0.3)
		slash_tw.tween_callback(func():
			var slash_node := Node2D.new()
			slash_node.position = Vector2(dir_x * 5, -30)
			slash_node.z_index = 15
			add_child(slash_node)

			# Vệt chém chính - đường ngang dài
			var main_line := Line2D.new()
			main_line.width = 5.0
			main_line.default_color = Color(0.7, 0.85, 1.0, 0.9)  # xanh sáng
			main_line.width_curve = Curve.new()
			main_line.width_curve.add_point(Vector2(0, 0.1))
			main_line.width_curve.add_point(Vector2(0.2, 0.8))
			main_line.width_curve.add_point(Vector2(0.5, 1.0))
			main_line.width_curve.add_point(Vector2(1.0, 0.02))
			for k in 20:
				var t := float(k) / 19.0
				var x := t * 50.0 * dir_x
				var y := sin(t * PI * 0.3) * -2.0  # hơi cong nhẹ
				main_line.add_point(Vector2(x, y))
			slash_node.add_child(main_line)

			# Vệt phụ - mỏng hơn, offset nhẹ
			var sub_line := Line2D.new()
			sub_line.width = 2.5
			sub_line.default_color = Color(1.0, 1.0, 1.0, 0.6)
			sub_line.width_curve = Curve.new()
			sub_line.width_curve.add_point(Vector2(0, 0.05))
			sub_line.width_curve.add_point(Vector2(0.3, 1.0))
			sub_line.width_curve.add_point(Vector2(1.0, 0.0))
			for k in 15:
				var t := float(k) / 14.0
				var x := t * 45.0 * dir_x
				var y := sin(t * PI * 0.5) * 3.0 - 3.0
				sub_line.add_point(Vector2(x, y))
			slash_node.add_child(sub_line)

			# Tia lửa năng lượng dọc đường chém
			for sp_i in 6:
				var spark := Polygon2D.new()
				var sx := dir_x * (8.0 + sp_i * 7.0 + randf() * 4.0)
				var sy := randf_range(-8, 5)
				var s_sz := 1.5 + randf() * 2.0
				spark.polygon = PackedVector2Array([
					Vector2(sx, sy - s_sz),
					Vector2(sx + dir_x * (s_sz + 2), sy),
					Vector2(sx, sy + s_sz * 0.7),
					Vector2(sx - dir_x * 1.5, sy)])
				spark.color = Color(0.8, 0.9, 1.0, 0.8)
				slash_node.add_child(spark)

			# Flash trắng nhẹ tại điểm chạm
			var flash := Polygon2D.new()
			var fx := dir_x * 35.0
			flash.polygon = PackedVector2Array([
				Vector2(fx - 4, -6), Vector2(fx + 4, -6),
				Vector2(fx + 4, 6), Vector2(fx - 4, 6)])
			flash.color = Color(1, 1, 1, 0.7)
			slash_node.add_child(flash)

			# Fade nhanh tất cả
			var ftw := create_tween()
			ftw.tween_property(slash_node, "modulate:a", 0.0, 0.18)
			ftw.tween_callback(slash_node.queue_free)
		)

	func play_dash() -> void:
		anim_state = "dash"
		_update_sprite_animation()
		var dir_x := 1.0 if facing_right else -1.0

		# Lướt nhanh
		var tw := create_tween()
		tw.tween_property(_sprite, "position:x", dir_x * 15.0, 0.15).set_ease(Tween.EASE_IN)
		tw.tween_property(_sprite, "position:x", 0.0, 0.2).set_ease(Tween.EASE_OUT)
		tw.tween_callback(func():
			anim_state = "idle"
		)

		# Bóng afterimage cho dash (2 bóng nhẹ)
		for si in 2:
			var stw := create_tween()
			stw.tween_interval(0.04 + si * 0.05)
			stw.tween_callback(func():
				var shadow := AnimatedSprite2D.new()
				shadow.sprite_frames = _frames
				shadow.animation = "dash"
				shadow.frame = _sprite.frame if _sprite else si
				shadow.offset = Vector2(0, -50)
				shadow.scale = Vector2(1.0, 1.0)
				shadow.flip_h = not facing_right
				shadow.pause()
				shadow.modulate = Color(0.4, 0.4, 0.5, 0.4 - si * 0.1)
				shadow.position = Vector2(_sprite.position.x - dir_x * (si + 1) * 6, 0)
				shadow.z_index = -1
				add_child(shadow)
				var fade := create_tween()
				fade.tween_property(shadow, "modulate:a", 0.0, 0.2)
				fade.tween_callback(shadow.queue_free)
			)

	func play_hit() -> void:
		_hit_flash = 0.22

	func play_death() -> void:
		anim_state = "death"
		_update_sprite_animation()
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 1.2)

	func play_jump() -> void:
		anim_state = "jump"
		_update_sprite_animation()

	func play_land() -> void:
		anim_state = "idle"
		_update_sprite_animation()


## Player dùng Tướng Quân Tây Sơn
class DaiVietWarrior extends TaySonWarrior:
	pass


## ═══ Nghĩa Quân Warrior (Companion) — Sprite-based ═══
## Uses nghiaquan.png spritesheet: 1664×64 px, 26 frames × 64 px wide.
## Frame layout (estimated):
##   0-5:   Attack / lunge frames
##   6-9:   Death / fall frames
##   10-13: Idle frames
##   14-19: Walk / run frames
##   20-25: Attack 2 / special frames
class NghiaQuanWarrior extends Node2D:
	var facing_right := true
	var anim_state   := "idle"
	var sword_tip_pos  := Vector2.ZERO
	var sword_hand_pos := Vector2.ZERO

	var _sprite: AnimatedSprite2D
	var _frames: SpriteFrames
	var _t        := 0.0
	var _hit_flash := 0.0

	const NQ_FRAME_W    := 128
	const NQ_FRAME_H    := 128
	const NQ_BASE        := "res://assets/NghiaQuan"

	func _ready() -> void:
		_build_frames()
		_sprite = AnimatedSprite2D.new()
		_sprite.sprite_frames = _frames
		_sprite.offset = Vector2(0, -44)
		_sprite.scale = Vector2(0.85, 0.85)
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_sprite.animation_finished.connect(_on_anim_finished)
		add_child(_sprite)
		_sprite.play("idle")

	func _build_frames() -> void:
		_frames = SpriteFrames.new()
		_frames.remove_animation("default")
		var _add = func(anim_name: String, path: String, num_frames: int, fps: float, loop: bool) -> void:
			_frames.add_animation(anim_name)
			_frames.set_animation_speed(anim_name, fps)
			_frames.set_animation_loop(anim_name, loop)
			var tex: Texture2D = load(path)
			if tex == null:
				push_error("NghiaQuanWarrior: cannot load " + path)
				return
			for i in num_frames:
				var atlas := AtlasTexture.new()
				atlas.atlas = tex
				atlas.region = Rect2(i * NQ_FRAME_W, 0, NQ_FRAME_W, NQ_FRAME_H)
				_frames.add_frame(anim_name, atlas)
		_add.call("idle",    NQ_BASE + "/idle.png",    4, 5.0,  true)
		_add.call("run",     NQ_BASE + "/run.png",     4, 8.0,  true)
		_add.call("walk",    NQ_BASE + "/run.png",     4, 6.0,  true)
		_add.call("attack",  NQ_BASE + "/attack.png",  4, 10.0, false)
		_add.call("attack2", NQ_BASE + "/attack.png",  4, 10.0, false)
		_add.call("death",   NQ_BASE + "/death.png",   4, 4.0,  false)
		_add.call("jump",    NQ_BASE + "/run.png",     4, 8.0,  false)

	func _process(d: float) -> void:
		_t += d
		if _sprite == null:
			return
		if _hit_flash > 0.0:
			_hit_flash -= d
			var blink := fmod(_t * 18.0, 2.0) < 1.0
			_sprite.modulate = Color(1.5, 0.5, 0.4) if blink else Color.WHITE
		else:
			_sprite.modulate = Color.WHITE
		_update_sprite_animation()
		# Flip sprite based on facing
		_sprite.flip_h = not facing_right

	func _update_sprite_animation() -> void:
		if _sprite == null:
			return
		var anim := _resolve_anim(anim_state)
		if _sprite.animation != anim:
			_sprite.play(anim)

	func _resolve_anim(state: String) -> String:
		match state:
			"run":
				return "run"
			"attack", "attack1":
				return "attack"
			"attack2":
				return "attack2"
			"jump":
				return "jump"
			"death":
				return "death"
			_:
				return "idle"

	func _on_anim_finished() -> void:
		match anim_state:
			"attack", "attack1", "attack2", "jump":
				anim_state = "idle"

	func play_attack(combo_hit: int = 1) -> void:
		anim_state = "attack2" if combo_hit >= 3 else "attack"
		_update_sprite_animation()
		var tw := create_tween()
		tw.tween_interval(0.45)
		tw.tween_callback(func():
			anim_state = "idle"
		)

	func play_hit() -> void:
		_hit_flash = 0.22

	func play_death() -> void:
		anim_state = "death"
		_update_sprite_animation()
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 1.2)

	func play_jump() -> void:
		anim_state = "jump"
		_update_sprite_animation()

	func play_land() -> void:
		anim_state = "idle"
		_update_sprite_animation()


## ═══ Quân Triều Đình (Enemy) — Armored imperial soldiers ═══
## Uses assets/TrieuDinh: idle.png, walk.png, attack.png, death.png
## All sprites use 128×128 pixel frames
class HeavyKnightEnemy extends Node2D:
	var facing_right := true
	var is_boss := false
	var anim_state := "idle"
	var _t := 0.0
	var _sprite: AnimatedSprite2D
	var _frames: SpriteFrames
	var _hit_flash := 0.0
	var _attack_phase := 0.0

	const TD_FRAME_W := 128
	const TD_FRAME_H := 128
	const TD_BASE := "res://assets/TrieuDinh"

	func _ready() -> void:
		_build_frames()
		_sprite = AnimatedSprite2D.new()
		_sprite.sprite_frames = _frames
		_sprite.offset = Vector2(0, -50)
		_sprite.scale = Vector2(1.0, 1.0)
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_sprite.animation_finished.connect(_on_anim_finished)
		add_child(_sprite)
		_sprite.play("idle")

	func _build_frames() -> void:
		_frames = SpriteFrames.new()
		_frames.remove_animation("default")
		var _add = func(anim_name: String, path: String, num_frames: int, fps: float, loop: bool) -> void:
			_frames.add_animation(anim_name)
			_frames.set_animation_speed(anim_name, fps)
			_frames.set_animation_loop(anim_name, loop)
			var tex: Texture2D = load(path)
			if tex == null:
				push_error("TrieuDinh: cannot load " + path)
				return
			for i in num_frames:
				var atlas := AtlasTexture.new()
				atlas.atlas = tex
				atlas.region = Rect2(i * TD_FRAME_W, 0, TD_FRAME_W, TD_FRAME_H)
				_frames.add_frame(anim_name, atlas)
		_add.call("idle",    TD_BASE + "/idle.png",    4, 5.0,  true)
		_add.call("walk",    TD_BASE + "/walk.png",    4, 7.0,  true)
		_add.call("attack",  TD_BASE + "/attack.png",  4, 8.0,  false)
		_add.call("hit",     TD_BASE + "/idle.png",    2, 6.0,  false)
		_add.call("death",   TD_BASE + "/death.png",   4, 4.0,  false)

	func _process(d: float) -> void:
		_t += d
		if _sprite == null:
			return
		if _hit_flash > 0.0:
			_hit_flash -= d
			var blink := fmod(_t * 18.0, 2.0) < 1.0
			_sprite.modulate = Color(1.5, 0.5, 0.4) if blink else Color.WHITE
		else:
			_sprite.modulate = Color.WHITE
		_update_anim()
		_sprite.flip_h = not facing_right

	func _update_anim() -> void:
		if _sprite == null:
			return
		var anim := _resolve_anim(anim_state)
		if _sprite.animation != anim:
			_sprite.play(anim)

	func _resolve_anim(state: String) -> String:
		match state:
			"walk": return "walk"
			"attack": return "attack"
			"hit": return "hit"
			"death": return "death"
			_: return "idle"

	func _on_anim_finished() -> void:
		match anim_state:
			"attack", "hit":
				anim_state = "idle"

	func play_attack() -> void:
		anim_state = "attack"
		_attack_phase = 0.0
		_update_anim()
		var tw := create_tween()
		tw.tween_method(func(p: float) -> void: _attack_phase = p, 0.0, 1.0, 0.35)
		tw.tween_callback(func(): anim_state = "idle")

	func play_hit() -> void:
		_hit_flash = 0.2
		anim_state = "hit"
		_update_anim()

	func play_death() -> void:
		anim_state = "death"
		_update_anim()
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.8)


## ═══ Knight Boss — Spritesheet 128×128 frames ═══
## Uses horizontal spritesheets from boss2/Spritesheet 128/Knight_1/
## 12 animations: Idle, Walk, Run, Attack 1/2/3, Hurt, Dead, Defend, Jump, Protect, Run+Attack
class SkeletonBoss extends Node2D:
	var facing_right := true
	var is_boss := true
	var anim_state := "idle"
	var _t := 0.0
	var _sprite: AnimatedSprite2D
	var _frames: SpriteFrames
	var _hit_flash := 0.0
	var _attack_phase := 0.0
	var _atk_variant := 0

	const BOSS_BASE := "res://assets/boss2/Spritesheet 128/Knight_1"
	const FRAME_SIZE := 128

	func _ready() -> void:
		_build_frames()
		_sprite = AnimatedSprite2D.new()
		_sprite.sprite_frames = _frames
		_sprite.offset = Vector2(0, -58)  # 128×128 frame, feet at ground
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.animation_finished.connect(_on_anim_finished)
		add_child(_sprite)
		_sprite.play("idle")

	func _add_anim(anim_name: String, file_name: String, num_frames: int, fps: float, loop: bool) -> void:
		var tex: Texture2D = load(BOSS_BASE + "/" + file_name)
		if tex == null:
			push_error("KnightBoss: cannot load " + file_name)
			return
		_frames.add_animation(anim_name)
		_frames.set_animation_speed(anim_name, fps)
		_frames.set_animation_loop(anim_name, loop)
		for i in range(num_frames):
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = Rect2(i * FRAME_SIZE, 0, FRAME_SIZE, FRAME_SIZE)
			_frames.add_frame(anim_name, atlas)

	func _build_frames() -> void:
		_frames = SpriteFrames.new()
		_frames.remove_animation("default")

		_add_anim("idle",       "Idle.png",       4, 6.0,  true)
		_add_anim("walk",       "Walk.png",       8, 10.0, true)
		_add_anim("run",        "Run.png",        7, 12.0, true)
		_add_anim("attack",     "Attack 1.png",   5, 12.0, false)
		_add_anim("attack2",    "Attack 2.png",   4, 12.0, false)
		_add_anim("attack3",    "Attack 3.png",   4, 12.0, false)
		_add_anim("hit",        "Hurt.png",       2, 6.0,  false)
		_add_anim("death",      "Dead.png",       6, 6.0,  false)
		_add_anim("defend",     "Defend.png",     5, 8.0,  false)
		_add_anim("jump",       "Jump.png",       6, 10.0, false)
		_add_anim("run_attack", "Run+Attack.png", 6, 14.0, false)

	func _process(d: float) -> void:
		_t += d
		if _sprite == null:
			return
		if _hit_flash > 0.0:
			_hit_flash -= d
			var blink := fmod(_t * 18.0, 2.0) < 1.0
			_sprite.modulate = Color(1.5, 0.3, 0.3) if blink else Color.WHITE
		else:
			_sprite.modulate = Color.WHITE
		_update_anim()
		_sprite.flip_h = not facing_right

	func _update_anim() -> void:
		if _sprite == null:
			return
		var anim := _resolve_anim(anim_state)
		if _sprite.animation != anim:
			_sprite.play(anim)

	func _resolve_anim(state: String) -> String:
		match state:
			"walk": return "walk"
			"run": return "run"
			"attack": return "attack"
			"attack2": return "attack2"
			"attack3": return "attack3"
			"hit": return "hit"
			"death": return "death"
			"defend": return "defend"
			"jump": return "jump"
			"run_attack": return "run_attack"
			_: return "idle"

	func _on_anim_finished() -> void:
		match anim_state:
			"attack", "attack2", "attack3", "hit", "defend", "jump", "run_attack":
				anim_state = "idle"

	func play_attack() -> void:
		# Random 1 trong 3 chiêu attack
		_atk_variant = randi() % 3
		match _atk_variant:
			0: anim_state = "attack"
			1: anim_state = "attack2"
			2: anim_state = "attack3"
		_attack_phase = 0.0
		_update_anim()
		var tw := create_tween()
		tw.tween_method(func(p: float) -> void: _attack_phase = p, 0.0, 1.0, 0.5)
		tw.tween_callback(func(): anim_state = "idle")

	func play_hit() -> void:
		_hit_flash = 0.25
		anim_state = "hit"
		_update_anim()


	func play_death() -> void:
		anim_state = "death"
		_update_anim()
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 1.2)


## ─── CHÚA NGUYỄN BOSS ───────────────────────────────────────────────
## Boss character for Level 2 – uses ChuaNguyen sprite sheets.
## idle.png(4f), walk.png(4f), attack.png(4f), death.png(4f)
class ChuaNguyenBoss extends Node2D:
	var facing_right := true
	var is_boss := true
	var anim_state := "idle"
	var _t := 0.0
	var _sprite: AnimatedSprite2D
	var _frames: SpriteFrames
	var _hit_flash := 0.0
	var _attack_phase := 0.0

	const CN_BASE := "res://assets/ChuaNguyen"
	const CN_FRAME := 128

	func _ready() -> void:
		_build_frames()
		_sprite = AnimatedSprite2D.new()
		_sprite.sprite_frames = _frames
		_sprite.offset = Vector2(0, -58)
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		_sprite.animation_finished.connect(_on_anim_finished)
		add_child(_sprite)
		_sprite.play("idle")

	func _build_frames() -> void:
		_frames = SpriteFrames.new()
		_frames.remove_animation("default")
		var _add = func(anim_name: String, path: String, num_frames: int, fps: float, loop: bool) -> void:
			_frames.add_animation(anim_name)
			_frames.set_animation_speed(anim_name, fps)
			_frames.set_animation_loop(anim_name, loop)
			var tex: Texture2D = load(path)
			if tex == null:
				push_error("ChuaNguyenBoss: cannot load " + path)
				return
			for i in num_frames:
				var atlas := AtlasTexture.new()
				atlas.atlas = tex
				atlas.region = Rect2(i * CN_FRAME, 0, CN_FRAME, CN_FRAME)
				_frames.add_frame(anim_name, atlas)
		_add.call("idle",   CN_BASE + "/idle.png",   4, 5.0,  true)
		_add.call("walk",   CN_BASE + "/walk.png",   4, 6.0,  true)
		_add.call("run",    CN_BASE + "/walk.png",   4, 8.0,  true)
		_add.call("attack", CN_BASE + "/attack.png", 4, 10.0, false)
		_add.call("death",  CN_BASE + "/death.png",  4, 4.0,  false)

	func _process(d: float) -> void:
		_t += d
		if _sprite == null:
			return
		if _hit_flash > 0.0:
			_hit_flash -= d
			var blink := fmod(_t * 18.0, 2.0) < 1.0
			_sprite.modulate = Color(1.5, 0.3, 0.3) if blink else Color.WHITE
		else:
			_sprite.modulate = Color.WHITE
		_update_anim()
		_sprite.flip_h = not facing_right

	func _update_anim() -> void:
		if _sprite == null:
			return
		var anim := _resolve_anim(anim_state)
		if _sprite.animation != anim:
			_sprite.play(anim)

	func _resolve_anim(state: String) -> String:
		match state:
			"walk": return "walk"
			"run": return "run"
			"attack": return "attack"
			"death": return "death"
			_: return "idle"

	func _on_anim_finished() -> void:
		match anim_state:
			"attack":
				anim_state = "idle"

	func play_attack() -> void:
		anim_state = "attack"
		_attack_phase = 0.0
		_update_anim()
		var tw := create_tween()
		tw.tween_method(func(p: float) -> void: _attack_phase = p, 0.0, 1.0, 0.5)
		tw.tween_callback(func(): anim_state = "idle")

	func play_hit() -> void:
		_hit_flash = 0.25

	func play_death() -> void:
		anim_state = "death"
		_update_anim()
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 1.5)



class BanditInfantry extends Node2D:


	var facing_right := true
	var is_boss := false
	var anim_state := "idle"
	var _t := 0.0
	var _anim_t := 0.0
	var _attack_phase := 0.0

	func _process(d: float) -> void:
		_t += d; _anim_t += d; queue_redraw()

	func play_attack() -> void:
		anim_state = "attack"; _anim_t = 0.0; _attack_phase = 0.0
		var tw := create_tween()
		tw.tween_method(func(p: float) -> void: _attack_phase = p, 0.0, 1.0, 0.35)
		tw.tween_callback(func() -> void: _attack_phase = 0.0; anim_state = "idle")

	func play_hit() -> void:
		var prev: String = anim_state; anim_state = "hit"
		modulate = Color(1.0, 0.5, 0.4)
		var tw := create_tween()
		tw.tween_property(self, "modulate", Color.WHITE, 0.2)
		tw.tween_callback(func() -> void: anim_state = prev)

	func play_death() -> void:
		anim_state = "death"
		var tw := create_tween()
		tw.tween_property(self, "modulate:a", 0.0, 0.6)

	func _draw() -> void:
		var fx: float = -1.0 if facing_right else 1.0
		var sc: float = 1.0 if not is_boss else 1.3
		var bob: float = sin(_t * 5.0) * 1.5 if anim_state == "walk" else sin(_t * 2.0) * 0.5
		var breath: float = sin(_t * 2.5) * 0.5
		var lwalk: float = sin(_t * 5.0) if anim_state == "walk" else 0.0

		# Colors — dark bandit palette
		var SKIN := Color(0.45, 0.32, 0.20)
		var TUNIC := Color(0.18, 0.25, 0.14) if not is_boss else Color(0.30, 0.10, 0.08)
		var TUNIC_D := TUNIC.darkened(0.2)
		var VEST := Color(0.28, 0.20, 0.12)
		var VEST_D := Color(0.22, 0.15, 0.08)
		var PANTS := Color(0.20, 0.16, 0.10)
		var WRAP := Color(0.32, 0.24, 0.14)
		var BANDANA := Color(0.35, 0.12, 0.08) if not is_boss else Color(0.50, 0.08, 0.05)
		var HAIR := Color(0.12, 0.08, 0.04)
		var BLADE := Color(0.50, 0.48, 0.42)
		var BLADE_HL := Color(0.65, 0.62, 0.55, 0.6)
		var GRIP := Color(0.20, 0.12, 0.06)
		var EYE := Color(0.9, 0.7, 0.2, 0.85)
		if is_boss: EYE = Color(0.95, 0.25, 0.12, 0.9)

		# Shadow
		_draw_ellipse(Vector2(0, 3 * sc), 10 * sc, 3 * sc, Color(0, 0, 0, 0.15))

		# ── BACK LEG ──
		var bl := lwalk * 4 * sc
		draw_line(Vector2(fx * -2 * sc, 0), Vector2((fx * -2 + bl) * sc, 14 * sc), PANTS, 4 * sc)
		draw_circle(Vector2((fx * -2 + bl) * sc, 14 * sc), 2.5 * sc, WRAP)
		draw_rect(Rect2(Vector2((fx * -2 + bl - 3) * sc, 14.5 * sc), Vector2(6 * sc, 3 * sc)), VEST_D)

		# ── BACK ARM ──
		var ba_sw := sin(_t * 5.0) * 8.0 if anim_state == "walk" else 0.0
		draw_line(Vector2((fx * -6) * sc, (-16 + breath) * sc), Vector2(fx * -9 * sc, (-10 + ba_sw * 0.5) * sc), TUNIC_D, 3.5 * sc)
		draw_circle(Vector2(fx * -9 * sc, (-10 + ba_sw * 0.5) * sc), 2 * sc, SKIN)

		# ── TORSO ──
		# Tunic base
		draw_colored_polygon(PackedVector2Array([
			Vector2(-7 * sc, -1 * sc), Vector2(7 * sc, -1 * sc),
			Vector2(6 * sc, (-20 + breath) * sc), Vector2(-6 * sc, (-20 + breath) * sc)
		]), TUNIC)
		# Leather vest
		draw_colored_polygon(PackedVector2Array([
			Vector2(-5 * sc, -2 * sc), Vector2(5 * sc, -2 * sc),
			Vector2(4.5 * sc, (-18 + breath) * sc), Vector2(-4.5 * sc, (-18 + breath) * sc)
		]), VEST)
		# Vest details (stitching)
		draw_line(Vector2(0, -2 * sc), Vector2(0, (-18 + breath) * sc), VEST_D, 1.0 * sc)
		# Belt
		draw_rect(Rect2(Vector2(-7 * sc, -3 * sc), Vector2(14 * sc, 2.5 * sc)), WRAP)
		draw_circle(Vector2(0, -2 * sc), 1.5 * sc, VEST_D)

		# ── FRONT LEG ──
		var fl := -lwalk * 4 * sc
		draw_line(Vector2(fx * 2 * sc, 0), Vector2((fx * 2 + fl) * sc, 14 * sc), PANTS, 4.5 * sc)
		draw_circle(Vector2((fx * 2 + fl) * sc, 14 * sc), 3 * sc, WRAP)
		# Boot
		draw_rect(Rect2(Vector2((fx * 2 + fl - 3.5) * sc, 14.5 * sc), Vector2(7 * sc, 3.5 * sc)), VEST_D)

		# ── HEAD ──
		var hy := (-24.0 + breath + bob) * sc
		# Neck
		draw_line(Vector2(0, (-20 + breath) * sc), Vector2(0, hy + 5 * sc), SKIN, 3 * sc)
		# Head shape
		draw_circle(Vector2(0, hy), 6.5 * sc, SKIN)
		# Bandana/headwrap
		draw_colored_polygon(PackedVector2Array([
			Vector2(-6 * sc, hy - 2 * sc), Vector2(6 * sc, hy - 2 * sc),
			Vector2(5.5 * sc, hy - 7 * sc), Vector2(-5.5 * sc, hy - 7 * sc)
		]), BANDANA)
		# Bandana tail
		draw_line(Vector2(fx * -5 * sc, hy - 3 * sc), Vector2((fx * -8 + sin(_t * 3) * 2) * sc, hy + 1 * sc), BANDANA, 2 * sc)
		# Angry eyes
		draw_circle(Vector2(fx * 2 * sc, hy - 1 * sc), 1.8 * sc, EYE)
		draw_circle(Vector2(fx * -1.5 * sc, hy - 1 * sc), 1.5 * sc, EYE)
		if is_boss:
			draw_circle(Vector2(fx * 2 * sc, hy - 1 * sc), 3 * sc, Color(EYE.r, EYE.g, EYE.b, 0.15))
		# Eyebrows (angry)
		draw_line(Vector2(fx * 0.5 * sc, hy - 3 * sc), Vector2(fx * 3.5 * sc, hy - 2.5 * sc), HAIR, 1.5 * sc)
		draw_line(Vector2(fx * -3 * sc, hy - 2.5 * sc), Vector2(fx * -0.5 * sc, hy - 3 * sc), HAIR, 1.5 * sc)
		# Scar (on face)
		draw_line(Vector2(fx * 3 * sc, hy - 3 * sc), Vector2(fx * 1 * sc, hy + 2 * sc), Color(0.55, 0.35, 0.25, 0.6), 0.8 * sc)
		# Stubble
		for si in 3:
			var sx2 := (fx * (-1 + si * 1.5)) * sc
			draw_circle(Vector2(sx2, hy + 2 * sc), 0.5 * sc, Color(HAIR.r, HAIR.g, HAIR.b, 0.3))
		# Messy hair strands
		for hi in 4:
			var hx3: float = (-3.0 + float(hi) * 2.0) * sc
			draw_line(Vector2(hx3, hy - 6 * sc), Vector2(hx3 + sin(_t + float(hi)) * 1.5 * sc, hy - (9 + sin(_t * 1.3 + float(hi)) * 1.5) * sc), HAIR, 1.2 * sc)

		# ── FRONT ARM + WEAPON ──
		var ra_start := Vector2((fx * 6) * sc, (-17 + breath) * sc)
		var ra_end: Vector2
		var arm_sw2 := sin(_t * 5.0) * 8.0 if anim_state == "walk" else 0.0
		if _attack_phase > 0.01:
			ra_end = ra_start + Vector2(fx * 16 * sin(_attack_phase * PI * 0.7) * sc, -6 * cos(_attack_phase * PI * 0.7) * sc)
		else:
			ra_end = Vector2(fx * 9 * sc, (-10 - arm_sw2 * 0.4) * sc)
		# Arm
		draw_line(ra_start, ra_end, TUNIC, 3.5 * sc)
		draw_circle(ra_end, 2.2 * sc, SKIN)
		# Dao sword (curved crude blade)
		var blade_dir := (ra_end - ra_start).normalized()
		var blade_perp := blade_dir.rotated(PI * 0.5)
		var blade_end := ra_end + blade_dir * 16 * sc
		var blade_mid := (ra_end + blade_end) * 0.5 + blade_perp * 2 * sc
		# Grip
		draw_line(ra_end, ra_end + blade_dir * 5 * sc, GRIP, 3 * sc)
		# Blade
		draw_line(ra_end + blade_dir * 5 * sc, blade_mid, BLADE, 3 * sc)
		draw_line(blade_mid, blade_end, BLADE, 2.2 * sc)
		draw_line(ra_end + blade_dir * 5 * sc + blade_perp * 0.5 * sc, blade_end + blade_perp * 0.3 * sc, BLADE_HL, 0.8 * sc)
		# Attack glow
		if _attack_phase > 0.15 and _attack_phase < 0.85:
			var ag := 0.5 * (1.0 - _attack_phase)
			draw_line(ra_end, blade_end, Color(1, 0.5, 0.2, ag), 6 * sc)

	func _draw_ellipse(center: Vector2, rx: float, ry: float, col: Color) -> void:
		var pts := PackedVector2Array()
		for i in 12:
			var a := TAU * float(i) / 11.0
			pts.append(Vector2(center.x + cos(a) * rx, center.y + sin(a) * ry))
		draw_colored_polygon(pts, col)




##  Th ph cung th (Level 2) 
class BanditArcher extends Node2D:
	var facing_right := true
	var anim_state := "idle"
	var _t := 0.0
	var _anim_t := 0.0
	var _attack_phase := 0.0

	const C_SKIN := Color(0.5, 0.35, 0.22)
	const C_HOOD := Color(0.18, 0.14, 0.08)  # Dark hood
	const C_VEST := Color(0.3, 0.22, 0.12)   # Leather vest
	const C_PANTS := Color(0.2, 0.15, 0.08)
	const C_BOW := Color(0.45, 0.3, 0.12)    # Wood bow
	const C_WRAP := Color(0.32, 0.25, 0.12)

	func _process(d: float) -> void:
		_t += d
		_anim_t += d
		queue_redraw()

	func play_attack() -> void:
		anim_state = "attack"
		_anim_t = 0.0
		_attack_phase = 0.0
		var tw := create_tween()
		tw.tween_property(self, "_attack_phase", 1.0, 0.4)
		tw.tween_callback(func() -> void:
			_attack_phase = 0.0
			anim_state = "idle"
		)

	func play_hit() -> void:
		var prev: String = anim_state
		anim_state = "hit"
		modulate = Color(1.0, 0.5, 0.4)
		var tw := create_tween()
		tw.tween_property(self, "modulate", Color.WHITE, 0.2)
		tw.tween_callback(func() -> void: anim_state = prev)

	func _draw() -> void:
		var fx: float = -1.0 if facing_right else 1.0
		var breath: float = sin(_t * 2.5) * 0.3
		var bob: float = sin(_t * 2.0) * 0.5

		#  Legs 
		draw_line(Vector2(fx * -3, 0), Vector2(fx * -3, 14), C_PANTS, 2.8)
		draw_rect(Rect2(Vector2(fx * -3 - 3, 14), Vector2(6, 3)), C_HOOD)
		draw_line(Vector2(fx * 3, 0), Vector2(fx * 3, 14), C_PANTS, 2.8)
		draw_rect(Rect2(Vector2(fx * 3 - 3, 14), Vector2(6, 3)), C_HOOD)

		#  Torso  leather vest 
		draw_colored_polygon(PackedVector2Array([
			Vector2(-6, -2), Vector2(6, -2),
			Vector2(5, -19 + breath), Vector2(-5, -19 + breath),
		]), C_VEST)
		# Vest lacing
		draw_line(Vector2(0, -3), Vector2(0, -17), Color(0.4, 0.3, 0.15, 0.5), 0.8)
		# Cross straps
		draw_line(Vector2(-5, -16), Vector2(3, -5), C_WRAP, 1.0)
		draw_line(Vector2(5, -16), Vector2(-3, -5), C_WRAP, 1.0)

		#  Quiver on back 
		var qx := -fx * 5.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(qx - 2, -5), Vector2(qx + 2, -5),
			Vector2(qx + 1.5, -22), Vector2(qx - 1.5, -22),
		]), C_BOW)
		# Arrow tips
		for qi in 3:
			draw_line(Vector2(qx + (qi - 1) * 1.5, -22), Vector2(qx + (qi - 1) * 1.5, -25), Color(0.6, 0.6, 0.55), 0.8)

		#  Arms + Bow 
		var la_start := Vector2(fx * -5, -14)
		var ra_start := Vector2(fx * 5, -14)

		if _attack_phase > 0.01:
			# Drawing bow
			var draw_back := _attack_phase * 10.0
			# Bow arm
			var bow_end := la_start + Vector2(fx * -12, -3)
			draw_line(la_start, bow_end, C_SKIN, 2.5)
			# Bow shape (arc)
			var bm := bow_end
			draw_arc(bm, 10.0, -PI * 0.4, PI * 0.4, 12, C_BOW, 2.0)
			# String
			draw_line(bm + Vector2(sin(-PI * 0.4) * 10, cos(-PI * 0.4) * -10),
				bm + Vector2(sin(PI * 0.4) * 10, cos(PI * 0.4) * -10),
				Color(0.7, 0.65, 0.5), 0.8)
			# Draw arm pulling string
			draw_line(ra_start, ra_start + Vector2(fx * (-draw_back + 2), 0), C_SKIN, 2.0)
		else:
			# Idle  bow at side
			draw_line(la_start, la_start + Vector2(fx * -8, 3), C_SKIN, 2.5)
			draw_line(ra_start, ra_start + Vector2(fx * 7, 4), C_SKIN, 2.5)
			# Bow held low
			var bh := la_start + Vector2(fx * -8, 3)
			draw_line(bh + Vector2(0, -8), bh + Vector2(0, 8), C_BOW, 2.0)

		#  Head with hood 
		var head_y := -23.0 + breath + bob
		# Hood shadow
		draw_colored_polygon(PackedVector2Array([
			Vector2(-7, head_y - 5), Vector2(7, head_y - 5),
			Vector2(5, head_y + 5), Vector2(-5, head_y + 5),
		]), C_HOOD)
		# Face (partially hidden)
		draw_circle(Vector2(0, head_y), 5.0, C_SKIN)
		# Hood over top
		draw_colored_polygon(PackedVector2Array([
			Vector2(-6, head_y - 4), Vector2(6, head_y - 4),
			Vector2(7, head_y - 7), Vector2(-7, head_y - 7),
		]), C_HOOD)
		# Glowing eyes under hood
		draw_circle(Vector2(fx * 2, head_y - 1), 1.0, Color(0.9, 0.7, 0.2, 0.8))
		draw_circle(Vector2(fx * -2, head_y - 1), 1.0, Color(0.9, 0.7, 0.2, 0.8))
		# Chin scarf
		draw_line(Vector2(-4, head_y + 2), Vector2(4, head_y + 2), C_VEST, 2.0)


##  Lnh Mng C (b binh / boss) 
class MongolSoldier extends Node2D:
	var facing_right := true
	var is_boss := false
	var anim_state := "idle"
	var _t := 0.0
	var _anim_t := 0.0
	var _attack_phase := 0.0

	func _process(d: float) -> void:
		_t += d
		_anim_t += d
		queue_redraw()

	func play_attack() -> void:
		anim_state = "attack"
		_anim_t = 0.0
		_attack_phase = 0.0
		var tw := create_tween()
		tw.tween_property(self, "_attack_phase", 1.0, 0.3)
		tw.tween_callback(func() -> void:
			_attack_phase = 0.0
			anim_state = "walk"
		)

	func play_hit() -> void:
		var prev: String = anim_state
		anim_state = "hit"
		_anim_t = 0.0
		var tw := create_tween()
		tw.tween_interval(0.12)
		tw.tween_callback(func() -> void:
			anim_state = prev
		)

	func _draw() -> void:
		var fx: float = 1.0 if facing_right else -1.0
		var sc: float = 1.3 if is_boss else 1.0
		var walk_t: float = _t * 7.0
		var idle_t: float = _t * 2.0
		var breath: float = sin(idle_t) * (0.8 if anim_state == "idle" else 0.2)

		#  Colour palette (Mongol warrior) 
		var C_SKIN    := Color(0.68, 0.52, 0.38)
		var C_SKIN_D  := Color(0.55, 0.40, 0.28)
		var C_DEEL    := Color(0.18, 0.22, 0.42) if not is_boss else Color(0.32, 0.12, 0.08)
		var C_DEEL_L  := Color(0.28, 0.32, 0.52) if not is_boss else Color(0.42, 0.18, 0.12)
		var C_LAMEL   := Color(0.38, 0.32, 0.22) if not is_boss else Color(0.52, 0.38, 0.15)
		var C_LAMEL_L := Color(0.48, 0.42, 0.30) if not is_boss else Color(0.65, 0.50, 0.22)
		var C_LEATH   := Color(0.28, 0.20, 0.10)
		var C_FUR     := Color(0.32, 0.26, 0.18) if not is_boss else Color(0.20, 0.15, 0.08)
		var C_FUR_L   := Color(0.45, 0.38, 0.28) if not is_boss else Color(0.30, 0.22, 0.12)
		var C_METAL   := Color(0.50, 0.48, 0.40)
		var C_METAL_L := Color(0.68, 0.65, 0.55)
		var C_GOLD_M  := Color(0.70, 0.55, 0.15) if not is_boss else Color(0.80, 0.65, 0.18)
		var C_TRIM    := Color(0.60, 0.12, 0.08) if is_boss else Color(0.35, 0.28, 0.15)

		#  Animation parameters 
		var leg_swing := 0.0
		var lean := 0.0
		match anim_state:
			"walk":  leg_swing = sin(walk_t) * 12.0; lean = fx * 1.8
			"attack": lean = fx * _attack_phase * 6.0
			"hit":   lean = -fx * 5.0

		#  BOSS CAPE 
		if is_boss:
			var cape_sway := sin(_t * 3.0) * 3.0
			if anim_state == "walk": cape_sway += sin(walk_t * 0.5) * 5.0
			for ci in 6:
				var ct := float(ci) / 5.0
				var cape_w := (8.0 + ct * 14.0) * sc
				var cape_y := (-18.0 + ct * 30.0 + sin(ct * PI + _t * 2.0) * 2.0) * sc
				var cx := (-fx * (4.0 + ct * 6.0) + cape_sway * ct) * sc + lean * sc
				draw_colored_polygon(PackedVector2Array([
					Vector2(cx - cape_w * 0.5, cape_y - 3 * sc),
					Vector2(cx + cape_w * 0.5, cape_y - 3 * sc),
					Vector2(cx + cape_w * 0.5 + cape_sway * ct * 0.3, cape_y + 3 * sc),
					Vector2(cx - cape_w * 0.5 + cape_sway * ct * 0.3, cape_y + 3 * sc),
				]), Color(C_TRIM.r, C_TRIM.g, C_TRIM.b, 0.7 - ct * 0.15))
			# Cape rim
			draw_line(Vector2((-fx * 4 + lean) * sc, -18 * sc),
				Vector2((-fx * 10 + cape_sway + lean) * sc, 12 * sc),
				Color(C_GOLD_M.r, C_GOLD_M.g, C_GOLD_M.b, 0.3), 1.5)

		#  LEGS 
		# Left thigh  tapered polygon
		var lhip := Vector2(fx * -5.0 * sc, 0)
		var lknee := Vector2(fx * (-5.0 + leg_swing * 0.15) * sc, 8.0 * sc)
		var lankle := Vector2(fx * (-4.5 + leg_swing * 0.4) * sc, 15.0 * sc)
		# Thigh
		var ldir := (lknee - lhip).normalized()
		var lperp := Vector2(-ldir.y, ldir.x)
		draw_colored_polygon(PackedVector2Array([
			lhip + lperp * 3.5 * sc, lhip - lperp * 3.0 * sc,
			lknee - lperp * 2.5 * sc, lknee + lperp * 3.0 * sc,
		]), C_DEEL)
		# Shin
		var lsdir := (lankle - lknee).normalized()
		var lsperp := Vector2(-lsdir.y, lsdir.x)
		draw_colored_polygon(PackedVector2Array([
			lknee + lsperp * 2.8 * sc, lknee - lsperp * 2.5 * sc,
			lankle - lsperp * 2.0 * sc, lankle + lsperp * 2.5 * sc,
		]), C_LEATH)
		# Shin guard highlight
		draw_line(lknee + lsperp * 2.8 * sc, lankle + lsperp * 2.5 * sc, Color(C_METAL_L.r, C_METAL_L.g, C_METAL_L.b, 0.2), 1.0)
		# Boot
		draw_rect(Rect2(lankle + Vector2(-4, 0) * sc, Vector2(10, 5) * sc), C_LEATH)

		# Right thigh
		var rhip := Vector2(fx * 5.0 * sc, 0)
		var rknee := Vector2(fx * (5.0 - leg_swing * 0.15) * sc, 8.0 * sc)
		var rankle := Vector2(fx * (4.5 - leg_swing * 0.4) * sc, 15.0 * sc)
		var rdir := (rknee - rhip).normalized()
		var rperp := Vector2(-rdir.y, rdir.x)
		draw_colored_polygon(PackedVector2Array([
			rhip + rperp * 3.5 * sc, rhip - rperp * 3.0 * sc,
			rknee - rperp * 2.5 * sc, rknee + rperp * 3.0 * sc,
		]), C_DEEL)
		var rsdir := (rankle - rknee).normalized()
		var rsperp := Vector2(-rsdir.y, rsdir.x)
		draw_colored_polygon(PackedVector2Array([
			rknee + rsperp * 2.8 * sc, rknee - rsperp * 2.5 * sc,
			rankle - rsperp * 2.0 * sc, rankle + rsperp * 2.5 * sc,
		]), C_LEATH)
		draw_line(rknee + rsperp * 2.8 * sc, rankle + rsperp * 2.5 * sc, Color(C_METAL_L.r, C_METAL_L.g, C_METAL_L.b, 0.2), 1.0)
		draw_rect(Rect2(rankle + Vector2(-4, 0) * sc, Vector2(10, 5) * sc), C_LEATH)

		#  DEEL SASH (Mongol robe flaps) 
		var sway := sin(walk_t * 0.65) * (2.5 if anim_state == "walk" else 0.5)
		for ci in 5:
			var cx2: float = lean * sc - 8.0 * sc + ci * 4.0 * sc
			var clen: float = (8.0 + sin(ci * 1.3 + _t * 1.5) * 1.5) * sc
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx2 - 2.0 * sc, -1.0 * sc), Vector2(cx2 + 2.0 * sc, -1.0 * sc),
				Vector2(cx2 + 2.0 * sc + sway, -1.0 * sc + clen),
				Vector2(cx2 - 2.0 * sc + sway, -1.0 * sc + clen),
			]), Color(C_DEEL.r * 1.1, C_DEEL.g * 1.1, C_DEEL.b, 0.75))

		#  TORSO  LAMELLAR ARMOR 
		# Main torso shape
		draw_colored_polygon(PackedVector2Array([
			Vector2((-8 + lean) * sc, -1 * sc), Vector2((8 + lean) * sc, -1 * sc),
			Vector2((7 + lean) * sc, (-22 + breath) * sc), Vector2((-7 + lean) * sc, (-22 + breath) * sc),
		]), C_DEEL)
		# Lamellar armor overlay
		draw_colored_polygon(PackedVector2Array([
			Vector2((-7 + lean) * sc, -4 * sc), Vector2((7 + lean) * sc, -4 * sc),
			Vector2((6 + lean) * sc, (-20 + breath) * sc), Vector2((-6 + lean) * sc, (-20 + breath) * sc),
		]), C_LAMEL)
		# Individual lamellar plates  5 rows
		for row in 5:
			var ry: float = (-5.0 - row * 3.2 + breath * 0.5) * sc
			var row_off: float = (row % 2) * 2.2 * sc
			for col in 4:
				var lx: float = (lean - 5.5 + col * 3.2 + row_off / sc) * sc
				if lx > (6.5 + lean) * sc or lx < (-6.5 + lean) * sc: continue
				# Plate
				draw_colored_polygon(PackedVector2Array([
					Vector2(lx - 1.3 * sc, ry - 1.2 * sc), Vector2(lx + 1.3 * sc, ry - 1.2 * sc),
					Vector2(lx + 1.3 * sc, ry + 1.2 * sc), Vector2(lx - 1.3 * sc, ry + 1.2 * sc),
				]), C_LAMEL_L)
				# Lacing hole
				draw_circle(Vector2(lx, ry), 0.5 * sc, Color(C_LEATH.r, C_LEATH.g, C_LEATH.b, 0.6))
				# Edge highlight
				draw_line(Vector2(lx - 1.3 * sc, ry - 1.2 * sc), Vector2(lx + 1.3 * sc, ry - 1.2 * sc),
					Color(C_METAL_L.r, C_METAL_L.g, C_METAL_L.b, 0.3), 0.6)
		# Armor edges
		draw_line(Vector2((-7 + lean) * sc, -4 * sc), Vector2((-6 + lean) * sc, (-20 + breath) * sc), C_TRIM, 1.5 * sc)
		draw_line(Vector2((7 + lean) * sc, -4 * sc), Vector2((6 + lean) * sc, (-20 + breath) * sc), C_TRIM, 1.5 * sc)
		# Belt
		draw_colored_polygon(PackedVector2Array([
			Vector2((-8 + lean) * sc, -2 * sc), Vector2((8 + lean) * sc, -2 * sc),
			Vector2((8 + lean) * sc, 1 * sc), Vector2((-8 + lean) * sc, 1 * sc),
		]), C_LEATH)
		draw_line(Vector2((-8 + lean) * sc, -2 * sc), Vector2((8 + lean) * sc, -2 * sc), C_GOLD_M, 1.2 * sc)
		# Belt buckle
		draw_circle(Vector2(lean * sc, -0.5 * sc), 2.0 * sc, C_METAL)
		draw_circle(Vector2(lean * sc, -0.5 * sc), 1.2 * sc, C_GOLD_M)

		#  SHOULDER GUARDS 
		var lpad := Vector2((-8 + lean) * sc, (-18 + breath) * sc)
		var rpad := Vector2((8 + lean) * sc, (-18 + breath) * sc)
		for pi in 2:
			var ps: float = 1.0 - pi * 0.25
			var lpts := PackedVector2Array()
			for j in 9:
				var ang: float = PI * 0.4 + PI * 0.8 * j / 8.0
				lpts.append(lpad + Vector2(cos(ang) * 7.0 * ps * sc, sin(ang) * 5.0 * ps * sc))
			draw_colored_polygon(lpts, Color(C_LAMEL.r + pi * 0.06, C_LAMEL.g + pi * 0.04, C_LAMEL.b))
			draw_arc(lpad, 6.5 * ps * sc, PI * 0.4, PI * 1.2, 8,
				Color(C_GOLD_M.r, C_GOLD_M.g, C_GOLD_M.b, 0.4 - pi * 0.1), 1.2)
			var rpts := PackedVector2Array()
			for j in 9:
				var ang: float = PI * 1.8 - PI * 0.8 * j / 8.0
				rpts.append(rpad + Vector2(cos(ang) * 7.0 * ps * sc, sin(ang) * 5.0 * ps * sc))
			draw_colored_polygon(rpts, Color(C_LAMEL.r + pi * 0.06, C_LAMEL.g + pi * 0.04, C_LAMEL.b))
			draw_arc(rpad, 6.5 * ps * sc, PI * 0.6, PI * 1.4, 8,
				Color(C_GOLD_M.r, C_GOLD_M.g, C_GOLD_M.b, 0.4 - pi * 0.1), 1.2)

		#  ARMS 
		var arm_base := Vector2(lean * sc, (-18 + breath) * sc)
		# Left arm
		var la_swing := 0.0
		if anim_state == "walk": la_swing = sin(walk_t + PI) * 7.0
		var la_sh := arm_base + Vector2(fx * -7 * sc, 0)
		var la_el := la_sh + Vector2(fx * -5.0 * sc, (6 + la_swing * 0.5) * sc)
		var la_hd := la_el + Vector2(fx * -3.0 * sc, (5 + la_swing * 0.3) * sc)
		draw_line(la_sh, la_el, Color(C_DEEL_L.r, C_DEEL_L.g, C_DEEL_L.b, 0.9), 5.0 * sc)
		draw_line(la_el, la_hd, Color(C_SKIN.r, C_SKIN.g, C_SKIN.b, 0.9), 4.5 * sc)
		# Left bracer
		var labd := (la_hd - la_el).normalized()
		var labp := Vector2(-labd.y, labd.x) * 3.0 * sc
		draw_colored_polygon(PackedVector2Array([la_el + labp, la_el - labp, la_hd - labp * 0.7, la_hd + labp * 0.7]), C_LEATH)
		draw_line(la_el + labp, la_hd + labp * 0.7, Color(C_METAL_L.r, C_METAL_L.g, C_METAL_L.b, 0.25), 0.8)
		# Left hand
		draw_circle(la_hd, 2.5 * sc, C_SKIN)

		# Right arm + weapon
		var ra_sh := arm_base + Vector2(fx * 7 * sc, 0)
		var ra_el := ra_sh + Vector2(fx * 5.0 * sc, 6 * sc)
		var ra_hd := ra_el + Vector2(fx * 3.0 * sc, 5 * sc)
		if anim_state == "attack":
			ra_el = ra_sh + Vector2(fx * (5 + _attack_phase * 8) * sc, (3 - _attack_phase * 5) * sc)
			ra_hd = ra_el + Vector2(fx * (3 + _attack_phase * 5) * sc, (3 - _attack_phase * 6) * sc)
		draw_line(ra_sh, ra_el, Color(C_DEEL_L.r, C_DEEL_L.g, C_DEEL_L.b, 0.9), 5.0 * sc)
		draw_line(ra_el, ra_hd, Color(C_SKIN.r, C_SKIN.g, C_SKIN.b, 0.9), 4.5 * sc)
		# Right bracer
		var rabd := (ra_hd - ra_el).normalized()
		var rabp := Vector2(-rabd.y, rabd.x) * 3.0 * sc
		draw_colored_polygon(PackedVector2Array([ra_el + rabp, ra_el - rabp, ra_hd - rabp * 0.7, ra_hd + rabp * 0.7]), C_LEATH)
		draw_line(ra_el + rabp, ra_hd + rabp * 0.7, Color(C_METAL_L.r, C_METAL_L.g, C_METAL_L.b, 0.25), 0.8)

		#  CURVED SABER 
		var wpn_ang := -PI * 0.4
		if not facing_right: wpn_ang = PI + PI * 0.4
		if anim_state == "attack":
			if facing_right: wpn_ang = -PI * 0.4 + _attack_phase * PI * 0.85
			else: wpn_ang = PI + PI * 0.4 - _attack_phase * PI * 0.85
		var wpn_len: float = 24.0 * sc if not is_boss else 34.0 * sc
		var wdir := Vector2(cos(wpn_ang), sin(wpn_ang))
		var wperp := Vector2(-wdir.y, wdir.x)
		var wpn_end := ra_hd + wdir * wpn_len
		# Curved blade (tapered with slight curve)
		var blade_mid := ra_hd + wdir * wpn_len * 0.5 + wperp * 1.5 * sc
		draw_colored_polygon(PackedVector2Array([
			ra_hd + wperp * 2.2 * sc, ra_hd - wperp * 1.5 * sc,
			blade_mid - wperp * 1.0 * sc, blade_mid + wperp * 2.5 * sc,
		]), Color(0.62, 0.60, 0.55))
		draw_colored_polygon(PackedVector2Array([
			blade_mid + wperp * 2.5 * sc, blade_mid - wperp * 1.0 * sc,
			wpn_end - wperp * 0.2 * sc, wpn_end + wperp * 0.3 * sc,
		]), Color(0.68, 0.66, 0.60))
		# Blade highlight
		draw_line(ra_hd + wperp * 2.0 * sc, wpn_end + wperp * 0.2, Color(1, 1, 1, 0.5), 0.8)
		# Fuller groove
		draw_line(ra_hd + wdir * 4, wpn_end - wdir * 3, Color(0.48, 0.48, 0.55, 0.4), 0.8)
		# Guard
		draw_colored_polygon(PackedVector2Array([
			ra_hd + wperp * 5.0 * sc, ra_hd - wperp * 4.0 * sc,
			ra_hd + wdir * 2 - wperp * 3.5 * sc, ra_hd + wdir * 2 + wperp * 4.5 * sc,
		]), Color(0.42, 0.32, 0.12))
		draw_line(ra_hd + wperp * 5.0 * sc, ra_hd - wperp * 4.0 * sc, C_GOLD_M, 1.8)
		# Pommel
		draw_circle(ra_hd - wdir * 3, 2.5 * sc, C_LEATH)
		draw_circle(ra_hd - wdir * 3, 1.2 * sc, C_METAL)
		# Attack glow
		if anim_state == "attack" and _attack_phase > 0.2:
			var sg := _attack_phase * 0.5
			draw_line(ra_hd, wpn_end, Color(1.0, 0.6, 0.15, sg * 0.25), 8.0, true)
			draw_line(ra_hd, wpn_end, Color(1.0, 0.85, 0.4, sg * 0.5), 3.5, true)
			draw_circle(wpn_end, 5.0, Color(1.0, 0.7, 0.2, sg * 0.4))

		#  HEAD  FUR HAT 
		var hb := 0.0
		if anim_state == "walk": hb = sin(walk_t * 2) * 1.2
		var head_p := Vector2(lean * sc, (-26 + hb + breath) * sc)
		# Neck
		draw_colored_polygon(PackedVector2Array([
			Vector2((lean - 4) * sc, (-22 + breath) * sc), Vector2((lean + 4) * sc, (-22 + breath) * sc),
			head_p + Vector2(3 * sc, 7 * sc), head_p + Vector2(-3 * sc, 7 * sc),
		]), C_SKIN)
		# Head
		draw_circle(head_p, 7.0 * sc, C_SKIN)
		# Jaw shadow
		draw_arc(head_p + Vector2(0, 3 * sc), 5.5 * sc, 0, PI, 10, C_SKIN_D, 2.5 * sc)
		# Fur hat  multiple layers for volume
		var hat_base := PackedVector2Array([
			head_p + Vector2(-7.5 * sc, -1 * sc), head_p + Vector2(-6 * sc, -6 * sc),
			head_p + Vector2(-3 * sc, -11 * sc), head_p + Vector2(0, -12.5 * sc),
			head_p + Vector2(3 * sc, -11 * sc), head_p + Vector2(6 * sc, -6 * sc),
			head_p + Vector2(7.5 * sc, -1 * sc),
		])
		draw_colored_polygon(hat_base, C_FUR)
		# Fur brim (thick fuzzy band)
		draw_line(head_p + Vector2(-7.5 * sc, -1 * sc), head_p + Vector2(7.5 * sc, -1 * sc), C_FUR_L, 4.0 * sc)
		# Fur texture lines
		for fi in 6:
			var fang: float = -PI * 0.4 + fi * PI * 0.15
			var fstart := head_p + Vector2(cos(fang), sin(fang)) * 5.0 * sc + Vector2(0, -5 * sc)
			var fend := head_p + Vector2(cos(fang), sin(fang)) * 7.5 * sc + Vector2(0, -5 * sc)
			draw_line(fstart, fend, Color(C_FUR_L.r, C_FUR_L.g, C_FUR_L.b, 0.4), 1.0)
		# Hat specular
		draw_circle(head_p + Vector2(-2 * sc, -8 * sc), 2.5 * sc, Color(1, 1, 1, 0.08))
		# Plume feathers
		var plume_sway := sin(_t * 4.0) * 2.0
		if anim_state == "walk": plume_sway += sin(walk_t * 0.4) * 3.0
		draw_line(head_p + Vector2(0, -12 * sc), head_p + Vector2(fx * 2 * sc + plume_sway, -19 * sc), Color(0.55, 0.4, 0.25), 2.5 * sc)
		if is_boss:
			# Boss: dual plumes + horn ornaments
			draw_line(head_p + Vector2(-fx * 1 * sc, -12 * sc), head_p + Vector2(-fx * 2 * sc + plume_sway * 0.5, -18 * sc), Color(0.7, 0.12, 0.08), 2.5 * sc)
			# Gold horn ornaments
			draw_line(head_p + Vector2(-5 * sc, -5 * sc), head_p + Vector2(-8 * sc, -14 * sc), C_GOLD_M, 2.0 * sc)
			draw_line(head_p + Vector2(5 * sc, -5 * sc), head_p + Vector2(8 * sc, -14 * sc), C_GOLD_M, 2.0 * sc)
			draw_circle(head_p + Vector2(-8 * sc, -14 * sc), 1.5 * sc, Color(C_GOLD_M.r, C_GOLD_M.g, C_GOLD_M.b, 0.8))
			draw_circle(head_p + Vector2(8 * sc, -14 * sc), 1.5 * sc, Color(C_GOLD_M.r, C_GOLD_M.g, C_GOLD_M.b, 0.8))

		#  Face 
		var ex: float = head_p.x + fx * 3.5 * sc
		# Eyebrow
		draw_line(Vector2(ex - fx * 1.0 * sc, head_p.y - 4.0 * sc), Vector2(ex + fx * 2.5 * sc, head_p.y - 3.0 * sc),
			Color(0.20, 0.12, 0.05), 1.8 * sc)
		# Eye
		draw_circle(Vector2(ex, head_p.y - 1.5 * sc), 1.2 * sc, Color(0.12, 0.08, 0.02))
		draw_circle(Vector2(ex + fx * 0.3 * sc, head_p.y - 1.8 * sc), 0.5 * sc, Color(0.7, 0.6, 0.3, 0.6))
		# Nose
		draw_line(Vector2(head_p.x + fx * 2.0 * sc, head_p.y + 1.0 * sc),
			Vector2(head_p.x + fx * 3.5 * sc, head_p.y + 3.5 * sc), Color(C_SKIN_D.r, C_SKIN_D.g, C_SKIN_D.b, 0.5), 1.0)
		# Mouth
		draw_line(Vector2(head_p.x + fx * 1.5 * sc, head_p.y + 5.0 * sc),
			Vector2(head_p.x + fx * 4.5 * sc, head_p.y + 5.0 * sc), Color(0.45, 0.28, 0.18, 0.6), 1.2 * sc)
		# Beard (boss)
		if is_boss:
			for bi in 4:
				var bx := head_p.x + (bi - 1.5) * 2.0 * sc
				var bend := head_p.y + 7.0 * sc + bi * 1.5 * sc + sin(_t * 2.0 + bi) * 1.0
				draw_line(Vector2(bx, head_p.y + 4.5 * sc), Vector2(bx + sin(bi * 1.3) * 1.5, bend),
					Color(0.18, 0.12, 0.06, 0.6), 1.2)
			# Scar across face
			draw_line(head_p + Vector2(-3 * sc, -2 * sc), head_p + Vector2(2 * sc, 3 * sc),
				Color(0.5, 0.25, 0.2, 0.35), 1.0)

		#  3D ENHANCEMENT PASS 
		# Ambient occlusion
		draw_arc(Vector2(lean * sc, (-22 + breath) * sc), 5.0 * sc, 0, PI, 8, Color(0, 0, 0, 0.1), 2.5 * sc)
		draw_circle(lknee, 2.5 * sc, Color(0, 0, 0, 0.07))
		draw_circle(rknee, 2.5 * sc, Color(0, 0, 0, 0.07))
		# Torso shading  shadow side
		draw_colored_polygon(PackedVector2Array([
			Vector2((-8 + lean) * sc, -1 * sc), Vector2((-2 + lean) * sc, -1 * sc),
			Vector2((-3 + lean) * sc, (-22 + breath) * sc), Vector2((-7 + lean) * sc, (-22 + breath) * sc),
		]), Color(0, 0, 0, 0.08))
		# Rim lighting  right edge
		draw_line(Vector2((8 + lean) * sc, -1 * sc), Vector2((7 + lean) * sc, (-22 + breath) * sc),
			Color(1, 0.95, 0.85, 0.15), 1.5)
		# Specular
		draw_circle(head_p + Vector2(-2 * sc, -4 * sc), 1.5 * sc, Color(1, 1, 1, 0.12))
		draw_circle(Vector2((lean + 2) * sc, -12 * sc), 2.0 * sc, Color(1, 1, 1, 0.06))
		# Pauldron specular
		draw_circle(lpad + Vector2(1.5 * sc, -3 * sc), 2.0 * sc, Color(1, 1, 1, 0.1))
		draw_circle(rpad + Vector2(-1.5 * sc, -3 * sc), 2.0 * sc, Color(1, 1, 1, 0.1))

		#  Hit flash 
		if anim_state == "hit":
			draw_colored_polygon(PackedVector2Array([
				Vector2((-16 + lean) * sc, -35 * sc), Vector2((16 + lean) * sc, -35 * sc),
				Vector2((18 + lean) * sc, 8 * sc), Vector2((-18 + lean) * sc, 8 * sc),
			]), Color(1, 0.15, 0.05, 0.35))
			draw_colored_polygon(PackedVector2Array([
				Vector2((-16 + lean) * sc, -35 * sc), Vector2((16 + lean) * sc, -35 * sc),
				Vector2((16 + lean) * sc, 8 * sc), Vector2((-16 + lean) * sc, 8 * sc),
			]), Color(1, 1, 1, 0.12))


##  Cung th Mng C 
class MongolArcher extends Node2D:
	var facing_right := true
	var anim_state := "idle"
	var _t := 0.0
	var _draw_phase := 0.0  # 0..1 ko cung

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	func play_draw() -> void:
		anim_state = "draw"
		var tw := create_tween()
		tw.tween_property(self, "_draw_phase", 1.0, 0.3)

	func play_release() -> void:
		anim_state = "release"
		var tw := create_tween()
		tw.tween_property(self, "_draw_phase", 0.0, 0.1)
		tw.tween_callback(func() -> void:
			anim_state = "idle"
		)

	func play_hit() -> void:
		var prev: String = anim_state
		anim_state = "hit"
		var tw := create_tween()
		tw.tween_interval(0.12)
		tw.tween_callback(func() -> void:
			anim_state = prev
		)

	func _draw() -> void:
		var fx: float = 1.0 if facing_right else -1.0
		var idle_t: float = _t * 2.0
		var breath: float = sin(idle_t) * 0.8

		#  Colour palette 
		var C_SKIN   := Color(0.68, 0.52, 0.38)
		var C_SKIN_D := Color(0.55, 0.40, 0.28)
		var C_TUNIC  := Color(0.22, 0.35, 0.18)  # green tunic
		var C_TUNIC_L := Color(0.30, 0.42, 0.25)
		var C_LEATH  := Color(0.30, 0.22, 0.12)
		var C_LEATH_L := Color(0.40, 0.30, 0.18)
		var C_METAL  := Color(0.48, 0.45, 0.38)
		var C_METAL_L := Color(0.65, 0.62, 0.52)
		var C_BOW    := Color(0.48, 0.32, 0.14)
		var C_BOW_D  := Color(0.35, 0.22, 0.08)
		var C_HORN   := Color(0.72, 0.65, 0.48)
		var C_FUR    := Color(0.35, 0.28, 0.18)
		var C_FUR_L  := Color(0.48, 0.40, 0.28)

		#  Animation params 
		var lean := 0.0
		if anim_state == "draw": lean = -fx * _draw_phase * 3.5
		elif anim_state == "hit": lean = -fx * 5.0

		#  QUIVER (on back) 
		var qx := -fx * 6.0 + lean
		draw_colored_polygon(PackedVector2Array([
			Vector2(qx - 2.5, -6), Vector2(qx + 2.5, -6),
			Vector2(qx + 2.0, -28), Vector2(qx - 2.0, -28),
		]), C_LEATH)
		draw_line(Vector2(qx - 2.5, -6), Vector2(qx + 2.5, -6), Color(C_LEATH.r * 1.2, C_LEATH.g * 1.2, C_LEATH.b, 0.6), 1.5)
		# Arrow shafts in quiver
		for qi in 4:
			var ax := qx + (qi - 1.5) * 1.2
			draw_line(Vector2(ax, -28), Vector2(ax + sin(qi * 0.8) * 0.5, -22),
				Color(0.45, 0.35, 0.18, 0.6), 0.8)
			# Arrow fletchings
			draw_line(Vector2(ax - 0.8, -27.5), Vector2(ax, -26), Color(0.55, 0.15, 0.1, 0.5), 0.8)
			draw_line(Vector2(ax + 0.8, -27.5), Vector2(ax, -26), Color(0.55, 0.15, 0.1, 0.5), 0.8)
		# Quiver strap
		draw_line(Vector2(qx + 2.5, -12), Vector2(-qx * 0.3 + lean, -18 + breath), Color(C_LEATH.r, C_LEATH.g, C_LEATH.b, 0.5), 1.5)

		#  LEGS 
		var lhip := Vector2(fx * -4.5, 0)
		var lknee := Vector2(fx * -5.0, 7.5)
		var lankle := Vector2(fx * -5.5, 14.5)
		# Left thigh
		var ltdir := (lknee - lhip).normalized()
		var ltperp := Vector2(-ltdir.y, ltdir.x)
		draw_colored_polygon(PackedVector2Array([
			lhip + ltperp * 3.0, lhip - ltperp * 2.5,
			lknee - ltperp * 2.2, lknee + ltperp * 2.8,
		]), C_TUNIC)
		# Left shin
		var lsdir := (lankle - lknee).normalized()
		var lsperp := Vector2(-lsdir.y, lsdir.x)
		draw_colored_polygon(PackedVector2Array([
			lknee + lsperp * 2.5, lknee - lsperp * 2.2,
			lankle - lsperp * 1.8, lankle + lsperp * 2.2,
		]), C_LEATH)
		draw_line(lknee + lsperp * 2.5, lankle + lsperp * 2.2, Color(C_METAL_L.r, C_METAL_L.g, C_METAL_L.b, 0.18), 0.8)
		# Left boot
		draw_rect(Rect2(lankle + Vector2(-3.5, 0), Vector2(8, 4.5)), C_LEATH)

		# Right leg
		var rhip := Vector2(fx * 4.5, 0)
		var rknee := Vector2(fx * 3.5, 7.5)
		var rankle := Vector2(fx * 3.0, 14.5)
		var rtdir := (rknee - rhip).normalized()
		var rtperp := Vector2(-rtdir.y, rtdir.x)
		draw_colored_polygon(PackedVector2Array([
			rhip + rtperp * 3.0, rhip - rtperp * 2.5,
			rknee - rtperp * 2.2, rknee + rtperp * 2.8,
		]), C_TUNIC)
		var rsdir := (rankle - rknee).normalized()
		var rsperp := Vector2(-rsdir.y, rsdir.x)
		draw_colored_polygon(PackedVector2Array([
			rknee + rsperp * 2.5, rknee - rsperp * 2.2,
			rankle - rsperp * 1.8, rankle + rsperp * 2.2,
		]), C_LEATH)
		draw_line(rknee + rsperp * 2.5, rankle + rsperp * 2.2, Color(C_METAL_L.r, C_METAL_L.g, C_METAL_L.b, 0.18), 0.8)
		draw_rect(Rect2(rankle + Vector2(-3.5, 0), Vector2(8, 4.5)), C_LEATH)

		#  TORSO  LIGHT LEATHER ARMOR 
		# Tunic base
		draw_colored_polygon(PackedVector2Array([
			Vector2(-7 + lean, -1), Vector2(7 + lean, -1),
			Vector2(6 + lean, -21 + breath), Vector2(-6 + lean, -21 + breath),
		]), C_TUNIC)
		# Leather chest piece
		draw_colored_polygon(PackedVector2Array([
			Vector2(-5.5 + lean, -4), Vector2(5.5 + lean, -4),
			Vector2(5 + lean, -18 + breath), Vector2(-5 + lean, -18 + breath),
		]), C_LEATH)
		# Stitching lines
		for si in 3:
			var sy := -6.0 - si * 4.5 + breath * 0.5
			draw_line(Vector2(-5 + lean, sy), Vector2(5 + lean, sy),
				Color(C_LEATH_L.r, C_LEATH_L.g, C_LEATH_L.b, 0.3), 0.6)
		# Center seam
		draw_line(Vector2(lean, -4), Vector2(lean, -18 + breath), Color(C_LEATH_L.r, C_LEATH_L.g, C_LEATH_L.b, 0.25), 0.8)
		# Side edges
		draw_line(Vector2(-7 + lean, -1), Vector2(-6 + lean, -21 + breath), C_TUNIC_L, 1.2)
		draw_line(Vector2(7 + lean, -1), Vector2(6 + lean, -21 + breath), C_TUNIC_L, 1.2)
		# Belt
		draw_colored_polygon(PackedVector2Array([
			Vector2(-7 + lean, -2), Vector2(7 + lean, -2),
			Vector2(7 + lean, 0), Vector2(-7 + lean, 0),
		]), C_LEATH)
		draw_line(Vector2(-7 + lean, -2), Vector2(7 + lean, -2), Color(0.5, 0.4, 0.2), 1.0)
		draw_circle(Vector2(lean, -1), 1.5, C_METAL)

		#  ARMS 
		var arm_base := Vector2(lean, -17 + breath)
		# Left arm (holds bow)
		var la_sh := arm_base + Vector2(fx * -6, 0)
		var bow_hand := la_sh + Vector2(fx * -12, 3.0 - _draw_phase * 2.0)
		draw_line(la_sh, bow_hand, Color(C_TUNIC_L.r, C_TUNIC_L.g, C_TUNIC_L.b, 0.9), 4.5)
		# Left bracer
		var la_mid := (la_sh + bow_hand) * 0.5 + Vector2(fx * -2, 1)
		var labd := (bow_hand - la_mid).normalized()
		var labp := Vector2(-labd.y, labd.x) * 3.0
		draw_colored_polygon(PackedVector2Array([la_mid + labp, la_mid - labp, bow_hand - labp * 0.7, bow_hand + labp * 0.7]), C_LEATH)
		draw_line(la_mid + labp, bow_hand + labp * 0.7, Color(C_METAL_L.r, C_METAL_L.g, C_METAL_L.b, 0.2), 0.7)
		# Hand
		draw_circle(bow_hand, 2.2, C_SKIN)

		#  COMPOSITE RECURVE BOW 
		var bow_cx := bow_hand.x
		var bow_cy := bow_hand.y
		# Recurve bow  thicker with material layers
		var bow_pts := PackedVector2Array()
		for i in 17:
			var t: float = float(i) / 16.0
			var ang: float = (t - 0.5) * PI * 0.85
			# Recurve tips curve back
			var recurve := 0.0
			if t < 0.15 or t > 0.85:
				recurve = (0.15 - minf(t, 1.0 - t)) * fx * 25.0
			var bx: float = bow_cx + fx * cos(ang) * 5 + recurve
			var by: float = bow_cy + sin(ang) * 18
			bow_pts.append(Vector2(bx, by))
		# Draw bow body
		for i in range(bow_pts.size() - 1):
			var t := float(i) / (bow_pts.size() - 1)
			var bw := 3.0 - absf(t - 0.5) * 3.5
			draw_line(bow_pts[i], bow_pts[i + 1], C_BOW, maxf(bw, 1.5))
		# Horn tips (recurve ends)
		draw_circle(bow_pts[0], 2.0, C_HORN)
		draw_circle(bow_pts[bow_pts.size() - 1], 2.0, C_HORN)
		# Decorative wrapping at grip
		var grip_idx := bow_pts.size() / 2
		draw_circle(bow_pts[grip_idx], 3.5, C_LEATH)
		draw_circle(bow_pts[grip_idx], 2.5, C_BOW_D)
		# Highlight on bow
		for i in range(bow_pts.size() - 1):
			draw_line(bow_pts[i] + Vector2(fx * 1.5, 0), bow_pts[i + 1] + Vector2(fx * 1.5, 0),
				Color(C_HORN.r, C_HORN.g, C_HORN.b, 0.2), 0.7)

		# Bowstring
		var string_pull: float = _draw_phase * 9.0
		var string_mid := Vector2(bow_cx + fx * string_pull, bow_cy)
		draw_line(bow_pts[0], string_mid, Color(0.65, 0.58, 0.42), 1.2)
		draw_line(bow_pts[bow_pts.size() - 1], string_mid, Color(0.65, 0.58, 0.42), 1.2)

		# Right arm (draws string)
		var ra_sh := arm_base + Vector2(fx * 6, 0)
		var rarm_end := string_mid
		draw_line(ra_sh, rarm_end, Color(C_TUNIC_L.r, C_TUNIC_L.g, C_TUNIC_L.b, 0.9), 4.5)
		# Right bracer
		var ra_mid := (ra_sh + rarm_end) * 0.5
		var rabd := (rarm_end - ra_mid).normalized()
		var rabp := Vector2(-rabd.y, rabd.x) * 2.5
		draw_colored_polygon(PackedVector2Array([ra_mid + rabp, ra_mid - rabp, rarm_end - rabp * 0.6, rarm_end + rabp * 0.6]), C_LEATH)
		# Hand
		draw_circle(rarm_end, 2.0, C_SKIN)

		# Arrow on string (when drawing)
		if _draw_phase > 0.15:
			var arr_start := string_mid
			var arr_end := arr_start + Vector2(-fx * 20, 0)
			# Arrow shaft
			draw_line(arr_start, arr_end, Color(0.45, 0.35, 0.18), 1.5)
			# Arrowhead  more detailed
			draw_colored_polygon(PackedVector2Array([
				arr_end, arr_end + Vector2(-fx * 5, -2.5), arr_end + Vector2(-fx * 3, 0),
				arr_end + Vector2(-fx * 5, 2.5),
			]), Color(0.38, 0.38, 0.42))
			draw_line(arr_end, arr_end + Vector2(-fx * 5, -2.5), Color(C_METAL_L.r, C_METAL_L.g, C_METAL_L.b, 0.4), 0.6)
			# Fletching
			draw_line(arr_start + Vector2(fx * 1, -2), arr_start + Vector2(fx * 4, 0), Color(0.55, 0.15, 0.08, 0.7), 1.2)
			draw_line(arr_start + Vector2(fx * 1, 2), arr_start + Vector2(fx * 4, 0), Color(0.55, 0.15, 0.08, 0.7), 1.2)
			# Arrow glow when fully drawn
			if _draw_phase > 0.8:
				draw_line(arr_end, arr_start, Color(1, 0.8, 0.3, 0.15), 4.0, true)

		#  HEAD 
		var hb := sin(idle_t) * 1.0
		var head_p := Vector2(lean, -26 + hb + breath)
		# Neck
		draw_colored_polygon(PackedVector2Array([
			Vector2(lean - 3.5, -21 + breath), Vector2(lean + 3.5, -21 + breath),
			head_p + Vector2(2.5, 6.5), head_p + Vector2(-2.5, 6.5),
		]), C_SKIN)
		# Head
		draw_circle(head_p, 6.5, C_SKIN)
		# Jaw shadow
		draw_arc(head_p + Vector2(0, 2.5), 5.0, 0, PI, 10, C_SKIN_D, 2.0)
		# Leather cap
		var cap := PackedVector2Array([
			head_p + Vector2(-6.5, -1.5), head_p + Vector2(-5, -5),
			head_p + Vector2(-2.5, -9), head_p + Vector2(0, -10),
			head_p + Vector2(2.5, -9), head_p + Vector2(5, -5),
			head_p + Vector2(6.5, -1.5),
		])
		draw_colored_polygon(cap, C_FUR)
		# Fur brim
		draw_line(head_p + Vector2(-6.5, -1.5), head_p + Vector2(6.5, -1.5), C_FUR_L, 3.0)
		# Cap stitching
		draw_line(head_p + Vector2(0, -10), head_p + Vector2(0, -1.5), Color(C_LEATH_L.r, C_LEATH_L.g, C_LEATH_L.b, 0.25), 0.6)
		# Hat specular
		draw_circle(head_p + Vector2(-1.5, -7), 2.0, Color(1, 1, 1, 0.07))

		#  Face 
		var ex: float = head_p.x + fx * 3.5
		# Eyebrow
		draw_line(Vector2(ex - fx * 0.5, head_p.y - 4.5), Vector2(ex + fx * 2.0, head_p.y - 3.5),
			Color(0.22, 0.14, 0.06), 1.5)
		# Eye
		draw_circle(Vector2(ex, head_p.y - 1.5), 1.2, Color(0.12, 0.08, 0.02))
		draw_circle(Vector2(ex + fx * 0.3, head_p.y - 1.8), 0.45, Color(0.65, 0.55, 0.3, 0.55))
		# Nose
		draw_line(Vector2(head_p.x + fx * 1.5, head_p.y + 1.0),
			Vector2(head_p.x + fx * 3.0, head_p.y + 3.0), Color(C_SKIN_D.r, C_SKIN_D.g, C_SKIN_D.b, 0.45), 0.9)
		# Mouth
		draw_line(Vector2(head_p.x + fx * 1.0, head_p.y + 4.5),
			Vector2(head_p.x + fx * 4.0, head_p.y + 4.5), Color(0.45, 0.28, 0.18, 0.5), 1.0)

		#  3D ENHANCEMENT PASS 
		# Ambient occlusion
		draw_arc(Vector2(lean, -21 + breath), 4.5, 0, PI, 8, Color(0, 0, 0, 0.1), 2.0)
		draw_circle(lknee, 2.2, Color(0, 0, 0, 0.07))
		draw_circle(rknee, 2.2, Color(0, 0, 0, 0.07))
		# Torso shadow side
		draw_colored_polygon(PackedVector2Array([
			Vector2(-7 + lean, -1), Vector2(-2 + lean, -1),
			Vector2(-3 + lean, -21 + breath), Vector2(-6 + lean, -21 + breath),
		]), Color(0, 0, 0, 0.07))
		# Rim light
		draw_line(Vector2(7 + lean, -1), Vector2(6 + lean, -21 + breath),
			Color(1, 0.95, 0.85, 0.14), 1.3)
		# Specular
		draw_circle(head_p + Vector2(-1.5, -3), 1.5, Color(1, 1, 1, 0.1))
		draw_circle(Vector2(lean + 2, -11), 1.8, Color(1, 1, 1, 0.05))
		# Bow handle specular
		draw_circle(bow_pts[grip_idx] + Vector2(-fx * 1, 0), 1.5, Color(1, 1, 1, 0.12))

		#  Hit flash 
		if anim_state == "hit":
			draw_colored_polygon(PackedVector2Array([
				Vector2(-14 + lean, -32), Vector2(14 + lean, -32),
				Vector2(16 + lean, 8), Vector2(-16 + lean, 8),
			]), Color(1, 0.15, 0.05, 0.35))
			draw_colored_polygon(PackedVector2Array([
				Vector2(-14 + lean, -32), Vector2(14 + lean, -32),
				Vector2(14 + lean, 8), Vector2(-14 + lean, 8),
			]), Color(1, 1, 1, 0.1))


# 
# COMBAT VFX
# 


## Vt chm
class SlashArc extends Node2D:
	var facing_right := true
	var _life := 0.0
	var _max_life := 0.25
	func _ready() -> void:
		var tw := create_tween()
		tw.tween_property(self, "_life", _max_life, _max_life)
		tw.tween_callback(queue_free)
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		var p: float = _life / _max_life
		var a: float = 1.0 - p
		var d: float = 1.0 if facing_right else -1.0
		var sa: float = -PI * 0.6 if facing_right else PI * 0.4
		var ea: float = sa + d * PI * 0.7 * (0.3 + p * 0.7)
		var r: float = 30.0 + p * 25.0
		_arc(Vector2.ZERO, r, sa, ea, Color(1, 0.7, 0.2, a * 0.3), 14.0)
		_arc(Vector2.ZERO, r, sa, ea, Color(1, 0.95, 0.8, a * 0.8), 6.0)
		_arc(Vector2.ZERO, r, sa, ea, Color(1, 1, 1, a), 2.5)
		# Trail
		_arc(Vector2.ZERO, r - 5, sa, ea, Color(1, 0.5, 0.1, a * 0.2), 8.0)
	func _arc(c: Vector2, radius: float, s: float, e: float, col: Color, w: float) -> void:
		var step: float = (e - s) / 20.0
		for i in 20:
			var a1: float = s + step * i
			var a2: float = s + step * (i + 1)
			draw_line(c + Vector2(cos(a1), sin(a1)) * radius, c + Vector2(cos(a2), sin(a2)) * radius, col, w, true)


## Tia la
class HitSpark extends Node2D:
	var _vel := Vector2.ZERO
	var _life := 0.0
	var _ml := 0.3
	var _col := Color.WHITE
	var _sz := 2.0
	func _ready() -> void:
		_vel = Vector2(randf_range(-140, 140), randf_range(-200, -50))
		_ml = randf_range(0.15, 0.4)
		_sz = randf_range(1.5, 5.0)
		_col = Color(randf_range(0.9, 1.0), randf_range(0.4, 0.9), randf_range(0.05, 0.4))
		var tw := create_tween()
		tw.tween_property(self, "_life", _ml, _ml)
		tw.tween_callback(queue_free)
	func _process(d: float) -> void:
		position += _vel * d
		_vel.y += 450 * d
		_vel *= 0.97
		queue_redraw()
	func _draw() -> void:
		var a: float = 1.0 - (_life / _ml)
		draw_circle(Vector2.ZERO, _sz * a, Color(_col.r, _col.g, _col.b, a))
		draw_circle(Vector2.ZERO, _sz * 0.4 * a, Color(1, 1, 1, a * 0.8))


## Sng xung kch
class ShockwaveRing extends Node2D:
	var _life := 0.0
	var _ml := 0.5
	func _ready() -> void:
		var tw := create_tween()
		tw.tween_property(self, "_life", _ml, _ml)
		tw.tween_callback(queue_free)
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		var prog: float = _life / _ml
		for ri in 3:
			var delay: float = ri * 0.12
			if prog <= delay: continue
			var rp: float = clampf(prog - delay, 0.0, 1.0) / (1.0 - delay)
			var radius: float = 20.0 + rp * 80.0
			var alpha: float = (1.0 - rp) * 0.5
			var pts := PackedVector2Array()
			for j in 25:
				var ang: float = TAU * j / 24.0
				pts.append(Vector2(cos(ang) * radius, sin(ang) * radius * 0.5))
			for j in range(pts.size() - 1):
				draw_line(pts[j], pts[j + 1], Color(1, 0.8 - ri * 0.15, 0.3, alpha), 2.5 - ri * 0.5, true)


## Bi t
class DustParticle extends Node2D:
	var _life := 0.0
	var _ml := 0.3
	var _vel := Vector2.ZERO
	var _sz := 3.0
	func _ready() -> void:
		_ml = randf_range(0.2, 0.45)
		_vel = Vector2(randf_range(-35, 35), randf_range(-18, 5))
		_sz = randf_range(2, 6)
		var tw := create_tween()
		tw.tween_property(self, "_life", _ml, _ml)
		tw.tween_callback(queue_free)
	func _process(d: float) -> void:
		position += _vel * d
		_vel *= 0.95
		queue_redraw()
	func _draw() -> void:
		var a: float = (1.0 - _life / _ml) * 0.5
		draw_circle(Vector2.ZERO, _sz, Color(0.55, 0.45, 0.3, a))


## Mi tn
class ArrowProjectile extends Node2D:
	var dir := Vector2.RIGHT
	var speed := 300.0
	var _life := 0.0
	func _ready() -> void:
		var tw := create_tween()
		tw.tween_property(self, "_life", 3.0, 3.0)
		tw.tween_callback(queue_free)
	func _process(d: float) -> void:
		position += dir * speed * d
		rotation = dir.angle()
		queue_redraw()
	func _draw() -> void:
		draw_line(Vector2(-22, 0), Vector2(6, 0), Color(0.4, 0.3, 0.15), 2.0)
		draw_colored_polygon(PackedVector2Array([Vector2(6, 0), Vector2(0, -3), Vector2(0, 3)]), Color(0.3, 0.3, 0.3))
		draw_line(Vector2(-22, 0), Vector2(-20, -3), Color(0.5, 0.4, 0.3), 1.5)
		draw_line(Vector2(-22, 0), Vector2(-20, 3), Color(0.5, 0.4, 0.3), 1.5)



# 
# ENHANCED COMBAT VFX  Attack Effects, Skill Effects
# 


## Vt chm sng  glowing slash trail with color variation per combo hit
class GlowSlashTrail extends Node2D:
	var facing_right := true
	var combo_hit := 1           # 1=orange, 2=blue, 3=gold+wide
	var _life := 0.0
	var _max_life := 0.28
	func _ready() -> void:
		var tw := create_tween()
		tw.tween_property(self, "_life", _max_life, _max_life)
		tw.tween_callback(queue_free)
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		var p: float = _life / _max_life
		var fade: float = 1.0 - p
		var d: float = 1.0 if facing_right else -1.0
		var sa: float = -PI * 0.65 if facing_right else PI * 0.35
		var span: float = PI * (0.75 + (combo_hit - 1) * 0.12)
		var ea: float = sa + d * span * (0.25 + p * 0.75)
		var r: float = 28.0 + p * 30.0 + (combo_hit - 1) * 6.0

		var outer_col: Color
		var mid_col: Color
		var outer_width: float
		match combo_hit:
			1:
				outer_col = Color(1.0, 0.65, 0.15, fade * 0.35)
				mid_col   = Color(1.0, 0.9, 0.5, fade * 0.85)
				outer_width = 14.0
			2:
				outer_col = Color(0.3, 0.7, 1.0, fade * 0.35)
				mid_col   = Color(0.7, 0.95, 1.0, fade * 0.85)
				outer_width = 16.0
			3:
				outer_col = Color(1.0, 0.9, 0.15, fade * 0.45)
				mid_col   = Color(1.0, 1.0, 0.8, fade * 0.9)
				outer_width = 22.0
			_:
				outer_col = Color(1.0, 0.65, 0.15, fade * 0.35)
				mid_col   = Color(1.0, 0.9, 0.5, fade * 0.85)
				outer_width = 14.0

		_arc(Vector2.ZERO, r, sa, ea, outer_col, outer_width)
		_arc(Vector2.ZERO, r, sa, ea, mid_col, 6.0)
		_arc(Vector2.ZERO, r, sa, ea, Color(1, 1, 1, fade), 2.5)
		_arc(Vector2.ZERO, r - 6, sa, ea, Color(outer_col.r, outer_col.g, outer_col.b, fade * 0.25), 9.0)
		# Inner bright core
		_arc(Vector2.ZERO, r + 4, sa, ea, Color(1, 1, 1, fade * 0.3), 3.5)

	func _arc(c: Vector2, radius: float, s: float, e: float, col: Color, w: float) -> void:
		var step: float = (e - s) / 22.0
		for i in 22:
			var a1: float = s + step * i
			var a2: float = s + step * (i + 1)
			draw_line(c + Vector2(cos(a1), sin(a1)) * radius,
					  c + Vector2(cos(a2), sin(a2)) * radius, col, w, true)


## V n kt combo 3  radial burst for finishing combo
class ComboFinisherBurst extends Node2D:
	var _life := 0.0
	var _ml := 0.4
	func _ready() -> void:
		var tw := create_tween()
		tw.tween_property(self, "_life", _ml, _ml)
		tw.tween_callback(queue_free)
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		var prog := _life / _ml
		var fade := 1.0 - prog
		# Expanding ring burst
		for ri in 4:
			var delay := ri * 0.06
			if prog <= delay: continue
			var rp := clampf((prog - delay) / (1.0 - delay), 0.0, 1.0)
			var rad := 15.0 + rp * 80.0
			var alpha := (1.0 - rp) * 0.7
			var ring_pts := PackedVector2Array()
			for j in 33:
				var ang: float = TAU * j / 32.0
				ring_pts.append(Vector2(cos(ang) * rad, sin(ang) * rad * 0.5))
			for j in range(ring_pts.size() - 1):
				draw_line(ring_pts[j], ring_pts[j + 1],
					Color(1.0, 0.85 - ri * 0.12, 0.2, alpha), 3.5 - ri * 0.5, true)
		# Radial spikes
		for i in 12:
			var ang: float = TAU * i / 12.0 + prog * 0.5
			var spike_len := (20.0 + prog * 60.0) * fade
			var spike_start := Vector2(cos(ang), sin(ang) * 0.5) * 10.0
			var spike_end := Vector2(cos(ang), sin(ang) * 0.5) * spike_len
			draw_line(spike_start, spike_end, Color(1.0, 0.9, 0.3, fade * 0.8), 2.5, true)
			draw_line(spike_start, spike_end, Color(1, 1, 1, fade * 0.5), 1.0, true)
		# Bright central flash
		draw_circle(Vector2.ZERO, 18.0 * fade, Color(1.0, 0.92, 0.5, fade * 0.4))
		draw_circle(Vector2.ZERO, 8.0 * fade, Color(1, 1, 1, fade * 0.7))


## Bng lt  motion trail afterimage during Skill Q dash
class DashAfterimage extends Node2D:
	var facing_right := true
	var _alpha := 0.45
	func _ready() -> void:
		var tw := create_tween()
		tw.tween_property(self, "_alpha", 0.0, 0.35)
		tw.tween_callback(queue_free)
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		if _alpha <= 0.01: return
		var fx: float = 1.0 if facing_right else -1.0
		var a := _alpha
		# Ghost silhouette of the warrior  simplified for speed
		draw_line(Vector2(fx * -4, 0), Vector2(fx * -4, 8), Color(0.3, 0.7, 1.0, a * 0.7), 4.5)
		draw_line(Vector2(fx * 4, 0), Vector2(fx * 4, 8), Color(0.3, 0.7, 1.0, a * 0.7), 4.5)
		var ghost_torso := PackedVector2Array([
			Vector2(-9, -2), Vector2(9, -2), Vector2(8, -26), Vector2(-8, -26),
		])
		draw_colored_polygon(ghost_torso, Color(0.35, 0.7, 1.0, a * 0.5))
		draw_circle(Vector2(0, -34), 8, Color(0.4, 0.8, 1.0, a * 0.4))
		# Dash streak lines going backward
		for i in 5:
			var sy := -6.0 - i * 6.0
			var llen := randf_range(15, 45)
			draw_line(Vector2(-fx * 2, sy), Vector2(-fx * llen, sy + randf_range(-2, 2)),
				Color(0.5, 0.85, 1.0, a * (0.5 - i * 0.07)), 1.5, true)


## Hiu ng xoay  360 spin ring for Skill E
class SpinSlashEffect extends Node2D:
	var _life := 0.0
	var _ml := 0.65
	func _ready() -> void:
		var tw := create_tween()
		tw.tween_property(self, "_life", _ml, _ml)
		tw.tween_callback(queue_free)
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		var prog := _life / _ml
		var fade := 1.0 - prog
		var spin := prog * TAU * 1.5      # full 1.5 rotations
		var base_r := 20.0 + prog * 80.0

		# Three rotating arcs offset by 120
		for arc_i in 3:
			var arc_offset := arc_i * TAU / 3.0
			var sa := spin + arc_offset
			var ea := sa + PI * 1.0
			var arc_pts := PackedVector2Array()
			var steps := 28
			for i in steps + 1:
				var ang := sa + (ea - sa) * float(i) / steps
				arc_pts.append(Vector2(cos(ang) * base_r, sin(ang) * base_r * 0.55))
			for i in range(arc_pts.size() - 1):
				var t := float(i) / steps
				var alpha_t := sin(t * PI) * fade
				draw_line(arc_pts[i], arc_pts[i + 1],
					Color(0.4, 0.85, 1.0, alpha_t * 0.85), 6.0 - arc_i * 1.0, true)
				draw_line(arc_pts[i], arc_pts[i + 1],
					Color(1.0, 1.0, 1.0, alpha_t * 0.6), 2.0, true)

		# Outer expanding glow ring
		var ring_pts := PackedVector2Array()
		var outer_r := base_r + 8.0
		for j in 37:
			var ang: float = TAU * j / 36.0
			ring_pts.append(Vector2(cos(ang) * outer_r, sin(ang) * outer_r * 0.55))
		for j in range(ring_pts.size() - 1):
			draw_line(ring_pts[j], ring_pts[j + 1],
				Color(0.6, 0.9, 1.0, fade * 0.35), 4.0, true)

		# Center glow
		draw_circle(Vector2.ZERO, 12.0 * fade, Color(0.5, 0.9, 1.0, fade * 0.3))
		draw_circle(Vector2.ZERO, 5.0 * fade, Color(1.0, 1.0, 1.0, fade * 0.6))


## Ht skill  glowing lifted particle for skill activation
class SkillParticle extends Node2D:
	var _vel := Vector2.ZERO
	var _life := 0.0
	var _ml := 0.55
	var _col := Color(0.5, 0.85, 1.0)
	var _sz := 3.5
	func _ready() -> void:
		var ang := randf_range(0, TAU)
		var spd := randf_range(30, 120)
		_vel = Vector2(cos(ang) * spd, sin(ang) * spd - 40)
		_ml = randf_range(0.3, 0.6)
		_sz = randf_range(2.0, 5.5)
		var h := randf_range(0.0, 0.2)  # hue offset for variety
		if randf() > 0.5:
			_col = Color(0.35 + h, 0.78 + h * 0.3, 1.0)
		else:
			_col = Color(1.0, 0.75 + h, 0.15 + h)
		var tw := create_tween()
		tw.tween_property(self, "_life", _ml, _ml)
		tw.tween_callback(queue_free)
	func _process(d: float) -> void:
		position += _vel * d
		_vel.y -= 60.0 * d  # float upward
		_vel *= 0.96
		queue_redraw()
	func _draw() -> void:
		var prog := 1.0 - (_life / _ml)
		var fade := minf(prog * 3.0, 1.0) * (1.0 - prog)
		# Outer glow
		draw_circle(Vector2.ZERO, _sz * 2.5, Color(_col.r, _col.g, _col.b, fade * 0.25))
		# Core
		draw_circle(Vector2.ZERO, _sz * fade, Color(_col.r, _col.g, _col.b, fade * 0.9))
		# Inner bright
		draw_circle(Vector2.ZERO, _sz * 0.4 * fade, Color(1, 1, 1, fade))


## Vt chuyn ng  motion blur trail
class MotionTrail extends Node2D:
	var _positions: Array[Vector2] = []
	var _max_pts := 8
	var _alpha := 0.5
	var _width := 6.0
	var _col := Color(0.4, 0.8, 1.0)
	func _ready() -> void:
		var tw := create_tween()
		tw.tween_property(self, "_alpha", 0.0, 0.3)
		tw.tween_callback(queue_free)
	func _process(_d: float) -> void:
		queue_redraw()
	func add_point(p: Vector2) -> void:
		_positions.append(p)
		if _positions.size() > _max_pts:
			_positions.remove_at(0)
	func _draw() -> void:
		if _positions.size() < 2: return
		for i in range(_positions.size() - 1):
			var t = float(i) / (_positions.size() - 1)
			var a = t * _alpha
			draw_line(_positions[i], _positions[i + 1],
				Color(_col.r, _col.g, _col.b, a), _width * t, true)





## Vt kim bm theo v kh  sword trail ribbon attached to weapon bone
class WeaponSlashTrail extends Node2D:
	## The DaiVietWarrior node to read sword positions from
	var warrior_ref: Node2D = null
	var combo_hit := 1        # 1=orange, 2=blue, 3=gold
	var _life := 0.0
	var _max_life := 0.32
	var _trail_tips: Array[Vector2] = []   # sword tip history
	var _trail_hands: Array[Vector2] = []  # sword hand history
	var _max_trail := 12
	var _active := true

	func _ready() -> void:
		var tw := create_tween()
		tw.tween_property(self, "_life", _max_life, _max_life)
		tw.tween_callback(func() -> void:
			_active = false
		)
		var tw2 := create_tween()
		tw2.tween_interval(_max_life + 0.15)
		tw2.tween_callback(queue_free)

	func _process(_d: float) -> void:
		if _active and warrior_ref and is_instance_valid(warrior_ref):
			var w: CombatVFX.DaiVietWarrior = warrior_ref as CombatVFX.DaiVietWarrior
			if w:
				var tip_global := warrior_ref.global_position + w.sword_tip_pos * warrior_ref.scale
				var hand_global := warrior_ref.global_position + w.sword_hand_pos * warrior_ref.scale
				var tip_local := to_local(tip_global) if get_parent() else tip_global
				var hand_local := to_local(hand_global) if get_parent() else hand_global
				_trail_tips.append(tip_local)
				_trail_hands.append(hand_local)
				if _trail_tips.size() > _max_trail:
					_trail_tips.remove_at(0)
					_trail_hands.remove_at(0)
		queue_redraw()

	func _draw() -> void:
		if _trail_tips.size() < 3: return
		var prog := _life / _max_life
		var base_fade := 1.0 - prog
		var glow_col: Color
		var core_col: Color
		match combo_hit:
			1:
				glow_col = Color(1.0, 0.65, 0.15)
				core_col = Color(1.0, 0.92, 0.55)
			2:
				glow_col = Color(0.3, 0.7, 1.0)
				core_col = Color(0.75, 0.95, 1.0)
			3:
				glow_col = Color(1.0, 0.88, 0.15)
				core_col = Color(1.0, 1.0, 0.8)
			_:
				glow_col = Color(1.0, 0.65, 0.15)
				core_col = Color(1.0, 0.92, 0.55)
		for i in range(_trail_tips.size() - 1):
			var t := float(i) / float(_trail_tips.size() - 1)
			var fade := t * base_fade
			var t0_tip := _trail_tips[i]
			var t0_hand := _trail_hands[i]
			var t1_tip := _trail_tips[i + 1]
			var t1_hand := _trail_hands[i + 1]
			if fade > 0.02 and t0_hand.distance_to(t1_hand) > 0.5:
				draw_line(t0_tip, t1_tip,
					Color(glow_col.r, glow_col.g, glow_col.b, fade * 0.3),
					3.0 + (1.0 - t) * 4.0)
				draw_line(t0_hand, t1_hand,
					Color(glow_col.r, glow_col.g, glow_col.b, fade * 0.1),
					2.0 + (1.0 - t) * 2.0)
			var t0_mid := t0_hand.lerp(t0_tip, 0.5)
			var t1_mid := t1_hand.lerp(t1_tip, 0.5)
			if fade > 0.05 and t0_mid.distance_to(t1_mid) > 0.5:
				draw_line(t0_mid, t1_mid,
					Color(core_col.r, core_col.g, core_col.b, fade * 0.5),
					2.0 + (1.0 - t) * 3.0)
		if _trail_tips.size() > 0 and base_fade > 0.1:
			var tip := _trail_tips[_trail_tips.size() - 1]
			draw_circle(tip, 6.0, Color(glow_col.r, glow_col.g, glow_col.b, base_fade * 0.5))
			draw_circle(tip, 3.0, Color(core_col.r, core_col.g, core_col.b, base_fade * 0.75))
			draw_circle(tip, 1.5, Color(1, 1, 1, base_fade * 0.9))
		for i in range(_trail_tips.size() - 1):
			var t := float(i) / float(_trail_tips.size() - 1)
			var fade := t * base_fade
			draw_line(_trail_tips[i], _trail_tips[i + 1],
				Color(core_col.r, core_col.g, core_col.b, fade * 0.6),
				maxf(3.0 * fade, 0.5), true)


## Flash sng va chm  bright impact light at weapon hit point
class HitImpactFlash extends Node2D:
	var _life := 0.0
	var _ml := 0.18
	var _col := Color(1.0, 0.95, 0.7)
	func _ready() -> void:
		var tw := create_tween()
		tw.tween_property(self, "_life", _ml, _ml)
		tw.tween_callback(queue_free)
	func _process(_d: float) -> void:
		queue_redraw()
	func _draw() -> void:
		var prog := _life / _ml
		var fade := 1.0 - prog
		var expand := 1.0 + prog * 2.5
		draw_circle(Vector2.ZERO, 14.0 * expand, Color(_col.r, _col.g, _col.b, fade * 0.15))
		draw_circle(Vector2.ZERO, 8.0 * expand, Color(_col.r, _col.g, _col.b, fade * 0.35))
		draw_circle(Vector2.ZERO, 4.0 * expand, Color(1, 1, 1, fade * 0.6))
		draw_circle(Vector2.ZERO, 1.5, Color(1, 1, 1, fade * 0.9))
		for si in 4:
			var ang := PI * 0.25 * si + prog * 0.5
			var spike_len := 12.0 * expand * fade
			draw_line(Vector2.ZERO, Vector2(cos(ang), sin(ang)) * spike_len,
				Color(1, 1, 1, fade * 0.5), 1.5, true)


## Lu qun i Vit
class TentDaiViet extends Node2D:
	var tent_w := 80.0
	var tent_h := 70.0
	func _draw() -> void:
		draw_colored_polygon(PackedVector2Array([
			Vector2(-tent_w * 0.6, 0), Vector2(tent_w * 0.6, 0),
			Vector2(tent_w * 0.5, 5), Vector2(-tent_w * 0.5, 5),
		]), Color(0, 0, 0, 0.15))
		draw_colored_polygon(PackedVector2Array([
			Vector2(-tent_w * 0.5, 0), Vector2(0, -tent_h), Vector2(tent_w * 0.5, 0),
		]), Color(0.55, 0.25, 0.15))
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, -tent_h), Vector2(tent_w * 0.5, 0), Vector2(tent_w * 0.15, -tent_h * 0.3),
		]), Color(0.65, 0.32, 0.2))
		draw_colored_polygon(PackedVector2Array([
			Vector2(-tent_w * 0.12, 0), Vector2(-tent_w * 0.05, -tent_h * 0.45),
			Vector2(tent_w * 0.05, -tent_h * 0.45), Vector2(tent_w * 0.12, 0),
		]), Color(0.2, 0.1, 0.08))
		draw_line(Vector2(0, -tent_h), Vector2(0, -tent_h - 15), Color(0.4, 0.3, 0.15), 3)


## C i Vit (animated)
class FlagDaiViet extends Node2D:
	var flag_h := 80.0
	var _t := 0.0
	func _process(d: float) -> void:
		_t += d
		queue_redraw()
	func _draw() -> void:
		draw_line(Vector2(0, 0), Vector2(0, -flag_h), Color(0.45, 0.3, 0.15), 3.0)
		draw_circle(Vector2(0, -flag_h), 3, Color(0.7, 0.55, 0.2))
		var fw := 45.0
		var fh := 30.0
		var pts := PackedVector2Array()
		for i in 9:
			var t: float = float(i) / 8.0
			var wave: float = sin(_t * 3.0 + t * TAU) * 4.0 * t
			pts.append(Vector2(t * fw, -flag_h + 5 + wave))
		for i in range(8, -1, -1):
			var t: float = float(i) / 8.0
			var wave: float = sin(_t * 3.0 + t * TAU + 0.5) * 4.0 * t
			pts.append(Vector2(t * fw, -flag_h + 5 + fh + wave))
		draw_colored_polygon(pts, Color(0.8, 0.15, 0.1))
		var my: float = -flag_h + 5 + fh * 0.5
		var mw: float = sin(_t * 3.0 + PI) * 3.0
		draw_line(Vector2(fw * 0.2, my - 4 + mw), Vector2(fw * 0.7, my - 4 + mw), Color(0.9, 0.75, 0.15), 2.5)


## Gi v kh
class WeaponRack extends Node2D:
	func _draw() -> void:
		draw_rect(Rect2(-25, -5, 50, 8), Color(0.4, 0.25, 0.12))
		draw_rect(Rect2(-22, -35, 4, 35), Color(0.35, 0.22, 0.1))
		draw_rect(Rect2(18, -35, 4, 35), Color(0.35, 0.22, 0.1))
		draw_line(Vector2(-15, -5), Vector2(-15, -55), Color(0.45, 0.3, 0.12), 2.5)
		draw_colored_polygon(PackedVector2Array([
			Vector2(-15, -55), Vector2(-18, -48), Vector2(-12, -48),
		]), Color(0.5, 0.5, 0.5))
		draw_arc(Vector2(5, -30), 20, -PI * 0.3, PI * 0.3, 12, Color(0.5, 0.35, 0.15), 2.5)


## La tri (animated)
class Campfire extends Node2D:
	var _t := 0.0
	func _process(d: float) -> void:
		_t += d
		queue_redraw()
	func _draw() -> void:
		for i in 5:
			var ang: float = TAU * i / 5.0 + 0.3
			draw_circle(Vector2(cos(ang) * 12, sin(ang) * 5), 5, Color(0.35, 0.3, 0.25))
		draw_line(Vector2(-8, -2), Vector2(8, -5), Color(0.35, 0.2, 0.1), 3)
		for i in 4:
			var flicker: float = sin(_t * 5.0 + i * 1.5) * 5.0
			var h: float = 15.0 + flicker + i * 5
			var w: float = 6.0 - i * 0.8
			var xo: float = sin(_t * 3.0 + i) * 3.0
			draw_colored_polygon(PackedVector2Array([
				Vector2(xo - w, -3), Vector2(xo, -3 - h), Vector2(xo + w, -3),
			]), Color(1.0, 0.5 - i * 0.1, 0.1, 0.9 - i * 0.15))
		draw_circle(Vector2(0, -10), 25, Color(1, 0.6, 0.2, 0.1))


## Xe g b ph
class BrokenCart extends Node2D:
	func _draw() -> void:
		draw_colored_polygon(PackedVector2Array([
			Vector2(-45, 3), Vector2(45, 3), Vector2(40, 8), Vector2(-40, 8),
		]), Color(0, 0, 0, 0.12))
		draw_colored_polygon(PackedVector2Array([
			Vector2(-40, 0), Vector2(-35, -25), Vector2(30, -20), Vector2(35, 0),
		]), Color(0.4, 0.28, 0.12))
		draw_line(Vector2(30, -20), Vector2(45, -30), Color(0.45, 0.3, 0.12), 3)
		draw_line(Vector2(-35, -25), Vector2(-45, -15), Color(0.35, 0.22, 0.1), 2.5)
		draw_arc(Vector2(-30, 2), 12, 0, PI * 1.3, 10, Color(0.35, 0.25, 0.1), 3)
		draw_arc(Vector2(25, 2), 10, PI * 0.5, PI * 1.8, 10, Color(0.35, 0.25, 0.1), 2.5)
		draw_colored_polygon(PackedVector2Array([
			Vector2(40, -5), Vector2(50, -18), Vector2(58, -10), Vector2(52, 0),
		]), Color(0.5, 0.35, 0.15, 0.7))
		draw_line(Vector2(-50, -3), Vector2(-20, -12), Color(0.4, 0.3, 0.12), 2)


## Tng  ln
class RockFormation extends Node2D:
	var rock_w := 60.0
	var rock_h := 45.0
	func _draw() -> void:
		var rw := rock_w
		var rh := rock_h
		# Shadow underneath
		draw_colored_polygon(PackedVector2Array([
			Vector2(-rw * 0.55, 5), Vector2(rw * 0.55, 5),
			Vector2(rw * 0.45, 12), Vector2(-rw * 0.45, 12),
		]), Color(0, 0, 0, 0.25))
		# Main rock body — dark face (left)
		draw_colored_polygon(PackedVector2Array([
			Vector2(-rw * 0.5, 2), Vector2(-rw * 0.2, -rh * 0.85),
			Vector2(0, -rh), Vector2(rw * 0.1, -rh * 0.6),
			Vector2(0, 2),
		]), Color(0.35, 0.33, 0.28))
		# Main rock body — lit face (right)
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, 2), Vector2(rw * 0.1, -rh * 0.6),
			Vector2(0, -rh), Vector2(rw * 0.35, -rh * 0.7),
			Vector2(rw * 0.5, -rh * 0.3), Vector2(rw * 0.5, 2),
		]), Color(0.52, 0.50, 0.42))
		# Top highlight
		draw_colored_polygon(PackedVector2Array([
			Vector2(-rw * 0.15, -rh * 0.88), Vector2(rw * 0.05, -rh),
			Vector2(rw * 0.25, -rh * 0.75), Vector2(0, -rh * 0.7),
		]), Color(0.62, 0.60, 0.52))
		# Crack lines
		draw_line(Vector2(-rw * 0.1, -rh * 0.3), Vector2(rw * 0.05, -rh * 0.65), Color(0.25, 0.22, 0.18, 0.5), 1.0)
		draw_line(Vector2(rw * 0.15, -rh * 0.2), Vector2(rw * 0.25, -rh * 0.55), Color(0.25, 0.22, 0.18, 0.4), 0.8)
		draw_line(Vector2(-rw * 0.3, -rh * 0.1), Vector2(-rw * 0.2, -rh * 0.45), Color(0.28, 0.25, 0.20, 0.4), 0.8)
		# Moss patches
		draw_colored_polygon(PackedVector2Array([
			Vector2(-rw * 0.3, -rh * 0.4), Vector2(-rw * 0.15, -rh * 0.55),
			Vector2(-rw * 0.05, -rh * 0.45), Vector2(-rw * 0.2, -rh * 0.3),
		]), Color(0.2, 0.4, 0.15, 0.5))
		draw_colored_polygon(PackedVector2Array([
			Vector2(rw * 0.1, -rh * 0.2), Vector2(rw * 0.25, -rh * 0.35),
			Vector2(rw * 0.3, -rh * 0.2), Vector2(rw * 0.15, -rh * 0.12),
		]), Color(0.18, 0.38, 0.13, 0.4))
		# Edge outline (subtle)
		draw_line(Vector2(-rw * 0.5, 2), Vector2(-rw * 0.2, -rh * 0.85), Color(0.2, 0.18, 0.14, 0.4), 1.2)
		draw_line(Vector2(-rw * 0.2, -rh * 0.85), Vector2(0, -rh), Color(0.2, 0.18, 0.14, 0.3), 1.0)
		draw_line(Vector2(0, -rh), Vector2(rw * 0.35, -rh * 0.7), Color(0.2, 0.18, 0.14, 0.3), 1.0)
		draw_line(Vector2(rw * 0.35, -rh * 0.7), Vector2(rw * 0.5, 2), Color(0.2, 0.18, 0.14, 0.3), 1.0)



## Thn cy 
class FallenTree extends Node2D:
	var tree_len := 100.0
	func _draw() -> void:
		draw_colored_polygon(PackedVector2Array([
			Vector2(-tree_len * 0.5, 5), Vector2(tree_len * 0.5, 5),
			Vector2(tree_len * 0.45, 10), Vector2(-tree_len * 0.45, 10),
		]), Color(0, 0, 0, 0.1))
		draw_colored_polygon(PackedVector2Array([
			Vector2(-tree_len * 0.5, -8), Vector2(-tree_len * 0.5, 4),
			Vector2(tree_len * 0.5, 4), Vector2(tree_len * 0.5, -6),
		]), Color(0.35, 0.22, 0.1))
		draw_colored_polygon(PackedVector2Array([
			Vector2(-tree_len * 0.5, -8), Vector2(tree_len * 0.5, -6),
			Vector2(tree_len * 0.45, -10), Vector2(-tree_len * 0.45, -12),
		]), Color(0.42, 0.28, 0.14))
		draw_circle(Vector2(-tree_len * 0.5, -2), 10, Color(0.3, 0.18, 0.08))
		draw_circle(Vector2(-tree_len * 0.5, -2), 7, Color(0.55, 0.4, 0.2))
		draw_line(Vector2(tree_len * 0.3, -8), Vector2(tree_len * 0.35, -25), Color(0.3, 0.2, 0.1), 2.5)


## M t
class DirtMound extends Node2D:
	var mound_w := 80.0
	var mound_h := 25.0
	func _draw() -> void:
		draw_colored_polygon(PackedVector2Array([
			Vector2(-mound_w * 0.5, 0), Vector2(-mound_w * 0.35, -mound_h * 0.7),
			Vector2(-mound_w * 0.1, -mound_h), Vector2(mound_w * 0.15, -mound_h * 0.95),
			Vector2(mound_w * 0.4, -mound_h * 0.5), Vector2(mound_w * 0.5, 0),
		]), Color(0.42, 0.34, 0.2))
		for i in 6:
			var x: float = mound_w * (-0.3 + i * 0.1)
			var y: float = -mound_h * (0.6 + sin(i * 1.2) * 0.3)
			draw_line(Vector2(x, y), Vector2(x - 2, y - 8), Color(0.3, 0.5, 0.2, 0.7), 1.5)


## C Mng C (animated)
class MongolFlag extends Node2D:
	var _t := 0.0
	func _process(d: float) -> void:
		_t += d
		queue_redraw()
	func _draw() -> void:
		draw_line(Vector2(0, 0), Vector2(0, -65), Color(0.3, 0.25, 0.15), 2.5)
		var pts := PackedVector2Array()
		for i in 7:
			var t: float = float(i) / 6.0
			var wave: float = sin(_t * 2.5 + t * TAU) * 3.0 * t
			pts.append(Vector2(t * 35, -65 + 5 + wave))
		for i in range(6, -1, -1):
			var t: float = float(i) / 6.0
			var wave: float = sin(_t * 2.5 + t * TAU + 0.5) * 3.0 * t
			pts.append(Vector2(t * 35, -65 + 5 + 22 + wave))
		draw_colored_polygon(pts, Color(0.15, 0.25, 0.55))


## K binh chy background
class HorseRider extends Node2D:
	var move_dir := -1.0
	var speed := 200.0
	var _t := 0.0
	func _ready() -> void:
		var tw := create_tween()
		tw.tween_property(self, "_t", 10.0, 10.0)
		tw.tween_callback(queue_free)
	func _process(d: float) -> void:
		position.x += move_dir * speed * d
		queue_redraw()
	func _draw() -> void:
		var bob: float = sin(_t * 10.0) * 3.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(-20, -8), Vector2(-15, -18), Vector2(15, -18), Vector2(20, -8),
		]), Color(0.4, 0.25, 0.12))
		draw_line(Vector2(-12, -8), Vector2(-14, bob), Color(0.35, 0.2, 0.1), 2)
		draw_line(Vector2(12, -8), Vector2(14, -bob), Color(0.35, 0.2, 0.1), 2)
		draw_colored_polygon(PackedVector2Array([
			Vector2(15, -18), Vector2(22, -25), Vector2(20, -15),
		]), Color(0.38, 0.23, 0.1))
		draw_rect(Rect2(-10, -32, 10, 14), Color(0.15, 0.25, 0.5))
		draw_circle(Vector2(-5, -38), 5, Color(0.7, 0.55, 0.4))


class TallGrass extends Node2D:
	var _t := 0.0
	var grass_h := 40.0
	func _process(d: float) -> void:
		_t += d
		queue_redraw()
	func _draw() -> void:
		for i in 5:
			var x: float = (i - 2) * 6.0
			var sway: float = sin(_t * 2.0 + i * 0.8) * 3.0
			var h: float = grass_h + sin(i * 1.5) * 10.0
			draw_line(Vector2(x, 0), Vector2(x + sway, -h), Color(0.25, 0.45, 0.18, 0.6), 2.5)
			draw_line(Vector2(x + 2, 0), Vector2(x + sway + 3, -h * 0.8), Color(0.3, 0.5, 0.2, 0.5), 2.0)


class WoodenStake extends Node2D:
	var stake_h := 50.0
	func _draw() -> void:
		draw_colored_polygon(PackedVector2Array([
			Vector2(-4, 0), Vector2(-3, -stake_h), Vector2(0, -stake_h - 8),
			Vector2(3, -stake_h), Vector2(4, 0),
		]), Color(0.4, 0.28, 0.14, 0.7))


class WarDrum extends Node2D:
	func _draw() -> void:
		draw_colored_polygon(PackedVector2Array([
			Vector2(-18, 0), Vector2(-20, -25), Vector2(20, -25), Vector2(18, 0),
		]), Color(0.5, 0.3, 0.15))
		draw_colored_polygon(PackedVector2Array([
			Vector2(-20, -25), Vector2(-15, -30), Vector2(15, -30), Vector2(20, -25),
		]), Color(0.7, 0.6, 0.45))
		draw_line(Vector2(-19, -8), Vector2(19, -8), Color(0.35, 0.25, 0.12), 2)
		draw_line(Vector2(-20, -18), Vector2(20, -18), Color(0.35, 0.25, 0.12), 2)
		draw_line(Vector2(22, -15), Vector2(30, -35), Color(0.4, 0.28, 0.12), 2.5)


# 
# ANIMATED BACKGROUND EFFECTS
# 


## My tri chm
class FloatingCloud extends Node2D:
	var cloud_w := 120.0
	var cloud_h := 25.0
	var speed := 8.0
	var _t := 0.0
	func _process(d: float) -> void:
		_t += d
		position.x += speed * d
		if position.x > 5000:
			position.x = -300
		queue_redraw()
	func _draw() -> void:
		var wobble: float = sin(_t * 0.8) * 2.0
		for ci in 5:
			var ox: float = (ci - 2.0) * cloud_w * 0.2
			var oy: float = sin(ci * 1.3) * cloud_h * 0.15 + wobble
			var cw: float = cloud_w * (0.45 - abs(ci - 2.0) * 0.06)
			var ch: float = cloud_h * (0.7 - abs(ci - 2.0) * 0.08)
			var pts := PackedVector2Array()
			for j in 17:
				var ang: float = TAU * j / 16.0
				pts.append(Vector2(ox + cos(ang) * cw, oy + sin(ang) * ch))
			draw_colored_polygon(pts, Color(1.0, 0.95, 0.9, 0.12 + ci * 0.02))
		var hl_pts := PackedVector2Array()
		for j in 13:
			var ang: float = PI + PI * j / 12.0
			hl_pts.append(Vector2(cos(ang) * cloud_w * 0.3, -cloud_h * 0.3 + sin(ang) * cloud_h * 0.2))
		draw_colored_polygon(hl_pts, Color(1.0, 0.98, 0.92, 0.08))


## L ri animated
class FallingLeaf extends Node2D:
	var _vel := Vector2.ZERO
	var _spin := 0.0
	var _spin_speed := 0.0
	var _sway_t := 0.0
	var _life := 0.0
	var _col := Color(0.3, 0.5, 0.15, 0.6)
	var _sz := 4.0
	func _ready() -> void:
		_vel = Vector2(randf_range(-15, 15), randf_range(20, 45))
		_spin_speed = randf_range(-3.0, 3.0)
		_sway_t = randf_range(0, TAU)
		_sz = randf_range(3, 7)
		var g: float = randf_range(0.3, 0.55)
		_col = Color(randf_range(0.2, 0.5), g, randf_range(0.05, 0.2), randf_range(0.4, 0.7))
		var tw := create_tween()
		tw.tween_property(self, "_life", 8.0, 8.0)
		tw.tween_callback(queue_free)
	func _process(d: float) -> void:
		_sway_t += d * 2.5
		_spin += _spin_speed * d
		position += _vel * d
		position.x += sin(_sway_t) * 18.0 * d
		queue_redraw()
	func _draw() -> void:
		var pts := PackedVector2Array([
			Vector2(-_sz, 0).rotated(_spin),
			Vector2(0, -_sz * 0.5).rotated(_spin),
			Vector2(_sz, 0).rotated(_spin),
			Vector2(0, _sz * 0.3).rotated(_spin),
		])
		draw_colored_polygon(pts, _col)
		draw_line(Vector2(-_sz * 0.5, 0).rotated(_spin), Vector2(_sz * 0.5, 0).rotated(_spin), Color(_col.r * 0.7, _col.g * 0.7, _col.b * 0.5, _col.a * 0.5), 0.5)


## Sng m tri ngang
class MistLayer extends Node2D:
	var mist_w := 600.0
	var mist_h := 40.0
	var speed := 5.0
	var _t := 0.0
	var _alpha := 0.08
	func _process(d: float) -> void:
		_t += d
		position.x += speed * d
		if position.x > 5500:
			position.x = -800
		queue_redraw()
	func _draw() -> void:
		for i in 8:
			var ox: float = (i - 4.0) * mist_w * 0.12
			var oy: float = sin(_t * 0.5 + i * 0.7) * mist_h * 0.3
			var bw: float = mist_w * (0.15 + sin(i * 1.1) * 0.05)
			var bh: float = mist_h * (0.4 + sin(i * 0.8) * 0.15)
			var pts := PackedVector2Array()
			for j in 13:
				var ang: float = TAU * j / 12.0
				pts.append(Vector2(ox + cos(ang) * bw, oy + sin(ang) * bh))
			draw_colored_polygon(pts, Color(0.85, 0.82, 0.78, _alpha))


## om m nhp nhy
class Firefly extends Node2D:
	var _t := 0.0
	var _phase := 0.0
	var _center := Vector2.ZERO
	var _range := 30.0
	func _ready() -> void:
		_phase = randf_range(0, TAU)
		_range = randf_range(15, 40)
	func _process(d: float) -> void:
		_t += d
		position = _center + Vector2(
			sin(_t * 0.7 + _phase) * _range,
			cos(_t * 0.5 + _phase * 1.3) * _range * 0.6
		)
		queue_redraw()
	func _draw() -> void:
		var glow: float = (sin(_t * 3.0 + _phase) + 1.0) * 0.5
		if glow > 0.3:
			draw_circle(Vector2.ZERO, 6.0, Color(0.9, 0.85, 0.3, glow * 0.1))
			draw_circle(Vector2.ZERO, 3.0, Color(1.0, 0.95, 0.5, glow * 0.25))
			draw_circle(Vector2.ZERO, 1.2, Color(1.0, 1.0, 0.8, glow * 0.6))


# 
# VILLAGE STRUCTURES  Dai Viet Rural Environment
# 


## Nh tranh i Vit  thatched roof wooden house
class ThatchedHouse extends Node2D:
	var house_w := 90.0
	var house_h := 65.0
	var roof_overhang := 12.0
	var has_door := true
	var damaged := false
	func _draw() -> void:
		# Bng 
		draw_colored_polygon(PackedVector2Array([
			Vector2(-house_w * 0.55, 4), Vector2(house_w * 0.55, 4),
			Vector2(house_w * 0.5, 10), Vector2(-house_w * 0.5, 10),
		]), Color(0, 0, 0, 0.12))
		# Nn nh
		var base_h := 8.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(-house_w * 0.48, 0), Vector2(house_w * 0.48, 0),
			Vector2(house_w * 0.5, -base_h), Vector2(-house_w * 0.5, -base_h),
		]), Color(0.35, 0.28, 0.18))
		# Tng g
		var wall_bot := -base_h
		var wall_top := -house_h * 0.55
		draw_colored_polygon(PackedVector2Array([
			Vector2(-house_w * 0.42, wall_bot), Vector2(house_w * 0.42, wall_bot),
			Vector2(house_w * 0.4, wall_top), Vector2(-house_w * 0.4, wall_top),
		]), Color(0.45, 0.32, 0.18))
		for i in 4:
			var ly: float = wall_bot + (wall_top - wall_bot) * (i + 1) / 5.0
			draw_line(Vector2(-house_w * 0.4, ly), Vector2(house_w * 0.4, ly), Color(0.38, 0.26, 0.14, 0.4), 1.0)
		draw_rect(Rect2(-house_w * 0.42, wall_top, 5, wall_bot - wall_top), Color(0.38, 0.25, 0.12))
		draw_rect(Rect2(house_w * 0.42 - 5, wall_top, 5, wall_bot - wall_top), Color(0.38, 0.25, 0.12))
		# Ca
		if has_door:
			var dw := house_w * 0.14
			var dh := (wall_bot - wall_top) * 0.7
			draw_colored_polygon(PackedVector2Array([
				Vector2(-dw, wall_bot), Vector2(dw, wall_bot),
				Vector2(dw, wall_bot - dh), Vector2(-dw, wall_bot - dh),
			]), Color(0.22, 0.14, 0.08))
			draw_line(Vector2(-dw, wall_bot), Vector2(-dw, wall_bot - dh), Color(0.35, 0.22, 0.1), 2)
			draw_line(Vector2(dw, wall_bot), Vector2(dw, wall_bot - dh), Color(0.35, 0.22, 0.1), 2)
			draw_line(Vector2(-dw, wall_bot - dh), Vector2(dw, wall_bot - dh), Color(0.35, 0.22, 0.1), 2)
		# Ca s
		var win_y: float = (wall_bot + wall_top) * 0.5
		draw_rect(Rect2(house_w * 0.15, win_y - 5, 10, 10), Color(0.18, 0.12, 0.06))
		draw_rect(Rect2(-house_w * 0.25, win_y - 5, 10, 10), Color(0.18, 0.12, 0.06))
		# Mi tranh nhiu lp
		var roof_bot := wall_top + 5
		var roof_top := -house_h
		var rw := house_w * 0.5 + roof_overhang
		draw_colored_polygon(PackedVector2Array([
			Vector2(-rw, roof_bot), Vector2(0, roof_top), Vector2(rw, roof_bot),
		]), Color(0.55, 0.45, 0.25))
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, roof_top), Vector2(rw, roof_bot), Vector2(rw * 0.3, roof_top + (roof_bot - roof_top) * 0.4),
		]), Color(0.62, 0.52, 0.3))
		for i in 6:
			var t: float = (i + 1) / 7.0
			var ly: float = roof_top + (roof_bot - roof_top) * t
			var lw: float = rw * t
			draw_line(Vector2(-lw, ly), Vector2(lw, ly), Color(0.48, 0.38, 0.2, 0.5), 1.5)
		draw_line(Vector2(0, roof_top - 2), Vector2(0, roof_top + 5), Color(0.4, 0.28, 0.12), 3)
		# Damage
		if damaged:
			draw_line(Vector2(-house_w * 0.2, wall_top + 5), Vector2(-house_w * 0.1, wall_bot - 5), Color(0.15, 0.1, 0.05, 0.6), 2)
			draw_colored_polygon(PackedVector2Array([
				Vector2(rw * 0.3, roof_bot - 5), Vector2(rw * 0.5, roof_top + (roof_bot - roof_top) * 0.4),
				Vector2(rw * 0.6, roof_bot - 3),
			]), Color(0.2, 0.12, 0.06, 0.7))


## Nh chy / ph hy
class BurnedHouse extends Node2D:
	var house_w := 85.0
	var house_h := 55.0
	var _t := 0.0
	func _process(d: float) -> void:
		_t += d
		queue_redraw()
	func _draw() -> void:
		# Tng  nt
		draw_colored_polygon(PackedVector2Array([
			Vector2(-house_w * 0.4, 0), Vector2(house_w * 0.35, 0),
			Vector2(house_w * 0.3, -house_h * 0.35), Vector2(-house_w * 0.35, -house_h * 0.4),
		]), Color(0.2, 0.15, 0.1))
		draw_colored_polygon(PackedVector2Array([
			Vector2(house_w * 0.1, 0), Vector2(house_w * 0.38, 0),
			Vector2(house_w * 0.35, -house_h * 0.55), Vector2(house_w * 0.12, -house_h * 0.3),
		]), Color(0.25, 0.18, 0.1))
		draw_colored_polygon(PackedVector2Array([
			Vector2(-house_w * 0.3, -house_h * 0.1), Vector2(-house_w * 0.05, -house_h * 0.35),
			Vector2(house_w * 0.1, -house_h * 0.1),
		]), Color(0.08, 0.05, 0.03, 0.7))
		# Mi sp
		draw_colored_polygon(PackedVector2Array([
			Vector2(-house_w * 0.5, -house_h * 0.15), Vector2(-house_w * 0.1, -house_h * 0.5),
			Vector2(house_w * 0.15, -house_h * 0.12),
		]), Color(0.35, 0.28, 0.15, 0.7))
		# Debris
		for i in 5:
			var rx: float = (i - 2) * house_w * 0.12
			draw_rect(Rect2(rx - 4, -3, 8, 6), Color(0.3, 0.22, 0.12, 0.6))
		# La m 
		for i in 3:
			var flicker: float = sin(_t * 4.5 + i * 2.0) * 4.0
			var fh: float = 10.0 + flicker + i * 4
			var fx: float = (i - 1) * house_w * 0.15 + sin(_t * 2.0 + i) * 3.0
			draw_colored_polygon(PackedVector2Array([
				Vector2(fx - 4, -house_h * 0.2), Vector2(fx, -house_h * 0.2 - fh),
				Vector2(fx + 4, -house_h * 0.2),
			]), Color(0.9, 0.4 - i * 0.08, 0.08, 0.5 - i * 0.1))
		draw_circle(Vector2(0, -house_h * 0.25), 20, Color(1, 0.5, 0.15, 0.08 + sin(_t * 2.0) * 0.03))


## Hng ro tre
class BambooFence extends Node2D:
	var fence_w := 80.0
	var fence_h := 35.0
	var broken := false
	func _draw() -> void:
		var num_stakes: int = int(fence_w / 8.0)
		draw_line(Vector2(-fence_w * 0.5, -fence_h * 0.3), Vector2(fence_w * 0.5, -fence_h * 0.3), Color(0.35, 0.28, 0.15), 2.5)
		draw_line(Vector2(-fence_w * 0.5, -fence_h * 0.7), Vector2(fence_w * 0.5, -fence_h * 0.7), Color(0.35, 0.28, 0.15), 2.5)
		for i in num_stakes:
			var sx: float = -fence_w * 0.5 + i * 8.0 + 4.0
			var sh: float = fence_h
			if broken and i > num_stakes * 0.6:
				sh *= 0.4 + sin(i * 1.7) * 0.2
				draw_line(Vector2(sx, 0), Vector2(sx + 2, -sh), Color(0.3, 0.24, 0.12), 2.0)
			else:
				draw_line(Vector2(sx, 2), Vector2(sx, -sh), Color(0.3, 0.24, 0.12), 2.5)
				draw_colored_polygon(PackedVector2Array([
					Vector2(sx - 2, -sh), Vector2(sx, -sh - 4), Vector2(sx + 2, -sh),
				]), Color(0.35, 0.28, 0.15))
		if not broken:
			for i in range(0, num_stakes, 3):
				var sx: float = -fence_w * 0.5 + i * 8.0 + 4.0
				draw_circle(Vector2(sx, -fence_h * 0.3), 2, Color(0.25, 0.35, 0.15, 0.5))
				draw_circle(Vector2(sx, -fence_h * 0.7), 2, Color(0.25, 0.35, 0.15, 0.5))


## Ging nc
class WaterWell extends Node2D:
	func _draw() -> void:
		draw_colored_polygon(PackedVector2Array([
			Vector2(-22, 4), Vector2(22, 4), Vector2(18, 9), Vector2(-18, 9),
		]), Color(0, 0, 0, 0.1))
		draw_colored_polygon(PackedVector2Array([
			Vector2(-18, 0), Vector2(18, 0), Vector2(16, -20), Vector2(-16, -20),
		]), Color(0.4, 0.35, 0.28))
		draw_colored_polygon(PackedVector2Array([
			Vector2(-19, -20), Vector2(19, -20), Vector2(17, -24), Vector2(-17, -24),
		]), Color(0.5, 0.42, 0.3))
		var wp := PackedVector2Array()
		for i in 9:
			var ang: float = PI * i / 8.0
			wp.append(Vector2(cos(ang) * 13, -22 + sin(ang) * 3))
		draw_colored_polygon(wp, Color(0.2, 0.35, 0.5, 0.6))
		draw_line(Vector2(-15, -20), Vector2(-15, -50), Color(0.35, 0.25, 0.12), 3)
		draw_line(Vector2(15, -20), Vector2(15, -50), Color(0.35, 0.25, 0.12), 3)
		draw_colored_polygon(PackedVector2Array([
			Vector2(-22, -48), Vector2(0, -58), Vector2(22, -48),
		]), Color(0.5, 0.4, 0.22))
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, -58), Vector2(22, -48), Vector2(8, -52),
		]), Color(0.58, 0.48, 0.28))
		draw_line(Vector2(0, -50), Vector2(0, -30), Color(0.4, 0.32, 0.2), 1.5)
		draw_rect(Rect2(-4, -32, 8, 8), Color(0.35, 0.25, 0.15))
		draw_line(Vector2(-15, -48), Vector2(15, -48), Color(0.4, 0.3, 0.15), 2.5)


## Cu g bc qua knh
class WoodenBridge extends Node2D:
	var bridge_w := 100.0
	var bridge_h := 12.0
	func _draw() -> void:
		# Nc knh
		draw_colored_polygon(PackedVector2Array([
			Vector2(-bridge_w * 0.55, 8), Vector2(bridge_w * 0.55, 8),
			Vector2(bridge_w * 0.55, 22), Vector2(-bridge_w * 0.55, 22),
		]), Color(0.18, 0.3, 0.45, 0.5))
		draw_colored_polygon(PackedVector2Array([
			Vector2(-bridge_w * 0.3, 10), Vector2(bridge_w * 0.2, 10),
			Vector2(bridge_w * 0.15, 16), Vector2(-bridge_w * 0.25, 16),
		]), Color(0.8, 0.6, 0.3, 0.08))
		# Tr cu
		draw_rect(Rect2(-bridge_w * 0.45, -bridge_h, 6, bridge_h + 15), Color(0.3, 0.2, 0.1))
		draw_rect(Rect2(bridge_w * 0.45 - 6, -bridge_h, 6, bridge_h + 15), Color(0.3, 0.2, 0.1))
		draw_rect(Rect2(-3, -bridge_h + 2, 6, bridge_h + 12), Color(0.28, 0.18, 0.08))
		# Mt cu
		draw_colored_polygon(PackedVector2Array([
			Vector2(-bridge_w * 0.5, -bridge_h), Vector2(bridge_w * 0.5, -bridge_h),
			Vector2(bridge_w * 0.5, -bridge_h + 5), Vector2(-bridge_w * 0.5, -bridge_h + 5),
		]), Color(0.42, 0.3, 0.16))
		for i in int(bridge_w / 10):
			var bx: float = -bridge_w * 0.5 + i * 10.0 + 1
			draw_line(Vector2(bx, -bridge_h), Vector2(bx, -bridge_h + 5), Color(0.35, 0.24, 0.12, 0.5), 1.0)
		# Lan can
		draw_line(Vector2(-bridge_w * 0.48, -bridge_h), Vector2(-bridge_w * 0.48, -bridge_h - 18), Color(0.35, 0.22, 0.1), 2.5)
		draw_line(Vector2(bridge_w * 0.48, -bridge_h), Vector2(bridge_w * 0.48, -bridge_h - 18), Color(0.35, 0.22, 0.1), 2.5)
		draw_line(Vector2(-bridge_w * 0.48, -bridge_h - 16), Vector2(bridge_w * 0.48, -bridge_h - 16), Color(0.38, 0.26, 0.12), 2.0)


## Kho thc
class RiceStorageHut extends Node2D:
	func _draw() -> void:
		for i in 4:
			var cx: float = -18 + i * 12
			draw_line(Vector2(cx, 0), Vector2(cx, -25), Color(0.35, 0.25, 0.12), 3)
		draw_colored_polygon(PackedVector2Array([
			Vector2(-22, -25), Vector2(22, -25), Vector2(22, -22), Vector2(-22, -22),
		]), Color(0.4, 0.3, 0.16))
		draw_colored_polygon(PackedVector2Array([
			Vector2(-20, -25), Vector2(20, -25), Vector2(18, -48), Vector2(-18, -48),
		]), Color(0.45, 0.35, 0.2))
		draw_line(Vector2(-18, -35), Vector2(18, -35), Color(0.38, 0.28, 0.15, 0.4), 1)
		draw_colored_polygon(PackedVector2Array([
			Vector2(-25, -46), Vector2(0, -60), Vector2(25, -46),
		]), Color(0.52, 0.42, 0.22))
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, -60), Vector2(25, -46), Vector2(10, -52),
		]), Color(0.58, 0.48, 0.26))
		draw_rect(Rect2(-6, -35, 12, 10), Color(0.65, 0.55, 0.25, 0.5))


## Xe b g
class WoodenCartVillage extends Node2D:
	var flipped := false
	func _draw() -> void:
		var fx: float = -1.0 if flipped else 1.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(-32 * fx, 4), Vector2(32 * fx, 4), Vector2(28 * fx, 8), Vector2(-28 * fx, 8),
		]), Color(0, 0, 0, 0.1))
		draw_colored_polygon(PackedVector2Array([
			Vector2(-28 * fx, 0), Vector2(22 * fx, 0),
			Vector2(20 * fx, -22), Vector2(-25 * fx, -22),
		]), Color(0.42, 0.3, 0.15))
		draw_line(Vector2(-28 * fx, -5), Vector2(22 * fx, -5), Color(0.35, 0.24, 0.12, 0.5), 1.5)
		draw_line(Vector2(22 * fx, -8), Vector2(45 * fx, -15), Color(0.35, 0.22, 0.1), 3)
		draw_line(Vector2(22 * fx, -3), Vector2(45 * fx, -10), Color(0.35, 0.22, 0.1), 3)
		draw_arc(Vector2(-18 * fx, 2), 10, 0, TAU, 16, Color(0.35, 0.25, 0.12), 3)
		draw_circle(Vector2(-18 * fx, 2), 3, Color(0.3, 0.2, 0.1))
		draw_arc(Vector2(12 * fx, 2), 9, 0, TAU, 16, Color(0.35, 0.25, 0.12), 2.5)
		draw_circle(Vector2(12 * fx, 2), 2.5, Color(0.3, 0.2, 0.1))
		for i in 6:
			var ang: float = TAU * i / 6.0
			draw_line(Vector2(-18 * fx, 2), Vector2(-18 * fx + cos(ang) * 9, 2 + sin(ang) * 9), Color(0.32, 0.22, 0.1, 0.5), 1)
		for i in 4:
			var sx: float = (-20 + i * 10) * fx
			draw_colored_polygon(PackedVector2Array([
				Vector2(sx - 3, -22), Vector2(sx, -26 - i * 2), Vector2(sx + 3, -22),
			]), Color(0.6, 0.5, 0.25, 0.6))


## Nng c ri rc
class FarmingTool extends Node2D:
	var tool_type := 0  # 0=cuc, 1=lim, 2=co
	func _draw() -> void:
		match tool_type:
			0:
				draw_line(Vector2(0, 0), Vector2(-5, -28), Color(0.4, 0.28, 0.14), 2.5)
				draw_colored_polygon(PackedVector2Array([
					Vector2(-5, -28), Vector2(-12, -25), Vector2(-14, -30), Vector2(-5, -32),
				]), Color(0.45, 0.42, 0.38))
			1:
				draw_line(Vector2(0, 0), Vector2(3, -22), Color(0.38, 0.26, 0.12), 2.5)
				draw_arc(Vector2(3, -22), 10, -PI * 0.2, PI * 0.6, 8, Color(0.5, 0.48, 0.42), 2)
			2:
				draw_line(Vector2(0, 0), Vector2(-2, -30), Color(0.4, 0.28, 0.14), 2.5)
				draw_line(Vector2(-8, -30), Vector2(6, -30), Color(0.4, 0.28, 0.14), 2)
				for i in 4:
					var tx: float = -6 + i * 4
					draw_line(Vector2(tx, -30), Vector2(tx, -35), Color(0.42, 0.38, 0.32), 1.5)


## Knh ti tiu (animated)
class IrrigationCanal extends Node2D:
	var canal_w := 120.0
	var canal_depth := 15.0
	var _t := 0.0
	func _process(d: float) -> void:
		_t += d
		queue_redraw()
	func _draw() -> void:
		draw_colored_polygon(PackedVector2Array([
			Vector2(-canal_w * 0.5, 0), Vector2(-canal_w * 0.5 + 8, -canal_depth),
			Vector2(canal_w * 0.5 - 8, -canal_depth), Vector2(canal_w * 0.5, 0),
			Vector2(canal_w * 0.5, 5), Vector2(-canal_w * 0.5, 5),
		]), Color(0.32, 0.24, 0.14))
		draw_colored_polygon(PackedVector2Array([
			Vector2(-canal_w * 0.5 + 10, -canal_depth + 3),
			Vector2(canal_w * 0.5 - 10, -canal_depth + 3),
			Vector2(canal_w * 0.5 - 8, 0), Vector2(-canal_w * 0.5 + 8, 0),
		]), Color(0.18, 0.32, 0.48, 0.6))
		for i in int(canal_w / 15):
			var wx: float = -canal_w * 0.4 + i * 15.0
			var wy: float = -canal_depth * 0.3 + sin(_t * 2.0 + i * 0.8) * 2.0
			draw_line(Vector2(wx, wy), Vector2(wx + 8, wy + sin(_t * 1.5 + i) * 1.5), Color(0.7, 0.6, 0.4, 0.12), 1.0)
		draw_colored_polygon(PackedVector2Array([
			Vector2(-canal_w * 0.2, -canal_depth * 0.4),
			Vector2(canal_w * 0.15, -canal_depth * 0.4),
			Vector2(canal_w * 0.1, -canal_depth * 0.1),
			Vector2(-canal_w * 0.15, -canal_depth * 0.1),
		]), Color(0.85, 0.6, 0.3, 0.08 + sin(_t) * 0.03))


## Rung la
class RiceField extends Node2D:
	var field_w := 150.0
	var field_h := 30.0
	var _t := 0.0
	func _process(d: float) -> void:
		_t += d
		queue_redraw()
	func _draw() -> void:
		draw_colored_polygon(PackedVector2Array([
			Vector2(-field_w * 0.5, 0), Vector2(field_w * 0.5, 0),
			Vector2(field_w * 0.5, field_h), Vector2(-field_w * 0.5, field_h),
		]), Color(0.28, 0.22, 0.12))
		draw_colored_polygon(PackedVector2Array([
			Vector2(-field_w * 0.48, 2), Vector2(field_w * 0.48, 2),
			Vector2(field_w * 0.48, field_h - 2), Vector2(-field_w * 0.48, field_h - 2),
		]), Color(0.22, 0.35, 0.45, 0.25))
		draw_line(Vector2(-field_w * 0.5, 0), Vector2(field_w * 0.5, 0), Color(0.35, 0.28, 0.15), 2.5)
		draw_line(Vector2(-field_w * 0.5, field_h), Vector2(field_w * 0.5, field_h), Color(0.35, 0.28, 0.15), 2.0)
		var num_rows: int = int(field_w / 12)
		for i in num_rows:
			var rx: float = -field_w * 0.45 + i * 12.0
			var sway: float = sin(_t * 1.8 + i * 0.5) * 2.5
			var rh: float = 18.0 + sin(i * 1.3) * 4.0
			draw_line(Vector2(rx, field_h * 0.5), Vector2(rx + sway, field_h * 0.5 - rh), Color(0.3, 0.5, 0.2, 0.7), 1.5)
			draw_line(Vector2(rx + sway, field_h * 0.5 - rh), Vector2(rx + sway + 4, field_h * 0.5 - rh + 3), Color(0.7, 0.6, 0.25, 0.6), 2.0)
			if i % 2 == 0:
				draw_line(Vector2(rx + sway * 0.5, field_h * 0.5 - rh * 0.5), Vector2(rx + sway * 0.5 + 5, field_h * 0.5 - rh * 0.55), Color(0.25, 0.45, 0.18, 0.5), 1.5)


## Ct khi (animated)
class SmokeColumn extends Node2D:
	var smoke_h := 60.0
	var _t := 0.0
	func _process(d: float) -> void:
		_t += d
		queue_redraw()
	func _draw() -> void:
		for i in 8:
			var t: float = fmod(_t * 0.5 + i * 0.3, 2.4)
			var prog: float = t / 2.4
			var sy: float = -prog * smoke_h
			var sx: float = sin(_t * 0.8 + i * 1.2) * (5 + prog * 15)
			var sr: float = 5 + prog * 18
			var alpha: float = (1.0 - prog) * 0.15
			var pts := PackedVector2Array()
			for j in 9:
				var ang: float = TAU * j / 8.0
				pts.append(Vector2(sx + cos(ang) * sr, sy + sin(ang) * sr * 0.6))
			draw_colored_polygon(pts, Color(0.35, 0.3, 0.25, alpha))


## Bi tre dy
class BambooGrove extends Node2D:
	var grove_w := 80.0
	var num_stalks := 8
	var _t := 0.0
	func _process(d: float) -> void:
		_t += d
		queue_redraw()
	func _draw() -> void:
		for i in num_stalks:
			var sx: float = (i - num_stalks / 2.0) * (grove_w / num_stalks)
			var sh: float = 140 + sin(i * 2.1) * 50   # Much taller
			var sway: float = sin(_t * 1.0 + i * 0.7) * 4.0

			# ── THÂN TRE CHÍNH (thick, solid) ──
			var stalk_w := 5.0
			var top := Vector2(sx + sway, -sh)
			var bot := Vector2(sx, 0)
			# Thân chính — xanh rất đậm
			draw_line(bot, top, Color(0.12, 0.38, 0.10, 0.95), stalk_w)
			# Shadow side — tạo chiều sâu
			draw_line(
				Vector2(bot.x - 1.5, bot.y),
				Vector2(top.x - 1.5, top.y),
				Color(0.06, 0.22, 0.05, 0.7), stalk_w * 0.4)
			# Highlight stripe — sáng bóng đặc trưng tre
			draw_line(
				Vector2(bot.x + 1.5, bot.y),
				Vector2(top.x + 1.5, top.y),
				Color(0.25, 0.55, 0.18, 0.55), stalk_w * 0.35)

			# ── ĐOẠN MẤU TRE (nodes) — vạch ngang mỗi ~22px ──
			var num_nodes := int(sh / 22.0)
			for ni in num_nodes:
				var nt := float(ni + 1) / float(num_nodes + 1)
				var ny := lerpf(0, -sh, nt)
				var nx := lerpf(sx, sx + sway, nt)
				# Vạch nút tre — đậm hơn, dày hơn
				draw_line(
					Vector2(nx - stalk_w * 1.2, ny),
					Vector2(nx + stalk_w * 1.2, ny),
					Color(0.08, 0.28, 0.06, 0.85), 2.2)
				# Highlight nhỏ trên nút
				draw_line(
					Vector2(nx - stalk_w * 0.5, ny - 1),
					Vector2(nx + stalk_w * 0.5, ny - 1),
					Color(0.3, 0.55, 0.2, 0.3), 0.8)

			# ── LÁ TRE — to hơn, nhiều hơn, đậm hơn ──
			for li in 6:
				var lt := 0.2 + li * 0.12
				var ly := lerpf(0, -sh, lt)
				var lx := lerpf(sx, sx + sway, lt)
				var ldir: float = 1.0 if (i + li) % 2 == 0 else -1.0
				var leaf_sway: float = sin(_t * 1.8 + i + li) * 5.0
				# Lá chính — to, đậm
				draw_colored_polygon(PackedVector2Array([
					Vector2(lx, ly),
					Vector2(lx + ldir * (22 + leaf_sway), ly - 6),
					Vector2(lx + ldir * (26 + leaf_sway), ly - 2),
					Vector2(lx + ldir * (14 + leaf_sway), ly + 4),
				]), Color(0.08, 0.38 + sin(i + li) * 0.05, 0.06, 0.85))
				# Lá phụ nhỏ hơn phía đối diện
				draw_colored_polygon(PackedVector2Array([
					Vector2(lx, ly - 3),
					Vector2(lx - ldir * (12 + leaf_sway * 0.5), ly - 7),
					Vector2(lx - ldir * (9 + leaf_sway * 0.5), ly - 1),
				]), Color(0.12, 0.42, 0.08, 0.65))
				# Lá nhỏ phụ thêm
				if li % 2 == 0:
					draw_colored_polygon(PackedVector2Array([
						Vector2(lx + ldir * 3, ly + 2),
						Vector2(lx + ldir * (16 + leaf_sway * 0.3), ly + 5),
						Vector2(lx + ldir * (10 + leaf_sway * 0.3), ly + 7),
					]), Color(0.15, 0.45, 0.10, 0.5))


# 
# LEVEL 2 ANIMATED VFX
# 


##  Animated Fire  3-layer flame with wobble 
class AnimatedFire extends Node2D:
	var fire_w: float = 40.0
	var fire_h: float = 60.0
	var _t := 0.0

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	func _draw() -> void:
		var layers: Array[Dictionary] = [
			{"w": 1.0, "h": 1.0, "c": Color(0.8, 0.15, 0.0, 0.45)},
			{"w": 0.7, "h": 0.85, "c": Color(1.0, 0.5, 0.05, 0.55)},
			{"w": 0.4, "h": 0.65, "c": Color(1.0, 0.9, 0.5, 0.65)},
		]
		for li in layers.size():
			var l: Dictionary = layers[li]
			var w: float = fire_w * float(l["w"])
			var h: float = fire_h * float(l["h"])
			var wobble: float = sin(_t * 8.0 + li * 2.0) * 4.0
			var wobble2: float = sin(_t * 6.5 + li * 1.5) * 3.0
			var pts := PackedVector2Array([
				Vector2(-w * 0.5, 0),
				Vector2(w * 0.5, 0),
				Vector2(w * 0.3 + wobble2, -h * 0.5),
				Vector2(wobble, -h),
				Vector2(-w * 0.3 + wobble2, -h * 0.5),
			])
			draw_colored_polygon(pts, l["c"] as Color)

		# Glow halo
		var glow_r: float = fire_w * 0.8 + sin(_t * 3.0) * 5.0
		var gp := PackedVector2Array()
		for j in 17:
			var a: float = TAU * j / 16.0
			gp.append(Vector2(cos(a) * glow_r, sin(a) * glow_r * 0.6 - fire_h * 0.3))
		draw_colored_polygon(gp, Color(1.0, 0.5, 0.1, 0.06 + sin(_t * 4.0) * 0.02))


##  Floating Ember  spirals upward and fades 
class FloatingEmber extends Node2D:
	var _t := 0.0
	var _seed := 0.0
	var _speed := 50.0
	var _lifetime := 4.0
	var _age := 0.0
	var _start_pos := Vector2.ZERO

	func _ready() -> void:
		_seed = randf() * 100.0
		_speed = randf_range(30, 70)
		_lifetime = randf_range(2.5, 5.0)
		_start_pos = position

	func _process(d: float) -> void:
		_t += d
		_age += d
		position.y = _start_pos.y - _age * _speed
		position.x = _start_pos.x + sin(_t * 3.0 + _seed) * 20.0
		if _age > _lifetime:
			_age = 0.0
			position = _start_pos
		queue_redraw()

	func _draw() -> void:
		var fade: float = 1.0 - (_age / _lifetime)
		var flicker: float = randf_range(0.6, 1.0)
		var size: float = 2.0 + sin(_t * 5.0 + _seed) * 0.5
		var col := Color(1.0, lerp(0.4, 0.8, fade), 0.1, fade * flicker)
		draw_circle(Vector2.ZERO, size, col)
		# Glow
		draw_circle(Vector2.ZERO, size * 3.0, Color(1.0, 0.5, 0.1, fade * 0.1))


##  Smoke Cloud  rises and expands 
class SmokeCloud extends Node2D:
	var _t := 0.0
	var _seed := 0.0
	var _lifetime := 5.0
	var _age := 0.0
	var _start_pos := Vector2.ZERO
	var smoke_size := 25.0

	func _ready() -> void:
		_seed = randf() * 100.0
		_lifetime = randf_range(3.0, 6.0)
		_start_pos = position

	func _process(d: float) -> void:
		_t += d
		_age += d
		position.y = _start_pos.y - _age * 20.0
		position.x = _start_pos.x + sin(_t * 1.5 + _seed) * 10.0
		if _age > _lifetime:
			_age = 0.0
			position = _start_pos
		queue_redraw()

	func _draw() -> void:
		var progress: float = _age / _lifetime
		var fade: float = 1.0 - progress
		var size: float = smoke_size * (0.5 + progress * 1.5)
		var pts := PackedVector2Array()
		for j in 13:
			var a: float = TAU * j / 12.0
			var r: float = size + sin(a * 3.0 + _t * 2.0) * size * 0.15
			pts.append(Vector2(cos(a) * r, sin(a) * r * 0.7))
		draw_colored_polygon(pts, Color(0.3, 0.25, 0.2, 0.12 * fade))


##  Glowing Inscription  pulses with golden light 
class GlowingInscription extends Node2D:
	var text: String = "n"
	var _t := 0.0

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	func _draw() -> void:
		var pulse: float = sin(_t * 2.0) * 0.3 + 0.5
		var glow_size: float = 15.0 + sin(_t * 3.0) * 3.0
		# Glow circle
		var gp := PackedVector2Array()
		for j in 13:
			var a: float = TAU * j / 12.0
			gp.append(Vector2(cos(a) * glow_size, sin(a) * glow_size))
		draw_colored_polygon(gp, Color(1.0, 0.85, 0.3, 0.06 * pulse))
		# Text drawn as simple marks (since draw_string not available easily)
		draw_circle(Vector2.ZERO, 4.0, Color(1.0, 0.85, 0.3, pulse * 0.7))
		draw_circle(Vector2.ZERO, 2.0, Color(1.0, 0.95, 0.7, pulse * 0.9))


##  Artifact Glow  pulsing golden aura with floating particles 
class ArtifactGlow extends Node2D:
	var _t := 0.0
	var aura_radius := 40.0

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	func _draw() -> void:
		var pulse: float = sin(_t * 4.0) * 0.15 + 1.0
		var r: float = aura_radius * pulse

		# Outer glow rings
		for ri in 4:
			var rr: float = r * (0.5 + ri * 0.2)
			var al: float = (0.12 - ri * 0.025)
			var gp := PackedVector2Array()
			for j in 25:
				var a: float = TAU * j / 24.0
				gp.append(Vector2(cos(a) * rr, sin(a) * rr * 0.8))
			draw_colored_polygon(gp, Color(1.0, 0.85, 0.3, al))

		# Core bright center
		draw_circle(Vector2.ZERO, 8.0, Color(1.0, 0.9, 0.4, 0.6))
		draw_circle(Vector2.ZERO, 4.0, Color(1.0, 1.0, 0.8, 0.8))

		# Floating rune particles
		for pi in 8:
			var pa: float = TAU * pi / 8.0 + _t * 0.5
			var pr: float = r * 0.6 + sin(_t * 2.0 + pi) * 8.0
			var pp := Vector2(cos(pa) * pr, sin(pa) * pr * 0.7 - sin(_t + pi) * 5.0)
			var pfade: float = sin(_t * 1.5 + pi * 0.8) * 0.3 + 0.5
			draw_circle(pp, 2.0, Color(1.0, 0.85, 0.3, pfade * 0.6))


##  Torch Flame  small animated wall torch 
class TorchFlame extends Node2D:
	var _t := 0.0

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	func _draw() -> void:
		var wobble: float = sin(_t * 10.0) * 2.0
		var wobble2: float = cos(_t * 7.5) * 1.5
		# Flame core
		draw_colored_polygon(PackedVector2Array([
			Vector2(-4, 0), Vector2(4, 0),
			Vector2(2 + wobble2, -12), Vector2(wobble, -18),
			Vector2(-2 + wobble2, -12),
		]), Color(1.0, 0.85, 0.4, 0.8))
		# Flame mid
		draw_colored_polygon(PackedVector2Array([
			Vector2(-6, 2), Vector2(6, 2),
			Vector2(3 + wobble, -10),
			Vector2(-3 + wobble, -10),
		]), Color(1.0, 0.5, 0.1, 0.5))
		# Glow
		var gr: float = 25.0 + sin(_t * 3.0) * 4.0
		var gp := PackedVector2Array()
		for j in 13:
			var a: float = TAU * j / 12.0
			gp.append(Vector2(cos(a) * gr, sin(a) * gr * 0.7 - 6))
		draw_colored_polygon(gp, Color(1.0, 0.6, 0.15, 0.04))


##  Campfire  animated ground fire with crackling 
class CampfireVFX extends Node2D:
	var _t := 0.0

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	func _draw() -> void:
		# Log base
		draw_colored_polygon(PackedVector2Array([
			Vector2(-12, 0), Vector2(12, 0),
			Vector2(8, -6), Vector2(-8, -6),
		]), Color(0.35, 0.2, 0.08))
		# Fire
		var w1: float = sin(_t * 8.0) * 2.0
		var w2: float = sin(_t * 6.0) * 3.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(-10, -5), Vector2(10, -5),
			Vector2(6 + w2, -20), Vector2(w1, -32),
			Vector2(-6 + w2, -20),
		]), Color(1.0, 0.5, 0.1, 0.7))
		draw_colored_polygon(PackedVector2Array([
			Vector2(-6, -5), Vector2(6, -5),
			Vector2(3 + w1, -18), Vector2(w2 * 0.5, -26),
			Vector2(-3 + w1, -18),
		]), Color(1.0, 0.8, 0.3, 0.6))
		# Glow
		var gr: float = 40.0 + sin(_t * 3.0) * 5.0
		var gp := PackedVector2Array()
		for j in 13:
			var a: float = TAU * j / 12.0
			gp.append(Vector2(cos(a) * gr, sin(a) * gr * 0.6 - 10))
		draw_colored_polygon(gp, Color(1.0, 0.5, 0.1, 0.05))


##  Dragon Spirit  flies from pickup into player 
class DragonSpirit extends Node2D:
	var target_pos := Vector2.ZERO
	var _t := 0.0
	var _start_pos := Vector2.ZERO
	var _duration := 1.2
	var _trail: Array[Vector2] = []

	func _ready() -> void:
		_start_pos = position
		z_index = 80

	func _process(d: float) -> void:
		_t += d
		var p := clampf(_t / _duration, 0.0, 1.0)

		# Spiral path: rise up first, then arc to target
		var rise := 1.0 - p
		var mid := _start_pos.lerp(target_pos, p)
		mid.y -= sin(p * PI) * 80.0  # Arc upward
		mid.x += sin(_t * 8.0) * 20.0 * rise  # Spiral wobble
		position = mid

		_trail.append(position)
		if _trail.size() > 15:
			_trail.remove_at(0)

		if p >= 1.0:
			queue_free()
			return

		queue_redraw()

	func _draw() -> void:
		var p := clampf(_t / _duration, 0.0, 1.0)
		var sc := 1.0 + p * 0.3  # Grow slightly

		#  Dragon body (serpentine) 
		var body_pts: Array[Vector2] = []
		for i in 10:
			var t := float(i) / 9.0
			var bx: float = -t * 30.0 * sc
			var by: float = sin(t * TAU * 1.5 + _t * 6.0) * 5.0 * sc
			body_pts.append(Vector2(bx, by))

		# Draw body segments with golden gradient
		for i in body_pts.size() - 1:
			var seg_t := float(i) / float(body_pts.size() - 1)
			var thick := (4.0 - seg_t * 2.5) * sc
			var alpha := 0.9 - seg_t * 0.4
			draw_line(body_pts[i], body_pts[i + 1],
				Color(1.0, 0.82 - seg_t * 0.2, 0.2, alpha), thick)

		#  Head 
		var hp := body_pts[0]
		# Head shape
		draw_circle(hp, 5.0 * sc, Color(1.0, 0.85, 0.25, 0.9))
		draw_circle(hp + Vector2(2.5 * sc, 0), 3.0 * sc, Color(1.0, 0.75, 0.15))
		# Eyes
		draw_circle(hp + Vector2(3 * sc, -2 * sc), 1.2 * sc, Color(1, 0.2, 0.1))
		draw_circle(hp + Vector2(3 * sc, -2 * sc), 0.5 * sc, Color(1, 1, 0.5))
		# Horns
		draw_line(hp + Vector2(0, -4 * sc), hp + Vector2(-3 * sc, -9 * sc),
			Color(0.85, 0.6, 0.1), 2.0 * sc)
		draw_line(hp + Vector2(2 * sc, -3 * sc), hp + Vector2(0, -10 * sc),
			Color(0.85, 0.6, 0.1), 1.8 * sc)

		#  Whiskers (ru rng) 
		var whisker_wave := sin(_t * 10.0) * 4.0
		draw_line(hp + Vector2(5 * sc, -1 * sc),
			hp + Vector2(14 * sc, -5 * sc + whisker_wave),
			Color(1.0, 0.8, 0.3, 0.6), 1.0)
		draw_line(hp + Vector2(5 * sc, 1 * sc),
			hp + Vector2(14 * sc, 3 * sc + whisker_wave),
			Color(1.0, 0.8, 0.3, 0.6), 1.0)

		#  Legs (4 small claws) 
		for li in 4:
			var leg_i := 1 + li * 2
			if leg_i >= body_pts.size(): break
			var lp := body_pts[leg_i]
			var side: float = 1.0 if li % 2 == 0 else -1.0
			var leg_wave := sin(_t * 8.0 + li * 1.5) * 3.0
			draw_line(lp, lp + Vector2(side * 4 * sc, 5 * sc + leg_wave),
				Color(1.0, 0.75, 0.2, 0.7), 1.5 * sc)
			# Claws
			var tip := lp + Vector2(side * 4 * sc, 5 * sc + leg_wave)
			draw_line(tip, tip + Vector2(side * 1.5, 2), Color(0.9, 0.6, 0.1, 0.5), 0.8)

		#  Tail fin 
		var tail := body_pts[body_pts.size() - 1]
		var tw := sin(_t * 7.0) * 6.0
		draw_line(tail, tail + Vector2(-8 * sc, tw),
			Color(1.0, 0.7, 0.15, 0.6), 2.5 * sc)
		draw_line(tail + Vector2(-8 * sc, tw),
			tail + Vector2(-14 * sc, tw + sin(_t * 5.0) * 4.0),
			Color(1.0, 0.6, 0.1, 0.4), 1.5 * sc)

		#  Glow trail 
		for ti in _trail.size():
			var tt := float(ti) / float(_trail.size())
			var tpos: Vector2 = _trail[ti] - position  # Convert to local space
			draw_circle(tpos, (3.0 + tt * 2.0) * sc,
				Color(1.0, 0.85, 0.3, tt * 0.15))

		#  Sparkle particles 
		for si in 6:
			var sa: float = TAU * si / 6.0 + _t * 3.0
			var sr: float = 12.0 + sin(_t * 4.0 + si) * 5.0
			var sp := Vector2(cos(sa) * sr, sin(sa) * sr) * sc
			draw_circle(sp, 1.5, Color(1.0, 0.9, 0.5, sin(_t * 5.0 + si) * 0.3 + 0.3))

		#  Overall glow 
		draw_circle(hp, 12.0 * sc, Color(1.0, 0.85, 0.3, 0.08))


# 
# LEVEL 3  Shadow in the Bamboo Forest  Characters & VFX
# 


##  Corrupt Soldier (Guard  Level 3) 
class CorruptSoldier extends Node2D:
	var facing_right := true
	var is_boss := false
	var anim_state := "idle"
	var _t := 0.0
	var _anim_t := 0.0
	var _attack_phase := 0.0

	const C_SKIN := Color(0.58, 0.42, 0.28)
	const C_ARMOR := Color(0.12, 0.08, 0.05)      # Dark lacquered
	const C_ARMOR_R := Color(0.35, 0.08, 0.06)     # Dark red trim
	const C_METAL := Color(0.4, 0.38, 0.32)
	const C_CLOTH := Color(0.15, 0.12, 0.08)       # Near-black cloth
	const C_GOLD := Color(0.55, 0.42, 0.12)        # Tarnished gold

	func _process(d: float) -> void:
		_t += d; _anim_t += d; queue_redraw()

	func play_attack() -> void:
		anim_state = "attack"; _anim_t = 0.0; _attack_phase = 0.0
		var tw := create_tween()
		tw.tween_property(self, "_attack_phase", 1.0, 0.3)
		tw.tween_callback(func(): _attack_phase = 0.0; anim_state = "walk")

	func play_hit() -> void:
		var prev := anim_state; anim_state = "hit"
		modulate = Color(1.0, 0.5, 0.4)
		var tw := create_tween()
		tw.tween_property(self, "modulate", Color.WHITE, 0.2)
		tw.tween_callback(func(): anim_state = prev)

	func _draw() -> void:
		var fx: float = -1.0 if facing_right else 1.0
		var bob := sin(_t * 5.0) * 1.0 if anim_state == "walk" else sin(_t * 2.0) * 0.4
		var lean := sin(_t * 5.0) * 0.6 if anim_state == "walk" else 0.0
		var breath := sin(_t * 2.5) * 0.3
		var lwalk := sin(_t * 5.0) * 3.0 if anim_state == "walk" else 0.0
		var atk_angle := _attack_phase * PI * 0.6

		#  Legs (armored) 
		draw_line(Vector2(fx * -3, 0), Vector2(fx * -3 + lwalk, 14), C_METAL, 3.5)
		draw_line(Vector2(fx * 3, 0), Vector2(fx * 3 - lwalk, 14), C_METAL, 3.5)
		# Boots
		draw_rect(Rect2(Vector2(fx * -3 + lwalk - 3, 14), Vector2(6, 3)), C_ARMOR)
		draw_rect(Rect2(Vector2(fx * 3 - lwalk - 3, 14), Vector2(6, 3)), C_ARMOR)

		#  Torso  dark armor 
		draw_colored_polygon(PackedVector2Array([
			Vector2(-8 + lean, -2), Vector2(8 + lean, -2),
			Vector2(7 + lean, -22 + breath), Vector2(-7 + lean, -22 + breath),
		]), C_ARMOR)
		# Armor trim
		draw_line(Vector2(-8 + lean, -2), Vector2(-7 + lean, -22 + breath), C_ARMOR_R, 1.5)
		draw_line(Vector2(8 + lean, -2), Vector2(7 + lean, -22 + breath), C_ARMOR_R, 1.5)
		# Belt
		draw_line(Vector2(-7 + lean, -5), Vector2(7 + lean, -5), C_GOLD, 1.5)

		#  Arms 
		var arm_swing := sin(_t * 5.0) * 6.0 if anim_state == "walk" else 0.0
		# Left arm
		draw_line(Vector2(fx * -7 + lean, -18), Vector2(fx * -10, -10 + arm_swing), C_CLOTH, 3.0)
		# Right arm + spear
		var ra_start := Vector2(fx * 7 + lean, -18)
		var ra_end: Vector2
		if _attack_phase > 0.01:
			ra_end = ra_start + Vector2(fx * 14.0 * sin(atk_angle), -5.0 * cos(atk_angle))
		else:
			ra_end = Vector2(fx * 10, -10 - arm_swing)
		draw_line(ra_start, ra_end, C_CLOTH, 3.0)
		# Spear
		var spear_dir := (ra_end - ra_start).normalized()
		var spear_end := ra_end + spear_dir * 22.0
		draw_line(ra_end, spear_end, Color(0.45, 0.35, 0.2), 2.0)
		draw_line(spear_end, spear_end + spear_dir * 6, C_METAL, 2.5)

		#  Pauldrons 
		draw_circle(Vector2(fx * -7 + lean, -20), 4.0, C_METAL)
		draw_circle(Vector2(fx * 7 + lean, -20), 4.0, C_METAL)

		#  Head  conical helmet 
		var hp := Vector2(lean, -30 + bob)
		# Neck
		draw_line(Vector2(lean, -22 + breath), hp + Vector2(0, 5), C_SKIN, 4.0)
		# Head
		draw_circle(hp, 7.0, C_SKIN)
		# Helmet (conical)
		draw_colored_polygon(PackedVector2Array([
			hp + Vector2(-8, 2), hp + Vector2(8, 2),
			hp + Vector2(5, -5), hp + Vector2(0, -14), hp + Vector2(-5, -5),
		]), C_ARMOR)
		# Helmet band
		draw_line(hp + Vector2(-8, 2), hp + Vector2(8, 2), C_GOLD, 1.8)
		# Nose guard
		draw_line(hp + Vector2(0, -12), hp + Vector2(0, 1), C_METAL, 1.5)

		#  Face 
		var ex := hp.x + fx * 3.0
		draw_circle(Vector2(ex, hp.y - 1), 1.2, Color(0.2, 0.12, 0.05))
		draw_line(Vector2(hp.x + fx * 1.5, hp.y + 3), Vector2(hp.x + fx * 4, hp.y + 3), Color(0.4, 0.25, 0.15), 1.2)

		#  Hit flash 
		if anim_state == "hit":
			draw_colored_polygon(PackedVector2Array([
				Vector2(-14, -40), Vector2(14, -40), Vector2(14, 10), Vector2(-14, 10)
			]), Color(1.0, 0.1, 0.05, 0.35))


##  Corrupt Archer (Level 3) 
class CorruptArcher extends Node2D:
	var facing_right := true
	var anim_state := "idle"
	var _t := 0.0
	var _draw_phase := 0.0

	func _process(d: float) -> void:
		_t += d; queue_redraw()

	func play_draw() -> void:
		_draw_phase = 0.0
		var tw := create_tween()
		tw.tween_property(self, "_draw_phase", 1.0, 0.3)

	func play_release() -> void:
		_draw_phase = 0.0

	func play_hit() -> void:
		var prev := anim_state; anim_state = "hit"
		modulate = Color(1.0, 0.5, 0.4)
		var tw := create_tween()
		tw.tween_property(self, "modulate", Color.WHITE, 0.2)
		tw.tween_callback(func(): anim_state = prev)

	func _draw() -> void:
		var fx: float = 1.0 if facing_right else -1.0
		var breath := sin(_t * 2.5) * 0.3

		#  Body (kneeling pose) 
		draw_colored_polygon(PackedVector2Array([
			Vector2(-5, 0), Vector2(5, 0),
			Vector2(4, -18 + breath), Vector2(-4, -18 + breath),
		]), Color(0.12, 0.08, 0.05))
		# Kneeling leg
		draw_line(Vector2(fx * -3, 0), Vector2(fx * -6, 5), Color(0.22, 0.17, 0.1), 3.0)
		draw_line(Vector2(fx * 3, 0), Vector2(fx * 2, 8), Color(0.22, 0.17, 0.1), 3.0)

		#  Arms + Bow 
		var bow_pull := _draw_phase * 5.0
		# Front arm holding bow
		draw_line(Vector2(fx * 4, -14), Vector2(fx * 14, -14), Color(0.58, 0.42, 0.28), 2.5)
		# Bow (curved)
		var bow_x := fx * 14.0
		draw_arc(Vector2(bow_x, -14), 12.0,
			(-PI * 0.4 if fx > 0 else PI - PI * 0.6),
			(PI * 0.4 if fx > 0 else PI + PI * 0.6),
			12, Color(0.4, 0.28, 0.1), 2.0)
		# Bowstring
		draw_line(Vector2(bow_x, -26), Vector2(bow_x - fx * bow_pull, -14), Color(0.7, 0.65, 0.5), 0.8)
		draw_line(Vector2(bow_x, -2), Vector2(bow_x - fx * bow_pull, -14), Color(0.7, 0.65, 0.5), 0.8)
		# Back arm pulling
		draw_line(Vector2(fx * -4, -14), Vector2(bow_x - fx * bow_pull, -14), Color(0.58, 0.42, 0.28), 2.5)

		#  Head 
		var hp := Vector2(0, -24 + breath)
		draw_circle(hp, 5.5, Color(0.58, 0.42, 0.28))
		# Hood
		draw_colored_polygon(PackedVector2Array([
			hp + Vector2(-6, 1), hp + Vector2(6, 1),
			hp + Vector2(4, -5), hp + Vector2(0, -9), hp + Vector2(-4, -5),
		]), Color(0.15, 0.12, 0.08))
		# Eye
		draw_circle(Vector2(fx * 2.5, hp.y - 0.5), 1.0, Color(0.2, 0.12, 0.05))

		if anim_state == "hit":
			draw_colored_polygon(PackedVector2Array([
				Vector2(-12, -35), Vector2(12, -35), Vector2(12, 10), Vector2(-12, 10)
			]), Color(1.0, 0.1, 0.05, 0.35))


##  Corrupt Shield Soldier (Level 3) 
class CorruptShieldSoldier extends Node2D:
	var facing_right := true
	var anim_state := "idle"
	var _t := 0.0
	var _anim_t := 0.0
	var _attack_phase := 0.0

	func _process(d: float) -> void:
		_t += d; _anim_t += d; queue_redraw()

	func play_attack() -> void:
		anim_state = "attack"; _anim_t = 0.0; _attack_phase = 0.0
		var tw := create_tween()
		tw.tween_property(self, "_attack_phase", 1.0, 0.4)
		tw.tween_callback(func(): _attack_phase = 0.0; anim_state = "walk")

	func play_hit() -> void:
		var prev := anim_state; anim_state = "hit"
		modulate = Color(1.0, 0.5, 0.4)
		var tw := create_tween()
		tw.tween_property(self, "modulate", Color.WHITE, 0.2)
		tw.tween_callback(func(): anim_state = prev)

	func _draw() -> void:
		var fx: float = -1.0 if facing_right else 1.0
		var bob := sin(_t * 3.5) * 0.8 if anim_state == "walk" else sin(_t * 1.8) * 0.4
		var lean := sin(_t * 3.5) * 0.4 if anim_state == "walk" else 0.0
		var breath := sin(_t * 2.0) * 0.3
		var lwalk := sin(_t * 3.5) * 2.5 if anim_state == "walk" else 0.0

		#  Legs (heavy armored) 
		draw_line(Vector2(fx * -4, 2), Vector2(fx * -4 + lwalk, 16), Color(0.35, 0.3, 0.22), 4.5)
		draw_line(Vector2(fx * 4, 2), Vector2(fx * 4 - lwalk, 16), Color(0.35, 0.3, 0.22), 4.5)
		draw_rect(Rect2(Vector2(fx * -4 + lwalk - 4, 16), Vector2(8, 4)), Color(0.12, 0.08, 0.05))
		draw_rect(Rect2(Vector2(fx * 4 - lwalk - 4, 16), Vector2(8, 4)), Color(0.12, 0.08, 0.05))

		#  Torso  heavy plate 
		draw_colored_polygon(PackedVector2Array([
			Vector2(-10 + lean, 0), Vector2(10 + lean, 0),
			Vector2(9 + lean, -24 + breath), Vector2(-9 + lean, -24 + breath),
		]), Color(0.12, 0.08, 0.05))
		# Chest plate cross
		draw_line(Vector2(lean, -5), Vector2(lean, -22 + breath), Color(0.35, 0.08, 0.06), 2.0)
		draw_line(Vector2(-8 + lean, -14), Vector2(8 + lean, -14), Color(0.35, 0.08, 0.06), 2.0)
		# Belt
		draw_line(Vector2(-9 + lean, -3), Vector2(9 + lean, -3), Color(0.55, 0.42, 0.12), 2.0)

		#  LARGE SHIELD (front arm) 
		var shield_x := fx * -12.0 + lean
		draw_colored_polygon(PackedVector2Array([
			Vector2(shield_x - 8, -25), Vector2(shield_x + 8, -25),
			Vector2(shield_x + 6, 5), Vector2(shield_x - 6, 5),
		]), Color(0.3, 0.22, 0.1))
		# Shield iron bands
		for bi in 3:
			var by := -20.0 + bi * 10.0
			draw_line(Vector2(shield_x - 7, by), Vector2(shield_x + 7, by), Color(0.4, 0.38, 0.32), 1.5)
		# Shield boss
		draw_circle(Vector2(shield_x, -10), 4.0, Color(0.4, 0.38, 0.32))
		draw_circle(Vector2(shield_x, -10), 2.0, Color(0.55, 0.42, 0.12))

		#  Back arm + mace 
		var ra_start := Vector2(fx * 8 + lean, -20)
		var ra_end: Vector2
		if _attack_phase > 0.01:
			var atk_a := _attack_phase * PI * 0.7
			ra_end = ra_start + Vector2(fx * 12.0 * sin(atk_a), -8.0 * cos(atk_a))
		else:
			ra_end = Vector2(fx * 12, -12)
		draw_line(ra_start, ra_end, Color(0.58, 0.42, 0.28), 3.0)
		# Mace head
		var mdir := (ra_end - ra_start).normalized()
		var mace_end := ra_end + mdir * 12.0
		draw_line(ra_end, mace_end, Color(0.35, 0.25, 0.12), 2.5)
		draw_circle(mace_end, 4.5, Color(0.4, 0.38, 0.32))
		# Spikes
		for si in 4:
			var sa := TAU * si / 4.0 + _t * 0.5
			draw_line(mace_end, mace_end + Vector2(cos(sa), sin(sa)) * 3.5, Color(0.5, 0.5, 0.45), 1.5)

		#  Pauldrons (heavy) 
		for side in [-1.0, 1.0]:
			var px: float = side * 9.0 * fx + lean
			draw_colored_polygon(PackedVector2Array([
				Vector2(px - 5, -22), Vector2(px + 5, -22),
				Vector2(px + 6, -18), Vector2(px - 6, -18),
			]), Color(0.4, 0.38, 0.32))
			draw_line(Vector2(px - 5, -22), Vector2(px + 5, -22), Color(0.55, 0.42, 0.12), 1.0)

		#  Head  bucket helm 
		var hp := Vector2(lean, -32 + bob)
		draw_line(Vector2(lean, -24 + breath), hp + Vector2(0, 5), Color(0.58, 0.42, 0.28), 4.5)
		# Helmet (bucket style)
		draw_colored_polygon(PackedVector2Array([
			hp + Vector2(-8, 5), hp + Vector2(8, 5),
			hp + Vector2(8, -6), hp + Vector2(5, -10),
			hp + Vector2(-5, -10), hp + Vector2(-8, -6),
		]), Color(0.4, 0.38, 0.32))
		# Eye slit
		draw_line(hp + Vector2(-6, -2), hp + Vector2(6, -2), Color(0.05, 0.03, 0.02), 2.5)
		draw_line(hp + Vector2(-6, -2), hp + Vector2(6, -2), Color(0.8, 0.3, 0.1, 0.3), 1.0)
		# Top plume
		draw_line(hp + Vector2(0, -10), hp + Vector2(fx * 2, -18), Color(0.35, 0.08, 0.06), 3.0)

		if anim_state == "hit":
			draw_colored_polygon(PackedVector2Array([
				Vector2(-16, -45), Vector2(16, -45), Vector2(16, 15), Vector2(-16, 15)
			]), Color(1.0, 0.1, 0.05, 0.3))


##  Boss: L H  Escort Commander (Level 3) 
class LyHoBoss extends Node2D:
	var facing_right := true
	var anim_state := "idle"
	var _t := 0.0
	var _anim_t := 0.0
	var _attack_phase := 0.0
	var phase2 := false

	func _process(d: float) -> void:
		_t += d; _anim_t += d; queue_redraw()

	func play_attack(combo_hit: int = 1) -> void:
		anim_state = "attack"; _anim_t = 0.0; _attack_phase = 0.0
		var tw := create_tween()
		tw.tween_property(self, "_attack_phase", 1.0, 0.35)
		tw.tween_callback(func(): _attack_phase = 0.0; anim_state = "idle")

	func play_hit() -> void:
		var prev := anim_state; anim_state = "hit"
		modulate = Color(1.0, 0.5, 0.4)
		var tw := create_tween()
		tw.tween_property(self, "modulate", Color.WHITE, 0.25)
		tw.tween_callback(func(): anim_state = prev)

	func _draw() -> void:
		var fx: float = -1.0 if facing_right else 1.0
		var bob := sin(_t * 4.0) * 1.0 if anim_state == "walk" else sin(_t * 1.8) * 0.5
		var lean := sin(_t * 4.0) * 0.5 if anim_state == "walk" else 0.0
		var breath := sin(_t * 2.0) * 0.3
		var lwalk := sin(_t * 4.0) * 3.5 if anim_state == "walk" else 0.0
		var atk_ph := _attack_phase

		# Phase 2 red aura
		if phase2:
			for ri in 4:
				var rad := 25.0 + ri * 8.0
				var gpts := PackedVector2Array()
				for j in 17:
					var a := TAU * j / 16.0
					gpts.append(Vector2(cos(a) * rad, sin(a) * rad * 0.5 - 12))
				draw_colored_polygon(gpts, Color(0.8, 0.1, 0.05, 0.06 - ri * 0.012))

		#  Legs (armored) 
		draw_line(Vector2(fx * -4, 2), Vector2(fx * -4 + lwalk, 16), Color(0.35, 0.28, 0.18), 5.0)
		draw_line(Vector2(fx * 4, 2), Vector2(fx * 4 - lwalk, 16), Color(0.35, 0.28, 0.18), 5.0)
		# Greaves
		draw_rect(Rect2(Vector2(fx * -4 + lwalk - 4, 14), Vector2(8, 5)), Color(0.12, 0.08, 0.05))
		draw_rect(Rect2(Vector2(fx * 4 - lwalk - 4, 14), Vector2(8, 5)), Color(0.12, 0.08, 0.05))

		#  Torso  commander plate 
		draw_colored_polygon(PackedVector2Array([
			Vector2(-10 + lean, 0), Vector2(10 + lean, 0),
			Vector2(9 + lean, -26 + breath), Vector2(-9 + lean, -26 + breath),
		]), Color(0.45, 0.08, 0.06))  # Deep red armor
		# Gold dragon emblem outline
		draw_line(Vector2(-4 + lean, -8), Vector2(lean, -22 + breath), Color(0.8, 0.64, 0.14), 1.5)
		draw_line(Vector2(4 + lean, -8), Vector2(lean, -22 + breath), Color(0.8, 0.64, 0.14), 1.5)
		draw_line(Vector2(-4 + lean, -8), Vector2(4 + lean, -8), Color(0.8, 0.64, 0.14), 1.5)
		# Gold armor edges
		draw_line(Vector2(-10 + lean, 0), Vector2(-9 + lean, -26 + breath), Color(0.8, 0.64, 0.14), 2.0)
		draw_line(Vector2(10 + lean, 0), Vector2(9 + lean, -26 + breath), Color(0.8, 0.64, 0.14), 2.0)
		# Belt
		draw_line(Vector2(-9 + lean, -2), Vector2(9 + lean, -2), Color(0.8, 0.64, 0.14), 2.5)

		#  Shoulder plates 
		for side in [-1.0, 1.0]:
			var px: float = side * 10.0 * fx + lean
			draw_colored_polygon(PackedVector2Array([
				Vector2(px - 6, -24), Vector2(px + 6, -24),
				Vector2(px + 7, -19), Vector2(px - 7, -19),
			]), Color(0.12, 0.08, 0.05))
			draw_line(Vector2(px - 6, -24), Vector2(px + 6, -24), Color(0.8, 0.64, 0.14), 1.5)

		#  DUAL BLADES 
		var arm_y := -22.0 + breath
		var weapon_swing := atk_ph * PI * 0.8

		# Left blade
		var la_s := Vector2(fx * -9 + lean, arm_y)
		var la_e: Vector2
		if atk_ph > 0.01:
			la_e = la_s + Vector2(fx * -14.0 * sin(weapon_swing), -6.0 * cos(weapon_swing))
		else:
			la_e = la_s + Vector2(fx * -8, 6)
		draw_line(la_s, la_e, Color(0.58, 0.42, 0.28), 3.5)
		var lb_dir := (la_e - la_s).normalized()
		var lb_end := la_e + lb_dir * 18.0
		draw_line(la_e, lb_end, Color(0.7, 0.7, 0.78), 2.5)
		draw_line(la_e, lb_end, Color(1.0, 1.0, 1.0, 0.4), 1.0)

		# Right blade
		var ra_s := Vector2(fx * 9 + lean, arm_y)
		var ra_e: Vector2
		if atk_ph > 0.01:
			ra_e = ra_s + Vector2(fx * 14.0 * sin(weapon_swing + 0.3), -4.0 * cos(weapon_swing))
		else:
			ra_e = ra_s + Vector2(fx * 8, 6)
		draw_line(ra_s, ra_e, Color(0.58, 0.42, 0.28), 3.5)
		var rb_dir := (ra_e - ra_s).normalized()
		var rb_end := ra_e + rb_dir * 18.0
		draw_line(ra_e, rb_end, Color(0.7, 0.7, 0.78), 2.5)
		draw_line(ra_e, rb_end, Color(1.0, 1.0, 1.0, 0.4), 1.0)
		# Crossguards
		for bld in [la_e, ra_e]:
			draw_line(bld + Vector2(-4, 0), bld + Vector2(4, 0), Color(0.8, 0.64, 0.14), 2.0)

		#  Head  commander helmet with face mask 
		var hp := Vector2(lean, -36 + bob)
		draw_line(Vector2(lean, -26 + breath), hp + Vector2(0, 6), Color(0.58, 0.42, 0.28), 5.0)
		draw_circle(hp, 8.5, Color(0.58, 0.42, 0.28))
		# Kabuto-style helmet
		draw_colored_polygon(PackedVector2Array([
			hp + Vector2(-10, 3), hp + Vector2(10, 3),
			hp + Vector2(8, -5), hp + Vector2(4, -12),
			hp + Vector2(0, -15), hp + Vector2(-4, -12), hp + Vector2(-8, -5),
		]), Color(0.12, 0.08, 0.05))
		# Gold front crest
		draw_colored_polygon(PackedVector2Array([
			hp + Vector2(-3, -12), hp + Vector2(3, -12),
			hp + Vector2(1, -22), hp + Vector2(-1, -22),
		]), Color(0.8, 0.64, 0.14))
		# Gold brow
		draw_line(hp + Vector2(-10, 3), hp + Vector2(10, 3), Color(0.8, 0.64, 0.14), 2.5)
		# Face mask (fierce)
		draw_colored_polygon(PackedVector2Array([
			hp + Vector2(-6, 2), hp + Vector2(6, 2),
			hp + Vector2(5, 8), hp + Vector2(-5, 8),
		]), Color(0.12, 0.08, 0.05))
		# Eye slits (glowing red in phase 2)
		var eye_col := Color(0.9, 0.2, 0.1, 0.8) if phase2 else Color(0.85, 0.75, 0.5)
		draw_line(hp + Vector2(-5, 0), hp + Vector2(-1, 0), eye_col, 2.0)
		draw_line(hp + Vector2(1, 0), hp + Vector2(5, 0), eye_col, 2.0)

		#  Cape (flowing) 
		var cape_sway := sin(_t * 3.0) * 3.0
		for ci in 5:
			var cf := float(ci) / 4.0
			var cx := lean - fx * (5 + ci * 3) + cape_sway * cf
			var cy := -20.0 + ci * 6.0
			draw_colored_polygon(PackedVector2Array([
				Vector2(cx - 4, cy), Vector2(cx + 4, cy),
				Vector2(cx + 5 + cape_sway * cf * 0.5, cy + 8),
				Vector2(cx - 3 + cape_sway * cf * 0.5, cy + 8),
			]), Color(0.45, 0.08, 0.06, 0.7 - cf * 0.15))

		#  Hit flash 
		if anim_state == "hit":
			draw_colored_polygon(PackedVector2Array([
				Vector2(-18, -50), Vector2(18, -50), Vector2(18, 18), Vector2(-18, 18)
			]), Color(1.0, 0.1, 0.05, 0.3))


##  Dagger Projectile (Level 3) 
class DaggerProjectile extends Node2D:
	var dir := Vector2(1, 0)
	var speed := 350.0
	var _age := 0.0

	func _process(d: float) -> void:
		position += dir * speed * d
		_age += d
		if _age > 2.0:
			queue_free()
		queue_redraw()

	func _draw() -> void:
		var fwd := dir.normalized()
		var perp := Vector2(-fwd.y, fwd.x)
		# Blade
		draw_colored_polygon(PackedVector2Array([
			fwd * 8, perp * 2, -fwd * 3, -perp * 2,
		]), Color(0.7, 0.7, 0.78))
		# Handle
		draw_line(-fwd * 3, -fwd * 8, Color(0.35, 0.25, 0.12), 2.0)
		# Glint
		draw_line(Vector2.ZERO, fwd * 6, Color(1.0, 1.0, 1.0, 0.5), 0.8)


##  Dagger Pickup on Ground (Level 3) 
class DaggerPickup extends Node2D:
	var _t := 0.0

	func _process(d: float) -> void:
		_t += d; queue_redraw()

	func _draw() -> void:
		# Dagger lying on ground
		draw_colored_polygon(PackedVector2Array([
			Vector2(-5, -1), Vector2(5, -1), Vector2(6, 0), Vector2(-6, 0),
		]), Color(0.65, 0.65, 0.72))
		draw_line(Vector2(-6, 0), Vector2(-10, 1), Color(0.35, 0.25, 0.12), 1.5)
		# Pickup glow
		var ga := sin(_t * 3.0) * 0.08 + 0.12
		draw_circle(Vector2.ZERO, 12.0, Color(0.7, 0.8, 1.0, ga))


##  Summoned Resistance Soldier (Ally  Level 3) 
class SummonedSoldier extends Node2D:
	var facing_right := true
	var _t := 0.0
	var _anim_t := 0.0
	var anim_state := "idle"

	func _process(d: float) -> void:
		_t += d; _anim_t += d; queue_redraw()

	func _draw() -> void:
		var fx: float = 1.0 if facing_right else -1.0
		var breath := sin(_t * 2.0) * 0.3
		var lwalk := sin(_t * 6.0) * 3.0 if anim_state == "walk" else 0.0

		# Blue-tinted ally aura
		draw_circle(Vector2(0, -12), 18.0, Color(0.2, 0.5, 1.0, 0.06))

		# Legs
		draw_line(Vector2(-3, 0), Vector2(-3 + lwalk, 12), Color(0.25, 0.17, 0.07), 3.0)
		draw_line(Vector2(3, 0), Vector2(3 - lwalk, 12), Color(0.25, 0.17, 0.07), 3.0)

		# Torso  Dai Viet armor (blue tint)
		draw_colored_polygon(PackedVector2Array([
			Vector2(-6, -1), Vector2(6, -1),
			Vector2(5, -18 + breath), Vector2(-5, -18 + breath),
		]), Color(0.15, 0.2, 0.35))
		draw_line(Vector2(-6, -1), Vector2(-5, -18 + breath), Color(0.3, 0.5, 0.8), 1.0)
		draw_line(Vector2(6, -1), Vector2(5, -18 + breath), Color(0.3, 0.5, 0.8), 1.0)

		# Arms + Spear
		var arm_swing := sin(_t * 6.0) * 4.0 if anim_state == "walk" else 0.0
		draw_line(Vector2(fx * -5, -15), Vector2(fx * -8, -8 + arm_swing), Color(0.6, 0.48, 0.32), 2.5)
		draw_line(Vector2(fx * 5, -15), Vector2(fx * 8, -8 - arm_swing), Color(0.6, 0.48, 0.32), 2.5)
		# Spear
		var spear_base := Vector2(fx * 8, -8 - arm_swing)
		draw_line(spear_base, spear_base + Vector2(0, -25), Color(0.4, 0.3, 0.15), 2.0)
		draw_colored_polygon(PackedVector2Array([
			spear_base + Vector2(-2, -25), spear_base + Vector2(2, -25),
			spear_base + Vector2(0, -32),
		]), Color(0.5, 0.5, 0.55))

		# Head
		var hp := Vector2(0, -24 + sin(_t * 2.0) * 0.5)
		draw_circle(hp, 5.5, Color(0.65, 0.52, 0.38))
		# Simple helmet
		draw_colored_polygon(PackedVector2Array([
			hp + Vector2(-6, 1), hp + Vector2(6, 1),
			hp + Vector2(4, -4), hp + Vector2(0, -8), hp + Vector2(-4, -4),
		]), Color(0.15, 0.2, 0.35))
		draw_line(hp + Vector2(-6, 1), hp + Vector2(6, 1), Color(0.3, 0.5, 0.8), 1.5)
		# Eye
		draw_circle(Vector2(fx * 2, hp.y - 0.5), 0.9, Color(0.2, 0.12, 0.05))


##  Weapon Cart (Level 3  destructible) 
class WeaponCartL3 extends Node2D:
	var _t := 0.0
	var destroyed := false

	func _process(d: float) -> void:
		_t += d; queue_redraw()

	func _draw() -> void:
		if destroyed:
			# Broken cart
			draw_colored_polygon(PackedVector2Array([
				Vector2(-20, 0), Vector2(20, 0),
				Vector2(15, -5), Vector2(-18, -3),
			]), Color(0.3, 0.22, 0.1, 0.5))
			# Scattered weapons
			draw_line(Vector2(-10, -2), Vector2(-5, -8), Color(0.5, 0.5, 0.45), 1.5)
			draw_line(Vector2(5, -1), Vector2(10, -6), Color(0.5, 0.5, 0.45), 1.5)
			return

		# Cart body
		draw_colored_polygon(PackedVector2Array([
			Vector2(-22, 0), Vector2(22, 0),
			Vector2(20, -15), Vector2(-20, -15),
		]), Color(0.35, 0.25, 0.12))
		# Side planks
		for i in 3:
			var py: float = -3.0 - float(i) * 4.0
			draw_line(Vector2(-21, py), Vector2(21, py), Color(0.28, 0.2, 0.1), 1.0)
		# Wheels
		for wx in [-16.0, 16.0]:
			draw_circle(Vector2(wx, 3), 5.0, Color(0.3, 0.22, 0.1))
			draw_circle(Vector2(wx, 3), 2.5, Color(0.4, 0.32, 0.18))
			draw_circle(Vector2(wx, 3), 1.0, Color(0.25, 0.18, 0.08))
		# Weapon rack (swords sticking up)
		for wi in 4:
			var sx := -12.0 + wi * 8.0
			draw_line(Vector2(sx, -15), Vector2(sx + 1, -28), Color(0.55, 0.55, 0.6), 1.5)
			draw_line(Vector2(sx - 1, -28), Vector2(sx + 3, -28), Color(0.5, 0.42, 0.12), 1.0)
		# Arrows bundle
		draw_colored_polygon(PackedVector2Array([
			Vector2(8, -15), Vector2(18, -15),
			Vector2(17, -22), Vector2(9, -22),
		]), Color(0.45, 0.35, 0.2))
		# HP label hint
		var ga := sin(_t * 2.5) * 0.1 + 0.4
		draw_circle(Vector2(0, -20), 8.0, Color(1.0, 0.5, 0.1, ga * 0.1))


##  Camp Lantern (Level 3) 
class CampLantern extends Node2D:
	var _t := 0.0
	var lantern_h := 30.0

	func _process(d: float) -> void:
		_t += d; queue_redraw()

	func _draw() -> void:
		# Pole
		draw_line(Vector2(0, 0), Vector2(0, -lantern_h), Color(0.3, 0.22, 0.1), 2.0)
		# Lantern body
		var ly := -lantern_h
		var sway := sin(_t * 2.0) * 1.5
		draw_colored_polygon(PackedVector2Array([
			Vector2(-5 + sway, ly), Vector2(5 + sway, ly),
			Vector2(4 + sway, ly + 12), Vector2(-4 + sway, ly + 12),
		]), Color(0.85, 0.55, 0.15, 0.7))
		# Inner glow
		var flicker := sin(_t * 8.0) * 0.08 + 0.4
		draw_circle(Vector2(sway, ly + 6), 4.0, Color(1.0, 0.7, 0.2, flicker))
		# Warm light radius
		draw_circle(Vector2(sway, ly + 6), 30.0, Color(1.0, 0.65, 0.2, 0.03))
		draw_circle(Vector2(sway, ly + 6), 18.0, Color(1.0, 0.7, 0.3, 0.05))


##  Moon Glow (Level 3 night sky) 
class MoonGlow extends Node2D:
	var _t := 0.0
	var moon_r := 35.0

	func _process(d: float) -> void:
		_t += d; queue_redraw()

	func _draw() -> void:
		# Outer glow halos
		for ri in 6:
			var r := moon_r * (2.5 - ri * 0.3)
			var gp := PackedVector2Array()
			for j in 33:
				var a := TAU * j / 32.0
				gp.append(Vector2(cos(a) * r, sin(a) * r))
			draw_colored_polygon(gp, Color(0.6, 0.7, 0.9, 0.015 + ri * 0.005))
		# Moon disc
		var mp := PackedVector2Array()
		for j in 33:
			var a := TAU * j / 32.0
			mp.append(Vector2(cos(a) * moon_r, sin(a) * moon_r))
		draw_colored_polygon(mp, Color(0.85, 0.88, 0.95, 0.85))
		# Crescent shadow
		var cp := PackedVector2Array()
		for j in 33:
			var a := TAU * j / 32.0
			cp.append(Vector2(cos(a) * moon_r * 0.85 + moon_r * 0.25,
				sin(a) * moon_r * 0.9))
		draw_colored_polygon(cp, Color(0.02, 0.03, 0.08, 0.6))
		# Surface details
		draw_circle(Vector2(-8, -5), 4.0, Color(0.7, 0.72, 0.8, 0.15))
		draw_circle(Vector2(5, 8), 3.0, Color(0.7, 0.72, 0.8, 0.12))
		draw_circle(Vector2(-3, 10), 2.5, Color(0.7, 0.72, 0.8, 0.1))


##  Wooden Fence (Level 3  bamboo fence) 
class WoodenFence extends Node2D:
	var fence_w := 80.0
	var fence_h := 35.0
	var _t := 0.0

	func _process(d: float) -> void:
		_t += d; queue_redraw()

	func _draw() -> void:
		var posts := int(fence_w / 12)
		# Horizontal rails
		draw_line(Vector2(0, -fence_h * 0.3), Vector2(fence_w, -fence_h * 0.3), Color(0.35, 0.28, 0.12), 2.5)
		draw_line(Vector2(0, -fence_h * 0.7), Vector2(fence_w, -fence_h * 0.7), Color(0.32, 0.25, 0.1), 2.5)
		# Posts
		for i in posts + 1:
			var px: float = float(i) * fence_w / float(posts)
			var sway: float = sin(_t * 0.5 + float(i) * 0.7) * 0.5
			draw_line(Vector2(px + sway, 0), Vector2(px + sway, -fence_h), Color(0.3, 0.22, 0.08), 3.0)
			# Top cap
			draw_line(Vector2(px - 2 + sway, -fence_h), Vector2(px + 2 + sway, -fence_h - 3), Color(0.28, 0.2, 0.07), 2.0)
		# Rope binding at joints
		for i in posts + 1:
			var px: float = float(i) * fence_w / float(posts)
			for ry in [-fence_h * 0.3, -fence_h * 0.7]:
				draw_circle(Vector2(px, ry), 2.0, Color(0.4, 0.32, 0.15))


##  Military Tent (Level 3  dark canvas tent) 
class MilitaryTent extends Node2D:
	var tent_w := 55.0
	var tent_h := 40.0
	var _t := 0.0

	func _process(d: float) -> void:
		_t += d; queue_redraw()

	func _draw() -> void:
		var flap := sin(_t * 1.5) * 2.0
		# Base shadow
		draw_colored_polygon(PackedVector2Array([
			Vector2(-tent_w * 0.55, 2), Vector2(tent_w * 0.55, 2),
			Vector2(tent_w * 0.45, 5), Vector2(-tent_w * 0.45, 5),
		]), Color(0, 0, 0, 0.15))
		# Tent body  dark canvas
		draw_colored_polygon(PackedVector2Array([
			Vector2(-tent_w * 0.5, 0), Vector2(tent_w * 0.5, 0),
			Vector2(tent_w * 0.35, -tent_h * 0.6),
			Vector2(0, -tent_h),
			Vector2(-tent_w * 0.35, -tent_h * 0.6),
		]), Color(0.18, 0.14, 0.08))
		# Canvas texture lines
		for i in 4:
			var ly := -tent_h * 0.2 - i * tent_h * 0.18
			draw_line(Vector2(-tent_w * 0.35, ly), Vector2(tent_w * 0.35, ly),
				Color(0.22, 0.17, 0.1, 0.4), 0.7)
		# Ridge line
		draw_line(Vector2(0, -tent_h), Vector2(-tent_w * 0.5, 0), Color(0.14, 0.1, 0.06), 2.0)
		draw_line(Vector2(0, -tent_h), Vector2(tent_w * 0.5, 0), Color(0.14, 0.1, 0.06), 2.0)
		# Entrance flap (animated)
		draw_colored_polygon(PackedVector2Array([
			Vector2(-8, 0), Vector2(8, 0),
			Vector2(6 + flap, -tent_h * 0.55),
			Vector2(-6 + flap, -tent_h * 0.55),
		]), Color(0.15, 0.12, 0.07, 0.85))
		# Entrance shadow
		draw_colored_polygon(PackedVector2Array([
			Vector2(-6, 0), Vector2(6, 0),
			Vector2(4, -tent_h * 0.4), Vector2(-4, -tent_h * 0.4),
		]), Color(0.03, 0.02, 0.01, 0.7))
		# Top flag
		draw_line(Vector2(0, -tent_h), Vector2(0, -tent_h - 10), Color(0.3, 0.22, 0.1), 1.5)
		var flag_sway := sin(_t * 3.0) * 3.0
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, -tent_h - 10), Vector2(8 + flag_sway, -tent_h - 7),
			Vector2(6 + flag_sway, -tent_h - 3), Vector2(0, -tent_h - 5),
		]), Color(0.4, 0.08, 0.06))


##  Dirt Path (Level 3  ground texture) 
class DirtPath extends Node2D:
	var path_w := 200.0
	var path_h := 12.0

	func _draw() -> void:
		# Main path
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, 0), Vector2(path_w, 0),
			Vector2(path_w - 5, path_h), Vector2(5, path_h),
		]), Color(0.22, 0.16, 0.08, 0.35))
		# Path edges (roughened)
		for i in int(path_w / 8):
			var ex := float(i * 8)
			var eh := randf() * 3.0
			draw_line(Vector2(ex, 0), Vector2(ex + 4, -eh), Color(0.18, 0.13, 0.06, 0.2), 1.0)
			draw_line(Vector2(ex, path_h), Vector2(ex + 4, path_h + eh), Color(0.18, 0.13, 0.06, 0.2), 1.0)
		# Footprint marks
		for i in 5:
			var fx := 20.0 + i * path_w * 0.18
			var fy := path_h * 0.4 + sin(i * 1.5) * 2.0
			draw_circle(Vector2(fx, fy), 1.5, Color(0.15, 0.1, 0.05, 0.15))
			draw_circle(Vector2(fx + 3, fy + 2), 1.2, Color(0.15, 0.1, 0.05, 0.12))


##  Fog Particle Layer (Level 3  dense atmospheric fog) 
class FogParticleLayer extends Node2D:
	var fog_w := 600.0
	var fog_h := 80.0
	var _t := 0.0
	var _particles: Array = []
	var density := 25

	func _ready() -> void:
		for i in density:
			_particles.append({
				"x": randf() * fog_w,
				"y": randf() * fog_h,
				"r": randf_range(8, 25),
				"spd": randf_range(3, 12),
				"a": randf_range(0.03, 0.08),
				"phase": randf() * TAU,
			})

	func _process(d: float) -> void:
		_t += d; queue_redraw()

	func _draw() -> void:
		# Base fog wash
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, -fog_h * 0.5), Vector2(fog_w, -fog_h * 0.5),
			Vector2(fog_w, fog_h * 0.5), Vector2(0, fog_h * 0.5),
		]), Color(0.4, 0.45, 0.55, 0.03))

		# Drifting fog particles
		for p in _particles:
			var px: float = fmod(p["x"] + _t * p["spd"], fog_w)
			var py: float = p["y"] - fog_h * 0.5 + sin(_t * 0.5 + p["phase"]) * 5.0
			var pr: float = p["r"] + sin(_t * 0.8 + p["phase"]) * 3.0
			var pa: float = p["a"] * (0.7 + sin(_t * 0.3 + p["phase"]) * 0.3)
			# Soft circle
			draw_circle(Vector2(px, py), pr, Color(0.5, 0.55, 0.65, pa))
			draw_circle(Vector2(px, py), pr * 0.5, Color(0.6, 0.65, 0.75, pa * 0.6))


##  Moonlight Beam (Level 3  volumetric light shaft) 
class MoonlightBeam extends Node2D:
	var beam_w := 60.0
	var beam_h := 200.0
	var _t := 0.0

	func _process(d: float) -> void:
		_t += d; queue_redraw()

	func _draw() -> void:
		var sway := sin(_t * 0.3) * 3.0
		var pulse := sin(_t * 0.8) * 0.008 + 0.04
		# Main beam (tapered from top)
		draw_colored_polygon(PackedVector2Array([
			Vector2(-beam_w * 0.3 + sway, -beam_h), Vector2(beam_w * 0.3 + sway, -beam_h),
			Vector2(beam_w * 0.5, 0), Vector2(-beam_w * 0.5, 0),
		]), Color(0.5, 0.55, 0.8, pulse))
		# Inner bright core
		draw_colored_polygon(PackedVector2Array([
			Vector2(-beam_w * 0.12 + sway, -beam_h), Vector2(beam_w * 0.12 + sway, -beam_h),
			Vector2(beam_w * 0.2, 0), Vector2(-beam_w * 0.2, 0),
		]), Color(0.6, 0.65, 0.9, pulse * 0.8))
		# Ground light pool
		var ga := sin(_t * 0.5) * 0.01 + 0.06
		draw_colored_polygon(PackedVector2Array([
			Vector2(-beam_w * 0.6, -2), Vector2(beam_w * 0.6, -2),
			Vector2(beam_w * 0.5, 6), Vector2(-beam_w * 0.5, 6),
		]), Color(0.5, 0.6, 0.85, ga))
		# Dust particles in beam
		for i in 8:
			var px: float = randf_range(-beam_w * 0.3, beam_w * 0.3) + sway * 0.5
			var py: float = -beam_h + fmod((_t * 15.0 + float(i) * beam_h * 0.125), beam_h)
			var ps: float = randf_range(0.5, 1.5)
			draw_circle(Vector2(px, py), ps, Color(0.7, 0.75, 0.95, randf_range(0.05, 0.15)))


##  Slope Terrain (Level 3  rocky uneven ground) 
class SlopeTerrainL3 extends Node2D:
	var slope_w := 200.0
	var slope_h := 45.0     # max height rise
	var slope_dir := 1.0    # 1.0 = rises to right, -1.0 = rises to left
	var _t := 0.0

	func _process(d: float) -> void:
		_t += d; queue_redraw()

	func _draw() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(position.x * 7 + position.y * 3)

		# Main slope surface  irregular rocky polygon
		var pts := PackedVector2Array()
		var segments := 12
		pts.append(Vector2(0, 0))
		for i in segments + 1:
			var t := float(i) / float(segments)
			var sx := t * slope_w
			var base_h: float
			if slope_dir > 0:
				base_h = -slope_h * t * t  # quadratic rise
			else:
				base_h = -slope_h * (1.0 - t) * (1.0 - t)
			# Rocky variation
			var noise_h := rng.randf_range(-4, 4)
			pts.append(Vector2(sx, base_h + noise_h))
		pts.append(Vector2(slope_w, 0))

		# Dark rocky ground
		draw_colored_polygon(pts, Color(0.18, 0.14, 0.08, 0.9))

		# Lighter top layer (soil)
		var top_pts := PackedVector2Array()
		top_pts.append(Vector2(0, 0))
		for i in segments + 1:
			var t := float(i) / float(segments)
			var sx := t * slope_w
			var base_h2: float
			if slope_dir > 0:
				base_h2 = -slope_h * t * t + 3.0
			else:
				base_h2 = -slope_h * (1.0 - t) * (1.0 - t) + 3.0
			var noise_h2 := rng.randf_range(-3, 3)
			top_pts.append(Vector2(sx, base_h2 + noise_h2))
		top_pts.append(Vector2(slope_w, 0))
		draw_colored_polygon(top_pts, Color(0.28, 0.2, 0.1, 0.7))

		# Rock texture lines (cracks)
		for i in 8:
			var rx := rng.randf_range(10, slope_w - 10)
			var ry_base: float
			var t2 := rx / slope_w
			if slope_dir > 0:
				ry_base = -slope_h * t2 * t2
			else:
				ry_base = -slope_h * (1.0 - t2) * (1.0 - t2)
			var ry := ry_base + rng.randf_range(2, 8)
			var rlen := rng.randf_range(8, 20)
			var rang := rng.randf_range(-0.5, 0.5)
			draw_line(
				Vector2(rx, ry),
				Vector2(rx + cos(rang) * rlen, ry + sin(rang) * rlen),
				Color(0.12, 0.08, 0.04, rng.randf_range(0.2, 0.45)), 1.0)

		# Moss patches on rocks
		for i in 5:
			var mx := rng.randf_range(15, slope_w - 15)
			var mt := mx / slope_w
			var my: float
			if slope_dir > 0:
				my = -slope_h * mt * mt + rng.randf_range(-2, 4)
			else:
				my = -slope_h * (1.0 - mt) * (1.0 - mt) + rng.randf_range(-2, 4)
			var mr := rng.randf_range(4, 10)
			draw_circle(Vector2(mx, my), mr, Color(0.1, 0.25 + rng.randf_range(0, 0.1), 0.08, rng.randf_range(0.2, 0.4)))

		# Small grass tufts on slope surface
		for i in 10:
			var gx := rng.randf_range(5, slope_w - 5)
			var gt := gx / slope_w
			var gy: float
			if slope_dir > 0:
				gy = -slope_h * gt * gt + rng.randf_range(-1, 2)
			else:
				gy = -slope_h * (1.0 - gt) * (1.0 - gt) + rng.randf_range(-1, 2)
			var gh := rng.randf_range(4, 12)
			var gsway := sin(_t * 2.0 + gx * 0.1) * 1.5
			draw_line(
				Vector2(gx, gy),
				Vector2(gx + gsway, gy - gh),
				Color(0.12, rng.randf_range(0.25, 0.45), 0.08, rng.randf_range(0.4, 0.7)), 1.2)


##  Mountain Slope Background (Level 3  tall cliff faces) 
class MountainSlopeBackground extends Node2D:
	var cliff_w := 300.0
	var cliff_h := 250.0
	var side := 1.0  # 1.0 = left cliff, -1.0 = right cliff

	func _draw() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(position.x * 13 + cliff_w * 7)

		# Main cliff body  dark rocky mass
		var pts := PackedVector2Array()
		pts.append(Vector2(0, 0))
		# Build irregular cliff face
		var steps := 10
		for i in steps + 1:
			var t := float(i) / float(steps)
			var base_x: float
			if side > 0:
				base_x = cliff_w * (1.0 - t * t * 0.7)
			else:
				base_x = cliff_w * t * t * 0.7
			var noise_x := rng.randf_range(-15, 15)
			var cy := -cliff_h * t
			pts.append(Vector2(base_x + noise_x, cy))
		# Peak
		if side > 0:
			pts.append(Vector2(rng.randf_range(20, 60), -cliff_h - rng.randf_range(0, 30)))
		else:
			pts.append(Vector2(cliff_w - rng.randf_range(20, 60), -cliff_h - rng.randf_range(0, 30)))
		pts.append(Vector2(0 if side > 0 else cliff_w, -cliff_h))
		pts.append(Vector2(0 if side > 0 else cliff_w, 0))

		draw_colored_polygon(pts, Color(0.1, 0.08, 0.05, 0.85))

		# Rock face texture (lighter streaks/strata)
		for i in 12:
			var sy := -cliff_h * rng.randf_range(0.05, 0.95)
			var sw := rng.randf_range(30, 80)
			var sx: float
			if side > 0:
				sx = rng.randf_range(0, cliff_w * 0.6)
			else:
				sx = rng.randf_range(cliff_w * 0.4, cliff_w)
			draw_line(
				Vector2(sx, sy),
				Vector2(sx + sw * side, sy + rng.randf_range(-8, 8)),
				Color(0.2, 0.16, 0.1, rng.randf_range(0.1, 0.3)), rng.randf_range(1.0, 3.0))

		# Cliff shadow face (darker side)
		var shadow_pts := PackedVector2Array()
		shadow_pts.append(Vector2(0 if side > 0 else cliff_w, 0))
		for i in 6:
			var t := float(i) / 5.0
			var sy := -cliff_h * t
			var sx2: float
			if side > 0:
				sx2 = cliff_w * 0.15 * (1.0 - t * 0.5) + rng.randf_range(-5, 5)
			else:
				sx2 = cliff_w - cliff_w * 0.15 * (1.0 - t * 0.5) + rng.randf_range(-5, 5)
			shadow_pts.append(Vector2(sx2, sy))
		shadow_pts.append(Vector2(0 if side > 0 else cliff_w, -cliff_h))
		draw_colored_polygon(shadow_pts, Color(0.04, 0.03, 0.02, 0.5))

		# Vegetation hanging from cracks
		for i in 8:
			var vx: float
			if side > 0:
				vx = rng.randf_range(10, cliff_w * 0.5)
			else:
				vx = rng.randf_range(cliff_w * 0.5, cliff_w - 10)
			var vy := -cliff_h * rng.randf_range(0.1, 0.8)
			var vlen := rng.randf_range(8, 25)
			# Hanging vine
			draw_line(
				Vector2(vx, vy),
				Vector2(vx + rng.randf_range(-5, 5), vy + vlen),
				Color(0.1, rng.randf_range(0.2, 0.35), 0.06, rng.randf_range(0.3, 0.6)), 1.2)
			# Leaf cluster
			draw_circle(
				Vector2(vx + rng.randf_range(-3, 3), vy + vlen),
				rng.randf_range(3, 7),
				Color(0.08, rng.randf_range(0.2, 0.35), 0.06, rng.randf_range(0.2, 0.45)))

		# Cliff-top bamboo silhouettes
		for i in 6:
			var bx: float
			if side > 0:
				bx = rng.randf_range(5, cliff_w * 0.4)
			else:
				bx = rng.randf_range(cliff_w * 0.6, cliff_w - 5)
			var by := -cliff_h - rng.randf_range(0, 20)
			var bh := rng.randf_range(20, 50)
			draw_line(
				Vector2(bx, by),
				Vector2(bx + rng.randf_range(-3, 3), by - bh),
				Color(0.06, 0.12, 0.04, rng.randf_range(0.3, 0.6)), rng.randf_range(1.5, 3.0))
			# Bamboo leaves
			for li in 3:
				var ly := by - bh * rng.randf_range(0.3, 0.9)
				var ldir := rng.randf_range(-8, 8)
				draw_line(
					Vector2(bx, ly),
					Vector2(bx + ldir, ly - rng.randf_range(3, 8)),
					Color(0.06, 0.15, 0.04, rng.randf_range(0.2, 0.4)), 1.0)


##  Rocky Outcrop (Level 3  large boulders) 
class RockyOutcrop extends Node2D:
	var rock_w := 50.0
	var rock_h := 35.0

	func _draw() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = int(position.x * 11 + rock_h * 5)

		# Main boulder  irregular polygon
		var pts := PackedVector2Array()
		var num_points := 8
		for i in num_points:
			var ang := TAU * float(i) / float(num_points) - PI * 0.5
			var rx := rock_w * 0.5 * (0.7 + rng.randf_range(0, 0.5))
			var ry := rock_h * 0.5 * (0.6 + rng.randf_range(0, 0.6))
			pts.append(Vector2(cos(ang) * rx, sin(ang) * ry - rock_h * 0.35))
		draw_colored_polygon(pts, Color(0.2, 0.16, 0.1, 0.92))

		# Lighter face (front highlight)
		var hl_pts := PackedVector2Array()
		for i in 5:
			var ang := PI * 0.3 + PI * 0.8 * float(i) / 4.0
			var rx := rock_w * 0.35 * (0.7 + rng.randf_range(0, 0.3))
			var ry := rock_h * 0.35 * (0.6 + rng.randf_range(0, 0.4))
			hl_pts.append(Vector2(cos(ang) * rx + 3, sin(ang) * ry - rock_h * 0.3))
		draw_colored_polygon(hl_pts, Color(0.28, 0.22, 0.14, 0.5))

		# Dark shadow underneath
		draw_colored_polygon(PackedVector2Array([
			Vector2(-rock_w * 0.45, -2), Vector2(rock_w * 0.45, -2),
			Vector2(rock_w * 0.35, 5), Vector2(-rock_w * 0.35, 5),
		]), Color(0.05, 0.03, 0.02, 0.45))

		# Crack lines
		for i in 4:
			var cx := rng.randf_range(-rock_w * 0.3, rock_w * 0.3)
			var cy := rng.randf_range(-rock_h * 0.6, -rock_h * 0.1)
			var clen := rng.randf_range(6, 15)
			var cang := rng.randf_range(-0.8, 0.8)
			draw_line(
				Vector2(cx, cy),
				Vector2(cx + cos(cang) * clen, cy + sin(cang) * clen),
				Color(0.08, 0.05, 0.03, rng.randf_range(0.2, 0.5)), 0.8)

		# Moss patches
		for i in 3:
			var mx := rng.randf_range(-rock_w * 0.25, rock_w * 0.25)
			var my := rng.randf_range(-rock_h * 0.5, -rock_h * 0.15)
			var mr := rng.randf_range(3, 7)
			draw_circle(Vector2(mx, my), mr,
				Color(0.08, 0.22 + rng.randf_range(0, 0.1), 0.06, rng.randf_range(0.15, 0.35)))

		# Top edge highlight (rim light)
		for i in 6:
			var ex := -rock_w * 0.35 + i * rock_w * 0.12
			var ey := -rock_h * (0.55 + rng.randf_range(0, 0.15))
			draw_circle(Vector2(ex, ey), 1.5, Color(0.5, 0.45, 0.35, rng.randf_range(0.08, 0.2)))


##  Item Pickup VFX (beautiful golden ring + sparkle effect) 
class ItemPickupVFX extends Node2D:
	var _t := 0.0
	var _particles: Array = []
	var pickup_color := Color(1.0, 0.85, 0.3)  # gold default
	var pickup_text := ""
	var _done := false

	func _ready() -> void:
		z_index = 100
		# Create sparkle particles
		for i in 16:
			var ang := TAU * float(i) / 16.0
			var spd := randf_range(25, 55)
			var r := randf_range(1.0, 2.5)
			_particles.append({
				"ang": ang,
				"spd": spd,
				"r": r,
				"phase": randf() * TAU,
				"rise_spd": randf_range(30, 70),
			})
		# Auto-cleanup after 2 seconds
		var tw := create_tween()
		tw.tween_interval(1.8)
		tw.tween_property(self, "modulate:a", 0.0, 0.3)
		tw.tween_callback(queue_free)

	func _process(d: float) -> void:
		_t += d; queue_redraw()

	func _draw() -> void:
		if _t > 2.2:
			return

		var alpha := 1.0 - clampf(_t / 2.0, 0.0, 1.0)

		#  Expanding golden ring pulse 
		var ring_r := 10.0 + _t * 60.0
		var ring_a := maxf(0.0, 0.6 - _t * 0.35) * alpha
		if ring_a > 0.01:
			var ring_pts := PackedVector2Array()
			for j in 33:
				var a := TAU * j / 32.0
				ring_pts.append(Vector2(cos(a) * ring_r, sin(a) * ring_r * 0.5))
			draw_colored_polygon(ring_pts, Color(pickup_color.r, pickup_color.g, pickup_color.b, ring_a * 0.15))
			# Ring outline
			for j in 32:
				var a1 := TAU * float(j) / 32.0
				var a2 := TAU * float(j + 1) / 32.0
				draw_line(
					Vector2(cos(a1) * ring_r, sin(a1) * ring_r * 0.5),
					Vector2(cos(a2) * ring_r, sin(a2) * ring_r * 0.5),
					Color(pickup_color.r, pickup_color.g, pickup_color.b, ring_a), 2.0)

		#  Second smaller ring (delayed) 
		if _t > 0.1:
			var r2 := 5.0 + (_t - 0.1) * 45.0
			var r2a := maxf(0.0, 0.5 - (_t - 0.1) * 0.4) * alpha
			if r2a > 0.01:
				for j in 32:
					var a1 := TAU * float(j) / 32.0
					var a2 := TAU * float(j + 1) / 32.0
					draw_line(
						Vector2(cos(a1) * r2, sin(a1) * r2 * 0.5),
						Vector2(cos(a2) * r2, sin(a2) * r2 * 0.5),
						Color(1.0, 1.0, 0.9, r2a), 1.2)

		#  Central flash burst 
		var flash_a := maxf(0.0, 1.0 - _t * 4.0) * alpha
		if flash_a > 0.01:
			draw_circle(Vector2.ZERO, 15.0 * flash_a + 5.0, Color(1.0, 0.95, 0.8, flash_a * 0.6))
			draw_circle(Vector2.ZERO, 8.0 * flash_a + 3.0, Color(1.0, 1.0, 1.0, flash_a * 0.8))

		#  Spiraling sparkle particles 
		for p in _particles:
			var pa: float = p["ang"]
			var dist: float = p["spd"] * _t
			var rise: float = p["rise_spd"] * _t
			var spiral: float = pa + _t * 3.0
			var px: float = cos(spiral) * dist
			var py: float = sin(spiral) * dist * 0.4 - rise
			var particle_a: float = maxf(0.0, 1.0 - _t * 0.7) * alpha
			var pr: float = p["r"] * maxf(0.0, 1.0 - _t * 0.5)
			if particle_a > 0.01 and pr > 0.2:
				# Bright sparkle
				draw_circle(Vector2(px, py), pr + 1.0,
					Color(pickup_color.r, pickup_color.g, pickup_color.b, particle_a * 0.3))
				draw_circle(Vector2(px, py), pr,
					Color(1.0, 1.0, 0.9, particle_a * 0.7))
				# Tiny twinkle
				var twinkle := sin(_t * 12.0 + p["phase"]) * 0.5 + 0.5
				draw_circle(Vector2(px, py), pr * 0.4,
					Color(1.0, 1.0, 1.0, particle_a * twinkle))

		#  Rising golden rays 
		for i in 6:
			var ray_ang := TAU * float(i) / 6.0
			var ray_len := 20.0 + _t * 25.0
			var ray_a := maxf(0.0, 0.4 - _t * 0.25) * alpha
			if ray_a > 0.01:
				draw_line(
					Vector2.ZERO,
					Vector2(cos(ray_ang) * ray_len, sin(ray_ang) * ray_len * 0.4 - _t * 20),
					Color(pickup_color.r, pickup_color.g, pickup_color.b, ray_a), 1.5)

		#  Pickup text (floating up) 
		if pickup_text != "" and _t > 0.2:
			var text_a := clampf((_t - 0.2) * 3.0, 0, 1) * maxf(0, 1.0 - (_t - 0.5) * 0.8)
			if text_a > 0.01:
				var text_y := -30.0 - _t * 20.0
				draw_string(ThemeDB.fallback_font, Vector2(-40, text_y),
					pickup_text, HORIZONTAL_ALIGNMENT_CENTER, 80, 14,
					Color(pickup_color.r, pickup_color.g, pickup_color.b, text_a))


## ═══════════════════════════════════════════════════════════
## KỸ NĂNG ĐẶC BIỆT — HỆ THỐNG VFX 3 PHA
## Thiết kế bởi Technical Artist
## Giai đoạn: Tụ khí → Xuất chiêu → Kết thúc
## ═══════════════════════════════════════════════════════════

## ═══ PHA 1: TỤ KHÍ (Charge) ═══
## Các hạt ánh sáng bị hút vào tâm vũ khí → xoắn vortex + phát sáng
## Thông số: Lifetime=0.6s, Gravity=0 (centripetal), InitialVelocity=60-120 hướng tâm
class SkillChargeVFX extends Node2D:
	var _t := 0.0
	var _duration := 0.6          # Thời gian tụ khí
	var _particles: Array[Dictionary] = []
	var _num_particles := 24       # Số hạt ánh sáng
	var _rng := RandomNumberGenerator.new()
	var charge_color := Color(0.95, 0.8, 0.2)  # Vàng kim → trắng khi hội tụ

	func _ready() -> void:
		_rng.randomize()
		z_index = 100
		# Sinh 24 hạt ở vị trí ngẫu nhiên quanh tâm (bán kính 40-80px)
		for i in _num_particles:
			var angle := _rng.randf() * TAU
			var radius := _rng.randf_range(40.0, 80.0)
			_particles.append({
				"ang": angle,                                    # Góc ban đầu
				"r": radius,                                     # Bán kính ban đầu
				"speed": _rng.randf_range(60.0, 120.0),          # Tốc độ hút vào
				"size": _rng.randf_range(1.5, 3.5),              # Kích thước hạt
				"phase": _rng.randf() * TAU,                     # Pha dao động
				"spin": _rng.randf_range(2.0, 5.0) * (1 if _rng.randf() > 0.5 else -1)  # Tốc độ xoắn
			})
		# Tự hủy sau khi hết
		var tw := create_tween()
		tw.tween_interval(_duration)
		tw.tween_callback(queue_free)

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	func _draw() -> void:
		var progress := clampf(_t / _duration, 0, 1)  # 0→1 tiến trình tụ khí
		var alpha := 1.0 - progress * progress          # Mờ dần cuối

		# ── VÒNG GLOW TRUNG TÂM (pulse) ──
		var pulse := sin(_t * 12.0) * 0.3 + 0.7
		var glow_r := 8.0 * (1.0 - progress * 0.6)      # Thu nhỏ khi hội tụ
		draw_circle(Vector2.ZERO, glow_r * 2.0, Color(charge_color.r, charge_color.g, charge_color.b, alpha * 0.15 * pulse))
		draw_circle(Vector2.ZERO, glow_r, Color(1, 1, 1, alpha * 0.5 * pulse))

		# ── HẠT ÁNH SÁNG — BỊ HÚT VÀO TÂM (VORTEX) ──
		for p in _particles:
			# Bán kính giảm dần (bị hút vào) — tốc độ centripetal
			var r: float = maxf(0, float(p["r"]) - float(p["speed"]) * _t)
			# Góc xoắn tăng theo thời gian (vortex spiral)
			var ang: float = float(p["ang"]) + float(p["spin"]) * _t
			var px := cos(ang) * r
			var py := sin(ang) * r * 0.4  # Nén Y cho hiệu ứng perspective

			# Kích thước hạt lớn dần khi gần tâm (hội tụ năng lượng)
			var p_r: float = maxf(float(p["r"]), 0.001)
			var sz: float = float(p["size"]) * (1.0 + (1.0 - r / p_r) * 2.0)
			# Màu chuyển từ vàng → trắng khi gần tâm
			var color_mix := clampf(1.0 - r / p_r, 0, 1)
			var col := charge_color.lerp(Color(1, 1, 1), color_mix)
			col.a = alpha * (0.5 + color_mix * 0.5)

			if r > 0.5:
				draw_circle(Vector2(px, py), sz, col)
				# Đuôi sáng (motion trail) cho mỗi hạt
				var trail_ang: float = ang - float(p["spin"]) * 0.08  # Vị trí trail phía sau
				var trail_r: float = r + float(p["speed"]) * 0.03
				draw_line(
					Vector2(px, py),
					Vector2(cos(trail_ang) * trail_r, sin(trail_ang) * trail_r * 0.4),
					Color(col.r, col.g, col.b, col.a * 0.3), sz * 0.5
				)

		# ── VÒNG NĂNG LƯỢNG THU NHAPJ (contracting rings) ──
		for ri in 3:
			var ring_r := (30.0 - ri * 8.0) * (1.0 - progress) + 4.0
			var ring_a := alpha * 0.25 * (1.0 + sin(_t * 8.0 + ri * 2.0) * 0.3)
			draw_arc(Vector2.ZERO, ring_r, 0, TAU, 20,
				Color(charge_color.r, charge_color.g, charge_color.b, ring_a), 1.5)


## ═══ PHA 2: XUẤT CHIÊU (Release) — Vệt chém vòng cung ═══
## Slash trail hình cung với hiệu ứng méo không khí (distortion)
## Thông số: Lifetime=0.5s, Gravity=0, InitialVelocity=0 (static trail)
class SkillSlashVFX extends Node2D:
	var _t := 0.0
	var _duration := 0.5
	var arc_direction := 1.0       # 1.0 = phải, -1.0 = trái
	var slash_color := Color(0.0, 0.88, 0.95)  # Cyan xanh ngọc
	var arc_radius := 55.0         # Bán kính vòng cung
	var arc_start := -0.8          # Góc bắt đầu (radian)
	var arc_sweep := 2.2           # Độ rộng quét (radian)

	func _ready() -> void:
		z_index = 95
		var tw := create_tween()
		tw.tween_interval(_duration)
		tw.tween_callback(queue_free)

	func _process(d: float) -> void:
		_t += d
		queue_redraw()

	func _draw() -> void:
		var progress := clampf(_t / _duration, 0, 1)
		# Sweep animation: vệt chém mở rộng nhanh rồi fade
		var sweep_progress := clampf(_t / 0.15, 0, 1)  # 150ms để quét xong
		var fade := 1.0 - progress * progress
		if fade < 0.01: return

		var dir := arc_direction

		# ── VỆT CHÉM CHÍNH (polygon arc) ──
		# Vẽ polygon dạng cung dày — texture "vệt chém" procedural
		var pts_outer := PackedVector2Array()
		var pts_inner := PackedVector2Array()
		var num_segs := 32
		var cur_sweep := arc_sweep * sweep_progress

		for i in (num_segs + 1):
			var t_ratio := float(i) / float(num_segs)
			var ang := (arc_start + t_ratio * cur_sweep) * dir
			# Độ dày vệt chém: dày ở giữa, mỏng ở 2 đầu (feathered edges)
			var thickness := 12.0 * sin(t_ratio * PI) * fade
			var r_outer := arc_radius + thickness * 0.5
			var r_inner := arc_radius - thickness * 0.5
			pts_outer.append(Vector2(cos(ang) * r_outer, sin(ang) * r_outer))
			pts_inner.append(Vector2(cos(ang) * r_inner, sin(ang) * r_inner))

		# Ghép thành polygon kín (outer đi, inner về)
		var slash_poly := PackedVector2Array()
		for p in pts_outer:
			slash_poly.append(p)
		for i in range(pts_inner.size() - 1, -1, -1):
			slash_poly.append(pts_inner[i])

		if slash_poly.size() > 3:
			# Màu chính của vệt chém
			draw_colored_polygon(slash_poly, Color(slash_color.r, slash_color.g, slash_color.b, fade * 0.7))

		# ── VIỀN SÁNG (edge glow) ──
		for i in range(1, pts_outer.size()):
			var a_seg := fade * 0.8 * sin(float(i) / float(pts_outer.size()) * PI)
			draw_line(pts_outer[i - 1], pts_outer[i], Color(1, 1, 1, a_seg), 2.0)

		# ── HIỆU ỨNG DISTORTION (méo không khí) ──
		# Sóng xao động phát ra từ vệt chém
		if progress > 0.05 and progress < 0.8:
			var wave_progress := (progress - 0.05) / 0.75
			for wi in 5:
				var wt := wave_progress + wi * 0.12
				if wt > 1.0: continue
				var wave_r := arc_radius + 10 + wt * 35.0  # Sóng mở rộng ra ngoài
				var wave_a := fade * 0.2 * (1.0 - wt)
				var w_start := (arc_start + 0.2) * dir
				var w_end := (arc_start + cur_sweep - 0.2) * dir
				draw_arc(Vector2.ZERO, wave_r, minf(w_start, w_end), maxf(w_start, w_end),
					16, Color(slash_color.r, slash_color.g, slash_color.b, wave_a), 1.2 + (1.0 - wt) * 2.0)

		# ── TIA SÁNG PHÁT RA từ vệt chém ──
		if sweep_progress > 0.3:
			for si in 8:
				var s_ang := (arc_start + float(si) / 8.0 * cur_sweep) * dir
				var s_len := 15.0 + sin(_t * 10 + si) * 5.0
				var s_from := Vector2(cos(s_ang) * arc_radius, sin(s_ang) * arc_radius)
				var s_to := Vector2(cos(s_ang) * (arc_radius + s_len), sin(s_ang) * (arc_radius + s_len))
				var s_a := fade * 0.4 * sin(float(si) / 8.0 * PI)
				draw_line(s_from, s_to, Color(1, 1, 1, s_a), 1.0)

		# ── AFTERIMAGE (vệt mờ phía sau) ──
		if progress > 0.1 and progress < 0.6:
			var ghost_sweep := cur_sweep * 0.7
			for gi in 12:
				var g_ratio := float(gi) / 11.0
				var g_ang := (arc_start + g_ratio * ghost_sweep) * dir
				var g_r := arc_radius * (0.85 + sin(_t * 6 + gi) * 0.05)
				var g_a := fade * 0.15 * sin(g_ratio * PI)
				draw_circle(Vector2(cos(g_ang) * g_r, sin(g_ang) * g_r), 3.0, Color(slash_color.r, slash_color.g, slash_color.b, g_a))


## ═══ PHA 3: KẾT THÚC (Impact) — Tia lửa + Mảnh vỡ ═══
## Sparks + Debris bắn ra theo hướng đòn. Shockwave ring.
## Thông số: Spark Lifetime=0.4s, Gravity=300, InitialVelocity=200-400
##           Debris Lifetime=0.6s, Gravity=500, InitialVelocity=100-250
class SkillImpactVFX extends Node2D:
	var _t := 0.0
	var _duration := 0.8
	var _sparks: Array[Dictionary] = []    # Tia lửa
	var _debris: Array[Dictionary] = []    # Mảnh vỡ
	var _rng := RandomNumberGenerator.new()
	var impact_direction := 1.0            # Hướng đòn đánh
	var impact_color := Color(1, 0.85, 0.3) # Vàng cam lửa
	var _flash := 1.0                       # Flash trắng ban đầu

	func _ready() -> void:
		_rng.randomize()
		z_index = 105

		# ── TẠO TIA LỬA (Sparks) — nhỏ, nhanh, sáng ──
		for i in 20:
			# Hướng bắn: chủ yếu theo hướng đòn đánh, tản ra ±60°
			var base_ang := -PI * 0.5 + impact_direction * 0.3  # Hướng lên + sang
			var ang := base_ang + _rng.randf_range(-1.0, 1.0)
			var speed := _rng.randf_range(200.0, 400.0)  # Initial velocity cao
			_sparks.append({
				"x": 0.0, "y": 0.0,
				"vx": cos(ang) * speed * impact_direction,
				"vy": sin(ang) * speed,
				"life": _rng.randf_range(0.25, 0.45),    # Lifetime ngắn
				"max_life": 0.45,
				"size": _rng.randf_range(1.0, 2.5),
				"bright": _rng.randf_range(0.7, 1.0)     # Độ sáng
			})

		# ── TẠO MẢNH VỠ (Debris) — lớn hơn, nặng hơn ──
		for i in 8:
			var ang := _rng.randf_range(-PI * 0.8, -PI * 0.2)
			var speed := _rng.randf_range(100.0, 250.0)
			_debris.append({
				"x": 0.0, "y": 0.0,
				"vx": cos(ang) * speed * impact_direction,
				"vy": sin(ang) * speed,
				"life": _rng.randf_range(0.4, 0.65),     # Lifetime dài hơn spark
				"max_life": 0.65,
				"size": _rng.randf_range(2.5, 5.0),
				"rot": _rng.randf() * TAU,                # Góc xoay mảnh
				"rot_speed": _rng.randf_range(-8, 8)      # Tốc độ xoay
			})

		var tw := create_tween()
		tw.tween_interval(_duration)
		tw.tween_callback(queue_free)

	func _process(d: float) -> void:
		_t += d
		_flash = maxf(0, _flash - d * 8.0)  # Flash giảm nhanh

		# Update sparks (Gravity = 300 — nhẹ, bay lâu)
		for s in _sparks:
			s["vy"] = float(s["vy"]) + 300.0 * d
			s["x"] = float(s["x"]) + float(s["vx"]) * d
			s["y"] = float(s["y"]) + float(s["vy"]) * d
			s["vx"] = float(s["vx"]) * 0.98
			s["life"] = float(s["life"]) - d

		# Update debris (Gravity = 500 — nặng, rơi nhanh)
		for db in _debris:
			db["vy"] = float(db["vy"]) + 500.0 * d
			db["x"] = float(db["x"]) + float(db["vx"]) * d
			db["y"] = float(db["y"]) + float(db["vy"]) * d
			db["vx"] = float(db["vx"]) * 0.95
			db["rot"] = float(db["rot"]) + float(db["rot_speed"]) * d
			db["life"] = float(db["life"]) - d

		queue_redraw()

	func _draw() -> void:
		var alpha := clampf(1.0 - _t / _duration, 0, 1)

		# ── FLASH TRẮNG (impact moment) ──
		if _flash > 0.1:
			draw_circle(Vector2.ZERO, 20 * _flash, Color(1, 1, 1, _flash * 0.6))
			draw_circle(Vector2.ZERO, 35 * _flash, Color(1, 1, 1, _flash * 0.2))

		# ── SHOCKWAVE RING (vòng sóng xung kích) ──
		if _t < 0.4:
			var ring_progress := _t / 0.4
			var ring_r := 10.0 + ring_progress * 50.0
			var ring_a := (1.0 - ring_progress) * 0.5
			draw_arc(Vector2.ZERO, ring_r, 0, TAU, 24,
				Color(impact_color.r, impact_color.g, impact_color.b, ring_a),
				3.0 * (1.0 - ring_progress) + 0.5)
			# Vòng thứ 2 chậm hơn
			if _t > 0.08:
				var r2_p := (_t - 0.08) / 0.4
				var r2_r := 8.0 + r2_p * 40.0
				draw_arc(Vector2.ZERO, r2_r, 0, TAU, 20,
					Color(1, 1, 1, (1.0 - r2_p) * 0.3), 2.0 * (1.0 - r2_p))

		# ── TIA LỬA (Sparks) — sáng, nhanh ──
		for s in _sparks:
			if float(s["life"]) <= 0: continue
			var sa: float = float(s["life"]) / float(s["max_life"])
			var sz: float = float(s["size"]) * sa
			var bright: float = float(s["bright"])
			# Lõi trắng + viền vàng cam
			draw_circle(Vector2(float(s["x"]), float(s["y"])), sz * 1.5,
				Color(impact_color.r, impact_color.g, impact_color.b, sa * 0.4 * bright))
			draw_circle(Vector2(float(s["x"]), float(s["y"])), sz,
				Color(1.0, 1.0, lerpf(0.7, 1.0, bright), sa * bright))
			# Đuôi tia lửa (motion trail)
			if absf(float(s["vx"])) + absf(float(s["vy"])) > 50:
				var trail_len := 4.0 * sa
				var sdir := Vector2(float(s["vx"]), float(s["vy"])).normalized()
				draw_line(
					Vector2(float(s["x"]), float(s["y"])),
					Vector2(float(s["x"]) - sdir.x * trail_len, float(s["y"]) - sdir.y * trail_len),
					Color(1, 0.9, 0.5, sa * 0.5), sz * 0.6)

		# ── MẢNH VỠ (Debris) — tối hơn, xoay ──
		for db in _debris:
			if float(db["life"]) <= 0: continue
			var da: float = float(db["life"]) / float(db["max_life"])
			var dsz: float = float(db["size"])
			var dx: float = float(db["x"])
			var dy: float = float(db["y"])
			var rot: float = float(db["rot"])
			# Vẽ mảnh vỡ dạng hình thoi xoay
			var pts := PackedVector2Array()
			for ci in 4:
				var ca := rot + float(ci) * PI * 0.5
				pts.append(Vector2(dx + cos(ca) * dsz, dy + sin(ca) * dsz * 0.6))
			draw_colored_polygon(pts, Color(0.4, 0.3, 0.2, da * 0.8))
			# Viền sáng (cạnh nóng)
			draw_line(pts[0], pts[1], Color(impact_color.r, impact_color.g, impact_color.b, da * 0.3), 0.8)
