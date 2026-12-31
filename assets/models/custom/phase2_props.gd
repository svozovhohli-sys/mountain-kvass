extends RefCounted
class_name Phase2Props
## Low-poly пропы фазы 2. Персонажи: ступни на y = 0, лицом к +Z.
## Колесо: центр в (0, 0, 0), лежит в плоскости XY, ось вращения — Z.

const SKIN := Color(0.91, 0.72, 0.58)
const EYE := Color(0.16, 0.11, 0.09)

static var _material: StandardMaterial3D


static func build_baba_nina() -> Node3D:
	var st := _begin()
	var skirt := Color(0.45, 0.19, 0.22)
	var blouse := Color(0.33, 0.40, 0.52)
	var apron := Color(0.91, 0.85, 0.70)
	var shawl := Color(0.68, 0.33, 0.20)
	var kerchief := Color(0.80, 0.42, 0.24)
	var boot := Color(0.24, 0.16, 0.11)

	# Сапоги: округлые носочки, подошва и голенище.
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.11, 0.055, 0.075),
			Vector3(0.062, 0.060, 0.135), 18, 10, boot)
		_ellipsoid_smooth(st, Vector3(side * 0.11, 0.135, 0.030),
			Vector3(0.054, 0.095, 0.060), 16, 10, boot)
		_ellipsoid_smooth(st, Vector3(side * 0.11, 0.012, 0.075),
			Vector3(0.068, 0.016, 0.145), 16, 8, boot.darkened(0.25))

	# Юбка: гладкое тело вращения, 32 сегмента, с оборкой внизу.
	_lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.335, 0.060), Vector2(0.352, 0.085), Vector2(0.330, 0.150),
		Vector2(0.300, 0.300), Vector2(0.262, 0.500), Vector2(0.222, 0.700),
		Vector2(0.198, 0.860), Vector2(0.186, 0.928),
	], 32, skirt, 0.88, false, true)

	# Лиф: гладкий, чуть сужается к плечам.
	_lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.190, 0.895), Vector2(0.198, 0.960), Vector2(0.196, 1.080),
		Vector2(0.184, 1.200), Vector2(0.168, 1.300),
	], 24, blouse, 0.82, false, true)

	# Фартук: изогнутая панель по юбке, карман и пояс-валик с бантом.
	_apron_panel(st, 0.20, 0.895, 0.322, 0.284, 0.194, 0.171,
		0.56, 10, 14, apron, 0.018)
	_ellipsoid_smooth(st, Vector3(0.015, 0.585, 0.240),
		Vector3(0.064, 0.072, 0.020), 14, 8, apron.darkened(0.06))
	_torus_smooth(st, Vector3(0.0, 0.925, 0.0), 0.198, 0.174, 0.030, 28, 10, apron)
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.075, 0.905, -0.188),
			Vector3(0.070, 0.045, 0.026), 12, 8, apron, Basis(Vector3.UP, side * 0.35))
	_ellipsoid_smooth(st, Vector3(0.0, 0.925, -0.180),
		Vector3(0.032, 0.034, 0.030), 12, 8, apron.darkened(0.05))

	# Платок-шаль на плечах: гладкая накидка, воротник-валик и бахрома.
	_lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.226, 1.035), Vector2(0.240, 1.110), Vector2(0.238, 1.200),
		Vector2(0.216, 1.270), Vector2(0.155, 1.318), Vector2(0.118, 1.340),
		Vector2(0.108, 1.358),
	], 28, shawl, 0.82, false, false)
	_torus_smooth(st, Vector3(0.0, 1.338, 0.004), 0.120, 0.104, 0.030, 24, 10, shawl)
	for i in 14:
		var a := TAU * float(i) / 14.0
		_ellipsoid_smooth(st, Vector3(sin(a) * 0.228, 1.045, cos(a) * 0.228 * 0.82),
			Vector3(0.017, 0.032, 0.017), 8, 6, shawl.darkened(0.08))

	# Рукава-трубы с изгибом в локте, плечевые шарики, кисти с пальцем и манжеты.
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.222, 1.225, 0.005),
			Vector3(0.075, 0.074, 0.070), 14, 9, blouse)
		_tube_smooth(st, [
			Vector3(side * 0.215, 1.235, 0.0),
			Vector3(side * 0.255, 1.150, 0.012),
			Vector3(side * 0.280, 1.020, 0.035),
			Vector3(side * 0.292, 0.920, 0.055),
			Vector3(side * 0.300, 0.850, 0.068),
		], [0.078, 0.074, 0.066, 0.058, 0.052], 14, blouse)
		_ellipsoid_smooth(st, Vector3(side * 0.305, 0.790, 0.074),
			Vector3(0.052, 0.070, 0.048), 14, 9, SKIN)
		_ellipsoid_smooth(st, Vector3(side * 0.262, 0.805, 0.085),
			Vector3(0.024, 0.036, 0.024), 10, 7, SKIN)
		_ellipsoid_smooth(st, Vector3(side * 0.300, 0.858, 0.068),
			Vector3(0.056, 0.020, 0.052), 12, 6, blouse.darkened(0.10))

	# Шея и голова со спокойным лицом.
	_ellipsoid_smooth(st, Vector3(0.0, 1.335, 0.008), Vector3(0.058, 0.075, 0.058), 16, 10, SKIN.darkened(0.05))
	_ellipsoid_smooth(st, Vector3(0.0, 1.452, 0.005), Vector3(0.124, 0.142, 0.124), 22, 14, SKIN)
	_ellipsoid_smooth(st, Vector3(0.0, 1.435, 0.118), Vector3(0.021, 0.031, 0.026), 12, 8, SKIN.darkened(0.06))
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.048, 1.474, 0.115),
			Vector3(0.015, 0.012, 0.009), 12, 8, EYE)
		_ellipsoid_smooth(st, Vector3(side * 0.049, 1.501, 0.110),
			Vector3(0.024, 0.006, 0.007), 10, 6, kerchief.darkened(0.55), Basis(Vector3.FORWARD, side * 0.12))
	_ellipsoid_smooth(st, Vector3(0.0, 1.396, 0.119),
		Vector3(0.023, 0.006, 0.008), 10, 6, SKIN.darkened(0.32))

	# Платок на голове: гладкий колпак, узел под подбородком и два хвоста сзади.
	_ellipsoid_smooth(st, Vector3(0.0, 1.492, -0.030),
		Vector3(0.145, 0.143, 0.132), 22, 14, kerchief)
	_ellipsoid_smooth(st, Vector3(0.0, 1.302, 0.156),
		Vector3(0.047, 0.040, 0.040), 14, 9, kerchief)
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.040, 1.300, 0.150),
			Vector3(0.040, 0.028, 0.024), 12, 8, kerchief.darkened(0.05),
			Basis(Vector3.FORWARD, side * 0.25))
	_ellipsoid_smooth(st, Vector3(0.0, 1.230, -0.175),
		Vector3(0.095, 0.150, 0.040), 14, 9, kerchief.darkened(0.05),
		Basis(Vector3.RIGHT, 0.12))
	_ellipsoid_smooth(st, Vector3(0.060, 1.170, -0.170),
		Vector3(0.050, 0.100, 0.030), 12, 8, kerchief.darkened(0.08),
		Basis(Vector3.RIGHT, 0.18))
	return _finish(st, "BabaNina")


static func build_master_ignat() -> Node3D:
	var st := _begin()
	var shirt := Color(0.64, 0.56, 0.42)
	var pants := Color(0.22, 0.24, 0.30)
	var leather := Color(0.46, 0.27, 0.13)
	var hair := Color(0.36, 0.22, 0.12)
	var cap := Color(0.23, 0.29, 0.27)
	var boot := Color(0.16, 0.11, 0.08)

	# Ботинки: подошва, округлый носок и гладкое голенище; штанины с напуском.
	for side: float in [-1.0, 1.0]:
		var leg_x := side * 0.130
		_ellipsoid_smooth(st, Vector3(leg_x, 0.018, 0.065),
			Vector3(0.070, 0.018, 0.155), 18, 8, boot.darkened(0.25))
		_ellipsoid_smooth(st, Vector3(leg_x, 0.085, 0.060),
			Vector3(0.065, 0.075, 0.155), 20, 10, boot)
		_lathe_smooth(st, Vector3(leg_x, 0.0, 0.0), [
			Vector2(0.060, 0.110), Vector2(0.064, 0.160), Vector2(0.068, 0.240),
			Vector2(0.073, 0.300), Vector2(0.078, 0.320),
		], 18, boot, 1.0, false, true)
		_lathe_smooth(st, Vector3(leg_x, 0.0, 0.0), [
			Vector2(0.078, 0.290), Vector2(0.089, 0.330), Vector2(0.085, 0.410),
			Vector2(0.092, 0.550), Vector2(0.090, 0.690), Vector2(0.098, 0.830),
			Vector2(0.110, 0.930),
		], 20, pants, 1.0, false, false)

	# Таз и плотная рубаха с широкими плечами (слегка плоская спереди-сзади).
	_ellipsoid_smooth(st, Vector3(0.0, 0.930, 0.0), Vector3(0.215, 0.125, 0.160), 22, 11, pants)
	_ellipsoid_smooth(st, Vector3(0.0, 0.820, 0.0), Vector3(0.135, 0.120, 0.115), 18, 10, pants)
	_lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.205, 0.940), Vector2(0.215, 1.000), Vector2(0.225, 1.140),
		Vector2(0.238, 1.270), Vector2(0.244, 1.360), Vector2(0.216, 1.435),
		Vector2(0.150, 1.490), Vector2(0.085, 1.510),
	], 28, shirt, 0.74, false, true)
	# Воротник-стойка и уголки воротника.
	_lathe_smooth(st, Vector3(0.0, 1.460, 0.002), [
		Vector2(0.106, 0.0), Vector2(0.124, 0.020), Vector2(0.118, 0.044),
		Vector2(0.098, 0.052),
	], 24, shirt.darkened(0.08), 0.86, false, false)
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.052, 1.500, 0.082),
			Vector3(0.044, 0.020, 0.018), 14, 7, shirt.lightened(0.05),
			Basis(Vector3(0.0, 0.0, 1.0), side * 0.35))

	# Кожаный фартук: подол, нагрудник, карман с заклёпками, пояс-завязка и бант.
	_apron_panel(st, 0.520, 1.030, 0.340, 0.155, 0.310, 0.180, 0.62, 10, 14, leather, 0.012)
	_apron_panel(st, 1.020, 1.340, 0.300, 0.182, 0.270, 0.168, 0.48, 6, 10, leather, 0.014)
	_apron_panel(st, 0.690, 0.850, 0.334, 0.158, 0.330, 0.162, 0.26, 4, 8,
		leather.darkened(0.10), 0.030)
	for y: float in [0.705, 0.835]:
		for side: float in [-1.0, 1.0]:
			var ang := side * 0.24
			_ellipsoid_smooth(st, Vector3(sin(ang) * 0.361, y, cos(ang) * 0.190),
				Vector3(0.011, 0.011, 0.007), 12, 6, Color(0.80, 0.62, 0.28))
	_torus_smooth(st, Vector3(0.0, 1.030, 0.0), 0.244, 0.193, 0.018, 28, 8, leather.darkened(0.15))
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.065, 1.025, -0.192),
			Vector3(0.065, 0.032, 0.020), 14, 8, leather.darkened(0.10))
	_ellipsoid_smooth(st, Vector3(0.0, 1.030, -0.200), Vector3(0.028, 0.032, 0.024), 12, 7,
		leather.darkened(0.05), Basis.IDENTITY)
	# Лямки фартука через плечи к спинке.
	for side: float in [-1.0, 1.0]:
		_tube_smooth(st, [
			Vector3(side * 0.118, 1.300, 0.197),
			Vector3(side * 0.135, 1.380, 0.157),
			Vector3(side * 0.142, 1.450, 0.095),
			Vector3(side * 0.145, 1.505, 0.020),
			Vector3(side * 0.142, 1.475, -0.070),
			Vector3(side * 0.128, 1.360, -0.132),
			Vector3(side * 0.118, 1.300, -0.150),
			Vector3(side * 0.105, 1.045, -0.170),
		], [0.021, 0.021, 0.021, 0.021, 0.021, 0.020, 0.020, 0.019], 12,
			leather.darkened(0.12))
		_ellipsoid_smooth(st, Vector3(side * 0.118, 1.315, 0.212),
			Vector3(0.024, 0.028, 0.012), 12, 7, Color(0.80, 0.62, 0.28))

	# Руки: рубаха с закатанным рукавом, гладкое предплечье, кисть с пальцами.
	for side: float in [-1.0, 1.0]:
		var shoulder := Vector3(side * 0.250, 1.395, 0.0)
		var elbow := Vector3(side * 0.325, 1.135, 0.015)
		var wrist := Vector3(side * 0.350, 0.885, 0.070)
		var arm_dir := (wrist - elbow).normalized()
		_ellipsoid_smooth(st, shoulder, Vector3(0.086, 0.080, 0.082), 18, 10, shirt)
		_tube_smooth(st, [
			shoulder,
			shoulder.lerp(elbow, 0.45) + Vector3(side * 0.018, 0.0, 0.006),
			elbow,
		], [0.080, 0.078, 0.070], 16, shirt)
		_ellipsoid_smooth(st, elbow + arm_dir * 0.035, Vector3(0.074, 0.050, 0.074),
			18, 8, shirt.darkened(0.08), Basis(Quaternion(Vector3.UP, arm_dir)))
		_tube_smooth(st, [
			elbow,
			elbow.lerp(wrist, 0.45) + Vector3(side * 0.004, 0.0, 0.012),
			elbow.lerp(wrist, 0.80),
			wrist,
		], [0.064, 0.066, 0.056, 0.046], 16, SKIN)
		_ellipsoid_smooth(st, wrist + Vector3(0.0, -0.052, 0.012),
			Vector3(0.046, 0.062, 0.045), 16, 9, SKIN)
		for fi in 4:
			_ellipsoid_smooth(st,
				Vector3(wrist.x - 0.0255 + 0.017 * float(fi), wrist.y - 0.100, wrist.z + 0.014),
				Vector3(0.013, 0.034, 0.013), 12, 8, SKIN)
		_ellipsoid_smooth(st, wrist + Vector3(-side * 0.036, -0.035, 0.032),
			Vector3(0.018, 0.034, 0.018), 12, 8, SKIN,
			Basis(Vector3.FORWARD, side * 0.30))

	# Шея, голова, уши, нос, глаза, брови.
	_ellipsoid_smooth(st, Vector3(0.0, 1.475, 0.005), Vector3(0.060, 0.075, 0.060), 18, 10,
		SKIN.darkened(0.04))
	_ellipsoid_smooth(st, Vector3(0.0, 1.595, 0.005), Vector3(0.123, 0.140, 0.122), 24, 14, SKIN)
	_ellipsoid_smooth(st, Vector3(0.0, 1.588, 0.128), Vector3(0.031, 0.040, 0.036), 16, 9, SKIN)
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.124, 1.602, 0.002),
			Vector3(0.022, 0.040, 0.028), 14, 8, SKIN)
		_ellipsoid_smooth(st, Vector3(side * 0.048, 1.633, 0.111),
			Vector3(0.014, 0.013, 0.010), 14, 8, EYE)
		_ellipsoid_smooth(st, Vector3(side * 0.050, 1.661, 0.106),
			Vector3(0.036, 0.012, 0.014), 14, 7, hair.darkened(0.15),
			Basis(Vector3.FORWARD, side * 0.12))
		# Короткие бакенбарды у висков, уши остаются открытыми.
		_ellipsoid_smooth(st, Vector3(side * 0.112, 1.575, 0.020),
			Vector3(0.019, 0.052, 0.024), 14, 8, hair)
	# Волосы на затылке, усы и аккуратная бородка.
	_ellipsoid_smooth(st, Vector3(0.0, 1.585, -0.055), Vector3(0.116, 0.120, 0.090), 22, 12, hair)
	_ellipsoid_smooth(st, Vector3(0.0, 1.556, 0.140), Vector3(0.024, 0.020, 0.022), 12, 7, hair)
	for side: float in [-1.0, 1.0]:
		_tube_smooth(st, [
			Vector3(side * 0.012, 1.557, 0.138), Vector3(side * 0.042, 1.547, 0.142),
			Vector3(side * 0.078, 1.541, 0.132), Vector3(side * 0.110, 1.553, 0.112),
		], [0.018, 0.018, 0.017, 0.015], 12, hair)
	_ellipsoid_smooth(st, Vector3(0.0, 1.502, 0.082), Vector3(0.060, 0.056, 0.042), 18, 10, hair)
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.062, 1.535, 0.070),
			Vector3(0.040, 0.065, 0.040), 16, 9, hair)

	# Кепка по диаметру головы: околыш садится на лоб, тулья плавно расширяется,
	# козырёк только спереди, сверху пуговка.
	_lathe_smooth(st, Vector3(0.0, 1.664, -0.004), [
		Vector2(0.104, 0.0), Vector2(0.114, 0.016), Vector2(0.120, 0.038),
		Vector2(0.116, 0.052),
	], 28, cap.darkened(0.18), 1.0, false, false)
	_lathe_smooth(st, Vector3(0.0, 1.710, -0.007), [
		Vector2(0.116, 0.0), Vector2(0.132, 0.014), Vector2(0.140, 0.034),
		Vector2(0.132, 0.056), Vector2(0.090, 0.068), Vector2(0.0, 0.074),
	], 28, cap, 1.0, false, false)
	_ellipsoid_smooth(st, Vector3(0.0, 1.668, 0.158), Vector3(0.106, 0.012, 0.066), 22, 6,
		cap.darkened(0.30))
	_ellipsoid_smooth(st, Vector3(0.0, 1.780, -0.007), Vector3(0.016, 0.010, 0.016), 12, 6,
		cap.darkened(0.25))
	return _finish(st, "MasterIgnat")


## Купец Аркадий Лыков (Акт III): городское пальто, котелок, трость и
## самодовольная ухмылка. Ступни на y = 0, лицом к +Z.
static func build_merchant_lykov() -> Node3D:
	var st := _begin()
	var coat := Color(0.36, 0.30, 0.22)
	var coat_dark := Color(0.24, 0.20, 0.15)
	var trousers := Color(0.20, 0.21, 0.26)
	var boots := Color(0.14, 0.10, 0.08)
	var hat := Color(0.16, 0.15, 0.15)
	var scarf := Color(0.56, 0.20, 0.18)
	var hair := Color(0.26, 0.17, 0.11)
	var skin := Color(0.74, 0.52, 0.38)
	var brass := Color(0.72, 0.56, 0.24)
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.11, 0.055, 0.06),
			Vector3(0.066, 0.060, 0.135), 12, 6, boots)
		_ellipsoid_smooth(st, Vector3(side * 0.11, 0.47, 0.0),
			Vector3(0.082, 0.40, 0.090), 12, 6, trousers)
	# Пальто до колен, с талией и воротником.
	_lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.235, 0.42), Vector2(0.252, 0.62), Vector2(0.238, 0.86),
		Vector2(0.244, 1.08), Vector2(0.252, 1.30), Vector2(0.222, 1.41),
		Vector2(0.150, 1.48), Vector2(0.090, 1.50),
	], 22, coat, 0.86, false, true)
	# Борт: планка по центру в три пояса, лацканы и пуговицы по центру.
	_apron_panel(st, 0.44, 0.64, 0.237, 0.204, 0.251, 0.216, 0.10, 3, 2, coat_dark, 0.009)
	_apron_panel(st, 0.62, 0.88, 0.250, 0.215, 0.240, 0.206, 0.10, 3, 2, coat_dark, 0.009)
	_apron_panel(st, 0.86, 1.32, 0.240, 0.206, 0.250, 0.215, 0.10, 4, 2, coat_dark, 0.009)
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.0485, 1.33, 0.184),
			Vector3(0.026, 0.112, 0.012), 10, 6, coat_dark,
			Basis(Vector3.RIGHT, -0.255) * Basis(Vector3.BACK, -side * 0.236))
	for i in 4:
		var by := [1.20, 1.05, 0.90, 0.75][i] as float
		var bz := [0.224, 0.220, 0.218, 0.223][i] as float
		_ellipsoid_smooth(st, Vector3(0.0, by, bz),
			Vector3(0.017, 0.017, 0.010), 6, 3, brass)
	# Шарф, шея, голова.
	_torus_smooth(st, Vector3(0.0, 1.485, 0.0), 0.108, 0.094, 0.032, 20, 6, scarf)
	_ellipsoid_smooth(st, Vector3(0.0, 1.52, 0.01), Vector3(0.055, 0.07, 0.055), 14, 8, skin.darkened(0.06))
	_ellipsoid_smooth(st, Vector3(0.0, 1.645, 0.01), Vector3(0.116, 0.134, 0.116), 18, 10, skin)
	_ellipsoid_smooth(st, Vector3(0.0, 1.665, -0.03), Vector3(0.122, 0.10, 0.116), 16, 7, hair)
	_ellipsoid_smooth(st, Vector3(0.0, 1.635, 0.117), Vector3(0.024, 0.034, 0.028), 8, 5, skin.darkened(0.04))
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.114, 1.648, 0.008),
			Vector3(0.022, 0.038, 0.026), 8, 4, skin)
		_ellipsoid_smooth(st, Vector3(side * 0.046, 1.665, 0.108), Vector3(0.014, 0.011, 0.009), 6, 3, EYE)
		_ellipsoid_smooth(st, Vector3(side * 0.047, 1.695, 0.104), Vector3(0.024, 0.007, 0.008), 8, 4,
			hair, Basis(Vector3.FORWARD, side * 0.22))
		# Пышные купеческие усы «крыльями» под носом.
		_ellipsoid_smooth(st, Vector3(side * 0.040, 1.610, 0.112), Vector3(0.044, 0.015, 0.016), 10, 5,
			hair, Basis(Vector3.BACK, -side * 0.28))
	# Самодовольная ухмылка.
	_ellipsoid_smooth(st, Vector3(0.0, 1.585, 0.112), Vector3(0.034, 0.009, 0.012), 8, 4,
		skin.darkened(0.42), Basis(Vector3.FORWARD, -0.12))
	# Котелок: поля и тулья.
	_lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.205, 1.735), Vector2(0.205, 1.752), Vector2(0.130, 1.762),
	], 20, hat, 1.0, true, false)
	_lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.130, 1.762), Vector2(0.132, 1.82), Vector2(0.118, 1.856),
		Vector2(0.070, 1.875), Vector2(0.0, 1.880),
	], 20, hat, 1.0, false, true)
	_torus_smooth(st, Vector3(0.0, 1.775, 0.0), 0.132, 0.132, 0.012, 20, 5, coat_dark)
	# Рукава: плечевой шарик, плавная труба, манжета; кисти с пальцами.
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.203, 1.362, 0.0),
			Vector3(0.075, 0.069, 0.072), 12, 7, coat)
		var wrist_y := 0.945 if side > 0.0 else 0.895
		var wrist_z := 0.078 if side > 0.0 else 0.085
		_tube_smooth(st, [
			Vector3(side * 0.206, 1.355, 0.0),
			Vector3(side * 0.250, 1.12, 0.025),
			Vector3(side * 0.276, wrist_y, wrist_z),
		], [0.070, 0.062, 0.052], 12, coat)
		_ellipsoid_smooth(st, Vector3(side * 0.278, wrist_y, wrist_z),
			Vector3(0.054, 0.021, 0.052), 12, 6, coat_dark)
	# Правая кисть с пальцами.
	_ellipsoid_smooth(st, Vector3(0.280, 0.888, 0.100), Vector3(0.042, 0.054, 0.042), 10, 6, skin)
	for fi in 4:
		_ellipsoid_smooth(st, Vector3(0.250 + 0.020 * float(fi), 0.838, 0.108),
			Vector3(0.013, 0.028, 0.014), 8, 5, skin)
	_ellipsoid_smooth(st, Vector3(0.246, 0.896, 0.118),
		Vector3(0.015, 0.028, 0.016), 8, 5, skin)
	# Левая кисть на трости: набалдашник над кулаком, древко сквозь ладонь.
	_ellipsoid_smooth(st, Vector3(-0.284, 0.822, 0.130), Vector3(0.042, 0.054, 0.042), 10, 6, skin)
	_ellipsoid_smooth(st, Vector3(-0.291, 0.866, 0.143), Vector3(0.031, 0.032, 0.031), 10, 6, brass)
	_tube_smooth(st, [
		Vector3(-0.291, 0.864, 0.143),
		Vector3(-0.290, 0.822, 0.143),
		Vector3(-0.287, 0.48, 0.180),
		Vector3(-0.285, 0.006, 0.232),
	], [0.016, 0.016, 0.018, 0.020], 10, coat_dark)
	for fi in 4:
		_ellipsoid_smooth(st, Vector3(-0.290, 0.792 + 0.019 * float(fi), 0.163),
			Vector3(0.030, 0.010, 0.013), 8, 5, skin)
	_ellipsoid_smooth(st, Vector3(-0.254, 0.834, 0.142),
		Vector3(0.015, 0.028, 0.016), 8, 5, skin)
	return _finish(st, "MerchantLykov")


## Кредитор (Акт V): человек в городском пальто и шляпе, с гроссбухом. y = 0, +Z.
static func build_creditor() -> Node3D:
	var st := _begin()
	var coat := Color(0.18, 0.20, 0.26)
	var coat_dark := Color(0.12, 0.13, 0.17)
	var trousers := Color(0.18, 0.19, 0.22)
	var boots := Color(0.10, 0.09, 0.09)
	var hat := Color(0.14, 0.13, 0.13)
	var hair := Color(0.32, 0.31, 0.30)
	var skin := Color(0.70, 0.52, 0.41)
	var leather := Color(0.33, 0.20, 0.12)
	var paper := Color(0.52, 0.45, 0.33)
	var brass := Color(0.70, 0.54, 0.24)
	var ribbon := Color(0.52, 0.14, 0.12)
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.11, 0.055, 0.06),
			Vector3(0.066, 0.060, 0.135), 12, 6, boots)
		_ellipsoid_smooth(st, Vector3(side * 0.11, 0.47, 0.0),
			Vector3(0.082, 0.40, 0.090), 12, 6, trousers)
	_lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.240, 0.38), Vector2(0.258, 0.64), Vector2(0.242, 0.90),
		Vector2(0.250, 1.10), Vector2(0.258, 1.32), Vector2(0.225, 1.43),
		Vector2(0.152, 1.50), Vector2(0.092, 1.52),
	], 22, coat, 0.86, false, true)
	# Борт: планка по центру в три пояса и пуговицы по центру.
	_apron_panel(st, 0.40, 0.66, 0.240, 0.206, 0.257, 0.221, 0.10, 3, 2, coat_dark, 0.009)
	_apron_panel(st, 0.64, 0.92, 0.256, 0.220, 0.242, 0.208, 0.10, 3, 2, coat_dark, 0.009)
	_apron_panel(st, 0.90, 1.34, 0.242, 0.208, 0.256, 0.220, 0.10, 4, 2, coat_dark, 0.009)
	for i in 4:
		var by := [1.24, 1.09, 0.94, 0.79][i] as float
		var bz := [0.229, 0.221, 0.216, 0.221][i] as float
		_ellipsoid_smooth(st, Vector3(0.0, by, bz),
			Vector3(0.016, 0.016, 0.010), 6, 3, brass)
	# Поднятый воротник-стойка с валиком по кромке.
	_lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.140, 1.40), Vector2(0.131, 1.47), Vector2(0.127, 1.54),
		Vector2(0.123, 1.565),
	], 20, coat_dark, 0.88, false, false)
	_torus_smooth(st, Vector3(0.0, 1.565, 0.0), 0.123, 0.108, 0.016, 18, 5, coat_dark)
	# Шея, голова, хмурое лицо.
	_ellipsoid_smooth(st, Vector3(0.0, 1.545, 0.01), Vector3(0.055, 0.07, 0.055), 14, 8, skin.darkened(0.06))
	_ellipsoid_smooth(st, Vector3(0.0, 1.67, 0.01), Vector3(0.116, 0.134, 0.116), 18, 10, skin)
	_ellipsoid_smooth(st, Vector3(0.0, 1.70, -0.03), Vector3(0.120, 0.085, 0.114), 16, 7, hair)
	_ellipsoid_smooth(st, Vector3(0.0, 1.66, 0.117), Vector3(0.025, 0.036, 0.030), 8, 5, skin.darkened(0.04))
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.114, 1.673, 0.008),
			Vector3(0.022, 0.038, 0.026), 8, 4, skin)
		_ellipsoid_smooth(st, Vector3(side * 0.046, 1.69, 0.108), Vector3(0.014, 0.011, 0.009), 6, 3, EYE)
		# Нахмуренные брови: внутренние концы ниже.
		_ellipsoid_smooth(st, Vector3(side * 0.048, 1.722, 0.104), Vector3(0.026, 0.007, 0.009), 8, 4,
			hair.darkened(0.25), Basis(Vector3.BACK, side * 0.26))
	# Угрюмый рот.
	_ellipsoid_smooth(st, Vector3(0.0, 1.613, 0.112), Vector3(0.032, 0.007, 0.010), 8, 4,
		skin.darkened(0.45), Basis(Vector3.FORWARD, 0.14))
	# Шляпа с полями и тульей.
	_lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.225, 1.765), Vector2(0.225, 1.785), Vector2(0.125, 1.80),
	], 20, hat, 1.0, true, false)
	_lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.125, 1.80), Vector2(0.122, 1.845), Vector2(0.108, 1.885),
		Vector2(0.070, 1.905), Vector2(0.0, 1.91),
	], 20, hat, 1.0, false, true)
	_torus_smooth(st, Vector3(0.0, 1.815, 0.0), 0.126, 0.126, 0.012, 20, 5, coat_dark)
	# Гроссбух у левого бока: крышки, книжный блок, корешок, застёжка, закладка.
	var bk_pos := Vector3(0.160, 1.075, 0.235)
	var bk_basis := Basis(Vector3.UP, -0.20) * Basis(Vector3.BACK, -0.06)
	_box(st, bk_pos, Vector3(0.196, 0.266, 0.042), paper, bk_basis)
	_box(st, bk_pos + bk_basis * Vector3(0.0, 0.0, 0.028), Vector3(0.218, 0.290, 0.014), leather, bk_basis)
	_box(st, bk_pos + bk_basis * Vector3(0.0, 0.0, -0.028), Vector3(0.218, 0.290, 0.014), leather, bk_basis)
	_box(st, bk_pos + bk_basis * Vector3(-0.104, 0.0, 0.0), Vector3(0.020, 0.292, 0.070), leather, bk_basis)
	_box(st, bk_pos + bk_basis * Vector3(0.085, 0.095, 0.040), Vector3(0.050, 0.038, 0.012), brass, bk_basis)
	_box(st, bk_pos + bk_basis * Vector3(0.030, -0.172, 0.036), Vector3(0.022, 0.085, 0.008), ribbon, bk_basis)
	# Левая рука держит книгу за правый край, правая опущена.
	_ellipsoid_smooth(st, Vector3(0.205, 1.37, 0.0), Vector3(0.075, 0.069, 0.072), 12, 7, coat)
	_tube_smooth(st, [
		Vector3(0.208, 1.355, 0.0),
		Vector3(0.280, 1.145, 0.055),
	], [0.070, 0.060], 12, coat)
	_ellipsoid_smooth(st, Vector3(0.283, 1.140, 0.060), Vector3(0.062, 0.062, 0.062), 12, 7, coat)
	_tube_smooth(st, [
		Vector3(0.280, 1.140, 0.060),
		Vector3(0.246, 1.063, 0.230),
	], [0.060, 0.050], 12, coat)
	_ellipsoid_smooth(st, Vector3(0.246, 1.063, 0.236), Vector3(0.054, 0.021, 0.052), 12, 6, coat_dark)
	_ellipsoid_smooth(st, bk_pos + bk_basis * Vector3(0.078, -0.040, 0.050),
		Vector3(0.030, 0.050, 0.024), 10, 6, skin, bk_basis)
	for fi in 4:
		_ellipsoid_smooth(st, bk_pos + bk_basis * Vector3(0.028, -0.075 + 0.023 * float(fi), 0.048),
			Vector3(0.034, 0.011, 0.013), 8, 5, skin, bk_basis)
	_ellipsoid_smooth(st, bk_pos + bk_basis * Vector3(0.118, -0.035, 0.016),
		Vector3(0.016, 0.030, 0.020), 8, 5, skin, bk_basis)
	_ellipsoid_smooth(st, Vector3(-0.205, 1.37, 0.0), Vector3(0.075, 0.069, 0.072), 12, 7, coat)
	_tube_smooth(st, [
		Vector3(-0.208, 1.355, 0.0),
		Vector3(-0.255, 1.13, 0.025),
		Vector3(-0.280, 0.94, 0.075),
	], [0.070, 0.062, 0.053], 12, coat)
	_ellipsoid_smooth(st, Vector3(-0.282, 0.935, 0.078), Vector3(0.054, 0.021, 0.052), 12, 6, coat_dark)
	_ellipsoid_smooth(st, Vector3(-0.284, 0.878, 0.098), Vector3(0.042, 0.054, 0.042), 10, 6, skin)
	for fi in 4:
		_ellipsoid_smooth(st, Vector3(-0.314 + 0.020 * float(fi), 0.828, 0.106),
			Vector3(0.013, 0.028, 0.014), 8, 5, skin)
	_ellipsoid_smooth(st, Vector3(-0.250, 0.888, 0.114),
		Vector3(0.015, 0.028, 0.016), 8, 5, skin)
	return _finish(st, "Creditor")


## Горожанин (жители города): пальто/кафтан, шапка, optional фартук. y = 0, +Z.
static func build_citizen(coat: Color, hat: Color, apron: Color = Color(0, 0, 0)) -> Node3D:
	var st := _begin()
	var trousers := Color(0.22, 0.23, 0.28)
	var boots := Color(0.20, 0.14, 0.10)
	var vest := Color(0.40, 0.33, 0.23)
	var hair := Color(0.26, 0.17, 0.11)
	var skin := Color(0.74, 0.52, 0.38)
	var band := Color(0.26, 0.20, 0.14)
	var brass := Color(0.72, 0.56, 0.28)
	var apron_col := apron.darkened(0.48)
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.105, 0.055, 0.06),
			Vector3(0.064, 0.058, 0.13), 12, 6, boots)
		_ellipsoid_smooth(st, Vector3(side * 0.105, 0.44, 0.0),
			Vector3(0.080, 0.38, 0.088), 12, 6, trousers)
	_lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.220, 0.50), Vector2(0.238, 0.70), Vector2(0.226, 0.92),
		Vector2(0.236, 1.12), Vector2(0.232, 1.32), Vector2(0.200, 1.42),
		Vector2(0.140, 1.48), Vector2(0.088, 1.50),
	], 22, coat, 0.86, false, true)
	# Жилет/манишка по форме груди: сужение к низу, пуговицы по центру.
	_apron_panel(st, 0.92, 1.00, 0.226, 0.194, 0.229, 0.197, 0.20, 1, 4, vest, 0.010)
	_apron_panel(st, 0.98, 1.14, 0.229, 0.197, 0.236, 0.203, 0.31, 2, 6, vest, 0.010)
	_apron_panel(st, 1.12, 1.34, 0.236, 0.203, 0.230, 0.198, 0.31, 3, 6, vest, 0.010)
	_apron_panel(st, 1.32, 1.42, 0.232, 0.200, 0.200, 0.172, 0.31, 2, 6, vest, 0.010)
	var has_apron := apron != Color(0, 0, 0)
	var btn_y: Array = [1.21, 1.30] if has_apron else [1.04, 1.13, 1.22, 1.31]
	var btn_z: Array = [0.215, 0.213] if has_apron else [0.213, 0.217, 0.215, 0.212]
	for i in btn_y.size():
		_ellipsoid_smooth(st, Vector3(0.0, float(btn_y[i]), float(btn_z[i])),
			Vector3(0.013, 0.013, 0.009), 6, 3, brass)
	if has_apron:
		# Фартук по форме пальто: подол, грудинка, пояс и лямки через плечи.
		_apron_panel(st, 0.56, 0.74, 0.222, 0.191, 0.236, 0.203, 0.55, 2, 8, apron_col, 0.012)
		_apron_panel(st, 0.72, 0.90, 0.236, 0.203, 0.228, 0.196, 0.55, 2, 8, apron_col, 0.012)
		_apron_panel(st, 0.88, 1.02, 0.228, 0.196, 0.230, 0.198, 0.45, 2, 8, apron_col, 0.012)
		_apron_panel(st, 1.00, 1.16, 0.230, 0.198, 0.234, 0.201, 0.27, 2, 6, apron_col, 0.012)
		_torus_smooth(st, Vector3(0.0, 1.02, 0.0), 0.234, 0.202, 0.016, 20, 5, apron_col.darkened(0.25))
		for side: float in [-1.0, 1.0]:
			_tube_smooth(st, [
				Vector3(side * 0.068, 1.17, 0.203), Vector3(side * 0.088, 1.34, 0.172),
				Vector3(side * 0.098, 1.43, 0.135), Vector3(side * 0.103, 1.483, 0.060),
				Vector3(side * 0.103, 1.498, 0.0), Vector3(side * 0.103, 1.483, -0.060),
				Vector3(side * 0.098, 1.43, -0.135), Vector3(side * 0.088, 1.34, -0.172),
				Vector3(side * 0.075, 1.20, -0.190), Vector3(side * 0.068, 1.03, -0.195),
			], [0.016, 0.016, 0.016, 0.016, 0.016, 0.016, 0.016, 0.016, 0.016, 0.016], 8,
				apron_col.darkened(0.12))
	# Воротник рубахи, шея, голова.
	_torus_smooth(st, Vector3(0.0, 1.50, 0.004), 0.086, 0.076, 0.022, 18, 5, vest.lightened(0.06))
	_ellipsoid_smooth(st, Vector3(0.0, 1.525, 0.01), Vector3(0.055, 0.07, 0.055), 14, 8, skin.darkened(0.06))
	_ellipsoid_smooth(st, Vector3(0.0, 1.645, 0.01), Vector3(0.114, 0.132, 0.114), 18, 10, skin)
	_ellipsoid_smooth(st, Vector3(0.0, 1.66, -0.03), Vector3(0.118, 0.09, 0.112), 16, 7, hair)
	_ellipsoid_smooth(st, Vector3(0.0, 1.635, 0.115), Vector3(0.023, 0.033, 0.028), 8, 5, skin.darkened(0.04))
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.112, 1.648, 0.008),
			Vector3(0.022, 0.038, 0.026), 8, 4, skin)
		_ellipsoid_smooth(st, Vector3(side * 0.045, 1.662, 0.106), Vector3(0.014, 0.011, 0.009), 6, 3, EYE)
		_ellipsoid_smooth(st, Vector3(side * 0.046, 1.692, 0.102), Vector3(0.023, 0.006, 0.008), 8, 4,
			hair.darkened(0.15), Basis(Vector3.FORWARD, side * 0.16))
	_ellipsoid_smooth(st, Vector3(0.0, 1.588, 0.112), Vector3(0.028, 0.007, 0.010), 8, 4,
		skin.darkened(0.42), Basis(Vector3.FORWARD, -0.10))
	# Шапка-колпак с опушкой.
	_lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.128, 1.70), Vector2(0.126, 1.745), Vector2(0.112, 1.80),
		Vector2(0.075, 1.84), Vector2(0.0, 1.855),
	], 20, hat, 1.0, false, true)
	_torus_smooth(st, Vector3(0.0, 1.71, 0.0), 0.126, 0.126, 0.024, 20, 5, band)
	# Рукава: плечевой шарик, цельная труба, манжета, кисть с пальцами.
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.183, 1.36, 0.0),
			Vector3(0.072, 0.068, 0.070), 12, 7, coat)
		_tube_smooth(st, [
			Vector3(side * 0.190, 1.345, 0.0), Vector3(side * 0.235, 1.12, 0.020),
			Vector3(side * 0.252, 0.95, 0.065),
		], [0.068, 0.060, 0.050], 12, coat)
		_ellipsoid_smooth(st, Vector3(side * 0.254, 0.945, 0.068),
			Vector3(0.054, 0.021, 0.052), 12, 6, coat.darkened(0.15))
		_ellipsoid_smooth(st, Vector3(side * 0.256, 0.888, 0.086),
			Vector3(0.042, 0.054, 0.042), 10, 6, skin)
		for fi in 4:
			_ellipsoid_smooth(st, Vector3(side * 0.256 - 0.030 + 0.020 * float(fi), 0.838, 0.094),
				Vector3(0.013, 0.028, 0.014), 8, 5, skin)
		_ellipsoid_smooth(st, Vector3(side * 0.222, 0.898, 0.104),
			Vector3(0.015, 0.028, 0.016), 8, 5, skin)
	return _finish(st, "Citizen")


## Ходячий горожанин: тело как у build_citizen, но ноги — отдельными узлами
## LegL/LegR с осью вращения в бедре (y = 0.82), чтобы CityWalker качал их в
## шаге. Ноги в локальных координатах оси: штанина-эллипсоид и ботинок.
static func build_citizen_walker(coat: Color, hat: Color, apron: Color = Color(0, 0, 0)) -> Node3D:
	var trousers := Color(0.22, 0.23, 0.28)
	var boots := Color(0.20, 0.14, 0.10)
	var vest := Color(0.40, 0.33, 0.23)
	var hair := Color(0.26, 0.17, 0.11)
	var skin := Color(0.74, 0.52, 0.38)
	var band := Color(0.26, 0.20, 0.14)
	var brass := Color(0.72, 0.56, 0.28)
	var apron_col := apron.darkened(0.48)
	var st := _begin()
	# Таз под полой пальто: закрывает просвет, когда ноги расходятся в шаге.
	_ellipsoid_smooth(st, Vector3(0.0, 0.60, 0.0), Vector3(0.19, 0.16, 0.15), 14, 8, trousers)
	_lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.220, 0.50), Vector2(0.238, 0.70), Vector2(0.226, 0.92),
		Vector2(0.236, 1.12), Vector2(0.232, 1.32), Vector2(0.200, 1.42),
		Vector2(0.140, 1.48), Vector2(0.088, 1.50),
	], 22, coat, 0.86, false, true)
	# Жилет/манишка по форме груди: сужение к низу, пуговицы по центру.
	_apron_panel(st, 0.92, 1.00, 0.226, 0.194, 0.229, 0.197, 0.20, 1, 4, vest, 0.010)
	_apron_panel(st, 0.98, 1.14, 0.229, 0.197, 0.236, 0.203, 0.31, 2, 6, vest, 0.010)
	_apron_panel(st, 1.12, 1.34, 0.236, 0.203, 0.230, 0.198, 0.31, 3, 6, vest, 0.010)
	_apron_panel(st, 1.32, 1.42, 0.232, 0.200, 0.200, 0.172, 0.31, 2, 6, vest, 0.010)
	var has_apron := apron != Color(0, 0, 0)
	var btn_y: Array = [1.21, 1.30] if has_apron else [1.04, 1.13, 1.22, 1.31]
	var btn_z: Array = [0.215, 0.213] if has_apron else [0.213, 0.217, 0.215, 0.212]
	for i in btn_y.size():
		_ellipsoid_smooth(st, Vector3(0.0, float(btn_y[i]), float(btn_z[i])),
			Vector3(0.013, 0.013, 0.009), 6, 3, brass)
	if has_apron:
		# Фартук по форме пальто: подол, грудинка, пояс и лямки через плечи.
		_apron_panel(st, 0.56, 0.74, 0.222, 0.191, 0.236, 0.203, 0.55, 2, 8, apron_col, 0.012)
		_apron_panel(st, 0.72, 0.90, 0.236, 0.203, 0.228, 0.196, 0.55, 2, 8, apron_col, 0.012)
		_apron_panel(st, 0.88, 1.02, 0.228, 0.196, 0.230, 0.198, 0.45, 2, 8, apron_col, 0.012)
		_apron_panel(st, 1.00, 1.16, 0.230, 0.198, 0.234, 0.201, 0.27, 2, 6, apron_col, 0.012)
		_torus_smooth(st, Vector3(0.0, 1.02, 0.0), 0.234, 0.202, 0.016, 20, 5, apron_col.darkened(0.25))
		for side: float in [-1.0, 1.0]:
			_tube_smooth(st, [
				Vector3(side * 0.068, 1.17, 0.203), Vector3(side * 0.088, 1.34, 0.172),
				Vector3(side * 0.098, 1.43, 0.135), Vector3(side * 0.103, 1.483, 0.060),
				Vector3(side * 0.103, 1.498, 0.0), Vector3(side * 0.103, 1.483, -0.060),
				Vector3(side * 0.098, 1.43, -0.135), Vector3(side * 0.088, 1.34, -0.172),
				Vector3(side * 0.075, 1.20, -0.190), Vector3(side * 0.068, 1.03, -0.195),
			], [0.016, 0.016, 0.016, 0.016, 0.016, 0.016, 0.016, 0.016, 0.016, 0.016], 8,
				apron_col.darkened(0.12))
	# Воротник рубахи, шея, голова.
	_torus_smooth(st, Vector3(0.0, 1.50, 0.004), 0.086, 0.076, 0.022, 18, 5, vest.lightened(0.06))
	_ellipsoid_smooth(st, Vector3(0.0, 1.525, 0.01), Vector3(0.055, 0.07, 0.055), 14, 8, skin.darkened(0.06))
	_ellipsoid_smooth(st, Vector3(0.0, 1.645, 0.01), Vector3(0.114, 0.132, 0.114), 18, 10, skin)
	_ellipsoid_smooth(st, Vector3(0.0, 1.66, -0.03), Vector3(0.118, 0.09, 0.112), 16, 7, hair)
	_ellipsoid_smooth(st, Vector3(0.0, 1.635, 0.115), Vector3(0.023, 0.033, 0.028), 8, 5, skin.darkened(0.04))
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.112, 1.648, 0.008),
			Vector3(0.022, 0.038, 0.026), 8, 4, skin)
		_ellipsoid_smooth(st, Vector3(side * 0.045, 1.662, 0.106), Vector3(0.014, 0.011, 0.009), 6, 3, EYE)
		_ellipsoid_smooth(st, Vector3(side * 0.046, 1.692, 0.102), Vector3(0.023, 0.006, 0.008), 8, 4,
			hair.darkened(0.15), Basis(Vector3.FORWARD, side * 0.16))
	_ellipsoid_smooth(st, Vector3(0.0, 1.588, 0.112), Vector3(0.028, 0.007, 0.010), 8, 4,
		skin.darkened(0.42), Basis(Vector3.FORWARD, -0.10))
	# Шапка-колпак с опушкой.
	_lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.128, 1.70), Vector2(0.126, 1.745), Vector2(0.112, 1.80),
		Vector2(0.075, 1.84), Vector2(0.0, 1.855),
	], 20, hat, 1.0, false, true)
	_torus_smooth(st, Vector3(0.0, 1.71, 0.0), 0.126, 0.126, 0.024, 20, 5, band)
	# Рукава: плечевой шарик, цельная труба, манжета, кисть с пальцами.
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.183, 1.36, 0.0),
			Vector3(0.072, 0.068, 0.070), 12, 7, coat)
		_tube_smooth(st, [
			Vector3(side * 0.190, 1.345, 0.0), Vector3(side * 0.235, 1.12, 0.020),
			Vector3(side * 0.252, 0.95, 0.065),
		], [0.068, 0.060, 0.050], 12, coat)
		_ellipsoid_smooth(st, Vector3(side * 0.254, 0.945, 0.068),
			Vector3(0.054, 0.021, 0.052), 12, 6, coat.darkened(0.15))
		_ellipsoid_smooth(st, Vector3(side * 0.256, 0.888, 0.086),
			Vector3(0.042, 0.054, 0.042), 10, 6, skin)
		for fi in 4:
			_ellipsoid_smooth(st, Vector3(side * 0.256 - 0.030 + 0.020 * float(fi), 0.838, 0.094),
				Vector3(0.013, 0.028, 0.014), 8, 5, skin)
		_ellipsoid_smooth(st, Vector3(side * 0.222, 0.898, 0.104),
			Vector3(0.015, 0.028, 0.016), 8, 5, skin)
	var root := Node3D.new()
	root.name = "Citizen"
	var body_mesh := MeshInstance3D.new()
	body_mesh.name = "Mesh"
	body_mesh.mesh = st.commit()
	body_mesh.material_override = _get_material()
	root.add_child(body_mesh)
	for side: float in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.name = "LegL" if side < 0.0 else "LegR"
		leg.position = Vector3(side * 0.105, 0.82, 0.0)
		var lst := _begin()
		_ellipsoid_smooth(lst, Vector3(0.0, -0.38, 0.0), Vector3(0.080, 0.40, 0.088), 12, 6, trousers)
		_ellipsoid_smooth(lst, Vector3(0.0, -0.765, 0.06), Vector3(0.064, 0.058, 0.13), 10, 5, boots)
		var leg_mesh := MeshInstance3D.new()
		leg_mesh.name = "Mesh"
		leg_mesh.mesh = lst.commit()
		leg_mesh.material_override = _get_material()
		leg.add_child(leg_mesh)
		root.add_child(leg)
	return root


static func build_water_wheel(radius: float = 1.6) -> Node3D:
	var st := _begin()
	var wood := Color(0.48, 0.31, 0.17)
	var dark := Color(0.31, 0.20, 0.11)
	var paddle := Color(0.55, 0.38, 0.21)
	var half_width := radius * 0.22
	var rim_depth := radius * 0.07

	for side in [-1.0, 1.0]:
		var z: float = side * half_width
		# Обод из 10 сегментов без скрытых торцов.
		for i in 10:
			var points: Array[Vector3] = []
			for k in [i, i + 1]:
				var dir := Vector3(cos(TAU * k / 10.0), sin(TAU * k / 10.0), 0.0)
				points.append(dir * radius * 0.77 + Vector3(0, 0, z - rim_depth * 0.5))
				points.append(dir * radius * 0.90 + Vector3(0, 0, z - rim_depth * 0.5))
				points.append(dir * radius * 0.90 + Vector3(0, 0, z + rim_depth * 0.5))
				points.append(dir * radius * 0.77 + Vector3(0, 0, z + rim_depth * 0.5))
			_hexa(st, points, wood, false, false)
		# Три сквозные перекладины дают шесть спиц.
		for i in 3:
			_box(st, Vector3(0, 0, z), Vector3(radius * 1.58, radius * 0.075, rim_depth * 0.8), dark, Basis(Vector3.BACK, PI * i / 3.0), false)

	for i in 10:
		var basis := Basis(Vector3.BACK, TAU * i / 10.0 + PI / 10.0)
		_box(st, basis * Vector3(radius * 0.87, 0, 0), Vector3(radius * 0.26, radius * 0.055, half_width * 2.5), paddle, basis)

	_prism(st, Vector3(0, 0, -half_width * 1.5), Vector3(0, 0, half_width * 1.5), Vector2.ONE * radius * 0.13, Vector2.ONE * radius * 0.13, 8, dark)

	return _finish(st, "WaterWheel")


static func _get_material() -> StandardMaterial3D:
	if _material == null:
		_material = StandardMaterial3D.new()
		_material.vertex_color_use_as_albedo = true
		_material.vertex_color_is_srgb = true
		_material.roughness = 0.85
	return _material


static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _finish(st: SurfaceTool, node_name: String) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = "Mesh"
	mesh_instance.mesh = st.commit()
	mesh_instance.material_override = _get_material()
	root.add_child(mesh_instance)
	return root


## Треугольник выпуклой детали: нормаль всегда направлена от её центра inside.
static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, inside: Vector3, color: Color) -> void:
	var normal := (b - a).cross(c - a)
	if normal.length_squared() < 1e-12:
		return
	normal = normal.normalized()
	if normal.dot((a + b + c) / 3.0 - inside) < 0.0:
		var swap := b
		b = c
		c = swap
		normal = -normal
	# В Godot лицевая сторона — обход по часовой стрелке.
	for vertex in [a, c, b]:
		st.set_color(color)
		st.set_normal(normal)
		st.add_vertex(vertex)


## Восемь точек: 0-3 — один торец, 4-7 — другой, в том же порядке.
static func _hexa(st: SurfaceTool, p: Array, color: Color, cap_start: bool = true, cap_end: bool = true) -> void:
	var center := Vector3.ZERO
	for point: Vector3 in p:
		center += point / 8.0
	var faces := [[0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]
	if cap_start:
		faces.append([0, 1, 2, 3])
	if cap_end:
		faces.append([4, 5, 6, 7])
	for f: Array in faces:
		_tri(st, p[f[0]], p[f[1]], p[f[2]], center, color)
		_tri(st, p[f[0]], p[f[2]], p[f[3]], center, color)


## Брус; with_ends = false убирает торцы по локальной оси X.
static func _box(st: SurfaceTool, center: Vector3, size: Vector3, color: Color, basis: Basis = Basis.IDENTITY, with_ends: bool = true) -> void:
	var h := size * 0.5
	var points: Array[Vector3] = []
	for x in [-h.x, h.x]:
		for yz in [Vector2(-h.y, -h.z), Vector2(h.y, -h.z), Vector2(h.y, h.z), Vector2(-h.y, h.z)]:
			points.append(center + basis * Vector3(x, yz.x, yz.y))
	_hexa(st, points, color, with_ends, with_ends)


## Усечённая эллиптическая призма между центрами c0 и c1.
static func _prism(st: SurfaceTool, c0: Vector3, c1: Vector3, r0: Vector2, r1: Vector2, sides: int, color: Color, cap_start: bool = true, cap_end: bool = true) -> void:
	var axis := (c1 - c0).normalized()
	var u := axis.cross(Vector3.BACK).normalized() if absf(axis.z) < 0.9 else Vector3.RIGHT
	var v := u.cross(axis).normalized()
	var start: Array[Vector3] = []
	var end: Array[Vector3] = []
	for i in sides:
		var angle := TAU * i / sides + PI / sides
		start.append(c0 + u * cos(angle) * r0.x + v * sin(angle) * r0.y)
		end.append(c1 + u * cos(angle) * r1.x + v * sin(angle) * r1.y)
	var center := (c0 + c1) * 0.5
	for i in sides:
		var j := (i + 1) % sides
		_tri(st, start[i], start[j], end[j], center, color)
		_tri(st, start[i], end[j], end[i], center, color)
	for i in range(1, sides - 1):
		if cap_start:
			_tri(st, start[0], start[i], start[i + 1], center, color)
		if cap_end:
			_tri(st, end[0], end[i], end[i + 1], center, color)


static func _ellipsoid(st: SurfaceTool, center: Vector3, radii: Vector3, segments: int, rings: int, color: Color) -> void:
	var point := func(ring: int, segment: int) -> Vector3:
		var lat := -PI * 0.5 + PI * ring / rings
		var lon := TAU * segment / segments
		return center + Vector3(cos(lat) * cos(lon), sin(lat), cos(lat) * sin(lon)) * radii
	for r in rings:
		for s in segments:
			var a: Vector3 = point.call(r, s)
			var b: Vector3 = point.call(r, s + 1)
			var c: Vector3 = point.call(r + 1, s + 1)
			var d: Vector3 = point.call(r + 1, s)
			# У полюсов по одному треугольнику вместо двух.
			if r > 0:
				_tri(st, a, b, c, center, color)
			if r < rings - 1:
				_tri(st, a, c, d, center, color)


# --- Гладкие поверхности (нормали по вершинам) ---------------------------------

static func _smooth_tri(st: SurfaceTool, a: Vector3, na: Vector3, b: Vector3, nb: Vector3,
		c: Vector3, nc: Vector3, color: Color) -> void:
	var face := (b - a).cross(c - a)
	if face.length_squared() < 1e-12:
		return
	if face.dot(na + nb + nc) > 0.0:
		var tb := b
		b = c
		c = tb
		var tn := nb
		nb = nc
		nc = tn
	for v: Array in [[a, na], [b, nb], [c, nc]]:
		st.set_color(color)
		st.set_normal(v[1] as Vector3)
		st.add_vertex(v[0] as Vector3)


static func _lathe_smooth(st: SurfaceTool, origin: Vector3, profile: Array, segments: int,
		color: Color, z_scale := 1.0, cap_bottom := false, cap_top := false) -> void:
	for i in profile.size() - 1:
		var p: Vector2 = profile[i]
		var q: Vector2 = profile[i + 1]
		var slope := Vector2(q.y - p.y, p.x - q.x).normalized()
		for s in segments:
			var a0 := TAU * float(s) / float(segments)
			var a1 := TAU * float(s + 1) / float(segments)
			var p0 := origin + Vector3(sin(a0) * p.x, p.y, cos(a0) * p.x * z_scale)
			var p1 := origin + Vector3(sin(a1) * p.x, p.y, cos(a1) * p.x * z_scale)
			var q0 := origin + Vector3(sin(a0) * q.x, q.y, cos(a0) * q.x * z_scale)
			var q1 := origin + Vector3(sin(a1) * q.x, q.y, cos(a1) * q.x * z_scale)
			var n_p0 := Vector3(sin(a0) * slope.x, slope.y, cos(a0) * slope.x / z_scale).normalized()
			var n_p1 := Vector3(sin(a1) * slope.x, slope.y, cos(a1) * slope.x / z_scale).normalized()
			var n_q0 := n_p0
			var n_q1 := n_p1
			_smooth_tri(st, p0, n_p0, p1, n_p1, q1, n_q1, color)
			_smooth_tri(st, p0, n_p0, q1, n_q1, q0, n_q0, color)
	if cap_bottom:
		_lathe_cap(st, origin, profile[0], segments, color, z_scale, 1.0)
	if cap_top:
		_lathe_cap(st, origin, profile[profile.size() - 1], segments, color, z_scale, -1.0)


static func _lathe_cap(st: SurfaceTool, origin: Vector3, edge: Vector2, segments: int,
		color: Color, z_scale: float, inside_sign: float) -> void:
	var mid := origin + Vector3(0.0, edge.y, 0.0)
	var inside := mid + Vector3(0.0, 0.05 * inside_sign, 0.0)
	for s in segments:
		var a0 := TAU * float(s) / float(segments)
		var a1 := TAU * float(s + 1) / float(segments)
		var p0 := origin + Vector3(sin(a0) * edge.x, edge.y, cos(a0) * edge.x * z_scale)
		var p1 := origin + Vector3(sin(a1) * edge.x, edge.y, cos(a1) * edge.x * z_scale)
		_tri(st, mid, p0, p1, inside, color)


static func _ellipsoid_smooth(st: SurfaceTool, center: Vector3, radii: Vector3,
		segments: int, rings: int, color: Color, basis: Basis = Basis.IDENTITY) -> void:
	# Мелкие детали (пуговицы, пальцы, глаза, кисти, каблуки) не читают лишние
	# сегменты: срезаем сетку по размеру, как KvassModels.Builder.ball.
	var biggest := maxf(radii.x, maxf(radii.y, radii.z))
	if biggest < 0.03:
		segments = mini(segments, 8)
		rings = mini(rings, 4)
	elif biggest < 0.055:
		segments = mini(segments, 10)
		rings = mini(rings, 6)
	elif biggest < 0.09:
		segments = mini(segments, 14)
		rings = mini(rings, 8)
	for r in rings:
		var lat0 := -PI * 0.5 + PI * float(r) / float(rings)
		var lat1 := -PI * 0.5 + PI * float(r + 1) / float(rings)
		for s in segments:
			var lon0 := TAU * float(s) / float(segments)
			var lon1 := TAU * float(s + 1) / float(segments)
			var d00 := Vector3(cos(lat0) * cos(lon0), sin(lat0), cos(lat0) * sin(lon0))
			var d01 := Vector3(cos(lat0) * cos(lon1), sin(lat0), cos(lat0) * sin(lon1))
			var d10 := Vector3(cos(lat1) * cos(lon0), sin(lat1), cos(lat1) * sin(lon0))
			var d11 := Vector3(cos(lat1) * cos(lon1), sin(lat1), cos(lat1) * sin(lon1))
			var p00 := center + basis * (d00 * radii)
			var p01 := center + basis * (d01 * radii)
			var p10 := center + basis * (d10 * radii)
			var p11 := center + basis * (d11 * radii)
			var n00 := (basis * (d00 / radii)).normalized()
			var n01 := (basis * (d01 / radii)).normalized()
			var n10 := (basis * (d10 / radii)).normalized()
			var n11 := (basis * (d11 / radii)).normalized()
			if r > 0:
				_smooth_tri(st, p00, n00, p01, n01, p11, n11, color)
			if r < rings - 1:
				_smooth_tri(st, p00, n00, p11, n11, p10, n10, color)


static func _tube_smooth(st: SurfaceTool, points: Array, radii: Array, segments: int,
		color: Color) -> void:
	var ring_points: Array = []
	var ring_normals: Array = []
	for i in points.size():
		var p: Vector3 = points[i]
		var prev: Vector3 = points[maxi(i - 1, 0)]
		var next: Vector3 = points[mini(i + 1, points.size() - 1)]
		var tangent := (next - prev).normalized()
		var basis := Basis(Quaternion(Vector3.UP, tangent))
		var rp: Array[Vector3] = []
		var rn: Array[Vector3] = []
		for s in segments:
			var a := TAU * float(s) / float(segments)
			var radial := (basis * Vector3(cos(a), 0.0, sin(a))).normalized()
			rp.append(p + radial * float(radii[i]))
			rn.append(radial)
		ring_points.append(rp)
		ring_normals.append(rn)
	for i in points.size() - 1:
		var rp0: Array = ring_points[i]
		var rn0: Array = ring_normals[i]
		var rp1: Array = ring_points[i + 1]
		var rn1: Array = ring_normals[i + 1]
		for s in segments:
			var t := (s + 1) % segments
			_smooth_tri(st,
				rp0[s] as Vector3, rn0[s] as Vector3,
				rp0[t] as Vector3, rn0[t] as Vector3,
				rp1[t] as Vector3, rn1[t] as Vector3, color)
			_smooth_tri(st,
				rp0[s] as Vector3, rn0[s] as Vector3,
				rp1[t] as Vector3, rn1[t] as Vector3,
				rp1[s] as Vector3, rn1[s] as Vector3, color)


static func _torus_smooth(st: SurfaceTool, center: Vector3, rx: float, rz: float,
		tube: float, major_seg: int, minor_seg: int, color: Color) -> void:
	var ring_points: Array = []
	var ring_normals: Array = []
	for i in major_seg:
		var a := TAU * float(i) / float(major_seg)
		var dir := Vector3(sin(a) / rx, 0.0, cos(a) / rz).normalized()
		var c := center + Vector3(sin(a) * rx, 0.0, cos(a) * rz)
		var rp: Array[Vector3] = []
		var rn: Array[Vector3] = []
		for j in minor_seg:
			var b := TAU * float(j) / float(minor_seg)
			var normal := (dir * cos(b) + Vector3.UP * sin(b)).normalized()
			rp.append(c + normal * tube)
			rn.append(normal)
		ring_points.append(rp)
		ring_normals.append(rn)
	for i in major_seg:
		var i_next := (i + 1) % major_seg
		var rp0: Array = ring_points[i]
		var rn0: Array = ring_normals[i]
		var rp1: Array = ring_points[i_next]
		var rn1: Array = ring_normals[i_next]
		for j in minor_seg:
			var jt := (j + 1) % minor_seg
			_smooth_tri(st,
				rp0[j] as Vector3, rn0[j] as Vector3,
				rp0[jt] as Vector3, rn0[jt] as Vector3,
				rp1[jt] as Vector3, rn1[jt] as Vector3, color)
			_smooth_tri(st,
				rp0[j] as Vector3, rn0[j] as Vector3,
				rp1[jt] as Vector3, rn1[jt] as Vector3,
				rp1[j] as Vector3, rn1[j] as Vector3, color)


static func _apron_panel(st: SurfaceTool, y0: float, y1: float,
		rx0: float, rz0: float, rx1: float, rz1: float,
		half_angle: float, rows: int, cols: int, color: Color, offset: float) -> void:
	var grid_p: Array = []
	var grid_n: Array = []
	for r in rows + 1:
		var t := float(r) / float(rows)
		var y := lerpf(y0, y1, t)
		var rx := lerpf(rx0, rx1, t) + offset
		var rz := lerpf(rz0, rz1, t) + offset
		var row_p: Array[Vector3] = []
		var row_n: Array[Vector3] = []
		for c in cols + 1:
			var u := float(c) / float(cols)
			var ang := lerpf(-half_angle, half_angle, u)
			row_p.append(Vector3(sin(ang) * rx, y, cos(ang) * rz))
			row_n.append(Vector3(sin(ang) / rx, 0.0, cos(ang) / rz).normalized())
		grid_p.append(row_p)
		grid_n.append(row_n)
	for r in rows:
		var rp0: Array = grid_p[r]
		var rn0: Array = grid_n[r]
		var rp1: Array = grid_p[r + 1]
		var rn1: Array = grid_n[r + 1]
		for c in cols:
			_smooth_tri(st,
				rp0[c] as Vector3, rn0[c] as Vector3,
				rp0[c + 1] as Vector3, rn0[c + 1] as Vector3,
				rp1[c + 1] as Vector3, rn1[c + 1] as Vector3, color)
			_smooth_tri(st,
				rp0[c] as Vector3, rn0[c] as Vector3,
				rp1[c + 1] as Vector3, rn1[c + 1] as Vector3,
				rp1[c] as Vector3, rn1[c] as Vector3, color)
