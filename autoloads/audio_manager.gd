extends Node

## Quản lý audio: nhạc nền và hiệu ứng âm thanh.
## Autoload singleton — truy cập qua AudioManager.

const MUSIC_FADE_DURATION := 1.5
const MAX_SFX_PLAYERS := 8

var _music_player: AudioStreamPlayer
var _sfx_pool: Array[AudioStreamPlayer] = []
var _current_sfx_index: int = 0
var _music_tween: Tween


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_music_player()
	_setup_sfx_pool()


func _setup_music_player() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.bus = "Music"
	_music_player.name = "MusicPlayer"
	add_child(_music_player)


func _setup_sfx_pool() -> void:
	for i in MAX_SFX_PLAYERS:
		var player := AudioStreamPlayer.new()
		player.bus = "SFX"
		player.name = "SFXPlayer_%d" % i
		add_child(player)
		_sfx_pool.append(player)


## Phát nhạc nền với fade in
func play_music(stream: AudioStream, fade_in: float = MUSIC_FADE_DURATION, volume_db: float = 0.0) -> void:
	if _music_tween:
		_music_tween.kill()

	if _music_player.playing:
		# Crossfade: fade out hiện tại rồi fade in mới
		_music_tween = create_tween()
		_music_tween.tween_property(_music_player, "volume_db", -40.0, fade_in * 0.5)
		_music_tween.tween_callback(func():
			_music_player.stream = stream
			_music_player.volume_db = -40.0
			_music_player.play()
		)
		_music_tween.tween_property(_music_player, "volume_db", volume_db, fade_in * 0.5)
	else:
		_music_player.stream = stream
		_music_player.volume_db = -40.0 if fade_in > 0 else volume_db
		_music_player.play()
		if fade_in > 0:
			_music_tween = create_tween()
			_music_tween.tween_property(_music_player, "volume_db", volume_db, fade_in)


## Dừng nhạc với fade out
func stop_music(fade_out: float = MUSIC_FADE_DURATION) -> void:
	if not _music_player.playing:
		return
	if _music_tween:
		_music_tween.kill()
	if fade_out > 0:
		_music_tween = create_tween()
		_music_tween.tween_property(_music_player, "volume_db", -40.0, fade_out)
		_music_tween.tween_callback(_music_player.stop)
	else:
		_music_player.stop()


## Phát SFX (dùng pool để tránh lag)
func play_sfx(stream: AudioStream, volume_db: float = 0.0, pitch: float = 1.0) -> void:
	var player := _sfx_pool[_current_sfx_index]
	_current_sfx_index = (_current_sfx_index + 1) % MAX_SFX_PLAYERS
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch
	player.play()


## Phát SFX với pitch ngẫu nhiên (cho variation tự nhiên)
func play_sfx_varied(stream: AudioStream, volume_db: float = 0.0, pitch_range: float = 0.1) -> void:
	var pitch := randf_range(1.0 - pitch_range, 1.0 + pitch_range)
	play_sfx(stream, volume_db, pitch)


## Set volume cho music bus
func set_music_volume(linear: float) -> void:
	AudioServer.set_bus_volume_db(
		AudioServer.get_bus_index("Music"),
		linear_to_db(linear)
	)


## Set volume cho SFX bus
func set_sfx_volume(linear: float) -> void:
	AudioServer.set_bus_volume_db(
		AudioServer.get_bus_index("SFX"),
		linear_to_db(linear)
	)
