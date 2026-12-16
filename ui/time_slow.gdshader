// Mundo ralentizado: desatura, tiñe de azul y oscurece los bordes.
// `strength` va de 0 (normal) a 1 (ralentización completa).
shader_type canvas_item;

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float strength : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 c = texture(screen_tex, SCREEN_UV).rgb;
	float gray = dot(c, vec3(0.299, 0.587, 0.114));
	vec3 cold = vec3(gray) * vec3(0.75, 0.92, 1.3);
	vec3 result = mix(c, cold, strength * 0.85);
	float vignette = smoothstep(0.35, 0.75, length(SCREEN_UV - 0.5));
	result = mix(result, vec3(0.08, 0.2, 0.35), vignette * strength * 0.55);
	COLOR = vec4(result, 1.0);
}
