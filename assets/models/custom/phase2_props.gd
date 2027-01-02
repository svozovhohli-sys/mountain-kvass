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
	var apron := Color(0.64, 0.57, 0.44)
	var shawl := Color(0.60, 0.28, 0.17)
	var kerchief := Color(0.78, 0.33, 0.20)
	var boot := Color(0.24, 0.16, 0.11)
	var skin := Color(0.84, 0.64, 0.50)
	var grey := Color(0.72, 0.69, 0.64)
	var wicker := Color(0.62, 0.47, 0.25)
	var cream := Color(0.93, 0.85, 0.66)

	# Сапожки с подошвой, каблуком и манжетой; видны из-под подола.
	for side: float in [-1.0, 1.0]:
		_boot(st, Vector3(side * 0.110, 0.0, 0.0), boot, 0.27, 0.98)

	# Юбка сарафана: мягкие складки по подолу и горошек по низу.
	var skirt_rows := [
		Vector3(0.068, 0.322, 0.286), Vector3(0.078, 0.344, 0.306),
		Vector3(0.110, 0.350, 0.312), Vector3(0.150, 0.336, 0.298),
		Vector3(0.300, 0.306, 0.272), Vector3(0.500, 0.268, 0.238),
		Vector3(0.700, 0.228, 0.203), Vector3(0.860, 0.200, 0.178),
		Vector3(0.930, 0.190, 0.170),
	]
	var s_fold := 0.05
	var s_count := 10.0
	var s_until := 0.86
	_drape_lathe(st, Vector3.ZERO, skirt_rows, 40, skirt, s_fold, s_count, 0.0, s_until, false, true)
	for i in 10:
		var a := TAU * (float(i) + 0.5) / 10.0
		var sd := _drape_at(skirt_rows, 0.215, a, s_fold, s_count, 0.0, s_until, 0.002)
		_ellipsoid_smooth(st, sd, Vector3(0.014, 0.014, 0.008), 8, 3, cream.darkened(0.06),
			Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.15))

	# Фартук: мягкая панель со складками, два кармана-накладки с рантом, грудинка.
	var apron_rows := [
		Vector3(0.240, 0.334, 0.300), Vector3(0.360, 0.312, 0.279),
		Vector3(0.500, 0.286, 0.256), Vector3(0.700, 0.246, 0.221),
		Vector3(0.860, 0.218, 0.196), Vector3(0.932, 0.208, 0.188),
	]
	var a_fold := 0.04
	var a_until := 0.86
	_drape_panel(st, apron_rows, 0.60, 14, apron, a_fold, s_count, 0.0, a_until, 0.0)
	_drape_panel(st, [
		Vector3(0.900, 0.214, 0.184), Vector3(0.960, 0.216, 0.182),
		Vector3(1.030, 0.214, 0.177), Vector3(1.100, 0.204, 0.163),
	], 0.32, 6, apron.lightened(0.04), 0.0, 0.0, 0.0, 1.0, 0.0)
	for side: float in [-1.0, 1.0]:
		var ang := side * 0.28
		var pk_rows: Array = []
		for py: float in [0.620, 0.680, 0.740, 0.800]:
			var pr := _drape_r(apron_rows, py)
			pk_rows.append(Vector3(py, pr.x + 0.014, pr.y + 0.014))
		_drape_panel(st, pk_rows, 0.21, 5, apron.darkened(0.18), a_fold, s_count, 0.0, a_until, 0.0, ang)
		var rim: Array = []
		for c in 6:
			rim.append(_drape_at(pk_rows, 0.798, ang + lerpf(-0.21, 0.21, float(c) / 5.0), a_fold, s_count, 0.0, a_until, 0.003))
		_tube_smooth(st, rim, [0.006, 0.007, 0.007, 0.007, 0.007, 0.006], 6, apron.darkened(0.42))
	# Пояс-валик с бантом сзади.
	_torus_smooth(st, Vector3(0.0, 0.930, 0.0), 0.218, 0.180, 0.021, 26, 6, apron.darkened(0.20))
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.072, 0.912, -0.196), Vector3(0.072, 0.044, 0.026), 12, 7,
			apron.darkened(0.22), Basis(Vector3.UP, side * 0.35))
	_ellipsoid_smooth(st, Vector3(0.0, 0.930, -0.196), Vector3(0.034, 0.036, 0.030), 12, 7, apron.darkened(0.16))

	# Кофта с пуговками сбоку от фартука.
	var blouse_rows := [
		Vector3(0.895, 0.190, 0.156), Vector3(0.960, 0.198, 0.162),
		Vector3(1.080, 0.196, 0.161), Vector3(1.200, 0.184, 0.151),
		Vector3(1.300, 0.168, 0.138),
	]
	_drape_lathe(st, Vector3.ZERO, blouse_rows, 26, blouse, 0.0, 0.0, 0.0, 1.0, false, true)
	for i in 3:
		var by := 0.952 + 0.036 * float(i)
		_ellipsoid_smooth(st, Vector3(0.084, by, _drape_z(blouse_rows, by, 0.084) + 0.005),
			Vector3(0.013, 0.013, 0.009), 8, 4, cream.darkened(0.06), Basis(Vector3.UP, 0.45))

	# Платок-шаль на плечах: глубокие складки, узор-горошек по гребням, ворот-валик,
	# кайма по подолу и бахрома; от плеч к груди — мягкие складки-валики.
	var shawl_rows := [
		Vector3(1.040, 0.234, 0.196), Vector3(1.110, 0.246, 0.208),
		Vector3(1.200, 0.242, 0.204), Vector3(1.270, 0.216, 0.182),
		Vector3(1.320, 0.158, 0.132), Vector3(1.348, 0.114, 0.100),
	]
	var sh_fold := 0.045
	var sh_count := 9.0
	var sh_until := 0.72
	_drape_lathe(st, Vector3.ZERO, shawl_rows, 36, shawl, sh_fold, sh_count, 0.0, sh_until, false, false)
	_torus_smooth(st, Vector3(0.0, 1.342, 0.004), 0.118, 0.102, 0.028, 24, 6, shawl.darkened(0.08))
	for side: float in [-1.0, 1.0]:
		var fold_pts: Array = []
		for k in 5:
			var t := float(k) / 4.0
			fold_pts.append(_drape_at(shawl_rows, lerpf(1.300, 1.085, t), side * lerpf(0.62, 0.24, t),
				sh_fold, sh_count, 0.0, sh_until, 0.004))
		_tube_smooth(st, fold_pts, [0.010, 0.014, 0.015, 0.013, 0.009], 6, shawl.darkened(0.12))
	var hem_band: Array = []
	var hem_radii: Array = []
	for i in 37:
		hem_band.append(_drape_at(shawl_rows, 1.060, TAU * float(i % 36) / 36.0,
			sh_fold, sh_count, 0.0, sh_until, 0.005))
		hem_radii.append(0.010)
	_tube_smooth(st, hem_band, hem_radii, 6, shawl.darkened(0.20))
	for i in 24:
		var fa := TAU * float(i) / 24.0
		var fp := _drape_at(shawl_rows, 1.044, fa, sh_fold, sh_count, 0.0, sh_until)
		var out := Vector3(sin(fa), 0.0, cos(fa))
		_tube_smooth(st, [fp + Vector3(0.0, 0.004, 0.0) - out * 0.004, fp - out * 0.002 + Vector3(0.0, -0.048, 0.0)],
			[0.008, 0.006], 6, shawl.darkened(0.14))
	for i in 8:
		var da := float(i + 1) * TAU / 9.0
		var dy := 1.150 if i % 2 == 0 else 1.190
		var dp := _drape_at(shawl_rows, dy, da, sh_fold, sh_count, 0.0, sh_until, 0.006)
		_ellipsoid_smooth(st, dp, Vector3(0.017, 0.017, 0.008), 8, 3, cream.darkened(0.05),
			Basis(Vector3.UP, da))

	# Правый рукав согнут: в ладони румяный пирожок.
	var r_sh := Vector3(0.220, 1.218, 0.004)
	var r_el := Vector3(0.296, 1.022, 0.032)
	var r_wr := Vector3(0.262, 0.950, 0.148)
	_ellipsoid_smooth(st, r_sh, Vector3(0.078, 0.076, 0.072), 14, 9, blouse)
	_tube_smooth(st, [r_sh, r_sh.lerp(r_el, 0.55) + Vector3(0.018, 0.008, 0.004), r_el],
		[0.077, 0.075, 0.068], 14, blouse)
	_ellipsoid_smooth(st, r_el, Vector3(0.071, 0.070, 0.071), 14, 8, blouse)
	_tube_smooth(st, [r_el, r_el.lerp(r_wr, 0.5) + Vector3(-0.004, 0.006, 0.010), r_wr],
		[0.066, 0.062, 0.050], 14, blouse)
	var r_dir := (r_wr - r_el).normalized()
	_ellipsoid_smooth(st, r_el.lerp(r_wr, 0.86), Vector3(0.058, 0.020, 0.056), 12, 6,
		blouse.darkened(0.14), Basis(Quaternion(Vector3.UP, r_dir)))
	var r_hand := r_wr + r_dir * 0.042 + Vector3(0.0, 0.004, 0.0)
	_ellipsoid_smooth(st, r_hand, Vector3(0.048, 0.050, 0.044), 14, 8, skin)
	var pie := r_hand + Vector3(-0.006, 0.034, 0.040)
	var pie_b := Basis(Vector3.BACK, -0.12) * Basis(Vector3.RIGHT, -0.30)
	_ellipsoid_smooth(st, pie, Vector3(0.058, 0.032, 0.042), 14, 8, Color(0.78, 0.54, 0.26), pie_b)
	_ellipsoid_smooth(st, pie + pie_b * Vector3(0.0, 0.022, 0.004), Vector3(0.046, 0.016, 0.018), 12, 6, Color(0.86, 0.66, 0.36), pie_b)
	_ellipsoid_smooth(st, pie + pie_b * Vector3(-0.050, 0.004, 0.0), Vector3(0.020, 0.014, 0.020), 10, 5, Color(0.70, 0.46, 0.22), pie_b)
	for fi in 4:
		_ellipsoid_smooth(st, Vector3(r_hand.x - 0.027 + 0.018 * float(fi), r_hand.y + 0.014, r_hand.z + 0.048),
			Vector3(0.012, 0.013, 0.026), 8, 4, skin, Basis(Vector3.RIGHT, -0.35))
	_ellipsoid_smooth(st, r_hand + Vector3(-0.044, 0.016, 0.022), Vector3(0.014, 0.026, 0.015), 8, 4, skin,
		Basis(Vector3.FORWARD, -0.35))

	# Левый рукав опущен: кисть держит корзину с яблоками.
	var l_sh := Vector3(-0.220, 1.218, 0.004)
	var l_el := Vector3(-0.286, 1.002, 0.032)
	var l_wr := Vector3(-0.304, 0.842, 0.078)
	_ellipsoid_smooth(st, l_sh, Vector3(0.078, 0.076, 0.072), 14, 9, blouse)
	_tube_smooth(st, [l_sh, Vector3(-0.262, 1.110, 0.012), l_el], [0.077, 0.074, 0.068], 14, blouse)
	_ellipsoid_smooth(st, l_el, Vector3(0.070, 0.070, 0.070), 14, 8, blouse)
	_tube_smooth(st, [l_el, l_el.lerp(l_wr, 0.5) + Vector3(-0.004, 0.004, 0.008), l_wr], [0.065, 0.060, 0.050], 14, blouse)
	var l_dir := (l_wr - l_el).normalized()
	_ellipsoid_smooth(st, l_el.lerp(l_wr, 0.86), Vector3(0.056, 0.020, 0.054), 12, 6,
		blouse.darkened(0.14), Basis(Quaternion(Vector3.UP, l_dir)))
	var l_hand := l_wr + l_dir * 0.044
	_ellipsoid_smooth(st, l_hand, Vector3(0.048, 0.060, 0.044), 14, 8, skin)
	_drape_lathe(st, Vector3(-0.378, 0.0, 0.095), [
		Vector3(0.452, 0.072, 0.072), Vector3(0.468, 0.092, 0.092), Vector3(0.520, 0.104, 0.104),
		Vector3(0.586, 0.108, 0.108), Vector3(0.612, 0.100, 0.100), Vector3(0.602, 0.090, 0.090),
	], 18, wicker, 0.0, 0.0, 0.0, 1.0, true, false)
	_torus_smooth(st, Vector3(-0.378, 0.610, 0.095), 0.102, 0.102, 0.012, 18, 5, wicker.darkened(0.20))
	_torus_smooth(st, Vector3(-0.378, 0.535, 0.095), 0.104, 0.104, 0.007, 16, 4, wicker.darkened(0.22))
	_torus_smooth(st, Vector3(-0.378, 0.575, 0.095), 0.107, 0.107, 0.006, 16, 4, wicker.lightened(0.12))
	_tube_smooth(st, [Vector3(-0.278, 0.612, 0.095), Vector3(-0.282, 0.700, 0.086),
		Vector3(-0.306, 0.784, 0.082), Vector3(-0.374, 0.722, 0.088), Vector3(-0.478, 0.612, 0.095)],
		[0.012, 0.012, 0.011, 0.012, 0.012], 8, wicker.darkened(0.10))
	_ellipsoid_smooth(st, Vector3(-0.350, 0.596, 0.072), Vector3(0.032, 0.030, 0.032), 12, 7, Color(0.66, 0.20, 0.16))
	_ellipsoid_smooth(st, Vector3(-0.404, 0.590, 0.112), Vector3(0.030, 0.028, 0.030), 12, 7, Color(0.72, 0.56, 0.24))
	_ellipsoid_smooth(st, Vector3(-0.366, 0.600, 0.126), Vector3(0.030, 0.029, 0.030), 12, 7, Color(0.56, 0.58, 0.26))
	for fi in 4:
		_ellipsoid_smooth(st, Vector3(l_hand.x - 0.027 + 0.018 * float(fi), l_hand.y - 0.030, l_hand.z + 0.006),
			Vector3(0.012, 0.024, 0.015), 8, 4, skin)
	_ellipsoid_smooth(st, l_hand + Vector3(0.040, -0.014, 0.012), Vector3(0.014, 0.026, 0.015), 8, 4, skin,
		Basis(Vector3.FORWARD, 0.30))

	# Шея, голова, доброе лицо: скулы и подбородок, нос со спинкой и крыльями,
	# глаза глубже в орбитах (веки, мешки, брови), морщинки и румянец.
	_ellipsoid_smooth(st, Vector3(0.0, 1.335, 0.008), Vector3(0.058, 0.075, 0.058), 16, 9, skin.darkened(0.06))
	_ellipsoid_smooth(st, Vector3(0.0, 1.458, 0.004), Vector3(0.120, 0.136, 0.120), 22, 13, skin)
	_ellipsoid_smooth(st, Vector3(0.0, 1.394, 0.044), Vector3(0.084, 0.056, 0.078), 18, 9, skin.darkened(0.02))
	_ellipsoid_smooth(st, Vector3(0.0, 1.364, 0.094), Vector3(0.036, 0.028, 0.026), 12, 7, skin)
	# Нос: переносица, спинка, кончик и крылья с ноздрями.
	_tube_smooth(st, [Vector3(0.0, 1.512, 0.108), Vector3(0.0, 1.490, 0.126),
		Vector3(0.0, 1.466, 0.138), Vector3(0.0, 1.448, 0.143)], [0.011, 0.012, 0.015, 0.018], 8, skin)
	_ellipsoid_smooth(st, Vector3(0.0, 1.442, 0.142), Vector3(0.021, 0.019, 0.022), 12, 7, skin.lightened(0.03))
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.019, 1.436, 0.126), Vector3(0.013, 0.011, 0.014), 8, 5, skin.darkened(0.03))
		_ellipsoid_smooth(st, Vector3(side * 0.012, 1.430, 0.131), Vector3(0.006, 0.004, 0.005), 8, 4, skin.darkened(0.26))
		# Скулы и румянец на щеках.
		_ellipsoid_smooth(st, Vector3(side * 0.068, 1.452, 0.070), Vector3(0.038, 0.032, 0.036), 12, 7,
			skin.lightened(0.02), Basis(Vector3.UP, side * 0.45))
		_ellipsoid_smooth(st, Vector3(side * 0.066, 1.428, 0.086), Vector3(0.030, 0.021, 0.015), 10, 6,
			Color(0.86, 0.54, 0.44), Basis(Vector3.UP, side * 0.55))
		# Глаз: белок утоплен в лицо, радужка и зрачок чуть выступают, сверху
		# приспущенное веко, снизу мешок-складка; бровь седая, дугой.
		_ellipsoid_smooth(st, Vector3(side * 0.046, 1.489, 0.1005), Vector3(0.021, 0.013, 0.011), 12, 7,
			Color(0.93, 0.91, 0.86))
		_ellipsoid_smooth(st, Vector3(side * 0.044, 1.488, 0.1080), Vector3(0.0088, 0.0098, 0.0048), 8, 4,
			Color(0.22, 0.16, 0.12))
		_ellipsoid_smooth(st, Vector3(side * 0.043, 1.487, 0.1108), Vector3(0.0042, 0.0046, 0.0026), 8, 4, EYE)
		_ellipsoid_smooth(st, Vector3(side * 0.046, 1.4975, 0.101), Vector3(0.024, 0.0075, 0.012), 12, 5,
			skin.darkened(0.10), Basis(Vector3.BACK, -side * 0.16))
		_ellipsoid_smooth(st, Vector3(side * 0.046, 1.4775, 0.100), Vector3(0.022, 0.0055, 0.010), 10, 5,
			skin.lightened(0.02), Basis(Vector3.BACK, side * 0.10))
		_tube_smooth(st, [Vector3(side * 0.016, 1.521, 0.111), Vector3(side * 0.034, 1.528, 0.107),
			Vector3(side * 0.054, 1.526, 0.098), Vector3(side * 0.071, 1.517, 0.083)],
			[0.0065, 0.0085, 0.008, 0.005], 6, grey.darkened(0.10))
		# Гусиные лапки и носогубная складка.
		_tube_smooth(st, [Vector3(side * 0.074, 1.494, 0.090), Vector3(side * 0.086, 1.500, 0.076)],
			[0.0035, 0.003], 5, skin.darkened(0.24))
		_tube_smooth(st, [Vector3(side * 0.073, 1.486, 0.088), Vector3(side * 0.088, 1.481, 0.075)],
			[0.0035, 0.003], 5, skin.darkened(0.24))
		_tube_smooth(st, [Vector3(side * 0.030, 1.445, 0.114), Vector3(side * 0.042, 1.414, 0.100)],
			[0.004, 0.003], 5, skin.darkened(0.20))
	_tube_smooth(st, [Vector3(-0.032, 1.391, 0.100), Vector3(-0.016, 1.383, 0.112), Vector3(0.0, 1.380, 0.118),
		Vector3(0.016, 1.383, 0.112), Vector3(0.032, 1.391, 0.100)], [0.0055, 0.006, 0.0065, 0.006, 0.0055], 8,
		Color(0.50, 0.24, 0.20))
	_ellipsoid_smooth(st, Vector3(0.0, 1.371, 0.108), Vector3(0.018, 0.007, 0.010), 8, 4, Color(0.70, 0.38, 0.32))

	# Седые пряди из-под платка: вихры на лбу и волнистые пряди у висков.
	var head_z := func(hx: float, hy: float) -> float:
		var u := hx / 0.120
		var v := (hy - 1.458) / 0.136
		return 0.004 + 0.120 * sqrt(maxf(0.03, 1.0 - u * u - v * v))
	for side: float in [-1.0, 1.0]:
		var wisp_a: Array = []
		var wisp_b: Array = []
		for k in 5:
			var t := float(k) / 4.0
			var wx := side * (lerpf(0.024, 0.056, t) + 0.008 * sin(t * 5.0))
			var wy := lerpf(1.572, 1.518, t)
			wisp_a.append(Vector3(wx, wy, float(head_z.call(wx, wy)) + 0.006))
			var wx2 := side * (lerpf(0.042, 0.072, t) + 0.006 * sin(t * 6.0 + 1.0))
			var wy2 := lerpf(1.566, 1.526, t)
			wisp_b.append(Vector3(wx2, wy2, float(head_z.call(wx2, wy2)) + 0.005))
		_tube_smooth(st, wisp_a, [0.008, 0.009, 0.007, 0.005, 0.002], 6, grey.darkened(0.05))
		_tube_smooth(st, wisp_b, [0.006, 0.007, 0.006, 0.004, 0.002], 6, grey.darkened(0.10))
		var curl_pts: Array = []
		for k in 5:
			var t := float(k) / 4.0
			var cx := side * (lerpf(0.104, 0.116, t) + 0.006 * sin(t * 6.0))
			var cy := lerpf(1.532, 1.436, t)
			curl_pts.append(Vector3(cx, cy, float(head_z.call(cx, cy)) + 0.006))
		_tube_smooth(st, curl_pts, [0.010, 0.011, 0.009, 0.007, 0.003], 6, grey.darkened(0.04))

	# Платок: объёмный колпак с заломом (складки, стянутые к затылку), кайма по
	# форме лица, седой горошек по гребням, узел под подбородком и два хвоста с
	# бахромой поверх шали.
	var hood_origin := Vector3(0.0, 0.0, -0.058)
	var hood_rows := [
		Vector3(1.325, 0.096, 0.084), Vector3(1.375, 0.134, 0.118),
		Vector3(1.445, 0.150, 0.136), Vector3(1.520, 0.148, 0.134),
		Vector3(1.585, 0.128, 0.118), Vector3(1.620, 0.096, 0.088),
		Vector3(1.638, 0.062, 0.056),
	]
	_drape_lathe(st, hood_origin, hood_rows, 28, kerchief, 0.04, 6.0, 0.35, 0.85, false, false)
	# Макушка колпака — гладкая «стяжка», закрывает верхний срез складок.
	_ellipsoid_smooth(st, Vector3(0.0, 1.630, -0.058), Vector3(0.064, 0.030, 0.060), 18, 8,
		kerchief.darkened(0.03))
	var hood_at := func(hy: float, hang: float, off: float) -> Vector3:
		return _drape_at(hood_rows, hy, hang, 0.04, 6.0, 0.35, 0.85, off) + hood_origin
	for side: float in [-1.0, 1.0]:
		var crease: Array = []
		for k in 6:
			var t := float(k) / 5.0
			crease.append(hood_at.call(lerpf(1.365, 1.605, t), side * lerpf(0.62, 0.28, t), 0.003))
		_tube_smooth(st, crease, [0.008, 0.010, 0.010, 0.009, 0.007, 0.005], 6, kerchief.darkened(0.10))
	var trim_pts: Array = []
	var trim_r: Array = []
	for half_pass in 2:
		for k in 9:
			if half_pass == 1 and (k == 0 or k == 8):
				continue
			var idx := k if half_pass == 0 else 8 - k
			var ph := -PI * 0.5 + PI * float(idx) / 8.0
			var sgn := 1.0 if half_pass == 0 else -1.0
			var tx := sgn * 0.130 * cos(ph)
			var ty := 1.462 + 0.113 * sin(ph)
			var rr := _drape_r(hood_rows, ty)
			var f := clampf(tx / rr.x, -0.97, 0.97)
			var hz := hood_origin.z + rr.y * sqrt(maxf(0.05, 1.0 - f * f)) + 0.004
			trim_pts.append(Vector3(tx, ty, hz))
			trim_r.append(0.009 + 0.003 * cos(ph))
	_tube_smooth(st, trim_pts, trim_r, 8, kerchief.darkened(0.26))
	for i in 5:
		var da := float(i + 1) * TAU / 6.0
		var dy := 1.462 + 0.036 * float(i % 3)
		_ellipsoid_smooth(st, hood_at.call(dy, da, 0.006), Vector3(0.015, 0.014, 0.009), 8, 3,
			cream, Basis(Vector3.UP, da) * Basis(Vector3.RIGHT, -0.2))
	_ellipsoid_smooth(st, Vector3(0.0, 1.655, -0.058), Vector3(0.015, 0.010, 0.015), 8, 3, cream)
	# Узел под подбородком и два хвоста с бахромой поверх шали.
	var knot_at := Vector3(0.0, 1.326, _drape_z(shawl_rows, 1.326, 0.0, sh_fold, sh_count, 0.0, sh_until, 0.024))
	_ellipsoid_smooth(st, knot_at, Vector3(0.040, 0.034, 0.032), 14, 8, kerchief.darkened(0.04))
	for side: float in [-1.0, 1.0]:
		var tail_pts: Array = []
		for k in 5:
			var t := float(k) / 4.0
			var tx := side * lerpf(0.020, 0.076, t)
			var ty := lerpf(1.310, 1.178, t)
			tail_pts.append(Vector3(tx, ty,
				_drape_z(shawl_rows, ty, tx, sh_fold, sh_count, 0.0, sh_until, 0.012)))
		_tube_smooth(st, tail_pts, [0.020, 0.026, 0.024, 0.018, 0.009], 8, kerchief.darkened(0.02))
		for fi in 3:
			var fx := side * (0.064 + 0.011 * float(fi))
			var fy := 1.166 - 0.006 * float(fi)
			var fz := _drape_z(shawl_rows, fy, fx, sh_fold, sh_count, 0.0, sh_until, 0.012)
			_tube_smooth(st, [Vector3(fx, fy + 0.014, fz), Vector3(fx + side * 0.004, fy - 0.020, fz - 0.002)],
				[0.006, 0.004], 5, kerchief.darkened(0.16))
	return _finish(st, "BabaNina")


static func build_master_ignat() -> Node3D:
	var st := _begin()
	var shirt := Color(0.58, 0.50, 0.37)
	var pants := Color(0.22, 0.24, 0.30)
	var leather := Color(0.46, 0.27, 0.13)
	var hair := Color(0.36, 0.22, 0.12)
	var beard := Color(0.52, 0.48, 0.43)
	var cap := Color(0.23, 0.29, 0.27)
	var boot := Color(0.16, 0.11, 0.08)
	var skin := Color(0.76, 0.56, 0.42)
	var steel := Color(0.44, 0.46, 0.49)
	var wood := Color(0.56, 0.39, 0.21)
	var brass := Color(0.78, 0.60, 0.28)

	# Сапоги с подошвой и каблуком; штанины с напуском.
	for side: float in [-1.0, 1.0]:
		var leg_x := side * 0.130
		_boot(st, Vector3(leg_x, 0.0, 0.0), boot, 0.31, 1.04)
		_lathe_smooth(st, Vector3(leg_x, 0.0, 0.0), [
			Vector2(0.078, 0.290), Vector2(0.092, 0.330), Vector2(0.087, 0.400),
			Vector2(0.090, 0.520), Vector2(0.086, 0.640), Vector2(0.094, 0.780),
			Vector2(0.104, 0.880), Vector2(0.110, 0.930),
		], 20, pants, 1.0, false, false)

	# Таз и плотная рубаха с широкими плечами.
	_ellipsoid_smooth(st, Vector3(0.0, 0.930, 0.0), Vector3(0.215, 0.125, 0.160), 22, 11, pants)
	_ellipsoid_smooth(st, Vector3(0.0, 0.820, 0.0), Vector3(0.135, 0.120, 0.115), 18, 10, pants)
	var body_rows := [
		Vector3(0.940, 0.205, 0.152), Vector3(1.000, 0.215, 0.159),
		Vector3(1.140, 0.226, 0.167), Vector3(1.270, 0.238, 0.176),
		Vector3(1.360, 0.242, 0.179), Vector3(1.435, 0.214, 0.158),
		Vector3(1.490, 0.150, 0.111), Vector3(1.510, 0.085, 0.063),
	]
	_drape_lathe(st, Vector3.ZERO, body_rows, 28, shirt, 0.0, 0.0, 0.0, 1.0, false, true)
	# Воротник-стойка и уголки воротника.
	_lathe_smooth(st, Vector3(0.0, 1.460, 0.002), [
		Vector2(0.106, 0.0), Vector2(0.124, 0.020), Vector2(0.118, 0.044),
		Vector2(0.098, 0.052),
	], 24, shirt.darkened(0.10), 0.86, false, false)
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.052, 1.500, 0.082),
			Vector3(0.044, 0.020, 0.018), 12, 6, shirt.lightened(0.05),
			Basis(Vector3(0.0, 0.0, 1.0), side * 0.35))

	# Кожаный фартук: подол со складками, нагрудник с рантом, пояс с бантом и лямки.
	var skirt_rows := [
		Vector3(0.500, 0.270, 0.202), Vector3(0.580, 0.260, 0.198),
		Vector3(0.680, 0.250, 0.194), Vector3(0.800, 0.242, 0.190),
		Vector3(0.920, 0.236, 0.184), Vector3(1.040, 0.234, 0.176),
	]
	var ap_fold := 0.045
	var ap_count := 9.0
	var ap_until := 0.85
	_drape_panel(st, skirt_rows, 0.72, 14, leather, ap_fold, ap_count, 0.0, ap_until, 0.0)
	var bib_rows := [
		Vector3(1.030, 0.233, 0.175), Vector3(1.140, 0.240, 0.181),
		Vector3(1.260, 0.252, 0.190), Vector3(1.340, 0.256, 0.192),
	]
	_drape_panel(st, bib_rows, 0.44, 8, leather, 0.012, ap_count, 0.3, 0.6, 0.0)
	var hem_pts: Array = []
	for c in 9:
		hem_pts.append(_drape_at(bib_rows, 1.340, lerpf(-0.44, 0.44, float(c) / 8.0), 0.012, ap_count, 0.3, 0.6))
	_tube_smooth(st, hem_pts, [0.009, 0.010, 0.010, 0.010, 0.010, 0.010, 0.010, 0.010, 0.009], 8, leather.darkened(0.18))
	_torus_smooth(st, Vector3(0.0, 1.036, 0.0), 0.240, 0.182, 0.019, 26, 6, leather.darkened(0.22))
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.066, 1.030, -0.188), Vector3(0.066, 0.032, 0.022), 12, 6, leather.darkened(0.12))
	_ellipsoid_smooth(st, Vector3(0.0, 1.034, -0.196), Vector3(0.029, 0.032, 0.026), 12, 6, leather.darkened(0.06))
	# Карман-накладка со складками по форме фартука, рант и заклёпки.
	var pocket_rows: Array = []
	for py: float in [0.660, 0.720, 0.790, 0.860]:
		var pr := _drape_r(skirt_rows, py)
		pocket_rows.append(Vector3(py, pr.x + 0.016, pr.y + 0.016))
	_drape_panel(st, pocket_rows, 0.30, 6, leather.darkened(0.13), ap_fold, ap_count, 0.0, ap_until, 0.0)
	var pocket_rim: Array = []
	for c in 7:
		pocket_rim.append(_drape_at(pocket_rows, 0.858, lerpf(-0.30, 0.30, float(c) / 6.0), ap_fold, ap_count, 0.0, ap_until, 0.003))
	_tube_smooth(st, pocket_rim, [0.008, 0.009, 0.009, 0.009, 0.009, 0.009, 0.008], 8, leather.darkened(0.28))
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, _drape_at(pocket_rows, 0.838, side * 0.20, ap_fold, ap_count, 0.0, ap_until, 0.006),
			Vector3(0.010, 0.010, 0.007), 8, 4, brass)
	# Лямки через плечи к поясу на спине; заклёпки на груди.
	for side: float in [-1.0, 1.0]:
		_tube_smooth(st, [
			Vector3(side * 0.100, 1.335, _drape_z(bib_rows, 1.335, side * 0.100, 0.012, ap_count, 0.3, 0.6, 0.008)),
			Vector3(side * 0.108, 1.410, _drape_z(body_rows, 1.410, side * 0.108, 0.0, 0.0, 0.0, 1.0, 0.013)),
			Vector3(side * 0.112, 1.468, _drape_z(body_rows, 1.468, side * 0.112, 0.0, 0.0, 0.0, 1.0, 0.013)),
			Vector3(side * 0.114, 1.506, 0.0),
			Vector3(side * 0.112, 1.470, -_drape_z(body_rows, 1.470, side * 0.112, 0.0, 0.0, 0.0, 1.0, 0.013)),
			Vector3(side * 0.104, 1.400, -_drape_z(body_rows, 1.400, side * 0.104, 0.0, 0.0, 0.0, 1.0, 0.013)),
			Vector3(side * 0.096, 1.240, -_drape_z(body_rows, 1.240, side * 0.096, 0.0, 0.0, 0.0, 1.0, 0.013)),
			Vector3(side * 0.090, 1.100, -_drape_z(body_rows, 1.100, side * 0.090, 0.0, 0.0, 0.0, 1.0, 0.013)),
			Vector3(side * 0.086, 1.040, -_drape_z(body_rows, 1.040, side * 0.086, 0.0, 0.0, 0.0, 1.0, 0.013)),
		], [0.015, 0.015, 0.015, 0.015, 0.015, 0.015, 0.014, 0.014, 0.014], 8, leather.darkened(0.10))
		_ellipsoid_smooth(st, Vector3(side * 0.100, 1.320, _drape_z(bib_rows, 1.320, side * 0.100, 0.012, ap_count, 0.3, 0.6, 0.010)),
			Vector3(0.016, 0.020, 0.009), 8, 4, brass, Basis(Vector3.UP, side * 0.42))

	# Инструменты за поясом: молоток слева, клещи справа.
	_tube_smooth(st, [Vector3(-0.150, 1.082, 0.146), Vector3(-0.158, 1.020, 0.138),
		Vector3(-0.172, 0.930, 0.140), Vector3(-0.190, 0.830, 0.150)], [0.017, 0.016, 0.015, 0.014], 8, wood)
	_box(st, Vector3(-0.140, 1.084, 0.148), Vector3(0.092, 0.040, 0.044), steel,
		Basis(Vector3.BACK, 0.10) * Basis(Vector3.UP, -0.28))
	_box(st, Vector3(-0.186, 1.080, 0.160), Vector3(0.016, 0.048, 0.052), steel.darkened(0.22),
		Basis(Vector3.BACK, 0.10) * Basis(Vector3.UP, -0.28))
	_tube_smooth(st, [Vector3(0.150, 1.078, 0.128), Vector3(0.180, 0.985, 0.142), Vector3(0.196, 0.872, 0.152)],
		[0.010, 0.011, 0.009], 8, steel)
	_tube_smooth(st, [Vector3(0.208, 1.072, 0.126), Vector3(0.180, 0.985, 0.147), Vector3(0.162, 0.874, 0.154)],
		[0.010, 0.011, 0.009], 8, steel.darkened(0.08))
	_ellipsoid_smooth(st, Vector3(0.180, 0.985, 0.150), Vector3(0.016, 0.016, 0.007), 8, 4, steel.darkened(0.30))

	# Руки: закатанный рукав с манжетой, предплечье, кисть с пальцами.
	for side: float in [-1.0, 1.0]:
		var shoulder := Vector3(side * 0.226, 1.382, 0.0)
		var elbow := Vector3(side * 0.296, 1.135, 0.015)
		var wrist := Vector3(side * 0.318, 0.885, 0.072)
		var arm_dir := (wrist - elbow).normalized()
		_ellipsoid_smooth(st, shoulder, Vector3(0.075, 0.070, 0.074), 16, 9, shirt)
		_tube_smooth(st, [shoulder, shoulder.lerp(elbow, 0.5) + Vector3(side * 0.012, 0.0, 0.004), elbow],
			[0.072, 0.070, 0.064], 14, shirt)
		_ellipsoid_smooth(st, elbow + arm_dir * 0.040, Vector3(0.074, 0.050, 0.074), 14, 7,
			shirt.darkened(0.10), Basis(Quaternion(Vector3.UP, arm_dir)))
		_ellipsoid_smooth(st, elbow + arm_dir * 0.074, Vector3(0.064, 0.016, 0.064), 14, 5,
			shirt.darkened(0.22), Basis(Quaternion(Vector3.UP, arm_dir)))
		_tube_smooth(st, [elbow, elbow.lerp(wrist, 0.45) + Vector3(side * 0.004, 0.0, 0.012),
			elbow.lerp(wrist, 0.80), wrist], [0.060, 0.065, 0.055, 0.044], 14, skin)
		_ellipsoid_smooth(st, wrist + Vector3(0.0, -0.050, 0.012), Vector3(0.045, 0.058, 0.043), 14, 8, skin)
		for fi in 4:
			_ellipsoid_smooth(st, Vector3(wrist.x - 0.0255 + 0.017 * float(fi), wrist.y - 0.096, wrist.z + 0.014),
				Vector3(0.012, 0.032, 0.012), 8, 4, skin)
		_ellipsoid_smooth(st, wrist + Vector3(-side * 0.036, -0.034, 0.032), Vector3(0.016, 0.032, 0.016), 8, 4, skin,
			Basis(Vector3.FORWARD, side * 0.30))

	# Шея, голова, уши, нос, глаза, седые брови и морщины.
	_ellipsoid_smooth(st, Vector3(0.0, 1.478, 0.005), Vector3(0.060, 0.078, 0.060), 16, 9, skin.darkened(0.06))
	_ellipsoid_smooth(st, Vector3(0.0, 1.598, 0.005), Vector3(0.122, 0.138, 0.120), 22, 13, skin)
	_ellipsoid_smooth(st, Vector3(0.0, 1.535, 0.035), Vector3(0.090, 0.060, 0.078), 18, 9, skin.darkened(0.02))
	_ellipsoid_smooth(st, Vector3(0.0, 1.606, 0.118), Vector3(0.021, 0.040, 0.024), 10, 6, skin)
	_ellipsoid_smooth(st, Vector3(0.0, 1.578, 0.138), Vector3(0.027, 0.024, 0.026), 12, 7, skin.lightened(0.05))
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.024, 1.571, 0.124), Vector3(0.014, 0.012, 0.015), 8, 4, skin.darkened(0.08))
		_ellipsoid_smooth(st, Vector3(side * 0.122, 1.602, 0.002), Vector3(0.022, 0.040, 0.026), 12, 6, skin)
		_ellipsoid_smooth(st, Vector3(side * 0.131, 1.600, 0.004), Vector3(0.008, 0.022, 0.013), 8, 4, skin.darkened(0.12))
		_ellipsoid_smooth(st, Vector3(side * 0.048, 1.632, 0.106), Vector3(0.025, 0.016, 0.013), 10, 6, Color(0.95, 0.93, 0.88))
		_ellipsoid_smooth(st, Vector3(side * 0.048, 1.631, 0.115), Vector3(0.010, 0.011, 0.007), 8, 4, EYE)
		_ellipsoid_smooth(st, Vector3(side * 0.048, 1.646, 0.108), Vector3(0.027, 0.007, 0.013), 10, 5, skin.darkened(0.12))
		_ellipsoid_smooth(st, Vector3(side * 0.050, 1.668, 0.100), Vector3(0.036, 0.012, 0.014), 12, 6,
			beard.darkened(0.10), Basis(Vector3.BACK, side * 0.10))
		_ellipsoid_smooth(st, Vector3(side * 0.072, 1.576, 0.090), Vector3(0.032, 0.024, 0.016), 10, 6,
			Color(0.86, 0.50, 0.40), Basis(Vector3.UP, side * 0.55))
		_ellipsoid_smooth(st, Vector3(side * 0.110, 1.630, 0.022), Vector3(0.018, 0.052, 0.030), 10, 6, hair)
	# Морщины у глаз и на лбу, улыбка под усами.
	_tube_smooth(st, [Vector3(-0.042, 1.683, 0.086), Vector3(-0.020, 1.688, 0.096), Vector3(0.0, 1.690, 0.100),
		Vector3(0.020, 1.688, 0.096), Vector3(0.042, 1.683, 0.086)], [0.004, 0.0045, 0.005, 0.0045, 0.004], 5, skin.darkened(0.20))
	for side: float in [-1.0, 1.0]:
		_tube_smooth(st, [Vector3(side * 0.076, 1.634, 0.094), Vector3(side * 0.092, 1.640, 0.077)], [0.0035, 0.003], 5, skin.darkened(0.24))
		_tube_smooth(st, [Vector3(side * 0.076, 1.626, 0.094), Vector3(side * 0.094, 1.620, 0.075)], [0.0035, 0.003], 5, skin.darkened(0.24))
		_tube_smooth(st, [Vector3(side * 0.034, 1.560, 0.108), Vector3(side * 0.046, 1.530, 0.100)], [0.004, 0.003], 5, skin.darkened(0.22))
	_tube_smooth(st, [Vector3(-0.032, 1.537, 0.106), Vector3(-0.015, 1.529, 0.113), Vector3(0.0, 1.526, 0.116),
		Vector3(0.015, 1.529, 0.113), Vector3(0.032, 1.537, 0.106)], [0.0055, 0.006, 0.006, 0.006, 0.0055], 8, Color(0.48, 0.24, 0.20))
	_ellipsoid_smooth(st, Vector3(0.0, 1.518, 0.106), Vector3(0.018, 0.007, 0.010), 8, 4, Color(0.68, 0.38, 0.32))
	# Волосы на затылке, усы-пряди и борода космами.
	_ellipsoid_smooth(st, Vector3(0.0, 1.590, -0.055), Vector3(0.116, 0.120, 0.090), 20, 11, hair)
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.100, 1.555, 0.050), Vector3(0.020, 0.045, 0.034), 10, 6, beard.darkened(0.05))
		_tube_smooth(st, [Vector3(side * 0.008, 1.558, 0.134), Vector3(side * 0.040, 1.553, 0.136),
			Vector3(side * 0.072, 1.546, 0.124), Vector3(side * 0.096, 1.538, 0.098)],
			[0.018, 0.020, 0.016, 0.008], 10, beard.lightened(0.05))
	_ellipsoid_smooth(st, Vector3(0.0, 1.494, 0.078), Vector3(0.064, 0.052, 0.046), 16, 8, beard.darkened(0.08))
	for i in 5:
		var fx := (float(i) - 2.0) * 0.030
		var tip_y := 1.398 + absf(fx) * 0.62
		_tube_smooth(st, [
			Vector3(fx * 0.80, 1.540, 0.100 - absf(fx) * 0.38),
			Vector3(fx * 1.02, 1.468, 0.106 - absf(fx) * 0.42),
			Vector3(fx * 0.92 + 0.008 * sin(float(i) * 2.1), tip_y, 0.096 - absf(fx) * 0.44),
		], [0.026, 0.024, 0.009], 10, beard if i % 2 == 0 else beard.darkened(0.10))

	# Фуражка: околыш с лентой, тулья, козырёк, пуговка и латунная кокарда.
	_drape_lathe(st, Vector3(0.0, 0.0, -0.004), [
		Vector3(1.676, 0.101, 0.101), Vector3(1.690, 0.113, 0.113),
		Vector3(1.716, 0.121, 0.121), Vector3(1.730, 0.117, 0.117),
	], 28, cap.darkened(0.20), 0.0, 0.0, 0.0, 1.0, false, false)
	_drape_lathe(st, Vector3(0.0, 0.0, -0.008), [
		Vector3(1.722, 0.115, 0.115), Vector3(1.738, 0.134, 0.134),
		Vector3(1.758, 0.142, 0.142), Vector3(1.778, 0.134, 0.134),
		Vector3(1.790, 0.092, 0.092), Vector3(1.796, 0.030, 0.030), Vector3(1.798, 0.0, 0.0),
	], 28, cap, 0.0, 0.0, 0.0, 1.0, false, false)
	_ellipsoid_smooth(st, Vector3(0.0, 1.682, 0.150), Vector3(0.108, 0.012, 0.068), 22, 6, cap.darkened(0.32),
		Basis(Vector3.RIGHT, 0.16))
	_ellipsoid_smooth(st, Vector3(0.0, 1.804, -0.008), Vector3(0.016, 0.010, 0.016), 10, 5, cap.darkened(0.25))
	_ellipsoid_smooth(st, Vector3(0.0, 1.704, 0.109), Vector3(0.020, 0.018, 0.010), 10, 5, brass)

	# Круглые очки в латунной оправе по форме лица.
	for side: float in [-1.0, 1.0]:
		var ring_pts: Array = []
		for k in 9:
			var ga := TAU * float(k) / 8.0
			var gx := side * 0.048 + cos(ga) * 0.031
			var gy := 1.624 + sin(ga) * 0.031
			ring_pts.append(Vector3(gx, gy, 0.005 + 0.120 * sqrt(maxf(0.04,
				1.0 - pow(gx / 0.122, 2.0) - pow((gy - 1.598) / 0.138, 2.0))) + 0.007))
		_tube_smooth(st, ring_pts, [0.0045, 0.0045, 0.0045, 0.0045, 0.0045, 0.0045, 0.0045, 0.0045, 0.0045], 6, brass)
		_tube_smooth(st, [Vector3(side * 0.079, 1.626, 0.100), Vector3(side * 0.096, 1.634, 0.078),
			Vector3(side * 0.119, 1.638, 0.022)], [0.004, 0.004, 0.004], 5, brass)
	_tube_smooth(st, [Vector3(-0.017, 1.628, 0.127), Vector3(0.0, 1.632, 0.129), Vector3(0.017, 1.628, 0.127)],
		[0.004, 0.004, 0.004], 6, brass)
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


## Вариант облика горожанина (0 — котелок и портфель, 1 — картуз и шарф,
## 2 — платок и корзинка) — детерминированно из цветов пальто и шляпы.
static func _citizen_variant(coat: Color, hat: Color) -> int:
	return int(round((coat.r + coat.g * 2.0 + coat.b * 4.0 + hat.r * 8.0) * 10.0)) % 3


## Горожанин (жители города): пальто с воротником, лацканами, поясом и складками
## полы, лицо с носом/бровями/румянцем, кисти с пальцами. y = 0, лицом к +Z.
## apron — необязательный фартук поверх пальто.
static func build_citizen(coat: Color, hat: Color, apron: Color = Color(0, 0, 0)) -> Node3D:
	var st := _begin()
	var trousers := Color(0.22, 0.23, 0.28)
	var boots := Color(0.20, 0.14, 0.10)
	for side: float in [-1.0, 1.0]:
		_lathe_smooth(st, Vector3(side * 0.108, 0.0, 0.0), [
			Vector2(0.060, 0.20), Vector2(0.066, 0.32), Vector2(0.070, 0.44),
			Vector2(0.078, 0.60), Vector2(0.088, 0.76), Vector2(0.092, 0.86),
		], 14, trousers, 1.06, false, false)
		_boot(st, Vector3(side * 0.108, 0.0, 0.0), boots, 0.30)
	_citizen_body(st, coat, hat, apron, _citizen_variant(coat, hat), false)
	return _finish(st, "Citizen")


## Ходячий горожанин: тело как у build_citizen, но ноги — отдельными узлами
## LegL/LegR с осью вращения в бедре (y = 0.82), чтобы CityWalker качал их в
## шаге. Ноги в локальных координатах оси: штанина и сапог с каблуком.
static func build_citizen_walker(coat: Color, hat: Color, apron: Color = Color(0, 0, 0)) -> Node3D:
	var trousers := Color(0.22, 0.23, 0.28)
	var boots := Color(0.20, 0.14, 0.10)
	var st := _begin()
	_citizen_body(st, coat, hat, apron, _citizen_variant(coat, hat), true)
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
		leg.position = Vector3(side * 0.108, 0.82, 0.0)
		var lst := _begin()
		_lathe_smooth(lst, Vector3(0.0, -0.82, 0.0), [
			Vector2(0.060, 0.20), Vector2(0.066, 0.32), Vector2(0.070, 0.44),
			Vector2(0.078, 0.60), Vector2(0.088, 0.76), Vector2(0.092, 0.86),
		], 14, trousers, 1.06, false, false)
		_boot(lst, Vector3(0.0, -0.82, 0.0), boots, 0.30)
		var leg_mesh := MeshInstance3D.new()
		leg_mesh.name = "Mesh"
		leg_mesh.mesh = lst.commit()
		leg_mesh.material_override = _get_material()
		leg.add_child(leg_mesh)
		root.add_child(leg)
	return root


## Верх горожанина: пальто с деталями, голова с лицом, руки, аксессуар варианта.
## hips = true — таз под полой для walker (закрывает просвет в шаге).
static func _citizen_body(st: SurfaceTool, coat: Color, hat: Color, apron: Color, variant: int,
		hips: bool) -> void:
	var trousers := Color(0.22, 0.23, 0.28)
	var leather := Color(0.32, 0.20, 0.12)
	var hair := Color(0.25, 0.16, 0.10)
	var skin := Color(0.79, 0.58, 0.44)
	var coat_dark := coat.darkened(0.22)
	var brass := Color(0.74, 0.57, 0.28)
	var cream := Color(0.88, 0.82, 0.66)
	var fold_amp := 0.045
	var fold_count := 7.0
	var fold_until := 0.46
	if hips:
		_ellipsoid_smooth(st, Vector3(0.0, 0.62, 0.0), Vector3(0.185, 0.17, 0.15), 14, 8, trousers)

	# Пальто: мягкий силуэт с талией и складками полы.
	var rows := [
		Vector3(0.455, 0.250, 0.208), Vector3(0.560, 0.242, 0.200),
		Vector3(0.700, 0.232, 0.190), Vector3(0.860, 0.219, 0.177),
		Vector3(0.975, 0.210, 0.168), Vector3(1.090, 0.222, 0.180),
		Vector3(1.230, 0.236, 0.188), Vector3(1.350, 0.228, 0.178),
		Vector3(1.425, 0.200, 0.154), Vector3(1.480, 0.146, 0.116),
		Vector3(1.515, 0.094, 0.086),
	]
	_drape_lathe(st, Vector3.ZERO, rows, 28, coat, fold_amp, fold_count, 0.0, fold_until, false, true)
	# Воротник-стойка с отгибом и лацканы.
	_drape_lathe(st, Vector3.ZERO, [
		Vector3(1.438, 0.198, 0.166), Vector3(1.478, 0.156, 0.132),
		Vector3(1.520, 0.114, 0.102), Vector3(1.552, 0.106, 0.096), Vector3(1.546, 0.094, 0.088),
	], 24, coat_dark, 0.0, 0.0, 0.0, 1.0, false, false)
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, _drape_at(rows, 1.385, side * 0.42, fold_amp, fold_count, 0.0, fold_until, 0.004),
			Vector3(0.040, 0.112, 0.017), 12, 7, coat_dark,
			Basis(Vector3.RIGHT, -0.20) * Basis(Vector3.BACK, side * 0.28))
	# Пуговицы, пояс с пряжкой, карманы с клапанами, шлица и пуговицы на спине.
	for by: float in [1.255, 1.150, 1.045, 0.885, 0.790]:
		_ellipsoid_smooth(st, _drape_at(rows, by, 0.0, fold_amp, fold_count, 0.0, fold_until, 0.004),
			Vector3(0.014, 0.014, 0.009), 8, 4, brass)
	_torus_smooth(st, Vector3(0.0, 0.975, 0.0), 0.214, 0.172, 0.017, 28, 6, coat_dark.darkened(0.20))
	_ellipsoid_smooth(st, Vector3(0.0, 0.975, 0.186), Vector3(0.032, 0.028, 0.011), 12, 6, brass)
	_ellipsoid_smooth(st, Vector3(0.0, 0.975, 0.194), Vector3(0.013, 0.012, 0.007), 8, 4, coat_dark.darkened(0.25))
	for side: float in [-1.0, 1.0]:
		var pa := side * 0.72
		_ellipsoid_smooth(st, _drape_at(rows, 0.735, pa, fold_amp, fold_count, 0.0, fold_until, 0.005),
			Vector3(0.055, 0.014, 0.020), 12, 5, coat_dark,
			Basis(Vector3.UP, pa) * Basis(Vector3.BACK, -side * 0.14))
		_ellipsoid_smooth(st, _drape_at(rows, 0.778, pa, fold_amp, fold_count, 0.0, fold_until, 0.006),
			Vector3(0.058, 0.015, 0.020), 10, 4, coat_dark.darkened(0.14),
			Basis(Vector3.UP, pa) * Basis(Vector3.BACK, -side * 0.14))
	var vent := _drape_at(rows, 0.660, PI, fold_amp, fold_count, 0.0, fold_until)
	_ellipsoid_smooth(st, Vector3(0.0, 0.660, vent.z - 0.004), Vector3(0.010, 0.150, 0.012), 10, 5, coat_dark.darkened(0.25))
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, _drape_at(rows, 0.990, PI + side * 0.34, fold_amp, fold_count, 0.0, fold_until, 0.018),
			Vector3(0.014, 0.014, 0.010), 8, 4, brass, Basis(Vector3.UP, PI + side * 0.34))

	# Шейный платок/галстук в вырезе лацканов.
	var scarf := Color(0.60, 0.24, 0.18) if coat.b > coat.r - 0.02 else Color(0.22, 0.36, 0.34)
	var accent := Color(0.72, 0.64, 0.47)
	if variant == 1:
		accent = scarf
	elif variant == 2:
		accent = Color(0.72, 0.30, 0.24)
	if variant != 1:
		_ellipsoid_smooth(st, Vector3(0.0, 1.492, 0.118), Vector3(0.038, 0.028, 0.024), 12, 6, accent)
		_ellipsoid_smooth(st, Vector3(0.0, 1.458, 0.142), Vector3(0.024, 0.032, 0.014), 10, 5, accent,
			Basis(Vector3.RIGHT, 0.16))

	# Рукава с манжетами и кисти с пальцами.
	for side: float in [-1.0, 1.0]:
		var shoulder := Vector3(side * 0.198, 1.352, 0.0)
		var elbow := Vector3(side * 0.258, 1.130, 0.012)
		var wrist := Vector3(side * 0.282, 0.925, 0.055)
		_ellipsoid_smooth(st, shoulder, Vector3(0.071, 0.065, 0.068), 14, 8, coat)
		_tube_smooth(st, [shoulder, shoulder.lerp(elbow, 0.5) + Vector3(side * 0.012, 0.0, 0.004), elbow,
			elbow.lerp(wrist, 0.55) + Vector3(side * 0.004, 0.0, 0.010), wrist],
			[0.067, 0.066, 0.060, 0.055, 0.048], 14, coat)
		_ellipsoid_smooth(st, wrist + Vector3(0.0, 0.008, -0.002), Vector3(0.055, 0.022, 0.053), 12, 6, coat_dark)
		var hand := Vector3(side * 0.284, 0.872, 0.066)
		_ellipsoid_smooth(st, hand, Vector3(0.040, 0.050, 0.038), 12, 7, skin)
		for fi in 4:
			var zoff: float = [0.003, 0.009, 0.009, 0.003][fi]
			var yoff: float = [-0.002, 0.002, 0.002, -0.002][fi]
			_ellipsoid_smooth(st, Vector3(hand.x - 0.027 + 0.018 * float(fi), hand.y - 0.050 + yoff, hand.z + 0.004 + zoff),
				Vector3(0.011, 0.028, 0.012), 8, 3, skin)
		_ellipsoid_smooth(st, hand + Vector3(-side * 0.037, -0.022, 0.018), Vector3(0.014, 0.030, 0.015), 8, 3, skin,
			Basis(Vector3.FORWARD, side * 0.35))

	# Фартук поверх пальто (если задан цвет): подол, грудинка, пояс с бантом, карман, лямка.
	if apron != Color(0, 0, 0):
		var ac := apron.darkened(0.42)
		var skirt_rows: Array = []
		for ay: float in [0.570, 0.680, 0.800, 0.920, 1.005]:
			var ar := _drape_r(rows, ay)
			skirt_rows.append(Vector3(ay, ar.x + 0.020, ar.y + 0.020))
		_drape_panel(st, skirt_rows, 0.60, 10, ac, 0.030, fold_count, 0.0, 0.55, 0.0)
		var bib_rows: Array = []
		for ay: float in [1.000, 1.090, 1.180, 1.235]:
			var br := _drape_r(rows, ay)
			bib_rows.append(Vector3(ay, br.x + 0.016, br.y + 0.016))
		_drape_panel(st, bib_rows, 0.30, 6, ac.lightened(0.04), 0.0, 0.0, 0.0, 1.0, 0.0)
		_torus_smooth(st, Vector3(0.0, 1.005, 0.0), 0.235, 0.192, 0.016, 24, 6, ac.darkened(0.22))
		for side: float in [-1.0, 1.0]:
			_ellipsoid_smooth(st, Vector3(side * 0.068, 0.992, -0.208), Vector3(0.062, 0.040, 0.022), 10, 5,
				ac.darkened(0.14), Basis(Vector3.UP, side * 0.35))
		_ellipsoid_smooth(st, Vector3(0.0, 1.005, -0.204), Vector3(0.030, 0.030, 0.028), 10, 5, ac.darkened(0.08))
		var pk_rows: Array = []
		for py: float in [0.660, 0.730, 0.800, 0.855]:
			var pr := _drape_r(skirt_rows, py)
			pk_rows.append(Vector3(py, pr.x + 0.014, pr.y + 0.014))
		_drape_panel(st, pk_rows, 0.26, 5, ac.darkened(0.12), 0.030, fold_count, 0.0, 0.55, 0.0)
		var pk_rim: Array = []
		for c in 6:
			pk_rim.append(_drape_at(pk_rows, 0.853, lerpf(-0.26, 0.26, float(c) / 5.0), 0.030, fold_count, 0.0, 0.55, 0.003))
		_tube_smooth(st, pk_rim, [0.006, 0.007, 0.007, 0.007, 0.007, 0.006], 6, ac.darkened(0.26))
		for side: float in [-1.0, 1.0]:
			_tube_smooth(st, [
				Vector3(side * 0.058, 1.235, _drape_z(bib_rows, 1.235, side * 0.058) + 0.006),
				Vector3(side * 0.068, 1.340, _drape_z(rows, 1.340, side * 0.068, fold_amp, fold_count, 0.0, fold_until, 0.008)),
				Vector3(side * 0.074, 1.430, _drape_z(rows, 1.430, side * 0.074, fold_amp, fold_count, 0.0, fold_until, 0.008)),
				Vector3(side * 0.078, 1.478, 0.126),
				Vector3(side * 0.080, 1.512, 0.094),
				Vector3(side * 0.078, 1.538, 0.066),
				Vector3(side * 0.082, 1.549, 0.030),
				Vector3(side * 0.058, 1.553, -0.012),
				Vector3(side * 0.030, 1.552, -0.044),
				Vector3(0.0, 1.552, -0.060),
			], [0.011, 0.011, 0.011, 0.011, 0.011, 0.011, 0.011, 0.011, 0.011, 0.011], 8, ac.darkened(0.18))

	# Шея, голова, уши (кроме платка), нос, глаза, брови, румянец и улыбка.
	_ellipsoid_smooth(st, Vector3(0.0, 1.520, 0.008), Vector3(0.056, 0.072, 0.056), 14, 8, skin.darkened(0.05))
	_ellipsoid_smooth(st, Vector3(0.0, 1.648, 0.006), Vector3(0.114, 0.130, 0.116), 20, 12, skin)
	_ellipsoid_smooth(st, Vector3(0.0, 1.580, 0.040), Vector3(0.086, 0.062, 0.074), 16, 9, skin.darkened(0.02))
	_ellipsoid_smooth(st, Vector3(0.0, 1.652, 0.114), Vector3(0.018, 0.040, 0.020), 10, 6, skin)
	_ellipsoid_smooth(st, Vector3(0.0, 1.624, 0.130), Vector3(0.024, 0.021, 0.024), 12, 7, skin.lightened(0.04))
	for side: float in [-1.0, 1.0]:
		_ellipsoid_smooth(st, Vector3(side * 0.021, 1.618, 0.122), Vector3(0.013, 0.011, 0.014), 8, 4, skin.darkened(0.07))
		_ellipsoid_smooth(st, Vector3(side * 0.046, 1.670, 0.105), Vector3(0.025, 0.017, 0.014), 10, 6, Color(0.95, 0.93, 0.88))
		_ellipsoid_smooth(st, Vector3(side * 0.046, 1.669, 0.114), Vector3(0.011, 0.012, 0.007), 8, 4, EYE)
		_ellipsoid_smooth(st, Vector3(side * 0.046, 1.683, 0.106), Vector3(0.027, 0.007, 0.014), 10, 5, skin.darkened(0.10))
		_ellipsoid_smooth(st, Vector3(side * 0.066, 1.612, 0.086), Vector3(0.028, 0.020, 0.014), 8, 4,
			Color(0.86, 0.52, 0.44), Basis(Vector3.UP, side * 0.55))
		_ellipsoid_smooth(st, Vector3(side * 0.047, 1.702, 0.100), Vector3(0.030, 0.008, 0.011), 10, 4,
			hair.darkened(0.10), Basis(Vector3.FORWARD, side * 0.16))
		if variant != 2:
			_ellipsoid_smooth(st, Vector3(side * 0.113, 1.650, 0.004), Vector3(0.020, 0.036, 0.024), 10, 6, skin)
			_ellipsoid_smooth(st, Vector3(side * 0.121, 1.648, 0.006), Vector3(0.008, 0.020, 0.012), 8, 4, skin.darkened(0.12))
	_tube_smooth(st, [Vector3(-0.033, 1.575, 0.104), Vector3(-0.017, 1.567, 0.115), Vector3(0.0, 1.564, 0.120),
		Vector3(0.017, 1.567, 0.115), Vector3(0.033, 1.575, 0.104)], [0.006, 0.007, 0.007, 0.007, 0.006], 8,
		Color(0.48, 0.22, 0.18))
	_ellipsoid_smooth(st, Vector3(0.0, 1.555, 0.111), Vector3(0.019, 0.007, 0.010), 8, 4, Color(0.64, 0.37, 0.31))

	if variant == 0:
		# Волосы: затылок, виски, бакенбарды; усы; котелок с лентой.
		_ellipsoid_smooth(st, Vector3(0.0, 1.668, -0.034), Vector3(0.117, 0.104, 0.102), 18, 10, hair)
		_ellipsoid_smooth(st, Vector3(0.0, 1.585, -0.070), Vector3(0.086, 0.052, 0.050), 14, 7, hair)
		for side: float in [-1.0, 1.0]:
			_ellipsoid_smooth(st, Vector3(side * 0.106, 1.640, 0.034), Vector3(0.016, 0.046, 0.024), 10, 6, hair)
			_ellipsoid_smooth(st, Vector3(side * 0.108, 1.692, 0.022), Vector3(0.020, 0.040, 0.042), 10, 6, hair)
			_ellipsoid_smooth(st, Vector3(side * 0.030, 1.594, 0.114), Vector3(0.034, 0.013, 0.016), 10, 5,
				hair.darkened(0.05), Basis(Vector3.BACK, -side * 0.24))
		_lathe_smooth(st, Vector3(0.0, 1.700, 0.002), [
			Vector2(0.210, 0.0), Vector2(0.214, 0.010), Vector2(0.204, 0.020), Vector2(0.126, 0.030),
		], 26, hat, 1.0, true, false)
		_lathe_smooth(st, Vector3(0.0, 1.728, 0.002), [
			Vector2(0.126, 0.0), Vector2(0.131, 0.030), Vector2(0.133, 0.062),
			Vector2(0.124, 0.092), Vector2(0.096, 0.112), Vector2(0.054, 0.122), Vector2(0.0, 0.125),
		], 26, hat, 1.0, false, false)
		_torus_smooth(st, Vector3(0.0, 1.744, 0.002), 0.132, 0.132, 0.013, 22, 5, Color(0.15, 0.11, 0.09))
		_ellipsoid_smooth(st, Vector3(-0.128, 1.748, 0.024), Vector3(0.012, 0.018, 0.026), 8, 4, Color(0.15, 0.11, 0.09))
		_ellipsoid_smooth(st, Vector3(-0.134, 1.716, 0.022), Vector3(0.010, 0.032, 0.016), 8, 4, Color(0.17, 0.12, 0.10))
		# Портфель в левой руке.
		var bag_b := Basis(Vector3.UP, 0.10) * Basis(Vector3.BACK, 0.03)
		var bag_c := Vector3(-0.322, 0.672, 0.072)
		_box(st, bag_c, Vector3(0.080, 0.236, 0.258), leather.darkened(0.10), bag_b)
		_ellipsoid_smooth(st, bag_c + bag_b * Vector3(0.0, 0.066, 0.0), Vector3(0.052, 0.104, 0.138), 14, 7, leather, bag_b)
		_box(st, bag_c + bag_b * Vector3(-0.046, 0.024, 0.0), Vector3(0.012, 0.120, 0.032), leather.darkened(0.20), bag_b)
		_ellipsoid_smooth(st, bag_c + bag_b * Vector3(-0.054, -0.004, 0.0), Vector3(0.010, 0.018, 0.020), 8, 4, brass, bag_b)
		_tube_smooth(st, [bag_c + bag_b * Vector3(-0.006, 0.120, -0.062), Vector3(-0.298, 0.790, 0.012),
			Vector3(-0.288, 0.836, 0.040), Vector3(-0.286, 0.846, 0.066), Vector3(-0.288, 0.836, 0.092),
			Vector3(-0.298, 0.790, 0.122), bag_c + bag_b * Vector3(-0.006, 0.120, 0.066)],
			[0.012, 0.012, 0.011, 0.011, 0.011, 0.012, 0.012], 8, leather.darkened(0.14))
	elif variant == 1:
		# Волосы под картузом, усы и бородка прядями; картуз с козырьком; шарф.
		_ellipsoid_smooth(st, Vector3(0.0, 1.660, -0.040), Vector3(0.117, 0.100, 0.100), 18, 10, hair)
		_ellipsoid_smooth(st, Vector3(0.0, 1.575, -0.066), Vector3(0.088, 0.050, 0.052), 14, 7, hair)
		for side: float in [-1.0, 1.0]:
			_ellipsoid_smooth(st, Vector3(side * 0.106, 1.642, 0.032), Vector3(0.017, 0.048, 0.026), 10, 6, hair)
			_ellipsoid_smooth(st, Vector3(side * 0.032, 1.594, 0.112), Vector3(0.040, 0.015, 0.018), 10, 5,
				hair.darkened(0.05), Basis(Vector3.BACK, -side * 0.30))
		_ellipsoid_smooth(st, Vector3(0.0, 1.540, 0.068), Vector3(0.056, 0.046, 0.046), 16, 8, hair.darkened(0.06))
		_ellipsoid_smooth(st, Vector3(0.0, 1.505, 0.090), Vector3(0.030, 0.030, 0.030), 12, 6, hair.darkened(0.10))
		for side: float in [-1.0, 1.0]:
			_tube_smooth(st, [Vector3(side * 0.044, 1.532, 0.070), Vector3(side * 0.040, 1.500, 0.092),
				Vector3(side * 0.024, 1.478, 0.100)], [0.020, 0.016, 0.007], 8, hair.darkened(0.04))
		_lathe_smooth(st, Vector3(0.0, 1.686, 0.0), [
			Vector2(0.104, 0.0), Vector2(0.117, 0.016), Vector2(0.123, 0.040), Vector2(0.119, 0.056),
		], 26, hat.darkened(0.18), 1.0, false, false)
		_lathe_smooth(st, Vector3(0.0, 1.742, -0.006), [
			Vector2(0.121, 0.0), Vector2(0.150, 0.016), Vector2(0.162, 0.036), Vector2(0.148, 0.054),
			Vector2(0.092, 0.066), Vector2(0.0, 0.070),
		], 26, hat, 1.0, false, false)
		_ellipsoid_smooth(st, Vector3(0.0, 1.703, 0.144), Vector3(0.110, 0.011, 0.062), 22, 6, hat.darkened(0.30),
			Basis(Vector3.RIGHT, 0.10))
		_torus_smooth(st, Vector3(0.0, 1.700, -0.002), 0.122, 0.122, 0.010, 22, 5, hat.darkened(0.30))
		_ellipsoid_smooth(st, Vector3(0.0, 1.814, -0.006), Vector3(0.016, 0.010, 0.016), 10, 5, hat.darkened(0.25))
		_torus_smooth(st, Vector3(0.0, 1.492, 0.002), 0.130, 0.116, 0.038, 24, 6, scarf)
		_torus_smooth(st, Vector3(0.0, 1.520, 0.004), 0.106, 0.096, 0.026, 22, 5, scarf.darkened(0.12))
		_tube_smooth(st, [Vector3(-0.064, 1.458, 0.136), Vector3(-0.070, 1.380, 0.172),
			Vector3(-0.062, 1.285, 0.186), Vector3(-0.068, 1.185, 0.192)],
			[0.034, 0.036, 0.032, 0.020], 10, scarf)
		_tube_smooth(st, [Vector3(-0.110, 1.454, 0.112), Vector3(-0.114, 1.372, 0.150),
			Vector3(-0.106, 1.280, 0.164), Vector3(-0.110, 1.212, 0.168)],
			[0.032, 0.034, 0.030, 0.018], 10, scarf.darkened(0.14))
	else:
		# Платок с каймой и горошком, пучок волос; корзина с яблоками в правой руке.
		_ellipsoid_smooth(st, Vector3(0.0, 1.668, -0.036), Vector3(0.117, 0.104, 0.100), 18, 10, hair)
		_ellipsoid_smooth(st, Vector3(0.0, 1.585, -0.166), Vector3(0.048, 0.055, 0.040), 14, 7, hair)
		for side: float in [-1.0, 1.0]:
			_ellipsoid_smooth(st, Vector3(side * 0.101, 1.635, 0.050), Vector3(0.015, 0.044, 0.022), 10, 6, hair.darkened(0.06))
		_ellipsoid_smooth(st, Vector3(0.0, 1.664, -0.026), Vector3(0.135, 0.132, 0.130), 24, 13, hat)
		_ellipsoid_smooth(st, Vector3(0.0, 1.512, 0.100), Vector3(0.038, 0.034, 0.032), 12, 7, hat.darkened(0.06))
		for side: float in [-1.0, 1.0]:
			_ellipsoid_smooth(st, Vector3(side * 0.032, 1.490, 0.094), Vector3(0.036, 0.024, 0.022), 10, 6,
				hat.darkened(0.04), Basis(Vector3.FORWARD, side * 0.35))
		_tube_smooth(st, [Vector3(-0.128, 1.640, 0.010), Vector3(-0.110, 1.698, 0.046), Vector3(-0.076, 1.750, 0.042),
			Vector3(0.0, 1.768, 0.055), Vector3(0.076, 1.750, 0.042), Vector3(0.110, 1.698, 0.046), Vector3(0.128, 1.640, 0.010)],
			[0.009, 0.009, 0.009, 0.010, 0.009, 0.009, 0.009], 8, hat.darkened(0.24))
		for dp: Vector3 in [Vector3(0.0, 1.786, 0.022), Vector3(-0.060, 1.768, 0.027), Vector3(0.060, 1.768, 0.027),
				Vector3(-0.128, 1.700, -0.004), Vector3(0.128, 1.700, -0.004)]:
			_ellipsoid_smooth(st, dp, Vector3(0.011, 0.011, 0.009), 8, 3, cream,
				Basis(Vector3.UP, atan2(dp.x, dp.z - 0.03)))
		var wicker := Color(0.62, 0.47, 0.25)
		_drape_lathe(st, Vector3(0.345, 0.0, 0.085), [
			Vector3(0.484, 0.072, 0.072), Vector3(0.500, 0.092, 0.092), Vector3(0.550, 0.104, 0.104),
			Vector3(0.612, 0.108, 0.108), Vector3(0.638, 0.100, 0.100), Vector3(0.628, 0.090, 0.090),
		], 18, wicker, 0.0, 0.0, 0.0, 1.0, true, false)
		_torus_smooth(st, Vector3(0.345, 0.636, 0.085), 0.102, 0.102, 0.012, 18, 5, wicker.darkened(0.20))
		_tube_smooth(st, [Vector3(0.247, 0.638, 0.085), Vector3(0.264, 0.744, 0.078),
			Vector3(0.288, 0.836, 0.066), Vector3(0.402, 0.756, 0.078), Vector3(0.443, 0.638, 0.085)],
			[0.012, 0.011, 0.011, 0.012, 0.012], 8, wicker.darkened(0.10))
		_ellipsoid_smooth(st, Vector3(0.368, 0.622, 0.062), Vector3(0.032, 0.030, 0.032), 12, 7, Color(0.66, 0.20, 0.16))
		_ellipsoid_smooth(st, Vector3(0.320, 0.618, 0.104), Vector3(0.030, 0.028, 0.030), 12, 7, Color(0.72, 0.56, 0.24))
		_ellipsoid_smooth(st, Vector3(0.356, 0.626, 0.112), Vector3(0.030, 0.029, 0.030), 12, 7, Color(0.56, 0.58, 0.26))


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


# --- Мягкая ткань: драпировка со складками -------------------------------------

static func _fold_w(t: float, fold_top: float, fold_until: float) -> float:
	return lerpf(1.0, fold_top, clampf(t / maxf(fold_until, 0.001), 0.0, 1.0))


## Полуоси ткани вращения rows = [Vector3(y, rx, rz)] на высоте y.
static func _drape_r(rows: Array, y: float) -> Vector2:
	var n := rows.size()
	var first: Vector3 = rows[0]
	if y <= first.x:
		return Vector2(first.y, first.z)
	for i in n - 1:
		var a: Vector3 = rows[i]
		var b: Vector3 = rows[i + 1]
		if y <= b.x or i == n - 2:
			var f := clampf((y - a.x) / maxf(b.x - a.x, 0.0001), 0.0, 1.0)
			return Vector2(lerpf(a.y, b.y, f), lerpf(a.z, b.z, f))
	return Vector2(first.y, first.z)


## Точка на ткани вращения со складками cos(fold_count * угол) — та же формула,
## что у _drape_lathe/_drape_panel: по ней детали садятся точно на поверхность.
static func _drape_at(rows: Array, y: float, ang: float, fold_amp: float = 0.0,
		fold_count: float = 0.0, fold_top: float = 0.0, fold_until: float = 1.0,
		offset: float = 0.0) -> Vector3:
	var n := rows.size()
	var t := 0.0
	var r := _drape_r(rows, y)
	if y > (rows[0] as Vector3).x:
		for i in n - 1:
			var a: Vector3 = rows[i]
			var b: Vector3 = rows[i + 1]
			if y <= b.x or i == n - 2:
				t = (float(i) + clampf((y - a.x) / maxf(b.x - a.x, 0.0001), 0.0, 1.0)) / float(n - 1)
				break
	var m := 1.0 + fold_amp * _fold_w(t, fold_top, fold_until) * cos(fold_count * ang)
	return Vector3(sin(ang) * (r.x + offset) * m, y, cos(ang) * (r.y + offset) * m)


## Z передней поверхности ткани в точке (y, x) — для посадки поясов, прядей, планок.
static func _drape_z(rows: Array, y: float, x: float, fold_amp: float = 0.0,
		fold_count: float = 0.0, fold_top: float = 0.0, fold_until: float = 1.0,
		offset: float = 0.0) -> float:
	var r := _drape_r(rows, y)
	var ang := asin(clampf(x / maxf(r.x + offset, 0.001), -0.98, 0.98))
	return _drape_at(rows, y, ang, fold_amp, fold_count, fold_top, fold_until, offset).z


## Сетка точек ткани (grid[ряд][столбец]) в гладкие треугольники: нормали — по
## соседям, наружу от оси Y (wrap — замкнутое кольцо по столбцам).
static func _cloth_grid(st: SurfaceTool, grid: Array, color: Color, wrap: bool = false) -> void:
	var rows := grid.size()
	var cols := (grid[0] as Array).size()
	var normals: Array = []
	for r in rows:
		var row_n: Array[Vector3] = []
		var r0: int = maxi(r - 1, 0)
		var r1: int = mini(r + 1, rows - 1)
		for c in cols:
			var c0: int = (c - 1 + cols) % cols if wrap else maxi(c - 1, 0)
			var c1: int = (c + 1) % cols if wrap else mini(c + 1, cols - 1)
			var p: Vector3 = grid[r][c]
			var radial := Vector3(p.x, 0.0, p.z)
			var n := ((grid[r1][c] as Vector3) - (grid[r0][c] as Vector3)).cross(
				(grid[r][c1] as Vector3) - (grid[r][c0] as Vector3))
			if n.length_squared() < 1e-12:
				n = radial
			n = n.normalized()
			if radial.length_squared() > 1e-8 and n.dot(radial) < 0.0:
				n = -n
			row_n.append(n)
		normals.append(row_n)
	for r in rows - 1:
		for c in (cols if wrap else cols - 1):
			var c2: int = (c + 1) % cols
			var p00: Vector3 = grid[r][c]
			var p01: Vector3 = grid[r][c2]
			var p10: Vector3 = grid[r + 1][c]
			var p11: Vector3 = grid[r + 1][c2]
			_smooth_tri(st, p00, normals[r][c], p01, normals[r][c2], p11, normals[r + 1][c2], color)
			_smooth_tri(st, p00, normals[r][c], p11, normals[r + 1][c2], p10, normals[r + 1][c], color)


## Ткань вращения со складками: rows = [Vector3(y, rx, rz)]. Складки сильнее у
## нижнего ряда и гаснут к доле высоты fold_until.
static func _drape_lathe(st: SurfaceTool, origin: Vector3, rows: Array, segments: int,
		color: Color, fold_amp: float = 0.0, fold_count: float = 0.0,
		fold_top: float = 0.0, fold_until: float = 1.0,
		cap_bottom: bool = false, cap_top: bool = false) -> void:
	var grid: Array = []
	for r in rows.size():
		var row: Vector3 = rows[r]
		var amp := fold_amp * _fold_w(float(r) / float(maxi(rows.size() - 1, 1)), fold_top, fold_until)
		var line: Array[Vector3] = []
		for s in segments:
			var a := TAU * float(s) / float(segments)
			var m := 1.0 + amp * cos(fold_count * a)
			line.append(origin + Vector3(sin(a) * row.y * m, row.x, cos(a) * row.z * m))
		grid.append(line)
	_cloth_grid(st, grid, color, true)
	var first: Vector3 = rows[0]
	var last: Vector3 = rows[rows.size() - 1]
	if cap_bottom:
		_lathe_cap(st, origin, Vector2(first.y, first.x), segments, color, first.z / first.y, 1.0)
	if cap_top:
		_lathe_cap(st, origin, Vector2(last.y, last.x), segments, color, last.z / last.y, -1.0)


## Передняя панель ткани по дуге вокруг оси Y: rows = [Vector3(y, rx, rz)],
## half_angle — полуугол обхвата (0 — центр спереди +Z).
static func _drape_panel(st: SurfaceTool, rows: Array, half_angle: float, cols: int,
		color: Color, fold_amp: float = 0.0, fold_count: float = 0.0,
		fold_top: float = 0.0, fold_until: float = 1.0, z_off: float = 0.0,
		ang_off: float = 0.0) -> void:
	var grid: Array = []
	for r in rows.size():
		var row: Vector3 = rows[r]
		var amp := fold_amp * _fold_w(float(r) / float(maxi(rows.size() - 1, 1)), fold_top, fold_until)
		var line: Array[Vector3] = []
		for c in cols + 1:
			var ang := ang_off + lerpf(-half_angle, half_angle, float(c) / float(cols))
			var m := 1.0 + amp * cos(fold_count * ang)
			line.append(Vector3(sin(ang) * row.y * m, row.x, z_off + cos(ang) * row.z * m))
		grid.append(line)
	_cloth_grid(st, grid, color, false)


## Ботинок/сапог: подошва, каблук, округлый носок, голенище с манжетой.
## base — точка под щиколоткой на полу (y = 0).
static func _boot(st: SurfaceTool, base: Vector3, color: Color, shaft_top: float = 0.30,
		scale: float = 1.0) -> void:
	var sole := color.darkened(0.42)
	_ellipsoid_smooth(st, base + Vector3(0.0, 0.016, 0.055) * scale,
		Vector3(0.068, 0.016, 0.146) * scale, 14, 4, sole)
	_ellipsoid_smooth(st, base + Vector3(0.0, 0.034, -0.060) * scale,
		Vector3(0.054, 0.034, 0.050) * scale, 10, 4, sole.darkened(0.08))
	_ellipsoid_smooth(st, base + Vector3(0.0, 0.068, 0.058) * scale,
		Vector3(0.064, 0.060, 0.138) * scale, 16, 8, color)
	_lathe_smooth(st, base, [
		Vector2(0.058, 0.095), Vector2(0.062, 0.160), Vector2(0.066, 0.230),
		Vector2(0.071, shaft_top), Vector2(0.065, shaft_top + 0.020),
	], 14, color, 1.08, false, true)
