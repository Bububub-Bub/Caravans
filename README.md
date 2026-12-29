# Caravans

Caravans — экономический рогалик на Godot. Игрок ведёт караван по генерируемой карте, покупает и продаёт товары в городах, принимает решения в точках интереса и собирает записи о мире.

Текущая версия — акт 1 по спецификации V3. Игра ожидает приёмки; состояние работ записано в [docs/progress.md](docs/progress.md).

## Игровой процесс

- Забег начинается со 100 монетами. Карта состоит из 12 слоёв и заканчивается финальным городом.
- В игре 3 города, 8 видов товаров, 10 точек интереса пяти подтипов, 7 статусов и 15 фрагментов лора.
- Караван перевозит до 12 видов товаров общим весом до 30.
- В городе можно торговать, покупать слухи за 5 монет и один раз за посещение отдохнуть за 15 монет, сняв первый отрицательный статус.
- В точке интереса игрок делает один выбор. Если доступных вариантов нет, экран позволяет продолжить путь.
- При выходе из финального города 300 монет и более означают победу. От 0 до 299 монет акт завершается нейтральным исходом. При отрицательном балансе и отсутствии товаров караван становится банкротом.
- Игра сохраняется автоматически. Кнопка продолжения возвращает игрока на карту или в открытый город либо точку интереса.

## Управление

| Действие | Управление |
|---|---|
| Выбрать узел карты, вариант события или действие в городе | Левая кнопка мыши |
| Добавить единицу товара в торговую корзину | Левая кнопка мыши по товару |
| Убрать единицу товара из корзины | Правая кнопка мыши по товару |
| Открыть или закрыть журнал | `Tab` |
| Вернуться из журнала или торговли | `Backspace` |

Клавиши задаются действиями `open_journal` и `back` в `project.godot`. Город или точку интереса игрок покидает кнопкой на соответствующем экране.

## Запуск

Требуется Godot 4.8 с рендерером Compatibility (OpenGL 3.3). Базовое разрешение окна — 1600×900. Язык интерфейса — русский.

Команды выполняются из корня репозитория:

```bash
godot --headless --editor --quit --path .
godot --path .
```

Первая команда импортирует проект, вторая запускает игру.

## Сохранения

Сохранение текущего забега находится в `user://save.json`:

- Windows: `%APPDATA%\Godot\app_userdata\Caravans`
- Linux: `~/.local/share/godot/app_userdata/Caravans`
- macOS: `~/Library/Application Support/Godot/app_userdata/Caravans`

Рядом могут находиться резервная копия `save.json.bak` и временный файл `save.json.tmp`. Новая игра, завершение акта и банкротство удаляют сохранения предыдущего забега. Формат описан в [docs/data_schema_v2.md](docs/data_schema_v2.md).

## Проверки

Тесты изменяют и удаляют сохранение, поэтому запускайте их в отдельном профиле. Для Linux:

```bash
python3 tools/check_localization.py

godot --headless --editor --quit --path .
godot --headless --path . tests/ValidateData.tscn

mkdir -p /tmp/caravans-test-data
XDG_DATA_HOME=/tmp/caravans-test-data godot --headless --path . tests/TestRunner.tscn
```

- `tools/check_localization.py` проверяет, что `data/loc_ru.json` — непустой JSON-объект без повторяющихся ключей и пустых значений.
- `tests/ValidateData.tscn` проверяет игровые данные, ссылки, эффекты и локализацию контента.
- `tests/TestRunner.tscn` запускает основные тесты из `tests/run_all.gd` и регрессионные тесты из `tests/regression_tests.gd`.

GitHub Actions (`.github/workflows/ci.yml`) выполняет эти шаги при push в `Masta` и при pull request. Версия Godot задаётся переменной `GODOT_VERSION`, скачанный движок кэшируется в `.godot-bin/`.

## Сборка

Установите шаблоны экспорта для Godot 4.8. Пресеты Windows и Linux хранятся в `export_presets.cfg`; оба варианта собирают x86_64 со встроенным PCK и включают `data/*.json`.

```bash
mkdir -p build/windows build/linux
godot --headless --path . --export-release "Windows Desktop" build/windows/Caravans.exe
godot --headless --path . --export-release "Linux" build/linux/Caravans.x86_64
```

Экспорт выполняется локально. После сборки запустите каждую версию на соответствующей системе.

## Структура репозитория

| Путь | Содержимое |
|---|---|
| `data/` | Товары, города, точки интереса, статусы, лор, баланс и переводы |
| `scripts/autoload/` | `Game`, `SaveSystem`, `Router`, `EventBus` |
| `scripts/core/` | Состояние забега, карта, экономика, торговля, эффекты и статусы |
| `scripts/data/` | Классы данных, загрузка и валидация |
| `scripts/ui/`, `scenes/` | Экраны и HUD |
| `assets/icons/` | Иконки; авторы указаны в [assets/icons/CREDITS.md](assets/icons/CREDITS.md) |
| `tests/`, `tools/` | Автоматические проверки и вспомогательные инструменты |

## Документация

- [TZV3.md](TZV3.md) — основной источник требований к акту 1.
- [RoadmapV3.md](RoadmapV3.md) — план работ до приёмки V3.
- [docs/data_schema_v2.md](docs/data_schema_v2.md) — формат данных, локализация и сохранения.
- [docs/data_schema_v1.md](docs/data_schema_v1.md) — архивный формат данных V1 и перенос в V2.
- [docs/api/autoload.md](docs/api/autoload.md) — API автозагружаемых модулей.
- [docs/api/core.md](docs/api/core.md) — состояние, торговля, условия, эффекты и карта.
- [docs/progress.md](docs/progress.md) — прогресс реализации.
- [docs/acceptance.md](docs/acceptance.md) — критерии приёмки.
- [docs/manual_qa.md](docs/manual_qa.md) — ручные проверки.
- [docs/questions.md](docs/questions.md) — принятые решения и открытые вопросы.
- [docs/backlog.md](docs/backlog.md) — работы после V3.

`TZ.md` — архив. `TZV2.md` и `RoadmapV2.md` — черновики следующей версии.

## Лицензия

Код распространяется на условиях [MIT License](LICENSE). Сторонние иконки указаны в [assets/icons/CREDITS.md](assets/icons/CREDITS.md).
