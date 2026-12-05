# Обоснование ограничений

## Enum-типы

| Тип | Значения | BR |
|---|---|---|
| `restaurant_status` | `'активен'`, `'неактивен'` | BR-4.3 |
| `product_status` | `'доступно'`, `'нет_в_наличии'`, `'архив'` | BR-5.5 |
| `courier_status` | `'свободен'`, `'занят'`, `'на_доставке'`, `'уволен'` | BR-6.2 |
| `order_status` | `'создан'`, `'готовится'`, `'в_доставке'`, `'доставлен'`, `'отменён'` | BR-7.7 |
| `order_payment_status` | `'ожидает'`, `'оплачен'`, `'ошибка'` | BR-7.9 |
| `payment_status` | `'успех'`, `'ошибка'`, `'в_обработке'` | BR-8.2 |
| `payment_type` | `'карта'`, `'наличные'`, `'безнал'` | BR-8.2 |
| `entity_type` | `'блюдо'`, `'ресторан'`, `'заказ'` | BR-9.1 |

## 1НФ

`courier` и `restaurant` приведены к 1НФ:

- `courier.last_name`, `courier.first_name`, `courier.middle_name` вместо одного `FIO` (BR-6.1). ФИО — составной атрибут, поэтому в логической модели он разнесён.
- `restaurant.inn`, `restaurant.ogrn`, `restaurant.bank_account` вместо `company_details text` (BR-4.5). Реквизиты — разные атрибуты, а не одна строка.
- `address` вынесен отдельно; `client_address` — связь M:N; `order_structure` — позиции заказа. Повторяющихся групп нет.
- `payment` хранит одну попытку оплаты; `review` — один отзыв на объект в рамках заказа.

## CHECK-ограничения

| Таблица | Столбец | Условие | BR | Обоснование |
|---|---|---|---|---|
| `address` | `street` | `street <> ''` | BR-3.1, BR-11.3 | Улица обязательна и не может быть пустой. |
| `address` | `house_number` | `house_number <> ''` | BR-3.1, BR-11.3 | Номер дома обязателен. |
| `address` | `apartment_office` | `is null or <> ''` | BR-3.2, BR-11.3 | Квартира/офис может отсутствовать, но не может быть пустой строкой. |
| `courier` | `last_name`, `first_name`, `middle_name` | `<> ''` | BR-6.1, BR-11.3 | Части ФИО обязательны. |
| `courier` | `phone_number` | `~ '^\+7[0-9]{10}$'` | BR-6.1, BR-11.6 | Телефон хранится в одном формате; длина 16 достаточна для `+7` и 10 цифр. |
| `courier` | `dismissal_date` | `(null and status <> 'уволен') or (not null and status = 'уволен' and >= hire_date)` | BR-6.3 | Уволенный обязан иметь дату увольнения не раньше найма; работающий — не имеет. |
| `courier` | `coefficient` | `between 0.1 and 0.5` | BR-6.4 | Коэффициент ограничен диапазоном. |
| `client` | `login` | `<> ''` | BR-2.1, BR-11.3 | Логин обязателен. |
| `client` | `password` | `~ '^[0-9a-f]{32}$'` | BR-2.3 | Пароль хранится как MD5: 32 шестнадцатеричных символа. |
| `client` | `phone_number` | `~ '^\+7[0-9]{10}$'` | BR-2.1, BR-11.6 | Телефон обязателен и хранится в одном формате. |
| `product_category` | `product_category_name` | `<> ''` | BR-5.7, BR-11.3 | Название категории обязательно. |
| `restaurant` | `restaurant_name` | `<> ''` | BR-4.1, BR-11.3 | Название обязательно. |
| `restaurant` | `description` | `not null and <> ''` | BR-4.1, BR-11.3 | У ресторана есть описание; NULL не разрешён. |
| `restaurant` | `work_end` | `work_end > work_start` | BR-4.4 | Время закрытия позже открытия. |
| `restaurant` | `inn` | `~ '^[0-9]{10,12}$'` | BR-4.5 | ИНН — 10 или 12 цифр. |
| `restaurant` | `ogrn` | `~ '^[0-9]{13,15}$'` | BR-4.5 | ОГРН — 13 или 15 цифр. |
| `restaurant` | `bank_account` | `~ '^[0-9]{20}$'` | BR-4.5 | Расчётный счёт — 20 цифр. |
| `restaurant` | `rating` | `between 0 and 5` | BR-4.2 | Рейтинг ресторана от 0 до 5. |
| `order` | `delivery_timestamp` | `(not null and status = 'доставлен' and >= order_timestamp) or (null and status <> 'доставлен')` | BR-7.12, BR-7.13 | Время окончания доставки заполняется только для доставленного заказа и не раньше создания. |
| `order` | `order_amount` | `> 0 and <= 1000000` | BR-7.10, BR-7.11, BR-11.6 | Стоимость блюд положительна; верхняя граница реалистична для одного заказа. |
| `order` | `total_amount` | `>= 1000 and <= 1100000` | BR-1.8, BR-7.11, BR-11.6 | Минимальная сумма 1000; верхняя граница согласована с `order_amount`. |
| `product` | `product_name` | `<> ''` | BR-5.2, BR-11.3 | Название обязательно. |
| `product` | `price` | `>= 0 and <= 100000` | BR-5.3, BR-11.6 | Цена неотрицательна; 100 000 — реалистичный верхний предел для блюда. |
| `product` | `rating` | `between 0 and 5` | BR-5.4 | Рейтинг блюда от 0 до 5. |
| `product` | `description` | `not null and <> ''` | BR-5.2, BR-11.3 | Описание обязательно. |
| `courier_pay` | `year` | `between 2000 and 2100` | BR-10.2 | Год начисления — корректный календарный год. |
| `courier_pay` | `month` | `between 1 and 12` | BR-10.2 | Месяц в диапазоне 1..12. |
| `courier_pay` | `amount` | `>= 0 and <= 1000000` | BR-10.4, BR-11.6 | Сумма неотрицательна; верхняя граница исключает ложные размерности. |
| `courier_pay` | `coefficient_used` | `between 0.1 and 0.5` | BR-6.4, BR-10.2 | Применённый коэффициент — из допустимого диапазона. |
| `review` | `description` | `not null and <> ''` | BR-9.3, BR-11.3 | Текст отзыва обязателен. |
| `review` | `rating` | `between 1 and 5` | BR-9.4 | Оценка от 1 до 5. |
| `payment` | `amount` | `between 1000 and 1100000` | BR-8.4, BR-7.11, BR-11.6 | Сумма платежа не меньше минимального заказа и не больше верхней границы заказа. |
| `order_structure` | `quantity` | `> 0 and <= 1000` | BR-7.15, BR-11.6 | Количество положительно; верхняя граница исключает ложную размерность. |

`payment.amount = order.total_amount` — BR-8.4. Это межтабличное правило, поэтому реализовано триггером `check_payment_amount()`, а не CHECK.

## UNIQUE-ограничения

| Таблица | Столбцы | BR | Обоснование |
|---|---|---|---|
| `client` | `login` | BR-2.2 | Логин уникален. |
| `client` | `phone_number` | BR-2.2 | Телефон уникален. |
| `product_category` | `product_category_name` | BR-5.7 | Справочник категорий не должен содержать дубликатов названий. |
| `restaurant` | `address_id` | BR-3.3 | Один физический адрес — не более чем у одного ресторана. |
| `order` | `(order_id, client_id)` | BR-9.2 | Технический уникальный ключ для составного FK из `review`: автор отзыва — клиент заказа. |
| `review` | `(order_id, entity_type, entity_id)` | BR-9.5 | В одном заказе — не более одного отзыва на объект. |
| `payment` | `transaction_id` | BR-8.3 | Внешний идентификатор транзакции уникален. |
| `payment` | `order_id where status = 'успех'` | BR-8.1 | У заказа не более одной успешной попытки. Частичный уникальный индекс. |

Первичные ключи `client_address (client_id, address_id)`, `order_structure (order_id, product_id)`, `courier_pay (year, month, courier_id)` реализуют BR-2.5, BR-7.16 и BR-10.3.

## FK-ограничения

| Таблица | Столбцы | → | BR | Обоснование |
|---|---|---|---|---|
| `restaurant` | `address_id` | `address(address_id)` | BR-3.3 | У ресторана есть физический адрес. |
| `client_address` | `client_id` | `client(client_id)` | BR-2.4 | Связь M:N с существующим клиентом. |
| `client_address` | `address_id` | `address(address_id)` | BR-2.4 | Ссылка на существующий адрес. |
| `order` | `courier_id` | `courier(courier_id)` | BR-7.5 | Доставку выполняет существующий курьер. |
| `order` | `client_id` | `client(client_id)` | BR-7.1, BR-7.2 | Заказ оформляет существующий клиент. |
| `order` | `address_id` | `address(address_id)` | BR-7.4 | Адрес доставки существует. |
| `order` | `(client_id, address_id)` | `client_address(client_id, address_id)` | BR-7.4 | Адрес доставки принадлежит именно этому клиенту. |
| `order` | `restaurant_id` | `restaurant(restaurant_id)` | BR-7.2 | Заказ привязан к существующему ресторану. |
| `product` | `product_category_id` | `product_category(product_category_id)` | BR-5.1 | Блюдо принадлежит существующей категории. |
| `product` | `restaurant_id` | `restaurant(restaurant_id)` | BR-5.1 | Блюдо принадлежит существующему ресторану. |
| `courier_pay` | `courier_id` | `courier(courier_id)` | BR-10.1, BR-10.2 | Выплата привязана к существующему курьеру. |
| `review` | `client_id` | `client(client_id)` | BR-9.1 | Отзыв оставляет существующий клиент. |
| `review` | `order_id` | `order(order_id)` | BR-9.2 | Отзыв связан с конкретным заказом. |
| `review` | `(client_id, order_id)` | `order(client_id, order_id)` | BR-9.2 | Автор отзыва — клиент этого заказа. |
| `payment` | `order_id` | `order(order_id)` | BR-8.1 | Попытка оплаты привязана к существующему заказу. |
| `order_structure` | `order_id` | `order(order_id)` | BR-7.14 | Позиция привязана к заказу. |
| `order_structure` | `product_id` | `product(product_id)` | BR-7.14 | Позиция ссылается на существующее блюдо. |

## NULL, которые разрешены осознанно

| Таблица | Столбец | BR | Почему NULL |
|---|---|---|---|
| `address` | `apartment_office` | BR-3.2, BR-11.3 | Частный дом/отдельный вход может не иметь квартиры/офиса. |
| `courier` | `dismissal_date` | BR-6.3, BR-11.3 | У работающего курьера даты увольнения нет. |
| `restaurant` | `rating` | BR-9.7 | Пока нет отзывов, агрегат равен NULL. |
| `product` | `photo_url` | BR-5.6, BR-11.3 | Фотография необязательна. |
| `product` | `rating` | BR-9.7 | Пока нет отзывов, агрегат равен NULL. |
| `order` | `delivery_timestamp` | BR-7.12, BR-11.3 | Заполняется только при статусе `'доставлен'`. |
| `order` | `description` | BR-7.1 | Комментарий к заказу не является обязательным атрибутом; заставлять клиента писать его нельзя. |
| `review` | `photo_url` | BR-9.3, BR-11.3 | Фотография необязательна. |

Остальные столбцы объявлены `not null`: это следует из BR-11.3 и конкретных BR. Для `restaurant.description` и `product.description` NULL не допускается, потому что BR-4.1/BR-5.2 говорят, что описание есть.

## DEFAULT и GENERATED

| Таблица | Столбец | Что | Обоснование |
|---|---|---|---|
| все таблицы с UUID PK | `*_id` | `default exts.uuid_generate_v4()` | BR-11.1. |
| `courier` | `coefficient` | `default 0.1` | BR-6.5: начальный коэффициент. |
| `order` | `commission` | `generated always as (round(order_amount / 10, 2)) stored` | BR-1.4, BR-7.10: ровно 10% от стоимости блюд. |
| `order` | `total_amount` | `generated always as (round(order_amount * 1.1, 2)) stored` | BR-7.10: стоимость блюд + комиссия. |

## Дополнительные триггеры

Это не «дополнительный функционал ради функционала», а проверки BR, которые нельзя выразить обычным CHECK/FK:

| Триггер | Что проверяет | BR |
|---|---|---|
| `trg_order_structure_restaurant` | блюдо в позиции — из ресторана заказа | BR-7.3 |
| `trg_order_restaurant_update` | смена ресторана заказа не ломает позиции и отзывы | BR-7.3, BR-9.2 |
| `trg_product_restaurant_update` | смена ресторана блюда не ломает старые заказы | BR-7.3 |
| `trg_review_entity` | отзыв только на блюдо/ресторан/заказ из этого заказа | BR-9.1, BR-9.2 |
| `trg_payment_amount` | сумма платежа равна сумме заказа | BR-8.4 |
| `trg_order_pay_status`, `trg_payment_pay_status` | `pay_status` считается по попыткам оплаты | BR-8.7 |
| `trg_review_rating_change` | `product.rating` и `restaurant.rating` — среднее по отзывам | BR-9.6, BR-9.7 |

`rating_change()` — одна trigger-функция без helper-декомпозиции; для `entity_type = 'заказ'` она не пересчитывает агрегат.

## 3НФ

- Все атрибуты атомарны; `FIO` и реквизиты разнесены.
- В таблицах с составными PK неключевые атрибуты зависят от полного ключа (`order_structure.quantity`, `courier_pay.amount`, `courier_pay.coefficient_used`).
- `address`, `product_category`, `client_address`, `order_structure` вынесены; транзитивных зависимостей нет.
- `order.commission` и `order.total_amount` — `generated always`, а не независимые поля; их нельзя обновить отдельно от `order_amount`.
- `product.rating` и `restaurant.rating` — кэшированные агрегаты, требуемые ERD/BR-9.6; поддерживаются триггером.
- `payment.amount` — снимок суммы попытки; равенство с заказом проверяется триггером BR-8.4.

## Технические решения

- `"order"` оставлен в кавычках (BR-13.1).
- `test_data_seq` — не identity и не `restart identity`; это счётчик для уникальных строк (`login`, телефон, названия) при повторных вызовах `insert_test_data`. `erase_test_data` использует `delete`, поэтому sequence не сбрасывается и повторная генерация не конфликтует по UNIQUE.
- `insert_test_data` не использует временные таблицы. `courier_pay` считается одним агрегатом по `"order"` и окном по месяцам; базовая таблица `"order"` читается один раз.
- `insert_test_data` считает `order_amount` как `sum(quantity * product.price)`; поэтому суммы заказов, комиссии и `get_statistic` согласованы с позициями.
- `add_product` — один `insert`; FK/NOT NULL/CHECK проверяет таблица. Сообщения с UUID и ручные pre-check удалены: пользователь не должен видеть внутренние id.
- `get_statistic` использует `random()` только для разрешения ничьих; FOOD-106 прямо требует случайный выбор при равенстве. Один материализованный CTE `delivered_orders` даёт один скан `"order"`.
- `courier_salary` читает `courier`, `courier_pay`, `"order"` по одному разу; `upsert_pay` — это INSERT, а не вторая агрегация. `coefficient_used` читается для идемпотентности повторного вызова.
- `how_much_money` строит месяцы рекурсивным CTE; `"order"` сканируется один раз, `courier_pay` — один раз.
- Деньги: `numeric(9,2)` для заказов/платежей/выплат, `numeric(8,2)` для цены блюда; верхние CHECK не дают 17 млн за блюдо и миллионы за месяц.
