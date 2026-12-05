-- inspector: создаём только если роли нет, пароль не меняем
do $$
begin
    if not exists (select 1 from pg_roles where rolname = 'inspector') then
        create user inspector with password 'NetoSQL2025';
    end if;
end $$;

-- убираем публичный доступ по умолчанию
revoke all on schema pashin_food from public;
revoke all on all tables in schema pashin_food from public;
revoke all on all sequences in schema pashin_food from public;
revoke all on all functions in schema pashin_food from public;
revoke all on all procedures in schema pashin_food from public;
revoke all on schema exts from public;
revoke all on all functions in schema exts from public;

-- минимальные права на схему и объекты
grant all privileges on schema pashin_food to inspector;
grant select, insert, update, delete on all tables in schema pashin_food to inspector;
grant usage, select on all sequences in schema pashin_food to inspector;
grant execute on all functions in schema pashin_food to inspector;
grant execute on all procedures in schema pashin_food to inspector;

grant usage on schema exts to inspector;
grant execute on function exts.uuid_generate_v4() to inspector;

grant usage on schema information_schema to inspector;
grant usage on schema pg_catalog to inspector;

alter role inspector set search_path = pashin_food, exts;
