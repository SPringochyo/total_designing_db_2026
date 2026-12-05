-- отчёт "сколько денег"; order сканируется один раз
create or replace view pashin_food.how_much_money as
with recursive monthly as (
    select
        date_trunc('month', order_timestamp)::date as month_start,
        sum(order_amount)::numeric as sum_no_commission,
        sum(total_amount)::numeric as sum_with_commission
    from pashin_food."order"
    where status = 'доставлен'
    group by date_trunc('month', order_timestamp)::date
),
bounds as (
    select min(month_start) as min_month, max(month_start) as max_month
    from monthly
),
months as (
    select min_month as month_start
    from bounds
    where min_month is not null

    union all

    select (m.month_start + interval '1 month')::date
    from months m
    cross join bounds b
    where m.month_start < b.max_month
),
pay as (
    select
        make_date(year, month, 1) as month_start,
        sum(amount)::numeric as courier_pay
    from pashin_food.courier_pay
    group by make_date(year, month, 1)
),
combined as (
    select
        m.month_start,
        to_char(m.month_start, 'YYYY-MM') as year_month,
        coalesce(o.sum_no_commission, 0)::numeric as sum_no_commission,
        coalesce(o.sum_with_commission, 0)::numeric as sum_with_commission,
        (coalesce(o.sum_with_commission, 0) - coalesce(o.sum_no_commission, 0))::numeric as commission,
        coalesce(p.courier_pay, 0)::numeric as courier_pay
    from months m
    left join monthly o on o.month_start = m.month_start
    left join pay p on p.month_start = m.month_start
)
select
    year_month,
    sum_no_commission,
    sum_with_commission,
    commission,
    lag(commission) over (order by month_start) as prev_commission,
    commission - lag(commission) over (order by month_start) as commission_diff,
    courier_pay,
    commission - courier_pay as net_profit
from combined
order by month_start;
