shader_type canvas_item;
// Placeholder — perspective 2.5D shader
uniform float fog_intensity : hint_range(0, 1) = 0.08;
uniform vec4 fog_color : source_color = vec4(0.5, 0.45, 0.35, 1.0);
uniform float vignette_strength : hint_range(0, 1) = 0.3;
uniform float warmth : hint_range(-0.5, 0.5) = 0.08;
uniform float contrast : hint_range(0.5, 2.0) = 1.05;
void fragment() {
	COLOR = texture(TEXTURE, UV);
}
