shader_type spatial;
render_mode unshaded, cull_back;
// Sol sombre avec grille néon alignée sur les tuiles (2 m). Très bon marché sur mobile.

uniform vec4 base_color : source_color = vec4(0.012, 0.02, 0.035, 1.0);
uniform vec4 line_color : source_color = vec4(0.0, 1.0, 0.61, 1.0);
uniform float cell = 2.0;
uniform float line_width = 0.025;
uniform float intensity = 0.9;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 f = fract(world_pos.xz / cell + 0.5);
	vec2 d = min(f, 1.0 - f) * cell;
	float m = min(d.x, d.y);
	float line = 1.0 - smoothstep(line_width, line_width * 2.5, m);
	ALBEDO = mix(base_color.rgb, line_color.rgb * intensity, line * 0.35);
}
