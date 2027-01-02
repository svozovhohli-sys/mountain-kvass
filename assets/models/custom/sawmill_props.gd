extends RefCounted
class_name SawmillProps
## Постройки и пропы лесопилки за западным тоннелем: навес с пилорамой,
## штабель-настил, поленницы, дровяные кучи и нерабочий грузовик с открытым
## капотом. Один меш с цветом в вершинах на проп (1 материал = 1 draw call) —
## та же техника, что у Phase2Props: её геометрические помощники и берём.

const P := preload("res://assets/models/custom/phase2_props.gd")

const WOOD := Color(0.50, 0.36, 0.21)
const WOOD_LIGHT := Color(0.68, 0.53, 0.33)
const WOOD_DARK := Color(0.30, 0.20, 0.12)
const BARK := Color(0.45, 0.29, 0.16)
const CUT := Color(0.84, 0.70, 0.46)
const ROOF := Color(0.28, 0.31, 0.27)
const ROOF_DARK := Color(0.21, 0.23, 0.20)
const STONE := Color(0.55, 0.53, 0.48)
const IRON := Color(0.28, 0.29, 0.31)
const STEEL := Color(0.62, 0.64, 0.66)
const GLASS := Color(0.10, 0.14, 0.17)
const SOOT := Color(0.08, 0.07, 0.07)
const VAN_BODY := Color(0.25, 0.35, 0.31)
const VAN_ROOF := Color(0.31, 0.42, 0.37)
const RUST := Color(0.46, 0.25, 0.15)
## Грузовик: шины, кремовые диски, тент, стекло, хром, фары и сиденье.
const VAN_TIRE := Color(0.10, 0.10, 0.11)
const VAN_RIM := Color(0.56, 0.50, 0.38)
const VAN_CANVAS := Color(0.62, 0.55, 0.40)
const VAN_GLASS := Color(0.20, 0.28, 0.32)
const VAN_CHROME := Color(0.70, 0.72, 0.72)
const VAN_LIGHT := Color(0.93, 0.86, 0.62)
const VAN_SEAT := Color(0.33, 0.22, 0.15)
const DIRT := Color(0.33, 0.27, 0.19)
const DIRT_LIGHT := Color(0.40, 0.33, 0.23)
const SAWDUST := Color(0.72, 0.60, 0.38)
const SAWDUST_DARK := Color(0.60, 0.48, 0.30)


## Двор лесопилки в мировых координатах (узел ставится в начало зоны):
## навес с пилорамой в (-198, 59), поленницы и полки досок вокруг.
static func build_yard() -> Node3D:
	var st: SurfaceTool = P._begin()
	_shed(st, Vector3(-198.0, 0.0, 59.0))
	# Настил-основание штабеля под навесом (южный пролёт здания, на каменном
	# полу: его верх 0.09) у (-198.3, 62.9): две подкладки вдоль X под брёвна,
	# которые кладёт SawmillStack.
	for pz in [61.6, 64.2]:
		P._box(st, Vector3(-198.3, 0.16, pz), Vector3(4.1, 0.14, 0.36), WOOD_DARK)
	# Полки готовых досок под навесом справа от пилорамы.
	for side in [-1.0, 1.0]:
		P._box(st, Vector3(-194.9, 0.55 + 0.16 * float(side + 1.0), 54.4),
			Vector3(0.12, 0.10, 1.7), WOOD_DARK)
	for i in 7:
		P._box(st, Vector3(-194.9, 0.12 + 0.07 * float(i), 54.4 + 0.06 * float(i % 3)),
			Vector3(0.16, 0.06, 1.8), CUT if i % 2 == 0 else WOOD_LIGHT)
	# Поленницы-брёвна вдоль стены навеса и у дороги.
	_log_row(st, Vector3(-202.2, 0.0, 55.0), Vector3(0.0, 0.0, 1.0), 5, 3)
	_log_row(st, Vector3(-202.2, 0.0, 62.0), Vector3(0.0, 0.0, 1.0), 4, 3)
	_log_row(st, Vector3(-180.0, 0.0, 51.0), Vector3(1.0, 0.0, 0.0), 5, 2)
	_log_row(st, Vector3(-152.0, 0.0, 72.0), Vector3(0.0, 0.0, 1.0), 4, 2)
	# Пни и козлы-подставки у въезда во двор.
	for stump in [Vector3(-171.0, 0.0, 52.0), Vector3(-176.5, 0.0, 53.5),
			Vector3(-165.5, 0.0, 74.0), Vector3(-158.0, 0.0, 68.5)]:
		P._prism(st, stump + Vector3(0.0, 0.0, 0.0), stump + Vector3(0.0, 0.55, 0.0),
			Vector2(0.42, 0.42), Vector2(0.36, 0.36), 9, BARK)
		P._prism(st, stump + Vector3(0.0, 0.55, 0.0), stump + Vector3(0.0, 0.57, 0.0),
			Vector2(0.35, 0.35), Vector2(0.35, 0.35), 9, CUT)
	# Поленница дров под навесом (короткие чурочки).
	for i in 3:
		for j in 3:
			P._box(st, Vector3(-190.9, 0.13 + 0.2 * float(j), 63.5 + 0.26 * float(i)),
				Vector3(1.6, 0.18, 0.22), WOOD_LIGHT if (i + j) % 2 == 0 else WOOD)
	_yard_ground(st)
	return P._finish(st, "SawmillYard")


## Земля двора: утоптанные площадки (тонкие плиты на разной высоте 0.010–0.016,
## без z-fighting с травой и дорогой), опилки у пилорамы, щепа, бочка с водой.
static func _yard_ground(st: SurfaceTool) -> void:
	P._box(st, Vector3(-197.2, 0.005, 59.2), Vector3(10.4, 0.010, 13.6), DIRT)
	P._box(st, Vector3(-186.2, 0.006, 61.6), Vector3(11.6, 0.012, 14.6), DIRT_LIGHT)
	P._box(st, Vector3(-176.8, 0.004, 66.4), Vector3(9.2, 0.008, 8.6), DIRT)
	P._box(st, Vector3(-169.0, 0.006, 64.0), Vector3(9.0, 0.012, 12.8), DIRT_LIGHT)
	# Площадка под парник у дороги (северная обочина, x ~ -171.5, z ~ 50.5).
	P._box(st, Vector3(-171.5, 0.004, 50.8), Vector3(5.4, 0.008, 8.4), DIRT)
	# Опилки: конус под навесом у пилорамы и поменьше — у штабеля.
	P._prism(st, Vector3(-190.2, 0.012, 65.0), Vector3(-190.2, 0.52, 65.0),
		Vector2(1.15, 0.95), Vector2(0.10, 0.08), 12, SAWDUST)
	P._prism(st, Vector3(-191.7, 0.012, 64.3), Vector3(-191.7, 0.26, 64.3),
		Vector2(0.60, 0.50), Vector2(0.06, 0.05), 9, SAWDUST_DARK)
	# Щепа и обрезки досок вокруг опилочной кучи.
	for i in 9:
		var cx := -190.9 - float(i % 3) * 0.55 + float(i % 2) * 0.25
		var cz := 62.6 + float((i * 7) % 9) * 0.42
		P._box(st, Vector3(cx, 0.02, cz), Vector3(0.20, 0.02, 0.07),
			SAWDUST if i % 2 == 0 else SAWDUST_DARK, Basis(Vector3.UP, float(i) * 0.7))
	# Бочка с водой у края навеса.
	P._prism(st, Vector3(-192.6, 0.012, 52.6), Vector3(-192.6, 0.86, 52.6),
		Vector2(0.30, 0.30), Vector2(0.34, 0.34), 12, WOOD)
	for ring_y: float in [0.18, 0.72]:
		P._prism(st, Vector3(-192.6, ring_y, 52.6), Vector3(-192.6, ring_y + 0.06, 52.6),
			Vector2(0.35, 0.35), Vector2(0.35, 0.35), 12, IRON)
	P._prism(st, Vector3(-192.6, 0.855, 52.6), Vector3(-192.6, 0.868, 52.6),
		Vector2(0.30, 0.30), Vector2(0.30, 0.30), 12, Color(0.30, 0.42, 0.48))


## Несущий каркас, кровля и станок-пилорама навеса. Начало — центр пола навеса.
static func _shed(st: SurfaceTool, c: Vector3) -> void:
	# Каменная плита пола (верх на 0.09).
	P._box(st, c + Vector3(0.0, 0.045, 0.0), Vector3(8.4, 0.09, 11.6), STONE)
	P._box(st, c + Vector3(0.0, 0.035, 0.0), Vector3(8.6, 0.07, 11.8), IRON)
	# Передние (восточные) и задние стойки на каменных подушках.
	for px in [-3.8, 3.8]:
		for pz in [-5.2, 0.0, 5.2]:
			var bottom := c + Vector3(px, 0.09, pz)
			P._box(st, bottom + Vector3(0.0, 0.12, 0.0), Vector3(0.44, 0.24, 0.44), STONE)
			P._box(st, bottom + Vector3(0.0, 0.24 + 1.72, 0.0), Vector3(0.26, 3.44, 0.26), WOOD_DARK)
	# Прогоны по верху стоек (вдоль Z) и поперечные балки.
	for px in [-3.8, 3.8]:
		P._box(st, c + Vector3(px, 3.62, 0.0), Vector3(0.24, 0.22, 11.4), WOOD_DARK)
	for pz in [-5.2, 0.0, 5.2]:
		P._box(st, c + Vector3(0.0, 3.82, pz), Vector3(8.8, 0.2, 0.24), WOOD)
	# Двускатная кровля: конёк вдоль Z на высоте 5.2, свесы на 3.5.
	var pitch := atan2(1.7, 4.5)
	var slope_len := sqrt(4.5 * 4.5 + 1.7 * 1.7)
	for side in [-1.0, 1.0]:
		var basis := Basis(Vector3.BACK, -float(side) * pitch)
		var center := c + Vector3(float(side) * 2.25, 4.36, 0.0)
		P._box(st, center, Vector3(slope_len + 0.3, 0.16, 12.4), ROOF_DARK, basis)
		# Светлые доски обрешётки поверх ската — читаемый ритм кровли.
		for k in 6:
			var along := (float(k) - 2.5) * 0.78
			var strip := Vector3(float(side) * cos(pitch) * along,
				-sin(pitch) * along + 0.09, 0.0)
			P._box(st, center + basis * strip, Vector3(0.12, 0.06, 12.42), ROOF, basis)
	# Конёк и флюгер-флажок.
	P._box(st, c + Vector3(0.0, 5.36, 0.0), Vector3(0.34, 0.22, 12.5), WOOD_DARK)
	P._box(st, c + Vector3(0.0, 5.95, 0.0), Vector3(0.08, 1.1, 0.08), IRON)
	P._box(st, c + Vector3(0.0, 6.3, 0.42), Vector3(0.03, 0.45, 0.9), RUST)
	# Станок-пилорама: станина, стол, бревно и вертикальная пила в раме.
	_sawmill_machine(st, c + Vector3(0.6, 0.09, 0.0))


## Пилорама: деревянный стол на ножках, бревно вдоль Z, рама с полотном.
static func _sawmill_machine(st: SurfaceTool, base: Vector3) -> void:
	# Станина.
	P._box(st, base + Vector3(0.0, 0.12, 0.0), Vector3(3.8, 0.24, 2.4), WOOD_DARK)
	# Ножки стола и столешница из трёх досок.
	for x in [-1.6, 1.6]:
		for z in [-1.0, 1.0]:
			P._box(st, base + Vector3(x, 0.55, z), Vector3(0.2, 0.9, 0.2), WOOD_DARK)
	for i in 3:
		P._box(st, base + Vector3(-0.9 + 0.9 * float(i), 1.03, 0.0), Vector3(0.82, 0.1, 2.3), WOOD)
	# Бревно на столе вдоль Z (лежит на роликах).
	for z in [-0.7, 0.0, 0.7]:
		P._prism(st, base + Vector3(0.15, 1.13, z - 0.05), base + Vector3(0.15, 1.13, z + 0.05),
			Vector2(0.12, 0.12), Vector2(0.12, 0.12), 8, STEEL)
	P._prism(st, base + Vector3(0.15, 1.44, -1.35), base + Vector3(0.15, 1.44, 1.3),
		Vector2(0.3, 0.3), Vector2(0.28, 0.28), 10, BARK)
	P._prism(st, base + Vector3(0.15, 1.44, -1.37), base + Vector3(0.15, 1.44, -1.35),
		Vector2(0.29, 0.29), Vector2(0.29, 0.29), 10, CUT)
	# Рама пилы: две стойки, верхняя перекладина, полотно и ворот-маховик.
	for z in [-0.95, 0.95]:
		P._box(st, base + Vector3(0.15, 2.1, z), Vector3(0.2, 2.0, 0.2), WOOD_DARK)
	P._box(st, base + Vector3(0.15, 3.12, 0.0), Vector3(0.24, 0.22, 2.3), WOOD_DARK)
	P._box(st, base + Vector3(0.15, 2.52, 0.0), Vector3(0.05, 0.86, 1.4), STEEL)
	P._box(st, base + Vector3(0.15, 2.06, 0.0), Vector3(0.07, 0.08, 1.46), IRON)
	# Маховик привода сбоку станины (диск в плоскости XY, ось Z).
	P._prism(st, base + Vector3(-1.95, 0.72, 0.0), base + Vector3(-1.83, 0.72, 0.0),
		Vector2(0.62, 0.62), Vector2(0.62, 0.62), 14, IRON)
	P._prism(st, base + Vector3(-1.98, 0.72, 0.0), base + Vector3(-1.95, 0.72, 0.0),
		Vector2(0.5, 0.5), Vector2(0.5, 0.5), 14, RUST)
	P._prism(st, base + Vector3(-2.02, 0.72, 0.0), base + Vector3(-1.98, 0.72, 0.0),
		Vector2(0.12, 0.12), Vector2(0.12, 0.12), 8, STEEL)


## Ряд брёвен-колод: count штук вдоль axis от start, layers ярусами.
static func _log_row(st: SurfaceTool, start: Vector3, axis: Vector3, count: int, layers: int) -> void:
	var dir := axis.normalized()
	var half := 1.5
	for layer in layers:
		var n := count - layer
		for i in n:
			var at := start + dir * (float(i) + 0.5 * float(layer)) * 0.64 + Vector3(0.0, 0.3 + 0.52 * float(layer), 0.0)
			P._prism(st, at - dir * half, at + dir * half,
				Vector2(0.3, 0.3), Vector2(0.3, 0.3), 9, BARK)
			P._prism(st, at + dir * half, at + dir * (half + 0.02),
				Vector2(0.29, 0.29), Vector2(0.29, 0.29), 9, CUT)


## Старый грузовик с лесопилки (портрет ГАЗ-51 / ЗИС-5): кабина с
## двухстворчатым лобовым стеклом, открытый капот с пустым моторным отсеком,
## деревянная платформа в железной обвязке, колёса с шинами и ступицами,
## крылья, фары, ржавчина. Начало — центр на земле; перед (кабина) смотрит
## в -X, кузов в +X. Один меш с цветом в вершинах (1 draw call).
static func build_van_wreck() -> Node3D:
	var st: SurfaceTool = P._begin()
	var body := VAN_BODY
	var body_hi := VAN_ROOF
	var body_dk := body.darkened(0.20)
	var iron := IRON
	var steel := STEEL
	var rust := RUST

	# --- Рама, оси, рессоры, бак и глушитель ---------------------------------
	for z in [-0.40, 0.40]:
		P._box(st, Vector3(0.08, 0.62, z), Vector3(4.62, 0.16, 0.09), iron)
	for x in [-2.18, -1.20, 0.0, 1.30, 2.40]:
		P._box(st, Vector3(x, 0.62, 0.0), Vector3(0.09, 0.13, 0.82), iron)
	P._prism(st, Vector3(-1.62, 0.46, -0.86), Vector3(-1.62, 0.46, 0.86),
		Vector2(0.05, 0.05), Vector2(0.05, 0.05), 8, iron)
	P._prism(st, Vector3(1.52, 0.46, -1.10), Vector3(1.52, 0.46, 1.10),
		Vector2(0.07, 0.07), Vector2(0.07, 0.07), 10, iron)
	P._ellipsoid_smooth(st, Vector3(1.52, 0.46, 0.0), Vector3(0.21, 0.19, 0.17), 12, 6, iron)
	for ax in [-1.62, 1.52]:
		for z in [-0.66, 0.66]:
			P._box(st, Vector3(ax, 0.60, z), Vector3(0.86, 0.05, 0.08), iron.darkened(0.1))
			P._box(st, Vector3(ax, 0.66, z), Vector3(0.56, 0.04, 0.07), iron)
	# Глушитель с выхлопной трубой по правому борту.
	P._prism(st, Vector3(0.55, 0.50, -0.58), Vector3(1.15, 0.50, -0.58),
		Vector2(0.095, 0.095), Vector2(0.095, 0.095), 10, rust.darkened(0.1))
	P._prism(st, Vector3(1.15, 0.50, -0.58), Vector3(2.46, 0.50, -0.58),
		Vector2(0.04, 0.04), Vector2(0.04, 0.04), 8, rust)
	# Бензобак с хомутами по левому борту (тёмный, запылённый).
	P._prism(st, Vector3(-0.55, 0.64, 0.62), Vector3(0.28, 0.64, 0.62),
		Vector2(0.19, 0.19), Vector2(0.19, 0.19), 12, steel.darkened(0.46))
	for sx in [-0.36, 0.10]:
		P._box(st, Vector3(sx, 0.64, 0.62), Vector3(0.05, 0.43, 0.42), iron)

	# --- Колёса: передние одиночные, задние спарки ---------------------------
	for side in [-1.0, 1.0]:
		_truck_wheel(st, Vector3(-1.62, 0.46, side * 0.84), 0.46, 0.14, side, true)
		_truck_wheel(st, Vector3(1.52, 0.46, side * 0.71), 0.46, 0.12, side, false)
		_truck_wheel(st, Vector3(1.52, 0.46, side * 0.96), 0.46, 0.125, side, true)

	# --- Крылья и подножки ---------------------------------------------------
	for side in [-1.0, 1.0]:
		_fender_arc(st, Vector3(-1.62, 0.54, side * 0.87), 0.58, 0.38, -8.0, 188.0, 10, 0.055, body)
		P._box(st, Vector3(-0.88, 0.72, side * 0.97), Vector3(1.16, 0.05, 0.24), iron)
		for sx in [-1.38, -0.38]:
			P._box(st, Vector3(sx, 0.68, side * 0.90), Vector3(0.06, 0.10, 0.16), iron.darkened(0.1))
		# Задние дуги-брызговики над спаркой: только верхняя дуга (45°..135°),
		# концы лежат у пола кузова и не торчат вниз «палками».
		_fender_arc(st, Vector3(1.52, 0.54, side * 0.90), 0.52, 0.52, 45.0, 135.0, 5, 0.05, body_dk)

	# --- Кабина --------------------------------------------------------------
	# Низ кабины, поясок-молдинг, задняя стенка с окошком.
	P._box(st, Vector3(-0.90, 1.13, 0.0), Vector3(1.14, 0.58, 1.74), body)
	P._box(st, Vector3(-0.90, 1.41, 0.0), Vector3(1.17, 0.055, 1.78), body_hi)
	P._box(st, Vector3(-0.36, 1.60, 0.0), Vector3(0.07, 0.40, 1.74), body)
	P._box(st, Vector3(-0.318, 1.62, 0.0), Vector3(0.02, 0.24, 0.92), VAN_GLASS)
	# Крыша: плита с округлым колпаком и козырьком над лобовым стеклом.
	P._box(st, Vector3(-0.88, 1.81, 0.0), Vector3(1.24, 0.075, 1.80), body_hi)
	P._ellipsoid_smooth(st, Vector3(-0.88, 1.815, 0.0), Vector3(0.62, 0.062, 0.90), 18, 6, body_hi)
	P._box(st, Vector3(-1.46, 1.79, 0.0), Vector3(0.14, 0.075, 1.78), body_hi)
	# Передние стойки, центральная стойка и рама лобового стекла.
	for side in [-1.0, 1.0]:
		P._box(st, Vector3(-1.45, 1.60, side * 0.82), Vector3(0.10, 0.40, 0.11), body)
	P._box(st, Vector3(-1.475, 1.60, 0.0), Vector3(0.05, 0.38, 0.075), body)
	P._box(st, Vector3(-1.47, 1.425, 0.0), Vector3(0.075, 0.055, 1.76), body_hi)
	# Двухстворчатое лобовое стекло (две тёмные створки в раме) с бликом неба.
	for side in [-1.0, 1.0]:
		P._box(st, Vector3(-1.478, 1.60, side * 0.405), Vector3(0.022, 0.33, 0.70), VAN_GLASS)
		P._box(st, Vector3(-1.4915, 1.68, side * 0.405), Vector3(0.005, 0.04, 0.62), Color(0.46, 0.58, 0.64))
	# Боковые окна с бликом, швы дверей, ручки, зеркало.
	for side in [-1.0, 1.0]:
		P._box(st, Vector3(-0.88, 1.60, side * 0.872), Vector3(0.72, 0.33, 0.022), VAN_GLASS)
		P._box(st, Vector3(-0.88, 1.68, side * 0.8855), Vector3(0.62, 0.04, 0.005), Color(0.46, 0.58, 0.64))
		for sx in [-1.20, -0.50]:
			P._box(st, Vector3(sx, 1.29, side * 0.874), Vector3(0.022, 0.92, 0.012), body_dk)
		P._box(st, Vector3(-0.62, 1.27, side * 0.885), Vector3(0.14, 0.035, 0.03), steel)
		P._box(st, Vector3(-1.20, 1.13, side * 0.874), Vector3(0.02, 0.02, 0.02), body_dk)
	# Зеркало на кронштейне (слева).
	P._prism(st, Vector3(-1.38, 1.62, 0.88), Vector3(-1.46, 1.68, 1.04),
		Vector2(0.018, 0.018), Vector2(0.018, 0.018), 6, iron)
	P._box(st, Vector3(-1.47, 1.69, 1.06), Vector3(0.035, 0.20, 0.13), iron)
	# Салон: тёмная задняя стенка, сиденье, торпедо, баранка и колонка.
	P._box(st, Vector3(-0.49, 1.58, 0.0), Vector3(0.28, 0.42, 1.56), SOOT)
	P._box(st, Vector3(-0.70, 1.56, 0.0), Vector3(0.10, 0.38, 1.24), VAN_SEAT)
	P._box(st, Vector3(-1.36, 1.46, 0.0), Vector3(0.16, 0.10, 1.56), SOOT)
	P._prism(st, Vector3(-1.14, 1.52, 0.40), Vector3(-1.155, 1.52, 0.40),
		Vector2(0.165, 0.165), Vector2(0.165, 0.165), 14, SOOT)
	P._prism(st, Vector3(-1.37, 1.37, 0.40), Vector3(-1.155, 1.52, 0.40),
		Vector2(0.028, 0.028), Vector2(0.028, 0.028), 6, iron)

	# --- Моторный отсек и открытый капот -------------------------------------
	# Пустая тёмная ниша (двигателя нет), стенки отсека, радиатор с решёткой.
	P._box(st, Vector3(-1.86, 1.10, 0.0), Vector3(0.74, 0.36, 1.06), SOOT)
	for z in [-0.56, 0.56]:
		P._box(st, Vector3(-1.86, 1.18, z), Vector3(0.76, 0.34, 0.08), body)
	P._box(st, Vector3(-2.26, 1.12, 0.0), Vector3(0.10, 0.50, 1.16), body)
	# Пустые крепления на дне отсека: подушки мотора, патрубок, полка АКБ.
	for z in [-0.30, 0.30]:
		P._box(st, Vector3(-1.74, 1.30, z), Vector3(0.09, 0.08, 0.10), steel.darkened(0.3))
	P._prism(st, Vector3(-2.20, 1.30, 0.28), Vector3(-2.02, 1.325, 0.28),
		Vector2(0.045, 0.045), Vector2(0.045, 0.045), 8, SOOT.lightened(0.16))
	P._box(st, Vector3(-1.62, 1.295, -0.36), Vector3(0.26, 0.03, 0.19), steel.darkened(0.35))
	# Решётка радиатора: тёмная пасть, вертикальные прутья, хром-окантовка.
	P._box(st, Vector3(-2.315, 1.12, 0.0), Vector3(0.045, 0.38, 0.86), SOOT)
	for i in 7:
		P._box(st, Vector3(-2.34, 1.12, -0.36 + 0.12 * float(i)),
			Vector3(0.035, 0.38, 0.045), steel.darkened(0.15))
	P._box(st, Vector3(-2.345, 1.31, 0.0), Vector3(0.05, 0.035, 0.90), steel)
	P._box(st, Vector3(-2.345, 0.93, 0.0), Vector3(0.05, 0.035, 0.90), steel)
	for z in [-0.43, 0.43]:
		P._box(st, Vector3(-2.345, 1.12, z), Vector3(0.05, 0.42, 0.04), steel)
	P._prism(st, Vector3(-2.255, 1.36, 0.0), Vector3(-2.255, 1.43, 0.0),
		Vector2(0.055, 0.055), Vector2(0.045, 0.045), 10, steel)
	# Капот поднят: шарнир у кабины, передняя кромка вверх (~58°), с рёбром.
	var hood_angle := deg_to_rad(58.0)
	var hood_dir := Vector3(-cos(hood_angle), sin(hood_angle), 0.0)
	var hood_basis := Basis(Vector3.BACK, PI - hood_angle)
	var hood_center := Vector3(-1.49, 1.38, 0.0) + hood_dir * 0.43
	P._box(st, hood_center, Vector3(0.86, 0.075, 1.22), body_hi, hood_basis)
	P._box(st, hood_center - hood_basis * Vector3(0.0, 0.055, 0.0),
		Vector3(0.80, 0.035, 0.10), body_hi.lightened(0.08), hood_basis)
	P._box(st, hood_center - hood_basis * Vector3(0.0, 0.04, 0.40),
		Vector3(0.80, 0.03, 0.05), body_dk, hood_basis)
	P._box(st, hood_center - hood_basis * Vector3(0.0, 0.04, -0.40),
		Vector3(0.80, 0.03, 0.05), body_dk, hood_basis)
	# Рёбра жёсткости на изнанке капота (видны спереди, когда капот поднят).
	for hz in [-0.48, 0.0, 0.48]:
		P._box(st, hood_center + hood_basis * Vector3(0.0, 0.045, hz),
			Vector3(0.84, 0.03, 0.06), body_dk, hood_basis)
	P._box(st, hood_center + hood_basis * Vector3(0.0, 0.05, 0.0),
		Vector3(0.05, 0.03, 1.16), body_dk, hood_basis)
	# Стойка-подпорка капота и крючки-замки по бокам.
	P._prism(st, Vector3(-2.08, 1.32, 0.50), Vector3(-1.84, 1.65, 0.44),
		Vector2(0.02, 0.02), Vector2(0.02, 0.02), 6, steel)
	for side in [-1.0, 1.0]:
		P._box(st, Vector3(-1.56, 1.26, side * 0.61), Vector3(0.05, 0.10, 0.05), steel.darkened(0.2))

	# --- Фары на крыльях и передний бампер -----------------------------------
	for side in [-1.0, 1.0]:
		var lamp := Vector3(-1.98, 1.23, side * 0.72)
		P._prism(st, lamp, lamp + Vector3(-0.10, 0.0, 0.0),
			Vector2(0.115, 0.115), Vector2(0.135, 0.135), 12, steel.darkened(0.28))
		P._prism(st, lamp + Vector3(-0.10, 0.0, 0.0), lamp + Vector3(-0.115, 0.0, 0.0),
			Vector2(0.125, 0.125), Vector2(0.120, 0.120), 12, VAN_CHROME)
		P._prism(st, lamp + Vector3(-0.115, 0.0, 0.0), lamp + Vector3(-0.13, 0.0, 0.0),
			Vector2(0.105, 0.105), Vector2(0.095, 0.095), 12, VAN_LIGHT)
		P._prism(st, Vector3(-1.98, 1.00, side * 0.72), Vector3(-1.98, 1.14, side * 0.72),
			Vector2(0.035, 0.035), Vector2(0.035, 0.035), 6, steel.darkened(0.3))
	P._box(st, Vector3(-2.44, 0.60, 0.0), Vector3(0.09, 0.16, 1.72), steel.darkened(0.12))
	for z in [-0.52, 0.52]:
		P._box(st, Vector3(-2.34, 0.62, z), Vector3(0.22, 0.06, 0.08), iron)

	# --- Деревянный кузов-платформа ------------------------------------------
	for z in [-0.72, 0.0, 0.72]:
		P._box(st, Vector3(1.19, 0.985, z), Vector3(2.54, 0.07, 0.10), iron)
	for i in 6:
		var pz := -0.775 + 0.31 * float(i)
		P._box(st, Vector3(1.19, 1.045, pz), Vector3(2.52, 0.05, 0.30),
			WOOD_LIGHT if i % 2 == 0 else WOOD)
	# Борта: два ряда досок, железные стойки и обвязка поверху.
	for side in [-1.0, 1.0]:
		P._box(st, Vector3(1.19, 1.20, side * 0.945), Vector3(2.52, 0.24, 0.045), WOOD_LIGHT)
		P._box(st, Vector3(1.19, 1.445, side * 0.945), Vector3(2.52, 0.22, 0.045), WOOD)
		P._box(st, Vector3(1.19, 1.33, side * 0.928), Vector3(2.52, 0.04, 0.02), iron)
		for sx in [0.14, 1.19, 2.36]:
			P._box(st, Vector3(sx, 1.38, side * 0.975), Vector3(0.07, 0.64, 0.035), iron)
		P._box(st, Vector3(1.19, 1.565, side * 0.95), Vector3(2.56, 0.035, 0.06), iron.darkened(0.05))
	# Передний щит за кабиной и задний борт.
	for y in [1.22, 1.46]:
		P._box(st, Vector3(-0.075, y, 0.0), Vector3(0.05, 0.24, 1.86),
			WOOD if y > 1.3 else WOOD_LIGHT)
	for z in [-0.92, -0.31, 0.31, 0.92]:
		P._box(st, Vector3(-0.10, 1.44, z), Vector3(0.06, 0.78, 0.07), iron)
	P._box(st, Vector3(-0.10, 1.83, 0.0), Vector3(0.06, 0.035, 1.90), iron.darkened(0.05))
	for y in [1.21, 1.45]:
		P._box(st, Vector3(2.485, y, 0.0), Vector3(0.045, 0.22, 1.84),
			WOOD_LIGHT if y < 1.3 else WOOD)
	for z in [-0.90, 0.0, 0.90]:
		P._box(st, Vector3(2.505, 1.42, z), Vector3(0.035, 0.72, 0.07), iron)
	P._box(st, Vector3(2.505, 1.80, 0.0), Vector3(0.035, 0.035, 1.88), iron.darkened(0.05))
	# Задние фонари, бампер и серьга прицепа.
	for side in [-1.0, 1.0]:
		P._box(st, Vector3(2.55, 0.86, side * 0.80), Vector3(0.05, 0.10, 0.09), Color(0.72, 0.17, 0.14))
	P._box(st, Vector3(2.55, 0.60, 0.0), Vector3(0.08, 0.13, 1.66), iron.darkened(0.05))
	P._box(st, Vector3(2.62, 0.55, 0.0), Vector3(0.12, 0.05, 0.07), steel.darkened(0.2))
	# Поклажа в кузове: пара досок, ящик в обвязке и скатанный тент.
	P._box(st, Vector3(1.42, 1.10, -0.28), Vector3(1.90, 0.045, 0.24), WOOD_LIGHT,
		Basis(Vector3.UP, deg_to_rad(9.0)))
	P._box(st, Vector3(1.24, 1.15, 0.10), Vector3(1.60, 0.045, 0.22), WOOD,
		Basis(Vector3.UP, deg_to_rad(-6.0)))
	P._box(st, Vector3(1.94, 1.31, 0.44), Vector3(0.56, 0.44, 0.46), WOOD_LIGHT)
	for by in [1.12, 1.50]:
		P._box(st, Vector3(1.94, by, 0.44), Vector3(0.60, 0.05, 0.50), WOOD_DARK)
	P._prism(st, Vector3(0.30, 1.185, -0.58), Vector3(1.14, 1.185, -0.58),
		Vector2(0.105, 0.105), Vector2(0.105, 0.105), 10, VAN_CANVAS)
	for bx in [0.50, 0.94]:
		P._prism(st, Vector3(bx - 0.03, 1.185, -0.58), Vector3(bx + 0.03, 1.185, -0.58),
			Vector2(0.113, 0.113), Vector2(0.113, 0.113), 10, WOOD_DARK)

	# --- Ржавчина и потёртости -----------------------------------------------
	# Плоские полосы ржавчины у нижней кромки дверей: тонкие коробки вплотную к
	# борту (выступ 5 мм), без выпуклых пятен-«наростов» на двери.
	var zr := 0.8725
	P._box(st, Vector3(-1.02, 0.885, zr), Vector3(0.30, 0.030, 0.006), rust.darkened(0.22))
	P._box(st, Vector3(-0.74, 0.905, zr), Vector3(0.12, 0.020, 0.006), rust.darkened(0.28))
	P._box(st, Vector3(-0.62, 1.02, zr), Vector3(0.05, 0.10, 0.006), rust.darkened(0.30))
	P._box(st, Vector3(-0.96, 0.90, -zr), Vector3(0.24, 0.026, 0.006), rust.darkened(0.24))
	P._box(st, Vector3(-1.30, 0.96, -zr), Vector3(0.07, 0.07, 0.006), rust.darkened(0.30))
	return P._finish(st, "VanWreck")


## Гладкое тело вращения вокруг оси Z в точке center: профиль из Vector2(радиус, z).
static func _lathe_z(st: SurfaceTool, center: Vector3, profile: Array, segments: int, color: Color) -> void:
	for i in profile.size() - 1:
		var p: Vector2 = profile[i]
		var q: Vector2 = profile[i + 1]
		var slope := Vector2(q.y - p.y, p.x - q.x).normalized()
		for s in segments:
			var a0 := TAU * float(s) / float(segments)
			var a1 := TAU * float(s + 1) / float(segments)
			var p0 := center + Vector3(sin(a0) * p.x, cos(a0) * p.x, p.y)
			var p1 := center + Vector3(sin(a1) * p.x, cos(a1) * p.x, p.y)
			var q0 := center + Vector3(sin(a0) * q.x, cos(a0) * q.x, q.y)
			var q1 := center + Vector3(sin(a1) * q.x, cos(a1) * q.x, q.y)
			var n_p0 := Vector3(sin(a0) * slope.x, cos(a0) * slope.x, slope.y).normalized()
			var n_p1 := Vector3(sin(a1) * slope.x, cos(a1) * slope.x, slope.y).normalized()
			P._smooth_tri(st, p0, n_p0, p1, n_p1, q1, n_p1, color)
			P._smooth_tri(st, p0, n_p0, q1, n_p1, q0, n_p0, color)


## Колесо грузовика (ось Z): шина с округлыми плечиками, кремовый диск с
## выпуклой ступицей и колпаком; на внешней стороне — колпак и 5 гаек.
## side — знак стороны колеса (+1/-1, куда смотрит наружу); show_hub — колпак.
static func _truck_wheel(st: SurfaceTool, center: Vector3, radius: float, hw: float,
		side: float, show_hub: bool) -> void:
	var tire_profile: Array = [
		Vector2(radius * 0.58, -hw), Vector2(radius * 0.90, -hw),
		Vector2(radius * 0.975, -hw * 0.80), Vector2(radius, -hw * 0.55),
		Vector2(radius, hw * 0.55), Vector2(radius * 0.975, hw * 0.80),
		Vector2(radius * 0.90, hw), Vector2(radius * 0.58, hw),
	]
	_lathe_z(st, center, tire_profile, 16, VAN_TIRE)
	for s in [-1.0, 1.0]:
		var rim_profile: Array = [
			Vector2(radius * 0.60, s * hw * 0.50), Vector2(radius * 0.61, s * hw * 0.72),
			Vector2(radius * 0.44, s * hw * 0.88), Vector2(radius * 0.26, s * hw * 0.95),
			Vector2(radius * 0.10, s * hw * 0.985),
		]
		if s < 0.0:
			rim_profile.reverse()
		_lathe_z(st, center, rim_profile, 16, VAN_RIM)
	if not show_hub:
		return
	var hub_profile: Array = [
		Vector2(radius * 0.15, side * hw * 0.86), Vector2(radius * 0.16, side * hw * 1.02),
		Vector2(radius * 0.10, side * hw * 1.15), Vector2(0.0, side * hw * 1.18),
	]
	if side < 0.0:
		hub_profile.reverse()
	_lathe_z(st, center, hub_profile, 10, VAN_CHROME)
	for k in 5:
		var ang := TAU * float(k) / 5.0 + 0.3
		var lug := center + Vector3(cos(ang) * radius * 0.30, sin(ang) * radius * 0.30, side * hw * 0.95)
		P._prism(st, lug, lug + Vector3(0.0, 0.0, side * hw * 0.14),
			Vector2(0.022, 0.022), Vector2(0.018, 0.018), 6, VAN_CHROME.darkened(0.25))


## Дуговая полоса-крыло в плоскости XY: сегменты-коробки по дуге окружности.
static func _fender_arc(st: SurfaceTool, center: Vector3, radius: float, width: float,
		from_deg: float, to_deg: float, segments: int, thickness: float, color: Color) -> void:
	var step := (to_deg - from_deg) / float(segments)
	var chord := 2.0 * radius * sin(deg_to_rad(absf(step)) * 0.5) * 1.08
	for i in segments:
		var mid := deg_to_rad(from_deg + step * (float(i) + 0.5))
		var at := center + Vector3(cos(mid) * radius, sin(mid) * radius, 0.0)
		P._box(st, at, Vector3(chord, thickness, width), color, Basis(Vector3.BACK, mid + PI * 0.5))



## Наполнение локаций (docs/REVIVAL_PLAN.md, Лесопилка): один меш с цветом в
## вершинах (1 draw call) — верстак, лебёдка с брёвнами, бочки, ящики досок,
## лопата, фонарь под навесом, столб с фонарём, ящики с рассадой, мешки, лейка,
## покрышки, валежник, грибы, кормушка-столб, кусты, указатель и верстовой столб.
## Координаты мировые (узел ставится в начало зоны лесопилки, земля y=0).
static func build_revival_props() -> Node3D:
	var st: SurfaceTool = P._begin()
	var green := Color(0.26, 0.40, 0.22)
	var red := Color(0.72, 0.26, 0.18)
	var cream := Color(0.80, 0.72, 0.54)

	# --- Двор: верстак, лебёдка с брёвнами, бочки, ящики досок, лопата ---
	P._box(st, Vector3(-184.4, 0.85, 64.8), Vector3(1.6, 0.08, 0.7), WOOD)
	for sx in [-0.7, 0.7]:
		for sz in [-0.26, 0.26]:
			P._box(st, Vector3(-184.4 + sx, 0.41, 64.8 + sz), Vector3(0.08, 0.82, 0.08), WOOD_DARK)
	P._box(st, Vector3(-184.4, 0.90, 64.8), Vector3(0.55, 0.05, 0.32), CUT, Basis(Vector3.UP, 0.18))
	P._box(st, Vector3(-184.95, 0.95, 64.62), Vector3(0.2, 0.16, 0.16), IRON)
	# Лебёдка: барабан-стояк, спицы, рядом брёвна-катки.
	P._prism(st, Vector3(-183.6, 0.0, 67.4), Vector3(-183.6, 0.7, 67.4),
		Vector2(0.27, 0.27), Vector2(0.23, 0.23), 10, WOOD_DARK)
	P._box(st, Vector3(-183.6, 0.64, 67.4), Vector3(1.15, 0.09, 0.09), WOOD, Basis(Vector3.UP, 0.55))
	P._box(st, Vector3(-183.6, 0.64, 67.4), Vector3(1.15, 0.08, 0.08), WOOD, Basis(Vector3.UP, -0.95))
	_log_row(st, Vector3(-184.9, 0.0, 68.9), Vector3(1.0, 0.0, 0.0), 3, 2)
	# Две бочки у двора.
	for bp in [Vector3(-175.4, 0.0, 64.0), Vector3(-176.4, 0.0, 65.4)]:
		P._prism(st, bp, bp + Vector3(0.0, 0.86, 0.0), Vector2(0.28, 0.28), Vector2(0.31, 0.31), 10, WOOD)
		for hy in [0.18, 0.70]:
			P._prism(st, bp + Vector3(0.0, hy, 0.0), bp + Vector3(0.0, hy + 0.06, 0.0),
				Vector2(0.34, 0.34), Vector2(0.34, 0.34), 10, IRON)
		P._prism(st, bp + Vector3(0.0, 0.86, 0.0), bp + Vector3(0.0, 0.88, 0.0),
			Vector2(0.29, 0.29), Vector2(0.29, 0.29), 10, CUT)
	# Ящики с досками у навеса (восточная стена).
	for bx in [Vector3(-192.9, 0.0, 56.0), Vector3(-192.9, 0.0, 54.6)]:
		P._box(st, bx + Vector3(0.0, 0.13, 0.0), Vector3(0.6, 0.26, 0.5), WOOD_LIGHT)
		P._box(st, bx + Vector3(0.0, 0.30, 0.0), Vector3(0.68, 0.05, 0.44), CUT)
		P._box(st, bx + Vector3(0.02, 0.36, 0.0), Vector3(0.62, 0.04, 0.38), WOOD_LIGHT)
	# Лопата у кучи опилок.
	P._box(st, Vector3(-189.55, 0.72, 64.6), Vector3(0.05, 1.25, 0.05), WOOD, Basis(Vector3(0, 0, 1), -0.24))
	P._box(st, Vector3(-189.72, 0.12, 64.6), Vector3(0.24, 0.3, 0.04), IRON)
	# Фонарь под навесом (свет — LampPool в SawmillZone).
	P._box(st, Vector3(-193.95, 3.42, 59.0), Vector3(0.55, 0.05, 0.05), IRON)
	P._box(st, Vector3(-193.68, 3.30, 59.0), Vector3(0.03, 0.22, 0.03), IRON)
	P._box(st, Vector3(-193.68, 3.08, 59.0), Vector3(0.2, 0.26, 0.2), VAN_LIGHT)
	P._box(st, Vector3(-193.68, 3.24, 59.0), Vector3(0.28, 0.05, 0.28), IRON)
	# --- Парник и фургон: ящики с рассадой, мешки, лейка, покрышки ---
	for bp in [Vector3(-167.7, 0.0, 53.4), Vector3(-167.9, 0.0, 52.2)]:
		P._box(st, bp + Vector3(0.0, 0.12, 0.0), Vector3(0.6, 0.24, 0.42), WOOD_DARK)
		P._box(st, bp + Vector3(0.0, 0.25, 0.0), Vector3(0.52, 0.04, 0.34), DIRT_LIGHT)
		for k in 3:
			P._box(st, bp + Vector3(-0.16 + 0.16 * float(k), 0.33, 0.0), Vector3(0.06, 0.14, 0.06), green)
	for sp in [Vector3(-175.2, 0.0, 52.6), Vector3(-174.7, 0.0, 53.3)]:
		P._prism(st, sp, sp + Vector3(0.0, 0.4, 0.0), Vector2(0.24, 0.2), Vector2(0.15, 0.12), 8, cream)
	P._prism(st, Vector3(-166.9, 0.0, 51.3), Vector3(-166.9, 0.28, 51.3),
		Vector2(0.15, 0.15), Vector2(0.13, 0.13), 8, IRON)
	P._box(st, Vector3(-166.55, 0.26, 51.3), Vector3(0.28, 0.05, 0.05), IRON, Basis(Vector3(0, 0, 1), 0.4))
	P._box(st, Vector3(-166.9, 0.36, 51.3), Vector3(0.04, 0.14, 0.22), IRON)
	for tp in [Vector3(-172.6, 0.0, 66.0), Vector3(-171.5, 0.0, 66.3)]:
		P._prism(st, tp, tp + Vector3(0.0, 0.17, 0.0), Vector2(0.34, 0.34), Vector2(0.34, 0.34), 10, SOOT)
		P._prism(st, tp + Vector3(0.0, 0.17, 0.0), tp + Vector3(0.0, 0.19, 0.0),
			Vector2(0.16, 0.16), Vector2(0.16, 0.16), 8, IRON)
	# --- Въезд: столб с фонарём, указатель, верстовой столб, кормушка ---
	P._prism(st, Vector3(-156.0, 0.0, 63.4), Vector3(-156.0, 3.0, 63.4),
		Vector2(0.08, 0.08), Vector2(0.06, 0.06), 8, WOOD_DARK)
	P._box(st, Vector3(-156.0, 2.86, 63.4), Vector3(0.42, 0.05, 0.05), IRON)
	P._box(st, Vector3(-155.82, 3.0, 63.4), Vector3(0.18, 0.24, 0.18), VAN_LIGHT)
	P._box(st, Vector3(-155.82, 3.14, 63.4), Vector3(0.26, 0.05, 0.26), IRON)
	P._box(st, Vector3(-146.2, 1.0, 63.2), Vector3(0.09, 2.0, 0.09), WOOD_DARK)
	P._box(st, Vector3(-146.13, 1.72, 63.17), Vector3(0.05, 0.26, 1.06), WOOD_LIGHT)
	P._prism(st, Vector3(-133.0, 0.0, 62.9), Vector3(-133.0, 1.36, 62.9),
		Vector2(0.09, 0.09), Vector2(0.08, 0.08), 8, WOOD_DARK)
	for by in [0.55, 0.95]:
		P._prism(st, Vector3(-133.0, by, 62.9), Vector3(-133.0, by + 0.13, 62.9),
			Vector2(0.095, 0.095), Vector2(0.095, 0.095), 8, CUT)
	P._box(st, Vector3(-160.2, 0.9, 74.6), Vector3(0.12, 1.8, 0.12), WOOD_DARK)
	P._box(st, Vector3(-160.2, 1.36, 74.6), Vector3(0.62, 0.08, 0.42), WOOD)
	P._box(st, Vector3(-160.2, 1.42, 74.6), Vector3(0.52, 0.05, 0.32), CUT)
	P._box(st, Vector3(-160.2, 1.86, 74.6), Vector3(0.72, 0.07, 0.52), ROOF)
	# --- Лес: валежник, грибы, кусты ---
	P._box(st, Vector3(-166.5, 0.2, 75.4), Vector3(2.3, 0.34, 0.34), BARK, Basis(Vector3.UP, 0.35))
	P._box(st, Vector3(-165.6, 0.42, 75.1), Vector3(0.72, 0.11, 0.11), WOOD_DARK, Basis(Vector3.UP, 0.7))
	for m in 4:
		var ma := float(m) * 1.6 + 0.4
		var mx0 := -166.8 + cos(ma) * 0.55
		var mz0 := 75.7 + sin(ma) * 0.45
		P._prism(st, Vector3(mx0, 0.0, mz0), Vector3(mx0, 0.17, mz0),
			Vector2(0.045, 0.045), Vector2(0.035, 0.035), 6, CUT)
		P._prism(st, Vector3(mx0, 0.16, mz0), Vector3(mx0, 0.25, mz0),
			Vector2(0.13, 0.13), Vector2(0.05, 0.05), 8, red)
	for m in 4:
		var ma := float(m) * 1.6 + 0.2
		var mx0 := -176.5 + cos(ma) * 0.58
		var mz0 := 53.5 + sin(ma) * 0.55
		P._prism(st, Vector3(mx0, 0.0, mz0), Vector3(mx0, 0.16, mz0),
			Vector2(0.045, 0.045), Vector2(0.035, 0.035), 6, CUT)
		P._prism(st, Vector3(mx0, 0.15, mz0), Vector3(mx0, 0.24, mz0),
			Vector2(0.13, 0.13), Vector2(0.05, 0.05), 8, red)
	for bp in [Vector2(-163.0, 73.6), Vector2(-161.4, 75.6), Vector2(-168.2, 72.6), Vector2(-157.2, 72.4)]:
		P._prism(st, Vector3(bp.x, 0.0, bp.y), Vector3(bp.x, 0.42, bp.y),
			Vector2(0.20, 0.18), Vector2(0.03, 0.03), 6, green)
		P._box(st, Vector3(bp.x + 0.12, 0.18, bp.y + 0.08), Vector3(0.06, 0.06, 0.06), red)
	for gp in [Vector3(-178.8, 0.0, 63.2), Vector3(-178.8, 0.0, 67.2)]:
		P._box(st, gp + Vector3(0.0, 1.3, 0.0), Vector3(0.09, 2.6, 0.09), WOOD_DARK)
	_dressing(st)
	return P._finish(st, "SawmillRevival")


## Обжитой двор: поленницы вдоль дороги, малые штабели, бочки и ящики у навеса,
## козлы, бочка-костёр, вторая гирлянда, столбы-фонари, печная труба и забор из
## жердей по периметру с проёмами под дорогу и тропки. Всё — в тот же меш, что и
## наполнение (0 лишних draw call). Координаты мировые.
static func _dressing(st: SurfaceTool) -> void:
	var bunting_colors := [
		Color(0.80, 0.24, 0.20), Color(0.93, 0.86, 0.68), Color(0.24, 0.42, 0.64),
		Color(0.25, 0.52, 0.34), Color(0.90, 0.72, 0.26),
	]
	# Поленницы на обочинах дороги (x -150…-165), лицом к проезду.
	_log_row(st, Vector3(-159.2, 0.0, 53.9), Vector3(1.0, 0.0, 0.0), 4, 2)
	_log_row(st, Vector3(-164.2, 0.0, 64.25), Vector3(1.0, 0.0, 0.0), 5, 3)
	_log_row(st, Vector3(-152.4, 0.0, 64.15), Vector3(1.0, 0.0, 0.0), 4, 2)
	# Малые штабели брёвен: у верстака и на южном краю двора.
	_log_row(st, Vector3(-186.9, 0.0, 71.4), Vector3(0.0, 0.0, 1.0), 3, 2)
	_log_row(st, Vector3(-165.6, 0.0, 76.4), Vector3(1.0, 0.0, 0.0), 3, 2)
	# Срезки-кругляки у новой поленницы.
	for sp in [Vector3(-155.5, 0.19, 65.2), Vector3(-156.1, 0.19, 65.8), Vector3(-155.1, 0.38, 65.7)]:
		P._prism(st, sp + Vector3(-0.14, 0.0, 0.0), sp + Vector3(0.14, 0.0, 0.0),
			Vector2(0.21, 0.19), Vector2(0.21, 0.19), 9, CUT)
	# Бочки у опилочной кучи и ящики у восточной стены навеса.
	for bp in [Vector3(-190.1, 0.0, 66.6), Vector3(-189.2, 0.0, 67.2)]:
		_barrel(st, bp)
	_crate(st, Vector3(-190.9, 0.34, 57.2), Vector3(0.68, 0.64, 0.66), 0.0)
	_crate(st, Vector3(-190.86, 0.95, 57.16), Vector3(0.56, 0.50, 0.54), 0.22)
	_crate(st, Vector3(-190.1, 0.25, 56.55), Vector3(0.50, 0.48, 0.48), -0.3)
	# Козлы с бревном у верстака.
	_sawhorse(st, Vector3(-187.3, 0.0, 67.6))
	# Бочка-костёр со скамьёй-чурбаком у фургона (дым — SawmillZone).
	_barrel(st, Vector3(-174.3, 0.0, 71.2), 0.30, 0.72, true)
	P._prism(st, Vector3(-175.6, 0.0, 71.5), Vector3(-175.6, 0.42, 71.5),
		Vector2(0.24, 0.24), Vector2(0.22, 0.22), 9, BARK)
	P._prism(st, Vector3(-175.6, 0.42, 71.5), Vector3(-175.6, 0.44, 71.5),
		Vector2(0.22, 0.22), Vector2(0.22, 0.22), 9, CUT)
	# Колода-чурбак с топором.
	P._prism(st, Vector3(-160.9, 0.0, 66.5), Vector3(-160.9, 0.5, 66.5),
		Vector2(0.34, 0.34), Vector2(0.31, 0.31), 10, BARK)
	P._prism(st, Vector3(-160.9, 0.5, 66.5), Vector3(-160.9, 0.52, 66.5),
		Vector2(0.31, 0.31), Vector2(0.31, 0.31), 10, CUT)
	P._box(st, Vector3(-160.62, 0.78, 66.44), Vector3(0.05, 0.82, 0.05), WOOD,
		Basis(Vector3(0, 0, 1), -0.42))
	P._box(st, Vector3(-160.44, 0.56, 66.44), Vector3(0.26, 0.13, 0.045), IRON,
		Basis(Vector3(0, 0, 1), -0.42))
	# Печная труба на западном скате навеса (дым — SawmillZone._build_smoke).
	P._prism(st, Vector3(-200.4, 4.2, 53.6), Vector3(-200.4, 6.1, 53.6),
		Vector2(0.11, 0.11), Vector2(0.10, 0.10), 8, IRON)
	P._prism(st, Vector3(-200.4, 4.5, 53.6), Vector3(-200.4, 4.68, 53.6),
		Vector2(0.19, 0.19), Vector2(0.16, 0.16), 8, RUST)
	P._prism(st, Vector3(-200.4, 6.1, 53.6), Vector3(-200.4, 6.26, 53.6),
		Vector2(0.18, 0.18), Vector2(0.05, 0.05), 8, RUST)
	# Столбы-фонари: северная обочина у въезда во двор и у верстака.
	_lamp_post(st, Vector3(-176.2, 0.0, 54.6), Vector3(0.0, 0.0, 1.0))
	_lamp_post(st, Vector3(-184.8, 0.0, 69.9), Vector3(1.0, 0.0, 0.0))
	# Вторая гирлянда-флажки: от столба флагов к новой жерди и от угла навеса.
	P._box(st, Vector3(-173.0, 1.4, 67.8), Vector3(0.10, 2.8, 0.10), WOOD_DARK)
	_bunting(st, Vector3(-178.8, 2.56, 67.15), Vector3(-173.0, 2.70, 67.8), 0.22, 7, bunting_colors)
	P._box(st, Vector3(-188.6, 1.5, 65.0), Vector3(0.10, 3.0, 0.10), WOOD_DARK)
	_bunting(st, Vector3(-194.2, 3.42, 64.2), Vector3(-188.6, 2.94, 65.0), 0.26, 8, bunting_colors)
	# Забор из жердей по периметру двора. Проёмы: дорога на востоке (z 53.5…64.5),
	# тропки на север (x -166…-161) и на юг (x -171…-165). Коллизий нет: забор —
	# декор, проходы и проезд пикапа остаются свободными.
	_fence(st, Vector2(-206.0, 43.5), Vector2(-166.0, 43.5))
	_fence(st, Vector2(-161.0, 43.5), Vector2(-146.0, 43.5))
	_fence(st, Vector2(-146.0, 43.5), Vector2(-146.0, 53.5))
	_fence(st, Vector2(-146.0, 64.5), Vector2(-146.0, 82.0))
	_fence(st, Vector2(-206.0, 82.0), Vector2(-171.0, 82.0))
	_fence(st, Vector2(-165.0, 82.0), Vector2(-146.0, 82.0))
	_fence(st, Vector2(-206.0, 43.5), Vector2(-206.0, 82.0))


## Бочка: клёпки-тулово, два обруча, крышка; brazier — бочка-костёр с углями.
static func _barrel(st: SurfaceTool, base: Vector3, radius := 0.28, height := 0.86,
		brazier := false) -> void:
	P._prism(st, base, base + Vector3(0.0, height, 0.0),
		Vector2(radius, radius), Vector2(radius * 1.07, radius * 1.07), 10,
		IRON.darkened(0.28) if brazier else WOOD)
	for hy in [height * 0.20, height * 0.80]:
		P._prism(st, base + Vector3(0.0, hy, 0.0), base + Vector3(0.0, hy + 0.06, 0.0),
			Vector2(radius * 1.15, radius * 1.15), Vector2(radius * 1.15, radius * 1.15), 10,
			RUST if brazier else IRON)
	if brazier:
		# Зола и оранжево-красные головешки поверх.
		P._prism(st, base + Vector3(0.0, height - 0.05, 0.0), base + Vector3(0.0, height + 0.01, 0.0),
			Vector2(radius * 0.92, radius * 0.92), Vector2(radius * 0.84, radius * 0.84), 10, SOOT)
		for e in 5:
			var ea := float(e) * 1.25 + 0.4
			var ep := base + Vector3(cos(ea) * radius * 0.44, height + 0.02, sin(ea) * radius * 0.44)
			P._box(st, ep, Vector3(0.14, 0.07, 0.11),
				Color(1.0, 0.42, 0.10) if e % 2 == 0 else Color(1.0, 0.64, 0.18),
				Basis(Vector3.UP, ea))
	else:
		P._prism(st, base + Vector3(0.0, height, 0.0), base + Vector3(0.0, height + 0.02, 0.0),
			Vector2(radius * 1.02, radius * 1.02), Vector2(radius * 1.02, radius * 1.02), 10, CUT)


## Ящик из светлых досок в тёмной обвязке по верху и низу.
static func _crate(st: SurfaceTool, center: Vector3, size: Vector3, yaw: float) -> void:
	var basis := Basis(Vector3.UP, yaw)
	P._box(st, center, size, WOOD_LIGHT if yaw == 0.0 else WOOD, basis)
	for sy in [-0.5, 0.5]:
		P._box(st, center + basis * Vector3(0.0, size.y * float(sy) * 0.9, 0.0),
			Vector3(size.x + 0.04, 0.055, size.z + 0.04), WOOD_DARK, basis)
	P._box(st, center + basis * Vector3(0.0, size.y * 0.5, 0.0),
		Vector3(0.07, 0.03, size.z + 0.04), WOOD_DARK, basis)


## Козлы для пилки дров: две пары перекрещенных ножек и бревно поверху.
static func _sawhorse(st: SurfaceTool, base: Vector3) -> void:
	for sx in [-0.72, 0.72]:
		for sz in [-1.0, 1.0]:
			P._box(st, base + Vector3(sx, 0.40, 0.16 * float(sz)), Vector3(0.08, 0.9, 0.07),
				WOOD_DARK, Basis(Vector3.RIGHT, -0.38 * float(sz)))
	P._prism(st, base + Vector3(-1.15, 0.86, 0.0), base + Vector3(1.15, 0.86, 0.0),
		Vector2(0.24, 0.24), Vector2(0.22, 0.22), 9, BARK)
	for ex in [-1.16, 1.13]:
		P._prism(st, base + Vector3(ex, 0.86, 0.0), base + Vector3(ex + 0.03, 0.86, 0.0),
			Vector2(0.21, 0.21), Vector2(0.19, 0.19), 9, CUT)


## Столб-фонарь: жердь, кронштейн с подвесом, плафон и колпак.
## Свет — тёплый OmniLight ночного пула в SawmillZone (точка на 0.14 ниже плафона).
static func _lamp_post(st: SurfaceTool, base: Vector3, arm: Vector3) -> void:
	P._prism(st, base, base + Vector3(0.0, 3.0, 0.0), Vector2(0.10, 0.10), Vector2(0.07, 0.07), 8, WOOD_DARK)
	P._box(st, base + Vector3(0.0, 2.28, 0.0), Vector3(0.12, 0.05, 0.12), IRON)
	var dir := arm.normalized()
	var top := base + Vector3(0.0, 2.86, 0.0)
	var tip := top + dir * 0.42
	P._box(st, (top + tip) * 0.5, Vector3(0.44, 0.05, 0.05), IRON,
		Basis(Vector3.UP, atan2(-dir.z, dir.x)))
	P._box(st, Vector3(tip.x, 2.97, tip.z), Vector3(0.03, 0.24, 0.03), IRON)
	P._box(st, Vector3(tip.x, 2.95, tip.z), Vector3(0.18, 0.24, 0.18), VAN_LIGHT)
	P._box(st, Vector3(tip.x, 3.09, tip.z), Vector3(0.26, 0.05, 0.26), IRON)


## Провисающая гирлянда флажков-плашек между двумя точками (статика, без ветра).
static func _bunting(st: SurfaceTool, a: Vector3, b: Vector3, sag: float, count: int,
		colors: Array) -> void:
	var delta := b - a
	var flat := Vector3(delta.x, 0.0, delta.z)
	var length := flat.length()
	if length < 0.8:
		return
	var dir := flat / length
	var basis := Basis(Vector3.UP, atan2(-dir.z, dir.x))
	var rope := Color(0.20, 0.15, 0.10)
	var segs := maxi(8, count * 2)
	var prev := a
	for i in segs:
		var t := float(i + 1) / float(segs)
		var p := a + delta * t - Vector3.UP * (sag * 4.0 * t * (1.0 - t))
		P._box(st, (prev + p) * 0.5, Vector3((p - prev).length() + 0.02, 0.022, 0.022), rope, basis)
		prev = p
	for i in count:
		var t := (float(i) + 0.5) / float(count)
		var c := a + delta * t - Vector3.UP * (sag * 4.0 * t * (1.0 - t))
		P._box(st, c + Vector3(0.0, -0.11, 0.0), Vector3(0.03, 0.19, 0.24),
			colors[i % colors.size()] as Color, basis)


## Отрезок забора из жердей: столбы-жерди через ~2.6 м и две жерди-перекладины.
static func _fence(st: SurfaceTool, a: Vector2, b: Vector2) -> void:
	var delta := b - a
	var length := delta.length()
	if length < 0.2:
		return
	var dir := delta / length
	var basis := Basis(Vector3.UP, atan2(-dir.y, dir.x))
	var spans := maxi(1, int(round(length / 2.6)))
	var step := length / float(spans)
	for i in spans + 1:
		var p := a + dir * (step * float(i))
		var h := 1.22 + 0.07 * sin(float(i) * 2.3 + a.x * 0.31 + a.y * 0.17)
		P._prism(st, Vector3(p.x, 0.0, p.y), Vector3(p.x + 0.03 * sin(float(i) * 1.7), h, p.y),
			Vector2(0.075, 0.075), Vector2(0.055, 0.055), 6, WOOD_DARK)
	for i in spans:
		var mid := a + dir * (step * (float(i) + 0.5))
		for k in 2:
			var ry := 0.44 + 0.50 * float(k) + 0.03 * sin(float(i * 3 + k) + a.x * 0.2)
			P._box(st, Vector3(mid.x, ry, mid.y), Vector3(step + 0.18, 0.085, 0.085),
				WOOD if (i + k) % 2 == 0 else WOOD_LIGHT, basis)
