-- зарплата курьеров за текущий месяц
create or replace procedure pashin_food.courier_salary()
language plpgsql
as $$
declare
    v_month_start timestamp := date_trunc('month', current_date);
    v_month_end   timestamp := date_trunc('month', current_date) + interval '1 month';
    v_year        int := extract(year from current_date)::int;
    v_month       int := extract(month from current_date)::int;
begin
    with courier_month_stats as (
        select
            c.courier_id,
            c.status,
            -- при повторном вызове берём уже сохранённый коэффициент месяца
            coalesce(cp.coefficient_used, c.coefficient) as coeff_active,
            count(o.order_id) as delivered_count,
            coalesce(sum(o.commission), 0) as commission_sum
        from pashin_food.courier c
        left join pashin_food.courier_pay cp
               on cp.courier_id = c.courier_id
              and cp.year = v_year
              and cp.month = v_month
        left join pashin_food."order" o
               on o.courier_id = c.courier_id
              and o.status = 'доставлен'
              and o.order_timestamp >= v_month_start
              and o.order_timestamp < v_month_end
        group by c.courier_id, c.status, cp.coefficient_used, c.coefficient
    ),

    upsert_pay as (
        insert into pashin_food.courier_pay (year, month, courier_id, amount, coefficient_used)
        select
            v_year,
            v_month,
            cms.courier_id,
            round(cms.coeff_active * cms.commission_sum, 2),
            cms.coeff_active
        from courier_month_stats cms
        on conflict (year, month, courier_id) do update
        set amount = excluded.amount,
            coefficient_used = excluded.coefficient_used
    )
    update pashin_food.courier c
    set coefficient = case
        when cms.delivered_count <= 150 then 0.1
        when cms.delivered_count <= 250 then 0.2
        when cms.delivered_count <= 500 then 0.3
        else 0.5
    end
    from courier_month_stats cms
    where c.courier_id = cms.courier_id
      and cms.status <> 'уволен';
end;
$$;
