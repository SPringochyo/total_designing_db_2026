-- добавление блюда: fk/not null/check проверяет сама таблица
create or replace procedure pashin_food.add_product(
    p_restaurant_id         uuid,
    p_product_category_id   uuid,
    p_name                  varchar(64),
    p_price                 numeric,
    p_rating                numeric,
    p_status                pashin_food.product_status,
    p_description           text,
    p_photo_url             text default null
)
language sql
as $$
    insert into pashin_food.product (
        product_name, product_category_id, price, restaurant_id,
        photo_url, rating, status, description
    )
    values (
        p_name, p_product_category_id, p_price, p_restaurant_id,
        p_photo_url, p_rating, p_status, p_description
    );
$$;
