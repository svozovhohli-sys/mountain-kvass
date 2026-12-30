extends Node3D
## Гирлянда флажков на верёвке, колышущаяся на ветру в вершинном шейдере
## (TIME, без CPU-анимации). Один узел = один draw call. Оба конца верёвки
## закреплены (огибающая sin(πt)), середина провисает на sag, амплитуда
## растёт к нижней кромке флажка. Координаты a/b в setup() — мировые.

const SHADER_CODE := """
shader_type spatial;
render_mode cull_disabled;
uniform float flutter_speed = 2.1;
uniform float flutter_strength = 0.13;
varying vec4 v_color;
void vertex() {
	float env = sin(clamp(UV.x, 0.0, 1.0) * PI);
	float wave = sin(TIME * flutter_speed + UV.x * 11.0)
		+ 0.45 * sin(TIME * flutter_speed * 1.63 + UV.x * 23.0 + 1.7);
	VERTEX.z += wave * flutter_strength * env * (0.25 + 0.75 * UV.y);
	VERTEX.y += abs(wave) * 0.012 * env * UV.y;
	v_color = COLOR;
}
void fragment() {
	ALBEDO = v_color.rgb;
	ROUGHNESS = 0.9;
	SPECULAR = 0.12;
}
"""

const FLAG_COLORS: Array = [
	Color(0.80, 0.24, 0.20), Color(0.93, 0.86, 0.68), Color(0.24, 0.42, 0.64),
	Color(0.25, 0.52, 0.34), Color(0.90, 0.72, 0.26),
]
const ROPE_COLOR := Color(0.20, 0.15, 0.10)

static var _shared_material: ShaderMaterial


func setup(a: Vector3, b: Vector3, sag := 0.35, flag_count := 9, flag_height := 0.34) -> void:
	var delta := b - a
	var flat := Vector3(delta.x, 0.0, delta.z)
	var length := flat.length()
	if length < 0.2:
		return
	var dir := flat / length
	# Локальная +X — вдоль верёвки, локальный +Z — поперёк (туда колышет ветер).
	transform = Transform3D(Basis(Vector3.UP, atan2(-dir.z, dir.x)), a)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rope_n := maxi(8, flag_count * 2)
	for i in rope_n:
		var t0 := float(i) / float(rope_n)
		var t1 := float(i + 1) / float(rope_n)
		var p0 := _rope_point(t0, length, delta.y, sag)
		var p1 := _rope_point(t1, length, delta.y, sag)
		var half := 0.016
		_add_quad(st, p0 + Vector3.UP * half, p1 + Vector3.UP * half,
			p1 - Vector3.UP * half, p0 - Vector3.UP * half,
			Vector2(t0, 0.0), Vector2(t1, 0.0), Vector2(t1, 0.0), Vector2(t0, 0.0),
			ROPE_COLOR)
	var flag_w := minf(0.30, length / float(maxi(flag_count, 1)) * 0.72)
	for i in flag_count:
		var t := (float(i) + 0.5) / float(flag_count)
		var c := _rope_point(t, length, delta.y, sag)
		var top := c.y - 0.01
		var bottom := top - flag_height
		var u0 := t - flag_w * 0.5 / length
		var u1 := t + flag_w * 0.5 / length
		var col: Color = FLAG_COLORS[i % FLAG_COLORS.size()]
		_add_quad(st, Vector3(c.x - flag_w * 0.5, top, 0.0), Vector3(c.x + flag_w * 0.5, top, 0.0),
			Vector3(c.x + flag_w * 0.5, bottom, 0.0), Vector3(c.x - flag_w * 0.5, bottom, 0.0),
			Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0), col)
	var mesh := st.commit()
	if mesh == null:
		return
	mesh.surface_set_material(0, _material())
	var instance := MeshInstance3D.new()
	instance.name = "Flags"
	instance.mesh = mesh
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(instance)


func _rope_point(t: float, length: float, dy: float, sag: float) -> Vector3:
	return Vector3(t * length, dy * t - sag * 4.0 * t * (1.0 - t), 0.0)


func _add_quad(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3,
		uv0: Vector2, uv1: Vector2, uv2: Vector2, uv3: Vector2, color: Color) -> void:
	for pair in [[p0, uv0], [p1, uv1], [p2, uv2], [p0, uv0], [p2, uv2], [p3, uv3]]:
		st.set_normal(Vector3(0.0, 0.0, 1.0))
		st.set_color(color)
		st.set_uv(pair[1])
		st.add_vertex(pair[0])


static func _material() -> ShaderMaterial:
	if _shared_material == null:
		var shader := Shader.new()
		shader.code = SHADER_CODE
		_shared_material = ShaderMaterial.new()
		_shared_material.shader = shader
	return _shared_material
