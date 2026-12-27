# Empire of Kvass — план графики (Forward+ / GL Compatibility)

Статус: план зафиксирован, код игры ещё не менялся, текстуры не скачивались, сборки не запускались.
Область: только визуал и настройки рендера. Геймплей, экономика, сюжет — не трогаем.
Движок: Godot 4.4 (`project.godot`: `config/features = "4.4", "Forward Plus"`).

---

## 0. Резюме решений

| Решение | Значение |
|---|---|
| Главный рендер | **Forward+** (Vulkan), сборка `build/EmpireOfKvass-ForwardPlus.exe` |
| Базовый рендер | **GL Compatibility** (OpenGL 3.3), сборка `build/EmpireOfKvass-GLCompat.exe` |
| Пресеты | **Low / Medium / High / Ultra** (сейчас в коде только low/medium/high) |
| High | SDFGI + SSAO + volumetric fog + glow, тени 2048, 30–40 FPS на GTX 1050 Ti |
| Ultra | SDFGI (5 каскадов) + SSIL + volumetric + тени 4096, 30–40 FPS на RTX 3060+ |
| Текстуры | 2K CC0 (ambientCG / Poly Haven), 7 триад albedo/normal/roughness, +80–150 МБ к `.exe` |
| Геометрия | процедурная (`KvassModels`) + уже подключённые CC0-модели Kenney; тяжёлые модели не берём |
| Погода | 5 состояний, детерминированная стейт-машина, влияние на грядки / пикап / видимость / влажность |
| Код игры | в рамках этого документа **не меняется**; фазы 1–4 — будущая работа |

### 0.1. Точки в коде, к которым привязан план

| Файл | Что там сейчас |
|---|---|
| `core/graphics_settings.gd` | `PRESETS` (46–104), `apply_preset` (168–236), `detect_preset*` (143–163), `apply_vegetation_density` (261–277), `SKYLINE_FAR` (14) |
| `world/lighting/env_low.tres` | теней нет, glow нет, depth fog 20–170, `radiance_size = 0` (32) |
| `world/lighting/env_medium.tres` | glow 0.25, fog 30–200, `radiance_size = 1` (64) |
| `world/lighting/env_high.tres` | SSAO + SSIL + volumetric fog, glow 0.35, AGX, fog 40–260, `radiance_size = 2` (128) |
| `world/valley/valley.gd` | суточный цикл `_update_sun` (634), небо `_apply_sky` (710), туман `_apply_fog_density` (770), окна `_update_window_glow` (689), течение воды `_flow_water` (617), smoke-бюджет (35–37, 792–838), `SKY_UPDATE_INTERVAL` (44) |
| `world/valley/valley_builder.gd` | материалы `_setup_materials` (662), стекло (785–799), вода (778–784), процедурные тайлы дома `_make_house_texture` (828), `GRASS_SHADER` (330), сборка травы (3080–3123), лес (2830–2917), горы `_build_mountains` (2588), ручей `_build_stream` (1906), стены/окна (1598–1632), дом `_house` (2203) |
| `world/valley/stream_life.gd` | шейдер воды `WATER_SHADER` (246–315), `_setup_water` (144), `_apply_water_shader` (211) |
| `world/valley/valley_life.gd` | облака `_build_clouds` (175), `_cloud_mesh` (216), `_update_clouds` (263) |
| `assets/models/custom/kvass_models.gd` | трава `make_grass_tuft_mesh` (946), ель `make_pine_tree_mesh` (1277), берёза `make_birch_tree_mesh` (1339), горы `make_mountain_ring_mesh` (1472) |
| `stations/milling/plot_interactable.gd` | рост `GROWTH_PER_SECOND = 0.008` (53), `GROWTH_TICK = 0.5` (56), `_process` (448–463), `water()` (246) |
| `entities/vehicle/pickup_truck.gd` | скорости (122–134), `_on_road_surface` (560), `ROAD_RECT` (173) |
| `tests/test_step2.gd` | лимиты статики: `batch_count <= 24` (91), `triangles < 30000` (92), лес 3 MultiMesh (101–110) |
| `export_presets.cfg` | preset.0 Forward+ (12), preset.1 GL Compatibility (69) |
| `project.godot` | `[rendering]` (117–125): `forward_plus`, shadow size 1024, msaa 0 |

---

## 1. Визуальный стиль и цель

### 1.1. Что строим

Стилизованный уютный 3D в духе *Firewatch* × *Valheim*:

- **Читаемые силуэты.** Дом-сруб, мельница, деревья, горы узнаются по контуру без текстур. Никакой «каши» из фотодеталей.
- **Богатые шейдеры при простой геометрии.** Красота идёт из света, травы, воды, неба и мягких материалов, а не из полигонов.
- **Мягкий свет.** Тёплое солнце + холодные тени от неба, «киношная» полутень (`light_angular_distance`), вечерний свет в окнах.
- **Живая природа.** Трава под ветром и под ногами, вода с течением и пеной, кроны с просветами, дым из трубы, птицы, светлячки.
- **Без фотореализма.** Никаких 4K-фототекстур «обоями», нормали приглушены, палитра тёплая и чуть приглушённая.

Правила материалов (сохраняем существующий подход `valley_builder.gd`):

- `normal_scale` у внешних 2K-наборов — **0.45–0.55**, чтобы фактура читалась как намёк.
- `roughness` базово 0.90–0.97, `metallic_specular` 0.06–0.08; блестит только вода, мокрый камень и стекло.
- Цвет карты всегда тонируется `albedo_color` в палитру долины (трава теплее, дерево — охра, камень без синевы).
- Тайлинг 1 тайл = 2 м мира (`TEX_PER_METRE = 0.5`), трипланар на рельефе, поворот UV на 90° у соседних батчей, чтобы не было «шахматки».

### 1.2. Почему слабый ПК легко тянул «High»

Сейчас `High` на HD 8670M работал не потому, что сцена лёгкая, а потому что **половина High-эффектов физически не выполняется в GL Compatibility**:

1. `env_high.tres` включает `ssao_enabled`, `ssil_enabled`, `volumetric_fog_enabled` (строки 27–51), но GL Compatibility их **не поддерживает** — движок молча пропускает. SDFGI в High сейчас вообще не включён, так что и его нет.
2. Тени: `shadow_size = 4096` (графика `graphics_settings.gd:92`), но в GL soft-shadow фильтр деградирует до жёсткого, каскадов максимум 2 на 80 м — один дешёвый depth-проход по ближнему плану.
3. Материалы дома/кровли/фронтона — процедурные **128×128** (`_make_house_texture`, 828–852); земля/трава/дерево/камень — четыре набора **1K** ambientCG с `normal_scale = 0.5` и roughness ≥ 0.95. Почти нет спекуляра — нет и стоимости пиксельного шейдинга.
4. Геометрия угловатая и дешёвая: дом из боксов и брёвен, горы — 120×10 сегментов = **2160 треугольников** плоских фасеток, лес — 281 инстанс Kenney в 3 MultiMesh, статика — < 30 000 треугольников и ≤ 24 батча (`tests/test_step2.gd:91–92`).
5. Трава — 3000 пучков на радиус 86 м ≈ **0.13 пучка/м²**. На скриншоте это «редкие кустики», а не ковёр; рисуется одним MultiMesh и почти не стоит.
6. Небо — `ProceduralSkyMaterial` с редким пересчётом radiance (раз в 0.2 с, `SKY_UPDATE_INTERVAL`), тяжёлых облаков нет: 7 низкополигональных «капсул» в 1 MultiMesh.
7. Частиц почти нет: дым — 8–14 `CPUParticles3D`; дождя, брызг, пыли нет вовсе.

Вывод: текущий High — это «Medium с другим tonemap». Реальный High из этого плана (SDFGI + volumetric + 4096-тени + 2K + густая трава) впервые нагрузит GPU по-настоящему, поэтому целевой FPS для него — **30–40**, а не 60.

---

## 2. Рендеры и сборки

### 2.1. Приоритет — Forward+

- Основная разработка и приёмка визуала — **Forward+**: SDFGI, SSAO, SSIL, volumetric fog, FSR, depth-texture, radiance-куб неба.
- Сборка: `export_presets.cfg` preset.0, `build/EmpireOfKvass-ForwardPlus.exe` (уже прописана).
- В `project.godot` уже `renderer/rendering_method="forward_plus"`; для Forward+ ничего переключать не нужно.

### 2.2. GL Compatibility — базовый уровень

- Старые ПК, сборка preset.1 `build/EmpireOfKvass-GLCompat.exe`.
- Доступны **только Low и Medium**; High/Ultra в меню блокируются с подсказкой «Нужен Forward+ (Vulkan)».
- Из тяжёлого в GL нет и не появится: SDFGI, SSAO, SSIL, volumetric fog, depth-texture в шейдерах, FSR2.
- Glow в GL — упрощённый (LDR), поэтому на Medium ограничиваем `glow_intensity ≤ 0.25`, на Low выключаем.
- Кастомный шейдер неба и шейдер воды с `DEPTH_TEXTURE` **не грузим** в GL: для Low/Medium остаются `ProceduralSkyMaterial` и «прокси-глубина» по расстоянию от центра русла.

### 2.3. Открытая проверка пайплайна GL-сборки

`export_presets.cfg` preset.1 **не переопределяет** `rendering/renderer/rendering_method` — в Godot 4.4 такого поля у пресета нет. Значит GL-сборка получается либо отдельным `project.godot`, либо запуском с `--rendering-method gl_compatibility`. Это надо зафиксировать в Фазе 1 (пункт 1.0), иначе «GL-сборка» может оказаться тем же Vulkan-бинарником.

### 2.4. Матрица «эффект × рендер»

| Эффект | Forward+ | GL Compatibility |
|---|---|---|
| SDFGI | да (High/Ultra) | нет |
| SSAO | да (High/Ultra) | нет |
| SSIL | да (Ultra) | нет |
| Volumetric fog | да (High/Ultra) | нет |
| Depth fog | да | да |
| Glow | да, HDR | да, упрощённый |
| Directional shadows | да, 1/2/4 каскада, soft | да, 1/2 каскада, жёсткие/слабые |
| MSAA 3D | 2×/4× | 2× (дорого), лучше FXAA |
| FSR1 / FSR2 | да | нет (только bilinear upscale) |
| `DEPTH_TEXTURE` в spatial-шейдере | да | нет |
| Radiance cubemap неба | да | ограниченно (проверить) |
| Sky shader (FBM-облака) | да | нет (fallback ProceduralSky) |
| 2K BPTC-текстуры | да | да (но Low берёт 1K) |

---

## 3. Пресеты Low / Medium / High / Ultra

### 3.1. Целевое железо, разрешение, бюджеты

| Параметр | **Low** | **Medium** | **High** | **Ultra** |
|---|---|---|---|---|
| Рендерер | GL Compatibility | GL Compatibility (допустим F+) | **Forward+** | **Forward+** |
| Железо | Radeon HD 8670M / Intel UHD 620 | GTX 1050 Ti / Iris Xe | **GTX 1050 Ti 4 ГБ** | RTX 3060 / RX 6700+ |
| Окно | 1280×720 | 1600×900 | 1920×1080 | 2560×1440 |
| `scaling_3d` | **0.75** | 1.00 | **0.85** | 1.00 |
| Внутреннее разрешение | 960×540 | 1600×900 | **1632×918** | 2560×1440 |
| `scaling_3d_mode` | 0 bilinear | 0 bilinear | 1 FSR1 (проверить) | 0 bilinear |
| Целевой FPS | **60** (мин. приёмка 30 на HD 8670M) | **60** | **30–40** | **30–40** |
| Draw calls в кадре | ≤ 250 | ≤ 400 | ≤ 600 | ≤ 800 |
| Треугольники в кадре | ≤ 30k статика + ~30k декор | ≤ 120k | ≤ 220k | ≤ 400k |
| VRAM | ≤ 0.7 ГБ | ≤ 1.2 ГБ | ≤ **2.9 ГБ** | ≤ 4.5 ГБ |
| VSync | выкл | вкл | вкл | вкл |

Примечание: HD 8670M — легаси-минимум, 60 FPS на нём не гарантируются; 60 FPS — цель для «старых ноутбуков» класса Intel UHD 620 / GT 1030 при 960×540. Для HD 8670M приёмочный порог — 30 FPS (как в текущем smoke-бюджете `valley.gd:35`).

### 3.2. `Environment`: общие параметры

Значения — поля `Environment` (и `ProceduralSkyMaterial` там, где он остаётся).

| Параметр | Low | Medium | High | Ultra |
|---|---|---|---|---|
| `background_mode` | 2 (Sky) | 2 | 2 | 2 |
| Материал неба | `ProceduralSkyMaterial` | `ProceduralSkyMaterial` | `sky_clouds.gdshader` | `sky_clouds.gdshader` (5 октав) |
| `Sky.radiance_size` | 0 (32) | 1 (64) | 2 (128) | 3 (256) |
| `ambient_light_source` | 3 (Sky) | 3 | 3 | 3 |
| `ambient_light_energy` (база) | 0.90 | 1.10 | 1.15 | 1.20 |
| `ambient_light_sky_contribution` | 0.70 | 0.70 | 0.75 | 0.80 |
| `reflected_light_source` | 2 (Sky) | 2 | 2 | 2 |
| `tonemap_mode` | 2 Filmic | 2 Filmic | **4 AgX** | **4 AgX** |
| `tonemap_exposure` | 0.95 | 0.95 | 0.95 | 0.92 |
| `tonemap_white` | 6.0 | 6.0 | 1.0 | 1.0 |
| `adjustment_enabled` | false | true | true | true |
| `adjustment_brightness` | — | 1.00 | 1.01 | 1.02 |
| `adjustment_contrast` | — | 1.00 | 1.02 | 1.03 |
| `adjustment_saturation` | — | 1.05 | 1.12 | 1.16 |
| `glow_enabled` | **false** | true | true | true |
| `glow_intensity` | — | 0.25 | 0.35 | 0.45 |
| `glow_bloom` | — | 0.05 | 0.06 | 0.08 |
| `glow_hdr_threshold` | — | 1.0 | 1.0 | 1.2 |
| `glow_blend_mode` | — | 2 (Screen) | 2 | 2 |
| `glow_hdr_scale` | — | 1 (2×) | 1 (2×) | 2 (4×) |
| `fog_enabled` | true | true | true | true |
| `fog_mode` | 1 (Depth) | 1 | 1 | 1 |
| `fog_density` (база) | 1.00 | 1.00 | 0.90 | 1.00 |
| `fog_light_color` | (0.75, 0.78, 0.82) | (0.77, 0.79, 0.82) | (0.78, 0.80, 0.83) | (0.78, 0.80, 0.84) |
| `fog_sun_scatter` | 0.15 | 0.20 | 0.25 | 0.30 |
| `fog_aerial_perspective` | 0.20 | 0.35 | 0.50 | 0.60 |
| `fog_sky_affect` | 0.35 | 0.40 | 0.45 | 0.50 |
| `fog_depth_begin` | 18 | 25 | 40 | 50 |
| `fog_depth_end` | 150 | 190 | 260 | 300 |

Суточные множители (`valley.gd:129–177`) остаются: `SKY_AMBIENT_FACTORS`, `FOG_DENSITY_FACTORS` применяются к базе пресета, поэтому разные пресеты по-прежнему отличаются вечером и ночью. Кэш `_ambient_bases` / `_fog_bases` (по `instance_id`) сохраняется.

### 3.3. SDFGI, SSAO, SSIL

| Параметр | Low | Medium | High | Ultra |
|---|---|---|---|---|
| `sdfgi_enabled` | false | false | **true** | **true** |
| `sdfgi_cascades` | — | — | **4** | **5** |
| `sdfgi_min_cell_size` | — | — | **1.0** | **0.5** |
| `sdfgi_y_scale` | — | — | 1.0 | 1.0 |
| `sdfgi_use_occlusion` | — | — | true | true |
| `sdfgi_read_sky_light` | — | — | true | true |
| `sdfgi_bounce_feedback` | — | — | **0.5** | **0.8** |
| `sdfgi_energy` | — | — | 0.90 | 1.05 |
| `sdfgi_normal_bias` | — | — | 1.2 | 1.0 |
| `sdfgi_probe_bias` | — | — | 1.2 | 1.0 |
| `ssao_enabled` | false | false | **true** | **true** |
| `ssao_radius` | — | — | 1.6 | 1.6 |
| `ssao_intensity` | — | — | 1.8 | 2.0 |
| `ssao_power` | — | — | 1.4 | 1.5 |
| `ssao_detail` | — | — | 0.6 | 0.7 |
| `ssao_horizon` | — | — | 0.06 | 0.06 |
| `ssao_sharpness` | — | — | 0.98 | 0.98 |
| `ssao_light_affect` | — | — | 0.15 | 0.20 |
| `ssao_ao_channel_affect` | — | — | 0.0 | 0.0 |
| `ssao_fadeout_from` | — | — | 50 | 60 |
| `ssao_fadeout_to` | — | — | 280 | 320 |
| `ssao_adaptive_target` | — | — | 0.5 | 0.5 |
| `ssao_blur_passes` | — | — | 2 | 2 |
| `ssil_enabled` | false | false | **false** | **true** |
| `ssil_radius` | — | — | — | 5.0 |
| `ssil_intensity` | — | — | — | 0.9 |
| `ssil_sharpness` | — | — | — | 0.98 |
| `ssil_normal_rejection` | — | — | — | 1.0 |

**Важно:** SSIL уходит с High на Ultra. SDFGI + SSAO + SSIL одновременно — тройной GI-проход, GTX 1050 Ti его не удержит в 30 FPS. High = SDFGI + SSAO (мягкие контакты и bounce), Ultra = + SSIL. Это расходится с текущим `env_high.tres` (там SSIL включён) — правка Фазы 1.

### 3.4. Volumetric fog

| Параметр | Low | Medium | High | Ultra |
|---|---|---|---|---|
| `volumetric_fog_enabled` | false | false | **true** | **true** |
| `volumetric_fog_density` | — | — | 0.006 | 0.005 |
| `volumetric_fog_albedo` | — | — | (0.95, 0.92, 0.88) | (0.95, 0.92, 0.88) |
| `volumetric_fog_emission` | — | — | (0, 0, 0) | (0, 0, 0) |
| `volumetric_fog_anisotropy` | — | — | 0.25 | 0.40 |
| `volumetric_fog_length` | — | — | 48 | 96 |
| `volumetric_fog_detail_spread` | — | — | 1.5 | 2.0 |
| `volumetric_fog_gi_inject` | — | — | 0.0 | 0.2 |
| `volumetric_fog_temporal_reprojection_enabled` | — | — | true | true |
| `volumetric_fog_temporal_reprojection_amount` | — | — | 0.90 | 0.95 |
| `volumetric_fog_ambient_inject` | — | — | 0.0 | 0.10 |
| `volumetric_fog_sky_affect` (если доступно в 4.4) | — | — | 0.6 | 0.8 |

Лучи сквозь деревья = `volumetric_fog_anisotropy` + `DirectionalLight3D.light_volumetric_fog_energy` (см. 3.5). На High лучи есть, но мягкие; на Ultra — выраженные.

### 3.5. Солнце и тени (`DirectionalLight3D` + `ProjectSettings`)

| Параметр | Low | Medium | High | Ultra |
|---|---|---|---|---|
| `shadow_enabled` | **false** | true | true | true |
| `directional_shadow_mode` | Orthogonal | 2 splits | 2 splits | **4 splits** |
| `directional_shadow_split_1` | — | 0.35 | 0.35 | 0.12 |
| `directional_shadow_split_2` | — | — | — | 0.35 |
| `directional_shadow_split_3` | — | — | — | 0.62 |
| `directional_shadow_blend_splits` | false | false | true | true |
| `directional_shadow_max_distance` | 30 | 70 | 80 | **120** |
| `directional_shadow_fade_start` | 0.85 | 0.85 | 0.85 | 0.85 |
| `shadow_bias` | 0.08 | 0.04 | 0.03 | 0.02 |
| `shadow_normal_bias` | 2.0 | 1.5 | 1.2 | 1.0 |
| `light_angular_distance` | 0.0 | 0.5 | **0.8** | **1.0** |
| `light_energy` (макс., из `valley.gd:112`) | 0.88 | 0.88 | 0.88 | 0.88 |
| `light_volumetric_fog_energy` | — | — | 0.8 | 1.2 |
| `directional_shadow/size` (`ProjectSettings`) | 512 | 1024 | **2048** | **4096** |
| `soft_shadow_filter_quality` | HARD (0) | SOFT_LOW (2) | **SOFT_MEDIUM (3)** | **SOFT_HIGH (4)** |
| `directional_shadow/atlas_size` | 4096 | 4096 | 4096 | 8192 |

Тени 4096 — только Ultra. На High 2048 при 80 м и двух каскадах: этого хватает на двор и дом, а память и fill-rate берегутся под SDFGI.

### 3.6. Viewport, `RenderingServer`, качество

| Параметр | Low | Medium | High | Ultra |
|---|---|---|---|---|
| `msaa_3d` | DISABLED | **2×** | **2×** | **4×** |
| `msaa_2d` | DISABLED | DISABLED | 2× | 2× |
| `screen_space_aa` | FXAA | FXAA | FXAA | FXAA |
| `scaling_3d` | 0.75 | 1.0 | 0.85 | 1.0 |
| `scaling_3d_mode` | bilinear | bilinear | FSR1 | bilinear |
| `RenderingServer.directional_soft_shadow_filter_set_quality` | 0 | 2 | 3 | 4 |
| `rendering/textures/default_filters/anisotropic_filtering_level` | 4× (глобально) | 4× | 4× | 4× |
| `rendering/anti_aliasing/quality/use_taa` | false | false | false | false |
| `rendering/lights_and_shadows/directional_shadow/16_bits` | true | true | false | false |

Anisotropic — глобальная настройка проекта, per-preset её не сделать без перезапуска; ставим 4× как компромисс (на Low даёт меньше «мыла» на дороге, на 2K почти бесплатно).

### 3.7. Игровые и погодные ключи пресета

| Ключ | Low | Medium | High | Ultra |
|---|---|---|---|---|
| `draw_distance` (м) | 60 | 120 | 200 | 280 |
| `grass_density` (доля от 6000) | **0.18** (1080) | **0.50** (3000) | **0.80** (4800) | **1.00** (6000) |
| `GRASS_TARGET_MAX` (сборка) | 6000 | 6000 | 6000 | 6000 |
| `weather_quality` | **1** | **2** | **3** | **4** |
| `particle_multiplier` | 0.5 | 1.0 | 1.5 | 2.0 |
| `rain_max_particles` | 400 | 800 | 2400 | 4000 |
| `window_light_energy` | 0.0 | 0.25 | 0.40 | 0.55 |
| `dust_motes` | 0 | 0 | 128 | 512 |
| `volumetric_godrays` | false | false | true | true |
| `pbr_folder` | `pbr` (1K) | `pbr` (1K) | `pbr2k` | `pbr2k` |
| `env_duplicate` | true | true | true | true |

`grass_density` остаётся долей `visible_instance_count` (существующий механизм `apply_vegetation_density`), но база сборки растёт с 3000 до 6000 — иначе «густой ковёр» на High физически неоткуда взять.

### 3.8. `weather_quality`: что именно включает

| Уровень | Дождь | Брызги | Молнии | Облака | Мокрость |
|---|---|---|---|---|---|
| 1 | 400 `CPUParticles3D`, без брызг | — | звук + вспышка неба | процедурные + 7 билбордов | roughness/albedo, 10 Гц |
| 2 | 800 CPU, 1 слой | — | да | то же | + нормаль мокрого блеска |
| 3 | 2400 `GPUParticles3D` (F+) | 300 частиц ≤ 12 м | да | sky shader 4 октавы | + лужи-декали у дома |
| 4 | 4000 GPU + «шторки» volumetric | 600 частиц ≤ 18 м | да, с задержкой грома | sky shader 5 октав | + пузыри/рябь в лужах |

На GL `weather_quality` жёстко клампится до 2 (иначе `GPUParticles3D` уронит HD 8670M).

### 3.9. Контракт `PRESETS` в `graphics_settings.gd` (что добавить)

К существующим ключам (`environment`, `shadows`, `shadow_max_distance`, `shadow_splits`, `shadow_bias`, `shadow_normal_bias`, `shadow_size`, `soft_shadow_filter`, `light_angular_distance`, `msaa_3d`, `msaa_2d`, `screen_space_aa`, `scaling_3d`, `draw_distance`, `grass_density`, `glow`, `vsync`) добавляются:

```gdscript
"ultra": { ... },                       # четвёртый пресет
"renderer": "forward_plus",             # "gl" | "any" | "forward_plus"
"shadow_mode": 4,                       # 1 | 2 | 4 каскада
"shadow_split_1/2/3": float,
"shadow_blend": bool,
"shadow_atlas": int,
"scaling_3d_mode": int,                 # 0 bilinear, 1 FSR1, 2 FSR2
"ssao": bool, "ssil": bool, "sdfgi": bool, "volumetric_fog": bool,
"sdfgi_cascades": int, "sdfgi_min_cell": float, "sdfgi_bounce": float, "sdfgi_energy": float,
"ssao_radius/intensity/power/detail": float,
"ssil_radius/intensity/sharpness": float,
"volumetric_density": float, "volumetric_anisotropy": float, "volumetric_length": float,
"glow_intensity": float, "glow_bloom": float, "glow_threshold": float, "glow_hdr_scale": int,
"tonemap_mode": int, "tonemap_exposure": float, "tonemap_white": float,
"adjustment": bool, "saturation": float, "contrast": float, "brightness": float,
"grass_target": int, "weather_quality": int, "particle_multiplier": float,
"rain_max_particles": int, "window_light_energy": float, "dust_motes": int,
"pbr_folder": String, "env_duplicate": bool,
```

`apply_preset` получает три новых шага: `_apply_environment_features(env, cfg)`, `_apply_shadow_mode(sun, cfg)`, `_apply_renderer_limits(cfg)`. Если `env_duplicate = true`, `world_env.environment = load(path).duplicate(true)` — иначе правки SDFGI/SSAO в рантайме «залипают» в общем ресурсе между переключениями пресетов.

### 3.10. `env_ultra.tres`: обязательные поля

Файл создаётся в Фазе 1 по образцу `env_high.tres`, но со значениями колонки Ultra из 3.2–3.5 и дополнительно:

```
sky_material = ShaderMaterial (res://world/shaders/sky_clouds.gdshader)
tonemap_mode = 4
tonemap_white = 1.0
tonemap_exposure = 0.92
ssao_enabled = true
ssao_intensity = 2.0
ssil_enabled = true
ssil_radius = 5.0
sdfgi_enabled = true
sdfgi_cascades = 5
sdfgi_min_cell_size = 0.5
sdfgi_bounce_feedback = 0.8
sdfgi_energy = 1.05
volumetric_fog_enabled = true
volumetric_fog_density = 0.005
volumetric_fog_length = 96
volumetric_fog_anisotropy = 0.4
glow_intensity = 0.45
glow_bloom = 0.08
glow_hdr_scale = 2
adjustment_saturation = 1.16
```

Radiance-куб неба 256 — на 1050 Ti не включается (Ultra только для современных GPU), поэтому стоимость куба не в бюджете High.

---

## 4. Внешние стилизованные CC0-текстуры (2K)

### 4.1. Бюджет

| Параметр | Значение |
|---|---|
| Максимальный размер | **2048×2048** (2K), не больше |
| Формат в `.pck` | VRAM Compressed → **BPTC/BC7** (8 бит/пиксель) + mipmaps |
| Объём одной карты 2K с mip | ≈ 5.6 МБ |
| Объём триады (albedo+normal+roughness) | ≈ **16.8 МБ** |
| 7 триад | ≈ **118 МБ** |
| Остатки 1K (4 набора) | ≈ 17 МБ |
| Итого к `.exe` | **+80…150 МБ** (цель 120–140 МБ) |
| Исходники JPG в репозитории | 30–60 МБ (по 1.5–4 МБ на карту) |
| VRAM на текстуры | ≤ 160 МБ (High/Ultra), ≤ 35 МБ (Low/Medium) |

Две папки, чтобы Low/Medium не тянули 2K в VRAM:
- `assets/pbr/` — существующие **1K** наборы (Grass005, Ground111, Planks037A, Rock030) остаются как есть;
- `assets/pbr2k/` — новые **2K** наборы для High/Ultra;
- выбор — ключом пресета `pbr_folder`; `_load_pbr` получает корень и при отсутствии 2K падает на 1K → на тайл → на плоский цвет (существующая цепочка fallback, 869–887).

### 4.2. Список материалов

| # | Ключ материала (`_materials[...]`) | Где применяется | Тип тайла | Карты | CC0-источник (кандидат, уточнить при скачивании) | UV / масштаб |
|---|---|---|---|---|---|---|
| 1 | `grass` | ландшафт долины, склоны холмов | бесшовный «ковёр» | albedo, normal, roughness | ambientCG `Grass005` (уже есть 1K) | 1 тайл = 2 м, трипланар, sharpness 2.0 |
| 2 | `dirt`, `soil` (общий набор) | земля у дома, грядки, берега ручья | рыхлый грунт | albedo, normal, roughness | ambientCG `Ground111` (уже есть 1K) | 1 тайл = 2 м, трипланар; `soil` тонируется темнее (0.68, 0.57, 0.44) |
| 3 | `path` (тропинки и дорога к лавке) | тропинки, дорога, площадка мастерской | гравий/утоптанная земля | albedo, normal, roughness | ambientCG `Ground037` (гравий) | 1 тайл = 2 м, трипланар; `path` светлее множителем 1.22 |
| 4 | `wood`, `wood_light`, `wood_dark`, `gable`, `soffit` | пол, фронтон, забор, мебель, подшивка крыльца | доски/планки | albedo, normal, roughness | ambientCG `Planks037A` (уже есть 1K) | 1 тайл = 2 м; `soffit` = `wood_light` + светлый множитель 1.22 |
| 5 | `log`, `log_light` | брёвна сруба, столбы, настил мостика | кора продольно | albedo, normal, roughness | ambientCG `Bark014` | 1 тайл = 1.4 м по длине бревна, трипланар |
| 6 | `roof`, `roof_green` | дранка крыш дома, сарая, лавки | дранка рядами | albedo, normal, roughness | ambientCG `RoofingTiles012` (деревянная дранка) | 1 тайл = 2 м; `roof_green` — тот же тайл с зелёным множителем |
| 7 | `stone`, `stone_dark` | цоколь, колодец, обделка тоннеля, валуны у ручья | сколы камня | albedo, normal, roughness | ambientCG `Rock030` (уже есть 1K) | 1 тайл = 2 м, трипланар; `stone_dark` множитель 0.50 |

Локальные процедурные тайлы 128×128 (`_make_house_texture`: `grain`, `boards`, `shingle`) **сохраняются как fallback** для Low/Medium и на случай отсутствия 2K-импорта. На High/Ultra они подменяются 2K-наборами, цвет по-прежнему задаёт `albedo_color`.

AO-карты: **не поставляем** отдельным слоем. Контактную AO дают SSAO + SDFGI; AO-текстура на трипланаре конфликтует с запечёнными UV и стоит ещё 5.6 МБ на материал. Если у выбранного пака AO есть — кладём в `assets/pbr2k/<key>/..._AmbientOcclusion.jpg`, но не подключаем до отдельного решения (задача Фазы 2, опция).

### 4.3. Правила импорта (Godot 4.4, `.import`)

Для цветовых карт (`*_Color.jpg`):

```ini
compress/mode=2              ; VRAM Compressed → BPTC на desktop
compress/high_quality=false
compress/normal_map=0
mipmaps/generate=true
mipmaps/limit=0
roughness/mode=0
process/fix_alpha_border=true
process/premult_alpha=false
process/normal_map_invert_y=false
process/hdr_as_srgb=false
process/size_limit=0
detect_3d/compress_to=0
```

Для нормалей (`*_NormalGL.jpg`): `compress/normal_map=1`, остальное то же. ambientCG отдаёт **NormalGL (+Y)**, Godot ждёт +Y — инверсию не включать.
Для roughness (`*_Roughness.jpg`): обычная grayscale-карта, `compress/mode=2`, канал — красный (по умолчанию `roughness_texture_channel = 0`).

Дополнительно:

- `texture_format/s3tc_bptc=true` уже стоит в обоих export-пресетах — BPTC в `.pck` будет.
- Anisotropic 4× — глобально: `rendering/textures/default_filters/anisotropic_filtering_level = 2`.
- В материалах: `uv1_triplanar` только для `grass/dirt/path/soil/stone/stone_dark/log*`; `uv1_triplanar_sharpness = 2.0`; `uv1_scale = TEX_PER_METRE`; `normal_scale = 0.45–0.55`.
- Тайлинг против повторов: 1 тайл = 2 м; в `_world_uv_mesh` (1012) добавить детерминированный поворот UV на 90° для батчей с чётным индексом и сдвиг фазы 0.37 тайла; на траве — второй слой цвета вершин (`_grass_instance_colors`), который ломает регулярность.
- Не использовать 4K и PNG: только JPG 2K, иначе `.exe` и время импорта выходят из бюджета.

### 4.4. Лицензии и учёт

- Только **CC0**: ambientCG (CC0), Poly Haven (CC0), Kenney (CC0). CC-BY не берём, чтобы не тащить обязательную атрибуцию в игру.
- Рядом с каждым набором — `LICENSE_<Asset>_<Source>.txt` с URL, автором, датой скачивания.
- Сводный реестр: `docs/ASSET_LICENSES.md` (создать в Фазе 2): ассет → файл(ы) → источник → лицензия → дата.
- Существующие `LICENSE_Kenney_NatureKit.txt` и `LICENSE_Kenney_SurvivalKit.txt` не трогаем.

---

## 5. Процедурная геометрия и шейдеры мира

Общие правила: новые шейдеры — отдельные файлы в `world/shaders/`, материалы создаются один раз в `ValleyBuilder`/`StreamLife`, uniform'ы обновляются из `valley.gd` (или узла-фида) не чаще раза в кадр. Каждый шейдер имеет GL-fallback или не назначается в GL.

### 5.1. Интерактивная трава

**Файл:** `world/shaders/grass_field.gdshader` (заменяет инлайн `GRASS_SHADER`, `valley_builder.gd:330–370`).
**Где живёт:** `_grass_shader_material()` (3206) → `GrassTufts.material_override`.

Uniform'ы:

| Uniform | Тип | Значение | Смысл |
|---|---|---|---|
| `albedo_tint` | vec4 | (1,1,1,1) | тонировка цвета инстанса |
| `roughness_value` | float | 0.96 | базовая шероховатость |
| `sway_speed` | float | 1.7 | скорость общей волны |
| `sway_freq` | float | 0.9 | пространственная частота волны |
| `sway_amount` | float | 0.045 | амплитуда, м |
| `wind_dir` | vec2 | (0.72, 0.69) | направление ветра (нормализовано) |
| `wind_gust` | float | 0.6 | сила порывов 0..1 (из погоды) |
| `gust_speed` | float | 0.45 | скорость порывов |
| `tuft_height` | float | 0.32 | высота пучка для нормировки bend |
| `player_pos` | vec3 | — | позиция игрока |
| `player_radius` | float | 0.55 | радиус приминания |
| `player_push` | float | 0.22 | боковой сдвиг под игроком |
| `player_flatten` | float | 0.55 | приминание по высоте |
| `truck_pos` | vec3 | — | позиция пикапа |
| `truck_radius` | float | 1.7 | радиус приминания машины |
| `truck_push` | float | 0.55 | боковой сдвиг |
| `truck_flatten` | float | 0.75 | приминание |
| `wetness` | float | 0..1 | мокрость (погода) |
| `wet_roughness` | float | 0.62 | шероховатость мокрой травы |
| `wet_darken` | float | 0.85 | затемнение albedo |

Формула `vertex()` (ядро):

```glsl
vec3 w = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
float h = clamp(VERTEX.y / tuft_height, 0.0, 1.0);
float bend = h * h;

// 1) ветер: общая волна + порыв
float gust = sin(TIME * gust_speed + w.x * 0.11 + w.z * 0.14)
           * sin(TIME * gust_speed * 0.37 + w.z * 0.08);
float wave = sin(TIME * sway_speed + dot(w.xz, wind_dir) * sway_freq);
float sway = (wave + 0.5 * gust) * sway_amount * bend * (0.6 + wind_gust);
VERTEX.xz += wind_dir * sway;

// 2) приминание: игрок
float dp = length(w.xz - player_pos.xz);
float mp = smoothstep(player_radius, 0.0, dp);
vec2 ap = normalize(w.xz - player_pos.xz + vec2(1e-4));
VERTEX.xz += ap * player_push * mp * bend;
VERTEX.y  *= 1.0 - player_flatten * mp * bend;

// 3) приминание: пикап
float dt = length(w.xz - truck_pos.xz);
float mt = smoothstep(truck_radius, 0.0, dt);
vec2 at = normalize(w.xz - truck_pos.xz + vec2(1e-4));
VERTEX.xz += at * truck_push * mt * bend;
VERTEX.y  *= 1.0 - truck_flatten * mt * bend;
```

`fragment()`: `ROUGHNESS = mix(roughness_value, wet_roughness, wetness)`, `SPECULAR = mix(0.15, 0.35, wetness)`, `ALBEDO *= mix(1.0, wet_darken, wetness)`, цвет — из `COLOR.rgb` через существующее sRGB-преобразование (сохранить `kv_srgb_to_linear`/`kv_linear_to_srgb`, 343–352).

**Кто кормит uniform'ы:** новый лёгкий узел `world/valley/grass_interaction.gd` (создаётся идемпотентно из `valley.gd` рядом с `QuestGuide`), в `_process`:
`player_pos = player.global_position`, `truck_pos = get_first_node_in_group(PickupTruck.TRUCK_GROUP).global_position`, `wind_gust`/`wetness` — из `WeatherSystem`. Проверки `is_instance_valid`; при отсутствии пикапа — позиция (0, -100, 0).
Стоимость: 4 `set_shader_parameter` в кадр, пересборки нет, draw calls 0 дополнительных.

**Нагрузка:** 6000 инстансов × 12 треугольников = 72k вершинных вычислений, только vertex stage; на 1050 Ti < 0.2 мс.

### 5.2. Живая вода ручья

**Файлы:** `world/shaders/stream_water_plus.gdshader` (Forward+) и `world/shaders/stream_water_compat.gdshader` (GL). Назначается в `StreamLife._apply_water_shader` (211) вместо текущего инлайн-шейдера (`stream_life.gd:246–315`); `ValleyBuilder.water_material` перестаёт быть `StandardMaterial3D` — `valley.gd:_flow_water` (617) отключается, течение уходит в шейдер.

Uniform'ы:

| Uniform | Значение | Смысл |
|---|---|---|
| `deep_color` | (0.05, 0.22, 0.28) | цвет на глубине |
| `shallow_color` | (0.34, 0.56, 0.58) | цвет на мелководье |
| `foam_color` | (0.90, 0.96, 0.94) | пена |
| `base_alpha` | 0.55 | прозрачность в глубокой части |
| `flow_speed` | 0.9 | скорость течения (м/с) |
| `flow_dir` | (1,0) | вдоль русла |
| `ripple_strength` | 0.35 | амплитуда нормали |
| `foam_strength` | 0.55 | плотность пены |
| `edge_foam_width` | 0.35 | ширина пенной кромки |
| `sun_glint` | 0.40 | сила блика |
| `sky_reflection` | 0.45 | доля отражения неба |
| `sky_radiance` | `samplerCube : hint_radiance` | куб неба (Forward+) |
| `rain_intensity` | 0..1 | кольца от капель |
| `stream_center_z` / `stream_half_width` | -20.0 / 2.2 | fallback-глубина для GL |

Ключевые формулы (Forward+):

```glsl
// истинная глубина через depth-текстуру
float raw = texture(DEPTH_TEXTURE, SCREEN_UV).r;
vec4 vd = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, raw, 1.0);
vd.xyz /= vd.w;
float water_depth = max(VERTEX.z - vd.z, 0.0);   // VERTEX — view space

// прозрачность по глубине
float alpha = mix(0.10, base_alpha, smoothstep(0.02, 0.35, water_depth));

// пена у берегов и камней = мелководье + кромка русла
float shallow_foam = 1.0 - smoothstep(0.02, 0.12, water_depth);
float edge_foam = smoothstep(0.55, 1.0, across);
float foam = clamp(shallow_foam * 0.8 + edge_foam * foam_strength, 0.0, 1.0);

// течение: два слоя UV-шума, чтобы не было «линий»
float2 uvA = v_world.xz * 0.25 - flow_dir * TIME * flow_speed * 0.35;
float2 uvB = v_world.xz * 0.41 - flow_dir * TIME * flow_speed * 0.70;
float ripple = texture(ripple_noise, uvA).r * 0.6 + texture(ripple_noise, uvB).r * 0.4;

// блик и отражение
float F = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
vec3 sky = texture(sky_radiance, reflect(-VIEW, NORMAL)).rgb;
ALBEDO = mix(color, sky, F * sky_reflection);
ALPHA  = alpha;
ROUGHNESS = 0.08 + 0.20 * rain_intensity;
EMISSION  = sun_color.rgb * F * sun_glint * (0.6 + 0.4 * ripple);
```

GL-вариант: вместо `DEPTH_TEXTURE` — `water_depth = (1.0 - across) * 0.48` (центр русла 0.48 м, берег 0), отражение неба — константа `sky_tint`, без `hint_radiance`.

Пена «у камней» на Forward+ получается автоматически из `water_depth < 0.12` (валуны в русле выходят из воды). На GL — по `across` и статическому списку камней.
**Нагрузка:** 1 draw call, геометрия воды без изменений (плоскость); +2 выборки шума и 1 depth-выборка на пиксель воды. Площадь воды в кадре мала → < 0.3 мс.

### 5.3. Сглаженные горы, градиент по высоте, снег

**Геометрия:** `KvassModels.make_mountain_ring_mesh` (1472–1547).
Сейчас: 120 сегментов × 10 рядов, плоские фасетки, цвет вершин, снег — по `_mountain_color` (1543).

План:
- сегменты **160**, ряды **14** (≈ 4480 треугольников, всё ещё 1 draw call);
- **сглаженные нормали**: для каждой вершины усреднить нормали примыкающих граней и нормализовать; leave flat только на кромке гребня (`summit_row`), чтобы силуэт остался стилизованным, но склоны — мягкими;
- добавить 2 промежуточных ряда у подножия (`rows`), чтобы переход «долина → склон» был плавным, а не «стеной»;
- лёгкое вертикальное сглаживание высот: `y = lerp(y, (y_left + y_right) * 0.5, 0.35)` для рядов ниже гребня (кроме пиков).

**Материал:** `world/shaders/mountain_rock.gdshader` (назначается на `MountainRing` вместо vertex-color-only StandardMaterial). Vertex color остаётся множителем вариации.

Uniform'ы:

| Uniform | Значение | Смысл |
|---|---|---|
| `foot_color` | (0.34, 0.42, 0.26) | трава у подножия |
| `rock_color` | (0.46, 0.43, 0.39) | камень |
| `scree_color` | (0.52, 0.48, 0.43) | осыпи |
| `snow_color` | (0.95, 0.96, 1.0) | снег |
| `snow_line` | 26.0 (масштабируется) | нижняя граница снега, м |
| `snow_softness` | 3.5 | ширина снеговой границы |
| `snow_slope_min` | 0.55 | минимум `NORMAL.y` для снега |
| `rock_scale` | 0.35 | частота шума породы |
| `haze_color` | цвет горизонта | воздушная дымка |
| `haze_strength` | 0.35 | доля дымки по высоте |
| `roughness_value` | 0.95 | шероховатость |
| `rock_tex` / `rock_normal` | 2K Rock030 | трипланарная фактура (High/Ultra) |

Фрагмент:

```glsl
float y = v_world.y;
float height_t = smoothstep(2.0, 60.0, y);
float slope = 1.0 - clamp(NORMAL.y, 0.0, 1.0);
float n = fbm(v_world.xz * rock_scale * 0.05);

vec3 col = mix(foot_color, rock_color, smoothstep(0.25, 0.65, slope * 0.8 + height_t * 0.7));
col = mix(col, scree_color, smoothstep(0.35, 0.75, slope) * 0.5);
col *= 0.94 + 0.12 * n;                          // вариация породы
float snow = smoothstep(snow_line, snow_line + snow_softness, y)
           * smoothstep(snow_slope_min, snow_slope_min + 0.2, NORMAL.y)
           * (0.85 + 0.3 * n);
col = mix(col, snow_color, snow);
col = mix(col, haze_color, haze_strength * height_t * 0.25);  // дальние склоны тонут
```

Снег появляется только на пологих участках выше линии — отвесные скалы остаются тёмными, как в *Valheim*.
**Нагрузка:** 4.5k треугольников, 1 draw call, 1–4 выборки трипланара только по пикселям гор (небольшая площадь кадра) → < 0.5 мс на 1050 Ti.

### 5.4. Многослойные деревья с ветром и просветами

**Геометрия:** `kvass_models.gd`:
- `make_pine_tree_mesh` (1277) — ствол (8-гранная латте, 2 сегмента) + **3–4 яруса кроны**;
- `make_birch_tree_mesh` (1339) — белый ствол с тёмными насечками (vertex color) + 4 рыхлых кластера;
- новый `make_oak_tree_mesh` — широкий ствол + 4 яруса широких кластеров (сейчас в fallback дуб = ель, `valley_builder.gd:2842`).

Каждый ярус — 6 «облачных» блобов (октаэдр 8 треугольников, сплющенный по Y на 0.7), расставленных по кольцу радиуса `R_L`, с **вертикальными зазорами 0.18–0.35 м** между ярусами. Просветы дают «ощущение света сквозь крону» и читаемый силуэт.

Бюджет: ель ≤ 340 треугольников, дуб ≤ 380, берёза ≤ 300; 281 дерево × ~340 = ~95k треугольников, 3 MultiMesh = 3 draw calls. Instanced-стоимость на 1050 Ti приемлемая (в кадре обычно 120–180 деревьев).

**Шейдер:** `world/shaders/foliage_wind.gdshader`, `material_override` на три MultiMesh вместо `StandardMaterial3D` с vertex color.

| Uniform | Значение | Смысл |
|---|---|---|
| `wind_dir` | vec2 (0.72, 0.69) | направление ветра |
| `wind_strength` | 0.05 | амплитуда качания ствола/кроны, м |
| `sway_speed` | 0.6 | скорость качания |
| `flutter_freq` | 2.3 | частота дрожания листвы |
| `flutter_strength` | 0.02 | амплитуда дрожания |
| `tree_height` | 7.0 | нормировка высоты |
| `wetness` | 0..1 | мокрость (блеск листвы) |
| `color_warm` | (1.05, 1.0, 0.92) | тёплая тонировка |

```glsl
float hn = clamp(VERTEX.y / tree_height, 0.0, 1.0);
float phase = dot(MODEL_MATRIX[3].xz, vec2(0.31, 0.17));   // у каждого дерева своя фаза
float sway = sin(TIME * sway_speed + phase) * wind_strength * smoothstep(0.35, 1.0, hn);
VERTEX.xz += wind_dir * sway;
VERTEX += NORMAL * sin(TIME * flutter_freq + VERTEX.x * 3.0 + phase)
        * flutter_strength * smoothstep(0.3, 1.0, hn);
```

Ветки и ствол не двигаются (hn < 0.35), крона качается сильнее к вершине — без «резинового» вида.
**Нагрузка:** vertex-only, 3 draw calls, тени от деревьев остаются (каскады 2×80 м на High).

### 5.5. Мягкие объёмные/шейдерные облака

Два режима:

**High/Ultra — sky shader** `world/shaders/sky_clouds.gdshader` (заменяет `ProceduralSkyMaterial` в `env_high.tres` / `env_ultra.tres`).
Sky shader рисует градиент неба (как сейчас) + FBM-облака, освещённые солнцем; геометрии нет.

| Uniform | Значение | Смысл |
|---|---|---|
| `sky_top_color` | из `SKY_TOP_COLORS` | верх неба (кормит `valley.gd`) |
| `sky_horizon_color` | из `SKY_HORIZON_COLORS` | горизонт |
| `ground_horizon_color` | из `SKY_GROUND_HORIZON_COLORS` | низ сферы |
| `sun_dir` | нормаль к солнцу | направление света |
| `sun_color` | (1.0, 0.86, 0.68) | цвет подсветки облаков |
| `cloud_coverage` | 0..1 (погода) | доля неба в облаках |
| `cloud_scale` | 1.8 | масштаб FBM |
| `cloud_speed` | 0.012 | дрейф |
| `cloud_softness` | 0.35 | мягкость краёв |
| `cloud_brightness` | 1.15 | яркость |
| `cloud_shadow_color` | (0.55, 0.58, 0.66) | теневые части |
| `flash` | 0..1 | вспышка молнии |
| `octaves` | 4 (High) / 5 (Ultra) | детализация |

```glsl
vec3 d = normalize(EYEDIR);
float h = max(d.y, 0.04);
vec2 p = d.xz / h * cloud_scale + TIME * cloud_speed * vec2(0.7, 0.3);
float f = fbm(p, octaves);
float cloud = smoothstep(1.0 - cloud_coverage, 1.0 - cloud_coverage + cloud_softness, f);
vec3 lit = mix(cloud_shadow_color, sun_color, pow(clamp(dot(d, sun_dir), 0.0, 1.0), 0.6));
col = mix(col, lit * cloud_brightness, cloud * smoothstep(0.02, 0.25, d.y));
col += flash * vec3(0.35, 0.4, 0.55);   // молния
```

Важно: `valley.gd:_apply_sky` (710) сейчас умеет только `ProceduralSkyMaterial`. В Фазе 3 добавляется ветка `if material is ShaderMaterial: material.set_shader_parameter("sky_top_color", top)` и т.д. — иначе суточный цикл перестанет красить небо.

**Low/Medium — мягкие билборды.** 7 облаков в `ValleyLife` заменяются на `MultiMesh` квадов с процедурной noise-текстурой 128×128 (`ImageTexture`, без внешних ассетов), материал: `billboard_mode = BILLBOARD_ENABLED`, `shading_mode = UNSHADED`, `transparency = ALPHA`, `depth_draw_mode = DEPTH_DRAW_DISABLED`, альфа 0.55–0.75. Выглядит как мягкие «перья» вместо угловатых капсул, стоит 1 draw call.

**Нагрузка:** sky shader — 4–5 октав FBM по пикселям неба (≈ 35–50% кадра на улице): ~0.5–1.0 мс на 1050 Ti при 1632×918. Приемлемо для 30–40 FPS; на Low/Medium — 0.

### 5.6. Дом: стекло, тёплый свет, подшивка крыльца

#### 5.6.1. Баг скриншота `004`

Симптом: через окно видны «полосы стены», стекло читается мутной плёнкой. Причины в текущем коде:
- `glass` — `StandardMaterial3D` с `alpha 0.28`, `CULL_DISABLED` (785–799), наклеен вплотную к бревенчатой стене (`_wall_along_z`, 1610): за стеклом видна та же бревенчатая стена, её швы идут полосами;
- у стекла `albedo` светлый (0.72, 0.85, 0.92) и почти нулевая roughness → днём оно ловит спекуляр стены и «мутнеет»;
- эмиссия включается всем окнам сразу и днём равна нулю, поэтому стекло выглядит плоской плёнкой.

#### 5.6.2. Решение

1. **Шейдер** `world/shaders/window_glass.gdshader`, `render_mode blend_mix, cull_disabled, depth_draw_never, specular_schlick_ggx`.

| Uniform | Значение | Смысл |
|---|---|---|
| `glass_tint` | (0.66, 0.80, 0.88) | цвет стекла |
| `fresnel_power` | 3.0 | сила отражения на скользящих углах |
| `sky_reflection` | 0.45 | доля отражения неба |
| `sky_radiance` | `samplerCube : hint_radiance` | куб неба (F+) |
| `interior_color` | (1.0, 0.78, 0.45) | тёплый свет изнутри |
| `interior_energy` | 0..1 (из `_update_window_glow`) | яркость вечером/ночью |
| `min_alpha` | 0.06 | прозрачность «в лоб» |
| `max_alpha` | 0.55 | прозрачность на скользящем угле |
| `dirt` | 0..1 | пыль/разводы (0.15) |
| `rain_streaks` | 0..1 | потёки в дождь (из погоды) |
| `roughness_value` | 0.05 | гладкость |

```glsl
float F = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), fresnel_power);
vec3 sky = texture(sky_radiance, reflect(-VIEW, NORMAL)).rgb;
ALBEDO = mix(vec3(0.045, 0.05, 0.06), sky, F * sky_reflection);  // тёмная комната + небо
ALPHA = mix(min_alpha, max_alpha, F);
EMISSION = interior_color.rgb * interior_energy * (0.4 + 0.6 * (1.0 - F));
ROUGHNESS = roughness_value + 0.15 * dirt;
SPECULAR = 0.5;
```

2. **Геометрия:** за стеклом — «коробка комнаты» глубиной 4–6 см (`window_interior`, цвет 0.05, 0.05, 0.045, roughness 1.0), а не внешняя бревенчатая стена. `_wall_along_z`/`_wall_along_x` (1598–1632) и `_build_house` (1423–1452) получают `_window_recess(center, size, axis)`: тёмная ниша + стекло на 2 см снаружи проёма. Полосы стены исчезают, потому что за стеклом однородная тёмная поверхность.
3. **Свет:** `_update_window_glow` (689) вместо `StandardMaterial3D.emission_energy_multiplier` пишет `interior_energy` в шейдер (и дублирует в 2 `OmniLight3D` у дома, range 3.5 м, energy `window_light_energy` пресета, `shadow_enabled = false`, включаются при `time_of_day ≥ 0.76` или `≤ 0.22`). SDFGI даёт мягкий bounce от emissive-плоскостей на стены крыльца.
4. **Подшивка крыши крыльца:** материал `soffit` = существующий `wood_light` с множителем цвета **1.22** (константа `SOFFIT_LIGHTEN`), без отдельного батча (тот же материал → тот же draw call). Плюс `bounce_feedback = 0.5` SDFGI на High даёт светлый отражённый свет снизу. В `_house()` (2203) и `_build_stepan_yard` (2134) подшивка получает `cast_shadow = false` — она и так в тени, а тень от неё только шумит.
5. **Ночь:** тёплые окна + SDFGI bounce + `glow` дают «живой» дом; на Medium/GL — без bounce, только эмиссия и один OmniLight.

**Нагрузка:** стекло — 1 draw call на все окна (общий материал), несколько десятков пикселей; 2 OmniLight без теней ≈ 0.1 мс; `window_interior` сливается с существующим батчем `wood_dark`-подобного материала.

### 5.7. Сводка нагрузки Фазы 3

| Элемент | Draw calls | Треугольники | Стоимость кадра |
|---|---|---|---|
| Трава (6000, vertex-only) | 0 (уже 1) | 72k | < 0.2 мс |
| Вода ручья (шейдер) | 0 (уже 1) | без изменений | < 0.3 мс |
| Горы (160×14, smooth) | 0 (уже 1) | 4.5k вместо 2.2k | < 0.5 мс |
| Деревья (3 MultiMesh + ветер) | 0 (уже 3) | ~95k | < 0.4 мс |
| Облака (sky shader) | 0 | 0 | 0.5–1.0 мс |
| Окна (шейдер + ниша) | +0…1 | +~200 | < 0.1 мс |
| Итого к High | **+0…1 draw call** | **+~75k** | **~1.5–2.0 мс** |

Запас 30–40 FPS на 1050 Ti сохраняется, если SDFGI и volumetric остаются в рамках 3.3–3.4.

---

## 6. Динамическая погода и цикл дня/ночи

### 6.1. Состояния и параметры

Новый узел `world/weather/weather_system.gd` (создаётся из `valley.gd` идемпотентно, как `QuestGuide`/`NightSky`).

```gdscript
enum Weather { CLEAR, CLOUDY, OVERCAST, RAIN, FOG }
```

| Состояние | `cloud_coverage` | `fog_mult` | `sun_mult` | `ambient_mult` | `rain_intensity` | `wetness_target` | `wind_gust` |
|---|---|---|---|---|---|---|---|
| CLEAR | 0.15 | 0.80 | 1.00 | 1.00 | 0.00 | 0.00 | 0.50 |
| CLOUDY | 0.45 | 0.90 | 0.90 | 1.00 | 0.00 | 0.05 | 0.80 |
| OVERCAST | 0.80 | 1.10 | 0.55 | 0.95 | 0.00 | 0.15 | 1.10 |
| RAIN | 1.00 | 1.60 | 0.30 | 0.85 | 1.00 | 1.00 | 1.40 |
| FOG | 0.60 | 2.40 | 0.45 | 0.90 | 0.10 | 0.35 | 0.30 |

`fog_mult` умножает `fog_density` и `volumetric_fog_density` пресета (после суточного множителя `FOG_DENSITY_FACTORS`); `sun_mult`/`ambient_mult` — `sun.light_energy` и `ambient_light_energy`; `wind_gust` — uniform травы и качания деревьев.

### 6.2. Стейт-машина

- Смена состояния — раз в `duration` (реальные секунды, 1 сутки = 1080 с = `DAY_LENGTH_SECONDS`).
- Длительности: CLEAR 300–600, CLOUDY 240–480, OVERCAST 180–360, RAIN 240–420, FOG 180–300.
- Переход — взвешенный случайный по матрице (строки нормируются):

| из \ в | CLEAR | CLOUDY | OVERCAST | RAIN | FOG |
|---|---|---|---|---|---|
| **CLEAR** | 0.45 | 0.35 | 0.08 | 0.02 | 0.10* |
| **CLOUDY** | 0.30 | 0.35 | 0.25 | 0.08 | 0.02 |
| **OVERCAST** | 0.08 | 0.37 | 0.30 | 0.23 | 0.02 |
| **RAIN** | 0.02 | 0.28 | 0.30 | 0.35 | 0.05 |
| **FOG** | 0.15 | 0.30 | 0.25 | 0.05 | 0.25 |

\* туман из CLEAR возможен только на рассвете (`time_of_day ∈ [0.20, 0.33]`), иначе вес переносится в CLOUDY. Это даёт «утреннюю дымку» естественно, без отдельного кода.

- Детерминизм: `RandomNumberGenerator` с сидом `hash([WorldState.day, weather_epoch])`; состояние и таймер лежат в `WorldState`, поэтому сон/сейв не «перебрасывают» погоду.
- Плавность: `blend_t = smoothstep(0, 1, min(1, elapsed / BLEND_TIME))`, `BLEND_TIME = 20.0` с. Параметры интерполируются `lerp(from, to, blend_t)` каждый кадр — «щелчков» нет даже при переходе CLEAR → RAIN.
- Дождь не начинается мгновенно: `rain_intensity` — отдельный сглаженный канал (`move_toward(current, target, 0.12/с)`), поэтому первые капли появляются через ~8 с после начала перехода.
- FOG привязан к утру/вечеру: если `time_of_day ∉ [0.18, 0.36] ∪ [0.70, 0.86]`, вес FOG падает до 0.01.

### 6.3. Порядок применения (важно для совместимости с `valley.gd`)

1. `valley.gd:_apply_sky` считает суточные цвета и базовый туман (существующий код).
2. `WeatherSystem` поверх умножает: `env.fog_density = base_day * fog_mult`, `env.volumetric_fog_density = base_day * fog_mult`, `env.ambient_light_energy *= ambient_mult`.
3. `sun.light_energy = SUN_MAX * daylight * sun_mult` (клампится 0.03..0.9).
4. Небо: `sky_clouds.gdshader` получает `cloud_coverage`, `flash`; GL — `ProceduralSkyMaterial` + альбедо облаков-билбордов.
5. Материалы: `wet_surface.gd` (10 Гц) и uniform `wetness` травы/листвы/воды.
6. Геймплей: `weather_gardener.gd` (полив), `pickup_truck.gd` (сцепление), `valley_audio.gd` (дождь/гром).

Нельзя писать `env.fog_density = база * mult` без кэша базы — существующий `_fog_bases` (229, 770–779) уже решает эту проблему; погода обязана использовать его, а не «свою» базу.

### 6.4. Дождь поливает грядки

Грядки: `WorldState.plots` (`growth`, `watered`), рост идёт в `PlotInteractable._process` (448–463) при `watered == true` (`GROWTH_PER_SECOND = 0.008`/с). Ручной полив — `water()` (246).

Новый `world/weather/weather_gardener.gd` (ребёнок `WeatherSystem`):

```gdscript
const RAIN_WATER_RATE := 1.0 / 12.0   # при intensity=1 грядка поливается за 12 с
const MIN_RAIN_TO_WATER := 0.30

var _rain_progress: Dictionary = {}    # plot_id -> 0..1

func _process(delta: float) -> void:
    var rain := weather.rain_intensity
    if rain < MIN_RAIN_TO_WATER:
        return
    for plot_id in WorldState.plots:
        var plot: Dictionary = WorldState.plots[plot_id]
        if String(plot.get("crop", "")).is_empty() or bool(plot.get("watered", false)):
            continue
        var p := float(_rain_progress.get(plot_id, 0.0)) + rain * delta * RAIN_WATER_RATE
        if p >= 1.0:
            _rain_progress[plot_id] = 0.0
            WorldState.apply_intent({
                "action": "set_plot", "plot_id": plot_id,
                "data": {"watered": true},
            })
            EventBus.notification.emit("Дождь полил грядку")   # 1 раз на грядку за дождь
        else:
            _rain_progress[plot_id] = p
```

Правила:
- порог `MIN_RAIN_TO_WATER = 0.3` — морось не поливает, ливень поливает за 12 с;
- прогресс сбрасывается, когда `rain_intensity < 0.05` дольше 30 с, и после `day_changed` (вода «испаряется» — существующий сброс `watered` в `WorldState`, 295–298);
- `set_plot` идёт через `apply_intent` — сохранение, событие `plot_changed`, кооп-готовность;
- UI не меняется: подсказка грядки уже показывает «полито».

### 6.5. Мокрый пикап: сцепление по поверхности

Сейчас `_on_road_surface()` (560) — только прямоугольник дороги, физика не зависит от покрытия. Добавляется `surface_grip(point) -> float`:

| Поверхность | Сухо | Мокро (wetness = 1) |
|---|---|---|
| Асфальт/дорога (`ROAD_RECT`) | 1.00 | 0.82 |
| Тропа/площадка (`ValleyBuilder._path_rects`) | 0.95 | 0.70 |
| Трава/двор (всё остальное) | 0.88 | 0.66 |
| Размокшая тропа (`path` + `wetness > 0.8`) | — | 0.60 |

Формулы в `pickup_truck.gd` (константы 122–134 сохраняются как база):

```gdscript
var grip := surface_grip(global_position) * lerpf(1.0, wet_grip_factor, wetness)
var accel := ENGINE_ACCEL * grip
var brake := BRAKE_ACCEL * lerpf(1.0, 0.75, 1.0 - grip)
var max_speed := MAX_FORWARD_SPEED * lerpf(0.80, 1.0, grip)
# мягкий занос на скользком: боковой снос растёт со скоростью и падением сцепления
_slide = move_toward(_slide + steer_input * (1.0 - grip) * absf(_speed) * 0.35 * delta,
                    0.0, 6.0 * delta)
```

- `wet_grip_factor = 0.85` (глобальный множитель мокрости);
- `_slide` добавляется к смещению кузова/колёс визуально и к `velocity` на 15% — без аркадного «льда»;
- порог заметности: при `wetness < 0.15` разница < 2%, игрок её не чувствует; при ливне тормозной путь растёт ~1.5×;
- звук: `set_motion(speed_ratio, on_road, wetness)` — в дождь шины шуршат громче и глуше;
- брызги из-под колёс: `weather_quality ≥ 2`, 60–120 частиц, только на мокрой траве/тропе.

Поверхность отдаёт `ValleyBuilder.surface_at(x, z) -> int` (0 трава, 1 тропа, 2 дорога): новый публичный метод, использующий уже существующие `_path_rects` (587) и `ROAD_RECT`. Без него пикап не узнает, где едет.

### 6.6. Туман уменьшает видимость

- FOG: `fog_mult = 2.4`, `fog_depth_begin = 4`, `fog_depth_end = min(base_end, 70)`.
- RAIN: `fog_mult = 1.6`, `fog_depth_end = min(base_end, 140)`.
- `camera.far` **не меняется** (минимум `SKYLINE_FAR = 280`, иначе долина «обрывается»); видимость режет только туман, без поппинга.
- На High/Ultra volumetric fog в тумане получает `density × 3.0`, `anisotropy 0.35` — «молочная стена» в низинах, при этом горы сверху остаются видны.
- HUD: при `fog_mult ≥ 1.8` в `PerfBox`/уведомлении — «Туман: видимость ~70 м» (одноразово, без спама).

### 6.7. Мокрость (`wetness`) и визуал

Интегратор в `WeatherSystem`:

```gdscript
var target := weather.wetness_target
var rate := 0.16 if target > wetness else 0.02   # намокнуть быстро, сохнуть медленно
wetness = move_toward(wetness, target, rate * delta)
```

`world/weather/wet_surface.gd` хранит базовые `roughness`, `metallic_specular`, `albedo_color` каждого материала в `ValleyBuilder._materials` и раз в 0.1 с (только если `wetness` изменился > 0.01) применяет:

| Материал | roughness сухо → мокро | albedo множитель |
|---|---|---|
| `stone`, `stone_dark` | 0.97 → **0.62** | 1.00 → 0.80 |
| `path`, `dirt`, `soil` | 0.96 → **0.70** | 1.00 → 0.82 |
| `wood*`, `log*`, `roof*` | 0.96 → 0.80 | 1.00 → 0.88 |
| `grass` (шейдер) | 0.97 → 0.62 | 1.00 → 0.85 |
| `glass` (шейдер) | 0.05 → 0.05 | +потёки `rain_streaks` |

Дополнительно: `metallic_specular += 0.04 * wetness` для камня (мокрый блик), лужи — 6–8 `Decal` 1.5×1.5 м у дома и на тропе (только `weather_quality ≥ 3`), с `albedo` тёмным и roughness 0.02.

### 6.8. Звук дождя и грома

`world/valley/valley_audio.gd` — процедурный синтез, без внешних ассетов:

- дождь: белый шум → два полосовых фильтра (300–1200 Гц и 2–6 кГц), громкость `rain_intensity * 0.55`, шум обновляется раз в 0.25 с;
- гром: пуассоновский таймер `λ = rain_intensity * 1/40 с` при `rain_intensity > 0.7`; сначала вспышка (`sky_clouds.flash = 1.0`, затухание 0.92/кадр ≈ 0.25 с; `sun.light_energy += 0.15` на 2 кадра), затем через 1.2–3.5 с — низкочастотный рокот 3–6 с (фильтр 120 Гц + шум);
- громкость дождя падает в помещении (проверка `is_inside_house` по AABB дома) на 40% и добавляет «шум по крыше»;
- опция «Молнии» в настройках (фотосенситивность), по умолчанию включена; сохранение в `user://settings.cfg`, секция `graphics`.
- Бюджет: +2 `AudioStreamPlayer`, генерация 1–2 с шума при старте (~176 КБ RAM), CPU < 1%.

### 6.9. Атмосфера (что и когда включается)

| Эффект | Реализация | Пресет |
|---|---|---|
| Лучи сквозь деревья | volumetric fog + `light_volumetric_fog_energy` + anisotropy | High (мягко), Ultra |
| Утренняя дымка | FOG-вес на рассвете + depth fog | все, кроме Low? Low — depth fog есть |
| Дым из трубы | уже есть `AmbientFX` CPUParticles | все |
| Пылинки в свете | `GPUParticles3D`, 12×6×12 м вокруг игрока, additive, только при солнце > 0.2 и CLEAR/CLOUDY | High 128, Ultra 512 |
| Звёздная ночь и закат | `night_sky.gd` + палитры `SKY_*` | все |
| Влажный блеск | `wet_surface.gd` | все (на Low — только roughness, без декалей) |

### 6.10. Сохранение и тесты погоды

`WorldState` (версия сейва **2**):

```gdscript
var weather_state: String = "clear"     # имя состояния
var weather_target: String = "clear"    # куда идём (для плавного перехода)
var weather_timer: float = 0.0          # до следующей смены, с
var wetness: float = 0.0                # 0..1
```

- `SaveManager` миграция v1 → v2: если ключей нет — `clear`, `wetness = 0`; старые сейвы грузятся без ошибок.
- `WorldState.apply_intent({"action": "set_weather", ...})` — для кооп-синхронизации и тестов.
- Headless-тест `tests/test_weather.gd` (Фаза 4): 10 минут симуляции с шагом 0.5 с, проверки — состояния только из enum, сумма весов = 1, дождь поливает 6 грядок за ≤ 12 с при `intensity = 1`, `surface_grip` возвращает табличные значения, `wetness` намокает/сохнет по формуле, save/load roundtrip, узлы не текут (`is_instance_valid` после `queue_free`).

### 6.11. Куда вешать (файлы Фазы 4)

| Файл | Роль |
|---|---|
| `world/weather/weather_system.gd` | стейт-машина, blend, запись в `Environment`/солнце/uniform'ы |
| `world/weather/weather_gardener.gd` | автополив грядок |
| `world/weather/wet_surface.gd` | мокрые материалы и лужи |
| `world/weather/rain_fx.gd` | частицы дождя/брызг, вспышки |
| `world/valley/valley.gd` | создание узлов, передача `time_of_day`, вызов порядка применения |
| `world/valley/valley_audio.gd` | дождь и гром |
| `entities/vehicle/pickup_truck.gd` | сцепление и занос |
| `world/valley/valley_builder.gd` | `surface_at()` |
| `core/world_state.gd`, `core/save_manager.gd` | поля погоды и миграция сейва |

---

## 7. Поэтапный план реализации

Общие правила фаз:
- каждая фаза — отдельная ветка/коммит (коммитить будет человек, не этот документ), чтобы откат был `git revert` одной фазы;
- после каждой фазы — прогон headless-тестов, smoke-теста на целевых GPU и 3 скриншота в `docs/screens/phaseN/`;
- метрики пишем в `docs/perf/phaseN_<preset>.txt` (FPS, frame ms, draw calls, primitives, VRAM, размер `.exe`).

### 7.1. Протокол замеров (общий)

1. **FPS**: `--smoke-test` (уже печатает `fps`, `draw_calls`, `primitives`, `rs_draw_calls`, `rs_primitives`, `valley.gd:792–838`). Добавить флаг `--preset <low|medium|high|ultra>`, который применяет пресет **без записи** в `user://settings.cfg` (иначе замер испортит настройки игрока).
2. **VRAM**: `Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED)` в тот же smoke-вывод.
3. **Скриншоты**: 3 фиксированные позы из интро (`valley.gd:567–589`): «общий план долины», «ручей и колесо», «двор и дом»; время суток 0.34 (утро), 0.50 (полдень), 0.78 (вечер). Одинаковые позы между фазами — визуальный дифф.
4. **Размер `.exe`**: `Get-Item build\*.exe | Select Length` до/после фазы.
5. **GL-сборка** проверяется отдельно на HD 8670M / Intel UHD; Forward+ — на GTX 1050 Ti и, если есть, RTX 3060.

### 7.2. Фаза 1 — пресеты, Forward+, SDFGI, `env_ultra.tres`

**Цель:** четыре честных пресета, которые реально включают/выключают эффекты; High впервые получает SDFGI; Ultra существует как файл и пункт меню.

Задачи:

- [x] 1.0. Зафиксировать, как собирается GL-сборка (см. 2.3): отдельный `project.godot` / `--rendering-method`. Записать в `docs/ARCHITECTURE.md` §5.1. (Сделано в CI: `.github/workflows/release.yml` патчит `project.godot` на `gl_compatibility` / `opengl3` и собирает `GLCompat.exe`.)
- [x] 1.1. `core/graphics_settings.gd`: добавить `"ultra"` в `PRESETS`, новые ключи из 3.9, функцию `get_renderer_kind() -> String` (`"gl_compatibility"` / `"forward_plus"`), `is_forward_plus()`.
- [x] 1.2. `_apply_environment_features(env, cfg)`: SDFGI, SSAO, SSIL, volumetric, glow, tonemap, adjustment, fog. Обязательно `env.duplicate(true)` при `env_duplicate` — иначе переключение пресетов мутирует общий ресурс.
- [x] 1.3. `_apply_shadow_mode(sun, cfg)`: 1/2/4 каскада, `split_1..3`, `blend_splits`, 16-bit depth, atlas.
- [x] 1.4. `_apply_renderer_limits(cfg)`: `msaa_3d/2d`, `screen_space_aa`, `scaling_3d`, `scaling_3d_mode`, `ProjectSettings` shadow size/soft filter, anisotropic.
- [x] 1.5. `get_available_presets()` → 4 пресета; на GL отдавать только `["low","medium"]`, на Forward+ — все.
- [ ] 1.6. `detect_preset_for_adapter()` v2: HD/UHD/Intel HD → `low`; GTX 1050–1660 / Iris Xe → `high`; RTX 30/40, RX 6000+ → `ultra` (только Forward+); неизвестный → `medium`. В GL `high/ultra` не предлагать. *(Частично: `low`/`ultra` распознаются и Ultra закрыт на GL, но средний класс (GTX 1050–1660, Iris Xe) намеренно остаётся `medium` — High автоопределением не включается, тест фиксирует `GTX 1650 → medium`.)*
- [x] 1.7. `world/lighting/env_low.tres`, `env_medium.tres`, `env_high.tres` — привести к таблицам 3.2–3.5 (главное: убрать SSIL из High, shadow 2048, `sdfgi_enabled = true`).
- [x] 1.8. Создать `world/lighting/env_ultra.tres` (3.10) — на первом шаге с `ProceduralSkyMaterial`, shader неба подключится в Фазе 3.
- [x] 1.9. `ui/pause_menu.tscn` + `ui/pause_menu.gd`: `UltraButton` в `PresetRow`, доступность по рендеру; `open()`/`_update_buttons()` (135–138) обновить.
- [ ] 1.10. `tests/test_core.gd`: 4 пресета, наличие всех ключей, существование `.tres`, `detect_preset_for_adapter("NVIDIA GeForce GTX 1050 Ti") == "high"`, GL-запреты (на low/medium `ssao/ssil/sdfgi/volumetric == false`). *(Частично: 4 пресета, `.tres`, ключи и GL-запреты проверяет `tests/test_presets.gd`; в `tests/test_core.gd` остались только `detect_preset_for_adapter`/`has_preset`, до контракта 1.10 он не доведён.)*
- [x] 1.11. Новый `tests/test_presets.gd`: для каждого пресета `apply_preset` не падает без сцены, значения в допустимых диапазонах, `save_preset` пишет `settings.cfg`, повторный `apply` идемпотентен (high → low → high даёт те же значения).
- [x] 1.12. `--preset <name>` в `valley.gd` для замеров без сохранения.
- [x] 1.13. Обновить `docs/ARCHITECTURE.md` §5.1 (таблица пресетов) и `docs/ROADMAP.md` (пункт «графика»).

**Файлы:** `core/graphics_settings.gd`, `world/lighting/env_*.tres`, `env_ultra.tres`, `ui/pause_menu.*`, `world/valley/valley.gd`, `tests/test_core.gd`, `tests/test_presets.gd`, `docs/*.md`.

**Критерии приёмки:**

| Проверка | Порог |
|---|---|
| Переключение Low → Ultra в меню без перезапуска | 4 кнопки, применяется за < 0.5 с |
| Low (GL, HD 8670M) | ≥ 30 FPS, draw calls ≤ 250, статика < 30k, VRAM ≤ 0.7 ГБ |
| Low (GL, Intel UHD 620) | ≥ 60 FPS при 960×540 |
| Medium (GL, GTX 1050 Ti) | ≥ 60 FPS при 1600×900 |
| **High (F+, GTX 1050 Ti)** | **30–40 FPS** при 1632×918, VRAM ≤ 2.9 ГБ, SDFGI виден (нет световых «дыр» в сарае) |
| Ultra (F+, RTX 3060) | 30–40 FPS при 2560×1440, VRAM ≤ 4.5 ГБ |
| Стабильность | нет кадров > 100 мс после прогрева; 5 минут без утечек VRAM |
| Скриншоты | 3 позы × 4 пресета, разница High/Ultra читается (тени, SSIL, дальность) |

### 7.3. Фаза 2 — 2K CC0-текстуры, окна, подшивка крыши

**Цель:** убрать «пластик» и починить окна со скриншота `004`; материалы получают фактуру 2K, но остаются в стилистике.

Задачи:

- [ ] 2.1. Скачать CC0-наборы (после согласования, не в рамках этого документа) в `assets/pbr2k/<key>/`: 7 триад из 4.2; рядом `LICENSE_*.txt`.
- [ ] 2.2. `docs/ASSET_LICENSES.md`: реестр источник/автор/лицензия/дата.
- [ ] 2.3. Импорт по 4.3 (VRAM Compressed, mipmaps, нормали `normal_map=1`, roughness red).
- [ ] 2.4. `valley_builder.gd:_load_pbr` (873): параметр `root_dir`, цепочка `pbr2k → pbr (1K) → тайл → цвет`; `pbr_folder` из пресета.
- [ ] 2.5. `_setup_materials` (662): ключи `bark`, `shingle`, `soffit`, `window_interior` (дорога по-прежнему `path`); нормали 2K `normal_scale = 0.5`; трипланар для `log*`; `uv1_scale = TEX_PER_METRE`.
- [x] 2.6. `_world_uv_mesh` (1012): детерминированный поворот UV 90° для чётных батчей + сдвиг 0.37 тайла (анти-повтор).
- [x] 2.7. `world/shaders/window_glass.gdshader` + `_window_recess()` в стенах (1598–1632, 1423–1452); `window_interior`.
- [ ] 2.8. `valley.gd:_update_window_glow` (689): писать `interior_energy` в шейдер; 2 `OmniLight3D` у дома с `window_light_energy` пресета.
- [x] 2.9. `soffit = wood_light * 1.22`, `cast_shadow = false`; проверить SDFGI bounce на High.
- [ ] 2.10. Тест `tests/test_materials.gd`: ключи материалов существуют, у 2K-наборов текстуры загрузились (headless `load` возвращает не-null), стекло — `ShaderMaterial`, `window_interior` — StandardMaterial.
- [ ] 2.11. Замер размера: `.exe` до/после; VRAM на Low/High.

**Файлы:** `assets/pbr2k/**`, `assets/pbr/**` (1K остаётся), `world/shaders/window_glass.gdshader`, `world/valley/valley_builder.gd`, `world/valley/valley.gd`, `docs/ASSET_LICENSES.md`, `tests/test_materials.gd`.

**Критерии приёмки:**

| Проверка | Порог |
|---|---|
| Прирост `.exe` | **+80…150 МБ** (цель 120–140) |
| VRAM текстур | High ≤ 160 МБ, Low ≤ 35 МБ |
| Окна (скрин `004`) | нет полос стены, видно отражение неба, вечером тёплый свет 0.76–0.84 |
| Подшивка | светлее на 15–25% при полудне, виден мягкий bounce |
| FPS High | падение не более 8% относительно Фазы 1 |
| draw calls | +0 (материалы переиспользуют существующие ключи) |
| Low/Medium | не тянут 2K (VRAM не растёт), визуально без регрессии |

### 7.4. Фаза 3 — трава, вода, горы, деревья, облака

**Цель:** «живая» долина: густая трава с приминанием, вода с глубиной и пеной, сглаженные горы со снегом, многослойные кроны с ветром, мягкие облака.

Задачи:

- [ ] 3.1. `world/shaders/grass_field.gdshader` (5.1); `GRASS_SHADER` из `valley_builder.gd` удаляется/остаётся fallback для GL.
- [ ] 3.2. `GRASS_TARGET` 3000 → **6000**, `GRASS_TARGET_MAX` в пресете; `apply_vegetation_density` учитывает новую базу; заполнение буфера — как сейчас (сначала двор, потом диск).
- [ ] 3.3. `world/valley/grass_interaction.gd` + создание в `valley.gd` (по образцу `_ensure_quest_guide`), передача `player_pos`, `truck_pos`, `wind_gust`, `wetness`.
- [ ] 3.4. `world/shaders/stream_water_plus.gdshader`, `stream_water_compat.gdshader`; `StreamLife._apply_water_shader` (211) выбирает по рендеру; `valley.gd:_flow_water` (617) отключается на Forward+ (течение в шейдере), остаётся для GL-fallback.
- [ ] 3.5. `KvassModels.make_mountain_ring_mesh` (1472): 160×14, сглаженные нормали, мягкие склоны; `world/shaders/mountain_rock.gdshader`; назначение на `MountainRing` в `_build_mountains` (2588).
- [ ] 3.6. `make_pine_tree_mesh` (1277), `make_birch_tree_mesh` (1339), новый `make_oak_tree_mesh`; `valley_builder._build_forest` (2830) использует oak вместо fallback-ели (2842).
- [ ] 3.7. `world/shaders/foliage_wind.gdshader` → `material_override` на 3 MultiMesh леса.
- [ ] 3.8. `world/shaders/sky_clouds.gdshader`; `env_high.tres`/`env_ultra.tres` получают ShaderMaterial; `valley.gd:_apply_sky` (710) — ветка для ShaderMaterial (иначе суточный цикл сломается).
- [ ] 3.9. `valley_life.gd`: для Low/Medium — билборд-облака (`_cloud_mesh`, 216) с процедурной noise-текстурой; для High/Ultra — `Clouds` скрыт (облака в небе).
- [ ] 3.10. Тесты: `tests/test_shaders.gd` — файлы существуют, `Shader.code` не пуст, материалы назначены (`material_override` — ShaderMaterial); headless не компилирует GPU-шейдеры, поэтому обязателен ручной визуальный чек.
- [ ] 3.11. Замеры High/Ultra и 3 скриншота.

**Файлы:** `world/shaders/grass_field.gdshader`, `stream_water_plus.gdshader`, `stream_water_compat.gdshader`, `mountain_rock.gdshader`, `foliage_wind.gdshader`, `sky_clouds.gdshader`, `world/valley/grass_interaction.gd`, `world/valley/valley_builder.gd`, `world/valley/valley.gd`, `world/valley/stream_life.gd`, `world/valley/valley_life.gd`, `assets/models/custom/kvass_models.gd`, `tests/test_shaders.gd`.

**Критерии приёмки:**

| Проверка | Порог |
|---|---|
| Трава | визуально ≥ 2× плотнее High; приминание видно под игроком и под колёсами пикапа; на Low остаётся 1080 пучков |
| Вода | прозрачность по глубине, пена у берегов/камней, блики и отражение неба; на GL — без depth-текстуры, но читаемо |
| Горы | склоны сглажены, снег только выше линии и на пологих участках; 1 draw call |
| Деревья | 3 MultiMesh, ~95k треугольников, ветер без «резины», просветы между ярусами |
| Облака | High/Ultra — мягкие FBM, Low/Medium — билборды; угловатых капсул нет |
| Draw calls | +0…1 к Фазе 2 |
| FPS High (1050 Ti) | ≥ 30; падение к Фазе 2 не более 10% |
| FPS Low (GL) | не ниже 30 на HD 8670M; шейдер травы GL-совместим (без `OUTPUT_IS_SRGB`-сюрпризов) |

### 7.5. Фаза 4 — динамическая погода

**Цель:** погода как геймплей: дождь поливает, мокро скользит, туман прячет, вечер живёт.

Задачи:

- [ ] 4.1. `world/weather/weather_system.gd` — enum, матрица, длительности, blend 20 с, RNG от дня, запись в `WorldState`.
- [ ] 4.2. `core/world_state.gd` — поля `weather_state/target/timer/wetness`, intent `set_weather`; `core/save_manager.gd` — миграция v1 → v2.
- [ ] 4.3. `world/weather/rain_fx.gd` — `GPUParticles3D` (F+) / `CPUParticles3D` (GL), 400–4000 по `weather_quality`; брызги при `quality ≥ 3`; следование за игроком.
- [ ] 4.4. `world/weather/wet_surface.gd` — мокрые материалы 10 Гц, лужи-декали.
- [ ] 4.5. `world/weather/weather_gardener.gd` + тест автополива.
- [ ] 4.6. `valley_builder.surface_at(x, z)` — трава/тропа/дорога; `pickup_truck.gd` — `grip`, `_slide`, изменённые `accel/brake/max_speed`.
- [ ] 4.7. `valley.gd` — создание погодных узлов, порядок применения (6.3), `flash` неба, `sun_mult`/`ambient_mult`.
- [ ] 4.8. `valley_audio.gd` — дождь/гром, опция «Молнии».
- [ ] 4.9. `tests/test_weather.gd` (6.10) + `tests/test_pickup.gd` дополнить проверками сцепления.
- [ ] 4.10. Финальный smoke-прогон 4 пресетов × 3 времени суток × 2 погоды (ясно/дождь), метрики в `docs/perf/`.

**Файлы:** перечислены в 6.11 + `tests/test_weather.gd`, `tests/test_pickup.gd`, `ui/pause_menu.*` (опция молний), `docs/perf/*`.

**Критерии приёмки:**

| Проверка | Порог |
|---|---|
| Переходы | 5 состояний, плавно за 20 с, без «щелчков» цвета/тумана |
| Автополив | 6 грядок при ливне за ≤ 12 с, уведомление 1 раз на грядку |
| Пикап | мокрая трава — тормозной путь ~1.5×, занос заметен, сухая дорога без изменений |
| Туман | видимость ~70 м, `camera.far` не меняется, поппинга нет |
| Мокрость | камень/дорога блестят, дерево темнеет; сохнет за ~50 с после дождя |
| Звук | дождь/гром синхронны с интенсивностью, опция молний работает |
| FPS High в дождь | ≥ 25 (допустимая просадка), VRAM ≤ 3.1 ГБ |
| Сейв | v1 грузится, v2 roundtrip, погода восстанавливается |

### 7.6. Тесты бюджета: что пересмотреть

Сейчас лимиты зашиты в двух местах и не учитывают пресет/рендер:

| Место | Сейчас | Проблема | Решение |
|---|---|---|---|
| `tests/test_step2.gd:91` | `batch_count <= 24` | новые материалы (`bark`, `shingle`, `soffit`, `window_interior`) могут добавить батчи | переиспользовать существующие ключи (`soffit = wood_light`, `window_interior` — слить с существующим тёмным деревом), иначе лимит сделать рендер-зависимым |
| `tests/test_step2.gd:92` | `triangles < 30000` | горы 2.2k → 4.5k, ниши окон +~200 | `30_000` для GL, `45_000` для Forward+ (High/Ultra), проверять по `GraphicsSettings.get_renderer_kind()` |
| `tests/test_step2.gd:101` | `multimesh_count == 3` | облака/трава не должны попасть в прямые дети `ValleyBuilder` | сохранить структуру: трава — под holder, облака — в `ValleyLife` |
| `valley.gd:35–37` | FPS ≥ 30, draw ≤ 250, prim < 30 000 | smoke гоняет только сохранённый пресет | добавить `--preset`, печатать `renderer` и `vram_mb`; для Forward+ порог FPS 25–30 на High (цель 30–40) |
| `tests/test_core.gd:272–286` | low/high есть | нет ultra и новых ключей | расширить по 1.10 |
| Новый `tests/test_presets.gd` | — | нет проверки матрицы | ключи/диапазоны/идемпотентность |

Ключевое правило: **не повышать лимит `24 батча` для GL**. Если новые материалы не влезают — сливать их с существующими, а не ослаблять бюджет: 250 draw calls включают лес, траву, пропы и UI, и запас нужен.

---

## 8. Риски, открытые проверки, откат

### 8.1. VRAM 4 ГБ у GTX 1050 Ti при 2K + SDFGI

Оценка на High (1632×918, SDFGI 4 каскада, тени 2048, 2K-текстуры):

| Статья | Оценка |
|---|---|
| Windows + драйвер + браузер (вне игры) | 400–900 МБ |
| 2K BPTC-текстуры (7 триад) | ~120 МБ |
| SDFGI (4 каскада, min cell 1.0 м) | 250–400 МБ |
| Shadow atlas 2048 + depth | 20–30 МБ |
| Volumetric fog froxel-буфер | 15–25 МБ |
| MSAA 2× + render targets 1632×918 | 60–100 МБ |
| Геометрия, MultiMesh, звук, прочее | 150–250 МБ |
| **Итого игра** | **~0.7–1.0 ГБ** |
| **Итого с системой** | **1.1–1.9 ГБ** |

Запас есть, но не «впритык к 4 ГБ» только если SDFGI не разрастётся. Меры:
- High: `sdfgi_cascades = 4`, `min_cell_size = 1.0`; при просадке — 3 каскада / 1.5 м (визуально почти не заметно в долине 240 м).
- `ssil` на High выключен (см. 3.3); `ssao` — дешёвый.
- При `VRAM > 2.9 ГБ` или FPS < 25 на 1050 Ti — авто-переключение на **High-Lite** (скрытый пресет: SDFGI off, SSAO+SSIL on, тени 2048, volumetric 0.004). Игрок видит «High», получает стабильные 30+.
- FSR1 при `scaling_3d = 0.85` снижает fill-rate на ~28% — оставить, если артефактов меньше, чем выигрыш.

### 8.2. Компиляция шейдеров и stutters

Новые шейдеры (трава, вода, горы, листва, небо, стекло) компилируются при первом появлении материала. На Vulkan это 1–3 с «замираний» при входе в долину; на GL — при первом кадре каждого материала.

Меры:
- `WARMUP_FRAMES` в smoke-тесте поднять с 20 до **60** (иначе замер ловит компиляцию и врёт).
- Экран загрузки/заставка на 1.5–2 с с панорамой камеры, за которую успевают скомпилироваться шейдеры; либо скрытая «прогревочная» сцена с каждым материалом в кадре.
- Не создавать материалы per-instance: все `ShaderMaterial` — синглтоны в `ValleyBuilder`/`StreamLife`.
- Включить кэш пайплайнов Godot (`rendering/shader_compiler/shader_cache/enabled = true`, проверить наличие в 4.4) и не чистить `.godot/shader_cache` между запусками.
- Перед релизом — прогон «первый запуск на чистой машине» с замером времени до играбельного кадра.

### 8.3. Вес `.exe` и лимиты GitHub

- Базовый `.exe` (сейчас) + 2K-текстуры = ориентировочно **180–260 МБ**; лимит GitHub Release на файл — **2 ГБ**, запас большой.
- Исходные JPG 2K (30–60 МБ) попадают в git; это допустимо, но следить, чтобы репозиторий не перевалил за ~1 ГБ. При росте — Git LFS только для `assets/pbr2k/**`.
- BPTC-данные не коммитим: они генерируются импортом в `.godot/imported/`, а `.godot/` в `.gitignore` (проверить, что `build/` тоже игнорируется).
- Один файл JPG не должен превышать 10 МБ (лимит GitHub на файл 100 МБ — не приближаемся).

### 8.4. GL Compatibility

| Риск | Митигация |
|---|---|
| SSAO/SSIL/SDFGI/volumetric молча игнорируются | пресеты Low/Medium вообще без этих полей; в меню High/Ultra заблокированы |
| Нет `DEPTH_TEXTURE` в spatial-шейдере | `stream_water_compat.gdshader` с прокси-глубиной по `across` |
| Sky shader с FBM может не работать | на GL остаётся `ProceduralSkyMaterial`, облака — билборды |
| `hint_radiance` куб неба ограничен | отражение воды/стекла — константный `sky_tint` |
| `GPUParticles3D` в GL ненадёжны | `weather_quality ≤ 2`, только `CPUParticles3D` |
| FSR2/FSR1 отсутствуют | bilinear + `scaling_3d = 0.75` |
| Драйверы HD 8670M (OpenGL 3.3) | приёмка на реальном железе; fallback — `StandardMaterial3D` для всех новых шейдеров |
| MSAA 2× дорог | на Low выключен, FXAA |

### 8.5. Визуальные риски

- **2K-фототекстуры спорят с лоу-поли.** Нормали 0.5, тёплая тонировка, обязательный просмотр 3 скриншотов на пресет. Если «обои» — снижать `normal_scale` до 0.35 и размывать roughness.
- **Сглаженные горы могут потерять стилизованность.** Оставляем плоские фасетки на гребне и снеговой границе; если «пластилиново» — вернуть часть фасеток (сглаживать только нижние 60% склонов).
- **Трава 6000 может выглядеть «щёткой».** Спад плотности `r = R * u^0.68` (уже есть, 313) + цветовые вариации + ветер; при переборе — 5000 на High.
- **Небо FBM может «шуметь» и мерцать.** `cloud_speed` мал, `octaves` 4 на High, temporal-сглаживание небо не имеет — держать `cloud_softness ≥ 0.3` и не включать TAA.
- **Стекло с `depth_draw_never`** может сортироваться неверно при двух окнах в кадре; проверить на вечернем скриншоте, при необходимости — `depth_prepass_alpha` и `render_priority`.
- **Дождь «коробкой»** вокруг камеры: emission box 30×12×30 м, fade по краям, следование за игроком с шагом 1 м.

### 8.6. Геймплейные и данные

- **Сцепление пикапа** может сломать существующие проверки `tests/test_pickup.gd` (скорости/дистанции). Сначала прогнать тесты с `wetness = 0` (должно быть 1:1), потом добавлять мокрость.
- **Автополив** использует `apply_intent`, а не прямую запись — иначе рассинхрон с сейвом/коопом. Порог и скорость полива — константы в одном месте.
- **Сейв v2**: старые сейвы без погоды грузятся (`clear`, `wetness = 0`). Неизвестные ключи уже игнорируются (`SaveManager`), но миграцию всё равно добавить явно.
- **RNG погоды** зависит от `WorldState.day`; после сна/загрузки погода не должна «перескакивать» — таймер и состояние хранить в сейве.
- **Тесты headless** не измеряют GPU и не компилируют шейдеры: зелёный CI не равен «визуал принят». Обязателен ручной чек-лист скриншотов.

### 8.7. Открытые технические проверки

| # | Что проверить | Где/как | Влияние |
|---|---|---|---|
| 1 | Как реально собирается GL-сборка (renderer override) | `export_presets.cfg` preset.1, запуск `--rendering-method` | без этого GL-пресеты бессмысленны |
| 2 | Память SDFGI на 1050 Ti (4 каскада / 1.0 м) | RenderDoc / `RENDER_VIDEO_MEM_USED` | High может не влезть в 4 ГБ |
| 3 | FSR1 при 0.85 против bilinear | 3 скриншота + FPS | шиммер/мыло |
| 4 | `volumetric_fog_sky_affect` есть ли в 4.4 | инспектор Environment | иначе убрать поле |
| 5 | Учитывает ли SDFGI эмиссию окон | вечерний скриншот, bounce на подшивке | иначе только OmniLight |
| 6 | `DEPTH_TEXTURE` и `hint_radiance` в GL | тестовая сцена | нужен compat-шейдер |
| 7 | `GPUParticles3D` в GL Compatibility | запуск на HD 8670M | иначе только CPU |
| 8 | BPTC действительно в `.pck` (не PNG/RGBA) | размер `.pck`, `--verbose` импорт | бюджет `.exe`/VRAM |
| 9 | Цвет травы в F+ и GL (sRGB/`OUTPUT_IS_SRGB`) | 2 скриншота | цветовой сдвиг |
| 10 | Сортировка прозрачного стекла | вечер, два окна в кадре | артефакты |
| 11 | Батчи после новых материалов | `tests/test_step2.gd:91` | лимит 24 |
| 12 | Время импорта 21 карты 2K | первый импорт | 1–3 мин, не в CI |
| 13 | Размер `.exe` после Фазы 2 | `Get-Item build\*.exe` | 80–150 МБ |
| 14 | `env.duplicate` и кэши `_ambient_bases`/`_fog_bases` | 10 переключений пресета | утечка словарей / «залипание» |
| 15 | Тени 4 каскада 4096 на Ultra | VRAM/фпс RTX | память |
| 16 | Дождь на GL (400 CPU-частиц) | HD 8670M | FPS |
| 17 | Anisotropic 4× на старых драйверах | HD 8670M | артефакты/скорость |
| 18 | Совместимость сейва v1 → v2 | загрузка старого слота | потеря прогресса |

### 8.8. План отката

Откат — по фазам, каждая независима:

| Фаза | Как откатить | Что останется рабочим |
|---|---|---|
| 1 | `git revert` коммита фазы; вернуть `env_high.tres`, удалить `env_ultra.tres`, откатить `graphics_settings.gd` | текущие 3 пресета, GL-сборка |
| 2 | `pbr_folder` → `pbr` (1K) в пресетах (код уже с fallback); вернуть `glass` StandardMaterial и `_window_recess` выключить флагом | игра без 2K, окна старые (баг 004 вернётся) |
| 3 | флаги `FEATURE_GRASS_SHADER`, `FEATURE_WATER_SHADER`, `FEATURE_SKY_CLOUDS`, `FEATURE_MOUNTAIN_SHADER`, `FEATURE_FOLIAGE_WIND` в `GraphicsSettings` (по умолчанию true; false → старые материалы/меши) | старый визуал, без новых шейдеров |
| 4 | флаг `FEATURE_WEATHER`; при false `WeatherSystem` не создаётся, `wetness = 0`, сцепление 1.0, звук дождя выключен | погоды нет, геймплей прежний |

Дополнительно:
- **Аварийный режим**: `user://settings.cfg` → `preset=low`; либо запуск с `--preset low` (флаг из 1.12) — работает даже если меню сломано.
- **Ассеты не удаляем**: `assets/pbr` (1K) и `assets/pbr2k` сосуществуют; переключение папки — одна строка в пресете.
- **Тесты бюджета** держим в одном месте (константы в `tests/` и `valley.gd`), чтобы откат не оставил «полулимиты».
- Перед каждой фазой — тег (например `graphics-phase1`) и запись метрик в `docs/perf/`; откат всегда до тега.

---

## Приложение A. Новые и изменяемые файлы (сводно)

**Новые:**

```
world/lighting/env_ultra.tres
world/shaders/grass_field.gdshader
world/shaders/stream_water_plus.gdshader
world/shaders/stream_water_compat.gdshader
world/shaders/mountain_rock.gdshader
world/shaders/foliage_wind.gdshader
world/shaders/sky_clouds.gdshader
world/shaders/window_glass.gdshader
world/valley/grass_interaction.gd
world/weather/weather_system.gd
world/weather/weather_gardener.gd
world/weather/wet_surface.gd
world/weather/rain_fx.gd
assets/pbr2k/**                      (7 триад + лицензии)
docs/ASSET_LICENSES.md
docs/GRAPHICS_PLAN.md                (этот файл)
tests/test_presets.gd
tests/test_materials.gd
tests/test_shaders.gd
tests/test_weather.gd
docs/screens/**, docs/perf/**
```

**Изменяемые:**

```
core/graphics_settings.gd
core/world_state.gd
core/save_manager.gd
world/valley/valley.gd
world/valley/valley_builder.gd
world/valley/stream_life.gd
world/valley/valley_life.gd
world/valley/valley_audio.gd
assets/models/custom/kvass_models.gd
entities/vehicle/pickup_truck.gd
stations/milling/plot_interactable.gd   (только точка вызова автополива/подсказка)
ui/pause_menu.gd, ui/pause_menu.tscn
project.godot                          (anisotropic, при необходимости shader cache)
world/lighting/env_low.tres, env_medium.tres, env_high.tres
tests/test_core.gd, tests/test_step2.gd, tests/test_pickup.gd
docs/ARCHITECTURE.md, docs/ROADMAP.md, docs/DEVLOG.md
```

## Приложение B. Порядок применения пресета (эталон для реализации)

1. `renderer := get_renderer_kind()`; если GL — клампим пресет до `low/medium` и `weather_quality ≤ 2`.
2. `env = load(cfg.environment).duplicate(true)`; `world_env.environment = env`.
3. `_apply_environment_features(env, cfg)` (SDFGI/SSAO/SSIL/volumetric/glow/tonemap/adjustment).
4. `_apply_shadow_mode(sun, cfg)` + `ProjectSettings` shadow size/soft filter + `RenderingServer` filter.
5. Viewport: MSAA 3D/2D, FXAA, `scaling_3d`, `scaling_3d_mode`.
6. `_apply_camera_distance(draw_distance)` (не ниже `SKYLINE_FAR`).
7. `apply_vegetation_density(grass_density)`.
8. VSync (если игрок не выбрал вручную).
9. `save_preset` (кроме режима `--preset`, где не сохраняем).
10. Погодные/шейдерные узлы подхватывают новые uniform'ы на следующем кадре.

## Приложение C. Что мы сознательно не делаем

- Не берём тяжёлые внешние модели (деревья/горы/дом остаются процедурными).
- Не включаем SSR, SSAO на Medium, SSIL на High, SDFGI на Medium.
- Не делаем 4K-текстуры и не тащим CC-BY.
- Не трогаем геймплейную логику сверх погодных хуков (полив, сцепление).
- Не меняем архитектуру сцен, autoload'ы и формат сейва ломающим образом (только v2 с мягкой миграцией).

## Приложение D. Чек-лист приёмки всего плана

- [ ] 4 пресета реально отличаются эффектами, а не только tonemap.
- [ ] High на GTX 1050 Ti (F+) держит 30–40 FPS с SDFGI, SSAO, volumetric и мягкими тенями.
- [ ] Ultra на современном GPU — 30–40 FPS при 1440p с SSIL и тенями 4096.
- [ ] Low на HD 8670M — ≥ 30 FPS, на Intel UHD — ≥ 60 FPS.
- [ ] Окна: нет полос стены (баг 004), есть отражение неба и тёплый свет вечером.
- [ ] Трава густая, качается и приминается под игроком и пикапом.
- [ ] Вода прозрачна по глубине, с пеной и отражением неба.
- [ ] Горы сглажены, со снегом выше линии; облака мягкие.
- [ ] Дождь поливает грядки, мокрая дорога скользит, туман режет видимость.
- [ ] `.exe` вырос на 80–150 МБ, VRAM High ≤ 2.9 ГБ, лимиты тестов пересмотрены и обоснованы.
- [ ] Откат любой фазы проверен флагом/`git revert`, старые сейвы грузятся.
