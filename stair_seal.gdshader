shader_type canvas_item;
render_mode unshaded;

uniform vec4 seal_color : source_color = vec4(0.15, 0.75, 1.0, 1.0);
uniform float speed : hint_range(0.0, 3.0) = 0.7;
uniform float seal_opacity : hint_range(0.0, 1.0) = 1.0;

void fragment() {
    float t = TIME * speed;

    // Hai lớp vân chảy lệch hướng nhau.
    float wave = sin(UV.x * 65.0 + UV.y * 8.0 - t * 5.0
        + sin(UV.y * 11.0 + t) * 1.8);
    float fine_wave = sin(UV.x * 150.0 - UV.y * 19.0 + t * 3.0);
    float strands = pow(wave * 0.5 + 0.5, 7.0);
    strands *= mix(0.45, 1.0, fine_wave * 0.5 + 0.5);

    // Viền trên và dưới sáng dần rồi dịu xuống.
    float edge_distance = min(UV.y, 1.0 - UV.y);
    float halo = 1.0 - smoothstep(0.0, 0.25, edge_distance);
    float rim = 1.0 - smoothstep(0.01, 0.05, edge_distance);
    float pulse = 0.85 + 0.15 * sin(t * 3.0);

    float highlight = clamp(strands * 0.55 + rim * pulse, 0.0, 1.0);
    vec3 color = mix(seal_color.rgb, vec3(0.85, 0.97, 1.0), highlight);
    float opacity = 0.15 + strands * 0.25 + halo * 0.24 + rim * 0.30;

    COLOR = vec4(color, opacity * seal_color.a * seal_opacity);
} 