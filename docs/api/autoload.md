# API: автозагружаемые модули

Автозагружаемые модули доступны по имени. Порядок задан в `project.godot`:

`EventBus` → `ConditionParser` → `DataValidator` → `DataLoader` → `StatusSystem` → `EconomySystem` → `TradeSystem` → `LoreSystem` → `EffectExecutor` → `NodeResolver` → `MapGenerator` → `SaveSystem` → `Game` → `Router` → `UiKit`.

Валидатору нужен парсер условий, а загрузчику данных — валидатор. Игровые системы не обращаются к узлам интерфейса. Основные действия игрока проходят через `Game`, межсистемные события — через `EventBus`.

## EventBus

| Сигнал | Когда отправляется |
|---|---|
| `node_selected(node_id: String)` | Игрок выбрал доступный узел |
| `node_resolved(node_id: String, result: Dictionary)` | Вход в узел обработан и сохранён; `Main` открывает экран узла |
| `city_entered(city_id: String)` | Вход в город |
| `poi_entered(poi_id: String)` | Вход в точку интереса |
| `market_trade(good_id: String, qty: int, is_buy: bool)` | Совершена сделка; для бартера передаются `""`, `1`, `true` |
| `money_changed(new_value: int)` | Изменилось количество монет |
| `inventory_changed()` | Изменился инвентарь |
| `status_added(status_id: String)` | Статус наложен или обновлён |
| `status_expired(status_id: String)` | Статус снят или истёк |
| `lore_unlocked(lore_id: String)` | Открыт новый фрагмент лора |
| `act_finished(summary: Dictionary)` | Игрок вышел из финального города |
| `game_over(reason: String)` | Забег завершён поражением; причина — `"bankruptcy"` |

## Game

Хранит текущий забег в `state: GameState` и `graph: MapGraph`.

| Метод | Описание |
|---|---|
| `new_game(seed_value: int) -> bool` | Генерирует карту и создаёт новый забег. Предыдущее сохранение удаляется только после успешной генерации. При неудаче возвращает `false` |
| `continue_game() -> bool` | Загружает состояние и карту без повторной обработки входа в узел |
| `autosave() -> bool` | Сохраняет активный забег; возвращает `false`, если забега нет или он завершён |
| `move_to(node_id: String) -> void` | Переходит в доступный узел, сбрасывает состояние предыдущего посещения, обрабатывает вход, обновляет статусы и модификаторы цен, сохраняет игру |
| `choose_poi(choice) -> bool` | Выполняет доступный вариант текущей точки интереса и сохраняет результат. Повторный выбор возвращает `false` |
| `leave_node() -> void` | Проверяет банкротство, закрывает узел и очищает корзину. В финальном городе завершает акт |
| `is_bankrupt() -> bool` | Возвращает `true`, если монет меньше нуля и в инвентаре нет товаров |
| `buy_rumor(city_id: String, index: int) -> String` | Покупает слух. Возвращает `""` при успехе или если слух уже куплен, иначе ключ ошибки |
| `can_rest(city_id: String) -> bool` | Проверяет, можно ли отдохнуть в текущем городе |
| `rest(city_id: String) -> bool` | Снимает первый отрицательный статус и списывает стоимость отдыха; один раз за посещение |
| `mark_tutorial(kind: String) -> bool` | Для `kind`, равного `"city"` или `"poi"`, сохраняет отметку обучения и возвращает `true`, если подсказку нужно показать |

Переход в другой узел запрещён, пока текущий узел открыт. Если банкротство наступило при входе в узел, игра сразу завершается. Если его вызвал выбор в точке интереса, поражение наступает при выходе из узла.

`act_finished` передаёт `seed`, `start_money`, `end_money`, `profit`, `lore`, `lore_total`, `visited` и `target`. При завершении акта и при банкротстве сохранения удаляются.

Автосохранение выполняется при старте новой игры, входе в узел и выходе из него, выборе в точке интереса, покупке слуха, отдыхе, показе обучения и изменении торговой корзины.

## SaveSystem

| Метод | Описание |
|---|---|
| `save(state, graph) -> bool` | Записывает и проверяет временный файл, затем заменяет основное сохранение с созданием резервной копии |
| `load_save() -> Dictionary` | Возвращает `{"state": GameState, "graph": MapGraph}` или пустой словарь |
| `has_save() -> bool` | Проверяет наличие основного, резервного или временного файла |
| `clear() -> void` | Удаляет все три файла сохранения |

`last_error` после неудачной загрузки равен `"corrupt"` или `"unsupported"`. Формат и порядок восстановления описаны в [data_schema_v2.md](../data_schema_v2.md).

## DataLoader

Загружает `res://data/*.json` в `_ready()`.

| Поле | Содержимое |
|---|---|
| `goods`, `cities`, `pois`, `statuses`, `lore` | Словари идентификатор → объект данных |
| `map_weights` | Содержимое `data` из `map_weights.json` |
| `schemas` | Путь к файлу → версия схемы |
| `loc_table` | Словарь локализации |
| `raw_data` | Исходные массивы коллекций по имени файла; используются для поиска дубликатов |
| `loaded` | Признак завершённой загрузки |

| Метод | Описание |
|---|---|
| `load_all() -> void` | Загружает данные один раз и выводит ошибки валидации через `push_error()` |
| `loc(key: String, fallback: String = "") -> String` | Возвращает перевод. Если ключ пуст, возвращает `fallback`. Если перевода нет, возвращает `fallback`, а при его отсутствии — сам ключ |
| `faction_name(faction_id: String) -> String` | Возвращает `FACTION_<id>`; резерв — название из `map_weights.factions`, затем идентификатор |

## DataValidator

`validate_all(data: Dictionary) -> Array[String]` возвращает список ошибок; пустой список означает, что данные корректны.

Входной словарь содержит `goods`, `cities`, `pois`, `statuses`, `lore`, `schemas`, `map_weights` и необязательные `loc` и `raw`. Если `loc` или `raw` не переданы, используются `DataLoader.loc_table` и `DataLoader.raw_data`.

Дополнительная проверка контента находится в `scripts/data/content_validator.gd`: `ContentValidator.new().validate(bundle) -> Array[String]`.

## ConditionParser

- `evaluate(expr, state) -> bool` — вычисляет условие.
- `is_valid(expr) -> bool` — проверяет синтаксис.

Грамматика описана в [core.md](core.md).

## StatusSystem

| Метод | Описание |
|---|---|
| `add(state, status_id, duration = -1)` | Накладывает статус. При повторном наложении оставляет большую из двух длительностей |
| `remove(state, status_id)` | Снимает статус |
| `has(state, status_id) -> bool` | Проверяет наличие статуса |
| `tick(state) -> Array[String]` | Уменьшает длительность статусов и возвращает истёкшие |
| `modifier(state, target) -> float` | Перемножает модификаторы активных статусов для указанной цели |
| `blocks_good(state, good_id) -> bool` | Проверяет запрет торговли товаром |
| `debuffs(state) -> Array[String]` | Возвращает активные отрицательные статусы |

## EconomySystem

- `buy_price(good, city, state) -> int`, `sell_price(good, city, state) -> int` — цены единицы товара.
- `can_buy(good_id, qty, city, state) -> bool`, `apply_buy(...) -> bool` — прямая покупка со склада торговца.
- `can_sell(good_id, qty, city, state) -> bool`, `apply_sell(...) -> bool` — прямая продажа.
- `add_reputation(state, faction_id, delta)` — изменяет репутацию в пределах `rep_min` и `rep_max`.
- `add_price_mod(state, city_id, good_id, value, duration)` — добавляет временный модификатор цены.
- `register_turnover(state, city, amount)` — учитывает оборот и повышает репутацию.

Экран торговли использует `TradeSession`. Формулы цен приведены в [core.md](core.md).

## TradeSystem

| Метод | Описание |
|---|---|
| `ensure_stock(state, city) -> void` | При первом входе в город создаёт склад, при следующих входах пополняет его |
| `open(state, city) -> RefCounted` | Создаёт `TradeSession` и восстанавливает корзину этого города, ограничивая количество доступными товарами |
| `remember(session) -> void` | Записывает корзину в состояние и выполняет автосохранение |

Склад хранится в `state.merchant_stock`. При первом входе генератор делает от 3 до 5 попыток добавить новый товар, по 3–8 единиц каждого. На повторном входе остаток каждого товара увеличивается на 1–3 единицы, но не выше 8. На складе может быть до 6 видов товаров.

## LoreSystem

- `unlock(state, lore_id) -> bool` — открывает фрагмент; возвращает `false`, если фрагмент неизвестен или уже открыт.
- `is_unlocked(state, lore_id) -> bool` — проверяет, открыт ли фрагмент.
- `get_by_category(state, category) -> Array` — возвращает открытые фрагменты категории; без состояния возвращает пустой массив.

## EffectExecutor

`execute(effects: Array[Dictionary], state: GameState) -> Dictionary` выполняет эффекты и возвращает `applied`, `lore_unlocked`, `result_texts` и `refusals`. Подробности — в [core.md](core.md).

## NodeResolver

`resolve(node, state) -> Dictionary` обрабатывает первый вход в узел и возвращает `node_type`, `ref_id`, `result_text`. В городе открывает лор и создаёт или пополняет склад. В точке интереса открывает её фрагмент лора.

## MapGenerator

`generate(seed_value: int, config: Dictionary) -> MapGraph` строит карту. Попытка с номером `i` использует `seed_value + i`. Если все попытки неудачны, возвращает `null` и записывает ошибку; главное меню показывает сообщение, сохраняя предыдущую игру.

## Router

| Метод или сигнал | Описание |
|---|---|
| `set_container(container)` | Задаёт контейнер экранов |
| `register(name, scene)` | Регистрирует сцену экрана |
| `current_name() -> String` | Возвращает имя верхнего экрана |
| `push(name, params = {})` | Скрывает текущий экран и открывает новый |
| `pop()` | Закрывает верхний экран, если под ним есть другой |
| `replace(name, params = {})` | Очищает стек и открывает экран |
| `screen_changed(screen_name)` | Сигнал после смены экрана |

Новый экран получает параметры в `setup(params)`. Экран, к которому вернулся игрок, получает вызов `on_shown()`, если такой метод есть.

HUD полностью обновляется при каждой смене экрана. Город при возврате обновляет рынок, отдых и репутацию.

## UiKit

| Метод | Описание |
|---|---|
| `theme() -> Theme` | Создаёт общую тему интерфейса |
| `screen(control) -> VBoxContainer` | Создаёт прокручиваемый экран и возвращает контейнер содержимого |
| `title(text, size = 40) -> Label` | Создаёт заголовок |
| `label(text, color = TEXT, size = 20, wrap = false) -> Label` | Создаёт текстовую метку; перенос строк включается через `wrap` |
| `button(text) -> Button` | Создаёт кнопку |
| `texture_for(dir_name, id) -> Texture2D` | Ищет иконку в `assets/icons/` с расширением PNG, WebP или SVG |
| `icon(dir_name, id, size = 48) -> TextureRect` | Создаёт изображение иконки |
| `good_icon(good_id, size = 34)` | Иконка товара |
| `node_icon(subtype, node_type, size = 68)` | Иконка города или точки интереса |
| `status_icon(status_id, size = 34)` | Иконка статуса; если файла нет, рисует зелёный ромб для положительного статуса и красный для отрицательного |
| `toast(root, text)` | Показывает краткое уведомление |

Цвета: `BG`, `PANEL`, `PANEL_ALT`, `TEXT`, `ACCENT`, `BUFF`, `DEBUFF`, `MUTED`.
