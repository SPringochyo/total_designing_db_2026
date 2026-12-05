-- пересчёт рейтинга блюда и ресторана; для заказа агрегата нет
create or replace function pashin_food.rating_change()
returns trigger
language plpgsql
as $$
begin
    -- старая сущность: delete или смена entity_type/entity_id
    if tg_op = 'DELETE'
       or (tg_op = 'UPDATE' and (old.entity_type <> new.entity_type or old.entity_id <> new.entity_id))
    then
        if old.entity_type = 'блюдо' then
            update pashin_food.product
            set rating = (
                select round(avg(r.rating), 2)
                from pashin_food.review r
                where r.entity_type = 'блюдо'
                  and r.entity_id = old.entity_id
            )
            where product_id = old.entity_id;
        elsif old.entity_type = 'ресторан' then
            update pashin_food.restaurant
            set rating = (
                select round(avg(r.rating), 2)
                from pashin_food.review r
                where r.entity_type = 'ресторан'
                  and r.entity_id = old.entity_id
            )
            where restaurant_id = old.entity_id;
        end if;
    end if;

    -- новая сущность: insert или update
    if tg_op = 'INSERT' or tg_op = 'UPDATE' then
        if new.entity_type = 'блюдо' then
            update pashin_food.product
            set rating = (
                select round(avg(r.rating), 2)
                from pashin_food.review r
                where r.entity_type = 'блюдо'
                  and r.entity_id = new.entity_id
            )
            where product_id = new.entity_id;
        elsif new.entity_type = 'ресторан' then
            update pashin_food.restaurant
            set rating = (
                select round(avg(r.rating), 2)
                from pashin_food.review r
                where r.entity_type = 'ресторан'
                  and r.entity_id = new.entity_id
            )
            where restaurant_id = new.entity_id;
        end if;
    end if;

    return null;
end;
$$;

create trigger trg_review_rating_change
    after insert or update or delete on pashin_food.review
    for each row
    execute function pashin_food.rating_change();
