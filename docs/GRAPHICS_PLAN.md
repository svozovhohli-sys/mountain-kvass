# Empire of Kvass — графика: фактическое состояние

Актуально на 30.12.2026. Ранняя версия этого файла была планом перехода на 2K CC0-текстуры, живые шейдеры травы/воды/неба, 5 состояний погоды и т.п.; **из того плана реализованы только рендеры, пресеты и часть окружения**. Ниже — то, что реально есть в коде.

## 1. Рендеры и сборки

- **Основной:** `forward_plus` (Vulkan/D3D12) — `project.godot`, сборка `EmpireOfKvass-ForwardPlus.exe`.
- **Совместимая:** `gl_compatibility` (OpenGL 3.3) — CI (`.github/workflows/release.yml`) собирает `EmpireOfKvass-GLCompat.exe`.
- **Целевое железо:** AMD A8-5550M, Radeon HD 8670M (OpenGL 3.3, без Vulkan), 5.2 ГБ RAM.
- **Важно про проверку:** на машине разработки нативный OpenGL 3.3 30.12 зависал (состояние драйвера/сессии, не код); живые скриншоты и проверки шли через ANGLE (`KVASS_DRIVER=opengl3_angle`, в `dev_tools/play.py`). Headless-тесты идут без рендера.
- **Автодетект:** `GraphicsSettings.detect_preset()` по имени GPU; `user://settings.cfg`; доступность пресетов зависит от рендера (`low`/`medium` — на любом, `high`/`ultra` — только Forward+).

## 2. Пресеты (`core/graphics_settings.gd`, `PRESETS`)

| | low | medium | high | ultra |
|---|---|---|---|---|
| renderer | any | any | forward_plus | forward_plus |
| окружение | `env_low.tres` | `env_medium.tres` | `env_high.tres` | `env_ultra.tres` |
| тени | выкл | вкл, 2 каскада, 70 м, 1024 | вкл, 2 каскада, 80 м, 2048, blend | вкл, 4 каскада, 120 м, 4096, atlas 8192 |
| soft shadow / angular | HARD / 0.0 | SOFT_LOW / 0.5 | SOFT_MEDIUM / 0.8 | SOFT_HIGH / 1.0 |
| MSAA 3D / 2D | выкл / выкл | 2× / выкл | 2× / 2× | 4× / 2× |
| сглаживание | FXAA | FXAA | FXAA | FXAA |
| scaling_3d | 0.75 bilinear | 1.0 bilinear | 0.85 FSR1 | 1.0 bilinear |
| draw_distance | 60 м | 120 м | 200 м | 280 м |
| grass_density | 0.5 | 1.0 | 1.0 | 1.0 |
| mesh_detail (`GraphicsSettings.seg`) | 1.0 | 1.0 | 2.0 | 2.0 |
| glow | выкл | вкл (intensity 0.25) | вкл (0.28) | вкл (0.28) |
| vsync | выкл | вкл | вкл | вкл |

Окружение (`world/lighting/env_*.tres`): `ProceduralSkyMaterial` (background mode 2), depth fog (18–150 / 25–190 / 40–260 / 50–300), tonemap Filmic (mode 2) во всех; ambient energy 0.9 / 1.1 / 1.15 / 1.2. В `env_high` — SSAO + SDFGI + volumetric fog (glow 0.28); в `env_ultra` — дополнительно SSIL. На `gl_compatibility` SDFGI/SSAO/SSIL/volumetric движок не выполняет.

Пресеты переключаются в паузе (`PauseMenu`), параметры — `--preset <name>`; `GraphicsSettings.seg(base)` уменьшает детализацию процедурных мешей (стволы, кроны, звери) на низких пресетах.

## 3. Что реально в кадре

- **Модели — процедурные**: `KvassModels` (Builder + палитра, природа, станции, постройки), `Phase2Props` (жители, в т.ч. `build_citizen`/`build_merchant_lykov`/`build_creditor`, животные, пропы), `SawmillProps` (двор лесопилки, ГАЗ-51, земля), `PhysProp` (предметы), `HandcartProp`, `GreenhouseProp`, `HarvesterProp`, `Conveyor`, `world/city/house_kit.gd` + `houses/house_batch_1..4.gd` (20 домов города в батче по материалам, `CityHouses`), парковки (`CityParking`), фонари и деревья (`CityGreenery`). Из внешних `.glb` используются единичные CC0-модели Kenney Nature Kit (бочка, ящик во дворе; `assets/models/nature/`). Материалы в основном `StandardMaterial3D` с цветом вершин/палитрой и кэшем; у домов города — общий набор материалов палитры `PALETTE` (двусторонние).
- **Город в кадре (low, ANGLE, машина разработки)**: 120–300 draw calls, 150–270 тыс. треугольников, 15–50 fps (в среднем 28–45; редкие просадки на первом кадре после телепорта). Материалы домов и ориентиров — с процедурными текстурами 64×64 (штукатурка, кирпич, черепица, камень, дерево, листва; triplanar в мировых метрах, `uv1_triplanar`), пониженный `metallic_specular` (0.12–0.14) у матовых поверхностей.
- **Текстуры:** 4 набора 1K CC0 в `assets/pbr/` (grass, ground, stone, wood) + процедурные тайлы дома (128×128) и холст этикеток; 2K-наборов `assets/pbr2k/` нет. Небо — `ProceduralSkyMaterial`; из шейдеров — только `world/shaders/window_glass.gdshader`.
- **Массовые объекты:** лес, трава, облака — MultiMesh; частицы — точечные `CPUParticles3D` (дым, дождь `LightRain`).
- **Свет:** один `DirectionalLight3D` + `WorldEnvironment`, суточный цикл (небо, туман, окна, свет), ночное небо, дождь.

## 4. Бюджет и замеры

- Статика долины: `tests/test_step2.gd` проверяет `batch_count <= 24`, `triangles < 30000`, лес — 3 MultiMesh.
- Оптимизация волны 2 (коммит `4d3bf12`): 427k → 349k треугольников, 25 → 48 fps на `low` (звери, деревья, трава).
- Цель — стабильные ≥ 30 FPS на `low` на HD 8670M; фактические замеры на целевом железе после волн 3–4 не снимались (F3 — perf-блок в debug-сборке: FPS, draw calls, tris).
- VRAM, размер `.exe` и производительность на GTX 1050 Ti / RTX 3060 не измерялись.

## 5. Не реализовано из прежнего плана

2K-текстуры и `assets/pbr2k/`, шейдеры `sky_clouds`, `grass_field`, `foliage_wind`, `stream_water_plus/compat`, `mountain_rock`, 5 состояний погоды с молниями и лужами, GPUParticles3D, SSIL на High, TAA, декали, замеры VRAM/`.exe`. Всё это — в `docs/ROADMAP.md`.

### Хутор, рожь, золотая печать (30.12.2026, вечер)

- **Хутор** (world/hutor/hutor_zone.gd): процедурные постройки (изба, 5 ульев, станции, забор, плиты, фонари) на склоне x 36…58, z 20…40; дымки AmbientFx.smoke у избы и пасеки; всё скрыто до ct3_done. В кадре хутора: 285 draw calls, 451 тыс. треугольников, 28 fps (low, ANGLE, после прогрева).
- **Рожь** (stations/milling/plot_interactable.gd): 16 стеблей с листьями (`Stalks`) + колосья с зерном и остями (`Ears`), 2 draw calls на грядку; стадии: зелёные всходы → колосья с середины роста → золотые поникшие к 100%; лёгкое покачивание.
- **Золотая печать** (air_golden_mark): у бутылок кваса в мире — золотой поясок и ободок (PhysProp), в руках — медальон на этикетке (HeldItemModels).
- **Город в устойчивом режиме** (low, ANGLE): 35 fps на проспекте и площади, 230–260 draw calls, 210–250 тыс. треугольников; просадки первого кадра после телепорта.
