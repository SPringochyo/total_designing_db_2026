-- sequence для уникальных строк при повторных вызовах; не identity и не restart
create sequence if not exists pashin_food.test_data_seq;

create or replace procedure pashin_food.insert_test_data(value int)
language plpgsql
as $$
declare
    v_seq                   bigint;

    v_rest_statuses         pashin_food.restaurant_status[];
    v_prod_statuses         pashin_food.product_status[];
    v_cour_statuses         pashin_food.courier_status[];
    v_ord_statuses          pashin_food.order_status[];
    v_pay_statuses          pashin_food.order_payment_status[];
    v_payment_statuses      pashin_food.payment_status[];
    v_pay_types             pashin_food.payment_type[];
    v_entity_types          pashin_food.entity_type[];

    v_rest_addresses        uuid[] := '{}';
    v_client_addresses      uuid[] := '{}';
    v_categories            uuid[] := '{}';
    v_couriers              uuid[] := '{}';
    v_courier_hire          date[] := '{}';
    v_courier_dismissal     date[] := '{}';
    v_clients               uuid[] := '{}';
    v_client_primary_addr   uuid[] := '{}';
    v_restaurants           uuid[] := '{}';
    v_products              uuid[] := '{}';
    v_product_prices        numeric[] := '{}';

    v_id                    uuid;
    v_order_id              uuid;
    v_product_id            uuid;
    v_first_product         uuid;
    v_first_price           numeric(8,2);
    v_price                 numeric(8,2);
    v_quantity              numeric(8,3);
    v_sum                   numeric(12,5);
    v_extra                 numeric(8,3);
    v_total                 numeric(9,2);
    v_rating                numeric(2,1);

    v_client_idx            int;
    v_rest_idx              int;
    v_cour_idx              int;
    v_try                   int;
    v_prod_idx              int;
    v_start_offset          int;
    v_product_count         int;

    v_month_offset          int;
    v_month_start           timestamp;
    v_month_end             timestamp;
    v_order_ts              timestamp;
    v_delivery_ts           timestamp;

    v_order_status          pashin_food.order_status;
    v_courier_status        pashin_food.courier_status;
    v_entity_type           pashin_food.entity_type;
    v_entity_id             uuid;

    v_hire_date             date;
    v_dismissal_date        date;
    v_work_start            time;
    v_work_end              time;
begin
    if value is null or value <= 0 then
        raise exception 'value должен быть положительным целым';
    end if;

    v_rest_statuses    := enum_range(null::pashin_food.restaurant_status);
    v_prod_statuses    := enum_range(null::pashin_food.product_status);
    v_cour_statuses    := enum_range(null::pashin_food.courier_status);
    v_ord_statuses     := enum_range(null::pashin_food.order_status);
    v_pay_statuses     := enum_range(null::pashin_food.order_payment_status);
    v_payment_statuses := enum_range(null::pashin_food.payment_status);
    v_pay_types        := enum_range(null::pashin_food.payment_type);
    v_entity_types     := enum_range(null::pashin_food.entity_type);

    -- адреса: value под рестораны, value * 4 под клиентов
    for i in 1..(value * 5) loop
        insert into pashin_food.address (street, house_number, apartment_office)
        values (
            'ул. ' || substr(md5(random()::text), 1, 10),
            (floor(random() * 150)::int + 1)::text,
            case when random() < 0.6 then (floor(random() * 200)::int + 1)::text else null end
        )
        returning address_id into v_id;

        if i <= value then
            v_rest_addresses := array_append(v_rest_addresses, v_id);
        else
            v_client_addresses := array_append(v_client_addresses, v_id);
        end if;
    end loop;

    -- категории
    for i in 1..value loop
        v_seq := nextval('pashin_food.test_data_seq');
        insert into pashin_food.product_category (product_category_name)
        values ('Категория_' || v_seq)
        returning product_category_id into v_id;
        v_categories := array_append(v_categories, v_id);
    end loop;

    -- курьеры; первый всегда активен и нанят до самого раннего заказа
    for i in 1..value loop
        v_seq := nextval('pashin_food.test_data_seq');

        if i = 1 then
            v_courier_status := v_cour_statuses[1];
            v_hire_date := (date_trunc('month', current_date) - interval '5 months')::date;
            v_dismissal_date := null;
        else
            v_hire_date := current_date - (floor(random() * 150)::int + 30);
            if random() < 0.2 then
                v_courier_status := v_cour_statuses[4];
                v_dismissal_date := v_hire_date + floor(random() * (current_date - v_hire_date + 1))::int;
            else
                v_courier_status := v_cour_statuses[floor(random() * 3)::int + 1];
                v_dismissal_date := null;
            end if;
        end if;

        insert into pashin_food.courier (
            last_name, first_name, middle_name, phone_number,
            status, hire_date, dismissal_date, coefficient
        )
        values (
            'Курьер_' || v_seq,
            'Имя_' || substr(md5(random()::text), 1, 6),
            'Отчество_' || substr(md5(random()::text), 1, 6),
            '+79' || lpad((v_seq % 1000000000)::text, 9, '0'),
            v_courier_status,
            v_hire_date,
            v_dismissal_date,
            0.1
        )
        returning courier_id into v_id;

        v_couriers := array_append(v_couriers, v_id);
        v_courier_hire := array_append(v_courier_hire, v_hire_date);
        v_courier_dismissal := array_append(v_courier_dismissal, v_dismissal_date);
    end loop;

    -- клиенты
    for i in 1..value loop
        v_seq := nextval('pashin_food.test_data_seq');
        insert into pashin_food.client (login, password, phone_number)
        values (
            'user_' || v_seq || '_' || substr(md5(random()::text), 1, 6),
            md5(random()::text),
            '+78' || lpad((v_seq % 1000000000)::text, 9, '0')
        )
        returning client_id into v_id;
        v_clients := array_append(v_clients, v_id);
    end loop;

    -- рестораны
    for i in 1..value loop
        v_seq := nextval('pashin_food.test_data_seq');
        v_work_start := time '08:00' + floor(random() * 4)::int * interval '1 hour';
        v_work_end := time '20:00' + floor(random() * 2)::int * interval '1 hour';

        insert into pashin_food.restaurant (
            restaurant_name, address_id, description, work_start, work_end,
            inn, ogrn, bank_account, rating, status
        )
        values (
            'Ресторан_' || v_seq,
            v_rest_addresses[i],
            'Описание ресторана ' || substr(md5(random()::text), 1, 12),
            v_work_start,
            v_work_end,
            lpad((100000000000 + v_seq)::text, 12, '0'),
            lpad((1000000000000 + v_seq)::text, 15, '0'),
            lpad((1000000000000000000 + v_seq)::text, 20, '0'),
            null,
            v_rest_statuses[floor(random() * 2)::int + 1]
        )
        returning restaurant_id into v_id;
        v_restaurants := array_append(v_restaurants, v_id);
    end loop;

    -- блюда: по 5 на каждый ресторан
    for i in 1..(value * 5) loop
        v_seq := nextval('pashin_food.test_data_seq');
        v_rest_idx := ((i - 1) % value) + 1;
        v_price := round((150 + random() * 1850)::numeric, 2)::numeric(8,2);

        insert into pashin_food.product (
            product_name, product_category_id, price, restaurant_id,
            photo_url, rating, status, description
        )
        values (
            'Блюдо_' || v_seq,
            v_categories[floor(random() * value)::int + 1],
            v_price,
            v_restaurants[v_rest_idx],
            case when random() < 0.5 then 'https://cdn.foodexpress.ru/img/' || md5(random()::text) || '.jpg' else null end,
            null,
            v_prod_statuses[floor(random() * 3)::int + 1],
            'Состав блюда ' || substr(md5(random()::text), 1, 16)
        )
        returning product_id into v_id;

        v_products := array_append(v_products, v_id);
        v_product_prices := array_append(v_product_prices, v_price);
    end loop;

    -- все адреса клиентов привязаны, первый адрес используется в заказах
    for i in 1..value loop
        for k in 0..3 loop
            v_id := v_client_addresses[(i - 1) * 4 + k + 1];
            insert into pashin_food.client_address (client_id, address_id)
            values (v_clients[i], v_id);

            if k = 0 then
                v_client_primary_addr := array_append(v_client_primary_addr, v_id);
            end if;
        end loop;
    end loop;

    -- заказы, позиции, оплаты и отзывы
    for i in 1..(value * 5) loop
        v_month_offset := (i - 1) % 6;
        v_month_start := date_trunc('month', localtimestamp) - (v_month_offset || ' months')::interval;
        v_month_end := least(localtimestamp, v_month_start + interval '1 month' - interval '1 second');
        v_order_ts := v_month_start + random() * (v_month_end - v_month_start);

        v_client_idx := floor(random() * value)::int + 1;
        v_rest_idx := floor(random() * value)::int + 1;

        -- курьер должен быть нанят и ещё не уволен на дату заказа
        v_cour_idx := floor(random() * value)::int + 1;
        for v_try in 1..value loop
            if v_courier_hire[v_cour_idx] <= v_order_ts::date
               and (v_courier_dismissal[v_cour_idx] is null
                    or v_courier_dismissal[v_cour_idx] >= v_order_ts::date)
            then
                exit;
            end if;
            v_cour_idx := (v_cour_idx % value) + 1;
        end loop;

        -- месяц с offset 2 остаётся без доставленных заказов для br-11.9
        if v_month_offset = 2 then
            v_order_status := v_ord_statuses[5];
            v_delivery_ts := null;
        elsif random() < 0.75 or i <= 2 then
            v_order_status := v_ord_statuses[4];
            v_delivery_ts := least(localtimestamp, v_order_ts + interval '30 minutes');
        else
            v_order_status := v_ord_statuses[floor(random() * 5)::int + 1];
            if v_order_status = v_ord_statuses[4] then
                v_delivery_ts := least(localtimestamp, v_order_ts + interval '30 minutes');
            else
                v_delivery_ts := null;
            end if;
        end if;

        insert into pashin_food."order" (
            courier_id, client_id, address_id, restaurant_id,
            order_timestamp, delivery_timestamp, order_amount,
            status, pay_status, description
        )
        values (
            v_couriers[v_cour_idx],
            v_clients[v_client_idx],
            v_client_primary_addr[v_client_idx],
            v_restaurants[v_rest_idx],
            v_order_ts,
            v_delivery_ts,
            1000,
            v_order_status,
            v_pay_statuses[1],
            case when random() < 0.5 then 'Комментарий к заказу ' || i else null end
        )
        returning order_id into v_order_id;

        -- позиции: 1..5 разных блюд этого ресторана
        v_product_count := floor(random() * 5)::int + 1;
        v_start_offset := floor(random() * 5)::int;
        v_sum := 0;

        for j in 0..(v_product_count - 1) loop
            v_prod_idx := v_rest_idx + ((v_start_offset + j) % 5) * value;
            v_product_id := v_products[v_prod_idx];
            v_price := v_product_prices[v_prod_idx];
            v_quantity := round((0.5 + random() * 3.5)::numeric, 1)::numeric(8,3);

            insert into pashin_food.order_structure (order_id, product_id, quantity)
            values (v_order_id, v_product_id, v_quantity);

            if j = 0 then
                v_first_product := v_product_id;
                v_first_price := v_price;
            end if;

            v_sum := v_sum + v_quantity * v_price;
        end loop;

        -- держим минимальную сумму заказа 1000 руб. с учётом комиссии
        if v_sum < 910 then
            v_extra := ceil((910 - v_sum) / v_first_price * 10) / 10;
            update pashin_food.order_structure
            set quantity = quantity + v_extra
            where order_id = v_order_id
              and product_id = v_first_product;
            v_sum := v_sum + v_extra * v_first_price;
        end if;

        update pashin_food."order"
        set order_amount = round(v_sum, 2)
        where order_id = v_order_id
        returning total_amount into v_total;

        insert into pashin_food.payment (
            transaction_id, order_id, payment_timestamp, status, type, amount
        )
        values (
            exts.uuid_generate_v4(),
            v_order_id,
            least(localtimestamp, v_order_ts + interval '1 minute'),
            v_payment_statuses[1],
            v_pay_types[floor(random() * 3)::int + 1],
            v_total
        );

        -- один отзыв на заказ: блюдо, ресторан или заказ
        v_entity_type := v_entity_types[floor(random() * 3)::int + 1];
        if v_entity_type = v_entity_types[1] then
            v_entity_id := v_first_product;
        elsif v_entity_type = v_entity_types[2] then
            v_entity_id := v_restaurants[v_rest_idx];
        else
            v_entity_id := v_order_id;
        end if;
        v_rating := (floor(random() * 5)::int + 1)::numeric(2,1);

        insert into pashin_food.review (
            client_id, review_timestamp, entity_id, entity_type,
            order_id, description, photo_url, rating
        )
        values (
            v_clients[v_client_idx],
            least(localtimestamp, v_order_ts + interval '2 hours'),
            v_entity_id,
            v_entity_type,
            v_order_id,
            'Отзыв на заказ ' || substr(md5(random()::text), 1, 16),
            case when random() < 0.5 then 'https://cdn.foodexpress.ru/img/' || md5(random()::text) || '.jpg' else null end,
            v_rating
        );
    end loop;

    -- выплаты за 6 месяцев: один агрегат по заказам, без повторных сканов
    with months as (
        select generate_series(
            date_trunc('month', current_date) - interval '5 months',
            date_trunc('month', current_date),
            interval '1 month'
        )::date as month_start
    ),
    delivered as (
        select
            o.courier_id,
            date_trunc('month', o.order_timestamp)::date as month_start,
            count(*)::int as cnt,
            sum(o.commission)::numeric as comm
        from pashin_food."order" o
        where o.status = 'доставлен'
          and o.courier_id = any(v_couriers)
          and o.order_timestamp >= date_trunc('month', current_date) - interval '5 months'
          and o.order_timestamp < date_trunc('month', current_date) + interval '1 month'
        group by o.courier_id, date_trunc('month', o.order_timestamp)::date
    ),
    grid as (
        select
            c.courier_id,
            m.month_start,
            coalesce(d.cnt, 0) as cnt,
            coalesce(d.comm, 0) as comm
        from pashin_food.courier c
        cross join months m
        left join delivered d
               on d.courier_id = c.courier_id
              and d.month_start = m.month_start
        where c.courier_id = any(v_couriers)
    ),
    coeff as (
        select
            g.courier_id,
            g.month_start,
            g.cnt,
            g.comm,
            case
                when row_number() over w = 1 then 0.1::numeric(2,1)
                when lag(g.cnt) over w <= 150 then 0.1::numeric(2,1)
                when lag(g.cnt) over w <= 250 then 0.2::numeric(2,1)
                when lag(g.cnt) over w <= 500 then 0.3::numeric(2,1)
                else 0.5::numeric(2,1)
            end as coefficient_used
        from grid g
        window w as (partition by g.courier_id order by g.month_start)
    ),
    last_cnt as (
        select distinct on (g.courier_id) g.courier_id, g.cnt
        from grid g
        order by g.courier_id, g.month_start desc
    ),
    ins as (
        insert into pashin_food.courier_pay (year, month, courier_id, amount, coefficient_used)
        select
            extract(year from c.month_start)::int,
            extract(month from c.month_start)::int,
            c.courier_id,
            round(c.coefficient_used * c.comm, 2)::numeric(9,2),
            c.coefficient_used
        from coeff c
    )
    update pashin_food.courier c
    set coefficient = case
        when x.cnt <= 150 then 0.1
        when x.cnt <= 250 then 0.2
        when x.cnt <= 500 then 0.3
        else 0.5
    end
    from last_cnt x
    where c.courier_id = x.courier_id
      and c.status <> 'уволен';
end;
$$;
