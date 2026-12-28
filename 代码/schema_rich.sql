-- 丰富 schema v3：在 schema_extra.sql 之后再追加多种类型与访问路径，扩大生成器的查询空间
-- 只用内建类型，不建外键/枚举/分区，避免制造大量预期内失败
create table if not exists doc_items (
    id        int primary key,
    payload   jsonb,
    tags      text[],
    title     varchar(120),
    score     numeric(10,2),
    updated   timestamptz default now()
);

create table if not exists range_demo (
    id        int primary key,
    r_i4      int4range,
    r_ts      tstzrange,
    v_num     numeric,
    u_uuid    uuid,
    b_bytes   bytea
);

create table if not exists net_demo (
    id        int primary key,
    addr      inet,
    net       cidr,
    mac       macaddr,
    note      text
);

insert into doc_items
select g,
       jsonb_build_object('k', g, 'arr', jsonb_build_array(g, g+1), 'obj', jsonb_build_object('x', g*2)),
       array['t'||g, 'u'||(g%7)],
       'title-'||g,
       round((g * 1.37)::numeric, 2),
       now() - (g || ' minutes')::interval
from generate_series(1, 300) g
on conflict do nothing;

insert into range_demo
select g, int4range(g, g+10), tstzrange(now()+(g||' hours')::interval, now()+((g+3)||' hours')::interval),
       g * 1.11, ('11111111-2222-3333-4444-' || lpad(g::text, 12, '0'))::uuid,
       decode(lpad(to_hex(g), 8, '0'), 'hex')
from generate_series(1, 200) g
on conflict do nothing;

insert into net_demo
select g,
       ('10.0.' || (g % 250) || '.' || (g % 200 + 1))::inet,
       ('192.168.' || (g % 250) || '.0/24')::cidr,
       ('08:00:2b:01:02:' || lpad(to_hex(g % 256), 2, '0'))::macaddr,
       'node-'||g
from generate_series(1, 200) g
on conflict do nothing;

create index if not exists idx_doc_gin   on doc_items using gin (payload);
create index if not exists idx_doc_tags  on doc_items using gin (tags);
create index if not exists idx_doc_expr  on doc_items ((payload->>'k'));
create index if not exists idx_range_i4  on range_demo using gist (r_i4);
create index if not exists idx_net_addr  on net_demo (addr);
create index if not exists idx_net_expr  on net_demo (host(addr));

create or replace view v_doc_net as
select d.id, d.title, d.score, n.addr, d.tags
from doc_items d join net_demo n on d.id = n.id
where d.score > 10;

analyze doc_items; analyze range_demo; analyze net_demo;
