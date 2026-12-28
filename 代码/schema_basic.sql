-- 组 A / 组 B 共用的基础 schema：3 张表 + 一点数据，给 SQLsmith 可生成的空间
begin;
drop table if exists t3, t2, t1 cascade;
create table t1 (a int primary key, b text, c date, d numeric(12,3));
create table t2 (id bigint generated always as identity, t1_id int references t1(a),
                 e jsonb, f text[]);
create table t3 (k int, v double precision, g int generated always as (k * 2) stored);
insert into t1 select g, 'row' || g, date '2020-01-01' + g, g * 1.5 from generate_series(1, 200) g;
insert into t2 (t1_id, e, f) select 1 + (g % 200), jsonb_build_object('i', g),
  array[g::text, (g + 1)::text] from generate_series(1, 500) g;
insert into t3 (k, v) select g % 50, g * 0.5 from generate_series(1, 500) g;
commit;
analyze;
