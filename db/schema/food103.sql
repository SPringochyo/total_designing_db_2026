-- удаление тестовых данных; delete без truncate/restart, sequence не сбрасывается
create or replace procedure pashin_food.erase_test_data()
language plpgsql
as $$
begin
    delete from pashin_food.review;
    delete from pashin_food.payment;
    delete from pashin_food.order_structure;
    delete from pashin_food."order";
    delete from pashin_food.product;
    delete from pashin_food.courier_pay;
    delete from pashin_food.restaurant;
    delete from pashin_food.client_address;
    delete from pashin_food.client;
    delete from pashin_food.courier;
    delete from pashin_food.product_category;
    delete from pashin_food.address;
end;
$$;
