shader_type canvas_item;
render_mode unshaded;

uniform float charge : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 artwork = COLOR;
	float luminance = dot(artwork.rgb, vec3(0.2126, 0.7152, 0.0722));
	vec3 dormant = vec3(luminance * 0.52);
	COLOR = vec4(mix(dormant, artwork.rgb, charge), artwork.a);
}
