shader_type spatial;
// Оконное стекло дома (Фаза 2.7). Лёгкий аналитический шейдер без текстур:
// не использует экранных/глубинных текстур и радианс-куба неба, поэтому код
// одинаково валиден и в forward_plus, и в gl_compatibility. Рама и скосы
// гасятся по UV, отражение неба задаётся цветом по Fresnel.
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

// Тёмное стекло днём.
uniform vec4 tint_color : source_color = vec4(0.16, 0.24, 0.30, 1.0);
// Мягкое отражение неба на скользящих углах.
uniform vec4 sky_reflect_color : source_color = vec4(0.58, 0.72, 0.88, 1.0);
// Тёплый свет комнаты вечером/ночью.
uniform vec4 interior_glow_color : source_color = vec4(1.0, 0.74, 0.38, 1.0);
// Управляется временем суток: 0 днём, > 0 вечером.
uniform float interior_glow : hint_range(0.0, 3.0) = 0.0;
uniform float fresnel_power : hint_range(1.0, 6.0) = 3.0;
uniform float roughness_val : hint_range(0.02, 0.3) = 0.08;
uniform float specular_val : hint_range(0.0, 1.0) = 0.85;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.15;

void fragment() {
	// Fresnel: 0 «в лоб», 1 на скользящем угле — там стекло зеркалит небо.
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), fresnel_power);

	// Тонкий силуэт рамы: расстояние до ближайшего края UV. У самой кромки
	// 0 (тёмная рама / скос), к центру плавно 1 (чистое стекло). Без этого
	// плоскость окна читается ровным прямоугольником.
	vec2 uv_edge = min(UV, vec2(1.0) - UV);
	float edge = min(uv_edge.x, uv_edge.y);
	float edge_vignette = smoothstep(0.0, 0.085, edge);

	// Лёгкая «шторка»: мягкая вертикальная полутень, чтобы стёкла в ряду
	// отличались друг от друга и не сливались в одну панель.
	float curtain = 0.94 + 0.06 * smoothstep(0.0, 1.0, UV.x);

	// Темнеет к краям — окно выглядит проёмом, а не плёнкой.
	vec3 glass = mix(tint_color.rgb, sky_reflect_color.rgb, fresnel);
	glass *= mix(0.62, 1.0, edge_vignette) * curtain;

	ALBEDO = glass;
	ROUGHNESS = roughness_val;
	SPECULAR = specular_val;
	METALLIC = metallic_val;

	// Внутренние поверхности «в лоб» прозрачнее (видна тёмная комната),
	// на скользящем угле стекло плотное и отражающее.
	ALPHA = clamp(mix(0.66, 0.96, fresnel), 0.0, 1.0);

	// Тёплый свет изнутри: у кромки проёма (frame) ярче, в центре стекла слабее.
	EMISSION = interior_glow_color.rgb * interior_glow * (0.45 + 0.55 * (1.0 - edge_vignette));
}
