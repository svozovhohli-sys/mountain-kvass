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


## Двор лесопилки в мировых координатах (узел ставится в начало зоны):
## навес с пилорамой в (-198, 59), поленницы и полки досок вокруг.
static func build_yard() -> Node3D:
	var st: SurfaceTool = P._begin()
	_shed(st, Vector3(-198.0, 0.0, 59.0))
	# Настил-основание штабеля (брёвна кладёт уже SawmillStack) у (-183, 67):
	# две длинные подкладки вдоль X.
	for pz in [65.6, 68.4]:
		P._box(st, Vector3(-183.0, 0.07, pz), Vector3(3.2, 0.14, 0.36), WOOD_DARK)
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
	return P._finish(st, "SawmillYard")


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


## Нерабочий грузовик с открытым капотом. Начало — центр на земле; кабина
## смотрит в -X (перед грузовика), кузов в +X. Масштаб 1:1, ~4.4 м.
static func build_van_wreck() -> Node3D:
	var st: SurfaceTool = P._begin()
	# Рама и днище.
	P._box(st, Vector3(0.0, 0.62, 0.0), Vector3(4.3, 0.24, 1.7), IRON)
	# Кузов-будка: деревянные борта в железной обвязке.
	P._box(st, Vector3(0.95, 1.42, 0.0), Vector3(2.3, 1.3, 1.86), WOOD)
	for i in 5:
		P._box(st, Vector3(-0.17 + 0.56 * float(i), 1.42, 0.0), Vector3(0.07, 1.34, 1.9), WOOD_DARK)
	P._box(st, Vector3(0.95, 2.1, 0.0), Vector3(2.36, 0.1, 1.92), WOOD_DARK)
	P._box(st, Vector3(0.95, 0.78, 0.0), Vector3(2.36, 0.12, 1.9), IRON)
	# Кабина: коробка, крыша, стёкла.
	P._box(st, Vector3(-1.15, 1.5, 0.0), Vector3(1.5, 1.6, 1.78), VAN_BODY)
	P._box(st, Vector3(-1.15, 2.33, 0.0), Vector3(1.56, 0.1, 1.84), VAN_ROOF)
	P._box(st, Vector3(-1.92, 1.92, 0.0), Vector3(0.05, 0.56, 1.5), GLASS)
	P._box(st, Vector3(-1.4, 1.92, 0.9), Vector3(0.8, 0.5, 0.04), GLASS)
	P._box(st, Vector3(-1.4, 1.92, -0.9), Vector3(0.8, 0.5, 0.04), GLASS)
	# Пустой моторный отсек и поднятый капот.
	P._box(st, Vector3(-2.35, 1.28, 0.0), Vector3(1.1, 0.5, 1.5), SOOT)
	P._box(st, Vector3(-2.2, 2.12, 0.0), Vector3(1.24, 0.07, 1.56), VAN_BODY,
		Basis(Vector3.BACK, 1.05))
	# Колёса (ось Z): шина и ступица с наружной стороны.
	for x in [-1.45, 1.45]:
		for z in [-0.86, 0.86]:
			P._prism(st, Vector3(x, 0.44, z - 0.16), Vector3(x, 0.44, z + 0.16),
				Vector2(0.44, 0.44), Vector2(0.44, 0.44), 12, IRON)
			var cap_from: float = float(z) + (0.16 if float(z) > 0.0 else -0.16)
			var cap_to: float = float(z) + (0.2 if float(z) > 0.0 else -0.2)
			P._prism(st, Vector3(x, 0.44, cap_from), Vector3(x, 0.44, cap_to),
				Vector2(0.18, 0.18), Vector2(0.18, 0.18), 8, STEEL)
	# Ржавые заплатки на кабине и бампер.
	P._box(st, Vector3(-1.93, 1.1, 0.55), Vector3(0.04, 0.3, 0.5), RUST)
	P._box(st, Vector3(-2.95, 0.72, 0.0), Vector3(0.12, 0.18, 1.7), STEEL)
	return P._finish(st, "VanWreck")
