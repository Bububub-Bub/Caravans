# Схема данных V2

Общая обёртка коллекций:

{ "schema_version": 2, "items": [ ... ] }
map_weights.json использует data вместо items. loc_ru.json — плоский словарь
ключ → строка, без обёртки.

## Обязательные поля и типы

- goods: id String, name String, basePrice Int ≥ 1, weight Int ≥ 0, category String, illegal Bool, tags[String]
- cities: id, name, faction String; priceModifiers{goodId: Float}; buyDiscount, sellBonus Float; rumors[String]; loreFragmentIds[String]
- poi: id, subtype, title, text String; loreFragmentId String; choices[] непустой; опционально steps[]
- choice: id, label, condition String; effects[] непустой; resultText String
- statuses: id, name, kind ∈ {buff, debuff}, duration Int ≥ 1, durationType String, modifiers[{target, op, value}], description
- lore: id, title, category ∈ {history, factions, places, people}, text

## Ссылочная целостность

`priceModifiers` → goods; `loreFragmentIds`, `loreFragmentId` → lore;
`statusId` → statuses; `goodId` → goods; `steps[].next_step_id` → steps того же POI.

## steps[] (заготовка фазы 2)

Шаг: `step_id`, `text`, `next_step_id`, `options[{label, condition, effects[], next_step_id}]`.
Логика исполнения появится в фазе 2, схема фиксируется сейчас.

## Резерв

`node_type_weights` — резерв. Генератор типов работает по слоям (§5.1 TZ V3),
поле не влияет на карту и не проверяется валидатором.

## factions

`factions` — обязательная карта `factionId → отображаемое имя`.
Каждая фракция, использованная городом, должна иметь имя. Сырой id в UI запрещён.

## map_weights.factions

Обязательная карта `factionId → отображаемое имя`. Каждая фракция, использованная
городом, обязана иметь имя. Сырой id фракции в UI запрещён (TZ V3 §7.6).

## map_weights.node_type_weights — резерв

Поле остаётся в данных, но генератор типов работает по слоям (TZ V3 §5.1).
Валидатор его не требует и не проверяет распределение.

## Числовые поля

JSON может отдавать `10.0` вместо `10`. Загрузчик приводит к int там, где правило
целое: цена, вес, длительность. Валидатор принимает оба вида.

## loc_ru.json

Строгий JSON без висячих запятых. Словарь `ключ → строка`, ключи латиницей в верхнем
регистре, для категорий — префикс (`CAT_`, `NODE_`, `MSG_`, `TRADE_`).

TZ V3 §16 требует ключи и для контента. Порядок работ: сначала UI, товары, статусы,
города, фракции; лор и тексты POI — вторым заходом в той же фазе.

Общие правила
Все id — латиница, нижнее подчёркивание, уникальны внутри файла.
Числа могут приходить как 10.0; загрузчик приводит их к int там, где правило целое.
У каждого видимого игроку текста есть ключ локализации рядом с данными.
Сырое поле (name, title, text, label, resultText, description)
остаётся резервом и не считается достаточным для приёмки.
Валидатор требует ключ и проверяет, что он есть в loc_ru.json.
goods.json
Поле	Тип	Обязательно	Смысл
id	string	да	идентификатор товара
name	string	да	резервное имя
name_key	string	да	ключ имени, по умолчанию GOOD_<id>_NAME
basePrice	number	да	базовая цена, ≥ 1
weight	number	да	вес единицы, ≥ 0
category	string	да	bulk, common, luxury, illegal
illegal	bool	нет	товар считается контрабандой
tags	string[]	нет	декоративные теги V3
Валидатор дополнительно требует арбитражную вилку: хотя бы один город с
множителем < 1.0 и хотя бы один с > 1.2.

cities.json
Поле	Тип	Обязательно	Смысл
id	string	да	идентификатор города
name	string	да	резервное имя
name_key	string	да	ключ имени, по умолчанию CITY_<id>_NAME
faction	string	да	id фракции, обязан быть в map_weights.factions
priceModifiers	object	да	goodId → множитель
buyDiscount	number	да	множитель цены покупки
sellBonus	number	да	множитель цены продажи
rumors	string[]	да	три слуха, резервный текст
rumor_keys	string[]	да	ключи слухов, по умолчанию RUMOR_<id>_<n>
loreFragmentIds	string[]	да	два фрагмента, открываются при входе
poi.json
Поле	Тип	Обязательно	Смысл
id	string	да	идентификатор POI
subtype	string	да	bandit_camp, guard_post, ruins, shrine, tavern
title	string	да	резервный заголовок
title_key	string	да	ключ заголовка, по умолчанию POI_<id>_TITLE
text	string	да	резервный текст
text_key	string	да	ключ текста, по умолчанию POI_<id>_TEXT
loreFragmentId	string	да	фрагмент, открывается при входе
choices	array	да	минимум один выбор
steps	array	нет	заготовка, не исполняется
choices[]
Поле	Тип	Обязательно	Смысл
id	string	да	идентификатор выбора
label	string	да	резервная подпись
label_key	string	да	ключ подписи, по умолчанию POI_<poi>_CHOICE_<id>
condition	string	да	выражение ConditionParser, пустое = истина
effects	array	да	минимум один эффект
resultText	string	нет	резервный текст результата
resultText_key	string	нет	ключ результата, по умолчанию POI_<poi>_RESULT_<id>
Эффекты
money{delta}, inventory_add{goodId,qty}, inventory_remove{goodId,qty},
inventory_loss_random{count}, status_add{statusId,duration},
status_remove{statusId}, lore_unlock{loreFragmentId},
reputation{factionId,delta}, price_mod{cityId,goodId,value,duration},
random{branches[{weight,effects,resultText,resultText_key}]},
choice{choices[{condition,effects,resultText,resultText_key}]},
guard_search{baseFine,fineStatusId,fineDuration,cleanStatusId,cleanDuration,fineText_key,cleanText_key}.

price_mod без cityId запрещён. guard_search требует baseFine ≥ 1,
{fine} в тексте штрафа подставляется исполнением.

statuses.json
Поле	Тип	Обязательно	Смысл
id	string	да	идентификатор статуса
name	string	да	резервное имя
name_key	string	да	ключ имени, по умолчанию STATUS_<id>_NAME
description	string	да	резервное описание
description_key	string	да	ключ описания, по умолчанию STATUS_<id>_DESC
kind	string	да	buff или debuff
duration	number	да	ходы, ≥ 1
durationType	string	да	moves
modifiers	array	да	{target, op, value}
lore.json
Поле	Тип	Обязательно	Смысл
id	string	да	идентификатор фрагмента
title	string	да	резервный заголовок
title_key	string	да	ключ, по умолчанию LORE_<id>_TITLE
text	string	да	резервный текст
text_key	string	да	ключ, по умолчанию LORE_<id>_TEXT
category	string	да	history, factions, places, people
map_weights.json
data.node_type_weights — резерв, генератор не читает.
data.poi_subtype_weights — веса подтипов POI.
data.factions — factionId → резервное имя; имя для игрока берётся из FACTION_<id>.
data.map — параметры генератора.
data.balance — числа баланса, перечислены в §4 TZ V3.

loc_ru.json
Плоский словарь. Ключи — только из схемы выше и ключи UI из существующего файла.
Пустых значений быть не может. Файл обязан быть строгим JSON.

**docs/api/autoload.md** — раздел `DataLoader` приводится к фактическому API:

```markdown
## DataLoader

Загружает `data/*.json` при старте, держит справочники и словарь локализации.

| Метод | Возврат | Смысл |
|---|---|---|
| `loc(key, fallback := "")` | String | строка из `loc_table` через `tr()`; при отсутствии ключа — `fallback`, иначе сам ключ |
| `faction_name(faction_id)` | String | имя фракции через `FACTION_<id>`, резерв — `map_weights.factions` |

Поля: `goods`, `cities`, `pois`, `statuses`, `lore`, `map_weights`, `loc_table`, `schemas`.

Правило: UI не читает `name`/`title`/`text` напрямую, только через `loc()`.
`loc_table` заполняется из `res://data/loc_ru.json` и передаётся валидатору.

