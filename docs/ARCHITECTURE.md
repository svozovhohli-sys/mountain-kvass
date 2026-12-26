# Empire of Kvass — Техническая архитектура

Название проекта: «Empire of Kvass» (репо `mountain-kvass`).
Движок: **Godot 4.3/4.4**, рендер **`gl_compatibility` (OpenGL 3.3)**.
Целевое железо: AMD A8-5550M, Radeon HD 8670M (OpenGL 4.2, **без Vulkan**), 5.2 ГБ RAM.

Ограничения, влияющие на все решения:
- Нет Vulkan → никаких `Forward+`-фич: нет SDFGI, SSR, volumetric fog, SSIL.
- Доступно: направленный свет с картой теней, `Environment` fog (linear/depth), `glow` (bleed без HDR-пайплайна), простые шейдеры `canvas_item`/`spatial`.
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
│   ├── player/               # player.tscn, carry_component.gd
│   ├── npc/                  # Степан, Нина, Игнат
│   └── props/                # porch_radio.tscn, бочки, ящики
├── ui/                       # HUD, меню, доска контрактов, label_canvas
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
inventory: Dictionary[item_id -> qty]   # + контейнеры (тачка, ящик) по container_id
contracts: Dictionary[contract_id -> {status, deadline}]
blueprints_known: Array[machine_id]
ending_flag: String  # "" | "creditor" | "celebrity"
```

**Правила:**
- Никакой визуальный узел не хранит «настоящее» состояние. Визуал читает `WorldState` и слушает сигналы `EventBus`.
- Запись только через методы `WorldState` (`set_station_state`, `add_item`, `consume`, `advance_day`).
- Все изменения эмитят сигнал через `EventBus` — UI и визуалы подписываются, а не опрашивают.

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

## 3. Гибридная система взаимодействия

Два чётко разделённых механизма. **Никаких тяжёлых `RigidBody3D`-куч** — физика только там, где она даёт ощущение веса.

### 3.1 `CarryComponent` — крупные предметы

Файл: `res://entities/player/carry_component.gd` (Node на игроке).

- Держит до 1 крупного предмета в руках (`carry_slot`) или в тачке (`container_id` тачки).
- «Лёгкая физика»: предмет следует за `Marker3D` в руках через `move_toward` + лёгкое покачивание (spring по углу), **не** `RigidBody3D`.
- Ограничения: скорость ↓ (−25 %), нельзя войти в мини-игру станка с занятыми руками, нельзя лазать.
- Предметы с тегом `heavy` (кега, ящик) при переноске дают лёгкий наклон камеры — тактильность без физ-симуляции.
- Перенос в тачке = предметы складываются в `container_id`, физика только у тачки (1 `RigidBody3D`).

### 3.2 `StationInteractable` — тактильные мини-игры

Файл: `res://stations/base/station_interactable.gd`.

- `Interactable`-зона. По нажатию: `try_claim` → камера/фокус переходит на мини-игру станка → игрок выполняет действия → `release`.
- Мини-игра = `Control` (UI) или `SubViewport`-сцена, **не** отдельный 3D-мир.
- Наследование: `minigame_base.gd` → `MillMinigame`, `BoilMinigame`, `FillMinigame`, `LabelStampMinigame` и т.д.
- Результат мини-игры — прирост `progress` в `WorldState`, один вызов на завершение.

Таблица разделения:

| Действие | Механизм | Физика |
|---|---|---|
| Нести ящик/кегу | `CarryComponent` | spring-позиционирование, без RigidBody |
| Катить тачку | `CarryComponent` + 1 `RigidBody3D` | минимальная |
| Молоть/кипятить/разливать | `StationInteractable` + мини-игра | нет |
| Рисовать этикетку | `ui/label_canvas` (2D) | нет |
| Слушать радио | `PorchRadio` | нет |

### 3.3 `PorchRadio`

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

## 5. Бюджет производительности и 3 пресета

### 5.1 Пресеты `Environment` + `ProjectSettings`

| Параметр | **Низкие** (HD 8670M / 5.2 ГБ) | **Средние** | **Высокие** (совр. ПК) |
|---|---|---|---|
| Разрешение рендера | 1280×720 (или 960×540 + FSR-подобный upscale шейдером) | 1600×900 | 1920×1080+ |
| Тени | **выкл** (или 1 карта 512 с «fake» контактом) | 1024, 1 направленный свет | 4096, 1–2 света |
| Мягкость теней (PCSS) | нет | нет (hard) | опционально |
| Fog (глубинный) | вкл, линейный | вкл | вкл |
| Glow | **выкл** | вкл, слабый | вкл |
| Дальность прорисовки | ~60 м | ~120 м | ~200 м |
| LOD | агрессивные LOD1/LOD2 | средние | LOD1 максимум |
| Трава `MultiMeshInstance3D` | 0 (только декали/кусты) | ~2000 инстансов в радиусе 15 м | ~6000, радиус 30 м |
| MSAA | выкл | 2× | 4× |
| Тени от персонажей | нет | да | да |
| Целевой draw calls в кадре | **≤ 250** | ≤ 500 | ≤ 900 |
| Polycount в кадре | **< 30 000 треуг.** | < 120 000 | < 400 000 |
| Целевой FPS | 30–45 | 60 | 60+ |
| Партиклы | минимум (GPU-партиклы выкл) | вкл, лимит 128 | вкл, лимит 512 |

**Реализация:** пресет — это `ProjectSettings` + `Environment`-`.tres` (`res://world/lighting/`), выбор в меню настроек, сохраняется в конфиг (`user://settings.cfg`). Автоопределение по `OS.get_video_adapter_name()` — предлагаем «Низкие», если строка содержит старый Radeon/Intel HD.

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
  "inventory": { "bottle_kvass_classic": 14, "rye": 8 },
  "containers": { "cart_01": { "bottle_kvass_classic": 12 } },
  "contracts": [ { "id": "c_s1", "status": "active", "deadline": 7 } ],
  "blueprints_known": [ "label_stamp", "handcart" ],
  "labels": [ { "id": "classic_b1", "png": "user://labels/classic_b1.png" } ]
}
```

**Правила:**
- `goto`/загрузка: `SaveManager.load_slot(i)` → `WorldState.from_dict()`; неизвестные ключи игнорируются, `version` выше текущего — отказ с сообщением.
- PNG-этикетки **не** кладутся внутрь JSON — только ссылки (`user://labels/<id>.png`).
- Атомарная запись: пишем в `slot_1.json.tmp`, потом `rename` — защита от обрыва.
- Миграции: `SaveManager` держит `MIGRATIONS` по версиям; `version: 0` → 1 и т.д.

---

## Зависимости и совместимость

- Godot `4.3.x` — основная ветка; `4.4` — проверочная (дифф `gl_compatibility` перед апгрейдом).
- Плагины — только в `res://addons/`, обновляемые, без тяжёлых зависимостей.
- `gl_compatibility`-ограничения фиксируем в PR-чеклисте: нет SDFGI/SSR/volumetric, glow только bloom.
