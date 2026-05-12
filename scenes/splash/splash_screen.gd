extends Control

## Splash Screen — Logo tròn hiện lên với hiệu ứng dồn dập.
## Background đen → particles → trống dồn → logo zoom → hold → fade out → chuyển cảnh.

@onready var ash_particles: GPUParticles2D = $AshParticles
@onready var logo_texture: TextureRect = $CenterContainer/VBoxContainer/LogoTexture

const NEXT_SCENE := "res://scenes/cinematic/opening_cinematic.tscn"

var _sfx_player: AudioStreamPlayer
var _disappear_player: AudioStreamPlayer


func _ready() -> void:
	logo_texture.modulate.a = 0.0
	ash_particles.emitting = false
	
	# SFX players
	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.bus = "SFX"
	add_child(_sfx_player)
	
	_disappear_player = AudioStreamPlayer.new()
	_disappear_player.bus = "SFX"
	add_child(_disappear_player)
	
	GameManager.current_state = GameManager.GameState.SPLASH
	
	# Nhạc intro nền bắt đầu ngay (Vietnamese folk rising)
	AudioManager.play_music(SfxGenerator.create_splash_intro(), 0.5, -3.0)
	
	_play_splash_sequence()


func _play_splash_sequence() -> void:
	var tween := create_tween()
	
	# ─── Phase 1: Build-up (1s) ───
	# Chờ nhạc intro build up
	tween.tween_interval(0.8)
	
	# Particles bắn nổ
	tween.tween_callback(func():
		ash_particles.emitting = true
	)
	tween.tween_interval(0.4)
	
	# ─── Phase 2: Logo xuất hiện DỒN DẬP ───
	# Logo SFX (gong + trống dồn) + Logo hiện
	tween.tween_callback(func():
		_sfx_player.stream = SfxGenerator.create_logo_sfx()
		_sfx_player.volume_db = 3.0
		_sfx_player.play()
		logo_texture.pivot_offset = logo_texture.size / 2.0
		logo_texture.scale = Vector2(0.3, 0.3)
	)
	
	# Logo zoom in mạnh + fade in
	tween.tween_property(logo_texture, "modulate:a", 1.0, 0.15)\
		.set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(logo_texture, "scale", Vector2(1.15, 1.15), 0.3)\
		.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)
	
	# Bounce back nhẹ (settle)
	tween.tween_property(logo_texture, "scale", Vector2(1.0, 1.0), 0.25)\
		.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	
	# ─── Phase 3: Hold (giữ logo hiện 2.5s) ───
	tween.tween_interval(2.0)
	
	# ─── Phase 4: Logo biến mất + chuyển cảnh ───
	tween.tween_callback(func():
		_disappear_player.stream = SfxGenerator.create_logo_disappear_sfx()
		_disappear_player.volume_db = 1.0
		_disappear_player.play()
	)
	
	# Logo shrink + fade out
	tween.tween_property(logo_texture, "scale", Vector2(0.7, 0.7), 0.4)\
		.set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tween.parallel().tween_property(logo_texture, "modulate:a", 0.0, 0.35)\
		.set_ease(Tween.EASE_IN)
	
	# Particles dừng
	tween.tween_callback(func():
		ash_particles.emitting = false
	)
	
	# Chờ rồi chuyển cảnh
	tween.tween_interval(0.3)
	tween.tween_callback(_go_to_cinematic)


func _go_to_cinematic() -> void:
	SceneManager.transition_to(NEXT_SCENE)
