extends CanvasLayer

## Quản lý scene transitions với hiệu ứng ink wash.
## Autoload singleton — truy cập qua SceneManager.

signal transition_started
signal transition_midpoint  ## Giữa transition — lúc scene thay đổi
signal transition_finished

const TRANSITION_DURATION := 1.2

var _transition_rect: ColorRect
var _shader_material: ShaderMaterial
var _is_transitioning := false
var _swoosh_player: AudioStreamPlayer

@onready var _noise_texture: NoiseTexture2D = _create_noise_texture()


func _ready() -> void:
	layer = 100
	process_mode = Node.PROCESS_MODE_ALWAYS
	_setup_transition_overlay()
	# SFX player cho swoosh
	_swoosh_player = AudioStreamPlayer.new()
	_swoosh_player.bus = "SFX"
	add_child(_swoosh_player)


func _setup_transition_overlay() -> void:
	_transition_rect = ColorRect.new()
	_transition_rect.name = "TransitionOverlay"
	_transition_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_transition_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	
	# Tạo shader material
	var shader := Shader.new()
	shader.code = _get_ink_shader_code()
	_shader_material = ShaderMaterial.new()
	_shader_material.shader = shader
	_shader_material.set_shader_parameter("progress", 0.0)
	_shader_material.set_shader_parameter("ink_color", Color(0.05, 0.03, 0.02, 1.0))
	
	# Gán noise texture sau khi nó sẵn sàng
	_noise_texture.changed.connect(func():
		_shader_material.set_shader_parameter("noise_tex", _noise_texture)
	)
	
	_transition_rect.material = _shader_material
	_transition_rect.visible = false
	add_child(_transition_rect)


## Chuyển scene với hiệu ứng ink wash
func transition_to(scene_path: String) -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	transition_started.emit()
	
	_transition_rect.visible = true
	_transition_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	
	# Phát tiếng swoosh
	_swoosh_player.stream = SfxGenerator.create_swoosh()
	_swoosh_player.play()
	
	# Phase 1: Ink wash phủ lên (0 → 1)
	var tween := create_tween()
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.tween_method(_set_progress, 0.0, 1.0, TRANSITION_DURATION * 0.5)
	tween.tween_callback(func():
		transition_midpoint.emit()
		# Đổi scene
		get_tree().change_scene_to_file(scene_path)
	)
	tween.tween_interval(0.15)  # Chờ scene load
	# Phase 2: Ink wash rút đi (1 → 0)
	tween.tween_method(_set_progress, 1.0, 0.0, TRANSITION_DURATION * 0.5)
	tween.tween_callback(func():
		_transition_rect.visible = false
		_transition_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_is_transitioning = false
		transition_finished.emit()
	)


## Fade to black đơn giản
func fade_to_black(duration: float = 0.5) -> void:
	_transition_rect.visible = true
	_transition_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween()
	tween.tween_method(_set_progress, 0.0, 1.0, duration)


## Fade from black
func fade_from_black(duration: float = 0.5) -> void:
	var tween := create_tween()
	tween.tween_method(_set_progress, 1.0, 0.0, duration)
	tween.tween_callback(func():
		_transition_rect.visible = false
		_transition_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	)


func _set_progress(value: float) -> void:
	_shader_material.set_shader_parameter("progress", value)


func _create_noise_texture() -> NoiseTexture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.frequency = 0.008
	noise.fractal_octaves = 4
	noise.fractal_lacunarity = 2.5
	
	var tex := NoiseTexture2D.new()
	tex.noise = noise
	tex.width = 512
	tex.height = 512
	tex.seamless = true
	return tex


func _get_ink_shader_code() -> String:
	return """
shader_type canvas_item;

uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform sampler2D noise_tex;
uniform vec4 ink_color : source_color = vec4(0.05, 0.03, 0.02, 1.0);
uniform float edge_softness : hint_range(0.0, 0.3) = 0.08;

void fragment() {
	float noise_val = texture(noise_tex, UV).r;
	
	// Dùng noise để tạo pattern mực loang
	float threshold = progress * (1.0 + edge_softness * 2.0) - edge_softness;
	float alpha = smoothstep(threshold - edge_softness, threshold + edge_softness, noise_val);
	alpha = 1.0 - alpha;
	
	// Thêm edge tối hơn ở viền mực
	float edge = smoothstep(threshold - edge_softness, threshold, noise_val) 
				- smoothstep(threshold, threshold + edge_softness, noise_val);
	vec3 final_color = ink_color.rgb - vec3(edge * 0.03);
	
	COLOR = vec4(final_color, alpha);
}
"""
