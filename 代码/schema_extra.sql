-- 组 B 的“丰富 schema”（v2）：外键、复合主键、部分索引、表达式索引、视图、多表连接
-- 注意：试过再加分区表/枚举/域，但 SQLsmith 的表的采样查询会在这些对象上失败并卡在
--       aborted transaction 里，导致后续查询几乎全部失败、覆盖率反而下降，故移除。
begin;
drop view if exists v_order;
drop table if exists o_item, orders, dim_region cascade;

create table dim_region (rid int primary key, rname text unique, parent int references dim_region(rid));

create table orders (
  oid bigint primary key,
  rid int references dim_region(rid),
  state text,
  amount numeric(10, 2),
  created_at timestamptz default now(),
  note text
);

create table o_item (
  oid bigint references orders(oid),
  line int not null,
  sku text,
  qty int check (qty > 0),
  unit_price numeric(10, 2),
  primary key (oid, line)
);
create index on o_item (sku) where qty > 10;      -- 部分索引
create index on o_item (lower(sku));              -- 表达式索引
create index on orders (state, created_at);

create view v_order as
  select o.oid, o.state, o.amount, o.created_at,
         r.rname, count(i.line) as lines, sum(i.qty * i.unit_price) as total
    from orders o
    left join dim_region r on r.rid = o.rid
    left join o_item i on i.oid = o.oid
   group by o.oid, o.state, o.amount, o.created_at, r.rname;

insert into dim_region values (1, 'north', null), (2, 'south', 1), (3, 'east', 1), (4, 'west', 2);
insert into orders (oid, rid, state, amount, created_at)
  select g, 1 + (g % 4),
         case g % 4 when 0 then 'new' when 1 then 'paid'
                    when 2 then 'shipped' else 'closed' end,
         (g % 1000)::numeric(10, 2), timestamptz '2024-01-01' + (g * 2 || ' days')::interval
    from generate_series(1, 200) g;
insert into o_item (oid, line, sku, qty, unit_price)
  select 1 + (g / 5), 1 + (g % 5), 'sku' || (g % 30), 1 + (g % 50),
         (g % 500)::numeric(10, 2)
    from generate_series(0, 599) g;
commit;
analyze;
