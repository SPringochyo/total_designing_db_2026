-- схема
create schema pashin_food;

-- типы
create type pashin_food.restaurant_status as enum ('активен', 'неактивен');
create type pashin_food.product_status as enum ('доступно', 'нет_в_наличии', 'архив');
create type pashin_food.courier_status as enum ('свободен', 'занят', 'на_доставке', 'уволен');
create type pashin_food.order_status as enum ('создан', 'готовится', 'в_доставке', 'доставлен', 'отменён');
create type pashin_food.order_payment_status as enum ('ожидает', 'оплачен', 'ошибка');
create type pashin_food.payment_status as enum ('успех', 'ошибка', 'в_обработке');
create type pashin_food.payment_type as enum ('карта', 'наличные', 'безнал');
create type pashin_food.entity_type as enum ('блюдо', 'ресторан', 'заказ');

-- адреса
create table pashin_food.address (
    address_id          uuid primary key default exts.uuid_generate_v4(),
    street              varchar(64) not null check (street <> ''),
    house_number        varchar(32) not null check (house_number <> ''),
    apartment_office    varchar(32) check (apartment_office is null or apartment_office <> '')
);

-- курьеры; фио разнесено по 1нф
create table pashin_food.courier (
    courier_id      uuid primary key default exts.uuid_generate_v4(),
    last_name       varchar(64) not null check (last_name <> ''),
    first_name      varchar(64) not null check (first_name <> ''),
    middle_name     varchar(64) not null check (middle_name <> ''),
    phone_number    varchar(16) not null check (phone_number ~ '^\+7[0-9]{10}$'),
    status          pashin_food.courier_status not null,
    hire_date       date not null,
    dismissal_date  date check ((dismissal_date is null and status <> 'уволен')
                             or (dismissal_date is not null and status = 'уволен' and dismissal_date >= hire_date)),
    coefficient     numeric(2,1) not null default 0.1 check (coefficient between 0.1 and 0.5)
);

-- клиенты
create table pashin_food.client (
    client_id       uuid primary key default exts.uuid_generate_v4(),
    login           varchar(32) unique not null check (login <> ''),
    password        varchar(32) not null check (password ~ '^[0-9a-f]{32}$'),
    phone_number    varchar(16) unique not null check (phone_number ~ '^\+7[0-9]{10}$')
);

-- категории блюд
create table pashin_food.product_category (
    product_category_id     uuid primary key default exts.uuid_generate_v4(),
    product_category_name   varchar(128) unique not null check (product_category_name <> '')
);

-- рестораны; реквизиты разнесены по 1нф
create table pashin_food.restaurant (
    restaurant_id   uuid primary key default exts.uuid_generate_v4(),
    restaurant_name varchar(64) not null check (restaurant_name <> ''),
    address_id      uuid unique not null references pashin_food.address (address_id),
    description     text not null check (description <> ''),
    work_start      time not null,
    work_end        time not null check (work_end > work_start),
    inn             varchar(12) not null check (inn ~ '^[0-9]{10,12}$'),
    ogrn            varchar(15) not null check (ogrn ~ '^[0-9]{13,15}$'),
    bank_account    varchar(20) not null check (bank_account ~ '^[0-9]{20}$'),
    rating          numeric(3,2) check (rating between 0 and 5),
    status          pashin_food.restaurant_status not null
);

-- адреса клиентов
create table pashin_food.client_address (
    client_id   uuid not null references pashin_food.client (client_id),
    address_id  uuid not null references pashin_food.address (address_id),
    primary key (client_id, address_id)
);

-- заказы
create table pashin_food."order" (
    order_id            uuid primary key default exts.uuid_generate_v4(),
    courier_id          uuid not null references pashin_food.courier (courier_id),
    client_id           uuid not null references pashin_food.client (client_id),
    address_id          uuid not null references pashin_food.address (address_id),
    restaurant_id       uuid not null references pashin_food.restaurant (restaurant_id),
    order_timestamp     timestamp not null,
    delivery_timestamp  timestamp check ((delivery_timestamp is not null and status = 'доставлен' and delivery_timestamp >= order_timestamp)
                                      or (delivery_timestamp is null and status <> 'доставлен')),
    order_amount        numeric(9,2) not null check (order_amount > 0 and order_amount <= 1000000),
    commission          numeric(9,2) generated always as (round(order_amount / 10, 2)) stored not null,
    total_amount        numeric(9,2) generated always as (round(order_amount * 1.1, 2)) stored not null
                        check (total_amount >= 1000 and total_amount <= 1100000),
    status              pashin_food.order_status not null,
    pay_status          pashin_food.order_payment_status not null,
    description         text,
    foreign key (client_id, address_id) references pashin_food.client_address (client_id, address_id),
    unique (order_id, client_id)
);

-- блюда
create table pashin_food.product (
    product_id          uuid primary key default exts.uuid_generate_v4(),
    product_name        varchar(64) not null check (product_name <> ''),
    product_category_id uuid not null references pashin_food.product_category (product_category_id),
    price               numeric(8,2) not null check (price >= 0 and price <= 100000),
    restaurant_id       uuid not null references pashin_food.restaurant (restaurant_id),
    photo_url           text,
    rating              numeric(3,2) check (rating between 0 and 5),
    status              pashin_food.product_status not null,
    description         text not null check (description <> '')
);

-- выплаты курьерам
create table pashin_food.courier_pay (
    year                int not null check (year between 2000 and 2100),
    month               int not null check (month between 1 and 12),
    courier_id          uuid not null references pashin_food.courier (courier_id),
    amount              numeric(9,2) not null check (amount >= 0 and amount <= 1000000),
    coefficient_used    numeric(2,1) not null check (coefficient_used between 0.1 and 0.5),
    primary key (year, month, courier_id)
);

-- отзывы
create table pashin_food.review (
    review_id           uuid primary key default exts.uuid_generate_v4(),
    client_id           uuid not null references pashin_food.client (client_id),
    review_timestamp    timestamp not null,
    entity_id           uuid not null,
    entity_type         pashin_food.entity_type not null,
    order_id            uuid not null references pashin_food."order" (order_id),
    description         text not null check (description <> ''),
    photo_url           text,
    rating              numeric(2,1) not null check (rating between 1 and 5),
    foreign key (client_id, order_id) references pashin_food."order" (client_id, order_id),
    unique (order_id, entity_type, entity_id)
);

-- попытки оплаты
create table pashin_food.payment (
    payment_id          uuid primary key default exts.uuid_generate_v4(),
    transaction_id      uuid unique not null,
    order_id            uuid not null references pashin_food."order" (order_id),
    payment_timestamp   timestamp not null,
    status              pashin_food.payment_status not null,
    type                pashin_food.payment_type not null,
    amount              numeric(9,2) not null check (amount between 1000 and 1100000)
);

-- позиции заказа
create table pashin_food.order_structure (
    order_id    uuid not null references pashin_food."order" (order_id),
    product_id  uuid not null references pashin_food.product (product_id),
    quantity    numeric(8,3) not null check (quantity > 0 and quantity <= 1000),
    primary key (order_id, product_id)
);

-- индексы
create index idx_client_address_address on pashin_food.client_address (address_id);
create index idx_order_courier_timestamp on pashin_food."order" (courier_id, order_timestamp);
create index idx_order_restaurant_status on pashin_food."order" (restaurant_id, status);
create index idx_order_client_address on pashin_food."order" (client_id, address_id);
create index idx_order_structure_product on pashin_food.order_structure (product_id);
create index idx_payment_order on pashin_food.payment (order_id);
create index idx_review_entity on pashin_food.review (entity_type, entity_id);
create index idx_courier_pay_courier on pashin_food.courier_pay (courier_id);
create index idx_product_restaurant on pashin_food.product (restaurant_id);
create index idx_product_category on pashin_food.product (product_category_id);

create unique index uq_payment_order_success
    on pashin_food.payment (order_id)
    where status = 'успех';

-- блюдо должно быть из ресторана заказа (br-7.3)
create or replace function pashin_food.check_order_structure_restaurant()
returns trigger
language plpgsql
as $$
declare
    v_order_restaurant_id   uuid;
    v_product_restaurant_id uuid;
begin
    select restaurant_id into v_order_restaurant_id
    from pashin_food."order"
    where order_id = new.order_id;

    select restaurant_id into v_product_restaurant_id
    from pashin_food.product
    where product_id = new.product_id;

    if v_order_restaurant_id is distinct from v_product_restaurant_id then
        raise exception 'Блюдо не из ресторана заказа (br-7.3)';
    end if;

    return new;
end;
$$;

create trigger trg_order_structure_restaurant
    before insert or update on pashin_food.order_structure
    for each row
    execute function pashin_food.check_order_structure_restaurant();

-- смена ресторана заказа не должна ломать позиции и отзывы (br-7.3, br-9.2)
create or replace function pashin_food.check_order_restaurant_update()
returns trigger
language plpgsql
as $$
begin
    if new.restaurant_id is distinct from old.restaurant_id then
        if exists (
            select 1
            from pashin_food.order_structure os
            join pashin_food.product p on p.product_id = os.product_id
            where os.order_id = new.order_id
              and p.restaurant_id <> new.restaurant_id
        ) then
            raise exception 'В заказе есть блюда другого ресторана (br-7.3)';
        end if;

        if exists (
            select 1
            from pashin_food.review r
            where r.order_id = new.order_id
              and r.entity_type = 'ресторан'
              and r.entity_id = old.restaurant_id
        ) then
            raise exception 'На заказ есть отзыв о старом ресторане (br-9.2)';
        end if;
    end if;

    return new;
end;
$$;

create trigger trg_order_restaurant_update
    before update of restaurant_id on pashin_food."order"
    for each row
    execute function pashin_food.check_order_restaurant_update();

-- смена ресторана блюда не должна ломать старые заказы (br-7.3)
create or replace function pashin_food.check_product_restaurant_update()
returns trigger
language plpgsql
as $$
begin
    if new.restaurant_id is distinct from old.restaurant_id then
        if exists (
            select 1
            from pashin_food.order_structure os
            join pashin_food."order" o on o.order_id = os.order_id
            where os.product_id = new.product_id
              and o.restaurant_id <> new.restaurant_id
        ) then
            raise exception 'Блюдо уже есть в заказах другого ресторана (br-7.3)';
        end if;
    end if;

    return new;
end;
$$;

create trigger trg_product_restaurant_update
    before update of restaurant_id on pashin_food.product
    for each row
    execute function pashin_food.check_product_restaurant_update();

-- отзыв только на то, что было в заказе (br-9.1, br-9.2)
create or replace function pashin_food.check_review_entity()
returns trigger
language plpgsql
as $$
begin
    if new.entity_type = 'блюдо' then
        if not exists (
            select 1
            from pashin_food.order_structure os
            where os.order_id = new.order_id
              and os.product_id = new.entity_id
        ) then
            raise exception 'Отзыв на блюдо, которого нет в заказе (br-9.2)';
        end if;
    elsif new.entity_type = 'ресторан' then
        if not exists (
            select 1
            from pashin_food."order" o
            where o.order_id = new.order_id
              and o.restaurant_id = new.entity_id
        ) then
            raise exception 'Отзыв на ресторан, отличный от ресторана заказа (br-9.2)';
        end if;
    elsif new.entity_type = 'заказ' then
        if new.entity_id <> new.order_id then
            raise exception 'Для отзыва на заказ entity_id должен совпадать с order_id (br-9.2)';
        end if;
    end if;

    return new;
end;
$$;

create trigger trg_review_entity
    before insert or update on pashin_food.review
    for each row
    execute function pashin_food.check_review_entity();

-- сумма платежа равна сумме заказа (br-8.4)
create or replace function pashin_food.check_payment_amount()
returns trigger
language plpgsql
as $$
declare
    v_total numeric(9,2);
begin
    select total_amount into v_total
    from pashin_food."order"
    where order_id = new.order_id;

    if v_total is null or new.amount <> v_total then
        raise exception 'Сумма платежа должна совпадать с суммой заказа (br-8.4)';
    end if;

    return new;
end;
$$;

create trigger trg_payment_amount
    before insert or update on pashin_food.payment
    for each row
    execute function pashin_food.check_payment_amount();

-- статус оплаты заказа считается по попыткам (br-8.7)
create or replace function pashin_food.set_order_pay_status()
returns trigger
language plpgsql
as $$
begin
    if tg_op = 'INSERT' then
        new.pay_status := 'ожидает';
    else
        new.pay_status := (case
            when exists (select 1 from pashin_food.payment p where p.order_id = new.order_id and p.status = 'успех') then 'оплачен'
            when exists (select 1 from pashin_food.payment p where p.order_id = new.order_id and p.status = 'в_обработке') then 'ожидает'
            when exists (select 1 from pashin_food.payment p where p.order_id = new.order_id and p.status = 'ошибка') then 'ошибка'
            else 'ожидает'
        end)::pashin_food.order_payment_status;
    end if;

    return new;
end;
$$;

create trigger trg_order_pay_status
    before insert or update of pay_status on pashin_food."order"
    for each row
    execute function pashin_food.set_order_pay_status();

create or replace function pashin_food.sync_order_pay_status()
returns trigger
language plpgsql
as $$
declare
    v_order_id uuid;
begin
    for v_order_id in
        select distinct x
        from unnest(array[
            case when tg_op = 'DELETE' then old.order_id else new.order_id end,
            case when tg_op = 'UPDATE' then old.order_id else null end
        ]) as x
        where x is not null
    loop
        update pashin_food."order" o
        set pay_status = (case
            when exists (select 1 from pashin_food.payment p where p.order_id = v_order_id and p.status = 'успех') then 'оплачен'
            when exists (select 1 from pashin_food.payment p where p.order_id = v_order_id and p.status = 'в_обработке') then 'ожидает'
            when exists (select 1 from pashin_food.payment p where p.order_id = v_order_id and p.status = 'ошибка') then 'ошибка'
            else 'ожидает'
        end)::pashin_food.order_payment_status
        where o.order_id = v_order_id;
    end loop;

    return null;
end;
$$;

create trigger trg_payment_pay_status
    after insert or update or delete on pashin_food.payment
    for each row
    execute function pashin_food.sync_order_pay_status();
