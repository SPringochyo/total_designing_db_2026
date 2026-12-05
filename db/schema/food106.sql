-- статистика по ресторанам; random() только разрешает ничьи (food-106)
create or replace function pashin_food.get_statistic()
returns table (
    restaurant_name     varchar(64),
    best_product_name   varchar(64),
    total_amount        numeric,
    avg_amount          numeric,
    best_user           varchar(32)
)
language sql
as $$
    -- materialized: один скан order, дальше работаем с готовым набором
    with delivered_orders as materialized (
        select
            o.order_id,
            o.restaurant_id,
            o.client_id,
            o.total_amount
        from pashin_food."order" o
        where o.status = 'доставлен'
    ),
    order_totals as (
        select
            d.restaurant_id,
            sum(d.total_amount) as total_amount,
            round(avg(d.total_amount), 2) as avg_amount
        from delivered_orders d
        group by d.restaurant_id
    ),
    best_products as (
        select distinct on (d.restaurant_id)
            d.restaurant_id,
            p.product_name as best_product_name
        from delivered_orders d
        join pashin_food.order_structure os on os.order_id = d.order_id
        join pashin_food.product p on p.product_id = os.product_id
        group by d.restaurant_id, p.product_id, p.product_name
        order by d.restaurant_id, sum(os.quantity) desc, random()
    ),
    best_users as (
        select distinct on (d.restaurant_id)
            d.restaurant_id,
            c.login as best_user
        from delivered_orders d
        join pashin_food.client c on c.client_id = d.client_id
        group by d.restaurant_id, c.client_id, c.login
        order by d.restaurant_id, count(*) desc, random()
    )
    select
        r.restaurant_name,
        bp.best_product_name,
        coalesce(ot.total_amount, 0) as total_amount,
        coalesce(ot.avg_amount, 0) as avg_amount,
        bu.best_user
    from pashin_food.restaurant r
    left join order_totals ot on ot.restaurant_id = r.restaurant_id
    left join best_products bp on bp.restaurant_id = r.restaurant_id
    left join best_users bu on bu.restaurant_id = r.restaurant_id;
$$;
