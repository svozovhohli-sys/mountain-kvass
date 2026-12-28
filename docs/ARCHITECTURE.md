# Empire of Kvass — Техническая архитектура

Название проекта: «Empire of Kvass» (репо `mountain-kvass`).
Движок: **Godot 4.3/4.4**. Основной рендер — **`forward_plus`** (Vulkan/D3D12, `project.godot`); дополнительная Windows-сборка **`GLCompat.exe`** собирается в CI на **`gl_compatibility` / `opengl3`** (OpenGL 3.3, см. §5.1).
Целевое железо: AMD A8-5550M, Radeon HD 8670M (OpenGL 4.2, **без Vulkan**), 5.2 ГБ RAM.

Ограничения, влияющие на все решения:
- HD 8670M без Vulkan → для неё доступна только сборка `GLCompat.exe`: в этом пайплайне нет `Forward+`-фич (SDFGI, SSR, volumetric fog, SSIL, SSAO).
- Общее для обоих пайплайнов: направленный свет с картой теней, `Environment` fog (linear/depth), простые шейдеры `canvas_item`/`spatial`; `glow` в GL — упрощённый (bleed без HDR-пайплайна).
- 5.2 ГБ RAM делится с ОС → бюджет на загрузку сцены держим низким (см. §5).

---

## 1. Структура проекта Godot

```
res://
├── core/                     # автолоады, менеджеры, утилиты, save/load
│   ├── world_state.gd        # WorldState (autoload)
│   ├── save_manager.gd
│   ├── label_store.gd
│   ├── event_bus.gd
│   ├── item_access.gd        # ItemAccess: руки → тачка → кузов → PhysProp (§3.1)
│   └── ids.gd                # генерация/валидация детерминированных ID
├── data/                     # .tres ресурсы (данные, не логика)
│   ├── items/                # ItemData
│   ├── recipes/              # RecipeData
│   ├── blueprints/           # BlueprintData
│   ├── machines/             # MachineData
│   ├── contracts/            # ContractData
│   └── flavors/              # FlavorData (сорта кваса)
├── world/                    # долина, ориентиры, освещение, погода
│   ├── valley/               # главная сцена
│   ├── landmarks/            # мельница, сарай, погреб, шахта
│   └── lighting/             # пресеты Environment (низкие/средние/высокие)
├── stations/                 # станки и станции (StationInteractable + мини-игры)
│   ├── base/                 # station_interactable.gd, minigame_base.gd
│   ├── brewing/              # чан, кадка, кег-батарея
│   ├── milling/              # жернова, мельница
│   ├── bottling/             # розлив, укупорка
│   └── labels/               # штамп, автопринтер
├── entities/                 # дом, игрок, NPC, пропсы, радио
│   ├── player/               # player.tscn, carry_component.gd, player_footsteps.gd
│   ├── npc/                  # Степан, Нина, Игнат
│   ├── physics/              # phys_prop.gd, carry_crate.gd — предметы мира
│   └── props/                # porch_radio.tscn, бочки, ящики
├── ui/                       # HUD, меню, доска контрактов, label_canvas
│   └── minigames/            # 2D-мини-игры станков (pouring_minigame.gd и др.)
├── assets/
│   ├── models/
│   │   ├── cc0_adapted/      # CC0 с доработкой под стиль
│   │   └── custom/           # герой-модели и станки (Gemini)
│   ├── textures/
│   └── audio/                # диегетика, радио-треки, амбиент
└── addons/                   # сторонние плагины (минимум)
```

**Правила:**
- Сцены не содержат гейм-данных — только ссылки на `.tres`.
- Вся логика станков наследуется от `station_interactable.gd`.
- Ассеты в `cc0_adapted/` и `custom/` не смешиваются: у каждого свой материал-палитра (см. §6).

### Типы ресурсов (`.tres`)

| Ресурс | Ключевые поля |
|---|---|
| `ItemData` | `id`, `display_name`, `mesh`, `tags`, `stack_max`, `label_slot` |
| `RecipeData` | `id`, `inputs[]` (item_id + qty), `output`, `station_type`, `craft_time` |
| `BlueprintData` | `id`, `machine_id`, `source_landmark`, `required_resources[]`, `tier` |
| `MachineData` | `id`, `tier`, `branch`, `input_ports[]`, `output_ports[]`, `throughput`, `power_source` (рука/вода/пар) |
| `ContractData` | `id`, `flavor_id`, `volume`, `deadline_days`, `reward`, `reputation` |
| `FlavorData` | `id`, `name`, `recipe_ref`, `label_default`, `price_mult`, `unlock_condition` |

---

## 2. Разделение State и Visuals (кооп-готовность с 1-го дня)

### 2.1 `WorldState` (autoload, единственный авторитет)

`core/world_state.gd` — `Node`-автолоад. Единственный источник истины:

```
money, debt, day, time_of_day
plots: Dictionary[plot_id -> {crop, growth, watered}]
stations: Dictionary[station_id -> {tier, state, progress, locked_by}]
inventory: Dictionary[item_id -> qty]   # легаси для старых сейвов/станков; в игре пуст (§3.1)
containers: Dictionary[container_id -> {item_id: qty}]  # легаси; кузова живут в узлах
contracts: Dictionary[contract_id -> {status, deadline}]
blueprints_known: Array[machine_id]
ending_flag: String  # "" | "creditor" | "celebrity"
```

**Правила:**
- Никакой визуальный узел не хранит «настоящее» состояние. Визуал читает `WorldState` и слушает сигналы `EventBus`.
- Запись только через методы `WorldState` (`set_station_state`, `add_item`, `consume`, `advance_day`).
- Все изменения эмитят сигнал через `EventBus` — UI и визуалы подписываются, а не опрашивают.
- **Предметы — не строки в словаре.** Единица предмета живёт в руках, в кузове тачки/пикапа или физическим `PhysProp` в мире; `WorldState.inventory` пуст и читается только старыми сейвами (§3.1).

### 2.2 Детерминированные ID

- `station_id` = `"<landmark>_<branch>_<index>"` (например, `mill_mill_02`) — генерируется из статической таблицы в `res://data`, не из `get_instance_id()`.
- `item_id` — из `ItemData.id`, стабилен между сессиями и клиентами.
- `plot_id`, `container_id`, `contract_id` — по той же схеме.
Это гарантирует, что при коопе два клиента говорят об одном и том же объекте без сравнения узлов.

### 2.3 Lock / claim при взаимодействии

Любая станция проходит протокол:

```
try_claim(station_id, requester_id) -> bool
  если station.locked_by == null или == requester: захватить, вернуть true
  иначе: вернуть false (UI: «станок занят»)

release(station_id, requester_id)   # по завершении мини-игры / выходу
```

- Лок ставится **до** входа в мини-игру и снимается после (или по таймауту 60 с — страховка от зависания).
- В синглплеере `requester_id` всегда `0`, протокол всё равно исполняется — это и есть «кооп-готовность с 1-го дня».
- Мини-игра мутирует только локальные визуалы; результат (`progress += Δ`) отправляется в `WorldState` одним вызовом. Никаких прямых мутаций чужого узла.

### 2.4 План Фазы 4 (MultiplayerAPI) без переписывания

Что делаем уже сейчас, чтобы потом не переписывать:

1. **Все мутации `WorldState` — через один слой** `apply_intent(intent: Dictionary)`. Сейчас вызывается локально; в Фазе 4 оборачивается в RPC к хосту.
2. **Спавн — через ID-карту.** Каждая динамическая сущность (ящик, кега, NPC) спавнится по `id` из словаря, а не «на месте». `MultiplayerSpawner` в Фазе 4 подхватит ту же карту.
3. **Никаких ссылок на чужие узлы по пути.** Только `id` → поиск через реестр (`core/registry.gd`), иначе `MultiplayerSpawner` не сможет реплицировать.
4. **`requester_id` уже в сигнатурах** — в Фазе 4 станет peer id.
5. Ввод только через `InputMap`-экшены, не хардкод клавиш (для будущего split-screen/сетевого различия).

В Фазе 4 добавляется: `MultiplayerAPI` (ENet), хост = авторитет `WorldState`, `MultiplayerSpawner` для сущностей, `@rpc("any_peer","call_local","reliable")` на `apply_intent`.

---

## 3. Физическая модель предметов и взаимодействие

**Инвентаря-сетки нет.** Старая панель `InventoryPanel` и экшен `inventory_toggle` удалены; `HUD.is_inventory_open()` оставлен заглушкой, которая всегда возвращает `false` (его спрашивают PauseMenu и `TestDriver`), а ношу показывает компактный бейдж `Root/CarriedLabel`. Единица предмета существует ровно в одном месте: в руках (`CarryComponent`), в кузове тачки или пикапа, либо физическим телом `PhysProp` в мире. **Никаких тяжёлых `RigidBody3D`-куч** — физика только там, где она даёт ощущение веса.

Раскладка ввода: `[E]` (`interact`) — взять/положить/погрузить/взаимодействовать, `[F]` (`drop_carry`) — поставить ношу на землю (и выйти из машины), `[R]` (`alt_interact`) — достать из кузова/альтернативное действие, **ПКМ** (`throw_item`) — бросок.

### 3.1 `ItemAccess` — единый слой доступа к предметам

Файл: `res://core/item_access.gd` (`class_name ItemAccess extends RefCounted`, все методы статические — чистая функция над деревом сцены, а не узел).

- Единая цепочка **руки → тачка → кузов пикапа → ближайший `PhysProp` в радиусе `REACH`**: `count_near()`, `consume_near()`, `give_near()`.
- `consume_near()` списывает в порядке руки → `handcart` → `pickup_truck` → ближайший `PhysProp` на земле (в радиусе `REACH`); `give_near()` выдаёт в пустые руки (если игрок рядом), иначе в незаполненную тачку, иначе роняет `PhysProp` у точки действия.
- Радиус `REACH = 8 м`; несобранная тачка и пикап без ключей хранилищем не считаются.
- Кузов транспорта читается duck typing'ом (`count_of` / `add_item` / `take_item` / `items` + `_refresh_cargo()`), чтобы `ItemAccess` не тянул `preload` транспорта и не создавал циклов.
- Колодец, ручей, кучи материалов, лесной сбор и станки спрашивают «сколько рядом / списать / выдать» только через `ItemAccess`: правила одинаковы везде, и предмет не может «пропасть» в невидимом инвентаре.

### 3.2 `CarryComponent` — предметы в руках

Файл: `res://entities/player/carry_component.gd` (Node на игроке).

- Держит до 1 предмета в руках; крупные предметы (кега, ящик) дают наклон камеры и штраф скорости. `[F]` (`drop_carry`) ставит предмет на землю новым `PhysProp` — вещь остаётся в мире.
- «Лёгкая физика»: предмет следует за `Marker3D` в руках через `move_toward` + лёгкое покачивание (spring по углу), **не** `RigidBody3D`.
- Ограничения: скорость ↓ (−25 %), нельзя войти в мини-игру станка с занятыми руками, нельзя лазать; собранная тачка снимает штраф ноши.
- **Бросок `[ПКМ]`** (`throw_item` → `player._release_throw()` → `CarryComponent.throw_carried()`): замах растёт по времени удержания, короткое нажатие даёт ближний бросок (`THROW_MIN_SPEED`), полный замах — дальний (`THROW_MAX_SPEED`). Брошенный предмет — один `PhysProp`/`CarryCrate` с линейной и угловой скоростью, «второй копии» не появляется.

### 3.3 `StationInteractable` — тактильные мини-игры

Файл: `res://stations/base/station_interactable.gd`.

- `Interactable`-зона. По нажатию: `try_claim` → камера/фокус переходит на мини-игру станка → игрок выполняет действия → `release`.
- Мини-игра = `Control` (UI) или `SubViewport`-сцена, **не** отдельный 3D-мир. 2D-мини-игры станков живут в `res://ui/minigames/`.
- Наследование: `minigame_base.gd` → `MillMinigame`, `BoilMinigame`, `PouringMinigame`, `LabelStampMinigame` и т.д.
- `PouringMinigame` (`ui/minigames/pouring_minigame.gd`, наследует `WarmMinigame`): розлив из ведра мышкой — ведро ходит за курсором, зажатая ЛКМ наклоняет его, струя в горлышко растит уровень, мимо — лужа, выше риски — пена. Контракт результата общий: `finished({"value": "ok"|"thin"|"foam", ...})`.
- Результат мини-игры — прирост `progress` в `WorldState`, один вызов на завершение.

Таблица разделения:

| Действие | Механизм | Физика |
|---|---|---|
| Нести ящик/кегу | `CarryComponent` | spring-позиционирование, без RigidBody |
| Бросить предмет (ПКМ) | `CarryComponent.throw_carried` → `PhysProp` | да, импульс + вращение |
| Катить тачку | `handcart_prop.gd` (1 `RigidBody3D`) | минимальная |
| Молоть/кипятить/разливать | `StationInteractable` + мини-игра | нет |
| Рисовать этикетку | `ui/label_canvas` (2D) | нет |
| Слушать радио | `PorchRadio` | нет |
| Идти по земле | `PlayerFootsteps` (синтез WAV) | нет |

### 3.4 `PlayerFootsteps` — шаги

Файл: `res://entities/player/player_footsteps.gd` (`class_name PlayerFootsteps extends Node3D`).

- Внешних `.ogg`/`.wav` в проекте нет: 4 варианта шага на поверхность (`grass` / `dirt` / `gravel` / `wood`) синтезируются в `_ready()` в 16-битные mono `AudioStreamWAV` 22050 Гц.
- Публичный API — `step(is_sprinting, surface_hint)`; играются обычные (не 3D) `AudioStreamPlayer` по кругу, с разбросом громкости и pitch, поэтому спринт не обрезает хвост предыдущего шага.
- В headless и на Dummy-драйвере узел не создаёт плееров и `step()` молча выходит.

### 3.5 `PorchRadio`

Файл: `res://entities/props/porch_radio.tscn`.

- `Interactable` на веранде + `AudioStreamPlayer3D` (attenuation: веранда + двор).
- Тумблер вкл/выкл (E) + переключение треков/помех в ролплее (R/прокрутка).
- Плейлист — `Array[AudioStream]`, между треками процедурный «шум эфира» (шумовой `AudioStreamGenerator` или короткий loop).
- Состояние (`on`, `track_index`) живёт в `WorldState`, чтобы радио «играло» и после загрузки сейва.

---

## 4. Система 2D-этикеток на 3D-бутылках

Пайплайн:

```
Image (RGBA 128×128 или 256×256)
  → рисование в ui/label_canvas (Control, кисть/ластик/палитра)
  → Image.save_png("user://labels/<label_id>.png")
  → при загрузке: Image.load_png → ImageTexture.create_from_image
  → StandardMaterial3D.albedo_texture на меш этикетки (бутылка/кега/автопринтер)
```

**Детали:**
- `label_id` — детерминированный (`flavor_id + "_" + batch_id`), чтобы кооп-клиенты ссылались на один PNG.
- Размер 128×128 по умолчанию (≈5–15 КБ PNG, сжатие `Image.COMPRESS_PNG`), 256×256 — опция «Высокие» (≈40–60 КБ, всё ещё ок).
- Материал этикетки — отдельный `StandardMaterial3D` с `cull_mode=disabled` и `no_depth_test=false`; UV-плоскость наклеена на бутылку (не текстура всего меша) — дешевле по памяти.
- Автопринтер/штамп берут **тот же** `Image`, что и холст → «каракули» копируются на партию без перерисовки.
- Кооп: PNG в `user://labels/` (клиент-локально), но `label_id` синхронизируется через `WorldState`. Клиенты без файла получают дефолтный паттерн и лениво дозагружают.
- UI-отображение в мире — `Sprite3D`/`MeshInstance3D` с `ImageTexture`; UI-холст (`label_canvas`) использует `TextureRect` с тем же `ImageTexture`.

Логика — `core/label_store.gd`: `save(image, id)`, `load(id) -> ImageTexture`, `exists(id)`.

---

## 5. Бюджет производительности и 4 пресета

### 5.1 Пресеты `Environment` + `ProjectSettings`

Реализация — автолоад `GraphicsSettings` (`core/graphics_settings.gd`): таблица `PRESETS` и `PRESET_ORDER = ["low", "medium", "high", "ultra"]`. Пресет = `Environment`-`.tres` из `res://world/lighting/` + параметры теней + MSAA/FXAA/масштаб 3D + дальность отсечения + плотность травы. Выбор и VSync хранятся в `user://settings.cfg`; смена из меню паузы применяется сразу, без перезапуска.

**Рендер-метод.** Основной рендер проекта — **`forward_plus`** (`project.godot`: `rendering/renderer/rendering_method="forward_plus"`, `rendering_device/driver.windows="vulkan"`). Вторая Windows-сборка — **`EmpireOfKvass-GLCompat.exe`** — для железа без Vulkan (целевая HD 8670M): её собирает CI (`.github/workflows/release.yml`) — бэкапит `project.godot`, патчит `renderer/rendering_method` на `gl_compatibility` и `rendering_device/driver.windows` на `opengl3`, экспортирует preset «Windows GL Compatibility» и возвращает исходный файл из бэкапа. В релиз едут оба `.exe`.

Доступность пресетов задана полем `PRESETS[name].renderer` (`"any"` | `"forward_plus"`) и учитывается в `get_available_presets()` / `apply_preset()`:

| Пресет | `gl_compatibility` (`GLCompat.exe`) | `forward_plus` (основная сборка) |
|---|---|---|
| `low` | да | да |
| `medium` | да | да |
| `high` | **нет** | да |
| `ultra` | **нет** | да |

Недоступный на текущем рендере (или неизвестный) пресет `apply_preset()` молча понижает до `low`, а сохранённый в `settings.cfg` `high`/`ultra` на GL-сборке при загрузке заменяется автоопределением — игра обязана запуститься на любой сборке.

| Параметр | **`low`** (HD 8670M / 5.2 ГБ) | **`medium`** (по умолчанию) | **`high`** (совр. ПК) | **`ultra`** (топ. GPU) |
|---|---|---|---|---|
| `Environment` | `env_low.tres` | `env_medium.tres` | `env_high.tres` | `env_ultra.tres` |
| SDFGI / SSAO / SSIL / volumetric fog | нет | нет | SDFGI + SSAO + volumetric (SSIL нет) | SDFGI (5 каскадов) + SSAO + SSIL + volumetric |
| Glow | **выкл** | вкл, 0.25 | вкл, 0.35 | вкл, 0.45 + bloom |
| Fog (глубинный) | вкл, 18–150 м, `radiance_size = 0` | вкл, 25–190 м, `radiance_size = 1` | вкл, 40–260 м, `radiance_size = 2` | вкл, 50–300 м, `radiance_size = 3` |
| Тени солнца | **выкл** | вкл | вкл | вкл |
| Каскады теней (`shadow_mode`) | 1 (orthogonal) | 2 | 2 + blend границ | 4 + blend границ |
| Дистанция теней (`shadow_max_distance`) | 30 м | 70 м | 80 м | 120 м |
| Карта / атлас теней | 512 / 4096, 16 бит | 1024 / 4096, 16 бит | 2048 / 4096, 32 бита | 4096 / 8192, 32 бита |
| Мягкость теней | hard, `light_angular_distance = 0` | `SOFT_LOW`, 0.5° | `SOFT_MEDIUM`, 0.8° | `SOFT_HIGH`, 1.0° |
| MSAA 3D / 2D | выкл / выкл | 2× / выкл | 2× / 2× | 4× / 2× |
| FXAA (`screen_space_aa`) | вкл | вкл | вкл | вкл |
| Масштаб 3D (`scaling_3d`) | 0.75, bilinear | 1.0, bilinear | 0.85, FSR1 | 1.0, bilinear |
| `draw_distance` (дальность отсечения) | 60 м | 120 м | 200 м | 280 м |
| Трава (`grass_density`, группа `grass_field`) | 0.5 | 1.0 | 1.0 | 1.0 |
| VSync по умолчанию | выкл | вкл | вкл | вкл |

`Camera3D.far` считается как `max(draw_distance + 20, SKYLINE_FAR = 280 м)`: горный хребет (гребень 115 м, внешний склон 130 м) должен попадать в кадр на любом пресете, поэтому долина не «обрывается» в туман на `low`/`medium`.

**Реализация:**

- `apply_preset(name, world_env, sun)` грузит `Environment` пресета и ставит его копией — **`env.duplicate(true)`** — чтобы рантайм-правки (небо по времени суток, погода) не «залипали» в общем `.tres` между переключениями пресетов и запусками. Если файла пресета нет (не импортирован), откат на `env_high.tres`.
- Тени солнца — **1 / 2 / 4 каскада** в `_apply_shadow_mode()`: `directional_shadow_mode`, `split_1..3`, `directional_shadow_blend_splits`, `shadow_bias`/`normal_bias`, `fade_start = 0.85`. `_apply_renderer_limits()` ставит MSAA/FXAA/`scaling_3d` на `Viewport`, а атлас теней, 16-битную карту глубины и soft-shadow filter — через `ProjectSettings` (на следующий запуск) и `RenderingServer` (сразу, без перезагрузки сцены). FSR1 на GL откатывается к bilinear.
- Автоопределение `detect_preset_for_adapter()`: старые Radeon HD / Intel HD / UHD → `low`; топовые (RTX 30/40, RX 6000/7000, Arc A7xx) → `ultra` только на `forward_plus`, на GL — `medium`; остальные (включая GTX 1050–1660) → `medium`. `high` автоопределением не выбирается — только вручную.
- `--preset <low|medium|high|ultra>` (`world/valley/valley.gd`): применяет пресет для smoke-замера и **не** пишет его в `user://settings.cfg` (файл откатывается байт-в-байт); недоступный пресет игнорируется с предупреждением.
- `tests/test_presets.gd` — headless-проверки: четыре пресета и обязательные ключи `PRESETS`, `env_*.tres` загружаются как `Environment`, `low`/`medium` доступны на обоих рендерах, `high`/`ultra` — только на `forward_plus`, дорогие флаги (`sdfgi`/`ssao`/`ssil`/`volumetric`) выключены на `low`/`medium`, идемпотентность `apply_preset`, автоопределение по видеоадаптеру.
- `world/shaders/window_glass.gdshader` (стекло окон) не трогает экранные/глубинные текстуры и радианс-куб неба, поэтому валиден и в `forward_plus`, и в `gl_compatibility` — шейдер включён на **всех четырёх** пресетах; вечерний `interior_glow` пишет `valley.gd` (`_update_window_glow`).
- Бюджеты кадра по сценам — §5.2; целевые пороги замеров (FPS, draw calls, VRAM) — `docs/GRAPHICS_PLAN.md` §7.2. Минимум для `low` на HD 8670M: **≥ 30 FPS**, **≤ 250** draw calls, **< 30 000** треуг. в кадре.

### 5.2 Бюджетные правила (обязательны на всех сценах)

- 1 направленный свет + `WorldEnvironment` на локацию. Точки/споты — только в помещении, ≤ 3.
- Тени отбрасывают только крупные объекты (`LOD0` + `cast_shadow` вручную, не на всё).
- Трава/цветы/камни — `MultiMeshInstance3D`, а не сотни узлов.
- Материалы: 1 общий `StandardMaterial3D`-палитра на стиль (`cc0_adapted`), не отдельный материал на объект.
- Загрузка сцен — `ResourceLoader.load_threaded_request`, чтобы не пиковать RAM на 5.2 ГБ.
- Профилирование: `--print-fps`, встроенный `Debugger > Visual Profiler` на прототипе долины до содержательного наполнения.

---

## 6. Пайплайн 3D-ассетов и формат сохранений

### 6.1 CC0-модели → стиль *RV There Yet?*

1. **Импорт** `.glb`/`.gltf` в `assets/models/cc0_adapted/`.
2. **Единая палитра:** все материалы заменяются на `M_ToonPalette` — низкий roughness, слегка приглушённые тёплые цвета (дерево, ржавчина, земля). Никаких фототекстур.
3. **Vertex-нюансы:** где возможно — небольшой цветовой шум/скос в вершинных цветах (vary → `color`), «потёртости» через `Albedo`-градиент.
4. **Масштаб/ось:** все модели импортируются с `Root Type = Node3D`, 1 юнит = 1 м, ориентация −Z вперёд; проверка на масштаб (человек ~1.8 м).
5. **Оптимизация:** merge статических мешей (`MeshInstance3D` union), LOD1 генерируется вручную/плагином, `cast_shadow` отключается на мелочи.
6. Модель регистрируется в `ItemData`/`MachineData`-ресурсе, а не хардкодится в сцене.

### 6.2 Модели от Gemini (кастомные герои/станки)

- Приходят как `.glb` → импорт в `assets/models/custom/`.
- **Отдельный материал** `M_Custom` (та же палитра, но выше детализация, разрешён bump/normal).
- Обязательная проверка: polycount станка ≤ 8k треуг., героя ≤ 12k, тени — только `LOD0`.
- Именование нода/файла = `custom_<machine_id>.glb`, чтобы `MachineData.mesh` ссылался по конвенции.
- После приёмки — `import` + прогон в сцене «Низкие», профилирование draw calls. Если станок «тяжёлый» — режем вместе с Gemini, а не «как-нибудь потом».

### 6.3 Формат сохранений

`user://saves/slot_1.json` — версионированный JSON:

```json
{
  "version": 1,
  "saved_at": "2026-12-26T12:00:00Z",
  "world": {
    "money": 1200,
    "debt": 50000,
    "day": 4,
    "time_of_day": 0.6,
    "ending_flag": ""
  },
  "plots": [ { "id": "plot_01", "crop": "rye", "growth": 0.4, "watered": true } ],
  "stations": [ { "id": "mill_mill_02", "tier": 2, "progress": 0.7, "state": "fermenting" } ],
  "inventory": {},
  "containers": {},
  "contracts": [ { "id": "c_s1", "status": "active", "deadline": 7 } ],
  "blueprints_known": [ "label_stamp", "handcart" ],
  "labels": [ { "id": "classic_b1", "png": "user://labels/classic_b1.png" } ]
}
```

**Правила:**
- `inventory`/`containers` — легаси-словари прошлых версий: в новой игре пусты, при загрузке старых сейвов читаются и больше не пополняются (предметы живут в узлах, §3.1).
- `goto`/загрузка: `SaveManager.load_slot(i)` → `WorldState.from_dict()`; неизвестные ключи игнорируются, `version` выше текущего — отказ с сообщением.
- PNG-этикетки **не** кладутся внутрь JSON — только ссылки (`user://labels/<id>.png`).
- Атомарная запись: пишем в `slot_1.json.tmp`, потом `rename` — защита от обрыва.
- Миграции: `SaveManager` держит `MIGRATIONS` по версиям; `version: 0` → 1 и т.д.

---

## Зависимости и совместимость

- Godot `4.3.x` — основная ветка; `4.4` — проверочная (дифф `gl_compatibility` перед апгрейдом).
- Плагины — только в `res://addons/`, обновляемые, без тяжёлых зависимостей.
- `gl_compatibility`-ограничения фиксируем в PR-чеклисте: нет SDFGI/SSR/volumetric, glow только bloom.
