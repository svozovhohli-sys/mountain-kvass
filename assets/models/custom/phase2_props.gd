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
	var hair := Color(0.30, 0.21, 0.14)
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.11, 0.055, 0.06),
			Vector3(0.066, 0.060, 0.135), 14, 8, boots)
		_ellipsoid_smooth(st, Vector3(side * 0.11, 0.47, 0.0),
			Vector3(0.082, 0.40, 0.090), 14, 8, trousers)
	# Пальто до колен, с талией и воротником.
	_lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.235, 0.42), Vector2(0.252, 0.62), Vector2(0.238, 0.86),
		Vector2(0.244, 1.08), Vector2(0.252, 1.30), Vector2(0.222, 1.41),
		Vector2(0.150, 1.48), Vector2(0.090, 1.50),
	], 22, coat, 0.86, false, true)
	# Борт и пуговицы пальто.
	_ellipsoid_smooth(st, Vector3(0.0, 1.06, 0.222), Vector3(0.030, 0.44, 0.020), 12, 8, coat_dark)
	for i in 4:
		_ellipsoid_smooth(st, Vector3(0.075, 1.28 - float(i) * 0.15, 0.226),
			Vector3(0.016, 0.016, 0.010), 10, 6, Color(0.78, 0.62, 0.28))
	# Шарф, шея, голова.
	_torus_smooth(st, Vector3(0.0, 1.485, 0.0), 0.108, 0.094, 0.032, 22, 8, scarf)
	_ellipsoid_smooth(st, Vector3(0.0, 1.52, 0.01), Vector3(0.055, 0.07, 0.055), 14, 8, SKIN.darkened(0.05))
	_ellipsoid_smooth(st, Vector3(0.0, 1.645, 0.01), Vector3(0.116, 0.134, 0.116), 20, 12, SKIN)
	_ellipsoid_smooth(st, Vector3(0.0, 1.665, -0.03), Vector3(0.122, 0.10, 0.116), 18, 8, hair)
	_ellipsoid_smooth(st, Vector3(0.0, 1.635, 0.112), Vector3(0.022, 0.032, 0.026), 10, 6, SKIN.darkened(0.06))
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.046, 1.665, 0.106), Vector3(0.014, 0.011, 0.009), 10, 6, EYE)
		_ellipsoid_smooth(st, Vector3(side * 0.047, 1.695, 0.103), Vector3(0.024, 0.007, 0.008), 10, 6,
			hair.darkened(0.2), Basis(Vector3.FORWARD, side * 0.22))
	# Ухмылка и тонкие усы.
	_ellipsoid_smooth(st, Vector3(0.0, 1.588, 0.112), Vector3(0.038, 0.009, 0.012), 12, 6,
		SKIN.darkened(0.35), Basis(Vector3.FORWARD, 0.12))
	# Котелок: поля и тулья.
	_lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.205, 1.735), Vector2(0.205, 1.752), Vector2(0.130, 1.762),
	], 22, hat, 1.0, true, false)
	_lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.130, 1.762), Vector2(0.132, 1.82), Vector2(0.118, 1.856),
		Vector2(0.070, 1.875), Vector2(0.0, 1.880),
	], 22, hat, 1.0, false, true)
	_torus_smooth(st, Vector3(0.0, 1.775, 0.0), 0.132, 0.132, 0.012, 22, 6, coat_dark)
	# Руки: одна с тростью, другая у кармана.
	_tube_smooth(st, [Vector3(-0.245, 1.36, 0.0), Vector3(-0.29, 1.12, 0.03),
		Vector3(-0.31, 0.95, 0.10), Vector3(-0.30, 0.92, 0.16)],
		[0.072, 0.066, 0.056, 0.046], 12, coat)
	_ellipsoid_smooth(st, Vector3(-0.30, 0.90, 0.17), Vector3(0.042, 0.052, 0.042), 12, 7, SKIN)
	_tube_smooth(st, [Vector3(-0.30, 0.86, 0.19), Vector3(-0.30, 0.52, 0.24),
		Vector3(-0.30, 0.025, 0.285)], [0.018, 0.016, 0.015], 10, coat_dark)
	_tube_smooth(st, [Vector3(0.245, 1.36, 0.0), Vector3(0.285, 1.14, 0.04),
		Vector3(0.27, 0.98, 0.10)], [0.072, 0.066, 0.050], 12, coat)
	_ellipsoid_smooth(st, Vector3(0.265, 0.94, 0.12), Vector3(0.044, 0.055, 0.044), 12, 7, SKIN)
	return _finish(st, "MerchantLykov")


## Кредитор (Акт V): человек в городском пальто и шляпе, с папкой. y = 0, +Z.
static func build_creditor() -> Node3D:
	var st := _begin()
	var coat := Color(0.18, 0.20, 0.26)
	var coat_dark := Color(0.12, 0.13, 0.17)
	var trousers := Color(0.18, 0.19, 0.22)
	var boots := Color(0.10, 0.09, 0.09)
	var hat := Color(0.14, 0.13, 0.13)
	var hair := Color(0.32, 0.31, 0.30)
	var folder := Color(0.48, 0.34, 0.20)
	var paper := Color(0.90, 0.87, 0.78)
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.11, 0.055, 0.06),
			Vector3(0.066, 0.060, 0.135), 14, 8, boots)
		_ellipsoid_smooth(st, Vector3(side * 0.11, 0.47, 0.0),
			Vector3(0.082, 0.40, 0.090), 14, 8, trousers)
	_lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.240, 0.38), Vector2(0.258, 0.64), Vector2(0.242, 0.90),
		Vector2(0.250, 1.10), Vector2(0.258, 1.32), Vector2(0.225, 1.43),
		Vector2(0.152, 1.50), Vector2(0.092, 1.52),
	], 22, coat, 0.86, false, true)
	_ellipsoid_smooth(st, Vector3(0.0, 1.08, 0.228), Vector3(0.030, 0.46, 0.020), 12, 8, coat_dark)
	_torus_smooth(st, Vector3(0.0, 1.505, 0.0), 0.108, 0.094, 0.032, 22, 8, coat_dark)
	_ellipsoid_smooth(st, Vector3(0.0, 1.545, 0.01), Vector3(0.055, 0.07, 0.055), 14, 8, SKIN.darkened(0.06))
	_ellipsoid_smooth(st, Vector3(0.0, 1.67, 0.01), Vector3(0.116, 0.134, 0.116), 20, 12, SKIN.darkened(0.04))
	_ellipsoid_smooth(st, Vector3(0.0, 1.70, -0.03), Vector3(0.120, 0.085, 0.114), 18, 8, hair)
	_ellipsoid_smooth(st, Vector3(0.0, 1.66, 0.112), Vector3(0.022, 0.032, 0.026), 10, 6, SKIN.darkened(0.10))
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.046, 1.69, 0.106), Vector3(0.014, 0.011, 0.009), 10, 6, EYE)
		_ellipsoid_smooth(st, Vector3(side * 0.047, 1.72, 0.103), Vector3(0.024, 0.006, 0.008), 10, 6,
			hair, Basis(Vector3.FORWARD, side * 0.10))
	_ellipsoid_smooth(st, Vector3(0.0, 1.615, 0.112), Vector3(0.032, 0.006, 0.010), 12, 6, SKIN.darkened(0.36))
	# Шляпа с полями и тульей.
	_lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.225, 1.765), Vector2(0.225, 1.785), Vector2(0.125, 1.80),
	], 22, hat, 1.0, true, false)
	_lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.125, 1.80), Vector2(0.122, 1.845), Vector2(0.108, 1.885),
		Vector2(0.070, 1.905), Vector2(0.0, 1.91),
	], 22, hat, 1.0, false, true)
	_torus_smooth(st, Vector3(0.0, 1.815, 0.0), 0.126, 0.126, 0.012, 22, 6, coat_dark)
	# Руки: левая прижимает папку к боку, правая опущена.
	_tube_smooth(st, [Vector3(0.25, 1.37, 0.0), Vector3(0.29, 1.16, 0.04),
		Vector3(0.27, 1.02, 0.12)], [0.072, 0.066, 0.052], 12, coat)
	_ellipsoid_smooth(st, Vector3(0.26, 0.98, 0.15), Vector3(0.045, 0.055, 0.044), 12, 7, SKIN)
	_ellipsoid_smooth(st, Vector3(0.31, 1.08, 0.13), Vector3(0.050, 0.24, 0.150), 12, 8, folder,
		Basis(Vector3.BACK, -0.14))
	_ellipsoid_smooth(st, Vector3(0.306, 1.10, 0.17), Vector3(0.040, 0.20, 0.100), 12, 8, paper,
		Basis(Vector3.BACK, -0.14))
	_tube_smooth(st, [Vector3(-0.25, 1.37, 0.0), Vector3(-0.295, 1.13, 0.03),
		Vector3(-0.31, 0.92, 0.08)], [0.072, 0.066, 0.056], 12, coat)
	_ellipsoid_smooth(st, Vector3(-0.31, 0.86, 0.09), Vector3(0.044, 0.058, 0.046), 12, 7, SKIN)
	return _finish(st, "Creditor")


## Горожанин (жители города): пальто/кафтан, шапка, optional фартук. y = 0, +Z.
static func build_citizen(coat: Color, hat: Color, apron: Color = Color(0, 0, 0)) -> Node3D:
	var st := _begin()
	var trousers := Color(0.22, 0.23, 0.28)
	var boots := Color(0.20, 0.14, 0.10)
	var shirt := Color(0.78, 0.73, 0.62)
	var hair := Color(0.30, 0.21, 0.14)
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.105, 0.055, 0.06),
			Vector3(0.064, 0.058, 0.13), 14, 8, boots)
		_ellipsoid_smooth(st, Vector3(side * 0.105, 0.44, 0.0),
			Vector3(0.080, 0.38, 0.088), 14, 8, trousers)
	_lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.220, 0.50), Vector2(0.238, 0.70), Vector2(0.226, 0.92),
		Vector2(0.236, 1.12), Vector2(0.232, 1.32), Vector2(0.200, 1.42),
		Vector2(0.140, 1.48), Vector2(0.088, 1.50),
	], 22, coat, 0.86, false, true)
	_ellipsoid_smooth(st, Vector3(0.0, 1.24, 0.192), Vector3(0.085, 0.20, 0.035), 14, 8, shirt)
	if apron != Color(0, 0, 0):
		_ellipsoid_smooth(st, Vector3(0.0, 0.92, 0.205), Vector3(0.18, 0.36, 0.025), 16, 8, apron)
	_ellipsoid_smooth(st, Vector3(0.0, 1.525, 0.01), Vector3(0.055, 0.07, 0.055), 14, 8, SKIN.darkened(0.05))
	_ellipsoid_smooth(st, Vector3(0.0, 1.645, 0.01), Vector3(0.114, 0.132, 0.114), 20, 12, SKIN)
	_ellipsoid_smooth(st, Vector3(0.0, 1.66, -0.03), Vector3(0.118, 0.09, 0.112), 18, 8, hair)
	_ellipsoid_smooth(st, Vector3(0.0, 1.635, 0.110), Vector3(0.021, 0.031, 0.026), 10, 6, SKIN.darkened(0.06))
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.045, 1.662, 0.104), Vector3(0.014, 0.011, 0.009), 10, 6, EYE)
		_ellipsoid_smooth(st, Vector3(side * 0.046, 1.692, 0.101), Vector3(0.023, 0.006, 0.008), 10, 6,
			hair.darkened(0.15), Basis(Vector3.FORWARD, side * 0.16))
	_ellipsoid_smooth(st, Vector3(0.0, 1.588, 0.110), Vector3(0.030, 0.007, 0.010), 12, 6, SKIN.darkened(0.34))
	# Шапка-колпак с опушкой.
	_lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.128, 1.70), Vector2(0.126, 1.745), Vector2(0.112, 1.80),
		Vector2(0.075, 1.84), Vector2(0.0, 1.855),
	], 20, hat, 1.0, false, true)
	_torus_smooth(st, Vector3(0.0, 1.71, 0.0), 0.126, 0.126, 0.024, 20, 6, shirt.darkened(0.15))
	for side: float in [-1.0, 1.0]:
		_tube_smooth(st, [Vector3(side * 0.232, 1.36, 0.0), Vector3(side * 0.275, 1.13, 0.03),
			Vector3(side * 0.288, 0.94, 0.08)], [0.070, 0.064, 0.052], 12, coat)
		_ellipsoid_smooth(st, Vector3(side * 0.29, 0.87, 0.09), Vector3(0.044, 0.056, 0.044), 12, 7, SKIN)
	return _finish(st, "Citizen")


## Ходячий горожанин: тело как у build_citizen, но ноги — отдельными узлами
## LegL/LegR с осью вращения в бедре (y = 0.82), чтобы CityWalker качал их в
## шаге. Ноги в локальных координатах оси: штанина-эллипсоид и ботинок.
static func build_citizen_walker(coat: Color, hat: Color, apron: Color = Color(0, 0, 0)) -> Node3D:
	var trousers := Color(0.22, 0.23, 0.28)
	var boots := Color(0.20, 0.14, 0.10)
	var shirt := Color(0.78, 0.73, 0.62)
	var hair := Color(0.30, 0.21, 0.14)
	var st := _begin()
	# Таз под полой пальто: закрывает просвет, когда ноги расходятся в шаге.
	_ellipsoid_smooth(st, Vector3(0.0, 0.60, 0.0), Vector3(0.19, 0.16, 0.15), 14, 8, trousers)
	_lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.220, 0.50), Vector2(0.238, 0.70), Vector2(0.226, 0.92),
		Vector2(0.236, 1.12), Vector2(0.232, 1.32), Vector2(0.200, 1.42),
		Vector2(0.140, 1.48), Vector2(0.088, 1.50),
	], 22, coat, 0.86, false, true)
	_ellipsoid_smooth(st, Vector3(0.0, 1.24, 0.192), Vector3(0.085, 0.20, 0.035), 14, 8, shirt)
	if apron != Color(0, 0, 0):
		_ellipsoid_smooth(st, Vector3(0.0, 0.92, 0.205), Vector3(0.18, 0.36, 0.025), 16, 8, apron)
	_ellipsoid_smooth(st, Vector3(0.0, 1.525, 0.01), Vector3(0.055, 0.07, 0.055), 14, 8, SKIN.darkened(0.05))
	_ellipsoid_smooth(st, Vector3(0.0, 1.645, 0.01), Vector3(0.114, 0.132, 0.114), 20, 12, SKIN)
	_ellipsoid_smooth(st, Vector3(0.0, 1.66, -0.03), Vector3(0.118, 0.09, 0.112), 18, 8, hair)
	_ellipsoid_smooth(st, Vector3(0.0, 1.635, 0.110), Vector3(0.021, 0.031, 0.026), 10, 6, SKIN.darkened(0.06))
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.045, 1.662, 0.104), Vector3(0.014, 0.011, 0.009), 10, 6, EYE)
		_ellipsoid_smooth(st, Vector3(side * 0.046, 1.692, 0.101), Vector3(0.023, 0.006, 0.008), 10, 6,
			hair.darkened(0.15), Basis(Vector3.FORWARD, side * 0.16))
	# Шапка-колпак с опушкой.
	_lathe_smooth(st, Vector3.ZERO, [
		Vector2(0.128, 1.70), Vector2(0.126, 1.745), Vector2(0.112, 1.80),
		Vector2(0.075, 1.84), Vector2(0.0, 1.855),
	], 20, hat, 1.0, false, true)
	_torus_smooth(st, Vector3(0.0, 1.71, 0.0), 0.126, 0.126, 0.024, 20, 6, shirt.darkened(0.15))
	for side: float in [-1.0, 1.0]:
		_tube_smooth(st, [Vector3(side * 0.232, 1.36, 0.0), Vector3(side * 0.275, 1.13, 0.03),
			Vector3(side * 0.288, 0.94, 0.08)], [0.070, 0.064, 0.052], 12, coat)
		_ellipsoid_smooth(st, Vector3(side * 0.29, 0.87, 0.09), Vector3(0.044, 0.056, 0.044), 12, 7, SKIN)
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
		_ellipsoid_smooth(lst, Vector3(0.0, -0.38, 0.0), Vector3(0.080, 0.40, 0.088), 12, 8, trousers)
		_ellipsoid_smooth(lst, Vector3(0.0, -0.765, 0.06), Vector3(0.064, 0.058, 0.13), 12, 7, boots)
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
