# Протокол самопроверки

## Окружение

| Параметр | Значение |
|---|---|
| PostgreSQL | 17.12 (Debian 17.12-1.pgdg13+1) |
| Дата прогона | 2026-12-05 |
| Схема | `pashin_food` |
| Роль | `inspector` |
| База для restore | `audit_restore`, подготовленная `exts` + `uuid-ossp` |

Все вызовы ниже выполнялись под `inspector` после `set search_path to pashin_food, exts;`.
Для контрольного прогона использовался `call insert_test_data(10)` на чистой схеме.

---

## A. Восстановление и права

### A.1. Backup

```bash
pg_restore -U postgres -d audit_restore --exit-on-error db/foodexpress_pashin.backup
psql -U postgres -d audit_restore -f db/schema/grants.sql
```

Факт:

- `pg_restore` завершился с кодом 0;
- `grants.sql` завершился с кодом 0;
- после restore таблицы пусты: `"order" = 0`, `client = 0`, `courier_pay = 0`;
- в архиве только объекты `pashin_food`, нет `TABLE DATA` и нет ACL;
- размер архива — 70 983 байта;
- `pg_dump -s` восстановленной схемы совпадает с `pg_dump -s` живой схемы, кроме случайных `\restrict`/`\unrestrict` токенов.

Важно: для restore нужна подготовленная `exts`. В полностью пустой БД без `exts` restore падает на `exts.uuid_generate_v4()`; это соответствует BR-13.3 и условию "заранее подготовленная БД" из `docs/acceptance.md`.

### A.2. inspector

```sql
select current_user, current_setting('search_path');
```

Факт: `inspector`, `pashin_food, exts`.

```sql
call insert_test_data(10);
select count(*) from get_statistic();
select count(*) from "order";
call erase_test_data();
select count(*) from "order";
```

Факт: `10` строк статистики, `50` заказов, после `erase_test_data()` — `0`.
Все вызовы FOOD-109 выполнились без `permission denied`.

---

## B. Схема, 1НФ, типы

### B.1. Объекты

```sql
select count(*) from information_schema.tables where table_schema = 'pashin_food';
select count(*) from pg_constraint c join pg_namespace n on n.oid = c.connamespace
where n.nspname = 'pashin_food' and c.contype = 'f';
```

Факт:

- 12 таблиц + представление `how_much_money` (13 объектов);
- 8 enum-типов;
- 17 FK (15 одиночных + 2 составных);
- 13 функций/процедур;
- 8 триггеров;
- 1 представление.

### B.2. 1НФ

```sql
select table_name, column_name
from information_schema.columns
where table_schema = 'pashin_food'
  and ((table_name = 'courier' and column_name in ('last_name','first_name','middle_name','fio'))
    or (table_name = 'restaurant' and column_name in ('inn','ogrn','bank_account','company_details')));
```

Факт: у `courier` есть `last_name`, `first_name`, `middle_name`, из которых можно получить `fio`; у `restaurant` есть `inn`, `ogrn`, `bank_account`, но нет `company_details`.
Реквизиты и ФИО разнесены; повторяющихся групп нет.

### B.3. Размерности

Факт:

- `product.price numeric(8,2)` + CHECK `price <= 100000`;
- `order.order_amount numeric(9,2)` + CHECK `<= 1000000`;
- `payment.amount numeric(9,2)` + CHECK `<= 1100000`;
- `courier_pay.amount numeric(9,2)` + CHECK `<= 1000000`;
- `order_structure.quantity numeric(8,3)` + CHECK `<= 1000`;
- `courier.coefficient numeric(2,1)`, `courier_pay.coefficient_used numeric(2,1)`;
- `restaurant.rating numeric(3,2)`, `product.rating numeric(3,2)`;
- `review.rating numeric(2,1)`;
- `courier.phone_number`, `client.phone_number` — `varchar(16)` + CHECK `^\+7[0-9]{10}$`.

Негативные проверки:

| Попытка | SQLSTATE | Ограничение |
|---|---|---|
| блюдо за 17 000 000 | `22003` | `numeric field overflow` |
| цена 100 001 | `23514` | `product_price_check` |
| коэффициент 0.6 | `23514` | `courier_coefficient_check` |
| рейтинг отзыва 0 | `23514` | `review_rating_check` |
| выплата 2 000 000 | `23514` | `courier_pay_amount_check` |

### B.4. NULL

`order.description` — осознанно nullable: BR-7.1 не требует комментарий; заставлять пользователя писать его нельзя. В контрольном прогоне `26 / 50` заказов без комментария, все созданы.
`restaurant.description`, `product.description`, `review.description` — `not null`.

---

## C. insert_test_data(10)

```sql
call insert_test_data(10);
```

Факт по таблицам:

| Таблица | Строк |
|---|---:|
| `address` | 50 |
| `client` | 10 |
| `client_address` | 40 |
| `courier` | 10 |
| `courier_pay` | 60 |
| `"order"` | 50 |
| `order_structure` | 160 |
| `payment` | 50 |
| `product` | 50 |
| `product_category` | 10 |
| `restaurant` | 10 |
| `review` | 50 |

`client_address = 40`: все 4 клиентских адреса на клиента привязаны; 10 адресов — ресторанные; всего 50.

### C.1. Суммы и связи

| Проверка | Факт |
|---|---:|
| `order_amount <> sum(quantity * price)` | 0 |
| `payment.amount <> order.total_amount` | 0 |
| `order.pay_status` не соответствует попыткам | 0 |
| отзыв не на блюдо/ресторан/заказ этого заказа | 0 |
| позиция не из ресторана заказа | 0 |
| доставлено раньше `hire_date` | 0 |
| доставлено позже `dismissal_date` | 0 |
| активных курьеров | 9 |
| `courier_pay.amount` не по формуле | 0 |
| `courier.coefficient` не равен коэффициенту на следующий месяц | 0 |
| `courier_pay.coefficient_used` не равен коэффициенту по предыдущему месяцу | 0 |
| строк `courier_pay` | 60 (60 уникальных `(year,month,courier_id)`) |
| рейтинг блюда не равен среднему отзывов | 0 |
| рейтинг ресторана не равен среднему отзывов | 0 |
| пустые строки в обязательных текстовых полях | 0 |
| `password` не MD5 | 0 |
| телефон не по формату | 0 |
| ИНН/ОГРН/счёт не по формату | 0 |

Диапазон дат в контрольном прогоне: `hire_date` от `2026-06-17` до `2026-10-22`, заказы от `2026-07-07` до `2026-12-05`; всё в пределах последних 6 месяцев.

### C.2. enum_range

В процедуре все 8 типов читаются через `enum_range`, а вставки используют элементы массивов. Жёстко заданные `'оплачен'`, `'успех'`, `'уволен'`, `'доставлен'`, `'отменён'` в качестве генерируемых значений не используются; строки сравнения в условиях — это бизнес-логика, а не генерация.

### C.3. Повторные вызовы

```sql
do $$ begin for i in 1..10 loop call insert_test_data(10); end loop; end $$;
```

После 11 вызовов:

| Показатель | Значение |
|---|---:|
| `"order"` | 550 |
| `payment` | 550 |
| `review` | 550 |
| `client_address` | 440 |
| `courier_pay` | 660 |
| orphan-ов по FK | 0 |

Ошибок уникальности нет: новые строки используют новые UUID и новые значения `test_data_seq`.
`test_data_seq` не является identity и не перезапускается; `erase_test_data` использует `delete`, поэтому sequence сохраняется для следующих вызовов.

### C.4. Временные таблицы и повторные сканы

`insert_test_data` не создаёт `temp table`. Выплаты считаются одним агрегатом:

```sql
-- один проход по "order" внутри delivered, затем grid/coeff
```

В процедуре нет цикла `for courier × month` с отдельным `select` из `"order"`. `order_amount` считается по позициям заказа, а не случайным числом.

---

## D. erase_test_data

```sql
call erase_test_data();
call erase_test_data();
```

Факт: после первого и второго вызова сумма строк по всем 12 таблицам — `0`.
Типы (8), функции (13), триггеры (8) и представление (1) остались.
После очистки `insert_test_data(10)` снова даёт `50` заказов.

---

## E. add_product

### E.1. Успешный вызов

```sql
call add_product(:restaurant_id, :category_id, 'Аудит блюдо', 250, 4.5, 'доступно', 'Описание');
```

Факт: `product` было 50, стало 51.

### E.2. Ошибки

| Сценарий | SQLSTATE | Сообщение |
|---|---|---|
| нет ресторана | `23503` | `product_restaurant_id_fkey` |
| нет категории | `23503` | `product_product_category_id_fkey` |
| цена -1 | `23514` | `product_price_check` |
| цена 100001 | `23514` | `product_price_check` |
| рейтинг 6 | `23514` | `product_rating_check` |
| пустое имя | `23514` | `product_product_name_check` |
| цена 17 000 000 | `22003` | `numeric field overflow` |

Процедура — один `insert`; никаких pre-check’ов и UUID в тексте ошибки. Пользователь получает ошибку FK/CHECK.

---

## F. rating_change и триггеры

### F.1. Рейтинг

| Действие | `product.rating` |
|---|---:|
| вставка отзывов 3, 4, 5 | 4.00 |
| update 3 → 5 | 4.67 |
| delete отзыва 4 | 5.00 |
| delete всех отзывов | `NULL` |

`rating_change()` возвращает `trigger`, висит на `insert/update/delete`, для `entity_type = 'заказ'` агрегат не пересчитывается.

### F.2. Смена сущности

При переносе отзыва с блюда P1 на P2 (оба блюда есть в заказе): `P1.rating = NULL`, `P2.rating = 4.00`.
При переносе с P2 на ресторан: `P2.rating = NULL`.
Перенос на блюдо/ресторан, которых нет в заказе, отклоняется с `P0001`.

### F.3. Остальные триггеры

| Попытка | SQLSTATE | Сообщение |
|---|---|---|
| платёж не равен сумме заказа | `P0001` | `Сумма платежа должна совпадать...` |
| позиция из чужого ресторана | `P0001` | `Блюдо не из ресторана заказа...` |
| смена ресторана заказа с позициями | `P0001` | `В заказе есть блюда другого ресторана...` |
| смена ресторана блюда из заказа | `P0001` | `Блюдо уже есть в заказах другого ресторана...` |

`order.pay_status`:

| Действие | Статус |
|---|---|
| новый заказ с `'оплачен'` | `'ожидает'` |
| успешный платёж | `'оплачен'` |
| перевод платежа в `'ошибка'` | `'ошибка'` |
| удаление платежа | `'ожидает'` |
| перенос платежа на другой заказ | старый `'ожидает'`, новый `'оплачен'` |

Рекурсии нет.

---

## G. get_statistic

```sql
select count(*), count(distinct restaurant_name) from get_statistic();
```

Факт: `10` строк, `10` уникальных ресторанов.
`best_product_name` и `best_user` не NULL; `total_amount >= avg_amount`; суммы и top-1 совпадают с независимыми агрегатами (0 расхождений).

План тела функции: один `Seq Scan on "order"` в материализованном CTE `delivered_orders`, без `WindowAgg`.
`random()` используется только как tie-break при равенстве максимумов — это требование FOOD-106.
Функция объявлена без `stable`, потому что `random()` делает результат недетерминированным.

---

## H. courier_salary

Контрольный прогон с 10 курьерами: до вызова за текущий месяц — 10 строк, после — 10 (без дубликатов).
Синтетические кейсы:

| Курьер | Коэффициент до | `coefficient_used` | Сумма | Коэффициент после |
|---|---:|---:|---:|---:|
| уволенный, 2 доставки | 0.2 | 0.2 | 40.00 | 0.2 (не меняется) |
| без доставок | 0.5 | 0.5 | 0.00 | 0.1 |
| 151 доставка | 0.1 | 0.1 | 1510.00 | 0.2 |

Повторный вызов: 13 строк за месяц, новых дубликатов нет, коэффициент многодоставного остался 0.2.
Формула `amount = round(coefficient_used * sum(commission), 2)` — 0 расхождений.

Вторая CTE `upsert_pay` — это `insert`, а не вторая агрегация. `courier`, `courier_pay` и `"order"` читаются по одному разу; `extract(year/month)` в JOIN заменён на диапазон `order_timestamp`.

---

## I. how_much_money

Колонки и типы: `year_month text`, остальные 7 — `numeric`.

| year_month | sum_no_commission | sum_with_commission | commission | prev_commission | commission_diff | courier_pay | net_profit |
|---|---:|---:|---:|---:|---:|---:|---:|
| 2026-07 | 35233.35 | 38756.69 | 3523.34 | NULL | NULL | 352.33 | 3171.01 |
| 2026-08 | 34533.38 | 37986.73 | 3453.35 | 3523.34 | -69.99 | 345.34 | 3108.01 |
| 2026-09 | 40773.20 | 44850.52 | 4077.32 | 3453.35 | 623.97 | 407.74 | 3669.58 |
| 2026-10 | 0 | 0 | 0 | 4077.32 | -4077.32 | 0.00 | 0.00 |
| 2026-11 | 44611.39 | 49072.52 | 4461.13 | 0 | 4461.13 | 446.12 | 4015.01 |
| 2026-12 | 63162.61 | 69478.87 | 6316.26 | 4461.13 | 1855.13 | 631.62 | 5684.64 |

Проверки:

- месяцы от первого до последнего доставленного заказа, пропусков нет;
- `2026-10` без доставленных заказов присутствует с нулями;
- `commission = sum_with_commission - sum_no_commission` — 0 расхождений;
- `prev_commission` первого месяца `NULL`;
- `commission_diff = commission - prev_commission` — 0 расхождений;
- `net_profit = commission - courier_pay` — 0 расхождений;
- план: один `Seq Scan on "order"` и один `Seq Scan on courier_pay`.

---

## J. inspector и права

| Проверка | Факт |
|---|---:|
| PUBLIC на схему `pashin_food` | 0 |
| PUBLIC на таблицы/последовательности | 0 |
| PUBLIC EXECUTE на функции `pashin_food` | 0 |
| PUBLIC EXECUTE на функции `exts` | 0 |
| `inspector` USAGE на схему | t |
| `inspector` SELECT на `"order"` | t |
| `inspector` EXECUTE на `get_statistic()` | t |
| `information_schema.tables` | 13 |
| `pg_catalog.pg_tables` | 12 |

`grants.sql` не меняет пароль существующей роли `inspector`: `create user` выполняется только если роли нет.

---

## K. Итог

| Тикет | Вердикт |
|---|---|
| FOOD-101 | OK: 1НФ, типы, 17 FK, 8 триггеров, CHECK/NOT NULL/UNIQUE с обоснованием |
| FOOD-102 | OK: counts, суммы, связи, enum_range, повторные вызовы, без temp-таблиц |
| FOOD-103 | OK: очистка, повторный вызов, объекты не затронуты |
| FOOD-104 | OK: один insert, FK/CHECK-ошибки |
| FOOD-105 | OK: insert/update/delete, смена сущности, NULL |
| FOOD-106 | OK: контракт колонок, top-1, один скан order |
| FOOD-107 | OK: уволенные, без доставок, 151, повторный вызов |
| FOOD-108 | OK: 8 колонок, пропуски месяцев, формулы, один скан order |
| FOOD-109 | OK: inspector, least privilege, поиск объектов |
| FOOD-110 | OK: custom backup, только pashin_food, restore + grants + вызовы |

Контрольные значения `order_structure`, число активных курьеров и количество NULL-комментариев зависят от `random()`; инварианты (0 расхождений, 0 orphan-ов, 0 ошибок прав) стабильны.
