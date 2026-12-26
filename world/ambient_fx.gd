class_name AmbientFx
extends RefCounted
## Лёгкие эффекты «живости» долины: дымок из труб и пар над котлом.
##
## Почему CPUParticles3D, а не GPUParticles3D:
##   * Radeon HD 8670M + gl_compatibility — CPU-частицы это просто несколько
##     десятков трансформов в MultiMesh, без compute-шейдеров и лишних буферов;
##   * 8–14 частиц на эффект: на глаз — живой дымок, по цене — ничто;
##   * один эмиттер = 1 draw call, материал unshaded (без света и без текстур),
##     поэтому сцена не получает ни одного лишнего шейдерного прохода.
##
## Цвет частицы приходит через COLOR инстанса, поэтому у материала включён
## vertex_color_use_as_albedo — иначе плавное затухание (color_ramp) не видно.

const SMOKE_COLOR := Color(0.86, 0.85, 0.82)
const STEAM_COLOR := Color(0.94, 0.93, 0.89)


## Дымок из трубы: медленно всплывает, слегка сносится ветром и тает.
## Живёт долго и стартует бодро, чтобы столбик успевал подняться высоко над
## крышами и уже там раствориться в небе, а не «клубился» у самого колпака.
static func smoke(amount := 12) -> CPUParticles3D:
	var particles := _base(amount, SMOKE_COLOR, 0.10)
	particles.lifetime = 4.6
	particles.preprocess = 2.6          # столбик уже стоит в первом кадре
	particles.spread = 10.0
	particles.initial_velocity_min = 0.34
	particles.initial_velocity_max = 0.72
	particles.gravity = Vector3(0.10, 0.02, 0.0)
	particles.damping_min = 0.05
	particles.damping_max = 0.15
	particles.scale_amount_min = 0.75
	particles.scale_amount_max = 1.6
	return particles


## Пар над котлом: быстрее, мельче, с тёплым отсветом от топки в начале жизни.
static func steam(amount := 10) -> CPUParticles3D:
	var particles := _base(amount, STEAM_COLOR, 0.08)
	particles.lifetime = 1.6
	particles.spread = 18.0
	particles.initial_velocity_min = 0.28
	particles.initial_velocity_max = 0.55
	particles.gravity = Vector3(0.0, 0.06, 0.0)
	particles.damping_min = 0.20
	particles.damping_max = 0.45
	particles.scale_amount_min = 0.35
	particles.scale_amount_max = 0.8
	particles.color_ramp = _ramp(Color(0.99, 0.86, 0.68), STEAM_COLOR)
	return particles


# ---------------------------------------------------------------------------
# Общая настройка
# ---------------------------------------------------------------------------

static func _base(amount: int, color: Color, radius: float) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.amount = clampi(amount, 8, 14)
	particles.lifetime = 2.0
	particles.preprocess = 1.5          # эффект уже «работает» в первом кадре
	particles.explosiveness = 0.0
	particles.randomness = 0.6
	particles.local_coords = false
	particles.direction = Vector3.UP
	particles.mesh = _puff_mesh()
	particles.color = Color(1.0, 1.0, 1.0)
	particles.color_ramp = _ramp(color, color)
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = radius
	particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return particles


static func _puff_mesh() -> SphereMesh:
	var mesh := SphereMesh.new()
	mesh.radius = 0.16
	mesh.height = 0.32
	mesh.radial_segments = 6
	mesh.rings = 3
	mesh.material = _puff_material()
	return mesh


static func _puff_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.vertex_color_use_as_albedo = true
	material.albedo_color = Color(1.0, 1.0, 1.0, 0.5)
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	material.disable_receive_shadows = true
	return material


## Плавное появление → угасание. Пушистость важнее физики: дым должен «таять».
static func _ramp(from_color: Color, to_color: Color) -> Gradient:
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0.0, 0.22, 0.65, 1.0])
	gradient.colors = PackedColorArray([
		Color(from_color.r, from_color.g, from_color.b, 0.0),
		Color(from_color.r, from_color.g, from_color.b, 0.80),
		Color(to_color.r, to_color.g, to_color.b, 0.45),
		Color(to_color.r, to_color.g, to_color.b, 0.0),
	])
	return gradient
