shader_type canvas_item;
// Передний план (колонны, арки поверх героя): вокруг путника и ближайших врагов
// становится полупрозрачным, чтобы не прятать бой и прыжки.
// Центры и радиусы — в пикселях экрана (обновляет Room каждый кадр).
uniform vec4 holes[4];  // xy — центр, z — радиус (0 = дыры нет)
uniform float min_alpha = 0.28;

void fragment() {
	vec4 c = texture(TEXTURE, UV) * COLOR;
	vec2 px = SCREEN_UV / SCREEN_PIXEL_SIZE;
	float k = 1.0;
	for (int i = 0; i < 4; i++) {
		float r = holes[i].z;
		if (r > 0.0) {
			k = min(k, smoothstep(r * 0.6, r, distance(px, holes[i].xy)));
		}
	}
	c.a *= mix(min_alpha, 1.0, k);
	COLOR = c;
}
