shader_type canvas_item;
// Pós-processamento estilo monitor CRT: aberração cromática, linhas de varredura,
// vinheta, falha digital (glitch) e flash de tela.

uniform sampler2D screen_tex : hint_screen_texture, filter_nearest;
uniform float aberration = 0.0;
uniform float glitch = 0.0;
uniform float scan = 0.07;
uniform float vignette = 0.45;
uniform float flash = 0.0;
uniform vec4 flash_color : source_color = vec4(1.0);

float hash(float n) { return fract(sin(n) * 43758.5453); }

void fragment() {
	vec2 uv = SCREEN_UV;
	if (glitch > 0.0) {
		float band = floor(uv.y * 30.0);
		float h = hash(band + floor(TIME * 24.0));
		if (h > 0.7) {
			uv.x += (hash(band * 3.1 + TIME) - 0.5) * 0.05 * glitch;
		}
	}
	vec2 off = vec2(aberration * SCREEN_PIXEL_SIZE.x, 0.0);
	vec3 col;
	col.r = texture(screen_tex, uv + off).r;
	col.g = texture(screen_tex, uv).g;
	col.b = texture(screen_tex, uv - off).b;
	float line = mod(FRAGCOORD.y, 2.0) < 1.0 ? 1.0 - scan : 1.0;
	col *= line;
	vec2 d = uv - 0.5;
	col *= 1.0 - dot(d, d) * vignette * 2.0;
	col = mix(col, flash_color.rgb, flash);
	COLOR = vec4(col, 1.0);
}
