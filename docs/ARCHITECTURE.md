# Empire of Kvass — архитектура

Актуально на 30.12.2026. Движок: Godot **4.4.1**. `project.godot` — основной рендер `forward_plus` (Vulkan/D3D12); CI (`.github/workflows/release.yml`) собирает две сборки: `EmpireOfKvass-ForwardPlus.exe` и `EmpireOfKvass-GLCompat.exe` (`gl_compatibility` / `opengl3`, OpenGL 3.3). Целевое железо: AMD A8-5550M, Radeon HD 8670M (без Vulkan), 5.2 ГБ RAM.

## 1. Структура проекта

```
res://
├── core/                  # автолоады и общие сервисы
│   ├── world_state.gd     # WorldState: авторитет состояния (сейв)
│   ├── story.gd           # Story: вехи, долг, письма, финал
│   ├── journal.gd         # Journal: журнал событий (Enter)
│   ├── event_bus.gd       # EventBus: сигналы
│   ├── registry.gd        # Registry: .tres каталоги (items, blueprints, machines, recipes, flavors)
│   ├── ids.gd             # Ids: детерминированные id
│   ├── item_access.gd     # ItemAccess: руки→тачка→пикап→фургон→пропы
│   ├── contracts.gd       # ValleyContracts: заказы долины
│   ├── export_orders.gd   # ExportOrders: экспортные заказы города (×3)
│   ├── story_quests.gd    # StoryQuests: механики Актов III–V (холод, Лыков, личные квесты, ярмарка, шторм, своя лавка, кредитор, рецепты)
│   ├── city_help.gd       # CityHelp: 8 поручений горожан «принеси», скрытый счётчик, бонусы цены Лавки города, условие школы
│   ├── save_manager.gd    # SaveManager: user://saves/slot_N.json, версии/миграции
│   ├── label_store.gd     # LabelStore: PNG этикеток в user://labels/
│   ├── graphics_settings.gd # GraphicsSettings: пресеты low/medium/high/ultra
│   └── test_driver.gd     # TestDriver: --test-driver (сценарии) и --live-dir (live-пульт)
├── data/                  # .tres: items/ (30), blueprints/ (6), machines/ (6), recipes/ (7), flavors/ (2)
│   ├── machine_data.gd, blueprint_data.gd, item_data.gd, recipe_data.gd, flavor_data.gd
│   └── shop_catalog.gd    # каталог магазина: SUPPLY_GOODS, SELL_GOODS, SELF_CHECKOUT, HARVESTER, STATION_UPGRADES, CONVEYOR
├── world/
│   ├── valley/            # valley.tscn/gd (главная сцена), valley_builder.gd (процедурная долина),
│   │                      # quest_guide.gd (маркер цели), conveyor.gd, wildlife/valley_life/audio/погода
│   ├── city/city_zone.gd, city_intro.gd
│   │   ├── house_kit.gd      # CityHouseKit: палитра, материалы, процедурные узоры (штукатурка/кирпич/черепица/камень/дерево/листва), примитивы
│   │   ├── houses/           # house_parts.gd + house_batch_1..4.gd — 17 домов-прототипов Пскова (build(geo) -> коллайдеры)
│   │   ├── pskov_landmarks.gd # CityPskov: Поганкины палаты, Двор Постникова, церковь Василия на Горке, ПсковГУ, Дом Советов, памятник Ольге
│   │   ├── city_decor.gd     # CityDecor: мощение, газоны, разметка, ограды, болларды, лавки, клумбы, гирлянды, бочки/ящики
│   │   └── city_walker.gd    # CityWalker (наследник AmbientNpc): ходьба по маршруту туда-обратно, пауза на диалог
│   ├── sawmill/           # sawmill_zone.gd, sawmill_stack.gd, sawmill_machine.gd, sawmill_van.gd, sawmill_intro.gd
│   ├── landmarks/         # sawmill_gate.gd, city_gate.gd, greenhouse_prop.gd, harvester_prop.gd,
│   │                      # handcart_prop.gd, friend_visitor.gd, shop_interactable.gd, notebook_page.gd,
│   │                      # cold_prep_prop.gd, merchant_npc.gd, rare_herb_pickup.gd, wheel_quest_prop.gd,
│   │                      # fair_interactable.gd, roadside_shop_prop.gd, creditor_visitor.gd, …
│   ├── story_cutscenes.gd # кат-сцены этапов долга 250k/500k
│   └── lighting/          # env_low/medium/high/ultra.tres
├── stations/              # станции: base/, milling/ (печь, грядка), brewing/ (котёл, бочка),
│                          # bottling/, labels/
├── entities/
│   ├── player/            # player.gd/.tscn, carry_component.gd, held_item_anchor.gd, held_item_models.gd, footsteps
│   ├── npc/               # stepan_npc.gd, ambient_npc.gd (Нина, Игнат и др.)
│   ├── vehicle/           # pickup_truck.gd, pickup_sound.gd
│   ├── physics/phys_prop.gd # физические пропы всех предметов
│   └── props/             # porch_radio, bed_interactable
├── ui/                    # hud.gd, shop_ui.gd, craft_ui.gd, dialog_ui.gd, debt_ui.gd, ending_ui.gd,
│                          # journal_ui.gd, cutscene_player.gd, label_canvas, minimap, pause_menu, intro_overlay,
│                          # minigames/ (выпечка, варка, охлаждение, брожение, розлив, прополка и др.)
├── assets/models/custom/  # процедурные модели: kvass_models.gd (Builder + палитра), phase2_props.gd,
│                          # sawmill_props.gd
├── tests/                 # headless-тесты (в релиз не попадают)
└── docs/                  # документация
```

## 2. Автолоады (`project.godot`)

| Autoload | Файл | Назначение |
|---|---|---|
| `Ids` | `core/ids.gd` | генерация/валидация id (`make_contract_id`, `make_export_id`, `make_station_id`…) |
| `EventBus` | `core/event_bus.gd` | сигналы: `state_changed(topic)`, `money_changed`, `day_changed`, `inventory_changed`, `plot_changed`, `station_changed`, `radio_changed`, `blueprint_unlocked`, `machine_crafted`, `quest_updated`, `label_saved`, `notification`, `contracts_changed`, `contract_completed`, `export_changed`, `ending_ready`, `ending_chosen`, `game_loaded` |
| `Registry` | `core/registry.gd` | загрузка `.tres` из `data/*` по каталогам |
| `LabelStore` | `core/label_store.gd` | PNG этикеток в `user://labels/` |
| `WorldState` | `core/world_state.gd` | единственный авторитет состояния (см. §3) |
| `Story` | `core/story.gd` | вехи, этапы долга, письма, финал, школа |
| `Journal` | `core/journal.gd` | запись уведомлений/целей в `WorldState.journal`; диалоги/кат-сцены пишут через `get_node("/root/Journal").add(kind, text)` |
| `SaveManager` | `core/save_manager.gd` | сохранение/загрузка `user://saves/slot_1.json` (версия, миграции, атомарная запись) |
| `GraphicsSettings` | `core/graphics_settings.gd` | пресеты графики, VSync, `user://settings.cfg`, `seg(base)` (детализация мешей по пресету) |
| `TestDriver` | `core/test_driver.gd` | `--test-driver` (сценарии) и `--live-dir` (live-пульт: actions, скриншоты, `state.json`) |

## 3. WorldState: состояние, интенты, сейв

Поля (`core/world_state.gd`):
```
money, debt, day, time_of_day, ending_flag
plots[plot_id] -> {crop, growth, watered, quality}          # plot_01..plot_06
stations[station_id] -> {tier, state, progress, locked_by, lock_time, payload}  # тиры станков, апгрейды, локи
inventory{}, containers{}                                    # легаси-совместимость пустая
contracts[]                                                  # заказы долины (ValleyContracts)
export_orders[]                                              # экспортные заказы города (ExportOrders)
journal[]                                                    # [{kind, text, day, time}] (Journal), лимит 400
blueprints_known[], machines_built[]                         # чертежи и крафтовые станки
radio{on, track_index}, quest_step, quest_flags{}, active_label_id, labels{}, batch_quality{}
```
Все мутации — через `WorldState.apply_intent({action, ...})`; при успехе эмитится `EventBus.state_changed(action)` (а также тематические сигналы). Действия: `add_money`, `pay_debt`, `add_item`, `consume_item`, `set_plot`, `set_station`, `toggle_radio`, `next_radio_track`, `unlock_blueprint`, `craft_machine`, `advance_day`, `spend_time`, `set_quest_step`, `set_ending`, `register_label`, `put_in_container`, `take_from_container`.

Флаги (`quest_flags`) — основной канал сюжетных состояний (см. `core/story.gd`): `act1_done..act5_done`, `sawmill_cleared`, `van_built`, `sawmill_engine_spawned`, `van_storage`, `sawmill_stack_logs`, `city_intro_done`, `sawmill_intro_done`, `cutscene_250k_done`, `cutscene_500k_done`, `intro_seen`, `intro_cutscene_done`, `pickup_fueled`, `conveyor_level/moved/jammed`, `debt_stage_*`, `export_day`, `export_completed`, `stepan/nina/ignat_quest_done`, `school_unlocked`, `freeplay`, `has_self_checkout` и др.

Сейв: `user://saves/slot_1.json` (`SaveManager`, версия + миграции; атомарная запись через `.tmp`). Секции: `world{money,debt,day,time_of_day,ending_flag,quest_step,active_label_id,radio,batch_quality}`, `plots[]`, `stations[]`, `inventory`, `containers`, `contracts[]`, `export_orders[]`, `journal[]`, `blueprints_known[]`, `machines_built[]`, `quest_flags{}`, `labels[]` (ссылки на PNG, сами PNG — в `user://labels/`). Неизвестные ключи игнорируются; старые сейвы без `export_orders`/`journal` грузятся (поля пустые).

## 4. Предметы и взаимодействие

- **Никакого инвентаря-сетки.** Единица предмета — в руках (`CarryComponent`, 1 место), в кузове тачки/пикапа/фургона, либо `PhysProp` (RigidBody3D) в мире.
- **`ItemAccess`** (`core/item_access.gd`, статические методы): `count_near`, `consume_near`, `give_near` — порядок руки → тачка → пикап → фургон → ближайшие пропы (`REACH = 8 м`); `nearest_handcart/truck/van`, `describe_sources_near`. Кузова читаются duck typing (`count_of/add_item/take_item/is_full/is_built`).
- **`PhysProp`** (`entities/physics/phys_prop.gd`): модель по `item_id` (`build_visual`), коллайдер по силуэту (`build_shape`), масса (бревно 18 кг), метаданные; предметы за границами мира (`WORLD_MIN_X=-260..WORLD_MAX_X=540`, `|z|<=120`) возвращаются на двор.
- **`CarryComponent`**: `[E]` взять, `[F]` поставить (создаёт `PhysProp`), ПКМ бросить (замах), тяжёлое замедляет.
- **Игрок** (`entities/player/player.gd`): WASD/Shift/Space, рейкаст-фокус по группе `interactable` (`get_prompt`/`get_alt_prompt`/`interact`/`alt_interact`), вождение пикапа, очки/камера.

## 5. Станции и мини-игры

- `InteractableBase` (`stations/base/interactable_base.gd`, StaticBody3D, группа `interactable`) → `StationInteractable` (`stations/base/station_interactable.gd`): лок `WorldState.try_claim/release`, `_build_minigame`/`_apply_minigame_result`, физический ввод/вывод через `ItemAccess` (`has_input/take_input/count_input/give_output/consume_item`), `upgrade_tier()`/`tier_bonus()` (тиры 2–3).
- `MinigameBase` (`stations/base/minigame_base.gd`, Control, группа `ui_overlay`): `open/close/finish/cancel`, `is_headless()`, `any_overlay_open()`, масштаб UI.
- Станции: `OvenStation`, `BoilerStation`, `BarrelStation`, `BottlingStation`, `LabelStation`, `PlotInteractable` (группа `plots`), `WorkbenchStation` (крафт по чертежам), `ShopInteractable` (лавка/магазин, параметры `mode`, `title`, `shop_point`).
- Мини-игры станций — 10 игр на `Minigame3DBase` (`ui/minigames/minigame3d_base.gd`): baking (выпечка), brewing (варка), cooling (охлаждение), fermenting (брожение), pouring (розлив), weeding (прополка), smoky_honey, packing_dozen (ящик «Дюжина» на станке хутора и пикапе), clearing_rubble, haggle (`ui/haggle_minigame.gd`). Действие идёт в 3D-мире у станка: прицел, ЛКМ/ПКМ/Q/X, Esc у станка — отмена, таймер/взрыв/поломка/ремонт `[E]`, HUD/бирки рисуют `MinigameLayer` (`valley.tscn`), `ui/minigame3d_overlay.gd` и `ui/minimap.gd`. 2D-остатки — `timing_minigame.gd` и `warm_minigame.gd`; прочие старые 2D-скрипты в `ui/minigames/` станциями не используются.
- Headless-сценарии 3D-игр (полные механики): `tests/test_minigame3d.gd` (база + baking) и `tests/minigame_<name>_3d.gd` — pouring, cooling, weeding, brewing, fermenting, haggle, smoky, packing, rubble.
- `ShopUi` (`ui/shop_ui.gd`, mode `valley` / `city_sales` / `city_supply`): продажа кваса (торг/касса), заказы долины, скупка даров, настои, оборудование, долг; экспортные заказы (city_sales, после `sawmill_cleared`); товары и секция «Улучшения станков и Пахаря» (city_supply, после `sawmill_cleared`): Пахарь, `STATION_UPGRADES` (включая парник), конвейер.

## 6. Мир

- **Долина** (`world/valley/valley.gd` + `valley_builder.gd`): процедурная геометрия (террейн, дом, мастерская, сарай, огород, ручей, лес, дороги, порталы тоннелей), `QuestGuide` (маркер цели + линия-подсказка), `ValleyLife` (облака, птицы, светлячки, свет), `Wildlife`, погода (`light_rain`), ночное небо, аудио. В `_ready` создаются узлы: `GreenhouseProp`/`HarvesterProp`/`Conveyor`/`StoryCutscenes` (в `Sawmill` — `GreenhouseProp`, `SawmillVan`, штабель, пилорама, `Blockage`), `City` (CityZone), `SawmillGate`.
- **Город** (`world/city/city_zone.gd`, карта — `docs/CITY_MAP.md`): компактный центр Пскова — земля (x 120…334, z 22…94), дорога-Октябрьский проспект (z 56…62), два павильона (`CitySalesShop` mode `city_sales` x=146, `CitySupplyShop` mode `city_supply` x=292) — `ShopInteractable`; **`_build_parking()`** — две парковки у магазинов (`CityParking`, `ParkingSigns`: асфальт, бордюр, 6 боксов, упоры, «ПАРКОВКА» и «P»); **`_build_houses()`** — 17 домов четырёх пакетов (`CityHouses`) + псковские ориентиры и памятник (`CityPskov`) + коллайдеры `HouseBody_HouseNN` / `PskovBody_*` + вывески `PskovSigns` + дым `CitySmoke` (4 трубы); **`_build_decor()`** — мощение, газоны, разметка, ограды, болларды, лавки, клумбы, гирлянды (`CityDecor`); **`_build_street_props()`** — фонари, липы (`CityGreenery`); **`_build_fair()`** — `Fair` (`FairInteractable`, x=195.5, z=45.6); **`_build_residents()`** — 4 горожанина (`CitizenFyodor`, `CitizenMarya`, `CitizenProkhor`, `CitizenEgor`); **`_build_walkers()`** — 6 ходячих (`Walkers`, `CityWalker` + `Phase2Props.build_citizen`: `Walker01`…`Walker06`; `Walker02` Студент и `Walker05` Мастеровой дают поручения). `city_intro.gd` — кат-сцена после `act1_done`. **Помощь горожанам** — `core/city_help.gd` (`CityHelp`: реестр `RESIDENTS` из 8 поручений, флаги `city_help_*` в `WorldState.quest_flags`, `turn_in`, `sale_multiplier`; UI-индикации нет), в `AmbientNpc` — ветка поручений в `interact`/`get_prompt`, пауза ходячих через `set_talking`; в `ShopUi._sale_price` для `city_sales` — множитель `CityHelp.sale_multiplier(item_id)`; `Story._school_conditions_met()` требует ещё `CityHelp.all_done()` (флаг `school_unlocked` старых сейвов уважается).
- **Акты III–V в долине** (`valley._ensure_late_story_props()`): `ColdPrepProp` (8, −8.8), `MerchantNpc` (1.5, 52.6), `RareHerb1..3`, `WheelQuestProp` (−1.6, −17.2), `RoadsideShopProp` (36, 53), `CreditorVisitor` (10.8, 52.8). Каждый узел сам решает видимость по флагам (`StoryQuests`), слушая `EventBus.state_changed`/`game_loaded`. Логика — `core/story_quests.gd` (`StoryQuests`, статические функции: `cold_season`, `merchant_deliver`, `clean_well`, `fix_wheel`, `nina_*`, `ignat_turn_in`, `fair_deliver`, `maybe_start_storm`, `repair_station`, `help_repair_station`, `build_roadside`, `sale_price`, `complete_creditor_visit`, `has_recipe`…); сценарии NPC — `stepan_npc.gd` (личный квест + помощь при шторме), `ambient_npc.gd` (личные квесты Нины и Игната + шторм). Станции при шторме — `StationInteractable.is_broken()/repair_prompt()/repair_broken()` (`payload.broken`). В бочке — сорт `legend` (`bottle_kvass_legend`), холодный штраф `under`.
- **Лесопилка** (`world/sawmill/`): `sawmill_zone.gd` (земля, дорога, двор `SawmillProps.build_yard()`, лес-MultiMesh, завал 16 `sawmill_log`, `SawmillStack`, `SawmillMachine`, `SawmillVan` + визуал `VanWreck`, `GreenhouseProp`, двигатель-проп); `sawmill_gate.gd` (ворота западного тоннеля: каменный завал из процедурных валунов, кат-сцена `sawmill_intro.gd`).
- **Пикап** (`entities/vehicle/pickup_truck.gd`): езда (`drive_min_x()`: −62 → −134 после `act2_done` → −226 после `sawmill_cleared`; `drive_max_x()`: 62 → 520 после заправки), кузов 24 места, доставка в лавку `deliver_to_shop` (опт +10%).
- **Фургон** (`world/sawmill/sawmill_van.gd`): кузов 48 мест (`van_storage`), починка двигателем (`van_built`).
- **Конвейер** (`world/valley/conveyor.gd`): InteractableBase, лента 8 м, магнит пропов в `_physics_process`, счётчик доставленных, заедание на каждом 10-м, `[E]` толчок; визуал — меш + MultiMesh бегущих планок + лампа.
- **Пахарь** (`world/landmarks/harvester_prop.gd`): тиры в `stations["garden_harvester_01"].tier`; раз в 1.2 с действует на одну грядку по кругу; визуал — `KvassModels.Builder`.
- **Парник** (`world/landmarks/greenhouse_prop.gd`): виден/коллизионен при `machines_built.has("greenhouse")`; стёкла — отдельный прозрачный меш; тир 2 (`stations["greenhouse"].tier`) — автопосадка ржи (`tick_once`).

## 7. Сюжет, кат-сцены, финал

- **`Story`** (`core/story.gd`): `DEBT_STAGES = [10k, 50k, 250k, 500k, 1M]`, `DEBT_LETTERS` (письма на порогах), `ACT_ADVANCES` (акты по выплатам, эмитят `state_changed(flag)`), `_check_debt_progress` (в `refresh()` и `_on_money_changed`), `_on_machine_crafted`, `_on_day_changed` (обновление заказов долины и экспорта), `ending_ready` → HUD открывает `EndingUi`.
- **`CutscenePlayer`** (`ui/cutscene_player.gd`, CanvasLayer 80): `play_sequence(camera, shots, on_done)` — полёт временной Camera3D по кадрам `{from,to,look_from,look_to,duration,caption}`, letterbox-полосы, подпись, пропуск Space/Esc/клик (после `SKIP_GRACE`), возврат камеры и лока. В headless завершается синхронно. Логирует подписи в журнал (`scene`).
- Кат-сцены: вступление (`valley._play_intro` + `IntroOverlay`), `city_intro.gd` (после Акта I), `sawmill_intro.gd` (после 50k), `world/story_cutscenes.gd` (250k/500k по `state_changed`/`game_loaded`, флаги `cutscene_250k_done`/`cutscene_500k_done`), `EndingUi` (приезд друга → ответ → финальная сцена).
- **Финал** (`ui/ending_ui.gd` + `world/landmarks/friend_visitor.gd`): приезд друга (камера у крыльца, друг-фигура), экран-ответ (`Дать в долг` → creditor, `Отказать` → celebrity, `Школа` → school если `school_unlocked`), кат-сцены: creditor — фигура героя + 3D-знак 😈 над головой; celebrity — полёт по дороге в город; school — `CutscenePlayer.play_ending_cutscene`. В headless сцены не играются.
- **Журнал** (`core/journal.gd`, `ui/journal_ui.gd`): `Journal` пишет `notification` → `notice`, `quest_updated` → `goal` (с дедупликацией подряд), `DialogUi._open` → `dialog` (реплики), кат-сцены → `scene`; `JournalUi` (Enter) — прокручиваемый список с цветами по kind; `HUD.toggle_journal()`.

## 8. HUD и оверлеи

`ui/hud.gd` (CanvasLayer, `process_mode=ALWAYS`): часы/день/акт/деньги/долг/этап, цель (`quest_label`), уведомления (до 5, 3.5 с), прицел, подсказки `[E]/[R]`, бейдж ноши, полоска замаха броска, perf-блок (debug), миникарта, затемнение. `ui/minimap.gd` (156×156, `[M]` — 620×620): в долине — радар/план долины, при x ≥ 104 (город) — план центра Пскова (радар вокруг игрока с домами, ориентирами, парковками, лавкой/магазином, ярмаркой; по `[M]` — весь город с подписями и легендой). Открывает `EndingUi`, `IntroOverlay`. `PauseMenu` (Esc): продолжить, сейв/лоад, пресеты, VSync, выход. Чит «Все улучшения сразу» — только в debug-сборке по клавише `F10` (`PauseMenu._unhandled_input`, в меню паузы его нет; открывает/собирает всё, что доступно по флагам на текущий момент; в релизной сборке `apply_all_upgrades_now()` возвращает 0). `TestDriver` умеет `--test-driver` сценарии и live-пульт (`--live-dir`, файлы `cmd.json`/`state.json`/`frame.png`); live-действия и хелперы мини-игр (`pouring/cooling/brewing/fermenting/weeding/baking/smoky/packing/rubble/haggle`) работают с 3D-процессом через `Minigame3DBase.active()` (прицел/ввод как у игрока), состояние — `process3d`/`broken_stations` в `state.json`.

## 9. Данные и каталоги

- `data/items/*.tres` (30): `id, display_name, description, tags, stack_max, base_price, label_slot`.
- `data/blueprints/*.tres` (6): `id, machine_id, display_name, source_landmark, required_resources{}, tier, description`.
- `data/machines/*.tres` (6): `id, display_name, tier, branch, throughput, power_source`.
- `data/recipes/*.tres` (7), `data/flavors/*.tres` (2: classic_rye, okroshka).
- `data/shop_catalog.gd`: `SUPPLY_GOODS`, `SELL_GOODS`, `SELF_CHECKOUT`, `HARVESTER` (3 тира), `STATION_UPGRADES` (6 станков, включая парник), `CONVEYOR` (3 уровня, `jam_every=10`), `RECIPES` (4 рецепта кваса: `recipe_okroshka`, `recipe_berry`, `recipe_herbal`, `recipe_legend` с условием `legend_recipe_unlocked`), `LEGEND_PRICE = 420` + хелперы `harvester_tier`, `station_upgrade`, `next_station_tier`, `conveyor_level`, `conveyor_speed`, `recipe_entry`.
- `data/items/` — 31 предмет (включая `bottle_kvass_legend`).

## 10. Графика

- Пресеты `GraphicsSettings`: `low` (тени выкл, масштаб 3D 0.75, трава 0.5, draw_distance 60 м), `medium` (тени вкл, 1.0, трава 1.0, 120 м), `high`/`ultra` — только `forward_plus` (SDFGI/SSAO/volumetric, FSR1/bilinear, 200/280 м). Доступность по рендеру, автоопределение по GPU, `--preset <name>` для smoke-замеров, `user://settings.cfg`.
- Модели процедурные: `KvassModels` (Builder + палитра `PALETTE` + станции/природа), `Phase2Props` (жители, животные, пропы), `SawmillProps` (двор лесопилки, ГАЗ-51-грузовик, земля двора), `PhysProp` (предметы), `HandcartProp` (тачка). Материалы кэшируются; тени выключены у мелочи; лес/трава/облака/птицы — MultiMesh.
- Бюджет: один направленный свет + `WorldEnvironment`; цель — стабильные ≥ 30 FPS на `low` (HD 8670M); фактические замеры — в `docs/GRAPHICS_PLAN.md`.

## 11. Тесты и сборка

Headless-тесты (`tests/`, запуск `godot --headless --path . --script tests/<name>.gd`, не параллелить):
- `test_core.gd` (165) — реестр (счётчики items 61, blueprints 16, machines 16, recipes 10, flavors 5…), InputMap (включая `journal` = Enter), сейв-раундтрип, ID.
- `test_step2.gd` (139) — станции/мини-игры/физический слой предметов/радио.
- `test_step3.gd` (560) — сцена, лесопилка (завал, штабель, пилорама, фургон, парник, пикап-границы), Пахарь (3 тира), экспортные заказы, тиры станков 2–3 и автопосадка парника, конвейер (лента/заедание/толчок), журнал, чит по F10 (и отсутствие кнопки чита в паузе), вместимость тачки 6 мест (в длинном цикле — тестовая фикстура на 10), кат-сцены этапов/финал, полный цикл до крафта.
- `test_story.gd` (229) — сюжет, письма, этапы, ending UI, акты/школа (школа: квесты + станки + все 8 поручений горожан; флаг `school_unlocked` старых сейвов); **акты III–V в живой долине и городе**: 17 домов + 6 ориентиров + парковки (6 боксов) + 4 жителя + 6 ходячих + ярмарка + декор, рецепты и покупка, холод и утепление, 4 заказа Лыкова, личные квесты Степана/Нины/Игната и школа, три этапа ярмарки, шторм и починка (доски/лом + помощь соседа), «Легенда долины» (рецепт, сорт, бутылка, продажа 504 ₽), своя лавка и наценки, визит кредитора.
- `test_minimap.gd` (69) — выбор локации миникарты по x игрока (долина/лесопилка/город), разворот [M], легенды всех трёх карт, геометрия планов (6 грядок в заборе, хутор, лесопилка, 17 домов города).
- `test_city_help.gd` (200) — помощь горожанам без загрузки города: реестр 8 поручений/6 жителей, сдача предметов, деньги, порядок двух поручений Фёдора/Марьи, идемпотентность, множители цены `city_sales` (0/1/4/8 поручений), закрытие школы без поручений и открытие со всеми, старый флаг `school_unlocked`, отсутствие уведомлений `EventBus.notification`.
- `test_pickup.gd` (87) — пикап (погрузка/рейс/езда/заправка; после заправки граница X = 334).
- `test_presets.gd` (94) — пресеты графики.
- `run_all_minigames.gd -- --strict` — 294 проверки мини-игр: компактный 3D-смоук/контракт всех 10 игр на `Minigame3DBase` (открытие у станка, HUD/бирка, `auto_result`, результат, отмена) + 2D `timing`; полные сценарии — в `tests/minigame_*_3d.gd`.
- `--quit-after 60` — smoke-запуск без ошибок.
- Живые проверки (live-пульт `dev_tools/play.py`, ANGLE, дневной тест-сейв): компактный центр Пскова (17 домов, 5 ориентиров + памятник, площадь с ярмаркой, парковки, сквер, 6 ходячих и 4 жителя, миникарта-радар и план `[M]`), кат-сцена 500k (новый город с променада), приезд друга, экран выбора, «Отказать» → отъезд в город → эпилог — скриншоты в `docs/shots/` (дев-артефакты, не в релизе).

Сборка: `.github/workflows/release.yml` по тегу `v*` экспортирует `Windows Forward+` и `Windows GL Compatibility` (`export_presets.cfg`: `exclude_filter="tests/*,dev_tools/*"`). `dev_tools/` в `.gitignore` (локальный live-пульт и вспомогательные скрипты, в репозиторий и сборку не попадают).

## 12. Известные технические долги

- `WorldState.inventory`/`containers` — легаси-совместимость (в игре пусты).
- `PickupTruck._move` границы eзды по X: −62/−134/−226 на запад, 62/520 на восток; z −52…76; земля за x < −118 — 0.0 (плита лесопилки).
- F9-загрузка во время интро/кат-сцен: `CutscenePlayer` тихо завершается, если камера исчезла; интро-оверлей после F9 может оставить игрока без ввода до Esc/Esc (известный баг).
- Город — два павильона без домов и жителей (shortcut в `city_zone.gd`).
- Первый кадр открытия UI-оверлеев даёт разовый подлаг (создание дерева карточек).

## Хутор, 16 станков, новые сорта и роли (30.12.2026, вечер)

- **Файлы**: `core/hutor.gd` (`Hutor`: открытие с Акта III, чертежи, дневные лимиты, погреб/выдержка, ящики/кеги, счётчики шторма); `stations/hutor/hutor_station.gd` (`HutorStation`, 12 видов: dryer, smokehouse, honey_extractor, cheese_dairy, keg_station, crate_packer, press, icehouse, crusher, mash_tun, cellar, rubble); `world/hutor/hutor_zone.gd` (зона x 36…58, z 20…40: изба, пасека с дымком, станции, забор, таблички; скрыта до `act3_done`, вызывает `Hutor.ensure_unlocked()`); `world/hutor/efim_npc.gd` (дед Ефим: молоко 10 ₽ ×2/день, имбирь 25 ₽ ×1/день); `world/landmarks/role_npc.gd` (driver/cook/judge для города); `world/valley/valley.gd` — `_ensure_hutor()`.
- **Данные**: +30 предметов (3 бутылки smoky/honey/ginger, 10 ингредиентов и полуфабрикатов, `empty_keg`, `notebook_page_3`, 8 ящиков `crate_<sort>` и 8 кег `keg_<sort>`), +3 рецепта розлива, +3 сорта (FlavorData), +10 станков и +10 чертежей (`bp_<id>`, `source_landmark = "hutor"`). Итого в реестре: items 61, recipes 10, blueprints 16, machines 16, flavors 5.
- **Сорта в бочке** (`barrel_station.gd`): копчёный/медовый/имбирный — только при `Hutor.is_open()`; `ferment` списывает `smoked_malt`/`honey`/`ginger`; ягодный/травяной настой с `berry_juice`/`herb_juice` даёт +1 бутылку; `boiler_station.gd` с `crushed_grain` — +1 ведро сусла; `bottling_station.gd` `product_for` знает новые сорта.
- **Шторм**: счётчики `Hutor.note_use` в печи (`oven`/`cutter`), котле, бочке, розливе, штампе; `StoryQuests.maybe_start_storm` берёт `Hutor.pick_storm_stations()` (2 самых используемых из 6; сухарорезка → печь; равенство → печь и котёл) и пишет `quest_flags["storm_victims"]`; починка/помощь/`check_storm_done` работают по списку.
- **Магазин** (`ui/shop_ui.gd`): продажа новых бутылок (`sell_smoked/honey/ginger`), опт `sell_wholesale(item_id)` для `crate_*`/`keg_*` (в `city_sales` и `own_shop`), `Hutor.consume_aged` во всех продажах (×1.27); в `SUPPLY_GOODS` добавлены milk 25, ginger 40, empty_keg 120; `ExportOrders.OFFERS` пополнены новыми бутылками, `driver_met` даёт ×1.1 к награде.
- **Город**: `RoleNpcs` (`DriverNpc`, `CookNpc`, `Judge1..3`); `PhysProp`/`HeldItemModels` — цвета новых бутылок и золотая печать при `fair_golden_mark`; `creditor_visitor.gd` — сцена с камерой, журнал, выдача `notebook_page_3`.
- **Рожь** (`plot_interactable.gd`): `RyeVisual/Stalks` (16 стеблей с листьями) + `RyeVisual/Ears` (колосья с зерном и остями; зелёные → золотые, к 100% поникшие); масштаб/цвет по стадиям роста.
- **Миникарта**: метка «Хутор» на плане долины при `act3_done`.
- **Тесты**: `test_hutor.gd` (227), `test_sorts_economy.gd` (126), `test_story_extras.gd` (33); `test_core` (165, новые счётчики реестра), `test_story` 231 (включая «финал держит игрока заблокированным» и «финал не запускает этапные кат-сцены поверх себя»), `test_step3` 560, `test_city_help` 200, `test_minimap` 69, `test_step2` 139, `test_pickup` 103, `test_presets` 94, мини-игры 294/0 (3D-смоук + полные `minigame_*_3d`), `--quit-after 60` чисто.
- **Оптимизация рендера (ночь)**: `world/valley/valley.gd` — зоны видимости `_zone_for_x` (x ≥ 80 город, x ≤ −80 лесопилка) и `_apply_zone_culling` (скрытие `visible` с meta `zone_vis`, коллизии не трогаются); `valley_builder.gd::_add_multimesh_chunked` — чанки леса (4 квадранта) и травы/цветов/кустов/камней (2×2/3×3, `visibility_range_end` 44–80 м); `hutor_zone.gd` — `HUTOR_RENDER_RANGE = 46`; `ui/minimap.gd` — перерисовка по `_dirty`; навес Степана — стенка на z = +2.6 (была на −2.6 со стороны двора); колесо Матвея — стоячее колесо у мостика (2.15, −16.65). Замеры до/после — `docs/GRAPHICS_PLAN.md`, `docs/ROADMAP.md`.
- **Финал и миникарта (вечер)**: `ui/ending_ui.gd` — `_process`-страж: пока экран финала открыт, игрок остаётся заблокирован, а курсор видим (даже если чужая кат-сцена вернула управление); кнопки выбора — «Дать в долг», «Отказать», «Открыть школу квасоваров» (без подписей через тире). `world/story_cutscenes.gd` не запускает этапные кат-сцены, пока `Story.is_ending_ready()`. `ui/minimap.gd` — планы долины, лесопилки и города (`Area.VALLEY/CITY/SAWMILL`, `area_for_position`); `core/test_driver.gd` — в live-state добавлены `perf` (fps, draw_calls, tris, objects, process_ms, physics_ms, preset) и `player.input_locked`. Зебра в `world/city/city_decor.gd` — полосы вдоль движения (ось X), повторяются поперёк дороги (Z).
