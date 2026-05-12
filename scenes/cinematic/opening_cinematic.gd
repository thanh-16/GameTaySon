extends Control

## Opening Cinematic — Giới thiệu cuộc khởi nghĩa Tây Sơn.
## Parallax storytelling với TYPEWRITER text effect — ngắn gọn, hào hùng.

@onready var bg_texture: TextureRect = $BackgroundTexture
@onready var overlay: ColorRect = $Overlay
@onready var fire_particles: GPUParticles2D = $FireParticles
@onready var ash_particles: GPUParticles2D = $AshParticles
@onready var story_panel: PanelContainer = $StoryContainer/StoryPanel
@onready var story_label: RichTextLabel = $StoryContainer/StoryPanel/StoryLabel
@onready var skip_button: Button = $SkipButton
@onready var continue_label: Label = $ContinueLabel

const NEXT_SCENE := "res://scenes/main_menu/main_menu.tscn"
const TYPEWRITER_SPEED := 0.02  # nhanh hơn — gõ chữ nhanh

# Cinematic beats — 5 slides about Tây Sơn uprising
var _beats: Array[Dictionary] = [
	{
		"text": "Năm 1771, ba anh em Tây Sơn đứng lên khởi nghĩa.\nNguyễn Huệ — vị anh hùng áo vải cờ đào\nsẽ viết nên trang sử oai hùng!",
		"duration": 4.0,
		"overlay_color": Color(0.1, 0.03, 0.0, 0.4),
		"fire": true,
	},
]

var _current_beat := 0
var _is_playing := true
var _typewriter_tween: Tween
var _tick_player: AudioStreamPlayer
var _tick_timer: float = 0.0
var _is_typing := false
var _key_sound: AudioStream


func _ready() -> void:
	GameManager.current_state = GameManager.GameState.CINEMATIC

	# Tạo tiếng gõ phím procedural
	_key_sound = SfxGenerator.create_key_tick()
	_tick_player = AudioStreamPlayer.new()
	_tick_player.bus = "SFX"
	_tick_player.volume_db = -3.0
	add_child(_tick_player)

	# Setup ban đầu
	story_label.text = ""
	story_label.visible_ratio = 0.0
	story_label.modulate.a = 1.0
	continue_label.modulate.a = 0.0
	fire_particles.emitting = false
	ash_particles.emitting = true
	bg_texture.modulate.a = 0.0

	# Nhạc nền cinematic (Vietnamese folk epic)
	AudioManager.play_music(SfxGenerator.create_cinematic_music(), 2.0, -5.0)

	# Fade in background
	var intro_tween := create_tween()
	intro_tween.tween_property(bg_texture, "modulate:a", 1.0, 1.2)
	intro_tween.tween_callback(func():
		skip_button.pressed.connect(_skip_cinematic)
		_play_next_beat()
	)


func _play_next_beat() -> void:
	if _current_beat >= _beats.size():
		_show_continue_prompt()
		return

	if not _is_playing:
		return

	var beat: Dictionary = _beats[_current_beat]
	var tween := create_tween()

	# Fade out text cũ nếu có
	if _current_beat > 0:
		tween.tween_property(story_label, "modulate:a", 0.0, 0.3)

	# Set text mới và bắt đầu typewriter
	tween.tween_callback(func():
		story_label.text = beat["text"]
		story_label.visible_ratio = 0.0
		story_label.modulate.a = 1.0
		_update_environment(beat)
		_start_typewriter(beat["text"].length())
	)

	# Chờ typewriter xong + duration
	var type_time: float = beat["text"].length() * TYPEWRITER_SPEED
	tween.tween_interval(type_time + beat["duration"])

	# Beat tiếp
	tween.tween_callback(func():
		_current_beat += 1
		_play_next_beat()
	)


## Hiệu ứng typewriter
func _start_typewriter(char_count: int) -> void:
	if _typewriter_tween:
		_typewriter_tween.kill()
	var duration: float = char_count * TYPEWRITER_SPEED
	_is_typing = true
	_tick_timer = 0.0
	_typewriter_tween = create_tween()
	_typewriter_tween.tween_property(story_label, "visible_ratio", 1.0, duration)
	_typewriter_tween.tween_callback(func():
		_is_typing = false
	)


## Phát tiếng gõ phím cơ
func _process(delta: float) -> void:
	if _is_typing and _key_sound:
		_tick_timer -= delta
		if _tick_timer <= 0.0:
			_tick_timer = 0.07
			_tick_player.stream = _key_sound
			_tick_player.pitch_scale = randf_range(0.9, 1.1)
			_tick_player.play()


func _update_environment(beat: Dictionary) -> void:
	var tween := create_tween()
	tween.tween_property(overlay, "color", beat["overlay_color"], 1.2)
	fire_particles.emitting = beat["fire"]


func _show_continue_prompt() -> void:
	var tween := create_tween().set_loops()
	continue_label.modulate.a = 0.0
	tween.tween_property(continue_label, "modulate:a", 0.9, 1.0)
	tween.tween_property(continue_label, "modulate:a", 0.2, 1.0)

	await get_tree().create_timer(5.0).timeout
	if _is_playing:
		_go_to_menu()


func _input(event: InputEvent) -> void:
	if _current_beat >= _beats.size():
		if (event is InputEventScreenTouch and event.pressed) or \
		   (event is InputEventMouseButton and event.pressed):
			_go_to_menu()


func _skip_cinematic() -> void:
	_is_playing = false
	_go_to_menu()


func _go_to_menu() -> void:
	_is_playing = false
	SceneManager.transition_to(NEXT_SCENE)
